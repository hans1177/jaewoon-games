#!/usr/bin/env python3
"""Source-bound active Godot quadruped recipe; retain the existing game on every HOLD."""
import hashlib, importlib.util, importlib.metadata, json, math, re, struct, subprocess
from pathlib import Path
import vibe_native_job as native

GAME=native.GAME
ROOT=native.ROOT
RECIPE=("tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py")
REASONS={"joint_landmarks","gait_continuity","body_geometry","material_texture"}
# Exact native sources only. User excluded old Roblox assets; never use those or aliases.
SPECIES={"wolf","dog","cat","cow","goat","sheep","pig","horse","ox","deer","boar",
         "bear","fox","tiger","lion","bison","buffalo","reindeer","zebra","hyena","cheetah","rabbit"}
CORE={"idle","walk","run","die"}
def digest(b):return hashlib.sha256(b).hexdigest()
def encoded(x):return json.dumps(x,sort_keys=True,separators=(",",":"),ensure_ascii=False).encode()
def committed(commit,rel,optional=False):
    import vibe_active_stage as active
    p=GAME/rel
    if not p.is_file():
        if optional and active.git_bytes(commit,"godot-games/sea-ledger/"+rel) is None:return None
        raise ValueError("missing committed source: "+rel)
    raw=p.read_bytes()
    if not active.tracked(commit,"godot-games/sea-ledger/"+rel,raw):
        raise ValueError("changed/uncommitted source: "+rel)
    return raw

