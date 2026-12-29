#!/usr/bin/env python3
"""Existing source lane handoff: exact persisted V4 -> texture-only V5.
Produces no new geometry, no repeated animation probe, no game activation.
"""
import argparse,hashlib,json,os,re,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_source_lane as lane
import vibe_native_job as native
import vibe_native_visual_lane as visual
from fish import dolphin_ventral_texture_repair as maker
from fish import vibe_dolphin_texture_transfer as tt
BASE_KEY="230dfd16514041250ba698551dfe6793570dfab0cd715b0b8924a97a188e04a4"
BASE_JOB="8687c5d58416a0b483ee3b280bebadbb39f88f5017f9600faf7607a6a47e58ae"
PRIOR_VISUAL_NAME="vibe-native-visual-902de054816e2bb84d142118ac70cce3eed8210b9edbda354824d39b2d31f01c.json"
PRIOR_VISUAL_SHA="af51c1ab953211ae3d4d681d380e0d5cf40fda14843e612123713f80181a7225"
RECIPE="godot-games/sea-ledger/tools/fish/dolphin_ventral_texture_repair.py"
def sha(p):return native.digest(p)
def planned_key(commit):
    files={"parent":"tools/fish/references/dolphin_reference.png","ventral":"tools/fish/references/dolphin_ventral_reference.png",
        "semantic":"tools/fish/evidence/dolphin_source_semantic_receipt.json","recipe":"tools/fish/dolphin_ventral_texture_repair.py"}
    ids={}
    for k,r in files.items():
        p=GAME/r
        if p.is_symlink() or not p.is_file():raise ValueError("exact texture repair input absent")
        blob=lane.git("hash-object","--no-filters",str(p))
        if blob!=lane.git("rev-parse",commit+":"+p.relative_to(lane.ROOT).as_posix()):raise ValueError("uncommitted repair source")
        ids[k]={"sha256":sha(p),"git_blob":blob,"path":r}
    if ids["parent"]["sha256"]!=maker.PARENT or ids["ventral"]["sha256"]!=maker.VENTRAL or ids["semantic"]["sha256"]!=maker.SEMANTIC or ids["recipe"]["sha256"]!=sha(Path(maker.__file__)):raise ValueError("exact repair source identity changed")
    identity={"schema":"sea-ledger-dolphin-ventral-texture-stage-v1","species":"dolphin","candidate_only":True,"recipe_sources":ids,
        "baseline_glb_sha256":maker.BASE,"prior_native_ventral_color_sha256":maker.OLD_RENDER}
    return hashlib.sha256(json.dumps(identity,sort_keys=True,separators=(",",":")).encode()).hexdigest(),identity
