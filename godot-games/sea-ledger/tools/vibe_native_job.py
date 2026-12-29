#!/usr/bin/env python3
"""Godot-only, local, explicit-asset Vibe producer. No asset placement or auto visual approval."""
import argparse
import hashlib
import math
from collections import Counter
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
    bin_at=20+size
    if bin_at+8>len(raw): raise ValueError("missing GLB binary")
    bs,bk=struct.unpack_from("<I4s",raw,bin_at)
    if bk!=b"BIN\x00" or bin_at+8+bs>len(raw): raise ValueError("malformed GLB binary")
    binary=memoryview(raw)[bin_at+8:bin_at+8+bs]
    def values(ai):
        a=acc[ai]
        if "sparse" in a: raise ValueError("unsupported sparse geometry measurement")
        v=doc["bufferViews"][a["bufferView"]]
        if v.get("buffer",0)!=0: raise ValueError("external geometry buffer")
        n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
        f={5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]]
        codec=struct.Struct("<"+f*n);offset=v.get("byteOffset",0)+a.get("byteOffset",0);stride=v.get("byteStride",codec.size)
        if offset<0 or stride<codec.size or offset+max(0,a["count"]-1)*stride+codec.size>len(binary):
            raise ValueError("out of range geometry accessor")
        return [codec.unpack_from(binary,offset+i*stride) for i in range(a["count"])]
    topo=[];all_edges=Counter();all_faces=0;all_degenerate=0;all_bad_normal=0
    for mesh in doc["meshes"]:
        for number,prim in enumerate(mesh["primitives"]):
            if prim.get("mode",4)!=4: raise ValueError("non-triangle primitive")
            attrs=prim["attributes"];positions=values(attrs["POSITION"])
            if not all(math.isfinite(x) for p0 in positions for x in p0): raise ValueError("non-finite geometry")
            indices=[v[0] for v in values(prim["indices"])] if "indices" in prim else list(range(len(positions)))
            if len(indices)%3 or any(i<0 or i>=len(positions) for i in indices): raise ValueError("invalid triangle indices")
            tri+=len(indices)//3
            # Rest-pose topology scan; weld coincident vertices at a documented 1um quantization.
            # Articulated wings/feathers may be open, surfaces may intersect. Not a printability proof.
            vertices=[tuple(round(x*1e6) for x in v) for v in positions];edges=Counter();degenerate=0
            for i in range(0,len(indices),3):
                a,b,c=(vertices[j] for j in indices[i:i+3])
                if len({a,b,c})<3:degenerate+=1;continue
                u=tuple(b[j]-a[j] for j in range(3));w=tuple(c[j]-a[j] for j in range(3))
                cross=(u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0])
                if cross==(0,0,0):degenerate+=1;continue
                edges.update(tuple(sorted(e)) for e in ((a,b),(b,c),(c,a)))
            normals=values(attrs["NORMAL"]) if "NORMAL" in attrs else []
            bad_normal=sum(not all(math.isfinite(x) for x in v) or not .9<=sum(x*x for x in v)<=1.1 for v in normals)
            if len(normals)!=len(positions):bad_normal+=abs(len(normals)-len(positions))
            all_edges.update(edges);all_faces+=len(indices)//3;all_degenerate+=degenerate;all_bad_normal+=bad_normal
            topo.append({"mesh":mesh.get("name",""),"primitive":number,"triangles":len(indices)//3,
                         "welded_boundary_edges":sum(c==1 for c in edges.values()),"welded_nonmanifold_edges":sum(c>2 for c in edges.values()),
                         "degenerate_faces":degenerate,"invalid_or_missing_normals":bad_normal})
    names=[x.get("name","") for x in doc.get("animations",[])]
    topology={"method":"rest mesh triangle incidence, positions quantized to 1um; no self-intersection or volume/solid proof",
              "triangles":all_faces,"welded_boundary_edges":sum(c==1 for c in all_edges.values()),
              "welded_nonmanifold_edges":sum(c>2 for c in all_edges.values()),"degenerate_faces":all_degenerate,
              "invalid_or_missing_normals":all_bad_normal,"body_closed_verified":False,"physical_printability_verified":False,
              "primitives":topo}
    return {"file":p.name,"sha256":digest(p),"bytes":len(raw),"triangles":tri,
            "joints":sum(len(s["joints"]) for s in doc.get("skins",[])),"clips":names,"topology":topology}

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
    if a["topology"]["degenerate_faces"]: issues.append("degenerate rest faces")
    if a["topology"]["invalid_or_missing_normals"]: issues.append("invalid rest normals")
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
    if kind=="interior_stage":
        from interiors import vibe_interior_adapter as interior
        interior.run(job,jobpath,out,report,interior.identity(job,jobpath,report["source_commit"]),timeout)
        return
    if kind=="active_outfit":
        import vibe_outfit_stage as outfit
        outfit.run(job,out,report,outfit.identity(job,report["source_commit"]),timeout)
        return
    if kind=="active_beast":
        import vibe_beast_stage as beast
        beast.native_job(job,jobpath,out,report,timeout,report["source_commit"])
        return
    if kind=="goods_profile":
        import vibe_goods_adapter as goods
        goods.run(job,jobpath,out,report,goods.identity(job,jobpath,report["source_commit"]),timeout)
        return
    if kind=="active_materials":
        receipt=(jobpath.parent/str(job["active_receipt"])).resolve()
        if digest(receipt)!=job.get("active_receipt_sha256"): raise ValueError("active receipt SHA mismatch")
        stage=out/"active_stage"
        args=["--receipt",receipt,"--out",stage]
        if job.get("active_runtime_path"):
            args.extend(["--runtime-path",str(job["active_runtime_path"])])
        if job.get("soft_normal_review") is True: args.append("--soft-normal-review")
        code=call(GAME/"tools/vibe_active_stage.py",args,out,timeout,report)
        if code!=0: raise ValueError("active-use stage refused real runtime receipt; see producer.log")
        m=within(stage,"manifest.json");actual=read_json(m)
        if actual.get("production_activation") is not False or actual.get("receipt_sha256")!=digest(receipt): raise ValueError("invalid stage receipt")
        rows=actual.get("rows",[])
        if job.get("active_runtime_path"):
            if actual.get("runtime_path")!=job["active_runtime_path"] or len(rows)!=1 or rows[0].get("runtime_path")!=job["active_runtime_path"]:
                raise ValueError("active slot manifest identity mismatch")
            report.update(runtime_path=job["active_runtime_path"],slot_scope_sha256=rows[0].get("slot_scope_sha256"))
        for row in rows:
            if row.get("candidate"):
                p=within(stage,row["candidate"])
                if digest(p)!=row.get("output_sha256"): raise ValueError("active stage output SHA mismatch")
                if row.get("original_copy") and digest(within(stage,row["original_copy"]))!=row.get("runtime_sha256"):
                    raise ValueError("retained active original SHA mismatch")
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
    report.update(reference_sha256=digest(ref),reference_origin=job["reference_origin"],reference_proof=job["reference_proof"],reference_review=job["reference_review"],
                  high_detail_master_geometry="NOT_PRODUCED_BY_CURRENT_RECIPE")
    # Retain original image bytes as source (not a volumetric master geometry).
    reference_copy=out/("original_reference"+ref.suffix.lower())
    shutil.copyfile(ref,reference_copy)
    if digest(reference_copy)!=report["reference_sha256"]: raise ValueError("reference changed during copy")
    report["original_reference_copy"]=reference_copy.name
    ref=reference_copy
    # These current avian recipes consume three views, not a complete hidden-surface scan.
    quality=job.get("requested_quality","game_candidate")
    if quality not in ("game_candidate","volumetric_master"): raise ValueError("unsupported requested_quality")
    report.update(requested_quality=quality,reference_views_required_for_master=["side","front","dorsal","rear","underside"],
                  reference_views_verified=[],hidden_surface_status="NOT_VERIFIED",
                  additional_reference_request=["rear view (tail and back anatomy)","underside/ventral view (wing underside and body contact)"])
    if quality=="volumetric_master":
        report.update(reason="MASTER_RECIPE_UNAVAILABLE: current three-view game-mesh recipes do not reconstruct unseen surfaces, closed solid, or high-detail master; provide rear and underside reference and implement measured master recipe")
        return
    if species=="turkey":
        # Specialized galliform rig recipe only; no duck mesh or GLB fallback.
        # Intake still requires exact original hash and explicit approved_for_attempt.
        life=read_json(GAME/"data/life.json")
        if species not in life["species"] or not any(species in port.get(field,[]) for port in life["ports"].values() for field in ("common","rare")):
            raise ValueError("turkey is not an existing canonical hunting slot")
        implementation=GAME/"tools/birds/galliform_turkey.py"
        report.update(recipe_family="turkey_rig_profile",implementation_sha256=digest(implementation))
        stage=out/"turkey_rig_stage";stage.mkdir()
        manifest=stage/"turkey_rig_recipe_HOLD.json"
        code=call(implementation,["--reference",ref,"--reference-sha256",digest(ref),"--out",manifest],stage,timeout,report)
        if code!=0:
            # Preserve the local specialist's actual bounded refusal reason;
            # do not replay a deterministic bad source as if it were a model.
            log=stage/"producer.log"
            with log.open("rb") as f:
                f.seek(max(0,log.stat().st_size-500))
                tail=f.read().decode("utf-8",errors="replace").strip()
            report.update(status="HOLD",reason="turkey rig recipe refused: "+tail[:400],
                          retry_same_identity=False,
                          next_input="new exact specialized side/front/dorsal reference or changed recipe")
            return
        actual=read_json(manifest)
        if (actual.get("schema")!="sea-ledger-turkey-rig-profile-v1" or actual.get("status")!="SOURCE_BOUND_RECIPE_ONLY_HOLD"
            or actual.get("species")!=species or actual.get("source_sha256")!=digest(ref)
            or any(actual.get(k) is not False for k in ("geometry_produced","native_render_verified","visual_approval","production_activation"))
            or actual.get("source_semantics_verified") is not False
            or actual.get("structure_proof",{}).get("status")!="SYNTHETIC_STRUCTURE_ONLY"):
            raise ValueError("invalid turkey recipe-only receipt")
        proof=actual["structure_proof"]
        if len(actual.get("joints",[]))!=proof.get("joints") or len(actual.get("clips",[]))!=proof.get("clips"):
            raise ValueError("turkey structure recipe count mismatch")
        report.update(status="REVIEW_HOLD",reason="SOURCE_BOUND_TURKEY_RIG_RECIPE_ONLY: species-specific geometry/skin/native verification not yet available",
                      outputs=[],stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=digest(manifest),
                      source_numeric_layout_score=actual["numeric_layout_score"],structure_proof=proof)
        return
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
        report.update(status="REVIEW_HOLD",reference_views_verified=["side","front","dorsal"],outputs=results,stage_manifest=manifest.relative_to(out).as_posix(),
                      stage_manifest_sha256=digest(manifest),reason="Known visual HOLD: folded flank feather intersections and angular layering; no generic corrective retry yet")
        return
    if species not in BIRDS:
        report.update(reason="RECIPE_UNAVAILABLE: no generalized installed measured producer for this species/domain")
        return
    implementation=GAME/"tools/birds/native_avian.py"
    if not implementation.is_file(): raise ValueError("independent avian implementation is not installed")
    implementation_sha=digest(implementation)
    report["implementation_sha256"]=implementation_sha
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
        attempt_receipts=[]
        for attempt in attempts:
            if not attempt.get("file"): continue
            p=within(stage,attempt["file"])
            per=within(stage,p.with_suffix(".receipt.json").name)
            evidence=read_json(per)
            if (evidence.get("producer_sha256")!=implementation_sha or evidence.get("source_reference_sha256")!=digest(ref)
                or evidence.get("species")!=species or evidence.get("lod")!=item["lod"] or
                evidence.get("sha256")!=digest(p) or evidence.get("measured_retry_reasons")!=attempt.get("issues")):
                raise ValueError("avian per-attempt implementation/reference/measurement receipt mismatch")
            panels=evidence.get("panels",{})
            if not all(k in panels for k in ("side","front","dorsal")): raise ValueError("avian source view receipt incomplete")
            attempt_receipts.append({"attempt":attempt["attempt"],"receipt":per.relative_to(out).as_posix(),"sha256":digest(per),"source_panels":panels})
        best=item.get("best_candidate")
        if best:
            p=within(stage,best["file"])
            results.append({**check_bird_file(p,best["sha256"],item["lod"]),"candidate":p.relative_to(out).as_posix(),
                            "producer_issues":best.get("issues",[]),"producer_metrics":best.get("metrics",{}),"attempts":len(attempts),"attempt_receipts":attempt_receipts})
        else: results.append({"lod":item["lod"],"measured_issues":["no candidate"],"attempts":len(attempts)})
    measured=all(not x.get("measured_issues") and not x.get("producer_issues") for x in results)
    report.update(status="READY_FOR_NATIVE_VISUAL_REVIEW" if measured and actual.get("status")=="READY_FOR_NATIVE_VISUAL_REVIEW" else "REVIEW_HOLD",
                  reference_views_verified=["side","front","dorsal"] if all(x.get("attempt_receipts") for x in results) else [],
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
