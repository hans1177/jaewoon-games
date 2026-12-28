#!/usr/bin/env python3
"""Godot-only, local, explicit-asset Vibe producer. No asset placement or auto visual approval."""
import argparse
import hashlib
import json
import shutil
import signal
import os
from pathlib import Path
import re
import struct
import subprocess
import sys

GAME=Path(__file__).resolve().parents[1]
ROOT=GAME.parents[1]
SCHEMA="sea-ledger-godot-vibe-job-v1"
BIRDS={"wildduck","duck"}
GUINEA_HASH="acf13c0708386cc6d3bb9811e1091a0095d7f4a689a920706e48fc68c0029122"
REQUIRED={"Idle","Walk","Fly_Flap","Fly_Glide","Fly_Takeoff","Fly_Land"}
MAX_TIMEOUT=900

def digest(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):
            h.update(b)
    return h.hexdigest()

def read_json(path):
    result=json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(result,dict): raise ValueError("JSON object required")
    return result

def within(base,name):
    original=base/name; p=original.resolve()
    if not p.is_relative_to(base.resolve()) or not p.is_file() or original.is_symlink():
        raise ValueError("candidate missing or outside stage")
    return p

def actual_glb(p):
    raw=p.read_bytes()
    if len(raw)<20 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):
        raise ValueError("not exact GLB v2")
    size,kind=struct.unpack_from("<I4s",raw,12)
    if kind!=b"JSON" or size>len(raw)-20: raise ValueError("malformed GLB JSON")
    doc=json.loads(raw[20:20+size]);acc=doc["accessors"];tri=0
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            if prim.get("mode",4)!=4: raise ValueError("non-triangle primitive")
            count=acc[prim["indices"]]["count"] if "indices" in prim else acc[prim["attributes"]["POSITION"]]["count"]
            if count%3: raise ValueError("non-triangle count")
            tri+=count//3
    names=[x.get("name","") for x in doc.get("animations",[])]
    return {"file":p.name,"sha256":digest(p),"bytes":len(raw),"triangles":tri,"joints":sum(len(s["joints"]) for s in doc.get("skins",[])),"clips":names}

def call(script,args,work,timeout,report):
    script=script.resolve()
    if not script.is_relative_to((GAME/"tools").resolve()) or not script.is_file():
        raise ValueError("recipe is not installed in the Godot tools checkout")
    report["recipe_source_sha256"]=digest(script)
    report["recipe"]=script.relative_to(ROOT).as_posix()
    # No shell, no network/paid AI, no arbitrary command specified in input data.
    with (work/"producer.log").open("w",encoding="utf-8") as log:
        p=subprocess.Popen([sys.executable,str(script),*map(str,args)],cwd=work,stdout=log,stderr=subprocess.STDOUT,text=True,
                           start_new_session=os.name!="nt",
                           creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name=="nt" else 0)
        try: code=p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            # Only the subprocess tree created for this exact job, not any active game or runner.
            if os.name=="nt":
                subprocess.run(["taskkill","/PID",str(p.pid),"/T","/F"],stdout=log,stderr=subprocess.STDOUT,timeout=10,check=False)
            else:
                try: os.killpg(p.pid,signal.SIGKILL)
                except ProcessLookupError: pass
            p.wait(timeout=10)
            raise ValueError("recipe timeout; owned subprocess tree stopped")
    report["producer_exit"]=code
    return code

def check_bird_file(p,expected,lod):
    a=actual_glb(p)
    if expected!=a["sha256"]: raise ValueError("producer receipt SHA mismatch")
    issues=[]
    if not REQUIRED.issubset(a["clips"]): issues.append("missing required avian motions")
    if a["joints"]<12: issues.append("insufficient avian articulation")
    if not 0<a["triangles"]<=(6000 if lod=="mobile" else 16000): issues.append("triangle budget")
    return {**a,"lod":lod,"measured_issues":issues}

def validate_reference(job,jobpath):
    ref=(jobpath.parent/str(job["reference"])).resolve()
    if not ref.is_file() or ref.stat().st_size>32*1024*1024: raise ValueError("reference missing or >32MB")
    if digest(ref)!=job.get("reference_sha256"): raise ValueError("reference hash mismatch")
    if job.get("reference_origin") not in ("user_original","generated_original","CC0"):
        raise ValueError("reference provenance not declared")
    if job.get("reference_review")!="approved_for_attempt":
        raise ValueError("reference not marked approved for production attempt")
    if not str(job.get("reference_proof","")).strip(): raise ValueError("reference proof is required")
    # No inference of approval: explicit intake attestation is recorded, not production approval.
    return ref

