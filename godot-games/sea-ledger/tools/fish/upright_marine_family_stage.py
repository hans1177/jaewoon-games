#!/usr/bin/env python3
"""Standalone exact upright marine family stage; common dispatch untouched."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools/fish"))
import flat_ray_stage as shared
native=shared.native
PROFILE="tools/fish/upright_marine_family_profiles.json"
PROFILES=json.loads((GAME/PROFILE).read_text())
SUPPORTED=frozenset(PROFILES)
RECIPE_FILES=("tools/fish/upright_marine_family_stage.py","tools/fish/upright_marine_family_generator.py",
 "tools/fish/upright_marine_family_check.py",PROFILE,"tools/fish/upright_marine_motion_probe.gd","tools/fish/flat_ray_stage.py",
 "tools/fish/fish_gltf.py","tools/fish/body_master_check.py","tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
def source_path(sp):return PROFILES[sp]["source_path"]
def sha(p):return native.digest(p)
def identity(job,jobpath,commit):
 sp=job.get("species")
 if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported upright marine source")
 p=PROFILES[sp];source=source_path(sp);rp=source.removesuffix(".png")+"_receipt.json";ref=native.validate_reference(job,jobpath)
 src,rc=shared.committed(source,commit),shared.committed(rp,commit);d=native.read_json(GAME/rp)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_blob"] or rc["blob"]!=p["receipt_blob"]
     or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
     or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
     or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"] or d.get("source_bytes")!=ref.stat().st_size
     or d.get("target_asset_key")!=p["key"] or d.get("source_review")!=p["source_review"] or d.get("project_original") is not True
     or d.get("visual_approval") is not False or d.get("production_activation") is not False):raise ValueError("exact upright source/receipt mismatch")
 if not any(n.get("id")==p["key"] and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge missing")
 if not any(native.read_json(GAME/f).get("cards",{}).get(p["key"],{}).get("name")==p["label"] and native.read_json(GAME/f).get("cards",{}).get(p["key"],{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card missing")
 rel="godot-games/sea-ledger/assets/animals/"+p["key"]+"_original.glb"
 if shared.git("ls-tree",commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing runtime preserved")
 files={f:shared.committed(f,commit) for f in RECIPE_FILES}
 return {"recipe_family":"upright_marine_family","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"implementation":files["tools/fish/upright_marine_family_generator.py"]["sha256"],"recipe_sources":files,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,stage,sp):
 from upright_marine_family_generator import produce as build
 from upright_marine_family_check import check
 stage.mkdir(exist_ok=False)
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated upright marine review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=shared.engine();rows=[]
 for lod in ("pc","mobile"):
  r=build(sp,ref,stage/lod,lod);model=stage/lod/r["glb"];proof=check(model,ref);pp=stage/lod/"fit_check.json"
  iou=proof["source_silhouette_IoU_side_front_rear"]
  if iou[0]<.93 or min(iou[1:])<.82 or proof["fin_root_vertices_inside"]<3 or proof["fin_distal_vertices_outside"]!=proof["fin_distal_vertices_total"] or proof["chart_duplicate_skin_mismatch"] or proof["weights_max_sum_error"]>1e-6 or proof["edge_stretch_min"]<.9 or proof["edge_stretch_max"]>1.12 or proof["tail_curl_release_channel_join_max_delta"]>1e-6:raise ValueError("upright fit/attachment/skin refused")
  pp.write_text(json.dumps(proof,indent=2)+"\n");motion=None;status="HOLD_TARGET43_UNAVAILABLE"
  if exe:
   motion=shared.probe(exe,stage,"upright_marine_motion_probe.gd",model,[]);m=motion["metrics"]
   good=motion["exit_code"]==0 and m.get("failures")==0 and m.get("bones")==r["joints"] and m.get("triangles")==r["triangles"] and m.get("surfaces")==2 and len(m.get("rows",[]))==8 and all(x.get("pass") is True for x in m["rows"])
   status="NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION"
  rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"fit_proof":lod+"/fit_check.json","fit_proof_sha256":sha(pp),"technical_status":status,"native_motion_proof":motion})
 m={"schema":"sea-ledger-upright-marine-stage-v1","species":sp,"source_sha256":sha(ref),"rows":rows,"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
    "status":"REVIEW_HOLD","reason":"INFERRED_HIDDEN_DEPTH_AND_CREATIVE_POSE; UNRESOLVED_PECTORAL_FINS; independent native render/visual approval required","retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (stage/"manifest.json").write_text(json.dumps(m,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("retained source changed")
 sp=job["species"];stage=out/"upright_marine_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",sp],out,timeout,report)
 if code:raise ValueError("upright marine producer refused")
 mf=stage/"manifest.json";m=native.read_json(mf)
 if m.get("schema")!="sea-ledger-upright-marine-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=key["reference_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(x["lod"] for x in m["rows"])!=["mobile","pc"]:raise ValueError("stage identity")
 outputs=[]
 for row in m["rows"]:
  rp=native.within(stage,row["receipt"]);r=native.read_json(rp);candidate=native.within(rp.parent,r["glb"]);a=native.actual_glb(candidate);top=a["topology"];lod=row["lod"]
  if sha(rp)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or r["species"]!=sp or r["lod"]!=lod or a["sha256"]!=r["glb_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["joints"] or set(a["clips"])!=set(r["clips"]) or len(a["clips"])!=8 or any(top.get(k,1) for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) or not r["body_topology"]["closedOrientedBody"] or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified")):raise ValueError("actual upright candidate mismatch")
  outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
  for f,h in ((rp,row["receipt_sha256"]),(native.within(stage,row["fit_proof"]),row["fit_proof_sha256"])):
   if sha(f)!=h:raise ValueError("proof changed")
   outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":h,"artifact_kind":"proof"})
  if row["native_motion_proof"]:
   proof=row["native_motion_proof"];log=native.within(stage,proof["artifact"])
   if sha(log)!=proof["sha256"]:raise ValueError("native proof changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
 report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mf.relative_to(out).as_posix(),stage_manifest_sha256=sha(mf),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--species",choices=SUPPORTED,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
