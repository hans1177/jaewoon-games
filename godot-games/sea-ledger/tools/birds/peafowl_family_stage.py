#!/usr/bin/env python3
"""Exact peafowl source-specific adapter, existing avian loft and segmented feather train, no active placement."""
import argparse,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/peafowl_family_profiles.json";GENERATOR="tools/birds/peafowl_family_source.py";PROBE="tools/birds/peafowl_motion_probe.gd"
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"];SUPPORTED=frozenset(PROFILES)
def asset_key(sp):return PROFILES[sp]["card"]
def source_path(sp):return "tools/birds/references/"+sp+"_reference.png"
def receipt_path(sp):return source_path(sp).replace(".png",".receipt.json")
def sha(p):return native.digest(p)
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/peafowl_family_stage.py","tools/birds/peafowl_family_check.py",PROBE,"tools/birds/seabird_family_source.py","tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py","data/knowledge.json","data/explore.json","data/story.json","data/life.json","data/animal_ready.json")
def identity(job,jobpath,commit):
 sp=job.get("species")
 if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported peafowl")
 p=PROFILES[sp];source=source_path(sp);rp=receipt_path(sp);ref=native.validate_reference(job,jobpath)
 src,rc=shared.committed(source,commit),shared.committed(rp,commit);d=native.read_json(GAME/rp)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
     or job.get("reference_receipt_sha256")!=rc["sha256"] or d.get("schema")!="sea-ledger-bird-reference-intake-v1" or d.get("platform")!="godot" or d.get("species")!=sp
     or d.get("reference")!=ref.name or d.get("reference_sha256")!=src["sha256"] or d.get("reference_git_blob")!=src["blob"] or d.get("bytes")!=ref.stat().st_size
     or d.get("reference_origin")!="generated_original" or d.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or d.get("status")!="SOURCE_ONLY_HOLD"
     or not d.get("provenance",{}).get("existing_game_species","").startswith("peafowl (Calicut common hunting slot), Animals/"+p["card"]+" conceptual identity;") or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))):raise ValueError("exact peafowl source/card receipt mismatch")
 if not any(n.get("id")==p["card"] and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge missing")
 if not any(native.read_json(GAME/f).get("cards",{}).get(p["card"],{}).get("name")==p["label"] and native.read_json(GAME/f).get("cards",{}).get(p["card"],{}).get("field")=="Zoology" for f in ("data/explore.json","data/story.json")):raise ValueError("canonical card missing")
 life=native.read_json(GAME/"data/life.json")
 slot=life.get("species",{}).get(sp,{})
 if slot.get("name")!=p["label"] or slot.get("key")!="Animals/"+p["card"] or not any(sp in q.get("common",[]) or sp in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("canonical existing peafowl Life slot mismatch")
 ready=json.loads((GAME/"data/animal_ready.json").read_text())
 if not isinstance(ready,list) or sp in ready:raise ValueError("existing bird preserved")
 for rel in ("assets/animals/"+sp+".glb","assets/beasts/"+sp+".glb","assets/birds/"+sp+".glb","assets/animals/"+p["card"]+"_original.glb","assets/vibe_review/"+p["card"]+"_review.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 files={f:shared.committed(f,commit) for f in RECIPE}
 return {"recipe_family":"peafowl_closed_train","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def native_check(exe,stage,model,lod,joints):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_motion_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr)
 rows=[json.loads(x) for x in r.stdout.splitlines() if x.startswith("{")]
 good=r.returncode==0 and len(rows)==1 and rows[0].get("failures")==0 and rows[0].get("bones")==joints and len(rows[0].get("rows",[]))==7 and all(x.get("pass") is True for x in rows[0]["rows"])
 errs=[x for x in r.stderr.splitlines() if "ERROR:" in x or "WARNING:" in x]
 return {"status":"NATIVE43_TECHNICAL_MOTION_PASS" if good and not errs else "HOLD_NATIVE_MOTION","artifact":log.name,"sha256":sha(log),"metrics":rows[0] if len(rows)==1 else None,"native_render_verified":False}
EXPECTED=frozenset(("Idle","Walk","Peck","Alert","Preen","Train_Sway","Train_Raise"))
def check_file(path,expected,lod):
 m=native.actual_glb(path);issues=[]
 if m["sha256"]!=expected:raise ValueError("candidate SHA mismatch")
 if set(m["clips"])!=EXPECTED or len(m["clips"])!=len(EXPECTED) or m["joints"]!=37:issues.append("incorrect closed-train motion/rig")
 if not 0<m["triangles"]<=(6000 if lod=="mobile" else 16000):issues.append("triangle budget")
 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"):
  if m["topology"][k]:issues.append(k)
 return {**m,"lod":lod,"measured_issues":issues}
def produce(ref,stage,sp):
 from birds.peafowl_family_source import produce as build
 from birds.peafowl_family_check import check
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated source closed-train peafowl"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=build(ref,GAME/PROFILE_PATH,sp,stage/lod,lod);path=stage/lod/r["file"];m=check_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=37 or len(m["clips"])!=7:raise ValueError("peafowl static candidate refused")
  proof=check(path,ref,GAME/PROFILE_PATH);pp=stage/lod/"fit_check.json"
  if min(proof["body_source_IoU_side_front"])<.93 or proof["full_source_IoU_side_front"][0]<.88 or proof["dorsal_train_IoU"]<.95 or any(v["vertices_inside_body"]<3 for v in proof["rest_attachment"].values()):raise ValueError("source body fit or attachment refused")
  pp.write_text(json.dumps(proof,indent=2)+"\n")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"fit_proof":lod+"/fit_check.json","fit_proof_sha256":sha(pp),"native":native_check(exe,stage,path,lod,m["joints"])})
 manifest={"schema":"sea-ledger-peafowl-stage-v1","species":sp,"source_sha256":sha(ref),"profile_sha256":sha(GAME/PROFILE_PATH),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; source closed train and crest, foreshortened front train differs side/dorsal; no fan or flight, hidden anatomy inferred; actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"peafowl_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="peafowl source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-peafowl-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("exact peafowl stage identity")
 outputs=[]
 for row in m["rows"]:
  path=native.within(stage,row["candidate"]);receipt=native.within(stage,row["receipt"]);fit=native.within(stage,row["fit_proof"])
  if sha(receipt)!=row["receipt_sha256"] or sha(fit)!=row["fit_proof_sha256"]:raise ValueError("candidate proof changed")
  measured=check_file(path,row["sha256"],row["lod"])
  if measured["measured_issues"]:raise ValueError("peafowl static measurement changed")
  outputs.append({**measured,"lod":row["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
  for f in (receipt,fit):outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":sha(f),"artifact_kind":"proof"})
  if row["native"].get("artifact"):
   log=native.within(stage,row["native"]["artifact"])
   if sha(log)!=row["native"]["sha256"]:raise ValueError("native evidence changed")
   outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
 report.update(status="REVIEW_HOLD",recipe_family="peafowl_closed_train",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=SUPPORTED,required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
