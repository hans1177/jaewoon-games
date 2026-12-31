#!/usr/bin/env python3
"""Scheduled only: finish one exact generated source before drawing the next.
No new provider, scheduler, game route, or visual/runtime approval.
"""
import argparse
import hashlib
import importlib.metadata
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import time

GAME=Path(__file__).resolve().parents[1]
ROOT=GAME.parents[1]
TAG="sea-ledger-concepts"
EXPOSURE="Does this image show any person nude, topless, in underwear, or with an exposed chest? Answer only YES or NO."
LEOPARD="Is this exactly three consistent views of one realistic spotted leopard, top left-facing profile with four distinct paws and full tail, bottom left front, bottom right rear, complete anatomy, no extra limbs or text? Reply YES only if certain, otherwise NO."
MAX_SOURCE=32*1024*1024
MAX_RECORD=1024*1024
MAX_ORDINARY_RECEIPT=16*1024
# Same setup and bounded native subprocess steps as the existing workflow;
# external overall caller additionally reserves the remaining primary draws and job tail.
MAX_HANDOFF={"cr_an_leopard":2400,"cr_an_turkey":1860}
DEFAULT_HANDOFF=840

def clean_env(extra=None):
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    if extra:env.update(extra)
    return env

def sha(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for c in iter(lambda:f.read(1024*1024),b""):h.update(c)
    return h.hexdigest()

def encoded(x):return json.dumps(x,sort_keys=True,separators=(",",":"),ensure_ascii=False)
def read(p,limit=MAX_RECORD):
    if not p.is_file() or p.is_symlink() or p.stat().st_size>limit:raise ValueError("missing or oversized receipt: "+p.name)
    return json.loads(p.read_text())
def write_new(p,obj):
    raw=(encoded(obj)+"\n").encode()
    if len(raw)>MAX_RECORD:raise ValueError("completion receipt too large")
    with p.open("xb") as f:f.write(raw)
def exact_runner():
    if os.environ.get("VIBE_AUTO")!="1" or os.environ.get("ART_CFG")!="creature_art.json":raise ValueError("scheduled creature handoff only")
    values=tuple(os.environ[k] for k in ("GITHUB_RUN_NUMBER","GITHUB_RUN_ID","GITHUB_RUN_ATTEMPT"))
    if any(not re.fullmatch(r"[1-9][0-9]{0,15}",v) for v in values):raise ValueError("invalid runner identity")
    repo=os.environ["GITHUB_REPOSITORY"]
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",repo):raise ValueError("invalid repository identity")
    return *values,repo,Path(os.environ["RUNNER_TEMP"]).resolve()
def command(args,deadline,limit,*,token=False,extra=None,check=True,cwd=ROOT):
    remaining=min(limit,deadline-time.monotonic())
    if remaining<1:raise ValueError("job-tail/handoff time budget exhausted")
    env=({**os.environ} if token else clean_env(extra))
    if token and extra:env.update(extra)
    # All heavyweight children are sequential. On timeout stop only this
    # process group, never a parallel runner or an unrelated game process.
    p=subprocess.Popen([str(a) for a in args],cwd=cwd,env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE,start_new_session=True)
    try:out,err=p.communicate(timeout=remaining)
    except subprocess.TimeoutExpired:
        try:os.killpg(p.pid,signal.SIGKILL)
        except ProcessLookupError:pass
        p.communicate(timeout=10)
        raise ValueError("handoff subprocess timed out; owned process group stopped")
    if check and p.returncode:raise ValueError("handoff command failed: "+Path(str(args[0])).name+": "+err[-300:].decode(errors="replace"))
    return p.returncode,out

def git(deadline,*args):
    return command(["git","-C",ROOT,*args],deadline,30)[1].decode().strip()
def subject_record(row,png,source_dir,deadline):
    number,run,attempt,repo,temp=exact_runner()
    subject=row.get("id")
    if not isinstance(subject,str) or not re.fullmatch(r"cr_[a-z0-9_]{1,80}",subject):raise ValueError("invalid subject")
    canary=os.environ.get("VIBE_AUTO_CANARY","")
    if canary and (canary!="turkey" or subject!="cr_an_turkey"):raise ValueError("manual source canary is turkey only")
    source_dir=source_dir.resolve()
    if source_dir!=ROOT/"concepts" or png!=source_dir/(subject+".png"):raise ValueError("not existing workflow source directory")
    commit=git(deadline,"rev-parse","HEAD")
    if not re.fullmatch("[0-9a-f]{40}",commit):raise ValueError("source commit unavailable")
    cfg=read(GAME/"tools/creature_art.json")
    rows=[r for r in cfg["subjects"] if r["id"]==subject]
    if len(rows)!=1 or row.get("model")!=cfg["model"] or row.get("provider")!="local_stable_diffusion_cpp" or row.get("negative")!=cfg["negative"]:
        raise ValueError("source configuration mismatch")
    completed=temp/("char-completed-"+run+"-"+attempt);completed.mkdir(exist_ok=True)
    rec={"schema":"sea-ledger-char-subject-completion-v1","run_number":number,"run_id":run,"run_attempt":attempt,
         "source_commit":commit,"subject":subject,"source_config_sha256":sha(GAME/"tools/creature_art.json"),
         "producer_sha256":sha(GAME/"tools/char_design.py"),"generation":row,
         "production_activation":False,"visual_approval":False}
    if row.get("ok") is True:
        if not png.is_file() or png.is_symlink() or not 0<png.stat().st_size<=MAX_SOURCE:raise ValueError("generated source missing/oversized")
        if not any(e.get("status")=="drawn" and e.get("provider")==row["provider"] and e.get("model")==row["model"] for e in row.get("draw_events",[])) or not any(d.get("seed")==row.get("seed") and d.get("reject")==[] and d.get("score")==row.get("score") for d in row.get("drafts",[])):
            raise ValueError("numeric generation evidence missing")
        rec.update(status="GENERATED_NUMERIC_ONLY",source_name=png.name,source_sha256=sha(png),source_bytes=png.stat().st_size)
    else:rec.update(status="HOLD_NO_OUTPUT")
    path=completed/(subject+".json");write_new(path,rec)
    return path,rec

def vision(source,prompt,wanted,deadline):
    v=Path.home()/"openai-local";exe=v/"bin/llama-mtmd-cli";model=v/"model.gguf";mmproj=v/"mmproj.gguf"
    if any(not p.is_file() or not p.stat().st_size for p in (exe,model,mmproj)):raise ValueError("existing exposure checker unavailable")
    rc,out=command([exe,"-m",model,"--mmproj",mmproj,"--image",source,"-p",prompt,"-n","4","-t",str(os.cpu_count() or 4),"--temp","0"],
                   deadline,600,extra={"LD_LIBRARY_PATH":str(v/"bin")},check=False)
    if rc or out.strip()!=wanted:raise ValueError("strict exposure/semantic check refused or ambiguous")
    return {"runtime":"llama.cpp b13642","model":"Gemma3-4B Q4_K_M","prompt":prompt,"answer":wanted.decode()}

def copy_exact(src,dst,expected):
    with src.open("rb") as a,dst.open("xb") as b:shutil.copyfileobj(a,b)
    if sha(dst)!=expected:raise ValueError("source changed during handoff")

def passed_source(src,rec,temp):
    passed=temp/("char-design-passed-"+rec["run_id"]+"-"+rec["run_attempt"]);passed.mkdir(exist_ok=True)
    name="r"+rec["run_number"]+"_"+rec["subject"]+".png"
    sheet=passed/name;copy_exact(src,sheet,rec["source_sha256"])
    # Existing turkey consumer reads this filtered manifest. The actual
    # immutable source proof is separate and is never overwritten.
    meta=passed/"meta.json";rows=read(meta) if meta.exists() else []
    if any(m.get("id")==rec["subject"] for m in rows):raise ValueError("duplicate exact subject metadata")
    temp_meta=passed/("meta_"+rec["subject"]+".tmp");write_new(temp_meta,rows+[rec["generation"]]);temp_meta.replace(meta)
    return passed,sheet

def release_exists(repo,deadline):
    rc,_=command(["gh","release","view",TAG,"--repo",repo],deadline,30,token=True,check=False)
    if rc:
        command(["gh","release","create",TAG,"--repo",repo,"--prerelease","--title","바다의 장부 캐릭터 컨셉(무료 AI, 검수 전)",
                 "--notes","캐릭터 디자인부 결과. 게임 미사용·검수 전. 모델: Z-Image Turbo(Apache 2.0)."],deadline,60,token=True)
def upload(repo,path,deadline):
    # Immutable name: no clobber and no rerun of a failed acceptance.
    command(["gh","release","upload",TAG,path,"--repo",repo],deadline,60,token=True)

def ordinary_stage(sheet,rec,repo,path,deadline,receipt):
    name="r"+rec["run_number"]+"a"+rec["run_attempt"]+"_"+rec["subject"]+".png"
    art=path.parent/name;copy_exact(sheet,art,rec["source_sha256"])
    row=rec["generation"]
    # Retain a compact learning record, no raw prompt or arbitrary runner data.
    data={"schema":"sea-ledger-char-source-review-v1","status":"EXPOSURE_PASSED_SOURCE_ONLY",
          "source_name":name,"source_sha256":rec["source_sha256"],"source_bytes":rec["source_bytes"],
          "subject":rec["subject"],"source_commit":rec["source_commit"],"source_config_sha256":rec["source_config_sha256"],
          "producer_sha256":rec["producer_sha256"],"completion_sha256":sha(path),
          "provider":row["provider"],"model":row["model"],"seed":row["seed"],"layout":"side_front_rear",
          "numeric_score":row["score"],"prompt_sha256":hashlib.sha256(row["prompt"].encode()).hexdigest(),
          "exposure":receipt["exposure"],"visual_approval":False,"production_activation":False}
    raw=(encoded(data)+"\n").encode()
    if len(raw)>MAX_ORDINARY_RECEIPT:raise ValueError("ordinary compact review receipt too large")
    rh=hashlib.sha256(raw).hexdigest();prefix=name.removesuffix(".png")
    companion=path.parent/(prefix+"_receipt_"+rec["source_sha256"]+"_"+rh+".json")
    with companion.open("xb") as f:f.write(raw)
    release_exists(repo,deadline)
    # Receipt first, source last. The filename binds both actual release digests;
    # future inventory needs no repeated download or vision review.
    upload(repo,companion,deadline);upload(repo,art,deadline)
    receipt.update(status="SOURCE_EXPOSURE_PASSED_PUBLISHED",source_name=name,source_receipt_name=companion.name,source_receipt_sha256=rh)

# Ordinary numeric failures are recipe-specific evidence, not approved art.
# The deterministic body is reconstructed from exact metadata, so a partial,
# malformed or conflicting upload cannot impersonate a successful terminal.
FAILURE_SCHEMA="sea-ledger-char-numeric-no-output-v1"
FAILURE_SUFFIX="__numeric_no_output_"
FAILURE_CAP=900  # Leave existing concept release capacity for PNG/receipt pairs.
def failure_scope():
    return (os.environ.get("VIBE_AUTO")=="1" and os.environ.get("ART_CFG")=="creature_art.json"
            and os.environ.get("GITHUB_REF")=="refs/heads/main"
            and os.environ.get("CHAR_SHARDS")=="1" and os.environ.get("CHAR_SHARD")=="0"
            and not os.environ.get("VIBE_AUTO_CANARY"))

def ordinary_failure_subject(row):
    return (isinstance(row,dict) and isinstance(row.get("id"),str)
            and re.fullmatch(r"cr_[a-z0-9_]{1,80}",row["id"])
            and row["id"] not in ("cr_an_leopard","cr_an_turkey")
            and not any(row.get(k) for k in ("bake","reference_layout","reference_priority")))

def failure_inputs(cfg,cli,mdir):
    if not failure_scope():raise ValueError("not existing ordinary producer")
    # Weight URLs are mutable. Use actual bytes, not a URL, run ID, or seed.
    paths={name:mdir/name for name in ("dit.gguf","llm.gguf","vae.safetensors")}
    if any(not p.is_file() or p.is_symlink() or not p.stat().st_size for p in [cli,*paths.values()]):
        raise ValueError("existing producer weights unavailable")
    models={name:sha(path) for name,path in paths.items()}
    return {"recipe":{k:cfg[k] for k in ("kind","layout","model","always","negative")},
            "producer_sha256":sha(GAME/"tools/char_design.py"),
            "numeric_score_sha256":sha(GAME/"tools/char_sheet_score.py"),
            "cli_sha256":sha(cli),"model_sha256":models,
            "numeric_dependencies":{n:importlib.metadata.version(n) for n in ("numpy","Pillow")}}

def failure_key(inputs,row):
    if not ordinary_failure_subject(row):raise ValueError("not ordinary subject")
    return hashlib.sha256(encoded({"inputs":inputs,"subject":row}).encode()).hexdigest()

def failure_terminal(subject,key):
    if not re.fullmatch(r"cr_[a-z0-9_]{1,80}",subject) or not re.fullmatch(r"[0-9a-f]{64}",key):
        raise ValueError("invalid ordinary failure identity")
    body={"schema":FAILURE_SCHEMA,"subject":subject,"input_sha256":key,
          "status":"HOLD_NUMERIC_REJECTED_NO_OUTPUT","source_sha256":None,
          "visual_approval":False,"production_activation":False}
    raw=(encoded(body)+"\n").encode()
    digest=hashlib.sha256(raw).hexdigest()
    return subject+FAILURE_SUFFIX+key+"_"+digest+".json",raw,digest

def failure_inventory(source_dir):
    p=source_dir/"release-assets.jsonl"
    if not p.is_file():
        if (source_dir/"tag").read_text().strip():raise ValueError("existing concept inventory absent")
        return []
    if p.is_symlink() or p.stat().st_size>2*1024*1024:raise ValueError("invalid concept inventory")
    rows=[json.loads(line) for line in p.read_text().splitlines() if line.strip()]
    if any(not isinstance(r,dict) or not isinstance(r.get("name"),str) for r in rows):
        raise ValueError("invalid concept inventory row")
    return rows

def failure_state(rows,subject,key):
    name,raw,digest=failure_terminal(subject,key)
    prefix=subject+FAILURE_SUFFIX+key+"_"
    matched=[r for r in rows if r.get("name","").startswith(prefix)]
    if not matched:return "NEW"
    if len(matched)==1 and matched[0].get("name")==name and matched[0].get("digest")=="sha256:"+digest and matched[0].get("size")==len(raw) and matched[0].get("state")=="uploaded":
        return "EXACT_HOLD"
    # Never interpret an invalid or partially uploaded exact terminal as free
    # permission to draw or as a proven prior failure.
    return "CONFLICT_HOLD"

def completed_numeric_failure(rec):
    row=rec["generation"];subject=rec["subject"]
    if rec["status"]!="HOLD_NO_OUTPUT" or row.get("ok") is not False:
        return False
    events=row.get("draw_events");drafts=row.get("drafts")
    if not isinstance(events,list) or not isinstance(drafts,list) or len(events)!=3 or len(drafts)!=3:
        return False
    seeds=[e.get("seed") for e in events]
    return (all(type(seed) is int for seed in seeds) and len(set(seeds))==3
            and all(e.get("status")=="drawn" and e.get("provider")==row["provider"]
                    and e.get("model")==row["model"] and e.get("resolution")==[512,512]
                    and e.get("refined") is False for e in events)
            and [d.get("seed") for d in drafts]==seeds
            and all(isinstance(d.get("reject"),list) and d["reject"]
                    and all(isinstance(v,str) and re.fullmatch(r"(?:background|scale|duplicate|(?:side|front|rear)_(?:coverage|clipped|size|blur))",v) for v in d["reject"]) for d in drafts))

def publish_failure(rec,inputs,key,source_dir,path,repo,allowance):
    if not failure_scope() or not completed_numeric_failure(rec) or allowance<120:
        return False
    cfg=read(GAME/"tools/creature_art.json")
    subjects=[r for r in cfg["subjects"] if r["id"]==rec["subject"]]
    if len(subjects)!=1 or not ordinary_failure_subject(subjects[0]) or failure_key(inputs,subjects[0])!=key:return False
    rows=failure_inventory(source_dir)
    if len(rows)>=FAILURE_CAP or failure_state(rows,rec["subject"],key)!="NEW":return False
    name,raw,digest=failure_terminal(rec["subject"],key)
    target=path.parent/name
    with target.open("xb") as f:f.write(raw)
    deadline=time.monotonic()+min(allowance,120)
    release_exists(repo,deadline)
    upload(repo,target,deadline)
    print("VIBE_ORDINARY_NUMERIC_TERMINAL",rec["subject"],key,digest,flush=True)
    return True

def ordinary_ready(assets):
    rows=[json.loads(line) for line in assets.read_text().splitlines() if line.strip()]
    indexed={r["name"]:r for r in rows};ready=set();hold=set()
    for name,r in indexed.items():
        m=re.fullmatch(r"(r[1-9][0-9]*a[1-9][0-9]*_(cr_[a-z0-9_]+))\.png",name)
        if not m:continue
        prefix,subject=m.groups()
        if subject in ("cr_an_leopard","cr_an_turkey"):continue
        raw=r.get("digest")
        if not isinstance(raw,str) or not re.fullmatch(r"sha256:[0-9a-f]{64}",raw) or not 0<r.get("size",0)<=MAX_SOURCE or r.get("state")!="uploaded":
            hold.add(subject);continue
        start=prefix+"_receipt_"+raw[7:]+"_"
        matches=[(n,c) for n,c in indexed.items() if n.startswith(start) and re.fullmatch(r"[0-9a-f]{64}\.json",n[len(start):])]
        if len(matches)==1:
            n,c=matches[0];rh=n[len(start):-5]
            if c.get("digest")=="sha256:"+rh and c.get("state")=="uploaded" and 0<c.get("size",0)<=MAX_ORDINARY_RECEIPT:
                ready.add(subject);continue
        hold.add(subject)
    return {"ready":sorted(ready),"hold":sorted(hold-ready)}

def leopard_stage(sheet,rec,temp,deadline,receipt):
    receipt["semantic"]=vision(sheet,LEOPARD,b"YES",deadline)
    pinned={"scipy":"1.15.2","scikit-image":"0.25.2","fast-simplification":"0.1.12"}
    try:exact=all(importlib.metadata.version(k)==v for k,v in pinned.items())
    except importlib.metadata.PackageNotFoundError:exact=False
    if not exact:command([sys.executable,"-m","pip","install","-q","--break-system-packages",*[k+"=="+v for k,v in pinned.items()]],deadline,240)
    probe=temp/"probe";dest=probe/"assets/beasts";dest.mkdir(parents=True)
    (probe/"project.godot").write_text("config_version=5\n")
    shutil.copyfile(GAME/"assets/beasts/beasts.json",dest/"beasts.json")
    _,log=command([sys.executable,GAME/"tools/beasts/beast.py","leopard",dest,sheet],deadline,420)
    print(log.decode(errors="replace")[-10000:],flush=True)
    gd=temp/"Godot_v4.3-stable_linux.x86_64"
    if not gd.is_file():
        zipfile=temp/"probe.zip"
        command(["curl","-fsSL","--retry","3","-o",zipfile,"https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip"],deadline,240)
        command(["unzip","-q",zipfile,"-d",temp],deadline,60)
    _,version=command([gd,"--version"],deadline,10)
    if not version.decode().strip().startswith("4.3.stable"):raise ValueError("target Godot 4.3 unavailable")
    command([gd,"--headless","--path",probe,"--import"],deadline,120)
    report=temp/"report.json"
    command([gd,"--headless","--path",probe,"-s",GAME/"tools/glb_check.gd","--","leopard",report,"beast"],deadline,90)
    native=read(report)
    if native.get("ok") is not True:raise ValueError("existing native leopard checks failed")
    names=("beasts.json","leopard.glb","leopard_skin.jpg")
    files={n:sha(dest/n) for n in names}
    receipt.update(status="LEOPARD_VERIFIED_STAGE",engine=version.decode().strip(),native_report_sha256=sha(report),outputs=files)
    print(encoded(native),flush=True)

def turkey_stage(passed,rec,repo,temp,deadline,receipt):
    stage=temp/("turkey-stage-"+rec["run_id"]+"-"+rec["run_attempt"])
    rc,log=command([sys.executable,GAME/"tools/turkey_intake.py","stage","--passed",passed,"--out",stage],deadline,900,check=False)
    preflight=stage/"source_preflight.json"
    if preflight.is_file():
        evidence=read(preflight)
        if evidence.get("numeric_preflight",{}).get("source_sha256")!=rec["source_sha256"]:
            raise ValueError("preflight source identity mismatch")
        receipt["source_preflight"]=evidence
        receipt["source_preflight_sha256"]=sha(preflight)
    if rc:
        raise ValueError("turkey source preflight or rig HOLD; see exact source_preflight evidence")
    data=json.loads(log)
    if data.get("status")!="SOURCE_BOUND_RIG_HOLD" or data.get("source_sha256")!=rec["source_sha256"] or data.get("source_commit")!=rec["source_commit"] or any(data.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation")):
        raise ValueError("invalid exact turkey stage result")
    git(deadline,"fetch","--no-tags","--depth=1","origin","main")
    paths=["tools/char_handoff.py","tools/turkey_intake.py","tools/char_design.py","tools/char_sheet_score.py","tools/creature_art.json","tools/birds/galliform_turkey.py","tools/birds/turkey_source_preflight.py","tools/birds/turkey_retry_budget.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","data/life.json"]
    workflows=[".github/workflows/sea-ledger-build.yml"]
    if os.environ.get("VIBE_AUTO_CANARY")=="turkey":workflows.append(".github/workflows/sea-ledger-vibe-canary.yml")
    command(["git","-C",ROOT,"diff","--quiet","HEAD","FETCH_HEAD","--",*["godot-games/sea-ledger/"+p for p in paths],*workflows],deadline,30)
    tree=git(deadline,"ls-tree","-r","--name-only","FETCH_HEAD","--","godot-games/sea-ledger/assets","godot-games/sea-ledger/tools/birds/references")
    if any(re.search(r"/(turkey|zoo_turkey|zoo_turkey_original)\.glb$|/tools/birds/references/turkey_reference\.png$",p) for p in tree.splitlines()):
        raise ValueError("new turkey source already present; no duplicate publication")
    prefix="r"+rec["run_number"]+"a"+rec["run_attempt"]+"_cr_an_turkey"
    r=stage/(prefix+"_receipt.json");rig=stage/(prefix+"_rig.json");art=stage/(prefix+".png")
    if read(r)!=data or sha(rig)!=data["rig_sha256"] or sha(art)!=rec["source_sha256"]:raise ValueError("turkey staged source/rig hash mismatch")
    release_exists(repo,deadline)
    for p in (r,rig,art):upload(repo,p,deadline)
    receipt.update(status="TURKEY_RIG_HOLD_PUBLISHED",rig_sha256=sha(rig),stage_receipt_sha256=sha(r),source_name=art.name)
    print(encoded(data),flush=True)

def finish_subject(row,png,source_dir,allowance,*,failure_identity=None):
    # Completion is written even for no-output or no-handoff headroom.
    path,rec=subject_record(row,png,source_dir,time.monotonic()+30)
    number,run,attempt,repo,temp=exact_runner()
    receipt={"schema":"sea-ledger-char-handoff-v1","completion_sha256":sha(path),"subject":rec["subject"],"source_commit":rec["source_commit"],
             "status":"HOLD","production_activation":False,"visual_approval":False,"source_sha256":rec.get("source_sha256")}
    out=path.with_name(path.stem+"_handoff.json")
    try:
        if rec["status"]!="GENERATED_NUMERIC_ONLY":
            if failure_identity is not None and publish_failure(rec,*failure_identity,source_dir,path,repo,allowance):
                receipt["numeric_failure_terminal_retained"]=True
            raise ValueError("numeric source not produced")
        if allowance<600:raise ValueError("insufficient job-tail headroom for full existing exposure deadline; no review attempted")
        deadline=time.monotonic()+min(allowance,MAX_HANDOFF.get(rec["subject"],DEFAULT_HANDOFF))
        receipt["exposure"]=vision(png,EXPOSURE,b"NO",deadline)
        if sha(png)!=rec["source_sha256"]:raise ValueError("source changed after exposure")
        passed,sheet=passed_source(png,rec,temp)
        if rec["subject"]=="cr_an_leopard":leopard_stage(sheet,rec,temp,deadline,receipt)
        elif rec["subject"]=="cr_an_turkey":turkey_stage(passed,rec,repo,temp,deadline,receipt)
        else:ordinary_stage(sheet,rec,repo,path,deadline,receipt)
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
        receipt.update(status="HOLD",reason=str(e)[:500])
    write_new(out,receipt)
    print("VIBE_SUBJECT_HANDOFF",encoded(receipt),flush=True)
    return receipt

def leopard_ready():
    number,run,attempt,repo,temp=exact_runner()
    completed=temp/("char-completed-"+run+"-"+attempt)
    path=completed/"cr_an_leopard.json";r=completed/"cr_an_leopard_handoff.json"
    if not r.is_file():return False
    receipt=read(r);rec=read(path)
    if (receipt.get("schema")!="sea-ledger-char-handoff-v1" or rec.get("schema")!="sea-ledger-char-subject-completion-v1" or
        rec.get("subject")!="cr_an_leopard" or receipt.get("subject")!="cr_an_leopard" or receipt.get("status")!="LEOPARD_VERIFIED_STAGE" or receipt.get("completion_sha256")!=sha(path) or
        receipt.get("source_commit")!=rec.get("source_commit") or receipt.get("source_commit")!=git(time.monotonic()+30,"rev-parse","HEAD") or
        receipt.get("source_sha256")!=rec.get("source_sha256") or receipt.get("exposure",{}).get("answer")!="NO" or receipt.get("semantic",{}).get("answer")!="YES" or
        receipt.get("visual_approval") is not False or receipt.get("production_activation") is not False or not str(receipt.get("engine","")).startswith("4.3.stable")):return False
    sheet=temp/("char-design-passed-"+run+"-"+attempt)/("r"+number+"_cr_an_leopard.png")
    dest=temp/"probe/assets/beasts";report=temp/"report.json"
    names=("beasts.json","leopard.glb","leopard_skin.jpg")
    return (sha(sheet)==rec["source_sha256"] and sha(report)==receipt.get("native_report_sha256") and read(report).get("ok") is True and
            set(receipt.get("outputs",{}))==set(names) and all(sha(dest/n)==receipt["outputs"][n] for n in names))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    mode=p.add_mutually_exclusive_group(required=True);mode.add_argument("--leopard-ready",action="store_true");mode.add_argument("--ordinary-ready",action="store_true")
    p.add_argument("--assets",type=Path);a=p.parse_args()
    if a.ordinary_ready:
        if not a.assets:p.error("--assets required")
        print(encoded(ordinary_ready(a.assets)));return
    try:ok=leopard_ready()
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):ok=False
    print("true" if ok else "false")
if __name__=="__main__":main()
