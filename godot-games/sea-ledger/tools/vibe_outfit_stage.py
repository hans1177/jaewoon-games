#!/usr/bin/env python3
"""Existing Godot outfit specialist adapter for the common Vibe batch, stage only.

No model generation, production placement, live material replacement, or visual approval.
This adapter consumes committed exact sources, never arbitrary paths or commands.
"""
import hashlib
import json
from pathlib import Path
import re
import subprocess

import vibe_native_job as native

GAME=native.GAME
ROOT=native.ROOT
PREFIX="godot-games/sea-ledger/"
RECIPE="tools/people/active_garment_female_sailor.py"
ROUTE="scripts/human.gd"
MATERIALS=("linen","leather","satin","wool","velvet","brocade")
MAPS=("dif","nor","rou")
READY="READY_NATIVE_REVIEW"
SAFE_STATES={READY,"KEEP_NON_TEXTILE","KEEP_EXISTING_DECLARED_ROUTE",
             "HOLD_DECLARED_ROUTE_FILES_UNAVAILABLE","HOLD_NO_EXISTING_MESH_KEEP_ORIGINAL",
             "HOLD_UNSUPPORTED_OR_MISSING_MATERIAL_KEEP_ORIGINAL","HOLD_INVALID_UV_KEEP_ORIGINAL",
             "HOLD_EMPTY_UV_KEEP_ORIGINAL","HOLD_OVERLAPPING_UV_KEEP_ORIGINAL",
             "HOLD_RECIPE_FAILURE_KEEP_ORIGINAL"}


def _sha(raw):
    return hashlib.sha256(raw).hexdigest()


def _blob(raw):
    return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()


def _encoded(obj):
    return json.dumps(obj,sort_keys=True,separators=(",",":"),ensure_ascii=False).encode("utf-8")


def _committed_sources(source_commit, paths, required):
    """Exact committed byte identity; absent is distinct from sparse/untracked."""
    if not re.fullmatch(r"[0-9a-f]{40}",source_commit):
        raise ValueError("exact source commit required")
    paths=sorted(set(paths))
    raw=subprocess.check_output(["git","-C",str(ROOT),"ls-tree","-z",source_commit,"--",*[PREFIX+p for p in paths]])
    # Exact file paths passed above; no recursively enumerated external directory.
    entries={}
    for item in raw.split(b"\0"):
        if not item:continue
        meta,name=item.split(b"\t",1)
        mode,typ,oid=meta.decode("ascii").split()
        if typ!="blob" or mode not in ("100644","100755"):
            raise ValueError("nonregular committed outfit source")
        entries[name.decode("utf-8")]=oid
    out={}
    for rel in paths:
        p=GAME/rel
        if p.is_symlink() or not p.resolve().is_relative_to(GAME.resolve()):
            raise ValueError("outfit source escapes existing game: "+rel)
        expected=entries.get(PREFIX+rel)
        if expected is None:
            if p.exists() or rel in required:
                raise ValueError("missing or uncommitted outfit source: "+rel)
            out[rel]=None
            continue
        if not p.is_file():
            raise ValueError("committed outfit source unavailable locally: "+rel)
        data=p.read_bytes()
        if _blob(data)!=expected:
            raise ValueError("working outfit source differs from exact commit: "+rel)
        out[rel]=_sha(data)
    return out


def identity(job,source_commit):
    """Common batch key: existing body, role, routing, exact recipe and inputs."""
    if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!="active_outfit":
        raise ValueError("Godot existing outfit job required")
    if set(job)-{"schema","platform","kind","sex","outfit","species","requested_quality"}:
        raise ValueError("unexpected outfit request fields")
    sex=job.get("sex");outfit=job.get("outfit")
    if sex not in ("m","f") or not isinstance(outfit,str) or not re.fullmatch(r"[a-z0-9_]{1,48}",outfit):
        raise ValueError("exact sex and existing outfit required")
    if job.get("species","human")!="human" or job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("existing human stage only")
    model="assets/people/human_"+sex+".glb"
    required={model,ROUTE,RECIPE,"tools/vibe_outfit_stage.py","tools/vibe_native_job.py","tools/vibe_native_batch.py"}
    # Verify the route and recipe before using the route to discover inputs.
    initial=_committed_sources(source_commit,required,required)
    gd=(GAME/ROUTE).read_text(encoding="utf-8")
    if "--outfit" not in (GAME/RECIPE).read_text(encoding="utf-8"):
        raise ValueError("existing outfit specialist recipe is not installed")
    if "const CLOTH := {" not in gd or "const HATS :=" not in gd:
        raise ValueError("unrecognized current outfit route")
    cloth=gd.split("const CLOTH := {",1)[1].split("const HATS :=",1)[0]
    if not re.search(r'^\s*"'+re.escape(outfit)+r'": \{[^{}]*\}',cloth,re.M):
        raise ValueError("unknown exact Human.CLOTH outfit")
    marker="const ACTIVE_GARMENT_BAKES_F := {" if sex=="f" else "const ACTIVE_GARMENT_BAKES := {"
    if marker not in gd:raise ValueError("unrecognized current outfit bake route")
    routes=gd.split(marker,1)[1].split("}",1)[0]
    prefixes=re.findall(r'"[a-z0-9_:]+"\s*:\s*\["([a-z0-9_]+)"',routes)
    if not prefixes:raise ValueError("unrecognized current outfit bake route")
    # Full same-sex declared atlas inventory is intentionally included: a
    # missing route file changes KEEP/HOLD. Include absent optional references
    # and tiles so an untracked/new local file cannot silently change identity.
    paths=set(required)
    for k in MATERIALS:
        paths.update("assets/people/tex/fab_"+k+"_"+q+".jpg" for q in MAPS)
        paths.add("tools/people/ref/active_garment_bake/"+k+"_original_ref.jpg")
    for prefix in prefixes:
        paths.update("assets/people/tex/"+prefix+q+".jpg" for q in MAPS)
    inputs=_committed_sources(source_commit,paths,required)
    if any(inputs[k]!=v for k,v in initial.items()):
        raise ValueError("outfit source changed during planning")
    scope={"sex":sex,"outfit":outfit,"source_files":inputs,"requested_quality":"game_candidate"}
    return {"species":"human","sex":sex,"outfit":outfit,"runtime_path":"res://"+model,
            "runtime_sha256":inputs[model],"slot_scope_sha256":_sha(_encoded(scope)),
            "recipe_files":inputs,"requested_quality":"game_candidate"}


