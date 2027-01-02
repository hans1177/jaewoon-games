#!/usr/bin/env python3
"""Exact existing hunting-slot specialist adapter. No automatic registration.
Uses existing canonical folder job, shared queue identity and content cache;
called only for an exact game-label-aligned source profile. Other birds unchanged.
"""
import argparse,json,hashlib,os,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
# Explicit evidence rows, one family implementation. Additional compact
# galliforms need a matching existing game label + source-native landmarks;
# no new generator or per-species queue loop, no automatic taxonomy guess.
PROFILES={"quail":{"label":"자고새","source_subject":"creative_partridge_for_game_label",
 "source":"tools/birds/references/quail_reference.png","receipt":"tools/birds/references/quail_reference.receipt.json",
 "profile":"tools/birds/compact_galliform_quail_profile.json"}}
for _species,_label in (("guineafowl","뿔닭"),("pheasant","꿩")):
 PROFILES[_species]={"label":_label,"source_subject":"creative_"+_species+"_composite_for_game_label",
 "source":"tools/birds/references/"+_species+"_reference.png","receipt":"tools/birds/references/"+_species+"_reference.receipt.json",
 "profile":"tools/birds/compact_galliform_"+_species+"_profile.json"}
SUPPORTED=set(PROFILES)
GENERATOR="tools/birds/compact_galliform_source.py"
PROBE="tools/birds/compact_galliform_motion_probe.gd"
RECIPE_FILES=("tools/birds/compact_galliform_stage.py",GENERATOR,PROBE,
 "tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py",
 "tools/fish/flat_ray_stage.py","data/life.json","data/animal_ready.json","scripts/hunt_view.gd",
 "docs/ART_REQUESTS.json")
# Existing hosted sparse checkout omits these two previously audited paths.
# Accept only exact committed historical bytes, never fetch or trust missing
# changed data. A full checkout must still pass the normal byte checks.
SPARSE_AUDITED={"docs/ART_REQUESTS.json":{"blob":"705490639cf89f9754c4502f3b75a958d0478547","sha256":"9700379ec2a9669019b5fe6d5e9447f17542085835c4ce8ac0fa1e297ffbe5ab"},"scripts/hunt_view.gd":{"blob":"372b63395539018950ef1109aa64991f3c8478f5","sha256":"083cce66640a027c3c715af6a92e9c134eac7ad46b7968e63b9213fbbf30c990"}}
SPARSE_ART_LABELS={"quail":"자고새","guineafowl":"뿔닭","pheasant":"꿩"}
def sha(p):return native.digest(p)
def recipe_binding(rel,commit):
 p=GAME/rel
 if p.exists() or p.is_symlink() or rel not in SPARSE_AUDITED:return shared.committed(rel,commit)
 full=p.relative_to(ROOT).as_posix();pinned=SPARSE_AUDITED[rel]
 if shared.git("ls-files","-v","--",full)!="S "+full or shared.git("rev-parse",commit+":"+full)!=pinned["blob"]:
  raise ValueError("omitted source lacks exact prior audited sparse identity: "+rel)
 return dict(pinned)

def composite_bindings(species,receipt,commit):
 # Raw source and source-conditioned supplemental image stay independently
 # bound; the exact composite receipt is already committed/profile-pinned.
 if species not in {"guineafowl","pheasant"}:raise ValueError("unsupported composite species")
 proof=receipt["provenance"];raw=proof["side_source"];supp=proof["supplement_source"]
 parents={}
 for p,expected in ((raw,"tools/beasts/ref/"+species+"_side.png"),(supp,"tools/birds/references/"+species+"_front_dorsal_reference.png")):
  if p.get("path")!=expected:raise ValueError("source parent path mismatch")
  want={"blob":p["git_blob"],"sha256":p["sha256"]};local=GAME/expected
  if local.exists() or local.is_symlink() or p is supp:
   actual=shared.committed(expected,commit)
  else:
   full=local.relative_to(ROOT).as_posix()
   if shared.git("ls-files","-v","--",full)!="S "+full or shared.git("rev-parse",commit+":"+full)!=want["blob"]:
    raise ValueError("source parent sparse identity mismatch")
   actual=want
  if actual!=want:raise ValueError("exact source parent changed")
  parents[expected]=actual
 if proof["assembly"].get("interpolation")!="none; no scaling or recoloring" or proof["assembly"].get("side_mirror")!="horizontal flip, paste full 1024×1024 raw at [0,500]":
  raise ValueError("composite transformation identity mismatch")
 return parents
