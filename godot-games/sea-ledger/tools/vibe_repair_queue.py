#!/usr/bin/env python3
"""Translate a measured existing Vibe outcome into one safe changed-input repair job.

Uses the common batch history, native dispatcher and existing outfit recipe only.
No producer execution, model training, paid services, production activation or live game writes.
HOLD is terminal until a genuine changed, committed recipe/input is available.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile

import vibe_native_batch as batch
import vibe_native_job as native

ROOT=native.ROOT
GAME=native.GAME
RECIPE="tools/people/active_garment_female_sailor.py"
SCOPE="tools/vibe_repair_queue.py"
MATERIALS={"linen","leather","satin","wool","velvet","brocade"}
MAPS=("dif","nor","rou")
PLAN_SCHEMA="sea-ledger-vibe-repair-plan-v1"
SHA256=re.compile(r"[0-9a-f]{64}")


def hold(reason,**extra):
    return {"status":"HOLD","reason":reason,"production_activation":False,"visual_approval":False,**extra}


def completed_context(history,relative):
    """A completed exact job receipt must belong to the existing hash-chained history."""
    if history.is_relative_to(ROOT.resolve()) or Path(relative).is_absolute():
        raise ValueError("external history and relative receipt required")
    p=native.within(history,relative)
    events=batch.history_read(history/"history.jsonl")
    if not events:raise ValueError("existing batch history required")
    matches=[e for e in events if e.get("event")=="completed" and e.get("job_receipt")==p.relative_to(history).as_posix()]
    if len(matches)!=1:raise ValueError("exact completed receipt not found")
    event=matches[0]
    scheduled=[e for e in events if e.get("event")=="scheduled" and e.get("run")==event["run"] and e.get("index")==event["index"]]
    if len(scheduled)!=1:raise ValueError("missing exact scheduled recipe identity")
    scheduled=scheduled[0];prior=scheduled["recipe_identity"]
    if (scheduled.get("key")!=event.get("key") or batch.h(batch.encoded(prior))!=event["key"]):
        raise ValueError("prior recipe identity mismatch")
    stage,receipt=batch.event_receipt(history,event)
    if (receipt.get("job_sha256")!=scheduled.get("job_sha256") or
        receipt.get("status")!=event.get("status") or receipt.get("schema")!="sea-ledger-godot-vibe-job-receipt-v1"):
        raise ValueError("prior job receipt does not match schedule")
    if receipt.get("outputs") and not batch.reusable_artifacts(stage,receipt):
        raise ValueError("prior produced artifact bytes no longer verify")
    rows=[]
    if prior.get("kind")=="active_outfit" and receipt.get("stage_manifest"):
        manifest_path=native.within(stage,receipt["stage_manifest"])
        if native.digest(manifest_path)!=receipt.get("stage_manifest_sha256"):
            raise ValueError("changed prior outfit stage manifest")
        manifest=native.read_json(manifest_path)
        if (manifest.get("source_sha256")!=prior.get("runtime_sha256") or
            manifest.get("route_source_sha256")!=prior.get("recipe_files",{}).get("scripts/human.gd") or
            manifest.get("outfit")!=prior.get("outfit") or manifest.get("requested_sex")!=prior.get("sex") or
            manifest.get("stage_only") is not True or manifest.get("automatic_game_activation") is not False or
            receipt.get("slot_scope_sha256")!=prior.get("slot_scope_sha256")):
            raise ValueError("prior outfit stage identity mismatch")
        rows=manifest.get("pieces",[])
        if (not isinstance(rows,list) or not rows or len(rows)>64
            or any(not isinstance(r,dict) or not isinstance(r.get("status"),str) for r in rows)):
            raise ValueError("invalid prior garment part list")
        if not receipt.get("outputs") and any(r.get("files") or r.get("status")=="READY_NATIVE_REVIEW" for r in rows):
            raise ValueError("prior receipt omits candidate parts")
    # Never repair a superseded outcome for the same logical slot, even if
    # caller presents a formerly valid receipt.
    def slot(k):
        return (k.get("kind"),k.get("species"),k.get("sex"),k.get("outfit"),k.get("runtime_path"))
    scheduled_by={(e["run"],e["index"]):e for e in events if e.get("event")=="scheduled"}
    for e in events:
        if e.get("event")!="completed" or e["sequence"]<=event["sequence"]:continue
        s=scheduled_by.get((e["run"],e["index"]))
        if s and slot(s.get("recipe_identity",{}))==slot(prior):
            raise ValueError("prior outcome superseded by a newer measured job")
    return event,prior,receipt,rows,events


def existing_recipe_supports_model(key):
    """This exact existing baker explicitly binds accepted model SHA per sex."""
    path=GAME/RECIPE
    if not path.is_file() or native.digest(path)!=key.get("recipe_files",{}).get(RECIPE):
        return False
    src=path.read_text(encoding="utf-8")
    m=re.search(r"expected\s*=\s*\{'m':'([0-9a-f]{64})','f':'([0-9a-f]{64})'\}\[sex\]",src)
    return bool(m and key.get("runtime_sha256")==m.group(2 if key.get("sex")=="f" else 1))


def exact_uv_identity(raw,part):
    """Read original committed UV bytes only. Nothing is rebuilt or rewritten."""
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):
        raise ValueError("invalid committed original GLB")
    n,tag=struct.unpack_from("<I4s",raw,12)
    if tag!=b"JSON" or n>len(raw)-28:raise ValueError("invalid GLB document")
    doc=json.loads(raw[20:20+n]);size,tag=struct.unpack_from("<I4s",raw,n+20)
    data=raw[n+28:]
    if tag!=b"BIN\0" or size!=len(data):raise ValueError("invalid GLB binary")
    nodes=[x for x in doc["nodes"] if x.get("name")==part and "mesh" in x]
    if not nodes:return None
    if len(nodes)!=1:raise ValueError("ambiguous original garment part")
    prims=doc["meshes"][nodes[0]["mesh"]]["primitives"]
    if len(prims)!=1:raise ValueError("unsupported multi-surface garment")
    a=doc["accessors"][prims[0]["attributes"]["TEXCOORD_0"]];v=doc["bufferViews"][a["bufferView"]]
    if a["componentType"]!=5126 or a["type"]!="VEC2" or "sparse" in a or v.get("byteStride",8)!=8:
        raise ValueError("unsupported packed UV accessor")
    off=v.get("byteOffset",0)+a.get("byteOffset",0);count=a["count"]
    if count<3 or off<0 or off+count*8>len(data):raise ValueError("invalid UV accessor range")
    raw_uv=data[off:off+count*8]
    return {"uv_count":count,"uv_sha256":hashlib.sha256(raw_uv).hexdigest()}


def changed_committed_uv(prior,current,receipt,part,missing=False):
    """A changed approved existing body can be remeasured; no automatic UV rechart."""
    path=prior.get("runtime_path")
    if (path!=current.get("runtime_path") or not isinstance(path,str) or
        not re.fullmatch(r"res://assets/people/human_[mf]\.glb",path) or
        prior.get("runtime_sha256")==current.get("runtime_sha256")):
        return None
    commit=receipt.get("source_commit","")
    if not isinstance(commit,str) or not re.fullmatch(r"[0-9a-f]{40}",commit):return None
    relative=path.removeprefix("res://")
    # No intentional model download to investigate a repair. If old source is
    # not available in the existing checkout, keep HOLD for missing evidence.
    env={**os.environ,"GIT_NO_LAZY_FETCH":"1","GIT_TERMINAL_PROMPT":"0"}
    try:
        old=subprocess.run(["git","-c","protocol.allow=never","-c","protocol.https.allow=never",
                            "-c","protocol.http.allow=never","-c","protocol.ssh.allow=never",
                            "-c","protocol.file.allow=never","-C",str(ROOT),"show",
                            commit+":godot-games/sea-ledger/"+relative],
                           env=env,capture_output=True,timeout=15,check=True).stdout
        new=(GAME/relative).read_bytes()
        if (hashlib.sha256(old).hexdigest()!=prior["runtime_sha256"] or
            hashlib.sha256(new).hexdigest()!=current["runtime_sha256"]):return None
        a=exact_uv_identity(old,part);b=exact_uv_identity(new,part)
        if b is None or a==b or (missing and a is not None) or (not missing and a is None):return None
        return {"previous_uv":a,"current_uv":b}
    except (OSError,ValueError,KeyError,IndexError,struct.error,subprocess.SubprocessError):
        return None


def measured_outfit_decision(prior,current,receipt,rows):
    """Only specific measured defects and changed exact supported inputs can queue."""
    if prior.get("kind")!="active_outfit" or current.get("kind")!="active_outfit":
        return hold("NO_PROVEN_CHANGED_SPECIALIST_REPAIR")
    if any(prior.get(k)!=current.get(k) for k in ("sex","outfit","runtime_path")):
        return hold("CANDIDATE_IS_DIFFERENT_EXISTING_ROLE")
    old_files=prior.get("recipe_files",{});new_files=current.get("recipe_files",{})
    if not existing_recipe_supports_model(current):
        return hold("CURRENT_EXISTING_OUTFIT_RECIPE_DOES_NOT_EXPLICITLY_SUPPORT_MODEL")
    changed_model=prior.get("runtime_sha256")!=current.get("runtime_sha256")
    if receipt.get("reason")=="recipe timeout; owned subprocess tree stopped":
        # This exact native subprocess timeout is measured, but not a proof
        # that retrying unchanged work or increasing unrecorded budget helps.
        begin=receipt.get("began_unix");end=receipt.get("finished_unix")
        if not isinstance(begin,(int,float)) or not isinstance(end,(int,float)) or not end>begin:
            return hold("TIMEOUT_MEASUREMENT_UNAVAILABLE")
        if old_files.get(RECIPE)==new_files.get(RECIPE) or not new_files.get(RECIPE):
            return hold("MEASURED_TIMEOUT_WAIT_FOR_CHANGED_EXISTING_RECIPE")
        return {"status":"QUEUE_CHANGED_RECIPE","reasons":[{"reason":"MEASURED_TIMEOUT_CHANGED_COMMITTED_RECIPE","elapsed_s":end-begin}]}
    if not rows:return hold("NO_VERIFIED_MEASURED_GARMENT_DEFECT")
    changes=[];blocked=[]
    for row in rows:
        status=row.get("status","");part=row.get("piece","");kind=row.get("material","")
        if not status.startswith("HOLD_"):continue
        if status=="HOLD_OVERLAPPING_UV_KEEP_ORIGINAL":
            conflicts=row.get("overlap_conflict_pixels");occupied=row.get("occupied_pixels")
            if not isinstance(conflicts,int) or not isinstance(occupied,int) or not 0<conflicts<=occupied:
                blocked.append({"piece":part,"reason":"UV_OVERLAP_MEASUREMENT_UNAVAILABLE"});continue
            proof=changed_committed_uv(prior,current,receipt,part)
            if proof:
                changes.append({"piece":part,"reason":"REMEASURE_CHANGED_COMMITTED_UV","previous_conflicts":conflicts,**proof})
            else:
                blocked.append({"piece":part,"reason":"UV_RECHART_REQUIRED_NO_CHANGED_VERIFIED_UV","conflicts":conflicts,"occupied":occupied})
        elif status in ("HOLD_INVALID_UV_KEEP_ORIGINAL","HOLD_EMPTY_UV_KEEP_ORIGINAL","HOLD_NO_EXISTING_MESH_KEEP_ORIGINAL"):
            proof=changed_committed_uv(prior,current,receipt,part,missing=status=="HOLD_NO_EXISTING_MESH_KEEP_ORIGINAL")
            if proof:changes.append({"piece":part,"reason":"REMEASURE_CHANGED_COMMITTED_ORIGINAL_MESH_UV",**proof})
            else:blocked.append({"piece":part,"reason":"MISSING_CHANGED_COMMITTED_MESH_OR_UV"})
        elif status=="HOLD_UNSUPPORTED_OR_MISSING_MATERIAL_KEEP_ORIGINAL" and kind in MATERIALS:
            keys=["assets/people/tex/fab_"+kind+"_"+m+".jpg" for m in MAPS]
            if (all(k in old_files for k in keys) and any(old_files[k] is None for k in keys)
                and all(isinstance(new_files.get(k),str) and SHA256.fullmatch(new_files[k]) for k in keys)):
                changes.append({"piece":part,"reason":"EXACT_COMMITTED_MATERIAL_TRIPLET_RESTORED","material":kind})
            else:blocked.append({"piece":part,"reason":"MISSING_VERIFIED_CHANGED_MATERIAL_TRIPLET"})
        elif status=="HOLD_DECLARED_ROUTE_FILES_UNAVAILABLE":
            blocked.append({"piece":part,"reason":"EXISTING_DECLARED_ROUTE_FILE_RESTORE_REQUIRED_NOT_REBAKE"})
        elif status=="HOLD_RECIPE_FAILURE_KEEP_ORIGINAL":
            blocked.append({"piece":part,"reason":"PART_RECIPE_ERROR_NOT_MEASURED_CAUSE","error":row.get("reason")})
        else:
            blocked.append({"piece":part,"reason":"NO_PROVEN_EXISTING_REPAIR_FOR_PART","status":status})
    # Existing outfit recipe operates on the whole role. Do not re-run the same
    # apron failure while repairing an unrelated missing material or re-bake
    # unchanged READY triplets; a future part-selective specialist can improve it.
    if blocked:return hold("WHOLE_ROLE_RETRY_WOULD_REPEAT_UNRESOLVED_DEFECT",blocked=blocked,eligible=changes)
    if not changes:return hold("NO_VERIFIED_CHANGED_MEASURED_DEFECT")
    if receipt.get("outputs") and not changed_model:
        return hold("PART_SCOPED_REPAIR_REQUIRED_TO_PRESERVE_EXISTING_STAGED_MAPS",eligible=changes)
    return {"status":"QUEUE_CHANGED_RECIPE","reasons":changes}


def plan_store(history,event,prior,current,job_path,raw,decision,source_commit):
    """One standard queue per measured outcome; no separate history/producer."""
    root=history/"repair_plans"
    if root.is_symlink() or not root.resolve().is_relative_to(history):raise ValueError("repair output escapes history")
    root.mkdir(exist_ok=True)
    parent=event["event_sha256"]
    if not SHA256.fullmatch(parent):raise ValueError("invalid parent event identity")
    existing=[]
    for p in root.glob("*/repair_plan.json"):
        if p.is_symlink() or p.parent.is_symlink():raise ValueError("invalid existing repair plan path")
        r=native.read_json(p)
        if (r.get("schema")!=PLAN_SCHEMA or r.get("parent_event_sha256")!=p.parent.name or
            r.get("production_activation") is not False or r.get("visual_approval") is not False or
            batch.h(batch.encoded(r.get("candidate_recipe_identity")))!=r.get("candidate_key") or
            not re.fullmatch(r"[0-9a-f]{40}",str(r.get("source_commit",""))) or
            native.digest(native.within(p.parent,"job.json"))!=r.get("job_sha256") or
            native.digest(native.within(p.parent,"repair_queue.json"))!=r.get("queue_sha256")):
            raise ValueError("existing repair plan changed; preserve history")
        existing.append(r)
    if any(r["candidate_key"]==event["key"] for r in existing):
        return hold("AUTO_REPAIR_LINEAGE_LIMIT_RETAIN_ORIGINAL")
    planned=[r for r in existing if r["parent_event_sha256"]==parent]
    if planned:
        return {"status":"REPAIR_QUEUE_ALREADY_PLANNED","queue":str(root/parent/"repair_queue.json"),
                "source_commit":planned[0]["source_commit"],"candidate_key":planned[0]["candidate_key"],
                "production_activation":False,"visual_approval":False}
    lock=root/(parent+".lock")
    try:lock.mkdir()
    except FileExistsError:return hold("REPAIR_PLAN_ALREADY_RUNNING_OR_INTERRUPTED")
    try:
        dest=root/parent
        if dest.exists():raise ValueError("partial repair plan exists; do not overwrite")
        if job_path.read_bytes()!=raw:raise ValueError("candidate job changed after validation")
        with tempfile.TemporaryDirectory(prefix=".repair-",dir=root) as tmp:
            d=Path(tmp);(d/"job.json").write_bytes(raw)
            # active_outfit is deliberately path-free; exact byte copy retains
            # the explicitly supplied job identity in standard queue format.
            (d/"repair_queue.json").write_text(json.dumps({"schema":batch.QUEUE_SCHEMA,"jobs":[{"job":"job.json"}]},indent=2)+"\n",encoding="utf-8")
            result={"schema":PLAN_SCHEMA,"status":"REPAIR_QUEUED","parent_event_sha256":parent,
                    "parent_key":event["key"],"candidate_key":batch.h(batch.encoded(current)),
                    "candidate_recipe_identity":current,"source_commit":source_commit,
                    "execution_scope":"Run existing common batch only on this verified source commit and candidate identity",
                    "job_sha256":native.digest(d/"job.json"),
                    "queue_sha256":native.digest(d/"repair_queue.json"),"reasons":decision["reasons"],
                    "production_activation":False,"visual_approval":False,"automatic_repair_attempt_limit":1}
            (d/"repair_plan.json").write_text(json.dumps(result,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
            os.replace(d,dest)
        return {**result,"queue":str(dest/"repair_queue.json")}
    finally:lock.rmdir()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--history-dir",required=True,type=Path)
    p.add_argument("--prior-receipt",required=True,help="relative completed job receipt in existing history")
    p.add_argument("--candidate-queue",required=True,type=Path,help="existing explicit common Vibe input queue")
    a=p.parse_args()
    try:
        history=a.history_dir.resolve();event,prior,receipt,rows,events=completed_context(history,a.prior_receipt)
        if prior.get("kind")!="active_outfit":
            # Existing native avian/fish measured retry machinery is unchanged;
            # no generalized unseen anatomy / missing-reference repair is asserted.
            measured=sorted({str(x) for r in receipt.get("outputs",[]) for x in r.get("measured_issues",[])})
            result=hold("NO_PROVEN_CHANGED_SPECIALIST_REPAIR_USE_EXISTING_CATEGORY_PRODUCER",measured_issues=measured)
        else:
            commit=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
            # The adapter itself must be exact committed source.
            from vibe_active_stage import tracked
            if not tracked(commit,"godot-games/sea-ledger/"+SCOPE,Path(__file__).read_bytes()):
                raise ValueError("uncommitted repair queue adapter")
            q=a.candidate_queue.resolve();queue=native.read_json(q);jobs=queue.get("jobs",[])
            if queue.get("schema")!=batch.QUEUE_SCHEMA or not isinstance(jobs,list) or not 1<=len(jobs)<=batch.MAX_JOBS:
                raise ValueError("existing bounded common queue required")
            decisions=[];result=None
            attempted={e.get("key") for e in events if e.get("event")=="completed"}
            for entry in jobs:
                jp=(q.parent/str(entry["job"])).resolve()
                try:
                    raw=jp.read_bytes();job=json.loads(raw)
                    if not isinstance(job,dict) or job.get("kind")!="active_outfit":continue
                    k,current=batch.job_key(job,jp,commit)
                    if batch.h(batch.encoded(current))!=k:raise ValueError("current recipe identity mismatch")
                    if any(prior.get(x)!=current.get(x) for x in ("sex","outfit","runtime_path")):continue
                    if k in attempted:
                        decisions.append(hold("IDENTICAL_OR_ALREADY_MEASURED_RECIPE_NO_RETRY",candidate_key=k));continue
                    d=measured_outfit_decision(prior,current,receipt,rows);decisions.append(d)
                    if d["status"]=="QUEUE_CHANGED_RECIPE":
                        if batch.job_key(job,jp,commit)[0]!=k or jp.read_bytes()!=raw:
                            raise ValueError("candidate exact source changed during plan")
                        result=plan_store(history,event,prior,current,jp,raw,d,commit)
                        break
                except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as error:
                    decisions.append(hold("CANDIDATE_NOT_CURRENTLY_VERIFIED",detail=str(error)[:300]))
            if result is None:result=hold("NO_ELIGIBLE_CHANGED_REPAIR_IN_EXISTING_QUEUE",decisions=decisions)
        print(json.dumps(result,indent=2,ensure_ascii=False))
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        print(json.dumps(hold("REPAIR_INPUT_NOT_VERIFIED",detail=str(e)[:500]),ensure_ascii=False))


if __name__=="__main__":main()
