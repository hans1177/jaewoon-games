#!/usr/bin/env python3
"""Exact three-source giant clam adapter: existing native Vibe review route only."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
try:from . import flat_ray_stage as shared
except ImportError:import flat_ray_stage as shared
SOURCES=("56fd2734abd2bca225f603eb31927d7165cc85b75a9b5c192b738d942914d0ba","c25ec960a48e82a3fbedadf790cce5cf7955ddd787c0cb54c6f5ec0c1eafcff9","8d60a71e6c2c9e1405ea04ba175458ee620e9aad1e3837e7fd2a8e1be4cde03b")
CLIPS=("Idle","Open","Inspect_Open","Close","Alert_Close")
SUPPORTED={"giant_clam"}
FAMILY="giant_clam_three_source"
SCHEMA="sea-ledger-giant-clam-three-source-candidate-v1"
BASE="tools/fish/references/giant_clam_reference.png"
BASE_RECEIPT="tools/fish/references/giant_clam_reference_receipt.json"
ARCHIVE="tools/fish/evidence/source_archive/"
CLOSED=ARCHIVE+"giant_clam_closed_lip.png"
CLOSED_REC=ARCHIVE+"giant_clam_closed_lip_observation.json"
REAR=ARCHIVE+"giant_clam_rear_hinge.png"
REAR_REC=ARCHIVE+"giant_clam_rear_hinge_observation.json"
BOUND={
 BASE:"ca7ef744cab2d7be8d276ec1f5e22dde8a84d9a3",
 BASE_RECEIPT:"5c03d3c87918f5a75d20872cfbe8ffa50b5b3b0d",
 CLOSED:"5d889219f98f772489b65ead2ffe95ecf434626d",
 CLOSED_REC:"96085730891c81820442bc06b22245d0e9749627",
 REAR:"581e2b208e9a352838e8b75f824b914698ff14d6",
 REAR_REC:"e43d871fdea82187f57b4679f2ecc5d5840685bd"}
GEN="tools/fish/giant_clam_generator.py";PROBE="tools/fish/giant_clam_motion_probe.gd"
def source_path(sp):
 if sp not in SUPPORTED:raise ValueError("exact giant clam route only")
 return BASE
def canonical_card_key(sp):
 if sp not in SUPPORTED:raise ValueError("exact giant clam route only")
 return "zoo_giant_clam"
def sha(p):return native.digest(p)
def identity(job,jobpath,commit):
 if job.get("species") not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("exact giant clam route only")
 ref=native.validate_reference(job,jobpath)
 bound={p:shared.committed(p,commit) for p in BOUND}
 if any(bound[p]["blob"]!=b for p,b in BOUND.items()) or [bound[p]["sha256"] for p in (BASE,CLOSED,REAR)]!=list(SOURCES):raise ValueError("exact giant clam source identity changed")
 d=native.read_json(GAME/BASE_RECEIPT)
 if (ref!=(GAME/BASE).resolve() or job.get("reference_sha256")!=SOURCES[0]
     or job.get("reference_receipt_sha256")!=bound[BASE_RECEIPT]["sha256"] or job.get("reference_proof")!="source_receipt_sha256:"+bound[BASE_RECEIPT]["sha256"]
     or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original" or d.get("project_original") is not True
     or d.get("target_asset_key")!="zoo_giant_clam" or d.get("source_sha256")!=SOURCES[0] or d.get("source_git_blob")!=BOUND[BASE] or d.get("source_bytes")!=ref.stat().st_size
     or d.get("source_review")!="HOLD_POSE_LAYOUT; no visual approval" or any(d.get(k) is not False for k in ("visual_approval","production_activation"))):raise ValueError("exact giant clam original receipt mismatch")
 for source,receipt,schema,want in ((CLOSED,CLOSED_REC,"sea-ledger-giant-clam-closed-lip-observation-v1",SOURCES[1]),
                                     (REAR,REAR_REC,"sea-ledger-giant-clam-rear-hinge-observation-v1",SOURCES[2])):
  p=native.read_json(GAME/receipt)
  if (p.get("source_path")!=source or p.get("schema")!=schema or p.get("target_asset_key")!="zoo_giant_clam" or p.get("platform")!="godot" or p.get("source_sha256")!=want or p.get("source_git_blob")!=BOUND[source] or p.get("source_bytes")!=(GAME/source).stat().st_size
      or p.get("source_origin")!="generated_original_conditioned_supplement" or any(p.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))):raise ValueError("exact giant clam supplemental receipt mismatch")
  parent=p.get("parent",{}) if source==CLOSED else p.get("parents",[{}])[0]
  if parent.get("source_sha256")!=SOURCES[0] or (parent.get("source_git_blob",parent.get("git_blob"))!=BOUND[BASE]):raise ValueError("supplement parent mismatch")
  if source==REAR and (len(p["parents"])!=2 or p["parents"][1].get("source_sha256")!=SOURCES[1] or p["parents"][1].get("git_blob")!=BOUND[CLOSED]):raise ValueError("rear supplement absent closed parent binding")
 files=("tools/fish/giant_clam_stage.py",GEN,PROBE,"tools/fish/bivalve_generator.py","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
 bindings={p:shared.committed(p,commit) for p in files};bindings.update(bound)
 key="zoo_giant_clam"
 if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical zoology slot absent")
 if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical zoology card absent")
 rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
 if shared.git("ls-tree",commit,"--",rel) or (ROOT/rel).exists():raise ValueError("existing live clam asset preserved")
 return {"recipe_family":FAMILY,"reference_sha256":SOURCES[0],"source_receipt_sha256":bound[BASE_RECEIPT]["sha256"],"source_parent_sha256s":list(SOURCES[1:]),"recipe_sources":bindings,
         "implementation":bindings[GEN]["sha256"],"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def native_status(stage,proof):
 m=proof["metrics"];raw=(stage/proof["artifact"]).read_text();lines=raw.splitlines()
 errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
 dummy=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
 good=(proof["exit_code"]==0 and m.get("failures")==0 and (not errors or dummy) and m.get("bones")==3 and m.get("meshes")==4 and len(m.get("rows",[]))==5 and all(x.get("pass") is True for x in m["rows"]))
 return ("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy else "NATIVE43_TECHNICAL_MOTION_PASS") if good else "HOLD_NATIVE_MOTION"
def produce(original,closed,rear,stage):
 # Planning imports this adapter before native numeric deps are installed.
 from giant_clam_generator import produce as build,SOURCES as actual_sources,CLIPS as actual_clips
 if tuple(actual_sources)!=SOURCES or tuple(actual_clips)!=CLIPS:raise ValueError("clam generator/profile identity mismatch")
 stage.mkdir(exist_ok=False)
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated three-source giant clam review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=shared.engine();rows=[]
 for lod in ("pc","mobile"):
  r=build(original,closed,rear,stage/lod,lod);model=stage/lod/r["glb"];proof=None;status="HOLD_TARGET43_UNAVAILABLE"
  if exe:
   proof=shared.probe(exe,stage,Path(PROBE).name,model,[]);status=native_status(stage,proof)
  rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proof":proof})
 manifest={"schema":"sea-ledger-marine-specialist-stage-v1","species":"giant_clam","source_sha256":SOURCES[0],"source_parent_sha256s":list(SOURCES[1:]),"rows":rows,
     "native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD","reason":"Three observed source projections, artistic inferred hidden depth/thickness, independent visual/native render approval separate","retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath)
 # Exact retained source bytes supplied to isolated bounded producer.
 paths=[]
 for src,name,want in ((ref,"original_reference.png",SOURCES[0]),(GAME/CLOSED,"closed_lip_reference.png",SOURCES[1]),(GAME/REAR,"rear_hinge_reference.png",SOURCES[2])):
  dest=out/name;shutil.copyfile(src,dest)
  if sha(dest)!=want:raise ValueError("clam source changed")
  paths.append(dest)
 stage=out/"marine_stage"
 code=native.call(Path(__file__),["--original",paths[0],"--closed",paths[1],"--rear",paths[2],"--output",stage],out,timeout,report)
 if code:report.update(status="HOLD",reason="three-source clam producer refused; changed recipe required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-marine-specialist-stage-v1" or m.get("species")!="giant_clam" or m.get("source_sha256")!=SOURCES[0] or m.get("source_parent_sha256s")!=list(SOURCES[1:]) or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):raise ValueError("clam stage manifest mismatch")
 outputs=[]
 for row in m["rows"]:
  lod=row["lod"];rp=native.within(stage,row["receipt"]);r=native.read_json(rp);fits=r["source_projection_fits"];clear=r["seam_plane_motion"]
  if (sha(rp)!=row["receipt_sha256"] or r.get("schema")!=SCHEMA or r.get("species")!="giant_clam" or r.get("source_sha256")!=SOURCES[0] or r.get("source_parent_sha256s")!=list(SOURCES[1:]) or r.get("lod")!=lod
      or any(r["geometry"][k].get("actual_inner_grid_attachment_vertices",0)<=0 or r["geometry"][k].get("max_attachment_inset_m")!=.00015 for k in ("mantle_lower","mantle_upper"))
      or fits["rear_projected_outline_iou"]<.97 or fits["closed_lip_projected_outline_iou"]<.90 or clear["angle_samples"]!=121 or clear["moving_min_y_m"]<=0 or clear["fixed_max_y_m"]>=0
      or any(r.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):raise ValueError("clam producer receipt/projection mismatch")
  candidate=native.within(rp.parent,r["glb"]);a=native.actual_glb(candidate)
  if (a["sha256"]!=r["glb_sha256"] or a["joints"]!=3 or a["triangles"]!=r["triangles"] or not 0<a["triangles"]<=(35000 if lod=="pc" else 12000) or set(a["clips"])!=set(CLIPS) or any(a["topology"][k]!=0 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):raise ValueError("clam exact geometry/rig mismatch")
  outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]});outputs.append({"candidate":rp.relative_to(out).as_posix(),"sha256":sha(rp),"artifact_kind":"proof"})
  proof=row["native_motion_proof"]
  if proof:
   log=native.within(stage,proof["artifact"])
   if sha(log)!=proof["sha256"] or native_status(stage,proof)!=row["technical_status"]:raise ValueError("clam native motion proof changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
 outputs.append({"candidate":manifest.relative_to(out).as_posix(),"sha256":sha(manifest),"artifact_kind":"proof"})
 good=all(r["technical_status"] in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD") for r in m["rows"])
 report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=FAMILY,reference_sha256=SOURCES[0],source_parent_sha256s=list(SOURCES[1:]),implementation_sha256=key["implementation"],original_reference_copy=paths[0].relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),outputs=outputs,technical_motion_verified=good,native_43_motion_proof={"status":"NATIVE43_TECHNICAL_MOTION_PASS" if all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]) else ("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if good else "HOLD_NATIVE_MOTION"),"engine_sha256":m["native_runner_sha256"]},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--original",type=Path,required=True);p.add_argument("--closed",type=Path,required=True);p.add_argument("--rear",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args();produce(a.original,a.closed,a.rear,a.output)
