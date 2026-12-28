#!/usr/bin/env python3
"""Opt-in original-art intake and exact disposable application for the existing Vibe manager.

Original art is not a native asset approval. Only the existing exact fish recipe is
currently connected; 2D cards and unsupported categories stay review-only.
"""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import stat
import subprocess
import sys
import tempfile
import uuid

import vibe_active_stage as active
import vibe_native_batch as batch
import vibe_native_job as native

ART_SCHEMA="sea-ledger-native-original-art-v1"
CARD_SCHEMA="sea-ledger-knowledge-art-review-v1"

def write_once(path, data):
    path.parent.mkdir(parents=True,exist_ok=True)
    with path.open("xb") as stream:
        stream.write(data);stream.flush();os.fsync(stream.fileno())

def json_once(path,value):
    write_once(path,(json.dumps(value,ensure_ascii=False,sort_keys=True,indent=2)+"\n").encode())

def git(root,*args):
    return subprocess.check_output(["git","-C",str(root),*args],text=True,stderr=subprocess.DEVNULL).strip()

def external(base):
    base=base.resolve()
    if base.is_relative_to(native.ROOT.resolve()) or base==native.ROOT.resolve():
        raise ValueError("external history/staging only")
    return base

def exact_input(path,limit=32*1024*1024):
    if not path.is_file() or path.is_symlink() or path.stat().st_size>limit:
        raise ValueError("input missing, symlink, or exceeds bounded size")
    return path.read_bytes()

def card_intake(art,raw,source,raw_source,commit,base):
    # Receipt comes from existing Concepts creator, not a visual approval.
    if (art.get("schema")!=CARD_SCHEMA or art.get("id")!="min_chalk"
        or art.get("decision")!="HOLD_REVIEW" or art.get("activation") is not False):
        raise ValueError("only exact pending reviewed-screen card receipt supported")
    proof=art.get("proof",{})
    if (proof.get("id")!="min_chalk" or proof.get("canonicalVerified") is not True
        or proof.get("asset404") is not True or proof.get("pendingReview") is not False
        or art.get("sourceRef")!=proof.get("sourceRef") or art.get("canonicalBlob")!=proof.get("canonicalBlob")):
        raise ValueError("invalid historical missing-card preflight")
    canonical=active.git_bytes(commit,"godot-games/sea-ledger/docs/ART_REQUESTS.json")
    if not canonical or active.blob(canonical)!=art.get("canonicalBlob"):
        raise ValueError("card canonical source changed; re-audit, no automatic placement")
    cards=json.loads(canonical).get("cards",[])
    exact=[x for x in cards if x.get("id")=="min_chalk" and x.get("field")=="Mineral"]
    if len(exact)!=1:raise ValueError("exact canonical Mineral card no longer missing-request subject")
    dest="godot-games/sea-ledger/assets/cards/min_chalk.webp"
    if active.git_bytes(commit,dest) is not None or (native.ROOT/dest).exists():
        return {"status":"HOLD_ALREADY_ACTIVE_ASSET","runtime_path":"res://assets/cards/min_chalk.webp","production_activation":False}
    if art.get("exposure")!={"raw":"NO","webp":"NO"}:
        raise ValueError("existing exposure screening not recorded for both exact outputs")
    meta=art.get("finalWebp",{});original=art.get("raw",{})
    for row,suffix in ((meta,".webp"),(original,".png")):
        if (not isinstance(row.get("assetId"),int) or row["assetId"]<=0 or not isinstance(row.get("bytes"),int)
            or not 0<row["bytes"]<=32*1024*1024 or not str(row.get("name","")).endswith(suffix)
            or not isinstance(row.get("sha256"),str) or len(row["sha256"])!=64):
            raise ValueError("invalid immutable release asset identity")
    data=exact_input(source);original_data=exact_input(raw_source)
    if active.sha(original_data)!=original["sha256"] or len(original_data)!=original["bytes"]:
        raise ValueError("original PNG bytes differ from exact release receipt")
    if active.sha(data)!=meta["sha256"] or len(data)!=meta["bytes"]:
        raise ValueError("candidate WebP bytes differ from exact release receipt")
    # Current authored card is 2D. Never infer mesh/reference approval or use as a 3D input.
    from PIL import Image
    from io import BytesIO
    with Image.open(BytesIO(original_data)) as image:
        if image.format!="PNG" or image.size!=(512,384):raise ValueError("not exact raw card image format")
        image.load()
    with Image.open(BytesIO(data)) as image:
        if image.format!="WEBP" or image.size!=(512,384) or image.mode!="RGB":
            raise ValueError("not exact opaque Mineral-card format")
        image.load()
    key=active.sha(batch.encoded({"id":"min_chalk","candidate_sha256":meta["sha256"],
                                   "raw_sha256":original["sha256"],"canonical_blob":art["canonicalBlob"]}))
    out=base/"original_art"/key
    if out.exists():
        if ((out/"receipt.json").read_bytes()!=raw or active.sha((out/"min_chalk.webp").read_bytes())!=meta["sha256"]
            or active.sha((out/"original.png").read_bytes())!=original["sha256"]):
            raise ValueError("existing review intake changed/conflicted; preserve")
        reused=True
    else:
        out.mkdir(parents=True)
        write_once(out/"receipt.json",raw);write_once(out/"min_chalk.webp",data);write_once(out/"original.png",original_data);reused=False
    return {"status":"HOLD_2D_CARD_REVIEW_ONLY","kind":"knowledge_card","id":"min_chalk",
            "candidate":str((out/"min_chalk.webp").relative_to(base)),"candidate_sha256":meta["sha256"],
            "original":str((out/"original.png").relative_to(base)),"original_sha256":original["sha256"],
            "reused":reused,"runtime_path":"res://assets/cards/min_chalk.webp","production_activation":False,
            "reason":"pending visual review; 2D authored art is not a 3D source, no new asset placement"}

