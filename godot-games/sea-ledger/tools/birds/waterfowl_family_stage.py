#!/usr/bin/env python3
"""Exact-source adapter for the existing three-species waterfowl producer.
No second geometry maker, no new queue, no visual approval or runtime placement.
"""
import argparse,hashlib,json,os,re,shutil,subprocess,sys
from importlib.metadata import version,PackageNotFoundError
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILE="tools/birds/waterfowl_source_profiles.json"
SELF="tools/birds/waterfowl_family_stage.py";RETRY_POLICY="tools/birds/waterfowl_retry_policy.json"
WRAPPER="tools/birds/build_birds.py";PRODUCER="tools/birds/native_avian.py";PROBE="tools/birds/native_proof.gd";REQUIREMENTS="tools/birds/requirements.txt"
PROFILES=json.loads((GAME/PROFILE).read_text(encoding="utf-8"))
if PROFILES.get("schema")!="sea-ledger-waterfowl-source-profiles-v1":raise ValueError("waterfowl profile schema")
PROFILES=PROFILES["profiles"];SUPPORTED=set(PROFILES)
if SUPPORTED!={"wildduck","duck","goose"}:raise ValueError("unexpected existing maker species set")
RECIPE_FILES=(PROFILE,"tools/birds/waterfowl_family_stage.py",WRAPPER,PRODUCER,PROBE,REQUIREMENTS,"tools/fish/flat_ray_stage.py","tools/vibe_native_job.py","data/life.json")
EXTRA_PINS={"xatlas":"0.0.11","fast-simplification":"0.2.0","scikit-image":"0.26.0"}
def sha(p):return native.digest(p)
def source_parent(proof,expected,commit,allow_sparse=False):
 if not isinstance(proof,dict) or proof.get("path")!=expected:raise ValueError("waterfowl parent path identity")
 p=GAME/expected;want={"blob":proof["git_blob"],"sha256":proof["sha256"]}
 if p.exists() or p.is_symlink() or not allow_sparse:
  actual=shared.committed(expected,commit)
 else:
  full=p.relative_to(ROOT).as_posix()
  if shared.git("ls-files","-v","--",full)!="S "+full or shared.git("rev-parse",commit+":"+full)!=want["blob"]:raise ValueError("waterfowl raw side sparse identity mismatch")
  actual=want
 if actual!=want:raise ValueError("waterfowl source parent changed")
 return actual
def scoped_retry_policy(files,sp,src,source_commit):
 policy=shared.committed(RETRY_POLICY,source_commit);d=native.read_json(GAME/RETRY_POLICY)
 if d.get("schema")!="sea-ledger-waterfowl-retry-policy-v1" or d.get("to")!=files[SELF] or d.get("profiles")!=files[PROFILE] or d.get("producer_to")!=files[PRODUCER]:raise ValueError("exact waterfowl retry recipe identity mismatch")
 previous=d["from"]
 if not re.fullmatch(r"[0-9a-f]{40}",previous.get("blob","")) or not re.fullmatch(r"[0-9a-f]{64}",previous.get("sha256","")):raise ValueError("invalid previous wrapper identity")
 if sp in ("goose","wildduck"):
  # Preserve existing complete dual-LOD keys only for the exact unchanged
  # source/profile reviewed in the committed compatibility policy.
  if d["unchanged_sources"].get(sp)!=src:raise ValueError("waterfowl unchanged source identity mismatch")
  files[SELF]=previous
  # The reviewed producer change is exclusively Muscovy front continuity;
  # the exact older producer identity remains for these unchanged sources.
  files[PRODUCER]=d["producer_from"]
  return None
 raw=d["prior_duck_terminal_json"];prior=json.loads(raw)
 if (sp!="duck" or d.get("prior_duck_terminal_sha256")!=hashlib.sha256(raw.encode()).hexdigest()
     or prior.get("schema")!="sea-ledger-vibe-source-terminal-v2" or prior.get("species")!=sp or prior.get("source_sha256")!=src["sha256"]
     or prior.get("status")!="HOLD" or prior.get("reason")!="waterfowl no actual valid requested candidate"
     or prior.get("candidate_sha256s")!=[] or any(prior.get(k) is not False for k in ("visual_approval","production_activation"))
     or not re.fullmatch(r"[0-9a-f]{64}",prior.get("key","")) or not re.fullmatch(r"[0-9a-f]{64}",prior.get("job_receipt_sha256",""))):
  raise ValueError("exact prior duck bounded retry proof mismatch")
 files[RETRY_POLICY]=policy
 return {"requested_lods":["mobile"],"prior_key":prior["key"],"prior_terminal_sha256":d["prior_duck_terminal_sha256"],"reason":prior["reason"],"measured_correction":"muscovy_front_mask_continuity"}
