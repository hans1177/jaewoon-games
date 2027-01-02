#!/usr/bin/env python3
"""Standalone source-bound elongated marine candidate adapter. No common registration changes."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
PROFILE="tools/fish/elongate_family_profiles.json"
PROFILES=json.loads((GAME/PROFILE).read_text())
SUPPORTED=frozenset(PROFILES)
RECIPE_FILES=("tools/fish/elongate_family_stage.py","tools/fish/elongate_family_generator.py",
              "tools/fish/elongate_family_check.py",PROFILE,"tools/fish/flat_ray_stage.py",
              "tools/fish/fish_gltf.py","tools/fish/body_master_check.py","tools/fish/native_motion_report.gd",
              "tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
def source_path(species):return PROFILES[species]["source_path"]
def receipt_path(path):return path.removesuffix(".png")+"_receipt.json"
def sha(path):return native.digest(path)
def identity(job,jobpath,commit):
    sp=job.get("species")
    if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("unsupported exact elongated source profile")
    p=PROFILES[sp];source=source_path(sp);rp=receipt_path(source);parent=p["parent_path"];prp=receipt_path(parent)
    ref=native.validate_reference(job,jobpath)
    src,rc,pa,pr=(shared.committed(path,commit) for path in (source,rp,parent,prp))
    d=native.read_json(GAME/rp);original=native.read_json(GAME/prp)
    if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_blob"]
        or rc["blob"]!=p["source_receipt_blob"] or pa["sha256"]!=p["parent_sha256"] or pa["blob"]!=p["parent_blob"] or pr["blob"]!=p["parent_receipt_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-native-reference-supplement-v1" or d.get("platform")!="godot"
        or d.get("source_origin")!="generated_original" or d.get("target_asset_key")!=p["key"]
        or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"] or d.get("source_bytes")!=ref.stat().st_size
        or d.get("parent_source_sha256")!=pa["sha256"] or d.get("parent_source_git_blob")!=pa["blob"] or d.get("parent_receipt_git_blob")!=pr["blob"]
        or d.get("source_review")!=p["source_review"] or d.get("construction_attempt") is not True
        or original.get("schema")!="sea-ledger-original-source-art-v1" or original.get("target_asset_key")!=p["key"] or original.get("platform")!="godot"
        or original.get("source_sha256")!=pa["sha256"] or original.get("source_git_blob")!=pa["blob"]
        or any(r.get("project_original") is not True or r.get("visual_approval") is not False or r.get("production_activation") is not False for r in (d,original))):
        raise ValueError("exact elongated supplemental/parent provenance mismatch")
    if not any(n.get("id")==p["key"] and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(p["key"],{}).get("name")==p["source_label"] and native.read_json(GAME/f).get("cards",{}).get(p["key"],{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+p["key"]+"_original.glb"
    if shared.git("ls-tree",commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing runtime preserved")
    bindings={f:shared.committed(f,commit) for f in RECIPE_FILES}
    bindings.update({source:src,rp:rc,parent:pa,prp:pr})
    return {"recipe_family":"elongate_marine_family","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "implementation":bindings["tools/fish/elongate_family_generator.py"]["sha256"],"recipe_sources":bindings,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,stage,sp):
    from elongate_family_generator import produce as build
    from elongate_family_check import check
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated elongated marine review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    for lod in ("pc","mobile"):
        r=build(sp,ref,stage/lod,lod);model=stage/lod/r["glb"]
        skin=check(model,ref);proof_path=stage/lod/"skin_check.json";proof_path.write_text(json.dumps(skin,indent=2)+"\n")
        if min(skin["source_silhouette_IoU_lateral_dorsal"])<.97 or skin["uv_seam_max_gap_m"]>1e-6 or skin["weights_max_sum_error"]>1e-6 or not skin["normals_finite"] or skin["edge_stretch_min"]<.80 or skin["edge_stretch_max"]>1.20:
            raise ValueError("elongated geometry/skin source validation refused")
        proof=None;status="HOLD_TARGET43_UNAVAILABLE"
        if exe:
            proof=shared.probe(exe,stage,"native_motion_report.gd",model,[str(r["joints"])]);d=proof["metrics"]
            good=(proof["exit_code"]==0 and d.get("failures")==0 and d.get("bones")==r["joints"] and d.get("triangles")==r["triangles"] and d.get("surfaces")==1 and len(d.get("clips",[]))==13 and all(x.get("pass") is True for x in d["clips"]))
            status="NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"skin_proof":lod+"/skin_check.json","skin_proof_sha256":sha(proof_path),"technical_status":status,"native_motion_proof":proof})
    m={"schema":"sea-ledger-elongate-marine-stage-v1","species":sp,"source_sha256":sha(ref),"rows":rows,"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
       "status":"REVIEW_HOLD","reason":"INFERRED_UNOBSERVED_VENTRAL; independent native render/visual approval required","retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(m,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    sp=job["species"];ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact source changed")
    stage=out/"elongate_marine_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",sp],out,timeout,report)
    if code:raise ValueError("elongated producer refused; changed source/recipe required")
    mf=stage/"manifest.json";m=native.read_json(mf);p=PROFILES[sp]
    if (m.get("schema")!="sea-ledger-elongate-marine-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"]
        or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]):raise ValueError("elongated stage identity")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];rp=native.within(stage,row["receipt"]);r=native.read_json(rp);candidate=native.within(rp.parent,r["glb"]);a=native.actual_glb(candidate);top=a["topology"]
        if (sha(rp)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["species"]!=sp or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"]
            or a["triangles"]!=r["triangles"] or a["joints"]!=p["joints"] or set(a["clips"])!=set(r["clips"]) or len(a["clips"])!=13
            or any(top.get(k,1) for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
            or not r["body_topology"]["closedOrientedBody"] or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):
            raise ValueError("exact elongated geometry/rig candidate mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        skin=native.within(stage,row["skin_proof"])
        for file,expected in ((rp,row["receipt_sha256"]),(skin,row["skin_proof_sha256"])):
            if sha(file)!=expected:raise ValueError("proof changed")
            outputs.append({"candidate":file.relative_to(out).as_posix(),"sha256":expected,"artifact_kind":"proof"})
        if row["native_motion_proof"]:
            proof=row["native_motion_proof"];log=native.within(stage,proof["artifact"])
            if sha(log)!=proof["sha256"]:raise ValueError("native proof changed")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],
        implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mf.relative_to(out).as_posix(),stage_manifest_sha256=sha(mf),outputs=outputs,
        technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--produce",action="store_true",required=True);a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",choices=SUPPORTED,required=True);p=a.parse_args();produce(p.reference,p.output,p.species)