def identity(job,jobpath,source_commit):
 if (job.get("species") not in SUPPORTED or job.get("kind")!="missing_knowledge"
     or job.get("requested_quality","game_candidate")!="game_candidate"):
  raise ValueError("unsupported compact galliform profile")
 species=job["species"];binding=PROFILES[species];label=binding["label"];source=binding["source"];receipt_path=binding["receipt"];profile_path=binding["profile"]
 ref=native.validate_reference(job,jobpath);src=shared.committed(source,source_commit);rc=shared.committed(receipt_path,source_commit)
 files={f:recipe_binding(f,source_commit) for f in RECIPE_FILES+(profile_path,)}
 profile=native.read_json(GAME/profile_path);receipt=native.read_json(GAME/receipt_path)
 if (ref!=(GAME/source).resolve() or src["sha256"]!=profile["source_sha256"] or src["blob"]!=profile["source_git_blob"] or rc["blob"]!=profile["source_receipt_git_blob"]
     or job.get("reference_receipt_sha256")!=rc["sha256"]
     or receipt.get("schema")!="sea-ledger-bird-reference-intake-v1" or receipt.get("species")!=species or receipt.get("platform")!="godot"
     or receipt.get("reference")!=Path(source).name or receipt.get("reference_sha256")!=src["sha256"] or receipt.get("reference_git_blob")!=src["blob"]
     or receipt.get("reference_origin")!=("generated_original" if species=="quail" else "generated_original_composite") or receipt.get("bytes")!=ref.stat().st_size
     or receipt.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or receipt.get("status")!="SOURCE_ONLY_HOLD"
     or any(receipt.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
     or (species=="quail" and (receipt.get("canonical_mapping",{}).get("runtime_label_ko")!=label
     or receipt.get("canonical_mapping",{}).get("runtime_key")!=species))):
  raise ValueError("exact canonical galliform source/receipt identity refused")
 if species!="quail":files.update(composite_bindings(species,receipt,source_commit))
 if profile.get("source_subject")!=binding["source_subject"] or profile.get("runtime_species")!=species or profile.get("display_label")!=label:
  raise ValueError("source subject not aligned to existing label")
 life=native.read_json(GAME/"data/life.json");art_path=GAME/"docs/ART_REQUESTS.json"
 if art_path.is_file():
  art=native.read_json(art_path)
  art_label=any(isinstance(v,list) and any(isinstance(r,dict) and r.get("id")==species and r.get("name")==label for r in v) for v in art.values())
 else:
  art_label=files["docs/ART_REQUESTS.json"]==SPARSE_AUDITED["docs/ART_REQUESTS.json"] and SPARSE_ART_LABELS.get(species)==label
 if (life.get("species",{}).get(species,{}).get("name")!=label
     or not any(species in p.get("common",[]) or species in p.get("rare",[]) for p in life["ports"].values())
     or not art_label):
  raise ValueError("existing game-label hunting slot absent or altered")
 ready=json.loads((GAME/"data/animal_ready.json").read_text())
 if not isinstance(ready,list) or species in ready:raise ValueError("existing registry preserved or invalid")
 for rel in ("assets/animals/"+species+".glb","assets/beasts/"+species+".glb"):
  p=GAME/rel
  if p.exists() or shared.git("ls-tree",source_commit,"--",p.relative_to(ROOT).as_posix()):raise ValueError("existing live galliform model, no duplicate")
 return {"recipe_family":"compact_galliform","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
         "profile_sha256":files[profile_path]["sha256"],"implementation":files[GENERATOR]["sha256"],"recipe_sources":files,
         "target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def native_check(exe,stage,model,lod):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE"}
 probe=stage/("native_motion_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200]}
 probe.write_text(r.stdout+"\n"+r.stderr)
 rows=[]
 for line in r.stdout.splitlines():
  if line.startswith("{"):
   try:rows.append(json.loads(line))
   except ValueError:pass
 good=(r.returncode==0 and len(rows)==1 and rows[0].get("failures")==0 and rows[0].get("bones")==39
       and len(rows[0].get("rows",[]))==10 and all(x.get("pass") is True for x in rows[0]["rows"]))
 # Headless metrics never substitute visual approval; unknown diagnostic HOLD.
 lines=r.stderr.splitlines();errs=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
 known_dummy=bool(errs) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errs)
 status=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if known_dummy else "NATIVE43_TECHNICAL_MOTION_PASS") if good and (not errs or known_dummy) else "HOLD_NATIVE_MOTION"
 return {"status":status,"artifact":probe.name,"sha256":sha(probe),"metrics":rows[0] if len(rows)==1 else None,"native_render_verified":False}