def stage(plan_path,out,repo):
    doc=lane.plan_read(plan_path);out=lane.external(out);out.mkdir(exist_ok=False);commit=doc["source_commit"]
    rows=[r for r in doc["rows"] if r["species"]=="dolphin" and r["source_sha256"]==maker.PARENT]
    registered=next((x for x in doc.get("discovery",[]) if x.get("species")=="dolphin" and x.get("status") in ("SKIP_REGISTERED_EXACT","HOLD_REGISTERED_REVISION_REQUIRED")),None)
    result={"status":"NO_EXACT_DOLPHIN_REPAIR_SOURCE","production_activation":False}
    if registered is not None:
        result={"status":registered["status"],"reason":registered.get("reason"),"existing_runtime_preserved":True,"production_activation":False}
    if len(rows)==1:
        r=rows[0]
        try:
            k,identity=planned_key(commit);name="vibe-native-v2-"+k+".json"
            downstream={**r,"key":k,"terminal_name":name}
            inv=lane.release_inventory(repo)
            if name in inv:
                p=out/"existing_terminal.json";old=visual.remote_json(repo,inv[name],p)
                if not lane.terminal_valid(downstream,p) or old.get("status")!="REVIEW_HOLD" or any(not lane.matches_remote(inv.get(f["name"],{}),f) for f in old["artifacts"]):raise ValueError("existing immutable texture repair terminal invalid")
                result={"status":"SKIP_PERSISTED_EXACT_TEXTURE_REPAIR","key":k,"production_activation":False}
            else:
                base_name="vibe-native-v2-"+BASE_KEY+".json"
                if base_name not in inv:raise ValueError("exact original native terminal missing")
                t=visual.remote_json(repo,inv[base_name],out/"baseline_terminal.json")
                if not lane.terminal_valid({**r,"key":BASE_KEY},out/"baseline_terminal.json") or t.get("job_receipt_sha256")!=BASE_JOB:raise ValueError("exact V4 native terminal changed")
                a=next(f for f in t["artifacts"] if f["sha256"]==BASE_JOB)
                visual.download(repo,a,inv[a["name"]],out/"baseline_job.json");j=native.read_json(out/"baseline_job.json")
                if sha(out/"baseline_job.json")!=BASE_JOB or j.get("reference_sha256")!=maker.PARENT or j.get("production_activation") is not False or j.get("visual_approval") is not False:raise ValueError("exact baseline job lineage mismatch")
                original_rows={x["lod"]:x for x in j["outputs"] if x.get("candidate","").endswith(".glb")}
                if set(original_rows)!={"pc","mobile"} or any(original_rows[lod]["sha256"]!=maker.BASE[lod] for lod in maker.BASE):raise ValueError("exact baseline output lineage changed")
                total=0
                for lod,digest in maker.BASE.items():
                    f=next(f for f in t["artifacts"] if f["sha256"]==digest and f["name"].endswith(".glb"))
                    if total+f["bytes"]>5*1024*1024:raise ValueError("baseline intake cap")
                    visual.download(repo,f,inv[f["name"]],out/(lod+".glb"));total+=f["bytes"]
                p=next(f for f in t["artifacts"] if f.get("source_artifact","").endswith("/pc/receipt.json"))
                visual.download(repo,p,inv[p["name"]],out/"baseline_producer.json")
                producer=native.read_json(out/"baseline_producer.json")
                if producer.get("source_sha256")!=maker.PARENT or len(producer.get("panel_bounds",[]))!=3:raise ValueError("exact baseline original panel proof missing")
                if PRIOR_VISUAL_NAME not in inv or inv[PRIOR_VISUAL_NAME].get("digest")!="sha256:"+PRIOR_VISUAL_SHA:raise ValueError("exact prior native ventral visual terminal unavailable")
                v=visual.remote_json(repo,inv[PRIOR_VISUAL_NAME],out/"prior_visual.json")
                if sha(out/"prior_visual.json")!=PRIOR_VISUAL_SHA:raise ValueError("prior visual exact receipt changed")
                if (v.get("native_key")!=BASE_KEY or v.get("species")!="dolphin" or v.get("source_sha256")!=maker.PARENT or v.get("candidate_sha256")!=maker.BASE["pc"]
                    or v.get("native_job_receipt_sha256")!=BASE_JOB or v.get("native_renderer_capture") is not True or v.get("native_render_verified") is not True
                    or v.get("production_activation") is not False or v.get("visual_approval") is not False):raise ValueError("prior exact actual native visual receipt mismatch")
                f=next(f for f in v["artifacts"] if f.get("kind")=="native_color_frame" and f.get("source_artifact")=="ventral" and f["sha256"]==maker.OLD_RENDER)
                visual.download(repo,f,inv[f["name"]],out/"prior_ventral.png")
                # Existing committed producer executes locally without any API token.
                tokens={k:os.environ.pop(k,None) for k in ("GH_TOKEN","GITHUB_TOKEN")}
                try:
                    staged=maker.stage_existing(GAME,commit,out/"pc.glb",out/"mobile.glb",out/"prior_ventral.png",out/"repair")
                finally:
                    for n,val in tokens.items():
                        if val is not None:os.environ[n]=val
                folder=out/"repair"/k;receipt=folder/"receipt.json"
                if (staged.get("repair_key")!=k or staged.get("identity")!=identity or staged.get("source_commit")!=commit or staged.get("source_sha256")!=maker.PARENT
                    or staged.get("stage_manifest_sha256")!=sha(receipt) or staged.get("status")!="REVIEW_HOLD" or staged.get("texture_only_motion_transfer_candidate") is not True
                    or staged.get("technical_motion_verified") is not False or staged.get("native_43_motion_proof",{}).get("status")!="NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING"
                    or any(staged.get(f) is not False for f in ("visual_approval","production_activation","native_render_verified"))):raise ValueError("exact texture stage proof mismatch")
                # Original producer receipt supplies only unchanged source panel bounds,
                # not a new model approval. Keep it first for existing visual lookup.
                outputs=[{"candidate":"baseline/pc/receipt.json","sha256":sha(out/"baseline_producer.json"),"artifact_kind":"source_panel_proof"}]
                paths=[("baseline/pc/receipt.json",out/"baseline_producer.json",outputs[0]["sha256"])]
                for x in staged["outputs"]:
                    rel=x["candidate"];p=native.within(folder,rel);digest=sha(p)
                    if digest!=x["sha256"]:raise ValueError("staged output bytes changed")
                    if x.get("lod"):
                        lod=x["lod"];a=native.actual_glb(p);old=original_rows[lod]
                        if (a["triangles"]!=old["triangles"] or a["joints"]!=old["joints"] or a["clips"]!=old["clips"] or a["topology"]!=old["topology"]):raise ValueError("non-texture geometry topology changed")
                        comparison=tt.compare(out/(lod+".glb"),p)
                        outputs.append({**a,"candidate":rel,"lod":lod,"technical_status":"NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING","texture_comparison":comparison})
                    else:outputs.append({"candidate":rel,"sha256":digest,"artifact_kind":"proof"})
                    paths.append((rel,p,digest))
                report={"schema":"sea-ledger-godot-vibe-job-receipt-v1","source_commit":commit,"reference_sha256":maker.PARENT,"recipe_family":"cetacean","recipe":RECIPE,
                    "recipe_source_sha256":identity["recipe_sources"]["recipe"]["sha256"],"implementation_sha256":identity["recipe_sources"]["recipe"]["sha256"],
                    "job_sha256":sha(plan_path.parent/r["job"]),"baseline_job_receipt_sha256":BASE_JOB,"status":"REVIEW_HOLD","reason":staged["reason"],"stage_manifest":"receipt.json","stage_manifest_sha256":sha(receipt),
                    "texture_only_motion_transfer_candidate":True,"technical_motion_verified":False,"native_43_motion_proof":staged["native_43_motion_proof"],
                    "outputs":outputs,"retry_same_identity":False,"visual_approval":False,"production_activation":False,"native_render_verified":False}
                job_path=out/"job_receipt.json";lane.dump(job_path,report)
                upload=out/"publication";upload.mkdir();art=[];size=0
                for rel,p,digest in [("job_receipt.json",job_path,sha(job_path))]+paths:
                    size+=p.stat().st_size
                    if size>lane.durable_cap("dolphin"):raise ValueError("texture-only artifact cap")
                    art.append(lane.collect_blob(upload,p,digest,"job_receipt" if rel=="job_receipt.json" else "candidate_or_proof",rel))
                terminal={"schema":lane.SCHEMA,"key":k,"source_sha256":maker.PARENT,"species":"dolphin","source_commit":commit,
                    "status":"REVIEW_HOLD","job_receipt_sha256":sha(job_path),"candidate_sha256s":[x["sha256"] for x in outputs],
                    "artifacts":art,"reason":report["reason"],"adoption":lane.adoption_decision(report),"production_activation":False,"visual_approval":False}
                p=upload/name;lane.dump(p,terminal)
                if not lane.terminal_valid(downstream,p):raise ValueError("invalid exact texture candidate terminal")
                lane.upload(upload,repo)
                result={"status":"PERSISTED_TEXTURE_ONLY_CANDIDATE","key":k,"production_activation":False}
            doc["rows"]=[downstream if x==r else x for x in doc["rows"]]
        except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
            result={"status":"HOLD","reason":str(e)[:220],"production_activation":False}
    lane.dump(plan_path.parent/"downstream_plan.json",doc)
    return result
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--plan",type=Path,required=True);p.add_argument("--out",type=Path,required=True);p.add_argument("--repo",required=True)
    a=p.parse_args();print(json.dumps(stage(a.plan,a.out,a.repo),sort_keys=True))
