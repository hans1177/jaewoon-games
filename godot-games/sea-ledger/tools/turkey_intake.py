#!/usr/bin/env python3
"""One scheduled turkey-only source intake; no image generation or game activation."""
import argparse, hashlib, json, os, re, shutil, subprocess, sys, tempfile
from birds.turkey_source_preflight import (PANELS, VERSION, REJECTED_SOURCE, REJECTED_RIG,
    REJECTED_RECEIPT, numeric_preflight, accepted_semantics)
from birds.turkey_retry_budget import (recipe_identity, recipe_key, valid_recipe, marker_inventory, reserve)
from pathlib import Path
GAME=Path(__file__).resolve().parents[1]
ROOT=GAME.parents[1]
SUBJECT="cr_an_turkey"
LAYOUT="avian_side_front_dorsal"
RELEASE="sea-ledger-concepts"
MAX_RIG=1024*1024
MAX_RECEIPT=65536
def sha(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
    return h.hexdigest()
def read(p,limit=2*1024*1024):
    if not p.is_file() or p.is_symlink() or p.stat().st_size>limit:raise ValueError("missing or oversized evidence: "+p.name)
    return json.loads(p.read_text())
def canonical(obj):return json.dumps(obj,sort_keys=True,separators=(",",":"),ensure_ascii=False)
def exact_name(n):
    if not re.fullmatch(r"[1-9][0-9]{0,15}",str(n)):raise ValueError("invalid runner identity")
    return str(n)
def run_id():
    return tuple(exact_name(os.environ[k]) for k in ("GITHUB_RUN_NUMBER","GITHUB_RUN_ID","GITHUB_RUN_ATTEMPT"))
def git(*args):
    return subprocess.check_output(["git","-C",str(ROOT),*args],text=True,timeout=20).strip()
def canonical_missing():
    commit=git("rev-parse","HEAD")
    if not re.fullmatch("[0-9a-f]{40}",commit):raise ValueError("invalid source checkout")
    life=read(GAME/"data/life.json")
    if "turkey" not in life["species"] or not any("turkey" in p.get(f,[]) for p in life["ports"].values() for f in ("common","rare")):
        raise ValueError("not canonical current hunting slot")
    paths=git("ls-tree","-r","--name-only","HEAD","--","godot-games/sea-ledger/assets","godot-games/sea-ledger/tools/birds/references")
    if any((p.endswith(".glb") and Path(p).stem in {"turkey","zoo_turkey","zoo_turkey_original"}) or p.endswith("/tools/birds/references/turkey_reference.png") for p in paths.splitlines()):
        raise ValueError("existing original/native turkey asset; do not duplicate")
    cfg=read(GAME/"tools/creature_art.json")
    rows=[r for r in cfg["subjects"] if r.get("id")==SUBJECT]
    if len(rows)!=1 or rows[0].get("reference_layout")!=LAYOUT or rows[0].get("bake"):
        raise ValueError("canonical turkey reference layout changed")
    return commit,cfg,rows[0]
def source_row(passed,number,cfg,subject):
    from char_sheet_score import avian_sheet_score
    src=passed/("r"+number+"_"+SUBJECT+".png")
    if not src.is_file() or src.is_symlink() or src.stat().st_size>32*1024*1024:raise ValueError("exact exposure-passed source missing")
    original=sha(src);rows=read(passed/"meta.json")
    hits=[m for m in rows if isinstance(m,dict) and m.get("id")==SUBJECT]
    if len(hits)!=1:raise ValueError("exact generated source receipt missing")
    row=hits[0];r=row.get("reference_receipt",{})
    expected=subject["text"]+", "+subject["reference_prompt"]
    correction=", separate side-left, front-upper-right, overhead dorsal-lower-right, full wings and feet, no repeated angle"
    if (row.get("ok") is not True or row.get("provider")!="local_stable_diffusion_cpp" or row.get("model")!=cfg["model"]
        or row.get("prompt") not in (expected,expected+correction) or row.get("negative")!=cfg["negative"]
        or r.get("species")!="turkey" or r.get("layout")!=LAYOUT or r.get("numeric_layout_pass") is not True
        or r.get("source_sha256")!=original or r.get("bytes")!=src.stat().st_size
        or any(r.get(k) is not False for k in ("visual_approval","production_activation"))):
        raise ValueError("source identity/production metadata mismatch")
    seed=row.get("seed")
    if type(seed) is not int or not any(e.get("status")=="drawn" and e.get("seed")==seed and e.get("resolution")==[768,512] and e.get("provider")==row["provider"] and e.get("model")==cfg["model"] for e in row.get("draw_events",[])):
        raise ValueError("no exact successful generation event")
    numeric,reasons=avian_sheet_score(src)
    if reasons or numeric!=row.get("score") or not any(d.get("seed")==seed and d.get("score")==numeric and d.get("reject")==[] for d in row.get("drafts",[])):
        raise ValueError("numeric layout source mismatch/refusal")
    return src,row,original,numeric
def semantics(src):
    # Use only the installed local checker. Fail cheaply on a known wrong source
    # or very narrow missing-toe silhouette, before invoking the model.
    from PIL import Image
    numeric=numeric_preflight(src)
    result={"version":VERSION,"numeric_preflight":numeric,"panels":[],"answer":"NO",
            "assessment":"rejected_or_ambiguous_source"}
    if numeric["reasons"]:return result
    v=Path.home()/"openai-local";exe=v/"bin/llama-mtmd-cli";model=v/"model.gguf";projector=v/"mmproj.gguf"
    if not exe.is_file() or not model.is_file() or not projector.is_file():
        result["reason"]="existing local exposure checker unavailable";return result
    env={**os.environ,"LD_LIBRARY_PATH":str(v/"bin")}
    with tempfile.TemporaryDirectory(prefix="turkey-panels-") as work, Image.open(src) as im:
        for name,box,wanted,prompt in PANELS:
            crop=Path(work)/(name+".png")
            im.crop(box).save(crop)
            row={"panel":name,"crop_sha256":sha(crop),"prompt":prompt,"answer":"ERROR"}
            result["panels"].append(row)
            try:
                answer=subprocess.run([str(exe),"-m",str(model),"--mmproj",str(projector),"--image",str(crop),
                    "-p",prompt,"-n","12","-t",str(os.cpu_count() or 4),"--temp","0"],
                    env=env,capture_output=True,timeout=150)
            except (OSError,subprocess.SubprocessError):
                result["reason"]=name+"_checker_error";return result
            row["answer"]=answer.stdout.decode("utf-8",errors="replace").strip()[:64]
            if answer.returncode or row["answer"]!=wanted:
                result["reason"]=name+"_semantic_refusal";return result
    result.update(provider="local_llama_cpp",runtime="b13642",model="gemma-3-4b-it-Q4_K_M",
        model_sha256=sha(model),projector_sha256=sha(projector),answer="YES",
        assessment="approved_for_attempt_not_visual_approval")
    return result
def safe(base,relative):
    original=base/relative;p=original.resolve()
    if not p.is_relative_to(base.resolve()) or not p.is_file() or original.is_symlink():raise ValueError("stage artifact missing/outside stage")
    return p
def stage(passed,out):
    if os.environ.get('VIBE_AUTO')!='1' or os.environ.get('ART_CFG')!='creature_art.json':raise ValueError('scheduled creature source route required')
    number,run,attempt=run_id()
    expected=Path(os.environ["RUNNER_TEMP"])/("char-design-passed-"+run+"-"+attempt)
    if passed.resolve()!=expected.resolve() or out.resolve().is_relative_to(ROOT.resolve()) or out.exists():raise ValueError("not exact new external scheduled run stage")
    commit,cfg,subject=canonical_missing()
    src,row,original,numeric=source_row(passed,number,cfg,subject)
    attempt_proof=semantics(src)
    if sha(src)!=original:raise ValueError("source changed during semantic review")
    out.mkdir()
    (out/"source_preflight.json").write_text(canonical(attempt_proof)+"\n")
    if not accepted_semantics(attempt_proof):
        raise ValueError("automatic turkey semantic view check HOLD: "+canonical({"source_sha256":original,
            "numeric_reasons":attempt_proof["numeric_preflight"]["reasons"],"reason":attempt_proof.get("reason"),
            "panel_answers":[[p["panel"],p["answer"]] for p in attempt_proof["panels"]]}))
    prefix="r"+number+"a"+attempt+"_"+SUBJECT
    art=out/(prefix+".png");shutil.copyfile(src,art)
    if sha(art)!=original:raise ValueError("source changed during staging")
    recipe=recipe_identity(GAME,ROOT)
    proof={"source_recipe":recipe,"source_recipe_sha256":recipe_key(recipe),"schema":"sea-ledger-turkey-auto-attempt-v1","source_commit":commit,"run_number":number,"run_id":run,"run_attempt":attempt,
           "source_sha256":original,"size":art.stat().st_size,"species":"turkey","layout":LAYOUT,"numeric_layout_score":numeric,
           "provider":row["provider"],"model":row["model"],"seed":row["seed"],"prompt":row["prompt"],"negative":row["negative"],
           "exposure":{"checker":"existing passed directory + filtered metadata","answer":"NO"},"semantic":attempt_proof,
           "source_config_sha256":sha(GAME/"tools/creature_art.json"),"visual_approval":False,"production_activation":False}
    proof_path=out/"source_attempt.json";proof_path.write_text(canonical(proof)+"\n")
    proof_hash=sha(proof_path)
    job={"schema":"sea-ledger-godot-vibe-job-v1","platform":"godot","kind":"missing_knowledge","species":"turkey",
         "reference":art.name,"reference_sha256":original,"reference_origin":"generated_original","reference_review":"approved_for_attempt",
         "reference_proof":"automatic exact generated exposure + semantic attempt attestation sha256:"+proof_hash,
         "requested_quality":"game_candidate"}
    jp=out/"job.json";jp.write_text(canonical(job)+"\n")
    queue=out/"queue.json";queue.write_text(canonical({"schema":"sea-ledger-godot-vibe-queue-v1","jobs":[{"job":jp.name}]})+"\n")
    history=out/"history"
    process=subprocess.run([sys.executable,str(GAME/"tools/vibe_native_batch.py"),"--queue",str(queue),"--history-dir",str(history),"--workers","1","--timeout","180"],
                           capture_output=True,text=True,timeout=240)
    if process.returncode:raise ValueError("common native queue refused: "+process.stderr[-300:])
    summary=json.loads(process.stdout);events=summary.get("results",[])
    if summary.get("production_activation") is not False or len(events)!=1:raise ValueError("invalid batch result")
    event=events[0]
    if event.get("event")!="completed" or event.get("status")!="REVIEW_HOLD":raise ValueError("common rig stage not ready: "+str(event.get("status")))
    job_receipt=safe(history,event["job_receipt"])
    if sha(job_receipt)!=event["job_receipt_sha256"]:raise ValueError("job receipt hash mismatch")
    result=read(job_receipt)
    if (result.get("source_commit")!=commit or result.get("job_sha256")!=sha(jp) or result.get("reference_sha256")!=original or result.get("recipe_family")!="turkey_rig_profile"
        or result.get("status")!="REVIEW_HOLD" or result.get("outputs")!=[] or any(result.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):
        raise ValueError("common rig output identity mismatch")
    rig=safe(job_receipt.parent,result["stage_manifest"])
    if rig.stat().st_size>MAX_RIG or sha(rig)!=result["stage_manifest_sha256"]:raise ValueError("rig size/hash mismatch")
    profile=read(rig,MAX_RIG)
    if (profile.get("schema")!="sea-ledger-turkey-rig-profile-v1" or profile.get("source_sha256")!=original or profile.get("species")!="turkey"
        or profile.get("status")!="SOURCE_BOUND_RECIPE_ONLY_HOLD" or any(profile.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","native_render_verified"))):
        raise ValueError("not exact source-bound HOLD rig")
    if sha(art)!=original or canonical_missing()[0]!=commit:raise ValueError("source changed during common stage")
    rig_name=prefix+"_rig.json";shutil.copyfile(rig,out/rig_name)
    if sha(out/rig_name)!=sha(rig):raise ValueError("rig changed during staging")
    receipt={**proof,"attempt_proof_sha256":proof_hash,"status":"SOURCE_BOUND_RIG_HOLD","rig_sha256":sha(rig),"rig_size":rig.stat().st_size,
             "rig_name":rig_name,"source_name":art.name,"job_receipt_sha256":sha(job_receipt),"batch_event":event,
             "structure_proof":result.get("structure_proof"),"geometry_produced":False,"native_render_verified":False}
    target=out/(prefix+"_receipt.json");target.write_text(canonical(receipt)+"\n")
    if target.stat().st_size>MAX_RECEIPT:raise ValueError("receipt size exceeded")
    print(canonical(receipt))
def ready(assets,reserve_retry=False):
    # Only exact complete trios can qualify. Workflow-local run numbers are not
    # globally chronological; do not select an older/unknown source by sorting.
    rows=[json.loads(line) for line in assets.read_text().splitlines() if line.strip()]
    indexed={r["name"]:r for r in rows}
    if len(indexed)!=len(rows):return "HOLD"
    prefixes={m.group(1) for name in indexed if (m:=re.fullmatch(r"(r[1-9][0-9]*a[1-9][0-9]*_cr_an_turkey)(?:\.png|_receipt\.json|_rig\.json)",name))}
    if not prefixes:return "HOLD" if any(name.startswith("turkey-retry-v2-") for name in indexed) else "NONE"
    if len(prefixes)>8:return "HOLD"
    if any(any(p+s not in indexed for s in (".png","_rig.json","_receipt.json")) for p in prefixes):return "HOLD"
    repo=os.environ.get("GITHUB_REPOSITORY","")
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",repo):return "HOLD"
    def download(name,limit):
        item=indexed[name]
        asset_id=item.get("id")
        if type(asset_id) is not int or asset_id<=0:raise ValueError("invalid immutable art asset id")
        cmd=["gh","api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(asset_id)]
        answer=subprocess.run(cmd,capture_output=True,timeout=30)
        if answer.returncode or len(answer.stdout)>limit:raise ValueError("release evidence download refused")
        return answer.stdout
    try:
        keys=marker_inventory(indexed,download)
        bad=0;strict=0
        for p in sorted(prefixes):
            s=indexed[p+".png"];r=indexed[p+"_rig.json"];c=indexed[p+"_receipt.json"]
            if (len({x.get("release_tag",RELEASE) for x in (s,r,c)})!=1 or any(x.get("state","uploaded")!="uploaded" for x in (s,r,c)) or
                not 0<c["size"]<=MAX_RECEIPT or not 0<r["size"]<=MAX_RIG or not 0<s["size"]<=32*1024*1024):return "HOLD"
            raw=download(c["name"],MAX_RECEIPT);data=json.loads(raw)
            expected="sha256:"+hashlib.sha256(raw).hexdigest()
            claimed="r"+str(data.get("run_number"))+"a"+str(data.get("run_attempt"))+"_cr_an_turkey"
            if claimed!=p:return "HOLD"
            if (c.get("digest")!=expected or len(raw)!=c["size"] or data.get("source_name")!=s["name"] or data.get("rig_name")!=r["name"] or data.get("size")!=s["size"] or data.get("rig_size")!=r["size"]
                or s.get("digest")!="sha256:"+str(data.get("source_sha256")) or r.get("digest")!="sha256:"+str(data.get("rig_sha256"))
                or data.get("status")!="SOURCE_BOUND_RIG_HOLD" or data.get("species")!="turkey" or data.get("layout")!=LAYOUT
                or any(data.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","native_render_verified"))):
                return "HOLD"
            if data.get("source_sha256")==REJECTED_SOURCE:
                if data.get("rig_sha256")!=REJECTED_RIG or expected!="sha256:"+REJECTED_RECEIPT:return "HOLD"
                bad+=1;continue
            recipe=data.get("source_recipe")
            if (not accepted_semantics(data.get("semantic")) or data["semantic"]["numeric_preflight"].get("source_sha256")!=data.get("source_sha256")
                or not valid_recipe(recipe,data.get("source_recipe_sha256"))
                or data.get("source_config_sha256")!=recipe["producer_sha256"]["creature_art.json"]):
                return "HOLD"
            strict+=1
        if strict==1 and bad<=1:return "READY"
        if strict or bad!=1:return "HOLD"
        # Exact immutable bad source is the ONLY eligible automatic repair.
        # Read-only READY checks never publish or repeat; reservation consumes the
        # retry before models are loaded even if there is no result or the runner dies.
        if reserve_retry:canonical_missing()
        return reserve(GAME,ROOT,repo,indexed,download,permit=reserve_retry,known_keys=keys)
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError):return "HOLD"
def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest="mode",required=True)
    stage_p=sub.add_parser("stage");stage_p.add_argument("--passed",type=Path,required=True);stage_p.add_argument("--out",type=Path,required=True)
    ready_p=sub.add_parser("ready");ready_p.add_argument("--assets",type=Path,required=True);ready_p.add_argument("--reserve-retry",action="store_true",help="Explicit existing inventory step only: reserve one exact changed-recipe retry")
    a=p.parse_args()
    try:
        if a.mode=="stage":stage(a.passed,a.out)
        else:print(ready(a.assets,a.reserve_retry))
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
        print("HOLD: "+str(e)[:500],file=sys.stderr);sys.exit(1)
if __name__=="__main__":main()