def source_intake(art_path,art_source,art_raw,commit,base,workers,timeout,dry,disposable=None):
    raw=exact_input(art_path,2*1024*1024);art=json.loads(raw)
    if not isinstance(art,dict):raise ValueError("art receipt object required")
    if art.get("schema")==CARD_SCHEMA:
        if art_source is None or art_raw is None:raise ValueError("exact candidate WebP and raw PNG files required")
        if dry:return {"status":"HOLD_CARD_DRY_NO_INTAKE","production_activation":False}
        return card_intake(art,raw,art_source,art_raw,commit,base)
    if (art.get("schema")!=ART_SCHEMA or art.get("kind")!="original_3d_reference"
        or art.get("approval_basis")!="existing_exact_committed_recipe" or art.get("id") not in batch.FISH):
        return {"status":"HOLD_NO_EXACT_INSTALLED_ART_ADAPTER_OR_REVIEW","production_activation":False}
    spec=art["id"];reference=native.GAME/"tools/fish/references"/(spec+"_reference.png")
    if art_source is not None and art_source.resolve()!=reference.resolve():
        raise ValueError("only exact canonical committed fish reference accepted")
    out=base/"art_intake"/uuid.uuid4().hex;out.mkdir(parents=True)
    rpath=out/"original_art_receipt.json";write_once(rpath,raw)
    job={"schema":native.SCHEMA,"platform":"godot","kind":"source_fish","species":spec,
         "original_art_receipt":rpath.name,"original_art_receipt_sha256":native.digest(rpath),
         "active_runtime_path":art.get("runtime_path"),"reference":str(reference.resolve()),
         "reference_sha256":art.get("source_sha256"),"reference_origin":"generated_original",
         "reference_review":"approved_for_attempt",
         "reference_proof":"Existing exact committed fish recipe/reference/active source mapping; reproduction only"}
    jp=out/"job.json";json_once(jp,job)
    key,identity=batch.job_key(job,jp,commit)
    plan={"status":"DRY_SOURCE_MAPPING_ONLY","source_commit":commit,"id":spec,
          "recipe_id":key,"recipe_identity":identity,"original_art_receipt_sha256":native.digest(rpath),
          "production_activation":False,"actual_game_observed":False}
    if not dry:
        queue=out/"queue.json";json_once(queue,{"schema":batch.QUEUE_SCHEMA,"jobs":[{"job":jp.name}]})
        with (out/"batch.log").open("x",encoding="utf-8") as log:
            code=subprocess.run([sys.executable,str(native.GAME/"tools/vibe_native_batch.py"),"--queue",str(queue),
                                 "--history-dir",str(base),"--workers",str(workers),"--timeout",str(timeout)],
                                stdout=log,stderr=subprocess.STDOUT,check=False).returncode
        plan["batch_exit"]=code;plan["status"]="HOLD_BATCH_OR_RECIPE_NOT_VERIFIED"
        if code==0:
            rows=[e for e in batch.history_read(base/"history.jsonl") if e.get("key")==key]
            last=[e for e in rows if e.get("event")=="completed"]
            if last:
                event=last[-1];stage,receipt=batch.event_receipt(base,event)
                if (batch.reusable_artifacts(stage,receipt) and receipt.get("recipe_family")=="source_fish"
                    and receipt.get("exact_reproduction") is True and receipt.get("source_mapping_only") is True
                    and receipt.get("runtime_path")==identity["runtime_path"]
                    and receipt.get("runtime_sha256")==identity["runtime_sha256"]
                    and receipt.get("slot_scope_sha256")==identity["slot_scope_sha256"]
                    and receipt.get("reference_sha256")==identity["reference_sha256"]
                    and len(receipt.get("outputs",[]))==1
                    and receipt["outputs"][0].get("sha256")==identity["runtime_sha256"]):
                    plan.update(status="NO_CHANGE_EXACT_SOURCE_REPRODUCTION",
                                job_receipt=event["job_receipt"],job_receipt_sha256=event["job_receipt_sha256"],
                                candidate_sha256=identity["runtime_sha256"],deduplicated=rows[-1].get("event")=="duplicate_verified",
                                attempts=len(last),stage_manifest_sha256=receipt["stage_manifest_sha256"])
                    if disposable is not None:
                        target=disposable_target(disposable,commit,identity["runtime_path"],identity["runtime_sha256"])
                        plan["disposable"]={"status":"NO_CHANGE_NO_WRITE","target_sha256":native.digest(target)}
    json_once(out/"result.json",plan)
    return {**plan,"result":(out/"result.json").relative_to(base).as_posix()}

