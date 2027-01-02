#!/usr/bin/env python3
"""Exact independent sea lion profile adapter for existing native Vibe stage."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
SUPPORTED={"sea_lion"}
PROFILE="tools/fish/otariid_family_profile.json"
PARENT="tools/fish/references/sea_lion_reference.png"
PARENT_RECEIPT=PARENT.removesuffix(".png")+"_receipt.json"
PARENT_SHA="67a76e6906107f53e232dc18cdcd79d0178bcecc0fded93676dd03388b29e248"
PARENT_BLOB="e6ebb6b807a26666c32e23ffa4b80e3aca3af58b"
PARENT_RECEIPT_BLOB="60dcfaefbb0817e00aef230de6e5726016217c95"
SOURCE="tools/fish/references/sea_lion_aligned_swim_side_dorsal.png"
RECEIPT=SOURCE.removesuffix(".png")+"_receipt.json"
SOURCE_RECEIPT_BLOB="c456f47afa59c307badc89e4e7e7c644d69cb95b"
def source_path(species):
    if species not in SUPPORTED:raise ValueError("unsupported otariid")
    return SOURCE
def receipt_path(species):return RECEIPT
def asset_key(species):return "zoo_sea_lion" if species in SUPPORTED else None
RECIPE_FILES=("tools/fish/otariid_family_stage.py","tools/fish/otariid_family.py","tools/fish/baleen_family.py",PROFILE,"tools/fish/cetacean_generator.py",
              "tools/fish/pinniped_motion_probe.gd","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
              "tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json",
              PARENT,PARENT_RECEIPT,SOURCE,RECEIPT)
def sha(p):return native.digest(p)
def identity(job,jobpath,source_commit):
    sp=job.get("species")
    if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact sea lion profile")
    profile=native.read_json(GAME/PROFILE)["profile"];ref=native.validate_reference(job,jobpath)
    src=shared.committed(SOURCE,source_commit);rc=shared.committed(RECEIPT,source_commit)
    parent=shared.committed(PARENT,source_commit);parent_receipt=shared.committed(PARENT_RECEIPT,source_commit)
    d=native.read_json(GAME/RECEIPT);pd=native.read_json(GAME/PARENT_RECEIPT)
    if (ref!=(GAME/SOURCE).resolve() or src["blob"]!=profile["source_git_blob"] or src["sha256"]!=profile["source_sha256"] or sha(ref)!=src["sha256"]
        or rc["blob"]!=SOURCE_RECEIPT_BLOB or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or parent["blob"]!=PARENT_BLOB or parent["sha256"]!=PARENT_SHA or parent_receipt["blob"]!=PARENT_RECEIPT_BLOB
        or pd.get("source_sha256")!=PARENT_SHA or pd.get("source_git_blob")!=PARENT_BLOB or pd.get("target_asset_key")!="zoo_sea_lion"
        or pd.get("platform")!="godot" or pd.get("source_origin")!="generated_original" or pd.get("project_original") is not True
        or pd.get("visual_approval") is not False or pd.get("production_activation") is not False
        or d.get("schema")!="sea-ledger-native-reference-supplement-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("target_asset_key")!="zoo_sea_lion" or d.get("parent_source_sha256")!=PARENT_SHA or d.get("parent_source_git_blob")!=PARENT_BLOB
        or d.get("parent_receipt_git_blob")!=PARENT_RECEIPT_BLOB or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"]
        or d.get("source_bytes")!=ref.stat().st_size or d.get("project_original") is not True or d.get("construction_attempt") is not True
        or d.get("source_semantics_verified") is not False or d.get("visual_approval") is not False or d.get("production_activation") is not False
        or d.get("source_review")!="HOLD_COMPLEMENTARY_CANDIDATE; independent geometry and anatomy verification pending"):raise ValueError("sea lion exact source/supplement mismatch")
    key=profile["key"]
    if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing sea lion runtime preserved")
    files={p:shared.committed(p,source_commit) for p in RECIPE_FILES}
    return {"recipe_family":"pinniped_otariid_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "implementation":files["tools/fish/otariid_family.py"]["sha256"],"recipe_sources":files,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,stage,species):
    from otariid_family import produce as build
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated sea lion review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    for lod in ("pc","mobile"):
        r=build(ref,stage/lod,lod,GAME/PROFILE)
        model=stage/lod/r["glb"];proofs=[];status="HOLD_TARGET43_UNAVAILABLE"
        if exe:
            proof=shared.probe(exe,stage,"pinniped_motion_probe.gd",model,["otariid"]);proofs=[proof];data=proof["metrics"]
            good=(proof["exit_code"]==0 and data.get("failures")==0 and data.get("bone_count")==r["bone_count"] and data.get("triangles")==r["triangles"]
                  and len(data.get("clips",[]))==13 and len(data.get("transitions",[]))==2 and all(x.get("pass") is True for x in data["clips"]+data["transitions"]))
            status="NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proofs":proofs})
    manifest={"schema":"sea-ledger-otariid-family-stage-v1","species":species,"rows":rows,"source_sha256":sha(ref),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
              "status":"REVIEW_HOLD","reason":"UNOBSERVED_VENTRAL_TRUE_FRONT_AND_INDEPENDENT_RENDER_REQUIRED; "+",".join(sorted(set(r["technical_status"] for r in rows))),
              "retry_same_identity":False,"production_activation":False,"visual_approval":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact sea lion original changed")
    sp=job["species"];stage=out/"otariid_family_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",sp],out,timeout,report)
    if code:raise ValueError("sea lion producer refused; changed recipe/input required")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-otariid-family-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"]
        or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]):raise ValueError("sea lion stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);candidate=native.within(p.parent,r["glb"]);a=native.actual_glb(candidate)
        if (sha(p)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["profile_sha256"]!=key["recipe_sources"][PROFILE]["sha256"]
            or r["species"]!=sp or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["bone_count"]
            or r["bone_count"]!=12 or len(r["clips"])!=13 or set(a["clips"])!=set(r["clips"]) or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))
            or any(g[k] for g in r["geometry"].values() for k in ("boundary_edges","nonmanifold_edges","degenerate_faces"))
            or r.get("paired_external_ears")!=2 or r.get("motion_family")!="fore_flipper_propulsion" or r.get("external_dorsal_fin") is not False or r.get("paired_fore_flippers")!=2 or r.get("paired_hind_flippers")!=2 or set(r["geometry"])!={"body","fore_l","fore_r","hind_l","hind_r","ear_l","ear_r"} or r["geometry"]["body"]["uv_seam_skin_mismatch"] or any(g["root_intersection_vertices"]<3 for n,g in r["geometry"].items() if n!="body")):
            raise ValueError("sea lion model/geometry/rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        for f,expected in ((p,row["receipt_sha256"]),(native.within(p.parent,"baleen_body.png"),r["texture_sha256"]["body"]),(native.within(p.parent,"baleen_fins.png"),r["texture_sha256"]["fins"])):
            if sha(f)!=expected:raise ValueError("sea lion proof identity mismatch")
            outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":expected,"artifact_kind":"proof"})
        for proof in row["native_motion_proofs"]:
            log=native.within(stage,proof["artifact"])
            if sha(log)!=proof["sha256"]:raise ValueError("sea lion native evidence changed")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),
                  stage_manifest_sha256=sha(manifest),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True)
    a=p.parse_args();produce(a.reference,a.output,a.species)
