#!/usr/bin/env python3
"""Exact independent cephalopod external coiled shell adapter using existing native Vibe stage."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
SOURCE_RECEIPT_BLOBS={"nautilus":"fd9b2c6d6c783cbbfbc80a13a305357264528885"}
SUPPORTED=set(SOURCE_RECEIPT_BLOBS)
def source_path(species):return f"tools/fish/references/{species}_reference.png"
def receipt_path(species):return f"tools/fish/references/{species}_reference_receipt.json"
def asset_key(species):return "zoo_nautilus" if species in SUPPORTED else None
def source_asset_key(species):return "zoo_nautilus" if species in SUPPORTED else None
def canonical_card_key(species):return asset_key(species)
PROFILE="tools/fish/coiled_shell_cephalopod_profile.json"
RECIPE_FILES=("tools/fish/coiled_shell_cephalopod_family_stage.py","tools/fish/coiled_shell_cephalopod_family.py","tools/fish/baleen_family.py",PROFILE,"tools/fish/cetacean_generator.py","tools/fish/marine_iguana_family.py","tools/fish/aperture_carrier_family.py",
              "tools/fish/coiled_shell_cephalopod_motion_probe.gd","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
              "tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
def sha(p):return native.digest(p)
def identity(job,jobpath,source_commit):
    sp=job.get("species")
    if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("unsupported exact nautilus profile")
    profile=native.read_json(GAME/PROFILE)["profiles"][sp]
    source=f"tools/fish/references/{sp}_reference.png";receipt=f"tools/fish/references/{sp}_reference_receipt.json"
    ref=native.validate_reference(job,jobpath);src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);d=native.read_json(GAME/receipt)
    model_key=profile["key"];source_key=profile["source_asset_key"]
    if model_key!=asset_key(sp) or source_key!=source_asset_key(sp):raise ValueError("exact canonical external coiled shell identity changed")
    if (ref!=(GAME/source).resolve() or src["blob"]!=profile["source_git_blob"] or src["sha256"]!=profile["source_sha256"] or sha(ref)!=src["sha256"]
        or rc["blob"]!=SOURCE_RECEIPT_BLOBS[sp] or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"]
        or job.get("reference_receipt_sha256")!=rc["sha256"] or d.get("schema")!="sea-ledger-original-source-art-v1"
        or d.get("platform")!="godot" or d.get("source_origin")!="generated_original" or d.get("target_asset_key")!=source_key
        or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"] or d.get("source_bytes")!=ref.stat().st_size
        or d.get("source_review")!="authorized construction attempt only; independent model fit and native visual verification pending" or d.get("project_original") is not True
        or d.get("visual_approval") is not False or d.get("production_activation") is not False):
        raise ValueError("nautilus exact source/receipt mismatch")
    key=profile["key"]
    if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    for k in set((key,source_key)):
        rel="godot-games/sea-ledger/assets/animals/"+k+"_original.glb"
        if shared.git("ls-tree",source_commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing nautilus runtime preserved")
    files={p:shared.committed(p,source_commit) for p in RECIPE_FILES}
    return {"recipe_family":"coiled_shell_cephalopod_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "implementation":files["tools/fish/coiled_shell_cephalopod_family.py"]["sha256"],"recipe_sources":files,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
CLIPS={"Idle","Jet_Drift","Jet_Pulse","Jet_Start","Jet_Stop","Tentacle_Reach","Feed","Turn_L","Turn_R"}
def motion_valid(data):
    rows=data.get("rows",[]);joins=data.get("transitions",[])
    return (data.get("engine")=="4.3-stable (official)" and data.get("bones")==76 and data.get("failures")==0
            and len(rows)==9 and {x.get("clip") for x in rows}==CLIPS and len(joins)==2
            and {tuple(x.get("transition",[])) for x in joins}=={("Jet_Start","Jet_Drift"),("Jet_Drift","Jet_Stop")}
            and all(x.get("pass") is True for x in rows+joins)
            and all(0<=x.get("max_step_m",1)<.035 for x in rows)
            and all(0<=x.get("max_position_m",1)<.001 and 0<=x.get("max_angle_rad",1)<.003 for x in joins))
def produce(ref,stage,species):
    from coiled_shell_cephalopod_family import produce as build
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated external coiled shell source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    if exe is None:raise ValueError("exact Godot 4.3 required")
    for lod in ("pc","mobile"):
        r=build(ref,stage/lod,species,lod,GAME/PROFILE);model=stage/lod/r["glb"]
        proof=shared.probe(exe,stage,"coiled_shell_cephalopod_motion_probe.gd",model,[])
        log=stage/proof["artifact"];raw=log.read_text()
        if (proof["exit_code"]!=0 or not motion_valid(proof["metrics"])
            or not raw.startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or any("ERROR:" in line or "WARNING:" in line for line in raw.splitlines())
            or sha(model)!=r["glb_sha256"]):raise ValueError("external coiled shell exact native motion proof refused")
        # Native imported exact model; append an explicit WRAPPER identity
        # record (not falsely represented as Godot output). Distinguish the
        # two LOD proofs even if identical bone transforms yield same log.
        with log.open("a",encoding="utf-8") as h:h.write("VIBE_WRAPPER_CANDIDATE_SHA256="+sha(model)+"\n")
        proof["sha256"]=sha(log);proof["candidate_sha256"]=sha(model)
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),
                     "technical_status":"NATIVE43_TECHNICAL_MOTION_PASS","native_motion_proofs":[proof]})
    manifest={"schema":"sea-ledger-coiled-shell-cephalopod-stage-v1","species":species,"rows":rows,"source_sha256":sha(ref),
              "native_runner_sha256":shared.TARGET_43_SHA,"status":"REVIEW_HOLD",
              "reason":"Exact creative external shell cephalopod, measured side/dorsal shell outline and observed hood/tentacle traces; hidden chambers and total appendage count not reconstructed; independent visual approval pending",
              "retry_same_identity":False,"production_activation":False,"visual_approval":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact coiled shell source changed")
    sp=job["species"];stage=out/"coiled_shell_cephalopod_family_stage"
    if native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",sp],out,timeout,report):
        raise ValueError("exact coiled shell producer refused")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-coiled-shell-cephalopod-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"]
        or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
        or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("coiled shell stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);candidate=native.within(p.parent,r["glb"]);a=native.actual_glb(candidate)
        contact=r.get("visible_trace_metrics",[]);fits=r.get("shell_source_outline_iou",{});top=a["topology"]
        if (row["technical_status"]!="NATIVE43_TECHNICAL_MOTION_PASS" or r.get("schema")!="sea-ledger-coiled-shell-cephalopod-producer-v1" or r.get("asset_key")!=asset_key(sp)
            or sha(p)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["profile_sha256"]!=key["recipe_sources"][PROFILE]["sha256"]
            or r["species"]!=sp or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["bone_count"] or r["bone_count"]!=76
            or set(a["clips"])!=CLIPS or set(r["clips"])!=CLIPS or not 0<r["triangles"]<=(30000 if lod=="pc" else 12000)
            or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))
            or any(g[k] for g in r["geometry"].values() for k in ("boundary_edges","nonmanifold_edges","degenerate_faces"))
            or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
            or len(contact)!=14 or {x.get("strand") for x in contact}!=set(range(1,15))
            or any(x.get("root_contact_vertices",0)<3 or x.get("front_chromatic_support_within12px",0)<.85 for x in contact)
            or r.get("hood_root_contact_vertices",0)<10 or r.get("hood_front_outline_iou",0)<.88
            or r.get("shell_cavity_ray_count")!=25 or r.get("shell_min_ray_recess_m",0)<.06 or r.get("shell_rim_min_m",0)<.012 or r.get("shell_aperture_projected_area_m2",0)<.08
            or min(fits.get("side",0),fits.get("dorsal",0))<.72
            or len(row["native_motion_proofs"])!=1):
            raise ValueError("exact external coiled shell source geometry/rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        outputs.append({"candidate":p.relative_to(out).as_posix(),"sha256":sha(p),"artifact_kind":"proof"})
        proof=row["native_motion_proofs"][0];log=native.within(stage,proof["artifact"]);raw=log.read_text();mm=[json.loads(x) for x in raw.splitlines() if x.startswith("{")]
        if (sha(log)!=proof["sha256"] or proof["exit_code"]!=0 or proof.get("candidate_sha256")!=a["sha256"] or mm!=[proof["metrics"]]
            or not motion_valid(proof["metrics"]) or not raw.startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or any("ERROR:" in x or "WARNING:" in x for x in raw.splitlines())
            or raw.splitlines()[-1]!="VIBE_WRAPPER_CANDIDATE_SHA256="+a["sha256"]):raise ValueError("float exact native motion evidence changed")
        outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),
                  stage_manifest_sha256=sha(manifest),outputs=outputs,technical_motion_verified=True,
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True)
    a=p.parse_args();produce(a.reference,a.output,a.species)