def identity(job,jobpath,source_commit):
 sp=job.get("species")
 if sp not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact waterfowl species")
 profile=PROFILES[sp];source="tools/birds/references/"+sp+"_reference.png";receipt="tools/birds/references/"+sp+"_reference.receipt.json"
 ref=native.validate_reference(job,jobpath);src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);d=native.read_json(GAME/receipt)
 if (ref!=(GAME/source).resolve() or src!={"blob":profile["source_blob"],"sha256":profile["source_sha256"]} or rc["blob"]!=profile["receipt_blob"]
     or job.get("reference_receipt_sha256")!=rc["sha256"] or d.get("schema")!="sea-ledger-bird-reference-intake-v1" or d.get("platform")!="godot" or d.get("species")!=sp
     or d.get("reference")!=ref.name or d.get("reference_sha256")!=src["sha256"] or d.get("reference_git_blob")!=src["blob"] or d.get("bytes")!=ref.stat().st_size
     or d.get("reference_origin")!=profile["source_origin"] or d.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or d.get("status")!="SOURCE_ONLY_HOLD"
     or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
     or d.get("canonical_mapping",{}).get("runtime_key")!=sp or d.get("canonical_mapping",{}).get("runtime_label_ko")!=profile["label"]
     or d.get("layout",{}).get("kind")!="avian_side_front_dorsal" or [r["bbox"] for r in d["layout"]["panels"]]!=profile["source_views"]):raise ValueError("exact waterfowl reference/receipt identity mismatch")
 files={p:shared.committed(p,source_commit) for p in RECIPE_FILES}
 # Canonical current label and slot; no new roster or shared surrogate model.
 life=native.read_json(GAME/"data/life.json")
 if life["species"].get(sp,{}).get("name")!=profile["label"] or not any(sp in p.get("common",[])+p.get("rare",[]) for p in life["ports"].values()):raise ValueError("existing canonical waterfowl slot absent")
 if profile["source_origin"]=="generated_original_composite":
  proven=d["provenance"]
  if proven.get("side_source")!=profile["raw_parent"] or proven.get("supplement_source")!=profile["supplement"] or proven["assembly"].get("interpolation")!="none; no scaling or recoloring" or proven["assembly"].get("side_mirror")!="horizontal flip, paste full 1024×1024 raw at [0,500]":raise ValueError("composite source transformation identity mismatch")
  for proof,path,sparse in ((profile["raw_parent"],"tools/beasts/ref/"+sp+"_side.png",True),(profile["supplement"],"tools/birds/references/"+sp+"_front_dorsal_reference.png",False)):
   files[path]=source_parent(proof,path,source_commit,sparse)
 for rel in ("assets/animals/"+sp+".glb","assets/beasts/"+sp+".glb","assets/birds/"+sp+".glb","assets/animals/zoo_"+sp+"_original.glb","assets/vibe_review/zoo_"+sp+"_review.glb"):
  p=GAME/rel
  if p.exists() or shared.git("ls-tree",source_commit,"--",p.relative_to(ROOT).as_posix()):raise ValueError("existing live/review waterfowl asset; no duplicate")
 retry=scoped_retry_policy(files,sp,src,source_commit)
 return {**({"waterfowl_retry":retry} if retry else {}),"recipe_family":"waterfowl_source","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"profile_sha256":files[PROFILE]["sha256"],"implementation":files[PRODUCER]["sha256"],"recipe_sources":files,"extra_dependencies":EXTRA_PINS,"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
def runtime_dependencies():
 requirements=dict(line.strip().split("==",1) for line in (GAME/REQUIREMENTS).read_text().splitlines() if "==" in line)
 if any(requirements.get(n)!=v for n,v in EXTRA_PINS.items()):raise ValueError("existing waterfowl extra dependency pins changed")
 actual={}
 for n,v in EXTRA_PINS.items():
  try:actual[n]=version(n)
  except PackageNotFoundError as e:raise ValueError("existing waterfowl dependency unavailable: "+n) from e
  if actual[n]!=v:raise ValueError("existing waterfowl dependency version mismatch: "+n)
 return actual
def native_probe(exe,stage,model,lod,sp,triangles):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE"}
 log=stage/("native_"+lod+".log")
 env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
 try:r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(GAME/PROBE),"--",str(model),sp],capture_output=True,text=True,timeout=90,env=env)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_MOTION_ERROR","reason":str(e)[:200]}
 raw=r.stdout+"\n"+r.stderr;log.write_text(raw)
 marker=re.findall(r"NATIVE_AVIAN_PASS joints=(\d+) clips=(\d+) tris=(\d+) morph=([0-9.]+) flap_wrist_delta=([0-9.]+)",r.stdout)
 ok=r.returncode==0 and len(marker)==1 and tuple(map(int,marker[0][:3]))==(58,14,triangles) and float(marker[0][3])>.94 and float(marker[0][4])>.1
 lines=r.stderr.splitlines();errs=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
 dummy=bool(errs) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errs)
 status=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy else "NATIVE43_TECHNICAL_MOTION_PASS") if ok and (not errs or dummy) else "HOLD_NATIVE_MOTION"
 return {"status":status,"artifact":log.name,"sha256":sha(log),"exit_code":r.returncode,"native_render_verified":False}
