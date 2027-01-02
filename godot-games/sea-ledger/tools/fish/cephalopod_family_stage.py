#!/usr/bin/env python3
"""Existing missing-knowledge batch adapter; only calibrated octopus eligible."""
import argparse,json,shutil,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
import flat_ray_stage as shared
SUPPORTED={"octopus"}
SOURCE="tools/fish/references/octopus_reference.png"
SR="tools/fish/references/octopus_reference_receipt.json"
VENTRAL="tools/fish/references/octopus_ventral_reference.png"
VR="tools/fish/references/octopus_ventral_reference_receipt.json"
SOURCE_SHA="c50664ad4cfcfc7f1d0e5cc78a451cc976caa2d5aa35877923455a6a81d387a7"
VENTRAL_SHA="994636dffba5d2bbf851e68d028edffc6313b8c0542c3158ad91fc7c4bfab69c"
BLOBS=("862f08c29335ff3b7d2a6c2fe27813182324babe","10b332c2d3caeee71dfac6ce8d405fbd5070935d","cd640ed68bd64b5c315446609bd389066a1ccf2e","b234faa3d94a10f8852b74b7fa0ded70d1348301")
def identity(job,jobpath,source_commit):
 if job.get("species") not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported cephalopod")
 ref=native.validate_reference(job,jobpath);src,sr,ve,vr=[shared.committed(x,source_commit) for x in (SOURCE,SR,VENTRAL,VR)]
 raw=native.read_json(GAME/SR);corr=native.read_json(GAME/VR);prior=corr.get("conditioned_on",{})
 if (tuple(x["blob"] for x in (src,sr,ve,vr))!=BLOBS or native.digest(ref)!=SOURCE_SHA or src["sha256"]!=SOURCE_SHA or ve["sha256"]!=VENTRAL_SHA
 or job.get("reference_proof")!="source_receipt_sha256:"+sr["sha256"] or job.get("reference_receipt_sha256")!=sr["sha256"]
 or raw.get("source_review")!="HOLD_WRONG_ARM_COUNT; no visual approval or approved construction"
 or corr.get("source_review")!="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING" or corr.get("source_kind")!="supplemental_ventral_reference"
 or prior.get("source_git_blob")!=BLOBS[0] or prior.get("source_receipt_git_blob")!=BLOBS[1] or prior.get("source_sha256")!=SOURCE_SHA
 or corr.get("observed_correction",{}).get("observed_count",{}).get("total_arms")!=8 or corr.get("source_semantics_verified") is not False):raise ValueError("exact corrected source binding mismatch")
 for d,hash_,blob in ((raw,SOURCE_SHA,BLOBS[0]),(corr,VENTRAL_SHA,BLOBS[2])):
  if (d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original" or d.get("target_asset_key")!="zoo_octopus"
    or d.get("source_sha256")!=hash_ or d.get("source_git_blob")!=blob or d.get("project_original") is not True or any(d.get(k) is not False for k in ("visual_approval","production_activation"))):raise ValueError("source provenance mismatch")
 files=("tools/fish/cephalopod_family_stage.py","tools/fish/cephalopod_family_generator.py","tools/fish/cephalopod_motion_probe.gd","tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/fish/body_master_check.py","tools/fish/flat_ray_stage.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json",SOURCE,SR,VENTRAL,VR)
 bindings={f:shared.committed(f,source_commit) for f in files}
 if not any(n.get("id")=="zoo_octopus" and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical node absent")
 if not any(native.read_json(GAME/f).get("cards",{}).get("zoo_octopus",{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
 rel="godot-games/sea-ledger/assets/animals/zoo_octopus_original.glb"
 if shared.git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():raise ValueError("exact live model exists")
 return {"recipe_family":"cephalopod","reference_sha256":SOURCE_SHA,"ventral_sha256":VENTRAL_SHA,"source_receipt_sha256":sr["sha256"],"implementation":bindings["tools/fish/cephalopod_family_generator.py"]["sha256"],"recipe_sources":bindings,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(sp,source,ventral,stage):
 from cephalopod_family_generator import produce as build,PROFILES
 from body_master_check import inspect
 if (PROFILES[sp]["source_sha"],PROFILES[sp]["ventral_sha"],PROFILES[sp]["arm_count"])!=(SOURCE_SHA,VENTRAL_SHA,8):raise ValueError("profile source drift")
 stage.mkdir(exist_ok=False)
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated cephalopod review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=shared.engine();rows=[]
 for lod in ("pc","mobile"):
  r=build(sp,source,ventral,stage/lod,lod);model=stage/lod/r["glb"];body=inspect(model);body["file"]=model.name
  if not body["closedOrientedBody"]:raise ValueError("closed mantle failed")
  proof=None;status="HOLD_TARGET43_UNAVAILABLE"
  if exe:
   proof=shared.probe(exe,stage,"cephalopod_motion_probe.gd",model,["34","8"]);m=proof["metrics"]
   status="NATIVE43_TECHNICAL_MOTION_PASS" if proof["exit_code"]==0 and m.get("failures")==0 and m.get("arm_count")==8 and len(m.get("rows",[]))==6 and all(row.get("pass") is True for row in m["rows"]) else "HOLD_NATIVE_MOTION"
  rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":native.digest(stage/lod/"receipt.json"),"body_master":body,"technical_status":status,"native_motion_proof":proof})
 m={"schema":"sea-ledger-cephalopod-stage-v1","species":sp,"source_sha256":native.digest(source),"ventral_sha256":native.digest(ventral),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","reason":PROFILES[sp]["limitations"],"retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (stage/"manifest.json").write_text(json.dumps(m,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 sp=job["species"];source=out/"original_reference.png";ventral=out/"corrected_ventral_reference.png"
 shutil.copyfile(native.validate_reference(job,jobpath),source);shutil.copyfile(GAME/VENTRAL,ventral)
 if (native.digest(source),native.digest(ventral))!=(SOURCE_SHA,VENTRAL_SHA):raise ValueError("retained source mismatch")
 stage=out/"cephalopod_stage"
 if native.call(Path(__file__),["--species",sp,"--source",source,"--ventral",ventral,"--output",stage],out,timeout,report):raise ValueError("producer failed; changed identity required")
 mp=stage/"manifest.json";m=native.read_json(mp)
 if (m.get("schema")!="sea-ledger-cephalopod-stage-v1" or m.get("species")!=sp or m.get("source_sha256")!=SOURCE_SHA or m.get("ventral_sha256")!=VENTRAL_SHA or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):raise ValueError("stage identity mismatch")
 outputs=[]
 for row in m["rows"]:
  lod=row["lod"];rp=native.within(stage,row["receipt"]);r=native.read_json(rp);model=native.within(rp.parent,r["glb"]);a=native.actual_glb(model);top=a["topology"]
  if (native.digest(rp)!=row["receipt_sha256"] or r.get("schema")!="sea-ledger-cephalopod-candidate-v1" or r.get("species")!=sp or r.get("lod")!=lod
    or r.get("source_sha256")!=SOURCE_SHA or r.get("ventral_sha256")!=VENTRAL_SHA or r.get("arm_count")!=8 or r.get("tentacle_count")!=0
    or a["sha256"]!=r["glb_sha256"] or a["joints"]!=34 or a["triangles"]!=r["triangles"] or a["triangles"]>(18000 if lod=="pc" else 7000) or set(a["clips"])!=set(r["clips"]) or len(a["clips"])!=6
    or any(top[k]!=0 for k in ("invalid_or_missing_normals","degenerate_faces","welded_nonmanifold_edges")) or not row["body_master"]["closedOrientedBody"]
    or any(r.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):raise ValueError("actual candidate proof mismatch")
  if top["primitives"][0]["welded_boundary_edges"] or top["primitives"][1]["welded_boundary_edges"]:raise ValueError("mantle/arm geometry open")
  outputs.append({**a,"lod":lod,"candidate":model.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
  outputs.append({"candidate":rp.relative_to(out).as_posix(),"sha256":native.digest(rp),"artifact_kind":"proof"})
  if row["native_motion_proof"]:
   proof=row["native_motion_proof"];log=native.within(stage,proof["artifact"])
   if native.digest(log)!=proof["sha256"]:raise ValueError("native log changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":native.digest(log),"artifact_kind":"native_motion_proof"})
 outputs.append({"candidate":ventral.relative_to(out).as_posix(),"sha256":native.digest(ventral),"artifact_kind":"proof"})
 report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family="cephalopod",reference_sha256=SOURCE_SHA,ventral_sha256=VENTRAL_SHA,implementation_sha256=key["implementation"],original_reference_copy=source.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(mp),outputs=outputs,technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=SUPPORTED,required=True);a.add_argument("--source",type=Path,required=True);a.add_argument("--ventral",type=Path,required=True);a.add_argument("--output",type=Path,required=True);p=a.parse_args();produce(p.species,p.source,p.ventral,p.output)

