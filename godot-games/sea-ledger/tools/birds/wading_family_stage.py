#!/usr/bin/env python3
"""Existing native-job wrapper for source-pinned wading family, never activation."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE_PATH="tools/birds/wading_family_profiles.json"
GENERATOR="tools/birds/wading_family_source.py"
PROBE="tools/birds/compact_galliform_motion_probe.gd" # shared source-independent bone/clip metric
PROFILES=json.loads((GAME/PROFILE_PATH).read_text())["profiles"]
SUPPORTED={s for s,p in PROFILES.items() if p["status"]=="ATTEMPT_HOLD"}
RECIPE=(PROFILE_PATH,GENERATOR,"tools/birds/wading_family_stage.py",PROBE,
 "tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py")
def sha(p):return native.digest(p)
def canonical(species):
 path="tools/birds/references/"+species+"_reference.png"
 return path,path.replace(".png",".receipt.json")
def identity(job,jobpath,source_commit):
 s=job.get("species")
 if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
  raise ValueError("unsupported wading family attempt")
 p=PROFILES[s];source,receipt=canonical(s);ref=native.validate_reference(job,jobpath)
 src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);r=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
  or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
  or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(source).name
  or r.get("reference_sha256")!=src["sha256"] or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size
  or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
  or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
  or r.get("reference_origin")!=("generated_original_composite" if s=="flamingo" else "generated_original")):
  raise ValueError("exact wading source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 if s=="flamingo":
  prov=r["provenance"];expected=(("tools/beasts/ref/flamingo_side.png",prov["side_source"]),("tools/birds/references/flamingo_front_dorsal_reference.png",prov["supplement_source"]))
  for path,e in expected:
   if e.get("path")!=path:raise ValueError("wrong composite parent")
   want={"sha256":e["sha256"],"blob":e["git_blob"]}
   fp=GAME/path
   if not fp.exists() and not fp.is_symlink() and path.startswith("tools/beasts/ref/"):
    full=fp.relative_to(ROOT).as_posix()
    if shared.git("ls-files","-v","--",full)!="S "+full or shared.git("rev-parse",source_commit+":"+full)!=want["blob"]:raise ValueError("wading sparse parent identity mismatch")
    raw=subprocess.check_output(["git","-C",str(ROOT),"cat-file","blob",want["blob"]],timeout=15)
    if len(raw)!=e["bytes"] or hashlib.sha256(raw).hexdigest()!=want["sha256"]:raise ValueError("wading sparse parent hash mismatch")
    actual=want
   else:actual=shared.committed(path,source_commit)
   if actual!=want:raise ValueError("changed source parent")
   files[path]=actual
  if prov["assembly"].get("interpolation")!="none, no resize or recolor":raise ValueError("unsupported source composition")
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if slot is not None:
  if slot.get("name")!=p["label"] or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("wading game slot mismatch")
 else:
  found=False
  for part in ("explore","story","sea_cards"):
   rel="data/"+part+".json";data=native.read_json(GAME/rel)
   card=data.get("cards",{}).get(p["card"])
   if card is not None:
    files[rel]=shared.committed(rel,source_commit)
    if card.get("field")!="Zoology" or card.get("name")!=p["label"]:raise ValueError("knowledge card label mismatch")
    found=True;break
  if not found:raise ValueError("exact wader knowledge card absent")
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text(encoding="utf-8"))
 if not isinstance(ready,list) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/zoo_"+s+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {"recipe_family":"wading_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE_PATH]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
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
def produce(ref,stage,s):
 from birds import wading_family_source as producer
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated wading source family"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/PROFILE_PATH,s,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or len(m["clips"])!=10:raise ValueError("wading candidate measured issues")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":native_check(exe,stage,path,lod,m["joints"])})
 manifest={"schema":"sea-ledger-wading-stage-v1","species":s,"source_sha256":sha(ref),"profile_sha256":sha(GAME/PROFILE_PATH),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"SOURCE_CREATIVE_INFERENCE; gait extent, hidden neck/foot/wing contact, textures and actual native visuals not approved"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"wading_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="wading source attempt refused; correction identity required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-wading-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
  or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
  or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact wading stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"])
  if sha(receipt)!=r["receipt_sha256"]:raise ValueError("wading receipt changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  if measured["measured_issues"]:raise ValueError("wading static measurement changed")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(status="REVIEW_HOLD",recipe_family="wading_source",reference_sha256=key["reference_sha256"],reference_views_declared=["side","front","dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