def prepare_producer_input(ref,stage,sp):
 # Existing source parser's global area gate excludes the small front
 # panel of the two exact large composites. Compact only their three
 # audited source rectangles. Pixels are copied without resampling.
 profile=PROFILES[sp]
 if profile["source_origin"]!="generated_original_composite":
  return ref,{"kind":"identity","source_sha256":sha(ref),"producer_input_sha256":sha(ref)}
 from PIL import Image
 path=stage/"producer_reference.png";placements=((0,300),(1210,0),(1000,820));moves=[]
 with Image.open(ref) as im:
  if im.format!="PNG" or im.mode!="RGB":raise ValueError("exact source image format")
  canvas=Image.new("RGB",(2200,1720),(200,200,200))
  for box,pos in zip(profile["source_views"],placements):
   x0,y0,x1,y1=box;crop=(max(0,x0-24),max(0,y0-24),min(im.width,x1+24),min(im.height,y1+24))
   src=im.crop(crop)
   if pos[0]+src.width>canvas.width or pos[1]+src.height>canvas.height:raise ValueError("audited source crop exceeds compact canvas")
   canvas.paste(src,pos);moves.append({"source_box":list(crop),"paste":list(pos)})
  canvas.save(path)
 return path,{"kind":"lossless_source_panel_compaction","source_sha256":sha(ref),"producer_input_sha256":sha(path),"artifact":path.name,"canvas":[2200,1720],"background":[200,200,200],"moves":moves,"resampling":False}