def disposable_target(root,commit,runtime,expected):
    root=root.resolve()
    if root==native.ROOT.resolve() or root.is_relative_to(native.ROOT.resolve()):
        raise ValueError("explicit external disposable checkout required")
    if git(root,"rev-parse","--show-toplevel")!=str(root) or git(root,"rev-parse","HEAD")!=commit:
        raise ValueError("disposable checkout is not exact source commit")
    branch=subprocess.run(["git","-C",str(root),"symbolic-ref","-q","HEAD"],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if branch.returncode!=1:raise ValueError("disposable checkout must have detached HEAD")
    marker=native.read_json(root/".vibe-disposable.json")
    if marker!={"purpose":"vibe_review_only","source_commit":commit}:
        raise ValueError("explicit disposable review marker required")
    p=PurePosixPath(runtime.removeprefix("res://"))
    if not runtime.startswith("res://assets/") or ".." in p.parts or p.suffix!=".glb":
        raise ValueError("existing GLB slot only")
    rel=PurePosixPath("godot-games/sea-ledger")/p
    target=root/rel
    # All parents must stay inside this disposable checkout without symlink indirection.
    for parent in [target,*target.parents]:
        if parent==root:break
        if parent.is_symlink():raise ValueError("symlink target forbidden")
    if not target.is_file() or not target.resolve().is_relative_to(root):
        raise ValueError("existing target required; no new placement")
    raw=target.read_bytes()
    if (active.sha(raw)!=expected or not active.tracked(commit,rel.as_posix(),raw)
        or git(root,"status","--porcelain","--untracked-files=no","--",rel.as_posix())):
        raise ValueError("disposable target differs from exact tracked original")
    return target

def atomic_write(target,data,permissions):
    fd,name=tempfile.mkstemp(prefix=".vibe-review-",dir=target.parent)
    tmp=Path(name)
    try:
        with os.fdopen(fd,"wb") as stream:
            stream.write(data);stream.flush();os.fsync(stream.fileno())
        os.chmod(tmp,permissions)
        os.replace(tmp,target)
    finally:
        if tmp.exists():tmp.unlink()

def apply_existing(plan_path,base,commit,review,root,runtime,prior_state,proposal_builder):
    """Recheck existing manager ledger and committed review; only detached disposable copy."""
    if not plan_path.resolve().is_relative_to(base) or plan_path.is_symlink():
        raise ValueError("existing manager result must be inside exact external history")
    plan=native.read_json(plan_path)
    if (plan.get("schema")!="sea-ledger-godot-active-management-v1" or plan.get("source_commit")!=commit
        or plan.get("production_activation") is not False or plan.get("visual_approval") is not False
        or plan.get("dry") is not False):
        raise ValueError("exact current non-dry manager result required")
    rows=[r for r in plan.get("rows",[]) if r.get("runtime_path")==runtime]
    props=[p for p in plan.get("replacement_proposals",[]) if p.get("runtime_path")==runtime]
    if len(rows)!=1 or len(props)!=1:raise ValueError("no explicit accepted exact existing-path proposal")
    rec=rows[0];prop=props[0]
    events=[e for e in batch.history_read(base/"history.jsonl") if e.get("key")==rec.get("recipe_id") and e.get("event")=="completed"]
    if not events:raise ValueError("exact manager ledger receipt absent")
    current=prior_state(base,events[-1],rec)
    if not current or any(rec.get(k)!=v for k,v in current.items()):
        raise ValueError("candidate/retained original/receipt no longer matches ledger")
    verified=proposal_builder(commit,rec,review.get(runtime))
    if not verified or prop!=verified:raise ValueError("exact committed owner/director acceptance not verified")
    original=native.within(base,verified["original"]);candidate=native.within(base,verified["candidate"])
    original_bytes=original.read_bytes();data=candidate.read_bytes()
    if active.sha(original_bytes)!=verified["runtime_sha256"] or active.sha(data)!=verified["candidate_sha256"]:
        raise ValueError("immutable staged source/candidate mismatch")
    if original_bytes==data:raise ValueError("NO_CHANGE: no replacement needed")
    native.actual_glb(candidate)
    target=disposable_target(root,commit,runtime,verified["runtime_sha256"])
    out=base/"disposable_apply"/uuid.uuid4().hex;out.mkdir(parents=True)
    write_once(out/"original.glb",original_bytes)
    receipt={"status":"PREPARED_NOT_APPLIED","source_commit":commit,"runtime_path":runtime,
             "original_sha256":verified["runtime_sha256"],"candidate_sha256":verified["candidate_sha256"],
             "reviewer":verified["reviewer"],"ledger_receipt_sha256":events[-1]["job_receipt_sha256"],
             "production_activation":False}
    json_once(out/"prepared.json",receipt)
    permissions=stat.S_IMODE(target.stat().st_mode)
    replaced=False
    try:
        if native.digest(target)!=verified["runtime_sha256"]:raise ValueError("target changed before replacement")
        atomic_write(target,data,permissions);replaced=True
        if native.digest(target)!=verified["candidate_sha256"]:raise ValueError("candidate readback mismatch")
        json_once(out/"result.json",{**receipt,"status":"DISPOSABLE_REPLACEMENT_ONLY","actual_game_observed":False})
    except Exception:
        if replaced:
            atomic_write(target,original_bytes,permissions)
            if native.digest(target)!=verified["runtime_sha256"]:
                raise RuntimeError("disposable rollback readback failed; retained original remains")
        json_once(out/"rollback.json",{**receipt,"status":"ROLLED_BACK_OR_NOT_WRITTEN"})
        raise
    return {**receipt,"status":"DISPOSABLE_REPLACEMENT_ONLY","result":(out/"result.json").relative_to(base).as_posix(),
            "actual_game_observed":False}
