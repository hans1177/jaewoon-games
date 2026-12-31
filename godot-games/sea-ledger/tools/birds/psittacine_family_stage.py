#!/usr/bin/env python3
"""Existing native-job wrapper for source-pinned psittacine family, never activation."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/psittacine_family_profiles.json"
GENERATOR="tools/birds/psittacine_family_source.py"
PROBE="tools/birds/compact_galliform_motion_probe.gd" # shared source-independent bone/clip metric
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"]
SUPPORTED=frozenset(PROFILES)
def asset_key(species):return PROFILES[species]["card"]
def source_path(species):return canonical(species)[0]
def receipt_path(species):return canonical(species)[1]
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/psittacine_family_stage.py",PROBE,
 "tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py")
def sha(p):return native.digest(p)
def canonical(species):
 path="tools/birds/references/"+species+"_reference.png"
 return path,path.replace(".png",".receipt.json")
def identity(job,jobpath,source_commit):
 s=job.get("species")
 if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported psittacine family attempt")
 p=PROFILES[s];source,receipt=canonical(s);ref=native.validate_reference(job,jobpath)
 src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);r=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
  or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
  or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(source).name
  or r.get("reference_sha256")!=src["sha256"] or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size
  or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
  or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
  or r.get("reference_origin")!=("generated_original_composite" if s=="macaw" else "generated_original")):
  raise ValueError("exact psittacine source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 if s=="macaw":
  from birds import raptor_review_revision as motion
  files[motion.HELPER]=shared.committed(motion.HELPER,source_commit)
  import vibe_native_batch as batch
  batch.bird_composite_bindings(s,r,source_commit)
  # Plan runs before optional image/numeric dependencies are installed. The
  # exact recipe, parent Git blobs and content hashes are still bound here.
  parents=r["provenance"]
  for v in (parents["side_source"],parents["supplement_source"]):files[v["path"]]=shared.committed(v["path"],source_commit)
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if slot is not None:
  if slot.get("name")!=p["label"] or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("psittacine game slot mismatch")
 cardrel="data/explore.json";card=native.read_json(GAME/cardrel).get("cards",{}).get(p["card"])
 files[cardrel]=shared.committed(cardrel,source_commit)
 if not isinstance(card,dict) or card.get("field")!="Zoology" or card.get("name")!=p.get("card_label",p["label"]):raise ValueError("exact psittacine card label mismatch")
 if s=="macaw":
  if p["card"]!="am_macaw" or not slot or slot.get("key")!="Animals/am_macaw" or r.get("provenance",{}).get("existing_game_species")!="macaw / Animals/am_macaw conceptual identity / 금강앵무 / 25 configured ports":raise ValueError("exact macaw canonical slot mismatch")
 elif r.get("canonical_mapping",{}).get("canonical_card_key")!=p["card"]:raise ValueError("canonical source-card binding mismatch")
 # The canonical readiness file is an exact JSON array, not a JSON-object
 # receipt. Keep the ready-species exclusion and exact committed binding.
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text(encoding="utf-8"))
 if not isinstance(ready,list) or any(not isinstance(x,str) for x in ready) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/"+p["card"]+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {"recipe_family":"psittacine_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def native_check(exe,stage,model,lod,joints):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_motion_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr)
 rows=[]
 for line in r.stdout.splitlines():
  if line.startswith("{"):
   try:rows.append(json.loads(line))
   except ValueError:pass
 good=(r.returncode==0 and len(rows)==1 and rows[0].get("failures")==0 and rows[0].get("bones")==joints and len(rows[0].get("rows",[]))==10 and all(x.get("pass") is True for x in rows[0]["rows"]))
 errs=[x for x in r.stderr.splitlines() if "ERROR:" in x or "WARNING:" in x]
 return {"status":"NATIVE43_TECHNICAL_MOTION_PASS" if good and not errs else "HOLD_NATIVE_MOTION","artifact":log.name,"sha256":sha(log),"metrics":rows[0] if len(rows)==1 else None,"native_render_verified":False}
def verify_macaw_pixels(ref):
 # Run only in the producer, after dependency setup and before any output.
 # Re-check local source bytes as well as the exact lossless pixel assembly.
 from PIL import Image,ImageOps
 import numpy as np
 p=PROFILES["macaw"];_,receipt=canonical("macaw");r=native.read_json(GAME/receipt)
 parents=r["provenance"];sid=parents["side_source"];sup=parents["supplement_source"];a=parents["assembly"]
 if sha(ref)!=p["source_sha256"]:raise ValueError("exact macaw composite bytes changed")
 for v in (sid,sup):
  parent=GAME/v["path"]
  if parent.stat().st_size!=v["bytes"] or sha(parent)!=v["sha256"]:raise ValueError("exact macaw parent bytes changed")
 with Image.open(GAME/sid["path"]) as side,Image.open(GAME/sup["path"]) as top,Image.open(ref) as composite:
  if side.mode!="RGB" or top.mode!="RGB" or composite.mode!="RGB" or side.size!=(1024,1024) or top.size!=(1536,1024):raise ValueError("exact macaw parent image format changed")
  fused=Image.new("RGB",tuple(a["canvas"]),tuple(a["background_rgb"]));fused.paste(ImageOps.mirror(side), (0,500));fused.paste(top.crop(tuple(a["front_crop"])),tuple(a["front_paste"]));fused.paste(top.crop(tuple(a["dorsal_crop"])),tuple(a["dorsal_paste"]))
  if composite.size!=fused.size or not np.array_equal(np.asarray(composite),np.asarray(fused)):raise ValueError("exact macaw lossless composite pixels changed")
def produce(ref,stage,s):
 if s=="macaw":verify_macaw_pixels(ref)
 from birds import psittacine_family_source as producer
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated psittacine source family"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/PROFILE_PATH,s,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=39 or len(m["clips"])!=10:raise ValueError("psittacine candidate measured issues")
  if s=="macaw":
   from birds import raptor_review_revision as motion
   if any(m["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("macaw independently closed geometry gate refused")
   proof=motion.cleanup_native_check(exe,stage,path,lod,(GAME/PROBE).read_bytes())
   if not .90<=proof["metrics"]["deployed_wing_span_m"]<=1.10:raise ValueError("source-measured macaw deployed wingspan refused")
  else:proof=native_check(exe,stage,path,lod,m["joints"])
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":proof})
 if s=="macaw" and abs(rows[0]["native"]["metrics"]["deployed_wing_span_m"]-rows[1]["native"]["metrics"]["deployed_wing_span_m"])>.02:raise ValueError("macaw LOD wing measurement mismatch")
 manifest={"schema":"sea-ledger-psittacine-stage-v1","species":s,"source_sha256":sha(ref),"profile_sha256":sha(GAME/PROFILE_PATH),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; concealed joints, projected underside, wing gaps and actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"psittacine_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="psittacine source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-psittacine-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
  or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
  or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact psittacine stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"])
  if sha(receipt)!=r["receipt_sha256"]:raise ValueError("seabird receipt changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  if measured["measured_issues"]:raise ValueError("psittacine static measurement changed")
  if job["species"]=="macaw":
   from birds import raptor_review_revision as motion
   pr=r["native"];log=native.within(stage,pr["artifact"])
   if pr.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or sha(log)!=pr["sha256"] or motion.motion_metrics(log.read_text())!=pr["metrics"] or not .90<=pr["metrics"]["deployed_wing_span_m"]<=1.10:raise ValueError("exact macaw native motion receipt mismatch")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(status="REVIEW_HOLD",recipe_family="psittacine_source",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