def run(job,jobpath,out,report,key,timeout):
 sp=job["species"];ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
 if sha(copy)!=key["reference_sha256"]:raise ValueError("waterfowl retained source identity")
 actual_deps=runtime_dependencies()
 stage=out/"waterfowl_stage";stage.mkdir()
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated waterfowl source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 producer_input,input_layout=prepare_producer_input(copy,stage,sp)
 retry=key.get("waterfowl_retry");requested=["mobile"] if retry else ["pc","mobile"]
 code=native.call(GAME/WRAPPER,[producer_input,"--species",sp,"--lod","mobile" if retry else "both","--output-dir",stage],out,timeout,report)
 if code:report.update(status="HOLD",reason="existing waterfowl producer refused source; changed recipe required",retry_same_identity=False);return
 index=stage/(sp+"_production_HOLD.json");d=native.read_json(index);exe=native.turkey_target43()
 if d.get("reference_sha256")!=input_layout["producer_input_sha256"] or d.get("species")!=sp or d.get("approved") is not False or sorted(r["lod"] for r in d["outputs"])!=sorted(requested):raise ValueError("waterfowl producer index identity mismatch")
 if (native.TURKEY_TARGET43_SHA if exe else None)!=key["target_43_sha256"]:raise ValueError("waterfowl target identity mismatch")
 rows=[];outputs=[];missing=[]
 for row in d["outputs"]:
  b=row.get("best_candidate");lod=row["lod"]
  if not b:
   diagnostics=[]
   for attempt in row.get("attempts",[])[:3]:
    reason=str(attempt.get("reason",""))[-500:];reason=re.sub(r"(?i)(bearer\s+)[A-Za-z0-9._-]+",r"\1[redacted]",reason);reason=re.sub(r"(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]+","[redacted]",reason)
    diagnostics.append({"attempt":attempt.get("attempt"),"status":attempt.get("status"),"reason":reason})
   missing.append({"lod":lod,"reason":"NO_ACTUAL_CANDIDATE","producer_diagnostics":diagnostics,"producer_index_sha256":sha(index)});continue
  p=native.within(stage,b["file"]);rp=native.within(stage,p.with_suffix(".receipt.json").name);r=native.read_json(rp)
  if r.get("source_reference_sha256")!=input_layout["producer_input_sha256"] or r.get("species")!=sp or r.get("lod")!=lod or r.get("sha256")!=b["sha256"] or r.get("producer_sha256")!=key["implementation"] or r.get("status")!="BUILD_UNREVIEWED_HOLD":raise ValueError("waterfowl candidate receipt mismatch")
  actual=native.check_bird_file(p,b["sha256"],lod)
  if actual["measured_issues"] or actual["joints"]!=58 or len(actual["clips"])!=14:
   missing.append({"lod":lod,"reason":"STATIC_STRUCTURE_FAILED"});continue
  rows.append({"lod":lod,"candidate":p.name,"sha256":b["sha256"],"receipt":rp.name,"receipt_sha256":sha(rp),"producer_issues":b["issues"],"native":native_probe(exe,stage,p,lod,sp,actual["triangles"])})
  outputs.append({**actual,"candidate":p.relative_to(out).as_posix(),"attempts":len(row["attempts"]),"producer_issues":b["issues"]})
 if not outputs:
  report.update(status="HOLD",reason="waterfowl no actual valid requested candidate",requested_lods=requested,missing_lods=missing,retry_same_identity=False);return
 reason="Source-conditioned inferred hidden geometry; existing producer/native metrics and visual review separate"
 coverage={} if sorted(r["lod"] for r in rows)==["mobile","pc"] else {"requested_lods":requested,"available_lods":[r["lod"] for r in rows],"missing_lods":missing,"variant_coverage":"single_actual_review_candidate","all_device_compatibility_verified":False,"waterfowl_retry":retry}
 manifest={**coverage,"schema":"sea-ledger-waterfowl-stage-v1","species":sp,"source_sha256":key["reference_sha256"],"profile_sha256":key["profile_sha256"],"native_runner_sha256":key["target_43_sha256"],"actual_extra_dependencies":actual_deps,"producer_input":input_layout,"producer_index":index.name,"producer_index_sha256":sha(index),"rows":rows,"status":"REVIEW_HOLD","reason":reason,"retry_same_identity":False,"visual_approval":False,"native_render_verified":False,"production_activation":False}
 mp=stage/"manifest.json";mp.write_text(json.dumps(manifest,indent=2)+"\n")
 report.update(**coverage,status="REVIEW_HOLD",recipe_family="waterfowl_source",reference_sha256=key["reference_sha256"],reference_views_verified=["side","front","dorsal"],outputs=outputs,stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=sha(mp),reason=reason,retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
