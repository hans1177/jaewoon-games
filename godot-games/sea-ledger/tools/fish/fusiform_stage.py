#!/usr/bin/env python3
"""Existing native missing-knowledge batch adapter for three exact dual-source fish.
The corrected supplement is the job reference, not a canonical full reference.
Original side bytes are retained at their existing pre-canonical paths.
"""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
import flat_ray_stage as shared
BOUNDS={
 "barracuda":("8c2c7acf08ed35f43c1fa0ccbc43666cce6991a8","816f1c4ea6b814195ad40e6daeed273956bb23ac","9d5203fc825718713606b86aecccc39f5655d29b",13),
 "swordfish":("95c8fbfe1fb5a412e4e88b99923001bd87ee0860","d25a75b07420377f13d5bc7140254d871fdc83c3","c7d159a2974e015318a8c2edf8cebab427af4d37",13),
 "flying_fish":("38ced50682a31e452765d55d6ca43e5bd3e4d75d","226525c3e05b23971526b81a47013e3b7aa6accf","9f3fe39ebd1d3c4e33b3a8a80769d56157eaaddf",12)}
FUSIFORM_SUPPORTED=set(BOUNDS)
SOURCE_SHA={
 "barracuda":("86c9d572912158e9ef6f5068446521c9bf2d64de9f491b42f8d97159c90f69e2","58bdfe1d28708728108f42f1fc1b082edde37b62c4ef5467e69f18c2e7158c41"),
 "swordfish":("c18476f64d4fa4f9897699b99a61b7973fb875d85b0cfb0299cefbe9aae6c924","6a718a88f719b1c3e05da3df9ca51d42744a941a998989af82bf3cacd0305665"),
 "flying_fish":("6603135a6059787002cfed4788d6c32cccc70da0f084545e0b7f3e9081e7d24c","993471317fe4a3d0af40fa61df779a330ec5f05913416c858a9110052ea4e35e")}
def paths(species):
 return ("tools/fish/ref/"+species+".png","tools/fish/references/"+species+"_dorsal_front_corrected_v1.png","tools/fish/references/"+species+"_dorsal_front_corrected_v1_receipt.json")
