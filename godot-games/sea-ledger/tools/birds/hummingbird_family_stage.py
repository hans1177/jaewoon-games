#!/usr/bin/env python3
"""Existing native-job wrapper for source-pinned hummingbird family, never activation."""
import argparse,hashlib,json,math,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/hummingbird_family_profiles.json"
GENERATOR="tools/birds/hummingbird_family_source.py"
PROBE="tools/birds/hummingbird_motion_probe.gd" # exact miniature source-bound span; shared probe unchanged
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"]
SUPPORTED=frozenset(PROFILES)
def asset_key(species):return PROFILES[species]["card"]
def source_path(species):return canonical(species)[0]
def receipt_path(species):return canonical(species)[1]
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/hummingbird_family_stage.py",PROBE,
 "tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py")
def sha(p):return native.digest(p)
def canonical(species):
 path="tools/birds/references/"+species+"_reference.png"
 return path,path.replace(".png",".receipt.json")
def identity(job,jobpath,source_commit):
 s=job.get("species")
 if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported hummingbird family attempt")
 p=PROFILES[s];source,receipt=canonical(s);ref=native.validate_reference(job,jobpath)
 src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);r=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
  or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
  or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(source).name
  or r.get("reference_sha256")!=src["sha256"] or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size
  or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
  or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
  or r.get("reference_origin")!="generated_original"):
  raise ValueError("exact hummingbird source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if slot is not None:
  if slot.get("name")!=p["label"] or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("hummingbird game slot mismatch")
 cardrel="data/explore.json";card=native.read_json(GAME/cardrel).get("cards",{}).get(p["card"])
 files[cardrel]=shared.committed(cardrel,source_commit)
 if not isinstance(card,dict) or card.get("field")!="Zoology" or card.get("name")!=p["label"]:raise ValueError("exact hummingbird card label mismatch")
 mapping=r.get("canonical_mapping",{})
 if mapping.get("card_id")!=p["card"] or mapping.get("runtime_key")!=s or mapping.get("runtime_label_ko")!=p["label"]:raise ValueError("canonical source-card binding mismatch")
 # The canonical readiness file is an exact JSON array, not a JSON-object
 # receipt. Keep the ready-species exclusion and exact committed binding.
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text(encoding="utf-8"))
 if not isinstance(ready,list) or any(not isinstance(x,str) for x in ready) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/"+p["card"]+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {"recipe_family":"hummingbird_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def independent_source_calibration(ref,s):
 from birds import hummingbird_family_source as producer
 p=PROFILES[s]
 return producer.source_span_calibration(producer.shared.views(ref,p),p)

def native_measurement_ok(metrics,calibration,profile_sha,candidate_sha,joints):
 if not isinstance(metrics,dict):return False
 expected_l=calibration["wings"]["L"]["lateral_span_m"];expected_r=calibration["wings"]["R"]["lateral_span_m"];tol=calibration["tolerance_m"]
 def same(a,b):return isinstance(a,(int,float)) and math.isfinite(a) and math.isclose(a,b,rel_tol=1e-9,abs_tol=1e-12)
 rows=metrics.get("rows",[]);clips={"Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"}
 return (metrics.get("engine")=="4.3-stable (official)" and metrics.get("engine_hash")=="77dcf97d82cbfe4e4615475fa52ca03da645dbd8"
  and metrics.get("candidate_sha256")==candidate_sha and metrics.get("source_sha256")==calibration["source_sha256"] and metrics.get("profile_sha256")==profile_sha
  and metrics.get("bones")==joints and metrics.get("failures")==0 and metrics.get("source_span_pass") is True
  and isinstance(rows,list) and len(rows)==10 and {x.get("clip") for x in rows}==clips and all(x.get("pass") is True for x in rows)
  and same(metrics.get("left_expected_m"),expected_l) and same(metrics.get("right_expected_m"),expected_r) and same(metrics.get("source_tolerance_m"),tol)
  and isinstance(metrics.get("left_measured_m"),(int,float)) and isinstance(metrics.get("right_measured_m"),(int,float))
  and abs(metrics["left_measured_m"]-expected_l)<=tol and abs(metrics["right_measured_m"]-expected_r)<=tol)

def native_check(exe,stage,model,lod,joints,calibration,profile_sha,candidate_sha):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 if sha(model)!=candidate_sha:raise ValueError("exact miniature candidate identity changed")
 log=stage/("native_motion_"+lod+".log")
 args=[str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model),candidate_sha,calibration["source_sha256"],profile_sha,
       format(calibration["wings"]["L"]["lateral_span_m"],".17g"),format(calibration["wings"]["R"]["lateral_span_m"],".17g"),format(calibration["tolerance_m"],".17g")]
 try:r=subprocess.run(args,capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr)
 rows=[]
 for line in r.stdout.splitlines():
  if line.startswith("{"):
   try:rows.append(json.loads(line))
   except ValueError:pass
 metrics=rows[0] if len(rows)==1 else None
 errs=[x for x in r.stderr.splitlines() if "ERROR:" in x or "WARNING:" in x]
 good=r.returncode==0 and not errs and native_measurement_ok(metrics,calibration,profile_sha,candidate_sha,joints)
 return {"status":"NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION","artifact":log.name,"sha256":sha(log),"metrics":metrics,"native_render_verified":False}
def produce(ref,stage,s):
 from birds import hummingbird_family_source as producer
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated hummingbird source family"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[];calibration=independent_source_calibration(ref,s);psha=sha(GAME/PROFILE_PATH)
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/PROFILE_PATH,s,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=39 or len(m["clips"])!=10 or r.get("source_wing_calibration")!=calibration or r.get("profile_sha256")!=psha:raise ValueError("hummingbird candidate measured issues or calibrated source mismatch")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":native_check(exe,stage,path,lod,m["joints"],calibration,psha,r["sha256"])})
 manifest={"schema":"sea-ledger-hummingbird-stage-v1","species":s,"source_sha256":sha(ref),"profile_sha256":psha,"source_wing_calibration":calibration,"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; miniature span and display-slowed wing motion, concealed joints, projected underside, wing gaps and actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"hummingbird_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="hummingbird source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest);calibration=independent_source_calibration(ref,job["species"])
 if (m.get("schema")!="sea-ledger-hummingbird-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
  or m.get("source_wing_calibration")!=calibration or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
  or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact hummingbird stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"])
  if sha(receipt)!=r["receipt_sha256"]:raise ValueError("hummingbird receipt changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  pr=native.read_json(receipt);motion=r.get("native",{})
  if measured["measured_issues"] or pr.get("source_wing_calibration")!=calibration or pr.get("source_sha256")!=key["reference_sha256"] or pr.get("profile_sha256")!=key["profile_sha256"] or pr.get("sha256")!=r["sha256"]:raise ValueError("hummingbird calibrated identity changed")
  if motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":
   log=native.within(stage,motion["artifact"])
   raw=log.read_text();rows=[json.loads(line) for line in raw.splitlines() if line.startswith("{")]
   if sha(log)!=motion["sha256"] or len(rows)!=1 or rows[0]!=motion.get("metrics") or any("ERROR:" in x or "WARNING:" in x for x in raw.splitlines()) or not native_measurement_ok(rows[0],calibration,key["profile_sha256"],r["sha256"],measured["joints"]):raise ValueError("hummingbird native proof mismatch")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(status="REVIEW_HOLD",recipe_family="hummingbird_source",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
