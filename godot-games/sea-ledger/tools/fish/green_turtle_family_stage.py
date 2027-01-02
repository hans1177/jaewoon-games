#!/usr/bin/env python3
"""Exact independent green turtle profile adapter for existing native Vibe stage."""
import argparse,json,shutil,struct,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
SUPPORTED={"green_turtle"}
PROFILE="tools/fish/green_turtle_profile.json"
SOURCE="tools/fish/references/green_turtle_reference.png"
RECEIPT=SOURCE.removesuffix(".png")+"_receipt.json"
VENTRAL="tools/fish/references/green_turtle_ventral_reference.png"
VENTRAL_RECEIPT=VENTRAL.removesuffix(".png")+"_receipt.json"
SOURCE_RECEIPT_BLOB="b8091bcf0962abe0f50c8899b5317fc020489337"
VENTRAL_RECEIPT_BLOB="da244ed4fac6543b3b8cc32485be119bd617077e"
def source_path(species):
    if species not in SUPPORTED:raise ValueError("unsupported green turtle")
    return SOURCE
def receipt_path(species):return RECEIPT
def source_asset_key(species):
    if species not in SUPPORTED:raise ValueError("unsupported green turtle")
    return "zoo_green_turtle"
def canonical_card_key(species):
    if species not in SUPPORTED:raise ValueError("unsupported green turtle")
    return "am_turtle_green"
def asset_key(species):return source_asset_key(species)
RECIPE_FILES=("tools/fish/green_turtle_family_stage.py","tools/fish/green_turtle_family.py",PROFILE,"tools/fish/cetacean_generator.py",
              "tools/fish/green_turtle_motion_probe.gd","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
              "tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json",SOURCE,RECEIPT,VENTRAL,VENTRAL_RECEIPT)
