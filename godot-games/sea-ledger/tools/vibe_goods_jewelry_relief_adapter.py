#!/usr/bin/env python3
"""Exact original jewelry decorative candidate; host recomputes actual geometry.
Legacy fallback gem-medium is preserved, direct GoodIcon resource verified.
Local bytes are historical observation only; host candidate SHA is authoritative
after independent source-fit, aperture, topology and exact native import proof.
"""
import json,subprocess,sys,shutil
from pathlib import Path
from importlib.metadata import version
import vibe_native_job as native
from vibe_goods_container_adapter import tracked,sha,blob,encode
KIND="goods_jewelry_relief_profile"
GOOD="p_jewelry";GOODS=frozenset((GOOD,))
PROFILE="exact_jewelry_open_relief_source_v1"
PRODUCER="tools/goods3d/jewelry_relief_profile.py"
CHECK="tools/goods3d/jewelry_relief_check.py"
PROBE="tools/goods3d/jewelry_relief_import_probe.gd"
ROUTE_PROBE="tools/goods3d/jewelry_direct_route_probe.gd"
OBSERVATION="tools/goods3d/jewelry_relief_source_observation.json"
SOURCE="tools/goods3d/references/p_jewelry_side_rear_top_reference.png"
RECEIPT=SOURCE+".receipt.json"
RUNTIME="assets/goods3d_glb/p_jewelry.glb"
META="assets/goods3d_glb/p_jewelry.json"
ALLOWED={"schema","platform","kind","good"}
DEPS={"numpy":"2.3.5","scipy":"1.17.0","Pillow":"13.0.0"}
RUNTIME_SHA="d590512899bc212a736c3b046361c7b0ba49f681c95eaf3822677e7b81a0287a"
SOURCE_SHA="5187bd7e56865af8b95e44f6f495d27e7832b48d3ffd290bb113742fa147f12a"
RECEIPT_SHA="85f4b819f47c9e403fad4e86842c673654abcfbaf061dd43ed96125ca44f0a65"
ROUTES=('return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid','var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)','if ResourceLoader.exists(made):\n\t\treturn made')
def identity(job,jobpath,commit):
 if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!=KIND or set(job)-ALLOWED or job.get("good") not in GOODS:raise ValueError("only exact existing jewelry")
 paths=(RUNTIME,META,SOURCE,RECEIPT,OBSERVATION,PRODUCER,CHECK,PROBE,ROUTE_PROBE,"tools/vibe_goods_jewelry_relief_adapter.py","tools/vibe_goods_container_adapter.py","tools/goods3d/feather_profile.py","tools/goods3d/feather_depth_check.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","ASSET_SOURCES.md","data/ports.json","data/goods3d.json","scripts/good_icon.gd","assets/goods/p_jewelry.png","assets/goods3d_ai/p_jewelry.png")
 raw={p:tracked(commit,p) for p in paths};r=json.loads(raw[RECEIPT]);o=json.loads(raw[OBSERVATION]);m=json.loads(raw[META])
 if (sha(raw[RUNTIME]),sha(raw[SOURCE]),sha(raw[RECEIPT]))!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA):raise ValueError("exact source revision changed")
 if (r.get("schema")!="sea-ledger-original-source-art-v1" or r.get("target_asset_key")!=GOOD or r.get("platform")!="godot" or r.get("source_origin")!="generated_original" or r.get("project_original") is not True or r.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or r.get("source_path")!=SOURCE or r.get("source_sha256")!=SOURCE_SHA or r.get("source_git_blob")!=blob(raw[SOURCE]) or r.get("source_bytes")!=len(raw[SOURCE])
 or any(r.get(k) is not False for k in ("geometry_produced","source_semantics_verified","visual_approval","production_activation"))
 or r.get("existing_runtime",{}).get("model_path")!=RUNTIME or r["existing_runtime"].get("model_git_blob")!=blob(raw[RUNTIME]) or r["existing_runtime"].get("model_bytes")!=len(raw[RUNTIME])
 or r["existing_runtime"].get("legacy_meta_git_blob")!=blob(raw[META]) or r["existing_runtime"].get("archived_input_art_sha256")!=m.get("art_sha256") or r["existing_runtime"].get("archived_input_matches_conditioning_icon") is not False
 or m.get("good")!=GOOD or m.get("model")!="stabilityai/TripoSR (MIT)" or m.get("tris")!=9999 or "PROJECT_ORIGINAL_ART" not in m.get("license_note","")
 or "TripoSR" not in raw["ASSET_SOURCES.md"].decode() or "PROJECT_ORIGINAL_ART" not in raw["ASSET_SOURCES.md"].decode()):raise ValueError("exact project original and separate generated supplement required")
 parents=r.get("conditioned_on",[])
 if len(parents)!=2 or {p.get("path") for p in parents}!={"assets/goods/p_jewelry.png","assets/goods3d_ai/p_jewelry.png"}:raise ValueError("exact conditioning parents")
 for p in parents:
  if p.get("sha256")!=sha(raw[p["path"]]) or p.get("git_blob")!=blob(raw[p["path"]]):raise ValueError("conditioning source changed")
 if (o.get("schema")!="sea-ledger-jewelry-relief-source-local-observation-v1" or o.get("source_sha256")!=SOURCE_SHA or o.get("runtime_sha256")!=RUNTIME_SHA or o.get("source_receipt_sha256")!=RECEIPT_SHA or o.get("profile")!=PROFILE or any(o.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("exact historical local source observation missing")
 rec=json.loads(raw["data/ports.json"])["Goods"].get(GOOD)
 if not isinstance(rec,dict) or (rec.get("id"),rec.get("name"),rec.get("knowledgeId"))!=(GOOD,"보석 세공품","min_ruby") or json.loads(raw["data/goods3d.json"]).get(GOOD)!="gem-medium":raise ValueError("existing jewelry canonical fallback changed")
 if any(raw["scripts/good_icon.gd"].decode().count(x)!=1 for x in ROUTES):raise ValueError("direct GoodIcon priority changed")
 scope={"good":GOOD,"canonical_record":rec,"runtime_path":"res://"+RUNTIME,"runtime_sha256":RUNTIME_SHA,"source_reference_sha256":SOURCE_SHA,"source_receipt_sha256":RECEIPT_SHA,"profile":PROFILE,"source_files":{p:{"blob":blob(v),"sha256":sha(v)} for p,v in raw.items()},"material_only":False,"legacy_fallback_alias":"gem-medium","direct_route_sha256":sha("\n".join(ROUTES).encode()),"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
 scope["slot_scope_sha256"]=sha(encode(scope));return scope
def validate(stage,row,obs):
 # Current host actual candidate identity and actual source recomputation;
 # never require unrelated platform's Delaunay or PNG encoding byte hash.
 sys.path.insert(0,str(native.GAME/"tools/goods3d"))
 from jewelry_relief_profile import geometry,fit
 from jewelry_relief_check import check
 p=native.within(stage,row["candidate"]);actual=native.actual_glb(p);top=actual["topology"];lod=row["lod"];local=[r for r in obs["rows"] if r["lod"]==lod]
 if len(local)!=1:raise ValueError("exact historical PC/mobile observation")
 loc=local[0]
 if (actual["sha256"]!=row["sha256"] or actual["bytes"]!=row["bytes"] or actual["triangles"]!=row["triangles"] or actual["joints"] or actual["clips"] or not 0<actual["triangles"]<=(12000 if lod=="pc" else 6000) or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):raise ValueError("actual host jewelry topology/budget proof refused")
 raw=p.read_bytes();source=(native.GAME/SOURCE).read_bytes();old=(native.GAME/RUNTIME).read_bytes();P0,_,_=geometry(old);scale=float(P0[:,1].max()-P0[:,1].min())/550
 g=row["source_geometry"]
 if abs(g["scale_m_per_source_pixel"]-scale)>1e-12 or g["part_names"]!=loc["source_geometry"]["part_names"] or g["source_hole_count_ge25px"]!=12:raise ValueError("exact source part/scale proof changed")
 actual_fit=fit(raw,source);old_fit=fit(old,source)
 if abs(actual_fit-row["fit_iou"])>1e-10 or actual_fit<(.831 if lod=="pc" else .808) or actual_fit-old_fit<.20:raise ValueError("actual source fit below proven source quality")
 quality=check(p,native.GAME/SOURCE,native.GAME/RUNTIME,g)
 if (quality["frame_iou"]<(.989 if lod=="pc" else .954) or len(quality["source_holes"])!=12 or quality["source_holes_center_open"]!=12 or quality["source_holes_majority_open"]!=12 or any(not q["center_open"] or q["open_fraction"]<(.85 if lod=="pc" else .87) for q in quality["source_holes"]) or quality["ring_aperture_open_rays"]!=25 or quality["bail_aperture_open_rays"]!=25 or quality["pendant_ring_sampled_overlap_count"]!=0 or max(q["nearest_actual_vertex_gap_m"] for q in quality["connection_nearest_vertex_gaps"])>.0072):
  raise ValueError("actual source apertures or connection proximity below proven quality")
 return p,actual,{"broad_fit":actual_fit,"old_broad_fit":old_fit,"actual_geometry":quality,"local_historical_sha256":loc["sha256"],"local_byte_match":loc["sha256"]==actual["sha256"]}
def native_import(exe,stage,path,actual,lod):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_import_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(native.GAME/PROBE),"--",str(path)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_IMPORT_ERROR","reason":str(e)[:160],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr);rows=[json.loads(x) for x in r.stdout.splitlines() if x.startswith("{")];m=rows[0] if len(rows)==1 else {}
 good=(r.returncode==0 and m.get("pass") is True and m.get("triangles")==actual["triangles"] and m.get("mesh_instances")==26 and m.get("normal_surfaces")==26 and m.get("uv_surfaces")==6 and m.get("materials")==26 and m.get("albedo_surfaces")==6 and not any("ERROR:" in x or "WARNING:" in x for x in r.stderr.splitlines()))
 return {"status":"NATIVE43_STATIC_IMPORT_PASS" if good else "HOLD_NATIVE_IMPORT","artifact":log.name,"sha256":native.digest(log),"metrics":m,"native_render_verified":False}
def direct_route(exe,stage):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE"}
 fixture=stage/"route_fixture";fixture.mkdir()
 for rel in (RUNTIME,"scripts/good_icon.gd","data/goods3d.json"):
  f=fixture/rel;f.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(native.GAME/rel,f)
 (fixture/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated exact jewelry source route"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 log=stage/"native_direct_route.log"
 try:
  r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--editor","--import","--path",str(fixture)],capture_output=True,text=True,timeout=60)
  q=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(fixture),"--script",str(native.GAME/ROUTE_PROBE)],capture_output=True,text=True,timeout=25)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_DIRECT_ROUTE","reason":str(e)[:200]}
 log.write_text(r.stdout+"\n"+r.stderr+"\n"+q.stdout+"\n"+q.stderr);rows=[json.loads(x) for x in q.stdout.splitlines() if x.startswith("{")];m=rows[0] if len(rows)==1 else {}
 good=r.returncode==0 and q.returncode==0 and m=={"actual_direct_model_path":"res://assets/goods3d_glb/p_jewelry.glb","direct_resource_exists":True,"legacy_fallback_mapping":"gem-medium","pass":True}
 return {"status":"NATIVE43_DIRECT_ROUTE_PASS" if good else "HOLD_NATIVE_DIRECT_ROUTE","artifact":log.name,"sha256":native.digest(log),"metrics":m}
def run(job,jobpath,out,report,key,timeout):
 commit=report["source_commit"];current=identity(job,jobpath,commit)
 if any(key.get(k)!=v for k,v in current.items()):raise ValueError("exact jewelry scheduled identity changed")
 if any(version(k)!=v for k,v in DEPS.items()):raise ValueError("exact existing native dependencies")
 stage=out/"jewelry_relief_profile";code=native.call(native.GAME/PRODUCER,["--source",native.GAME/RUNTIME,"--reference",native.GAME/SOURCE,"--receipt",native.GAME/RECEIPT,"--out",stage],out,min(timeout,120),report)
 if code:raise ValueError("exact jewelry maker refused input")
 manifest=native.within(stage,"manifest.json");m=native.read_json(manifest);o=native.read_json(native.GAME/OBSERVATION)
 if m.get("schema")!="sea-ledger-jewelry-relief-source-stage-v1" or m["profile"]!=PROFILE or (m["runtime_sha256"],m["source_sha256"],m["source_receipt_sha256"])!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA) or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")):raise ValueError("actual source stage manifest identity mismatch")
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated exact source jewelry review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 outputs=[];proofs=[];exe=native.turkey_target43()
 for row in m["rows"]:
  p,a,quality=validate(stage,row,o);lod=row["lod"];probe=native_import(exe,stage,p,a,lod);proofs.append({"lod":lod,"candidate_sha256":a["sha256"],"quality":quality,"native":probe})
  outputs.append({**a,"lod":lod,"candidate":p.relative_to(out).as_posix(),"geometry_unchanged":False,"source_jewelry_aperture_proof":True,"native_import_status":probe["status"]})
  if probe.get("artifact"):
   f=native.within(stage,probe["artifact"]);outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"native_static_import_proof"})
 route=direct_route(exe,stage)
 if route.get("artifact"):
  f=native.within(stage,route["artifact"]);outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"native_direct_route_proof"})
 proof=stage/"static_import_receipt.json";proof.write_text(json.dumps({"schema":"sea-ledger-jewelry-relief-static-import-proof-v1","target_43_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":proofs,"direct_route":route,"host_manifest_sha256":native.digest(manifest),"local_historical_manifest_sha256":o["manifest_sha256"],"production_activation":False,"visual_approval":False,"native_render_verified":False},indent=2)+"\n")
 outputs.append({"candidate":proof.relative_to(out).as_posix(),"sha256":native.digest(proof),"artifact_kind":"proof"})
 if identity(job,jobpath,commit)!=current:raise ValueError("source changed during stage")
 report.update(status="REVIEW_HOLD",recipe_family=KIND,canonical_good=GOOD,profile=PROFILE,runtime_path=current["runtime_path"],runtime_sha256=RUNTIME_SHA,source_reference_sha256=SOURCE_SHA,source_receipt_sha256=RECEIPT_SHA,slot_scope_sha256=current["slot_scope_sha256"],legacy_fallback_alias="gem-medium",outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(manifest),static_import_proof=proof.relative_to(out).as_posix(),static_import_proof_sha256=native.digest(proof),reason="Exact source-bound decorative jewelry, independently measured host geometry; current direct source and fallback unchanged; actual target43 import/route and asset-only approval separate",retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
