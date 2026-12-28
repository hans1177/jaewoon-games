#!/usr/bin/env python3
"""Plan actual Godot active slots into the existing bounded Vibe batch. External review staging only."""
import argparse
import collections
import json
from pathlib import Path, PurePosixPath
import subprocess
import re
import sys
import uuid
import vibe_active_stage as active
import vibe_native_batch as batch
import vibe_native_job as native

SCHEMA="sea-ledger-godot-active-management-v1"
REVIEW_SCHEMA="sea-ledger-native-active-material-review-v1"
MAX_SLOTS=64
MAX_RETRY=2

def write_json(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    with path.open("x",encoding="utf-8") as f:
        f.write(json.dumps(value,ensure_ascii=False,sort_keys=True,indent=2)+"\n")

def committed_review(commit,path):
    if not path:return {}
    rel=PurePosixPath(path)
    prefix=("godot-games","sea-ledger","data","native_vibe_review")
    if rel.parts[:4]!=prefix or len(rel.parts)!=5 or rel.suffix!=".json" or ".." in rel.parts:
        raise ValueError("review must be an exact committed native_vibe_review JSON")
    raw=active.git_bytes(commit,rel.as_posix())
    if not raw:raise ValueError("review file is not committed at current head")
    record=json.loads(raw)
    if record.get("schema")!=REVIEW_SCHEMA or not isinstance(record.get("entries"),list):
        raise ValueError("direct-material accepted-review schema required")
    rows={}
    for row in record["entries"]:
        p=row.get("runtime_path")
        if not isinstance(p,str) or p in rows:raise ValueError("duplicate/invalid review slot")
        rows[p]=row
    return rows

def evidence_valid(commit,row):
    if row.get("verdict")!="APPROVED" or row.get("reviewer") not in ("owner","director") or row.get("native_scope")!="actual_game_context" or not str(row.get("native_engine","")).startswith("4.3"):
        return False
    hashes={}
    for name in ("pc_before","pc_after","mobile_before","mobile_after"):
        e=row.get("evidence",{}).get(name,{})
        p=PurePosixPath(str(e.get("path","")))
        if p.parts[:2]!=("godot-games","sea-ledger") or ".." in p.parts or p.suffix.lower() not in (".png",".jpg",".jpeg",".webp"):
            return False
        raw=active.git_bytes(commit,p.as_posix())
        if not raw or active.sha(raw)!=e.get("sha256"):return False
        if not (raw.startswith(b"\x89PNG\r\n\x1a\n") or raw.startswith(b"\xff\xd8\xff") or (raw.startswith(b"RIFF") and raw[8:12]==b"WEBP")):return False
        hashes[name]=active.sha(raw)
    return hashes["pc_before"]!=hashes["pc_after"] and hashes["mobile_before"]!=hashes["mobile_after"]

def verify_installed_recipe(commit):
    # Source-only developer command requires exact checked-in recipe bytes, not arbitrary scripts.
    paths=["godot-games/sea-ledger/tools/"+f for f in ("vibe_active_manage.py","vibe_active_stage.py","vibe_native_job.py","vibe_native_batch.py")]
    paths+=["tools/vibe_refine.py","tools/vibe_material_audit.py"]
    for rel in paths:
        p=native.ROOT/rel
        if not p.is_file() or not active.tracked(commit,rel,p.read_bytes()):
            raise ValueError("working recipe differs from committed source: "+rel)

def ledger_index(base):
    rows=batch.history_read(base/"history.jsonl")
    latest={};attempts=collections.Counter()
    for event in rows:
        if event.get("event")=="completed":
            latest[event["key"]]=event;attempts[event["key"]]+=1
    return latest,attempts

def prior_state(base,event,record):
    stage,r=batch.event_receipt(base,event)
    if r.get("runtime_path")!=record["runtime_path"] or r.get("slot_scope_sha256")!=record["slot_scope_sha256"]:
        return None
    if not batch.reusable_artifacts(stage,r):return None
    manifest=native.within(stage,r["stage_manifest"])
    if record.get("recipe")=="active_fish":
        if r.get("recipe_family")!="active_fish" or r.get("exact_reproduction") is not True or r.get("runtime_sha256")!=record["runtime_sha256"]:
            return None
        # Only an identical reproduction can terminate this route. No replacement proposal.
        return {"status":"NO_CHANGE","stage_status":"NO_CHANGE_EXACT_FISH_REPRODUCTION",
                "prior_receipt":event["job_receipt"],"prior_receipt_sha256":event["job_receipt_sha256"],
                "stage_manifest_sha256":native.digest(manifest),"candidate_sha256":record["runtime_sha256"]}
    m=native.read_json(manifest);rows=m.get("rows",[])
    if len(rows)!=1:raise ValueError("expected exact single-slot stage manifest")
    row=rows[0]
    if row.get("runtime_path")!=record["runtime_path"] or row.get("runtime_sha256")!=record["runtime_sha256"] or row.get("slot_scope_sha256")!=record["slot_scope_sha256"]:
        raise ValueError("history slot identity mismatch")
    info={"prior_receipt":event["job_receipt"],"prior_receipt_sha256":event["job_receipt_sha256"],
          "stage_manifest_sha256":native.digest(manifest),"stage_status":row["status"]}
    if row["status"]=="NO_CHANGE":return {**info,"status":"NO_CHANGE"}
    if row.get("status")!="REVIEW_ONLY" or row.get("geometry_rig_animation_unchanged") is not True:
        raise ValueError("non-material or unreviewed stage is not reusable")
    candidate=native.within(manifest.parent,row["candidate"])
    original=native.within(manifest.parent,row["original_copy"])
    if native.digest(original)!=record["runtime_sha256"] or native.digest(candidate)!=row["output_sha256"]:
        raise ValueError("candidate or retained original mismatch")
    return {**info,"status":"CANDIDATE_REVIEW_HOLD","candidate_sha256":row["output_sha256"],
            "candidate":candidate.relative_to(base).as_posix(),"original":original.relative_to(base).as_posix(),
            "source_git_blob":row["provenance"]["source_git_blob"]}

def replacement_proposal(commit,record,review):
    """Explicit accepted exact material candidate only; never touches game or assigns approval."""
    if record.get("status")!="CANDIDATE_REVIEW_HOLD" or not review:return None
    required=("runtime_path","runtime_sha256","slot_scope_sha256","candidate_sha256","stage_manifest_sha256")
    if any(review.get(k)!=record.get(k) for k in required) or not evidence_valid(commit,review):return None
    return {**{k:record[k] for k in required},"original":record["original"],"candidate":record["candidate"],
            "source_git_blob":record["source_git_blob"],"target_existing_runtime_path":record["runtime_path"],
            "reviewer":review["reviewer"],"status":"EXPLICIT_ACCEPTED_REPLACEMENT_PROPOSAL",
            "production_activation":False,"requires_existing_reviewed_integration":True}

def inventory(receipt,commit,base,run,soft_normal,max_slots,fish_refs=None):
    latest,attempts=ledger_index(base);records=[];jobs=[]
    counts=collections.Counter(r.get("runtime_path") for r in receipt["assets"] if isinstance(r,dict) and isinstance(r.get("runtime_path"),str))
    for i,row in enumerate(sorted(receipt["assets"],key=lambda r:str(r.get("runtime_path","")) if isinstance(r,dict) else "")):
        runtime=row.get("runtime_path") if isinstance(row,dict) else None
        rec={"runtime_path":runtime,"status":"HOLD","production_activation":False}
        records.append(rec)
        try:
            if not isinstance(row,dict) or not isinstance(runtime,str) or counts[runtime]!=1:raise ValueError("malformed or duplicated runtime slot")
            rel,path,raw,visible=active.slot_scope(row)
            rec.update(runtime_sha256=active.sha(raw),bytes=len(raw),observed_meshes=len(visible["meshes"]))
            if rel.parts[1]=="shared":
                rec.update(active.shared_review_status(commit,rel,raw),status="EXISTING_SHARED_SYNC_ONLY")
                continue
            fish_match=re.fullmatch(r"res://assets/animals/zoo_(herring|cod|mackerel|salmon|tuna|mahi)_original\.glb",runtime)
            job={"schema":native.SCHEMA,"platform":"godot","kind":"active_materials",
                 "active_receipt":"capture.json","active_receipt_sha256":native.digest(run/"capture.json"),
                 "active_runtime_path":runtime,"soft_normal_review":soft_normal}
            if fish_match and fish_refs:
                spec=fish_match.group(1);ref=fish_refs/(spec+"_reference.png")
                if not ref.is_file():raise ValueError("exact authorized original fish reference missing")
                job.update(kind="active_fish",species=spec,reference=str(ref.resolve()),reference_sha256=native.digest(ref),
                           reference_origin="generated_original",reference_review="approved_for_attempt",
                           reference_proof="Owner-selected exact original reference directory, verified against committed active fish recipe; reproduction only")
                rec.update(recipe="active_fish",source_git_blob=active.blob(raw))
            else:
                _,_,_,_,proof,scope=active.active_slot(receipt,commit,runtime)
                rec.update(slot_scope_sha256=scope,recipe="active_materials",source_git_blob=proof["source_git_blob"],
                           committed_provenance=proof["license_evidence"])
            jp=run/f"slot_{i:04d}.json";write_json(jp,job)
            key,identity=batch.job_key(job,jp,commit)
            rec.update(slot_scope_sha256=identity["slot_scope_sha256"],recipe_id=key,recipe_identity=identity,attempts=attempts[key])
            event=latest.get(key)
            if event:
                reused=prior_state(base,event,rec)
                if reused:
                    rec.update(reused,reused=True)
                    continue
            if attempts[key]>=(1 if job["kind"]=="active_fish" else MAX_RETRY):
                rec.update(reason="bounded exact attempts exhausted; changed source, observation or recipe required")
                continue
            if len(jobs)>=max_slots:
                rec.update(status="DEFERRED_NEXT_CYCLE",reason="bounded slot cap; next invocation prioritizes unfinished slots")
                continue
            rec.update(status="QUEUED",job=jp.name)
            jobs.append({"job":jp.name})
        except (ValueError,KeyError,TypeError,OSError,AssertionError) as e:
            rec["reason"]=str(e)[:350]
    return records,jobs

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    mode=ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--receipt",type=Path,help="actual active-use capture (existing route)")
    mode.add_argument("--original-art-receipt",type=Path,help="explicit original art intake (review-only or exact source reproduction)")
    mode.add_argument("--apply-plan",type=Path,help="existing exact manager result; disposable application only")
    ap.add_argument("--art-source",type=Path,help="exact review candidate WebP or canonical source reference")
    ap.add_argument("--art-raw",type=Path,help="exact original PNG for pending 2D card intake")
    ap.add_argument("--apply-disposable-root",type=Path,help="explicit detached external review checkout")
    ap.add_argument("--apply-runtime-path",help="one exact existing path for disposable application")
    ap.add_argument("--history-dir",type=Path,required=True)
    ap.add_argument("--workers",type=int,default=2)
    ap.add_argument("--timeout",type=int,default=900)
    ap.add_argument("--max-slots",type=int,default=64)
    ap.add_argument("--soft-normal-review",action="store_true")
    ap.add_argument("--fish-references",type=Path,help="optional authorized exact original fish-reference directory")
    ap.add_argument("--accepted-review",help="optional exact committed native_vibe_review record")
    ap.add_argument("--dry",action="store_true",help="inventory and queue plan only")
    args=ap.parse_args();base=args.history_dir.resolve()
    if base.is_relative_to(native.ROOT.resolve()) or not 1<=args.workers<=batch.MAX_WORKERS or not 1<=args.timeout<=900 or not 1<=args.max_slots<=MAX_SLOTS:
        raise SystemExit("external history, workers 1..4, timeout 1..900, slots 1..64 required")
    commit=subprocess.check_output(["git","-C",str(native.ROOT),"rev-parse","HEAD"],text=True).strip()
    if args.original_art_receipt or args.apply_plan:
        import vibe_art_bridge as art
        try:
            verify_installed_recipe(commit)
            rel="godot-games/sea-ledger/tools/vibe_art_bridge.py"
            if not active.tracked(commit,rel,(native.ROOT/rel).read_bytes()):
                raise ValueError("art bridge differs from committed source")
            if (base/"queue.lock").exists():raise ValueError("existing queue running/interrupted")
            ledger_index(base)
            if args.original_art_receipt:
                result=art.source_intake(args.original_art_receipt,args.art_source,args.art_raw,commit,base,
                                         args.workers,args.timeout,args.dry,args.apply_disposable_root)
            else:
                if args.dry or not args.accepted_review or not args.apply_disposable_root or not args.apply_runtime_path:
                    raise ValueError("explicit accepted review, target path and disposable checkout required")
                result=art.apply_existing(args.apply_plan,base,commit,committed_review(commit,args.accepted_review),
                                          args.apply_disposable_root,args.apply_runtime_path,prior_state,replacement_proposal)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            raise SystemExit("HOLD: "+str(e))
        print(json.dumps(result,ensure_ascii=False,indent=2))
        return
    if args.art_source or args.art_raw or args.apply_disposable_root or args.apply_runtime_path:
        raise SystemExit("HOLD: art/application options require explicit art or disposable mode")
    raw=args.receipt.read_bytes()
    if len(raw)>32*1024*1024:raise SystemExit("capture too large")
    receipt=json.loads(raw)
    try:
        active.validate_capture(receipt,commit)
        verify_installed_recipe(commit)
        review=committed_review(commit,args.accepted_review)
        if (base/"queue.lock").exists():raise ValueError("batch queue running/interrupted; do not bypass existing lock")
        ledger_index(base)
    except (ValueError,KeyError,TypeError,OSError) as e:
        raise SystemExit("HOLD: "+str(e))
    run=base/"inventory"/uuid.uuid4().hex;run.mkdir(parents=True)
    (run/"capture.json").write_bytes(raw)
    records,jobs=inventory(receipt,commit,base,run,args.soft_normal_review,args.max_slots,args.fish_references.resolve() if args.fish_references else None)
    plan={"schema":SCHEMA,"source_commit":commit,"capture_sha256":active.sha(raw),"workers":args.workers,"max_slots":args.max_slots,
          "dry":args.dry,"rows":records,"production_activation":False,"visual_approval":False}
    write_json(run/"inventory.json",plan)
    if jobs:
        write_json(run/"queue.json",{"schema":batch.QUEUE_SCHEMA,"jobs":jobs})
        if not args.dry:
            with (run/"batch.log").open("x",encoding="utf-8") as log:
                result=subprocess.run([sys.executable,str(native.GAME/"tools/vibe_native_batch.py"),"--queue",str(run/"queue.json"),
                         "--history-dir",str(base),"--workers",str(args.workers),"--timeout",str(args.timeout)],stdout=log,stderr=subprocess.STDOUT,check=False)
            plan["batch_exit"]=result.returncode
            if result.returncode!=0:
                plan["batch_status"]="HOLD_BATCH_REFUSED_SEE_LOG"
                for rec in records:
                    if rec["status"]=="QUEUED":rec.update(status="HOLD",reason="existing batch refused; see batch.log")
            else:
                latest,attempts=ledger_index(base)
                for rec in records:
                    if rec["status"]!="QUEUED":continue
                    key=rec["recipe_id"];event=latest.get(key);rec["attempts"]=attempts[key]
                    try:
                        reused=prior_state(base,event,rec) if event else None
                        if reused:rec.update(reused,reused=False)
                        else:rec.update(status="HOLD",reason="no verified candidate or NO_CHANGE; see immutable batch history")
                    except (OSError,ValueError,KeyError,TypeError) as e:rec.update(status="HOLD",reason=str(e)[:350])
    proposals=[]
    for rec in records:
        prop=replacement_proposal(commit,rec,review.get(rec["runtime_path"]) if isinstance(rec["runtime_path"],str) else None)
        if prop:proposals.append(prop)
    plan["replacement_proposals"]=proposals
    plan["counts"]=dict(collections.Counter(r["status"] for r in records))
    write_json(run/"result.json",plan)
    print(json.dumps({"run":run.relative_to(base).as_posix(),"counts":plan["counts"],"replacement_proposals":len(proposals),
                      "production_activation":False,"visual_approval":False,"dry":args.dry},ensure_ascii=False,indent=2))

if __name__=="__main__":main()
