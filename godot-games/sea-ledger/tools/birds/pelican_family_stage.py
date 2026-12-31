#!/usr/bin/env python3
"""Exact original side/front plus independently observed pelican spread supplement. Inactive only."""
import argparse,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared

PROFILE="tools/birds/pelican_family_profile.json"
GENERATOR="tools/birds/pelican_family_source.py"
ORIGINAL="tools/birds/references/pelican_reference.png"
ORIGINAL_RC="tools/birds/references/pelican_reference.receipt.json"
SUPPLEMENT="tools/birds/evidence/source_archive/pelican_replacement_dorsal.png"
SUPPLEMENT_RC="tools/birds/evidence/source_archive/pelican_replacement_dorsal.receipt.json"
PROBE="tools/birds/pelican_motion_probe.gd"
PROFILES={"pelican":json.loads((GAME/PROFILE).read_text())["profile"]}
SUPPORTED=frozenset(PROFILES)
RECIPE=(PROFILE,GENERATOR,"tools/birds/pelican_family_stage.py",PROBE,
 "tools/birds/seabird_family_source.py","tools/birds/raptor_family_source.py","tools/birds/compact_galliform_source.py",
 "tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","tools/fish/flat_ray_stage.py",SUPPLEMENT,SUPPLEMENT_RC)
def asset_key(s):
 if s!="pelican":raise ValueError("exact pelican only")
 return "zoo_pelican"
def source_path(s):
 asset_key(s);return ORIGINAL
def receipt_path(s):
 asset_key(s);return ORIGINAL_RC
def sha(p):return native.digest(p)

def identity(job,jobpath,source_commit):
 s=job.get("species");p=PROFILES.get(s)
 if not p or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported pelican attempt")
 ref=native.validate_reference(job,jobpath);src=shared.committed(ORIGINAL,source_commit);rc=shared.committed(ORIGINAL_RC,source_commit);r=native.read_json(GAME/ORIGINAL_RC)
 if (ref!=(GAME/ORIGINAL).resolve() or src["sha256"]!=p["source_sha256"] or src["blob"]!=p["source_git_blob"] or rc["blob"]!=p["receipt_git_blob"]
 or job.get("reference_receipt_sha256")!=rc["sha256"] or r.get("schema")!="sea-ledger-bird-reference-intake-v1"
 or r.get("platform")!="godot" or r.get("species")!=s or r.get("reference")!=Path(ORIGINAL).name or r.get("reference_sha256")!=src["sha256"]
 or r.get("reference_git_blob")!=src["blob"] or r.get("bytes")!=ref.stat().st_size or r.get("reference_origin")!="generated_original"
 or r.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or r.get("status")!="SOURCE_ONLY_HOLD"
 or any(r.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))):
  raise ValueError("exact original pelican source identity refused")
 files={f:shared.committed(f,source_commit) for f in RECIPE}
 supp=files[SUPPLEMENT];sr=files[SUPPLEMENT_RC];x=native.read_json(GAME/SUPPLEMENT_RC);pr=x.get("provenance",{})
 if (supp["sha256"]!=p["spread_supplement"]["sha256"] or supp["blob"]!=p["spread_supplement"]["git_blob"] or sr["blob"]!=p["spread_supplement"]["receipt_git_blob"]
 or x.get("schema")!="sea-ledger-bird-supplement-source-v1" or x.get("platform")!="godot" or x.get("species")!="pelican" or x.get("reference")!=SUPPLEMENT
 or x.get("reference_sha256")!=supp["sha256"] or x.get("reference_git_blob")!=supp["blob"] or x.get("bytes")!=(GAME/SUPPLEMENT).stat().st_size
 or x.get("reference_origin")!="generated_original" or x.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or x.get("status")!="SOURCE_ONLY_HOLD"
 or pr.get("parent_original")!={"path":ORIGINAL,"sha256":src["sha256"],"git_blob":src["blob"]}
 or any(pr.get(k) is not False for k in ("provider_receipt_authenticated","owner_signed_original_claim","rights_independently_verified"))
 or any(x.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
 or x.get("layout",{}).get("component_bounds")!=[p["spread_supplement"]["bbox"]]):
  raise ValueError("exact supplemental pelican spread identity refused")
 # The exact supplement bytes/receipt are pinned above. Pixel-level spread_view
 # runs in maker.produce for each LOD after the numeric/image dependency setup.
 life=native.read_json(GAME/"data/life.json");files["data/life.json"]=shared.committed("data/life.json",source_commit)
 slot=life.get("species",{}).get(s)
 if not slot or slot.get("name")!=p["label"] or slot.get("key")!="Animals/zoo_pelican" or not any(s in q.get("common",[]) or s in q.get("rare",[]) for q in life["ports"].values()):raise ValueError("exact pelican slot mismatch")
 cardrel="data/explore.json";card=native.read_json(GAME/cardrel).get("cards",{}).get(p["card"]);files[cardrel]=shared.committed(cardrel,source_commit)
 if not isinstance(card,dict) or card.get("field")!="Zoology" or card.get("name")!=p["card_label"]:raise ValueError("exact pelican card mismatch")
 files["data/animal_ready.json"]=shared.committed("data/animal_ready.json",source_commit)
 ready=json.loads((GAME/"data/animal_ready.json").read_text())
 if not isinstance(ready,list) or any(not isinstance(k,str) for k in ready) or s in ready:raise ValueError("existing active bird preserved")
 for rel in ("assets/animals/"+s+".glb","assets/beasts/"+s+".glb","assets/birds/"+s+".glb","assets/animals/"+p["card"]+"_original.glb"):
  pp=GAME/rel
  if pp.exists() or shared.git("ls-tree",source_commit,"--",pp.relative_to(ROOT).as_posix()):raise ValueError("existing model preserved")
 return {"recipe_family":"pelican_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"supplement_reference_sha256":supp["sha256"],"supplement_receipt_sha256":sr["sha256"],"profile_sha256":files[PROFILE]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
CLIPS={"Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start","Swim_Stroke","Swim_Glide"}
def motion_metrics(raw):
 rows=[json.loads(line) for line in raw.splitlines() if line.startswith("{")]
 if len(rows)!=1 or any("ERROR:" in x or "WARNING:" in x for x in raw.splitlines()):raise ValueError("exact pelican native motion log invalid")
 m=rows[0]
 if (not raw.startswith("Godot Engine v4.3.stable.official.77dcf97d8") or m.get("bones")!=39 or m.get("failures")!=0 or {x.get("clip") for x in m.get("rows",[])}!=CLIPS
 or len(m["rows"])!=12 or not all(x.get("pass") is True for x in m["rows"]) or not 2.2<=m.get("deployed_wing_span_m",0)<=2.8):raise ValueError("exact pelican native metrics refused")
 return m
def native_check(exe,stage,model,lod):
 if not exe:raise ValueError("exact Godot4.3 required")
 p=stage/("native_motion_"+lod+".log")
 r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model)],capture_output=True,text=True,timeout=70)
 raw=r.stdout+"\n"+r.stderr;p.write_text(raw)
 if r.returncode:raise ValueError("pelican native motion process failed")
 return {"status":"NATIVE43_TECHNICAL_MOTION_PASS","artifact":p.name,"sha256":sha(p),"metrics":motion_metrics(raw),"native_render_verified":False}