def identity(job,jobpath,source_commit):
 sp=job.get("species")
 if sp not in FUSIFORM_SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported exact dual-source fish")
 ref=native.validate_reference(job,jobpath);side,supp,receipt=paths(sp)
 bound=[shared.committed(x,source_commit) for x in (side,supp,receipt)]
 d=native.read_json(GAME/receipt);origin=d.get("conditioned_on",{})
 if (tuple(x["blob"] for x in bound)!=BOUNDS[sp][:3] or tuple(x["sha256"] for x in bound[:2])!=SOURCE_SHA[sp] or native.digest(ref)!=bound[1]["sha256"]
    or job.get("reference_proof")!="source_receipt_sha256:"+bound[2]["sha256"] or job.get("reference_receipt_sha256")!=bound[2]["sha256"]
    or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("source_kind")!="supplemental_dorsal_front_correction_v1" or d.get("platform")!="godot"
    or d.get("target_asset_key")!="zoo_"+sp or d.get("source_sha256")!=bound[1]["sha256"] or d.get("source_git_blob")!=bound[1]["blob"]
    or origin.get("source_sha256")!=bound[0]["sha256"] or origin.get("source_git_blob")!=bound[0]["blob"]
    or d.get("source_review")!="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING" or d.get("project_original") is not True
    or any(d.get(k) is not False for k in ("source_semantics_verified","visual_approval","production_activation"))):
  raise ValueError("exact corrected supplement/side provenance mismatch")
 recipe=("tools/fish/fusiform_stage.py","tools/fish/fusiform_generator.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/fish/body_master_check.py","tools/fish/native_motion_report.gd","tools/fish/flat_ray_stage.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
 files={x:shared.committed(x,source_commit) for x in recipe}
 key="zoo_"+sp
 if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):
  raise ValueError("canonical knowledge slot absent")
 if not any(native.read_json(GAME/p).get("cards",{}).get(key,{}).get("field")=="Zoology" for p in ("data/sea_cards.json","data/explore.json","data/story.json")):
  raise ValueError("canonical zoology card absent")
 rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
 if shared.git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():raise ValueError("exact active model already exists")
 return {"recipe_family":"fusiform","reference_sha256":bound[1]["sha256"],"side_source_sha256":bound[0]["sha256"],"source_receipt_sha256":bound[2]["sha256"],
         "implementation":files["tools/fish/fusiform_generator.py"]["sha256"],"recipe_sources":files,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def produce(sp,side,supp,stage):
 from fusiform_generator import produce as build, PROFILES
 from body_master_check import inspect
 if PROFILES[sp]["hashes"]!=SOURCE_SHA[sp]:raise ValueError("profile source binding drift")
 stage.mkdir(exist_ok=False)
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated source fish review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=shared.engine();rows=[]
 for lod in ("pc","mobile"):
  r=build(sp,side,supp,stage/lod,lod);model=stage/lod/r["glb"]
  body=inspect(model);body["file"]=model.name;proof=None;status="HOLD_TARGET43_UNAVAILABLE"
  if not body["closedOrientedBody"]:raise ValueError("closed source body failed")
  if exe:
   proof=shared.probe(exe,stage,"native_motion_report.gd",model,[str(r["bones"])]);m=proof["metrics"]
   status="NATIVE43_TECHNICAL_MOTION_PASS" if proof["exit_code"]==0 and m.get("failures")==0 and len(m.get("clips",[]))==13 else "HOLD_NATIVE_MOTION"
  rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":native.digest(stage/lod/"receipt.json"),"body_master":body,"technical_status":status,"native_motion_proof":proof})
 manifest={"schema":"sea-ledger-fusiform-stage-v1","species":sp,"source_side_sha256":native.digest(side),"source_supplement_sha256":native.digest(supp),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","reason":"source poses and frontal registration not independently established; hidden anatomy inferred; native render and visual approval separate","retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 sp=job["species"];ref=native.validate_reference(job,jobpath);side=out/"original_side.png";supp=out/"original_reference.png"
 shutil.copyfile(GAME/paths(sp)[0],side);shutil.copyfile(ref,supp)
 if (native.digest(side),native.digest(supp))!=(key["side_source_sha256"],key["reference_sha256"]):raise ValueError("retained source mismatch")
 stage=out/"fusiform_stage"
 code=native.call(Path(__file__),["--species",sp,"--side",side,"--supplement",supp,"--output",stage],out,timeout,report)
 if code:raise ValueError("exact fusiform producer failed; changed identity required")
 mp=stage/"manifest.json";m=native.read_json(mp)
 if (m.get("schema")!="sea-ledger-fusiform-stage-v1" or m.get("species")!=sp or m.get("source_side_sha256")!=key["side_source_sha256"] or m.get("source_supplement_sha256")!=key["reference_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("fusiform stage identity")
 outputs=[]
 for row in m["rows"]:
  lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);g=native.within(p.parent,r["glb"]);a=native.actual_glb(g)
  if (native.digest(p)!=row["receipt_sha256"] or r.get("schema")!="sea-ledger-fusiform-candidate-v1" or r.get("species")!=sp or r.get("lod")!=lod or r.get("source_side_sha256")!=key["side_source_sha256"] or r.get("source_supplement_sha256")!=key["reference_sha256"] or a["sha256"]!=r["glb_sha256"] or a["joints"]!=BOUNDS[sp][3] or a["triangles"]!=r["triangles"] or a["triangles"]>(4000 if lod=="pc" else 1800) or set(a["clips"])!=set(r["clips"]) or len(a["clips"])!=13 or a["topology"]["invalid_or_missing_normals"] or a["topology"]["degenerate_faces"] or not row["body_master"]["closedOrientedBody"] or any(r.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("actual candidate identity/geometry mismatch")
  outputs.append({**a,"lod":lod,"candidate":g.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
  outputs.extend({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"proof"} for f in (p,))
  if row["native_motion_proof"]:
   proof=row["native_motion_proof"];log=native.within(stage,proof["artifact"])
   if native.digest(log)!=proof["sha256"]:raise ValueError("native log changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":native.digest(log),"artifact_kind":"native_motion_proof"})
 outputs.append({"candidate":side.relative_to(out).as_posix(),"sha256":native.digest(side),"artifact_kind":"proof"})
 report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family="fusiform",reference_sha256=key["reference_sha256"],side_source_sha256=key["side_source_sha256"],implementation_sha256=key["implementation"],original_reference_copy=supp.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(mp),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=FUSIFORM_SUPPORTED,required=True);a.add_argument("--side",type=Path,required=True);a.add_argument("--supplement",type=Path,required=True);a.add_argument("--output",type=Path,required=True);p=a.parse_args();produce(p.species,p.side,p.supplement,p.output)
