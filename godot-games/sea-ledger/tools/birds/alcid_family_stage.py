#!/usr/bin/env python3
"""Existing native-job wrapper for source-pinned alcid family, never activation."""
import argparse,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/alcid_family_profiles.json"
GENERATOR="tools/birds/alcid_family_source.py"
PROBE="tools/birds/alcid_motion_probe.gd"
FIT="tools/birds/alcid_family_check.py"
SPREAD="tools/birds/supplements/puffin_spread_dorsal.png"
SPREAD_RECEIPT=SPREAD.replace(".png",".receipt.json")
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"]
SUPPORTED=frozenset(PROFILES)
def asset_key(species):return PROFILES[species]["card"]
def source_path(species):return canonical(species)[0]
def receipt_path(species):return canonical(species)[1]
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/alcid_family_stage.py",PROBE,FIT,
 "tools/birds/seabird_family_source.py","tools/birds/penguin_family_source.py",SPREAD,SPREAD_RECEIPT,"tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py")
def sha(p):return native.digest(p)
def canonical(species):
 path="tools/birds/references/"+species+"_reference.png"
 return path,path.replace(".png",".receipt.json")
def identity(job,jobpath,source_commit):
 s=job.get("species")
 if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported alcid family attempt")
 p=PROFILES[s];source,receipt=canonical(s);ref=native.validate_reference(job,jobpath)
 src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);r=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
  or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
  or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(source).name
  or r.get("reference_sha256")!=src["sha256"] or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size
  or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
  or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
  or r.get("reference_origin")!="generated_original"):
  raise ValueError("exact alcid source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if slot is not None:
  if slot.get("name")!=p["label"] or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("alcid game slot mismatch")
 cardrel="data/explore.json";card=native.read_json(GAME/cardrel).get("cards",{}).get(p["card"])
 files[cardrel]=shared.committed(cardrel,source_commit)
 if not isinstance(card,dict) or card.get("field")!="Zoology" or card.get("name")!=p["label"]:raise ValueError("exact alcid card label mismatch")
 if not r.get("provenance",{}).get("existing_game_species","").startswith(p["card"]+", "+p["label"]+";"):raise ValueError("canonical source-card binding mismatch")
 if not any(n.get("id")==p["card"] and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge missing")
 files["data/knowledge.json"]=shared.committed("data/knowledge.json",source_commit)
 # The additional same-subject source is outside the canonical scanner.
 spr=files[SPREAD];sprc=files[SPREAD_RECEIPT];sr=native.read_json(GAME/SPREAD_RECEIPT)
 if (spr["sha256"]!=p["spread_sha256"] or spr["blob"]!=p["spread_git_blob"] or sprc["blob"]!=p["spread_receipt_git_blob"]
  or sr.get("schema")!="sea-ledger-bird-source-supplement-v1" or sr.get("platform")!="godot" or sr.get("species")!=s or sr.get("source_path")!=SPREAD
  or sr.get("view")!="spread_dorsal" or sr.get("source_origin")!="generated_original" or sr.get("project_original") is not True or sr.get("original_reference_path")!=source
  or sr.get("original_reference_git_blob")!=src["blob"] or sr.get("original_reference_receipt_git_blob")!=rc["blob"] or sr.get("original_reference_sha256")!=src["sha256"] or sr.get("source_sha256")!=spr["sha256"]
  or sr.get("source_git_blob")!=spr["blob"] or sr.get("source_bytes")!=(GAME/SPREAD).stat().st_size
  or sr.get("status")!="SOURCE_ONLY_HOLD" or sr.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or sr.get("layout",{}).get("bbox")!=p["spread_bounds"]
  or any(sr.get(k) is not False for k in ("visual_approval","production_activation","geometry_produced","source_semantics_verified"))):
  raise ValueError("exact puffin dorsal supplement receipt mismatch")
 # The canonical readiness file is an exact JSON array, not a JSON-object
 # receipt. Keep the ready-species exclusion and exact committed binding.
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text(encoding="utf-8"))
 if not isinstance(ready,list) or any(not isinstance(x,str) for x in ready) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/"+p["card"]+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {"recipe_family":"alcid_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def native_check(exe,stage,model,lod,joints):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_motion_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=70,env={**os.environ,"GODOT_SILENCE_ROOT_WARNING":"1"})
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200],"native_render_verified":False}
 log.write_text(r.stdout)
 rows=[]
 for line in r.stdout.splitlines():
  if line.startswith("{"):
   try:rows.append(json.loads(line))
   except ValueError:pass
 good=(r.returncode==0 and len(rows)==1 and rows[0].get("failures")==0 and rows[0].get("bones")==joints and len(rows[0].get("rows",[]))==14 and all(x.get("pass") is True for x in rows[0]["rows"]))
 lines=r.stdout.splitlines();report_index=next((i for i,x in enumerate(lines) if x.startswith("{")),-1)
 errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
 # Existing Godot 4.3 dummy renderer can emit this exact teardown-only
 # message after the complete JSON metrics. Never treat it as visual proof.
 teardown=bool(errors) and all(i>report_index and lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
 status=("NATIVE43_TECHNICAL_MOTION_PASS" if not errors else "NATIVE43_ALCID_METRICS_PASS_DUMMY_RENDER_HOLD") if good and (not errors or teardown) and lines and lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8") else "HOLD_NATIVE_MOTION"
 return {"status":status,"artifact":log.name,"sha256":sha(log),"metrics":rows[0] if len(rows)==1 else None,"native_render_verified":False}
def produce(ref,stage,s):
 from birds import alcid_family_source as producer
 from birds.alcid_family_check import check
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated alcid source family"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/SPREAD,GAME/PROFILE_PATH,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=35 or set(m["clips"])!=set(producer.CLIPS) or any(m["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("alcid candidate measured issues")
  fit=check(path,ref,GAME/PROFILE_PATH)
  if min(fit["body_source_IoU_side_front"])<.93 or min(fit["full_source_IoU_side_front"])<.85 or any(v["vertices_inside_body"]<3 for v in fit["rest_attachment"].values()):raise ValueError("puffin rest source fit or attachment HOLD")
  fp=stage/lod/"fit_check.json";fp.write_text(json.dumps(fit,indent=2)+"\n")
  motion=native_check(exe,stage,path,lod,m["joints"])
  if motion["status"] not in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_ALCID_METRICS_PASS_DUMMY_RENDER_HOLD"):raise ValueError("puffin exact target4.3 motion HOLD")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"fit_proof":lod+"/fit_check.json","fit_proof_sha256":sha(fp),"native":motion})
 manifest={"schema":"sea-ledger-alcid-stage-v1","species":s,"source_sha256":sha(ref),"spread_sha256":sha(GAME/SPREAD),"profile_sha256":sha(GAME/PROFILE_PATH),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; concealed joints, projected underside, wing gaps and actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"alcid_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="alcid source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-alcid-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
  or m.get("spread_sha256")!=PROFILES[job["species"]]["spread_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
  or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact alcid stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"])
  if sha(receipt)!=r["receipt_sha256"]:raise ValueError("alcid receipt changed")
  data=native.read_json(receipt);motion=r["native"];log=native.within(stage,motion["artifact"]);fp=native.within(stage,r["fit_proof"])
  if data.get("spread_sha256")!=m["spread_sha256"] or data.get("source_sha256")!=key["reference_sha256"] or sha(fp)!=r["fit_proof_sha256"] or sha(log)!=motion["sha256"] or motion.get("status") not in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_ALCID_METRICS_PASS_DUMMY_RENDER_HOLD"):raise ValueError("alcid exact supplemental/native proof changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  if measured["measured_issues"]:raise ValueError("alcid static measurement changed")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
  for proof in (receipt,fp,log):outputs.append({"candidate":proof.relative_to(out).as_posix(),"sha256":sha(proof),"artifact_kind":"proof"})
 report.update(status="REVIEW_HOLD",recipe_family="alcid_source",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal","spread_dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)