def inspect_document(doc,row):
    """Exact runtime contract, not visual/anatomical approval."""
    if doc.get("asset",{}).get("generator")!="sea-ledger beast.py":raise ValueError("not project beast producer")
    skins=doc.get("skins",[])
    if len(skins)!=1:raise ValueError("expected one quadruped skin")
    joints=[doc["nodes"][i]["name"] for i in skins[0]["joints"]]
    clips=[a["name"] for a in doc.get("animations",[])]
    if len(joints)!=len(set(joints)) or len(clips)!=len(set(clips)):raise ValueError("duplicate rig or clip")
    if not CORE.issubset(clips) or set(clips)!=set(row["clips"]):raise ValueError("runtime clip manifest mismatch")
    for c in row["clips"].values():
        if not math.isfinite(c["length"]) or c["length"]<=0:raise ValueError("invalid clip length")
    parts=[n["name"] for n in doc.get("nodes",[]) if "mesh" in n]
    if not {"body","ears"}.issubset(parts):raise ValueError("missing runtime fur surfaces")
    needed={"root","pelvis","head","neck1","neck2","chest","tail1"}
    for side in ("l","r"):
        needed.update(s+"_"+side for s in ("hip","knee","hock","hpaw","htoe","scap","shl","elb","wri","fpaw","ftoe"))
    if not needed.issubset(joints):raise ValueError("quadruped rig incomplete")
    if len(row.get("uv",[]))!=4 or len(row.get("head",[])) not in (0,11):raise ValueError("runtime skin/head mapping missing")
    if not all(math.isfinite(float(v)) for v in row["uv"]+row.get("head",[])):raise ValueError("invalid material mapping")
    triangles=sum(doc["accessors"][p["indices"]]["count"]//3 for m in doc["meshes"] for p in m["primitives"])
    if triangles<=0:raise ValueError("empty beast geometry")
    return {"joints":joints,"clips":clips,"triangles":triangles,"parts":parts,"head_mapping":len(row.get("head",[]))}

def inspect_glb(raw,row):
    if len(raw)<20 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("not exact GLB v2")
    size,tag=struct.unpack_from("<I4s",raw,12)
    if tag!=b"JSON" or size>len(raw)-20:raise ValueError("invalid GLB JSON")
    return inspect_document(json.loads(raw[20:20+size]),row)

def source_bundle(commit,species):
    base="assets/beasts/"
    meta=json.loads(committed(commit,base+"beasts.json"))[species]
    blobs={p:committed(commit,p) for p in RECIPE+("scripts/beast.gd","scripts/beast_body.gd","shaders/beast_fur.gdshader")}
    glb=committed(commit,base+species+".glb")
    baseline=inspect_glb(glb,meta)
    for p in (base+species+"_skin.jpg","tools/beasts/ref/"+species+".png"):
        blobs[p]=committed(commit,p)
    head="tools/beasts/ref/"+species+"_head.png"
    # Existing runtime head textures cannot substitute for missing original artist sheets.
    if baseline["head_mapping"]:
        p=base+species+"_head.jpg";blobs[p]=committed(commit,p)
    blobs[head]=committed(commit,head,optional=True)
    missing=[head] if baseline["head_mapping"] and blobs[head] is None else []
    prev={p:digest(b) if b is not None else None for p,b in blobs.items()}
    return {"runtime_sha256":digest(glb),"metadata_sha256":digest(encoded(meta)),"source_files":prev,
            "baseline":baseline,"missing_originals":missing}

def job_identity(job,jobpath,source_commit):
    import vibe_active_stage as active
    if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!="active_beast":raise ValueError("active Beast job schema required")
    species=str(job.get("species",""))
    if species not in SPECIES:raise ValueError("no exact allowed native species")
    runtime="res://assets/beasts/"+species+".glb"
    if job.get("active_runtime_path")!=runtime:raise ValueError("exact current runtime path required")
    receipt=(jobpath.parent/str(job["active_receipt"])).resolve()
    if native.digest(receipt)!=job.get("active_receipt_sha256"):raise ValueError("active receipt SHA mismatch")
    _,_,_,raw,_,scope=active.active_slot(native.read_json(receipt),source_commit,runtime)
    identity=source_bundle(source_commit,species)
    if digest(raw)!=identity["runtime_sha256"]:raise ValueError("active runtime changed")
    reason=job.get("repair_reason")
    previous=job.get("previous_recipe_commit")
    if reason is not None and reason not in REASONS:raise ValueError("unsupported repair reason")
    if reason is not None:
        if not isinstance(previous,str) or not re.fullmatch("[0-9a-f]{40}",previous):raise ValueError("prior recipe commit required")
        if subprocess.run(["git","-C",str(ROOT),"merge-base","--is-ancestor",previous,source_commit],capture_output=True).returncode:
            raise ValueError("prior recipe commit not ancestor")
        old={p:active.git_bytes(previous,"godot-games/sea-ledger/"+p) for p in RECIPE}
        changed=[p for p in RECIPE if old[p] is not None and digest(old[p])!=identity["source_files"][p]]
        expected={"joint_landmarks":"tools/beasts/auto.py","gait_continuity":"tools/beasts/beast.py",
                  "body_geometry":"tools/beasts/beast.py","material_texture":"tools/beasts/heads.py"}[reason]
        if expected not in changed:raise ValueError("same reason-specific recipe; no identical retry")
        identity["changed_recipe_files"]=changed
    dep_names={"numpy":"numpy","scipy":"scipy","skimage":"scikit-image","fast_simplification":"fast-simplification","PIL":"Pillow"}
    deps={}
    for module,package in dep_names.items():
        if importlib.util.find_spec(module) is None:deps[module]=None;continue
        try:deps[module]=importlib.metadata.version(package)
        except importlib.metadata.PackageNotFoundError:deps[module]="installed_version_unknown"
    identity.update(local_dependencies=deps,species=species,runtime_path=runtime,slot_scope_sha256=scope,repair_reason=reason,
                    adapter_sha256=native.digest(Path(__file__)))
    # Prior SHA not part of key: different earlier ancestor labels do not repeat identical present work.
    return identity

def native_job(job,jobpath,out,report,timeout,source_commit):
    identity=job_identity(job,jobpath,source_commit)
    species=identity["species"]
    report.update(recipe_family="active_beast",runtime_path=identity["runtime_path"],runtime_sha256=identity["runtime_sha256"],
                  slot_scope_sha256=identity["slot_scope_sha256"],source_identity_sha256=digest(encoded(identity)),production_activation=False)
    flags={"status":"NO_CHANGE","reason":"existing exact contract retained; no changed specialist recipe requested"}
    outputs=[]
    if identity["missing_originals"]:
        flags={"status":"HOLD","reason":"MISSING_EXACT_ORIGINAL_HEAD_REFERENCE; current geometry/head texture preserved"}
    elif identity["repair_reason"] is not None and (missing_deps:=[n for n,v in identity["local_dependencies"].items() if v is None]):
        flags={"status":"HOLD","reason":"MISSING_LOCAL_RECIPE_DEPENDENCY: "+", ".join(missing_deps)}
    elif identity["repair_reason"] is not None:
        stage=out/"beast_stage";stage.mkdir()
        try:
            code=native.call(GAME/"tools/beasts/beast.py",[species,str(stage)],stage,min(timeout,900),report)
            if code!=0:raise ValueError("specialist failed; see beast_stage/producer.log")
            glb=native.within(stage,species+".glb")
            meta=native.within(stage,"beasts.json");row=native.read_json(meta)[species]
            candidate=inspect_glb(glb.read_bytes(),row)
            if candidate["joints"]!=identity["baseline"]["joints"] or candidate["clips"]!=identity["baseline"]["clips"]:
                raise ValueError("runtime joint or clip identity changed")
            if candidate["head_mapping"]!=identity["baseline"]["head_mapping"]:raise ValueError("original head mapping lost")
            paths=[glb,meta,native.within(stage,species+"_skin.jpg")]
            if candidate["head_mapping"]:paths.append(native.within(stage,species+"_head.jpg"))
            # Keep the exact existing GLB when the recipe did not produce a measurable change.
            old=source_bundle(source_commit,species)
            if old!= {k:identity[k] for k in old}:raise ValueError("current source changed during production")
            same=(native.digest(glb)==identity["runtime_sha256"] and digest(encoded(row))==identity["metadata_sha256"] and
                  all(native.digest(p)==identity["source_files"]["assets/beasts/"+p.name] for p in paths[2:]))
            for p in ([] if same else paths):
                outputs.append({"candidate":p.relative_to(out).as_posix(),"sha256":native.digest(p)})
            flags=({"status":"NO_CHANGE","reason":"exact existing model, textures and metadata reproduced; keep current output"} if same else
                   {"status":"REVIEW_HOLD","reason":"changed recipe candidate preserved outside game; not visual/native approval","candidate_contract":candidate})
        except (ValueError,KeyError,OSError,TypeError,struct.error) as exc:
            flags={"status":"HOLD","reason":str(exc)[:500]};outputs=[]
    manifest=out/"beast_manifest.json"
    content={"schema":"sea-ledger-active-beast-stage-v1","identity":identity,**flags,"outputs":outputs,"production_activation":False}
    manifest.write_bytes(encoded(content)+b"\n")
    report.update(status=flags["status"],reason=flags["reason"],stage_manifest=manifest.name,stage_manifest_sha256=native.digest(manifest),
                  outputs=outputs,visual_approval=False,native_render_verified=False)