def produce(ref,stage,sp):
 if sp!="pelican":raise ValueError("exact pelican only")
 from birds import pelican_family_source as maker
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated exact pelican source"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=maker.produce(ref,GAME/SUPPLEMENT,GAME/PROFILE,stage/lod,lod);p=stage/lod/r["file"];m=native.check_bird_file(p,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=39 or set(m["clips"])!=CLIPS or any(m["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("pelican source geometry gate refused")
  proof=native_check(exe,stage,p,lod)
  if not 2.2<=proof["metrics"]["deployed_wing_span_m"]<=2.8:raise ValueError("measured pelican wingspan refused")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":proof})
 if abs(rows[0]["native"]["metrics"]["deployed_wing_span_m"]-rows[1]["native"]["metrics"]["deployed_wing_span_m"])>.02:raise ValueError("pelican LOD wing mismatch")
 m={"schema":"sea-ledger-pelican-stage-v1","species":sp,"source_sha256":sha(ref),"supplement_sha256":sha(GAME/SUPPLEMENT),"profile_sha256":sha(GAME/PROFILE),"native_runner_sha256":native.TURKEY_TARGET43_SHA,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"Exact original plus spread-only creative supplement; concealed depth/underside remain inferred; no visual approval"}
 (stage/"manifest.json").write_text(json.dumps(m,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source changed")
 stage=out/"pelican_family_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species","pelican"],out,timeout,report)
 if code:report.update(status="HOLD",reason="exact pelican source attempt refused",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-pelican-stage-v1" or m.get("species")!="pelican" or m.get("source_sha256")!=key["reference_sha256"] or m.get("supplement_sha256")!=key["supplement_reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("exact pelican stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);receipt=native.within(stage,r["receipt"]);pr=r["native"];log=native.within(stage,pr["artifact"])
  if sha(receipt)!=r["receipt_sha256"] or pr.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or sha(log)!=pr["sha256"] or motion_metrics(log.read_text())!=pr["metrics"] or not 2.2<=pr["metrics"]["deployed_wing_span_m"]<=2.8:raise ValueError("exact pelican native receipt refused")
  cr=native.read_json(receipt)
  if cr.get("supplement_sha256")!=key["supplement_reference_sha256"] or cr.get("source_sha256")!=key["reference_sha256"] or cr.get("sha256")!=r["sha256"]:raise ValueError("exact pelican source proof changed")
  measured=native.check_bird_file(path,r["sha256"],r["lod"])
  if measured["measured_issues"]:raise ValueError("pelican static measurement changed")
  outputs.append({**measured,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(status="REVIEW_HOLD",recipe_family="pelican_source",reference_sha256=key["reference_sha256"],supplement_reference_sha256=key["supplement_reference_sha256"],reference_views_declared=["side","front","folded_dorsal","spread_dorsal"],reference_views_verified=[],source_semantics_verified=False,outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=["pelican"],required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