def run(job,out,report,key,timeout):
    """Use actual existing recipe; independently verify its staged receipt/maps."""
    from PIL import Image
    stage=out/"outfit"
    report.update(recipe_family="active_outfit",runtime_path=key["runtime_path"],
                  runtime_sha256=key["runtime_sha256"],slot_scope_sha256=key["slot_scope_sha256"],
                  sex=key["sex"],outfit=key["outfit"],stage_only=True)
    args=["--sex",key["sex"],"--outfit",key["outfit"],"--output",stage]
    if native.call(GAME/RECIPE,args,out,timeout,report)!=0:
        raise ValueError("existing outfit specialist failed; preserve HOLD")
    receipt=native.within(stage,"receipt.json")
    data=native.read_json(receipt)
    if (data.get("source_sha256")!=key["runtime_sha256"] or
        data.get("route_source_sha256")!=key["recipe_files"][ROUTE] or
        data.get("outfit")!=key["outfit"] or data.get("requested_sex")!=key["sex"] or
        data.get("stage_only") is not True or data.get("automatic_game_activation") is not False):
        raise ValueError("outfit stage receipt identity mismatch")
    rows=data.get("pieces");outputs=[];seen=set();expected_files=set()
    if not isinstance(rows,list) or not 1<=len(rows)<=64:
        raise ValueError("invalid outfit stage part list")
    for row in rows:
        if not isinstance(row,dict) or row.get("sex")!=key["sex"] or row.get("status") not in SAFE_STATES:
            raise ValueError("invalid outfit stage part receipt")
        part=row.get("piece");kind=row.get("material");variant=row.get("variant","")
        if not isinstance(part,str) or not re.fullmatch(r"[a-z0-9_]+",part) or not isinstance(kind,str) or variant not in ("","plain"):
            raise ValueError("invalid outfit stage part identity")
        rid=(part,kind,variant)
        if rid in seen:raise ValueError("duplicate outfit stage part")
        seen.add(rid)
        files=row.get("files")
        if not isinstance(files,list):raise ValueError("invalid outfit stage file records")
        if row["status"]!=READY:
            if files or row.get("stage_path"):raise ValueError("held outfit part exposes outputs")
            continue
        if (kind not in MATERIALS or len(files)!=3 or row.get("overlap_conflict_pixels")!=0
            or not isinstance(row.get("occupied_pixels"),int) or row["occupied_pixels"]<=0
            or not isinstance(row.get("triangles"),int) or row["triangles"]<=0):
            raise ValueError("invalid READY outfit stage part")
        if row.get("material_source_sha256")!={q:key["recipe_files"]["assets/people/tex/fab_"+kind+"_"+q+".jpg"] for q in MAPS}:
            raise ValueError("outfit material source identity mismatch")
        ref="tools/people/ref/active_garment_bake/"+kind+"_original_ref.jpg"
        if row.get("original_reference_sha256")!=(key["recipe_files"][ref] if variant!="plain" else None):
            raise ValueError("outfit reference source identity mismatch")
        folder="pieces/"+part+"__"+kind+"__"+(variant or "default")
        if row.get("stage_path")!=folder:raise ValueError("invalid outfit stage path")
        prefix="bake_"+part+"_"+key["sex"]+"_"+("linen_" if kind=="linen" else "plain_" if variant=="plain" else "")
        wanted={prefix+q+".jpg" for q in MAPS}
        if {f.get("file") for f in files}!=wanted:raise ValueError("outfit atlas triplet names mismatch")
        for f in files:
            rel=folder+"/"+f["file"];p=native.within(stage,rel)
            if native.digest(p)!=f.get("sha256") or p.stat().st_size!=f.get("bytes"):
                raise ValueError("outfit produced map hash/size mismatch")
            with Image.open(p) as image:
                if image.size!=(512,512) or image.format!="JPEG":
                    raise ValueError("unexpected outfit output format")
                image.verify()
            expected_files.add(rel)
            outputs.append({"candidate":p.relative_to(out).as_posix(),"sha256":f["sha256"],"bytes":f["bytes"],
                            "piece":part,"material":kind,"variant":variant})
    if {p.relative_to(stage).as_posix() for p in stage.rglob("*.jpg")}!=expected_files:
        raise ValueError("unlisted outfit output")
    report.update(status="REVIEW_HOLD",outputs=outputs,
                  stage_manifest=receipt.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(receipt),
                  reason="existing outfit material stage only; no runtime activation or visual approval",
                  ready_parts=sum(r["status"]==READY for r in rows),
                  held_parts=sum(r["status"].startswith("HOLD_") for r in rows),
                  kept_parts=sum(r["status"].startswith("KEEP_") for r in rows))