def run(job,jobpath,out,report,timeout):
    if job.get("schema")!=SCHEMA or job.get("platform")!="godot": raise ValueError("Godot-only job schema required")
    kind=job.get("kind")
    if kind=="active_materials":
        receipt=(jobpath.parent/str(job["active_receipt"])).resolve()
        if digest(receipt)!=job.get("active_receipt_sha256"): raise ValueError("active receipt SHA mismatch")
        stage=out/"active_stage"
        args=["--receipt",receipt,"--out",stage]
        if job.get("soft_normal_review") is True: args.append("--soft-normal-review")
        code=call(GAME/"tools/vibe_active_stage.py",args,out,timeout,report)
        if code!=0: raise ValueError("active-use stage refused real runtime receipt; see producer.log")
        m=within(stage,"manifest.json");actual=read_json(m)
        if actual.get("production_activation") is not False or actual.get("receipt_sha256")!=digest(receipt): raise ValueError("invalid stage receipt")
        rows=actual.get("rows",[])
        for row in rows:
            if row.get("candidate"):
                p=within(stage,row["candidate"])
                if digest(p)!=row.get("output_sha256"): raise ValueError("active stage output SHA mismatch")
        report.update(status="REVIEW_HOLD" if any(r.get("candidate") for r in rows) else "NO_CHANGE_OR_HOLD",
                      stage_manifest=m.relative_to(out).as_posix(),stage_manifest_sha256=digest(m),
                      counts={s:sum(r.get("status")==s for r in rows) for s in ("REVIEW_ONLY","NO_CHANGE","HOLD")})
        return
    if kind!="missing_knowledge": raise ValueError("unsupported job kind")
    # Explicit missing-knowledge subject; no world spawning, data entry, or auto registration.
    species=str(job.get("species",""))
    if not re.fullmatch(r"[a-z0-9_]{1,80}",species): raise ValueError("invalid knowledge species ID")
    report["species"]=species
    ref=validate_reference(job,jobpath)
    report.update(reference_sha256=digest(ref),reference_origin=job["reference_origin"],reference_proof=job["reference_proof"],reference_review=job["reference_review"])
    if species=="guineafowl":
        # Tested exact reference-specific species profile; deliberately reject different input
        # until a general panel/landmark recipe for this species is actually implemented.
        if digest(ref)!=GUINEA_HASH: raise ValueError("guineafowl profile requires exact reviewed three-view reference hash")
        stage=out/"guineafowl_stage";stage.mkdir()
        shutil.copyfile(ref,stage/"reference.png")
        code=call(GAME/"tools/birds/guineafowl_profile.py",[],stage,timeout,report)
        if code!=0: raise ValueError("guineafowl profile failed; see guineafowl_stage/producer.log")
        manifest=within(stage,"receipt_v3.json");actual=read_json(manifest)
        if actual.get("reference_sha256")!=digest(ref) or actual.get("status")!="REVIEW_HOLD": raise ValueError("invalid guineafowl receipt")
        results=[]
        for key,lod in (("full","pc"),("mobile","mobile")):
            row=actual[key];p=within(stage,row["file"])
            results.append({**check_bird_file(p,row["sha256"],lod),"candidate":p.relative_to(out).as_posix(),"attempts":1})
        report.update(status="REVIEW_HOLD",outputs=results,stage_manifest=manifest.relative_to(out).as_posix(),
                      stage_manifest_sha256=digest(manifest),reason="Known visual HOLD: folded flank feather intersections and angular layering; no generic corrective retry yet")
        return
    if species not in BIRDS:
        report.update(reason="RECIPE_UNAVAILABLE: no generalized installed measured producer for this species/domain")
        return
    stage=out/"bird_stage"
    code=call(GAME/"tools/birds/build_birds.py",[ref,"--species",species,"--lod","both","--output-dir",stage],out,timeout,report)
    if code!=0: raise ValueError("avian producer refused input; see producer.log")
    manifest=within(stage,f"{species}_production_HOLD.json");actual=read_json(manifest)
    if actual.get("reference_sha256")!=digest(ref) or actual.get("species")!=species or actual.get("approved") is not False: raise ValueError("invalid avian receipt identity")
    outputs=actual.get("outputs",[])
    if sorted(x.get("lod") for x in outputs)!=["mobile","pc"]: raise ValueError("missing full/mobile producer receipts")
    results=[]
    for item in outputs:
        attempts=item.get("attempts",[])
        if len(attempts)>3: raise ValueError("retry budget exceeded")
        best=item.get("best_candidate")
        if best:
            p=within(stage,best["file"])
            results.append({**check_bird_file(p,best["sha256"],item["lod"]),"candidate":p.relative_to(out).as_posix(),
                            "producer_issues":best.get("issues",[]),"attempts":len(attempts)})
        else: results.append({"lod":item["lod"],"measured_issues":["no candidate"],"attempts":len(attempts)})
    measured=all(not x.get("measured_issues") and not x.get("producer_issues") for x in results)
    report.update(status="READY_FOR_NATIVE_VISUAL_REVIEW" if measured and actual.get("status")=="READY_FOR_NATIVE_VISUAL_REVIEW" else "REVIEW_HOLD",
                  outputs=results,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=digest(manifest))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--job",type=Path,required=True);p.add_argument("--out",type=Path,required=True)
    p.add_argument("--timeout",type=int,default=MAX_TIMEOUT)
    args=p.parse_args();jobpath=args.job.resolve();out=args.out.resolve()
    if out.is_relative_to(ROOT.resolve()) or out.exists(): raise SystemExit("HOLD: new external staging directory is required")
    if not 1<=args.timeout<=MAX_TIMEOUT: raise SystemExit("HOLD: timeout must be 1..900 seconds")
    if not jobpath.is_file() or jobpath.stat().st_size>1024*1024: raise SystemExit("HOLD: job JSON missing or >1MB")
    out.mkdir(parents=True)
    report={"schema":"sea-ledger-godot-vibe-job-receipt-v1","status":"HOLD","production_activation":False,
            "visual_approval":False,"native_render_verified":False,"job_sha256":digest(jobpath)}
    try:
        report["source_commit"]=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
        run(read_json(jobpath),jobpath,out,report,args.timeout)
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError,struct.error) as e:
        report.update(status="HOLD",reason=str(e)[:500])
    (out/"job_receipt.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2,ensure_ascii=False))

if __name__=="__main__":main()
