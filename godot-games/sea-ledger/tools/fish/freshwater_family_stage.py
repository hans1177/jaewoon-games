#!/usr/bin/env python3
"""Exact freshwater family adapter using the existing fusiform maker.
The creative historical carp is review-only, not an ornamental koi replacement.
"""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
import flat_ray_stage as shared
BOUNDS={
 "piranha":("50b191aef5ffa231375068b44ede80326efb3391","52ae848e55973c21efa027a8ea1139d0828680d0",15,"am_piranha"),
 "koi":("53793377547a946b1ff4ef1ac0c25d7869eba79f","f65ac61c9dfb6dc2e3ceef24138cadd519cedb62",18,"zoo_koi")}
SUPPORTED=set(BOUNDS)
SOURCE_SHA={"piranha":"5ac050953755ce893ede6df60e34b195917c0a60714ccff7baad732d010d26e8","koi":"8932ca2bb3d77b60bad8b5d34797e4ffb6a3da16c740dbeffc7226a124cabfad"}
def source_path(sp):return "tools/fish/references/"+sp+"_reference.png"
def source_asset_key(sp):return BOUNDS[sp][3]
def canonical_card_key(sp):return source_asset_key(sp)
def composite_origin(sp):return "generated_original_composite" if sp=="koi" else "generated_original"
def identity(job,jobpath,source_commit):
 sp=job.get("species")
 if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact freshwater profile")
 ref=native.validate_reference(job,jobpath);source=source_path(sp);receipt=source[:-4]+"_receipt.json"
 src,rc=(shared.committed(x,source_commit) for x in (source,receipt));d=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or (src["blob"],rc["blob"])!=BOUNDS[sp][:2] or native.digest(ref)!=SOURCE_SHA[sp]
     or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
     or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("species")!=sp or d.get("target_asset_key")!=source_asset_key(sp)
     or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"] or d.get("source_bytes")!=ref.stat().st_size
     or d.get("source_origin")!=composite_origin(sp) or d.get("project_original") is not True or d.get("layout")!="side, dorsal, front"
     or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","rig_generated","native_render_verified","visual_approval","production_activation"))):
  raise ValueError("exact freshwater original provenance mismatch")
 parents=[]
 if sp=="koi":
  # Preserve exact historical bronze source and both independently committed
  # raw parents. No generated ornamental color or game replacement.
  for key,path in (("parent_source","tools/fish/ref/koi.png"),("supplement_source","tools/fish/references/koi_front_dorsal_reference.png")):
   p=d[key];actual=shared.committed(path,source_commit)
   if (p.get("path")!=path or p.get("sha256")!=actual["sha256"] or p.get("git_blob")!=actual["blob"] or p.get("bytes")!=(GAME/path).stat().st_size):raise ValueError("exact carp composite parent mismatch")
   parents.append(path)
  if d.get("assembly")!={"canvas":[2000,2024],"background":[200,200,200],"side_paste":[0,0],"supplement_paste":[232,1000],"interpolation":"none; raw retained unchanged"}:raise ValueError("exact carp unscaled assembly mismatch")
 key=source_asset_key(sp)
 if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge slot absent")
 if not any(native.read_json(GAME/p).get("cards",{}).get(key,{}).get("field")=="Zoology" for p in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical zoology card absent")
 rel="godot-games/sea-ledger/assets/animals/zoo_"+sp+"_original.glb"
 if shared.git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():raise ValueError("existing live fish retained")
 # Existing model resource convention is zoo_<species>, including regional
 # knowledge aliases. Never create another model if that exact alternate card
 # already has a live/review file or registry row under its own canonical ID.
 if key!="zoo_"+sp:
  for alt in ("assets/animals/"+key+"_original.glb","assets/vibe_review/"+key+"_review.glb"):
   path="godot-games/sea-ledger/"+alt
   if shared.git("ls-tree",source_commit,"--",path) or (GAME/alt).exists():raise ValueError("existing canonical card model retained")
  registry="data/native_knowledge_models.json";shared.committed(registry,source_commit)
  if key in native.read_json(GAME/registry).get("models",{}):raise ValueError("existing canonical card registration retained")
 recipe=("tools/fish/freshwater_family_stage.py","tools/fish/freshwater_family_profiles.py","tools/fish/fusiform_generator.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/fish/body_master_check.py","tools/fish/native_motion_report.gd","tools/fish/flat_ray_stage.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json",source,receipt,*parents)
 files={p:shared.committed(p,source_commit) for p in recipe}
 return {"recipe_family":"freshwater_fusiform","reference_sha256":SOURCE_SHA[sp],"source_receipt_sha256":rc["sha256"],"implementation":files["tools/fish/fusiform_generator.py"]["sha256"],"recipe_sources":files,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(sp,side,supp,stage):
 from fusiform_generator import produce as build
 from freshwater_family_profiles import PROFILES
 from body_master_check import inspect
 if PROFILES[sp]["hashes"]!=(SOURCE_SHA[sp],SOURCE_SHA[sp]):raise ValueError("profile source binding drift")
 stage.mkdir(exist_ok=False)
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated source fish review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=shared.engine();rows=[]
 for lod in ("pc","mobile"):
  r=build(sp,side,supp,stage/lod,lod,profile=PROFILES[sp]);model=stage/lod/r["glb"]
  body=inspect(model);body["file"]=model.name;proof=None;status="HOLD_TARGET43_UNAVAILABLE"
  if not body["closedOrientedBody"]:raise ValueError("closed source body failed")
  if exe:
   proof=shared.probe(exe,stage,"native_motion_report.gd",model,[str(r["bones"])]);m=proof["metrics"]
   status="NATIVE43_TECHNICAL_MOTION_PASS" if proof["exit_code"]==0 and m.get("failures")==0 and len(m.get("clips",[]))==13 else "HOLD_NATIVE_MOTION"
  rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":native.digest(stage/lod/"receipt.json"),"body_master":body,"technical_status":status,"native_motion_proof":proof})
 manifest={"schema":"sea-ledger-freshwater-stage-v1","species":sp,"source_sha256":native.digest(side),"source_side_sha256":native.digest(side),"source_supplement_sha256":native.digest(supp),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","reason":"source pose/frontal registration and hidden geometry inferred; thin source-visible fins and barbel depth not independently certified; no live activation","retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 sp=job["species"];ref=native.validate_reference(job,jobpath);supp=out/"original_reference.png";side=supp
 if sp=="koi":
  # Pillow is only needed at production, never source planning.
  from PIL import Image,ImageChops
  with Image.open(GAME/"tools/fish/ref/koi.png") as a,Image.open(GAME/"tools/fish/references/koi_front_dorsal_reference.png") as b,Image.open(ref) as orig:
   joined=Image.new("RGB",(2000,2024),(200,200,200));joined.paste(a,(0,0));joined.paste(b,(232,1000))
   if orig.mode!="RGB" or orig.size!=joined.size or ImageChops.difference(joined,orig).getbbox():raise ValueError("exact carp composite pixels differ")
 shutil.copyfile(ref,supp)
 if native.digest(supp)!=key["reference_sha256"]:raise ValueError("retained source mismatch")
 stage=out/"freshwater_stage"
 code=native.call(Path(__file__),["--species",sp,"--side",side,"--supplement",supp,"--output",stage],out,timeout,report)
 if code:raise ValueError("exact freshwater producer failed; changed identity required")
 mp=stage/"manifest.json";m=native.read_json(mp)
 if (m.get("schema")!="sea-ledger-freshwater-stage-v1" or m.get("species")!=sp or m.get("source_side_sha256")!=key["reference_sha256"] or m.get("source_supplement_sha256")!=key["reference_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("fusiform stage identity")
 outputs=[]
 for row in m["rows"]:
  lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);g=native.within(p.parent,r["glb"]);a=native.actual_glb(g)
  if (native.digest(p)!=row["receipt_sha256"] or r.get("schema")!="sea-ledger-fusiform-candidate-v1" or r.get("species")!=sp or r.get("lod")!=lod or r.get("source_side_sha256")!=key["reference_sha256"] or r.get("source_supplement_sha256")!=key["reference_sha256"] or a["sha256"]!=r["glb_sha256"] or a["joints"]!=BOUNDS[sp][2] or a["triangles"]!=r["triangles"] or a["triangles"]>(4000 if lod=="pc" else 1800) or set(a["clips"])!=set(r["clips"]) or len(a["clips"])!=13 or a["topology"]["invalid_or_missing_normals"] or a["topology"]["degenerate_faces"] or a["topology"]["welded_nonmanifold_edges"] or not row["body_master"]["closedOrientedBody"] or any(r.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("actual candidate identity/geometry mismatch")
  outputs.append({**a,"lod":lod,"candidate":g.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
  outputs.extend({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"proof"} for f in (p,))
  if row["native_motion_proof"]:
   proof=row["native_motion_proof"];log=native.within(stage,proof["artifact"])
   if native.digest(log)!=proof["sha256"]:raise ValueError("native log changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":native.digest(log),"artifact_kind":"native_motion_proof"})
 outputs.append({"candidate":mp.relative_to(out).as_posix(),"sha256":native.digest(mp),"artifact_kind":"proof"})
 report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family="freshwater_fusiform",reference_sha256=key["reference_sha256"],side_source_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=supp.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(mp),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=SUPPORTED,required=True);a.add_argument("--side",type=Path,required=True);a.add_argument("--supplement",type=Path,required=True);a.add_argument("--output",type=Path,required=True);p=a.parse_args();produce(p.species,p.side,p.supplement,p.output)
