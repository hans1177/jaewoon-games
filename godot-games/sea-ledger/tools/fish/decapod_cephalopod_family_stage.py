#!/usr/bin/env python3
"""Exact corrected two-source 8+2 cephalopod adapter using existing native Vibe stage."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
SOURCE_RECEIPT_BLOBS={"squid_giant":"1d36f8908f4577a9ff402e54c684fc1c76892514","cuttlefish":"199a7eacefbd0ac9349f64c6535c66c9b86a89d5"}
SUPPORTED=set(SOURCE_RECEIPT_BLOBS)
def source_path(species):return f"tools/fish/references/{species}_reference.png"
def receipt_path(species):return f"tools/fish/references/{species}_reference_receipt.json"
def asset_key(species):return "zoo_"+species if species in SUPPORTED else None
def source_asset_key(species):return "zoo_"+species if species in SUPPORTED else None
def canonical_card_key(species):return asset_key(species)
PROFILE="tools/fish/decapod_cephalopod_profiles.json"
RECIPE_FILES=("tools/fish/decapod_cephalopod_family_stage.py","tools/fish/decapod_cephalopod_family.py","tools/fish/baleen_family.py",PROFILE,"tools/fish/cetacean_generator.py","tools/fish/marine_iguana_family.py","tools/fish/aperture_carrier_family.py",
              "tools/fish/decapod_cephalopod_motion_probe.gd","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
              "tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
def sha(p):return native.digest(p)
def profile(species):
    d=native.read_json(GAME/PROFILE)
    if d.get("schema")!="sea-ledger-8plus2-cephalopod-profiles-v1" or species not in SUPPORTED:raise ValueError("unsupported exact decapod profile")
    return d["profiles"][species]
def identity(job,jobpath,source_commit):
    sp=job.get("species")
    if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact decapod profile")
    p=profile(sp);source=source_path(sp);receipt=receipt_path(sp);supp=p["supplement_path"];sr=p["supplement_receipt_path"]
    ref=native.validate_reference(job,jobpath);src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);sv=shared.committed(supp,source_commit);rv=shared.committed(sr,source_commit)
    d=native.read_json(GAME/receipt);v=native.read_json(GAME/sr);parent=v.get("parent",{});suppdoc=v.get("supplement",{})
    if (ref!=(GAME/source).resolve() or src["blob"]!=p["source_git_blob"] or src["sha256"]!=p["source_sha256"] or sha(ref)!=src["sha256"]
        or rc["blob"]!=SOURCE_RECEIPT_BLOBS[sp] or rc["blob"]!=p["source_receipt_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("target_asset_key")!=asset_key(sp) or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"]
        or d.get("source_bytes")!=p["source_bytes"] or d.get("source_bytes")!=ref.stat().st_size
        or d.get("source_review")!="HOLD_LAYOUT_ANATOMY_PENDING; no visual approval" or d.get("project_original") is not True
        or d.get("visual_approval") is not False or d.get("production_activation") is not False
        or p.get("key")!=asset_key(sp) or sv["blob"]!=p["supplement_git_blob"] or sv["sha256"]!=p["supplement_sha256"]
        or rv["blob"]!=p["supplement_receipt_blob"] or (GAME/supp).stat().st_size!=p["supplement_bytes"]
        or v.get("target_asset_key")!=asset_key(sp) or v.get("platform")!="godot" or v.get("project_original") is not True
        or v.get("visual_approval") is not False or v.get("production_activation") is not False):
        raise ValueError("exact corrected decapod parent/supplement identity mismatch")
    pre="godot-games/sea-ledger/"
    if sp=="squid_giant":
        obs=v.get("visual_review",{})
        if (v.get("schema")!="sea-ledger-original-source-supplement-v1" or parent.get("path")!=pre+source
            or parent.get("git_blob")!=src["blob"] or parent.get("sha256")!=src["sha256"] or parent.get("receipt_path")!=pre+receipt
            or parent.get("receipt_git_blob")!=rc["blob"] or parent.get("unchanged") is not True
            or suppdoc.get("path")!=pre+supp or suppdoc.get("git_blob")!=sv["blob"] or suppdoc.get("sha256")!=sv["sha256"]
            or suppdoc.get("bytes")!=p["supplement_bytes"] or suppdoc.get("source_origin")!="generated_original_supplement"
            or suppdoc.get("provider_authenticated") is not False or obs.get("status")!="VISIBLE_DISTAL_COUNT_PASS_ONLY"
            or (obs.get("left_short_arms"),obs.get("right_short_arms"),obs.get("long_feeding_tentacles"),obs.get("visible_total_tips"))!=(4,4,2,10)
            or obs.get("all_tips_within_frame") is not True or v.get("source_review")!="HOLD_ENGINE_TOPOLOGY_ROOT_ATTACHMENT_AND_VIEW_CORRESPONDENCE_PENDING; visible distal count passed only"):
            raise ValueError("exact squid corrected source receipt refused")
    else:
        obs=v.get("visible_anatomy_observation",{})
        if (v.get("schema")!="sea-ledger-cuttlefish-source-supplement-v1" or parent.get("source_path")!=pre+source
            or parent.get("source_git_blob")!=src["blob"] or parent.get("source_sha256")!=src["sha256"] or parent.get("receipt_path")!=pre+receipt
            or parent.get("receipt_git_blob")!=rc["blob"] or parent.get("preserved") is not True
            or suppdoc.get("archive_path")!=pre+supp or suppdoc.get("source_git_blob")!=sv["blob"] or suppdoc.get("source_sha256")!=sv["sha256"]
            or suppdoc.get("source_bytes")!=p["supplement_bytes"] or v.get("authenticated_provider_receipt") is not False
            or v.get("source_origin")!="built_in_imagegen_parent_conditioned_generated_supplement"
            or v.get("dispatch_authorized") is not False or v.get("original_replaced") is not False
            or (obs.get("visible_short_arm_count"),obs.get("visible_long_feeding_club_count"),obs.get("visible_total_distal_tip_count"))!=(8,2,10)
            or obs.get("no_visible_extra_central_arm") is not True or v.get("source_review")!="SUPPLEMENT_VISIBLE_TIP_COUNT_8_PLUS_2_OBSERVED; HOLD_SPECIALIST_REVIEW"):
            raise ValueError("exact cuttlefish corrected source receipt refused")
    key=p["key"]
    if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing cephalopod runtime preserved")
    files={q:shared.committed(q,source_commit) for q in (*RECIPE_FILES,source,receipt,supp,sr)}
    return {"recipe_family":"decapod_cephalopod_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "supplement_sha256":sv["sha256"],"supplement_receipt_sha256":rv["sha256"],
            "implementation":files["tools/fish/decapod_cephalopod_family.py"]["sha256"],"recipe_sources":files,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
CLIPS={"Idle","Jet_Drift","Jet_Pulse","Jet_Start","Jet_Stop","Arm_Fan","Tentacle_Reach","Feed","Turn_L","Turn_R"}
BONES={"squid_giant":61,"cuttlefish":69}
def motion_valid(data,sp):
    rows=data.get("rows",[]);joins=data.get("transitions",[])
    return (data.get("engine")=="4.3-stable (official)" and data.get("bones")==BONES[sp] and data.get("failures")==0
            and len(rows)==10 and {x.get("clip") for x in rows}==CLIPS and len(joins)==2
            and {tuple(x.get("transition",[])) for x in joins}=={("Jet_Start","Jet_Drift"),("Jet_Drift","Jet_Stop")}
            and all(x.get("pass") is True for x in rows+joins)
            and all(0<=x.get("max_step_m",1)<.035 for x in rows)
            and all(0<=x.get("max_position_m",1)<.001 and 0<=x.get("max_angle_rad",1)<.003 for x in joins))
def produce(ref,stage,species):
    from decapod_cephalopod_family import produce as build
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated external decapod source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    if exe is None:raise ValueError("exact Godot 4.3 required")
    for lod in ("pc","mobile"):
        r=build(ref,GAME/profile(species)["supplement_path"],stage/lod,species,lod,GAME/PROFILE);model=stage/lod/r["glb"]
        proof=shared.probe(exe,stage,"decapod_cephalopod_motion_probe.gd",model,[])
        log=stage/proof["artifact"];raw=log.read_text()
        if (proof["exit_code"]!=0 or not motion_valid(proof["metrics"],species)
            or not raw.startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or any("ERROR:" in line or "WARNING:" in line for line in raw.splitlines())
            or sha(model)!=r["glb_sha256"]):raise ValueError("external decapod exact native motion proof refused")
        # Native imported exact model; append an explicit WRAPPER identity
        # record (not falsely represented as Godot output). Distinguish the
        # two LOD proofs even if identical bone transforms yield same log.
        with log.open("a",encoding="utf-8") as h:h.write("VIBE_WRAPPER_CANDIDATE_SHA256="+sha(model)+"\n")
        proof["sha256"]=sha(log);proof["candidate_sha256"]=sha(model)
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),
                     "technical_status":"NATIVE43_TECHNICAL_MOTION_PASS","native_motion_proofs":[proof]})
    manifest={"schema":"sea-ledger-8plus2-cephalopod-stage-v1","species":species,"rows":rows,"source_sha256":sha(ref),"supplement_sha256":sha(GAME/profile(species)["supplement_path"]),
              "native_runner_sha256":shared.TARGET_43_SHA,"status":"REVIEW_HOLD",
              "reason":"Exact parent mantle and species fin outlines, parent-linked corrected supplement eight visible short arms and two long clubs; inferred occluded roots/depth and no hidden organs/sucker-count claim; independent visual approval pending",
              "retry_same_identity":False,"production_activation":False,"visual_approval":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact decapod source changed")
    sp=job["species"];stage=out/"decapod_cephalopod_family_stage"
    if native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",sp],out,timeout,report):
        raise ValueError("exact decapod producer refused")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-8plus2-cephalopod-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"]
        or m.get("supplement_sha256")!=key["supplement_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
        or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("decapod stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);candidate=native.within(p.parent,r["glb"]);a=native.actual_glb(candidate)
        contact=r.get("arm_metrics",[]);fits=r.get("parent_mantle_outline_iou",{});top=a["topology"]
        if (row["technical_status"]!="NATIVE43_TECHNICAL_MOTION_PASS" or r.get("schema")!="sea-ledger-8plus2-cephalopod-producer-v1" or r.get("asset_key")!=asset_key(sp)
            or sha(p)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["profile_sha256"]!=key["recipe_sources"][PROFILE]["sha256"]
            or r["species"]!=sp or r.get("supplement_sha256")!=key["supplement_sha256"] or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["bone_count"] or r["bone_count"]!=BONES[sp]
            or set(a["clips"])!=CLIPS or set(r["clips"])!=CLIPS or not 0<r["triangles"]<=(30000 if lod=="pc" else 12000)
            or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))
            or any(g[k] for g in r["geometry"].values() for k in ("boundary_edges","nonmanifold_edges","degenerate_faces"))
            or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
            or len(contact)!=10 or {x.get("arm") for x in contact}!=set(range(1,11))
            or sum(x.get("kind")=="short" for x in contact)!=8 or sum(x.get("kind")=="club" for x in contact)!=2
            or any(x.get("root_contact_vertices",0)<3 or x.get("source_support_within12px",0)<.84 or x.get("tip_distance_px",99)>12 for x in contact)
            or r.get("visible_short_arms")!=8 or r.get("visible_feeding_clubs")!=2 or r.get("distinct_tip_min_distance_px",0)<15
            or len(r.get("club_width_to_stem_ratios",[]))!=2 or min(r["club_width_to_stem_ratios"])<1.9 or r.get("long_club_to_short_reach_ratio",0)<1.25
            or r.get("fin_kind")!=profile(sp)["fin_kind"] or min(r.get("fin_root_contact_vertices",{"missing":0}).values())<3
            or r.get("parent_dorsal_mantle_fin_iou",0)<.70 or r.get("appendage_projection_iou",0)<.68
            or min(fits.get("side",0),fits.get("dorsal",0))<.82
            or len(row["native_motion_proofs"])!=1):
            raise ValueError("exact external decapod source geometry/rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        outputs.append({"candidate":p.relative_to(out).as_posix(),"sha256":sha(p),"artifact_kind":"proof"})
        proof=row["native_motion_proofs"][0];log=native.within(stage,proof["artifact"]);raw=log.read_text();mm=[json.loads(x) for x in raw.splitlines() if x.startswith("{")]
        if (sha(log)!=proof["sha256"] or proof["exit_code"]!=0 or proof.get("candidate_sha256")!=a["sha256"] or mm!=[proof["metrics"]]
            or not motion_valid(proof["metrics"],sp) or not raw.startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or any("ERROR:" in x or "WARNING:" in x for x in raw.splitlines())
            or raw.splitlines()[-1]!="VIBE_WRAPPER_CANDIDATE_SHA256="+a["sha256"]):raise ValueError("float exact native motion evidence changed")
        outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],supplement_sha256=key["supplement_sha256"],
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),
                  stage_manifest_sha256=sha(manifest),outputs=outputs,technical_motion_verified=True,
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True)
    a=p.parse_args();produce(a.reference,a.output,a.species)