def sha(p):return native.digest(p)
def identity(job,jobpath,source_commit):
    sp=job.get("species")
    if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact green turtle profile")
    profile=native.read_json(GAME/PROFILE);ref=native.validate_reference(job,jobpath)
    src=shared.committed(SOURCE,source_commit);rc=shared.committed(RECEIPT,source_commit)
    vent=shared.committed(VENTRAL,source_commit);vc=shared.committed(VENTRAL_RECEIPT,source_commit)
    d=native.read_json(GAME/RECEIPT);vd=native.read_json(GAME/VENTRAL_RECEIPT);linked=vd.get("conditioned_on",{})
    key=source_asset_key(sp);card=canonical_card_key(sp)
    if (profile.get("schema")!="sea-ledger-green-turtle-profile-v1" or profile.get("species")!=sp or profile.get("key")!=key or profile.get("canonical_card")!=card
        or ref!=(GAME/SOURCE).resolve() or src["blob"]!=profile["source_git_blob"] or src["sha256"]!=profile["source_sha256"] or sha(ref)!=src["sha256"]
        or vent["blob"]!=profile["ventral_git_blob"] or vent["sha256"]!=profile["ventral_sha256"]
        or rc["blob"]!=SOURCE_RECEIPT_BLOB or vc["blob"]!=VENTRAL_RECEIPT_BLOB
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or vd.get("schema")!="sea-ledger-original-source-art-v1"
        or any(x.get("platform")!="godot" or x.get("target_asset_key")!=key or x.get("source_origin")!="generated_original" or x.get("project_original") is not True
               or x.get("visual_approval") is not False or x.get("production_activation") is not False for x in (d,vd))
        or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"] or d.get("source_bytes")!=ref.stat().st_size
        or vd.get("source_sha256")!=vent["sha256"] or vd.get("source_git_blob")!=vent["blob"] or vd.get("source_bytes")!=(GAME/VENTRAL).stat().st_size
        or vd.get("source_semantics_verified") is not False or vd.get("source_kind")!="supplemental_ventral_reference"
        or linked.get("source_path")!="godot-games/sea-ledger/"+SOURCE or linked.get("source_receipt_path")!="godot-games/sea-ledger/"+RECEIPT
        or linked.get("source_git_blob")!=src["blob"] or linked.get("source_sha256")!=src["sha256"] or linked.get("source_receipt_git_blob")!=rc["blob"]
        or vd.get("source_review")!="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING"):raise ValueError("green turtle exact source/supplement mismatch")
    if not any(n.get("id")==card and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(card,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing green turtle runtime preserved")
    files={p:shared.committed(p,source_commit) for p in RECIPE_FILES}
    return {"recipe_family":"green_turtle_rigid_shell_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"ventral_sha256":vent["sha256"],
            "implementation":files["tools/fish/green_turtle_family.py"]["sha256"],"recipe_sources":files,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,vent,stage,species):
    from green_turtle_family import produce as build
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated green turtle review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    for lod in ("pc","mobile"):
        r=build(ref,vent,stage/lod,lod,GAME/PROFILE)
        model=stage/lod/r["glb"];proofs=[];status="HOLD_TARGET43_UNAVAILABLE"
        if exe:
            proof=shared.probe(exe,stage,"green_turtle_motion_probe.gd",model,[]);proofs=[proof];data=proof["metrics"]
            good=(proof["exit_code"]==0 and data.get("failures")==0 and data.get("bone_count")==r["bone_count"] and data.get("triangles")==r["triangles"]
                  and len(data.get("clips",[]))==13 and len(data.get("transitions",[]))==2 and all(x.get("pass") is True for x in data["clips"]+data["transitions"]))
            status="NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proofs":proofs})
    manifest={"schema":"sea-ledger-green-turtle-family-stage-v1","species":species,"rows":rows,"source_sha256":sha(ref),"ventral_sha256":sha(vent),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
              "status":"REVIEW_HOLD","reason":"POSE_REGISTRATION_AND_INDEPENDENT_RENDER_REQUIRED; "+",".join(sorted(set(r["technical_status"] for r in rows))),
              "retry_same_identity":False,"production_activation":False,"visual_approval":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def rigid_shell_weights(p):
    # Existing GLB stage validation includes the producer's defining property:
    # every exported shell vertex is bound solely to the shell joint, not torso/limbs.
    raw=p.read_bytes();length=struct.unpack_from("<I",raw,12)[0]
    gltf=json.loads(raw[20:20+length]);binary=raw[28+length:]
    attributes=gltf["meshes"][0]["primitives"][0]["attributes"]
    def packed(name,component,pattern):
        a=gltf["accessors"][attributes[name]];v=gltf["bufferViews"][a["bufferView"]]
        if a["componentType"]!=component or a["type"]!="VEC4" or "sparse" in a or v.get("byteStride",len(pattern))!=len(pattern):return False
        count=a["count"];offset=v.get("byteOffset",0)+a.get("byteOffset",0)
        return count>0 and binary[offset:offset+count*len(pattern)]==pattern*count
    return packed("JOINTS_0",5121,bytes([1,0,0,0])) and packed("WEIGHTS_0",5126,struct.pack("<4f",1.,0.,0.,0.))
def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact green turtle original changed")
    sp=job["species"];stage=out/"green_turtle_family_stage"
    vent=GAME/VENTRAL
    if sha(vent)!=key["ventral_sha256"]:raise ValueError("retained exact ventral source changed")
    code=native.call(Path(__file__),["--produce","--reference",copy,"--ventral",vent,"--output",stage,"--species",sp],out,timeout,report)
    if code:raise ValueError("green turtle producer refused; changed recipe/input required")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-green-turtle-family-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"]
        or m.get("ventral_sha256")!=key["ventral_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]):raise ValueError("green turtle stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);candidate=native.within(p.parent,r["glb"]);a=native.actual_glb(candidate)
        if (sha(p)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["profile_sha256"]!=key["recipe_sources"][PROFILE]["sha256"]
            or r["ventral_sha256"]!=key["ventral_sha256"] or r["species"]!=sp or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["bone_count"]
            or r["bone_count"]!=9 or len(r["clips"])!=13 or set(a["clips"])!=set(r["clips"]) or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))
            or any(g[k] for g in r["geometry"].values() for k in ("boundary_edges","nonmanifold_edges","degenerate_faces"))
            or not rigid_shell_weights(candidate) or r.get("shell_rigid") is not True or r.get("ventral_plastron_source_projected") is not True or r.get("paired_fore_flippers")!=2 or r.get("paired_hind_flippers")!=2 or set(r["geometry"])!={"body","fore_l","fore_r","hind_l","hind_r","neck_head","tail"} or any(r["geometry"][n]["uv_seam_skin_mismatch"] for n in ("body","neck_head","tail")) or any(g["root_intersection_vertices"]<3 for n,g in r["geometry"].items() if n!="body")):
            raise ValueError("green turtle model/geometry/rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        for f,expected in ((p,row["receipt_sha256"]),(native.within(p.parent,"turtle_shell.png"),r["texture_sha256"]["body"]),(native.within(p.parent,"turtle_scales.png"),r["texture_sha256"]["fins"])):
            if sha(f)!=expected:raise ValueError("green turtle proof identity mismatch")
            outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":expected,"artifact_kind":"proof"})
        for proof in row["native_motion_proofs"]:
            log=native.within(stage,proof["artifact"])
            if sha(log)!=proof["sha256"]:raise ValueError("green turtle native evidence changed")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),
                  stage_manifest_sha256=sha(manifest),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--ventral",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True)
    a=p.parse_args();produce(a.reference,a.ventral,a.output,a.species)