def produce(ref,stage,species):
 # Planning/identity executes before numerical producer dependencies are installed.
 from birds import compact_galliform_source as producer
 binding=PROFILES[species];profile_path=binding["profile"]
 stage.mkdir(exist_ok=False);(stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated compact galliform"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 exe=native.turkey_target43();rows=[]
 for lod in ("pc","mobile"):
  r=producer.produce(ref,GAME/profile_path,stage/lod,lod);path=stage/lod/r["file"];m=native.check_bird_file(path,r["sha256"],lod)
  if m["measured_issues"] or m["joints"]!=39 or len(m["clips"])!=10:raise ValueError("compact galliform actual GLB measurements fail")
  rows.append({"lod":lod,"candidate":lod+"/"+r["file"],"sha256":r["sha256"],"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"native":native_check(exe,stage,path,lod)})
 manifest={"schema":"sea-ledger-compact-galliform-stage-v1","species":species,"display_label":binding["label"],"source_sha256":sha(ref),"profile_sha256":sha(GAME/profile_path),"native_runner_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":rows,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"retry_same_identity":False,"reason":"CREATIVE_SOURCE_AND_HIDDEN_ANATOMY_UNVERIFIED; wing-fold/contact and visual calibration remain HOLD"}
 (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
 ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("source copy changed")
 stage=out/"compact_galliform_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",job["species"]],out,timeout,report)
 if code:report.update(status="HOLD",reason="compact specialist refused exact source; changed recipe required",retry_same_identity=False);return
 manifest=stage/"manifest.json";m=native.read_json(manifest)
 if (m.get("schema")!="sea-ledger-compact-galliform-stage-v1" or m.get("species")!=job["species"] or m.get("source_sha256")!=key["reference_sha256"] or m.get("profile_sha256")!=key["profile_sha256"]
     or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
     or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact compact stage identity mismatch")
 outputs=[]
 for r in m["rows"]:
  path=native.within(stage,r["candidate"]);p=native.within(stage,r["receipt"])
  if sha(p)!=r["receipt_sha256"]:raise ValueError("compact receipt changed")
  actual=native.check_bird_file(path,r["sha256"],r["lod"])
  if actual["measured_issues"]:raise ValueError("compact static measurement changed")
  outputs.append({**actual,"lod":r["lod"],"candidate":path.relative_to(out).as_posix(),"attempts":1})
 report.update(status="REVIEW_HOLD",recipe_family="compact_galliform",reference_sha256=key["reference_sha256"],reference_views_verified=["side","front","dorsal"],outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),reason=m["reason"],retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=sorted(SUPPORTED),required=True);a=p.parse_args();produce(a.reference,a.output,a.species)
