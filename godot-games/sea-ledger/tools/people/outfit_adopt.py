#!/usr/bin/env python3
"""Optional existing outfit adoption: exact batch candidate -> disposable native 4.3 probe.

No live project changes, save access, paid services, rendering claims or production
activation. A passed native comparison exports only a review candidate bundle.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import sys
import time

import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import vibe_native_batch as batch
import vibe_native_job as native
import vibe_outfit_stage as outfit

GAME=native.GAME
ROOT=native.ROOT
ROUTE="scripts/human.gd"
SHADER="shaders/cloth.gdshader"
PROBE="tools/people/outfit_adoption_probe.gd"
SCHEMA="sea-ledger-godot-vibe-outfit-adoption-v1"
MARKER="const VIBE_OUTFIT_ADOPTION_BAKES := {"
HOOK='\tif not bakes.has(key): return\n\tvar entry: Array = bakes[key]'
REPLACEMENT=('\tvar entry: Array\n'
             '\tif bakes.has(key):\n\t\tentry = bakes[key]\n'
             '\telse:\n'
             '\t\tvar scoped := "%s:%s:%s" % [look.sex, look.outfit, key]\n'
             '\t\tif not VIBE_OUTFIT_ADOPTION_BAKES.has(scoped): return\n'
             '\t\tentry = VIBE_OUTFIT_ADOPTION_BAKES[scoped]')
MAPS=("dif","nor","rou")
MAX_ATTEMPTS=2


def digest_bytes(raw):
    return hashlib.sha256(raw).hexdigest()


def encoded(value):
    return json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=False).encode("utf-8")


def game_path(root,relative):
    p=root/relative
    if p.is_symlink() or not p.resolve().is_relative_to(root.resolve()):
        raise ValueError("path outside disposable game: "+str(relative))
    return p


def source_context(history,receipt_path):
    """Reuse the existing append-only batch chain; no self-asserted stage receipt."""
    history=history.resolve()
    if history.is_relative_to(ROOT.resolve()):raise ValueError("external history required")
    if Path(receipt_path).is_absolute():raise ValueError("relative completed batch receipt required")
    p=native.within(history,receipt_path)
    rel=p.relative_to(history).as_posix()
    events=batch.history_read(history/"history.jsonl")
    if not events:raise ValueError("existing Vibe batch history required")
    matches=[e for e in events if e.get("event")=="completed" and e.get("job_receipt")==rel]
    if len(matches)!=1:raise ValueError("exact completed batch receipt required")
    stage,receipt=batch.event_receipt(history,matches[0])
    if receipt.get("recipe_family")!="active_outfit" or receipt.get("stage_only") is not True:
        raise ValueError("not an existing outfit stage")
    if receipt.get("native_render_verified") is not False:
        raise ValueError("unexpected original stage review flag")
    job={"schema":native.SCHEMA,"platform":"godot","kind":"active_outfit",
         "sex":receipt["sex"],"outfit":receipt["outfit"]}
    commit=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
    key_hash,key=batch.job_key(job,p,commit)
    if (matches[0]["key"]!=key_hash or receipt.get("slot_scope_sha256")!=key["slot_scope_sha256"]
          or receipt.get("runtime_path")!=key["runtime_path"] or receipt.get("runtime_sha256")!=key["runtime_sha256"]):
        raise ValueError("current recipe/model/route no longer matches exact production identity")
    manifest=native.within(stage,receipt["stage_manifest"])
    if native.digest(manifest)!=receipt["stage_manifest_sha256"]:
        raise ValueError("changed outfit stage manifest")
    data=native.read_json(manifest)
    if receipt.get("outputs"):
        if not batch.reusable_artifacts(stage,receipt):raise ValueError("changed candidate artifacts")
    elif any(r.get("status")=="READY_NATIVE_REVIEW" or r.get("files") for r in data.get("pieces",[])):
        raise ValueError("unlisted candidate output")
    return stage,receipt,data,key,job,commit


def verify_uv(model,row):
    """Recompute exact rest UV bounds and affine atlas from original GLB bytes."""
    raw=model.read_bytes()
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):
        raise ValueError("invalid original GLB")
    n,tag=struct.unpack_from("<I4s",raw,12)
    if tag!=b"JSON" or n>len(raw)-28:raise ValueError("invalid original GLB JSON")
    doc=json.loads(raw[20:20+n]);size,bin_tag=struct.unpack_from("<I4s",raw,n+20)
    b=raw[n+28:]
    if bin_tag!=b"BIN\0" or size!=len(b):raise ValueError("invalid original GLB BIN")
    nodes=[q for q in doc["nodes"] if q.get("name")==row["piece"] and "mesh" in q]
    if len(nodes)!=1:raise ValueError("unrecognized original garment mesh")
    prims=doc["meshes"][nodes[0]["mesh"]]["primitives"]
    if len(prims)!=1:raise ValueError("unsupported original multi-surface garment")
    prim=prims[0];a=doc["accessors"][prim["attributes"]["TEXCOORD_0"]];v=doc["bufferViews"][a["bufferView"]]
    if a["componentType"]!=5126 or a["type"]!="VEC2" or "sparse" in a or v.get("byteStride",8)!=8:
        raise ValueError("unsupported original UV encoding")
    off=v.get("byteOffset",0)+a.get("byteOffset",0);count=a["count"]
    if count<3 or off+count*8>len(b):raise ValueError("invalid original UV bounds")
    uv=np.frombuffer(b,dtype="<f4",count=count*2,offset=off).reshape(-1,2)
    if not np.isfinite(uv).all():raise ValueError("invalid original UV")
    lo=uv.min(0);hi=uv.max(0);span=(hi-lo)*1.05;start=lo-(hi-lo)*.025
    if np.any(span<=1e-9):raise ValueError("degenerate original UV")
    expected=np.r_[start,1/span]
    if (not np.allclose(lo,row["uv_min"],atol=1e-6,rtol=0) or
        not np.allclose(hi,row["uv_max"],atol=1e-6,rtol=0) or
        not np.allclose(expected,row["shader_transform"],atol=1e-6,rtol=0) or
        count!=row["vertices"] or doc["accessors"][prim["indices"]]["count"]//3!=row["triangles"] or
        row.get("overlap_conflict_pixels")!=0):
        raise ValueError("original UV/geometry or overlap receipt mismatch")
    return expected.tolist()


def candidate_plan(stage,receipt,manifest,key):
    """Only missing existing non-skirt textile routes, never a global route override."""
    route=(GAME/ROUTE).read_text(encoding="utf-8")
    if MARKER in route or route.count(HOOK)!=1:
        raise ValueError("unexpected existing adoption route; no overwrite")
    marker="const ACTIVE_GARMENT_BAKES_F := {" if key["sex"]=="f" else "const ACTIVE_GARMENT_BAKES := {"
    existing=route.split(marker,1)[1].split("}",1)[0]
    existing_keys=set(re.findall(r'"([a-z0-9_:]+)"\s*:\s*\[',existing))
    model=GAME/key["runtime_path"].removeprefix("res://")
    actual={r["candidate"]:r["sha256"] for r in receipt["outputs"]}
    plan={};holds=[]
    for row in manifest["pieces"]:
        part=row["piece"];material=row["material"];status=row["status"]
        if status!="READY_NATIVE_REVIEW":
            if status.startswith("HOLD_"):
                repair=("UV_RECHART_REQUIRED_ADAPTER_NOT_INSTALLED" if status=="HOLD_OVERLAPPING_UV_KEEP_ORIGINAL"
                        else "WAIT_FOR_CHANGED_SOURCE_OR_EXISTING_RECIPE")
                holds.append({"piece":part,"status":status,"repair":repair,"retry_identical":False})
            continue
        if (part.endswith("_skirt") or material=="brocade" or row.get("variant")
            or material not in ("linen","leather","satin","wool","velvet")):
            holds.append({"piece":part,"status":"HOLD_UNSUPPORTED_ADOPTION_ROUTE",
                          "repair":"WAIT_FOR_MEASURED_SPECIALIST","retry_identical":False})
            continue
        if part+":"+material in existing_keys:
            raise ValueError("existing global material route must not be changed")
        if part in plan:raise ValueError("conflicting same-role garment candidates")
        uv=verify_uv(model,row)
        source=[]
        for f in row["files"]:
            rel="outfit/"+row["stage_path"]+"/"+f["file"]
            p=native.within(stage,rel)
            if actual.get(rel)!=f["sha256"] or native.digest(p)!=f["sha256"]:
                raise ValueError("outfit candidate triplet mismatch")
            source.append((f["file"].rsplit("_",1)[-1].removesuffix(".jpg"),p,f["sha256"]))
        if {q for q,_,_ in source}!=set(MAPS):raise ValueError("missing outfit candidate channel")
        signature=digest_bytes(encoded([h for _,_,h in sorted(source)]))[:16]
        prefix="vibe_outfit_"+key["sex"]+"_"+key["outfit"]+"_"+part+"_"+material+"_"+signature+"_"
        plan[part]={"material":material,"prefix":prefix,"uv":uv,"files":source}
    return route,plan,holds


def patched_route(route,plan,sex,role):
    if MARKER in route or route.count(HOOK)!=1:raise ValueError("material route anchor changed")
    lines=[MARKER]
    for part,row in sorted(plan.items()):
        key=sex+":"+role+":"+part+":"+row["material"]
        values=", ".join(format(x,".9g") for x in row["uv"])
        lines.append('\t"'+key+'": ["'+row["prefix"]+'", Vector4('+values+')],')
    lines.append("}\n")
    anchor="func _active_garment_bake("
    if route.count(anchor)!=1:raise ValueError("existing material function anchor changed")
    # Existing global bake entries always win. Fallback can only match exact
    # sex+outfit+part+material, so unrelated residents and jobs stay unchanged.
    return route.replace(anchor,"\n".join(lines)+anchor,1).replace(HOOK,REPLACEMENT,1)


def compare_native(before,after,plan):
    """Exact actual pose/mesh/skin equivalence and candidate texture binding."""
    a=before["samples"];b=after["samples"]
    if (before["sex"],before["outfit"])!=(after["sex"],after["outfit"]) or len(a)!=50 or len(b)!=50:
        raise ValueError("incomplete current native outfit samples")
    observed=set()
    for old,new in zip(a,b):
        if {k:v for k,v in old.items() if k!="parts"}!={k:v for k,v in new.items() if k!="parts"}:
            raise ValueError("existing motion, pose or visibility changed")
        if old["parts"].keys()!=new["parts"].keys():raise ValueError("existing visible mesh set changed")
        for part,o in old["parts"].items():
            q=new["parts"][part]
            if {k:v for k,v in o.items() if k!="material"}!={k:v for k,v in q.items() if k!="material"}:
                raise ValueError("existing original UV/mesh/skin/morph changed")
            om=o.get("material",{});nm=q.get("material",{})
            if old["control"] or part not in plan or not q.get("visible",False):
                if om==nm:continue
                if old["control"] or part not in plan:raise ValueError("unrelated material route changed")
            if not q.get("present") or not q.get("valid_mesh") or not q.get("visible"):
                # Hidden-but-assigned parts must still use a verified target route;
                # only a visible instance counts toward coverage.
                if om==nm:continue
            row=plan[part]
            if om.get("shader")!="res://shaders/cloth.gdshader" or nm.get("shader")!=om["shader"]:
                raise ValueError("unexpected existing textile shader")
            if not (len(om.get("bake_uv",[]))==4 and om["bake_uv"][2]==0.0):
                raise ValueError("existing native material route already baked")
            for channel,short in (("tex","dif"),("nor","nor"),("rou","rou")):
                t=nm.get(channel,{})
                if t!={"path":"res://assets/people/tex/"+row["prefix"]+short+".jpg","width":512,"height":512}:
                    raise ValueError("candidate atlas not loaded by actual existing Human route")
            uv=nm.get("bake_uv",[])
            if len(uv)!=4 or not np.allclose(uv,row["uv"],atol=1e-6,rtol=0):
                raise ValueError("candidate shader affine UV mismatch")
            if not q.get("uv_bounds"):raise ValueError("native original UV unavailable")
            for x,y,X,Y in q["uv_bounds"]:
                lo=np.array([x,y]);hi=np.array([X,Y]);start=np.array(uv[:2]);scale=np.array(uv[2:])
                if ((lo-start)*scale).min() < -0.002 or ((hi-start)*scale).max() > 1.002:
                    raise ValueError("native imported UV outside candidate atlas")
            mutable={"tex","nor","rou","bake_uv","own_k","fold_k"}
            if {k:v for k,v in om.items() if k not in mutable}!={k:v for k,v in nm.items() if k not in mutable}:
                raise ValueError("existing material constants changed unexpectedly")
            if nm.get("own_k")!=0.0:raise ValueError("candidate duplicate normal texture routing")
            expected_fold=1.0 if part in ("doublet","doublet_in","shirt") and row["material"] in ("satin","linen") else om.get("fold_k")
            if nm.get("fold_k")!=expected_fold:raise ValueError("unexpected material fold routing")
            if q.get("visible"):observed.add(part)
    if observed!=set(plan):raise ValueError("not all requested garment parts observed in existing roles")
    return {"native_pose_samples":len(a),"target_parts":sorted(observed),"control_samples":2,
            "fit_geometry_consistency":True,"motion_consistency":True,"texture_bindings_verified":True,
            "absolute_collision_free_claim":False,"render_verified":False}


def invoke(cmd,project,log,env,timeout):
    with log.open("wb") as output:
        subprocess.run([str(x) for x in cmd],cwd=project,stdout=output,stderr=subprocess.STDOUT,
                       env=env,timeout=timeout,check=True)


def engine_version(godot):
    try:
        r=subprocess.run([str(godot),"--version"],capture_output=True,text=True,timeout=15,check=True)
        return r.stdout.strip()
    except (OSError,subprocess.SubprocessError):
        return "UNAVAILABLE"


def disposable_review(godot,project,stage,route,patched,plan,key,timeout,report):
    project=project.resolve()
    if project.is_relative_to(ROOT.resolve()) or ROOT.resolve().is_relative_to(project) or stage.is_relative_to(project) or project.is_relative_to(stage):
        raise ValueError("external disposable project required")
    route_p=game_path(project,ROUTE)
    for rel in (ROUTE,SHADER,PROBE,key["runtime_path"].removeprefix("res://")):
        if native.digest(game_path(project,rel))!=native.digest(GAME/rel):raise ValueError("disposable source differs: "+rel)
    if not game_path(project,"project.godot").is_file() or not game_path(project,".godot/imported").is_dir():
        raise ValueError("prepared disposable Godot project/import cache required")
    # The initial supported cloth shader changes no vertices. No actual fit or
    # rig edit is made. Existing defects do not become geometry approvals.
    if "void vertex() { lift = VERTEX.y; }" not in (GAME/SHADER).read_text(encoding="utf-8"):
        raise ValueError("unrecognized texture-only cloth shader")
    original=route_p.read_bytes();created=[]
    paths=[]
    for part,row in plan.items():
        for kind,p,sha in row["files"]:
            rel="assets/people/tex/"+row["prefix"]+kind+".jpg"
            dest=game_path(project,rel)
            if dest.exists() or Path(str(dest)+".import").exists():
                raise ValueError("would replace existing disposable asset")
            paths.append((dest,p,sha))
    env=os.environ.copy()
    # Never point engine at the normal user save location.
    for name in ("HOME","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","APPDATA","LOCALAPPDATA"):
        p=stage/("isolated_"+name);p.mkdir();env[name]=str(p)
    deadline=time.monotonic()+timeout
    def left():
        n=int(deadline-time.monotonic())
        if n<1:raise ValueError("shared native adoption timeout exhausted")
        return n
    def probe(name):
        output=stage/(name+".json")
        cmd=[godot,"--headless","--path",project,"--script","res://"+PROBE,"--",key["sex"],key["outfit"],",".join(sorted(plan)),output]
        invoke(cmd,project,stage/(name+".log"),env,left())
        return native.read_json(output)
    try:
        report["measured_attempt"]=True
        before=probe("before")
        for dest,p,sha in paths:
            with dest.open("xb") as f:
                created.append(dest)
                f.write(p.read_bytes())
            if native.digest(dest)!=sha:raise ValueError("candidate map copy changed")
        route_p.write_text(patched,encoding="utf-8")
        invoke([godot,"--headless","--path",project,"--editor","--import"],project,stage/"import.log",env,left())
        after=probe("after")
        return compare_native(before,after,plan)
    finally:
        # Always restore exact disposable source and remove only new files.
        if route_p.read_bytes()!=original:route_p.write_bytes(original)
        for p in created:
            p.unlink(missing_ok=True)
            Path(str(p)+".import").unlink(missing_ok=True)
        if route_p.read_bytes()!=original or any(p.exists() for p in created):
            raise ValueError("disposable rollback failed")


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--history-dir",type=Path,required=True)
    p.add_argument("--job-receipt",required=True,help="relative to existing history directory")
    p.add_argument("--godot",type=Path,required=True,help="actual local Godot 4.3 executable")
    p.add_argument("--disposable-project",type=Path,required=True)
    p.add_argument("--timeout",type=int,default=300)
    a=p.parse_args()
    if not 1<=a.timeout<=900:raise SystemExit("bounded adoption timeout 1..900 seconds")
    history=a.history_dir.resolve()
    stage,receipt,manifest,key,job,commit=source_context(history,a.job_receipt)
    adoption_files={"tools/people/outfit_adopt.py",PROBE,SHADER}
    outfit._committed_sources(commit,adoption_files,adoption_files)
    route,plan,holds=candidate_plan(stage,receipt,manifest,key)
    patched=patched_route(route,plan,key["sex"],key["outfit"]) if plan else route
    version=engine_version(a.godot.resolve())
    role_key=digest_bytes(encoded({"sex":key["sex"],"outfit":key["outfit"],"source_model":key["runtime_sha256"]}))
    identity=digest_bytes(encoded({"scope":key["slot_scope_sha256"],"manifest":receipt["stage_manifest_sha256"],
                                  "route":digest_bytes(patched.encode()),"engine":version,
                                  "adoption_recipe":native.digest(Path(__file__)),
                                  "probe":native.digest(GAME/PROBE),"shader":native.digest(GAME/SHADER)}))
    base=history/"adoptions"/role_key
    if not base.resolve().is_relative_to(history):raise ValueError("adoption output escapes existing history")
    base.mkdir(parents=True,exist_ok=True)
    lock=base/"adoption.lock"
    try:lock.mkdir()
    except FileExistsError:raise SystemExit("adoption already running or interrupted; preserve stage")
    try:
        dest=base/identity;prior_path=dest/"adoption_receipt.json"
        if dest.is_symlink() or prior_path.is_symlink() or not dest.resolve().is_relative_to(base.resolve()):
            raise ValueError("invalid adoption output path")
        if prior_path.is_file():
            prior=native.read_json(prior_path)
            if (prior.get("schema")!=SCHEMA or prior.get("identity")!=identity or prior.get("role_key")!=role_key
                or prior.get("production_activation") is not False or prior.get("visual_approval") is not False
                or prior.get("status") not in ("HOLD","READY_FOR_NATIVE_VISUAL_REVIEW")):
                raise ValueError("existing adoption receipt invalid")
            if prior["status"]=="READY_FOR_NATIVE_VISUAL_REVIEW" and not prior.get("candidate_files"):
                raise ValueError("existing candidate receipt missing bundle")
            for rel,sha in prior.get("candidate_files",{}).items():
                if native.digest(native.within(dest,rel))!=sha:raise ValueError("existing candidate bundle changed")
            print(json.dumps({"status":"DUPLICATE_ADOPTION_RECEIPT","receipt":str(prior_path),"original_status":prior["status"]}))
            return
        priors=[]
        for existing in base.glob("*/adoption_receipt.json"):
            prev=native.read_json(existing)
            if prev.get("schema")!=SCHEMA or prev.get("role_key")!=role_key or prev.get("production_activation") is not False:
                raise ValueError("existing adoption retry receipt invalid")
            priors.append(prev)
        measured=sum(q.get("measured_attempt") is True for q in priors)
        report={"schema":SCHEMA,"identity":identity,"role_key":role_key,"source_commit":commit,
                "source_batch_receipt_sha256":native.digest(native.within(history,a.job_receipt)),
                "source_model_sha256":key["runtime_sha256"],"source_scope_sha256":key["slot_scope_sha256"],
                "sex":key["sex"],"outfit":key["outfit"],"engine_version":version,
                "status":"HOLD","measured_attempt":False,"production_activation":False,"visual_approval":False,
                "held_parts":holds,"candidate_files":{},
                "repair_route":{"same_identity_retry":False,"changed_recipe_or_input_measured_attempt_limit":MAX_ATTEMPTS,
                                "existing_texture_recipe":"active_outfit","uv_overlap":"UV_RECHART_REQUIRED_ADAPTER_NOT_INSTALLED"}}
        with tempfile.TemporaryDirectory(prefix=".adopt-",dir=base) as tmp:
            work=Path(tmp)
            if not plan:
                report["reason"]="no eligible texture-only candidates; preserve existing outfit and route held parts"
            elif measured>=MAX_ATTEMPTS:
                report["reason"]="bounded measured attempts exhausted; preserve existing outfit"
            elif not re.match(r"^4\.3(?:\.\d+)?\.stable\.",version):
                report["reason"]="actual Godot 4.3 stable required; no candidate game route written"
            else:
                try:
                    check=disposable_review(a.godot.resolve(),a.disposable_project,work,route,patched,plan,key,a.timeout,report)
                    # Export only after all native checks and disposable rollback.
                    candidate=work/"candidate_game_route";(candidate/"scripts").mkdir(parents=True)
                    (candidate/ROUTE).write_text(patched,encoding="utf-8")
                    (candidate/"assets/people/tex").mkdir(parents=True)
                    files={ROUTE:digest_bytes(patched.encode())}
                    for row in plan.values():
                        for kind,src,sha in row["files"]:
                            rel="assets/people/tex/"+row["prefix"]+kind+".jpg"
                            shutil.copyfile(src,candidate/rel)
                            if native.digest(candidate/rel)!=sha:raise ValueError("candidate export mismatch")
                            files[rel]=sha
                    report.update(status="READY_FOR_NATIVE_VISUAL_REVIEW",native_comparison=check,
                                  candidate_files={"candidate_game_route/"+r:h for r,h in files.items()},
                                  reason="disposable native comparison passed, not gameplay/visual approval")
                except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
                    shutil.rmtree(work/"candidate_game_route",ignore_errors=True)
                    report["reason"]=str(e)[:500]
            (work/"adoption_receipt.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
            os.replace(work,dest)
        print(json.dumps({"status":report["status"],"receipt":str(dest/"adoption_receipt.json"),"reason":report["reason"]}))
    finally:lock.rmdir()


if __name__=="__main__":main()
