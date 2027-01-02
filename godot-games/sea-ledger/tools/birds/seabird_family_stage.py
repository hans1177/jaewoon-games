#!/usr/bin/env python3
"""Existing native-job wrapper for source-pinned seabird family, never activation."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/seabird_family_profiles.json"
GENERATOR="tools/birds/seabird_family_source.py"
PROBE="tools/birds/compact_galliform_motion_probe.gd" # shared source-independent bone/clip metric
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"]
SUPPORTED=frozenset(PROFILES)
def asset_key(species):return PROFILES[species]["card"]
def source_path(species):return canonical(species)[0]
def receipt_path(species):return canonical(species)[1]
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/seabird_family_stage.py",PROBE,
 "tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py")
def sha(p):return native.digest(p)
def canonical(species):
 path="tools/birds/references/"+species+"_reference.png"
 return path,path.replace(".png",".receipt.json")
def identity(job,jobpath,source_commit):
 s=job.get("species")
 if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported seabird family attempt")
 p=PROFILES[s];source,receipt=canonical(s);ref=native.validate_reference(job,jobpath)
 src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);r=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
  or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
  or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(source).name
  or r.get("reference_sha256")!=src["sha256"] or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size
  or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
  or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
  or r.get("reference_origin")!="generated_original"):
  raise ValueError("exact seabird source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if slot is not None:
  if slot.get("name")!=p["label"] or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("seabird game slot mismatch")
 cardrel="data/explore.json";card=native.read_json(GAME/cardrel).get("cards",{}).get(p["card"])
 files[cardrel]=shared.committed(cardrel,source_commit)
 if not isinstance(card,dict) or card.get("field")!="Zoology" or card.get("name")!=p["label"]:raise ValueError("exact seabird card label mismatch")
 if s in ("cormorant","albatross"):
  if r.get("provenance",{}).get("canonical_knowledge_card")!=p["card"]:raise ValueError("exact original folded seabird card binding mismatch")
  d=p["folded_supplement"];spath="tools/birds/supplements/"+s+"_folded_side_front.png";rpath=spath.replace(".png",".receipt.json")
  if d["path"]!=spath or d["receipt_path"]!=rpath:raise ValueError("exact folded supplement path required")
  ss=shared.committed(spath,source_commit);sr=shared.committed(rpath,source_commit);review=native.read_json(GAME/rpath)
  if (ss["sha256"]!=d["sha256"] or ss["blob"]!=d["git_blob"] or sr["blob"]!=d["receipt_git_blob"]
   or review.get("schema")!="sea-ledger-bird-folded-supplement-v1" or review.get("platform")!="godot" or review.get("species")!=s
   or review.get("reference")!=Path(spath).name or review.get("reference_sha256")!=ss["sha256"] or review.get("reference_git_blob")!=ss["blob"]
   or review.get("bytes")!=(GAME/spath).stat().st_size or review.get("parent_reference_sha256")!=p["source_sha256"]
   or review.get("parent_reference_git_blob")!=p["source_git_blob"] or review.get("reference_origin")!="generated_original"
   or review.get("layout",{}).get("kind")!="avian_folded_side_front"
   or review.get("image",{}).get("format")!="PNG" or review.get("image",{}).get("mode")!="RGB"
   or [review.get("image",{}).get(k) for k in ("width","height")]!=d["image_size"]
   or not 0<(GAME/spath).stat().st_size<=32*1024*1024 or not 0<(GAME/rpath).stat().st_size<=64*1024
   or any(review.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))):
   raise ValueError("exact folded supplement lineage refused")
  if s=="albatross" and (review.get("status")!="SOURCE_ONLY_HOLD" or review.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or review.get("provenance",{}).get("parent_reference_path")!=source or review.get("provenance",{}).get("canonical_knowledge_card")!=p["card"] or any(review.get("provenance",{}).get(k) is not False for k in ("provider_receipt_authenticated","owner_signed_original_claim","rights_independently_verified")) or [x.get("bbox") for x in review.get("layout",{}).get("panels",[])]!=d["component_bounds"]):raise ValueError("exact albatross folded supplement scope refused")
  files[spath]=ss;files[rpath]=sr
 elif r.get("canonical_mapping",{}).get("canonical_card_key")!=p["card"]:raise ValueError("canonical source-card binding mismatch")
 # The canonical readiness file is an exact JSON array, not a JSON-object
 # receipt. Keep the ready-species exclusion and exact committed binding.
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text(encoding="utf-8"))
 if not isinstance(ready,list) or any(not isinstance(x,str) for x in ready) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/"+p["card"]+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {**({"folded_supplement_sha256":p["folded_supplement"]["sha256"]} if s in ("cormorant","albatross") else {}),"recipe_family":"seabird_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def native_check(exe,stage,model,lod,joints,cleanup=False):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_motion_"+lod+".log")
 script=GAME/PROBE
 if cleanup:
  # Same existing measurements; explicit teardown prevents Godot's headless
  # dummy renderer mesh-free warning, without waiving any error or threshold.
  raw=script.read_text(encoding="utf-8");end="\tquit(0 if failed==0 else 1)\n"
  if raw.count(end)!=1:raise ValueError("exact motion probe cleanup anchor changed")
  teardown='\tfor child in scene.find_children("*","MeshInstance3D",true,false):\n\t\tchild.mesh=null\n\troot.remove_child(scene)\n\tscene.free()\n\tawait process_frame\n'
  script=stage/("motion_cleanup_"+lod+".gd");script.write_text(raw.replace(end,teardown+end),encoding="utf-8")
 try:r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(script),"--",str(model)],capture_output=True,text=True,timeout=70)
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
def produce(ref,stage,s):
 from birds import seabird_family_source as producer
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated seabird source family"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/PROFILE_PATH,s,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=39 or len(m["clips"])!=10:raise ValueError("seabird candidate measured issues")
  proof=native_check(exe,stage,path,lod,m["joints"],cleanup=s in ("cormorant","albatross"))
  if s in ("cormorant","albatross") and proof["status"]!="NATIVE43_TECHNICAL_MOTION_PASS":raise ValueError("folded seabird exact Godot4.3 motion proof required")
  if s=="albatross":
   p=PROFILES[s];f=p["component_bounds"][1];expected=p["authoring_height_m"]*(f[2]-f[0])/(f[3]-f[1]);span=proof["metrics"]["deployed_wing_span_m"]
   if not .90*expected<=span<=1.10*expected or any(m["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("exact albatross measured span/topology refused")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":proof})
 if s=="albatross" and abs(rows[0]["native"]["metrics"]["deployed_wing_span_m"]-rows[1]["native"]["metrics"]["deployed_wing_span_m"])>.025:raise ValueError("albatross cross-LOD spread mismatch")
 manifest={**({"folded_supplement_sha256":PROFILES[s]["folded_supplement"]["sha256"]} if s in ("cormorant","albatross") else {}),"schema":"sea-ledger-seabird-stage-v1","species":s,"source_sha256":sha(ref),"profile_sha256":sha(GAME/PROFILE_PATH),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; concealed joints, projected underside, wing gaps and actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"seabird_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="seabird source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("folded_supplement_sha256")!=key.get("folded_supplement_sha256") or m.get("schema")!="sea-ledger-seabird-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
  or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
  or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact seabird stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"])
  if sha(receipt)!=r["receipt_sha256"]:raise ValueError("seabird receipt changed")
  if job["species"] in ("cormorant","albatross") and native.read_json(receipt).get("folded_supplement_sha256")!=key["folded_supplement_sha256"]:raise ValueError("folded seabird supplement candidate identity changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  if measured["measured_issues"]:raise ValueError("seabird static measurement changed")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(**({"folded_supplement_sha256":key["folded_supplement_sha256"]} if job["species"] in ("cormorant","albatross") else {}),status="REVIEW_HOLD",recipe_family="seabird_source",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
