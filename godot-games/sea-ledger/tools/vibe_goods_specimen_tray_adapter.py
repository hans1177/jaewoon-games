#!/usr/bin/env python3
"""Existing direct specimen_tray trade good, source-specific geometry candidate; no adoption."""
import json,subprocess,sys
from pathlib import Path
from importlib.metadata import version
import vibe_native_job as native
from vibe_goods_container_adapter import tracked,sha,blob,encode
KIND="goods_specimen_tray_profile"
GOODS=frozenset(("nitrate",))
GOOD="nitrate"
PROFILE="exact_visual_pale_specimen_open_tray_v1"
PRODUCER="tools/goods3d/specimen_tray_profile.py"
CHECK="tools/goods3d/specimen_tray_check.py"
PROBE="tools/goods3d/specimen_tray_import_probe.gd"
OBSERVATION="tools/goods3d/specimen_tray_source_observation.json"
SOURCE="tools/goods3d/references/nitrate_side_rear_top_reference.png"
RECEIPT=SOURCE+".receipt.json"
RUNTIME="assets/goods3d_glb/nitrate.glb"
META="assets/goods3d_glb/nitrate.json"
ALLOWED={"schema","platform","kind","good"}
DEPS={"numpy":"2.3.5","scipy":"1.17.0","Pillow":"13.0.0"}
RUNTIME_SHA="bb2f6b86b4b1ee8cb4be48ae6db9d9366640016e783a34232a2a41786d381c4f"
SOURCE_SHA="452c0d1c22cc4752336e73dc3d68fee9cd6bdfbe5037e9c4ef0773f47d61e11e"
RECEIPT_SHA="ece1bbd77460cdc8edb8142cd16b2f8b0f863a298b41b7983410f9462a927094"
def identity(job,jobpath,commit):
 if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!=KIND or set(job)-ALLOWED or job.get("good") not in GOODS:raise ValueError("only exact nitrate")
 paths=(RUNTIME,META,SOURCE,RECEIPT,OBSERVATION,PRODUCER,CHECK,PROBE,"tools/vibe_goods_specimen_tray_adapter.py","tools/vibe_goods_container_adapter.py",
 "tools/goods3d/feather_profile.py","tools/goods3d/feather_depth_check.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","ASSET_SOURCES.md","data/ports.json","data/goods3d.json","scripts/good_icon.gd","assets/goods/nitrate.png","assets/goods3d_ai/nitrate.png")
 raw={p:tracked(commit,p) for p in paths};r=json.loads(raw[RECEIPT]);o=json.loads(raw[OBSERVATION]);m=json.loads(raw[META])
 if (sha(raw[RUNTIME]),sha(raw[SOURCE]),sha(raw[RECEIPT]))!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA):raise ValueError("exact original revision changed")
 if (r.get("schema")!="sea-ledger-original-source-art-v1" or r.get("target_asset_key")!=GOOD or r.get("platform")!="godot" or r.get("source_origin")!="generated_original" or r.get("project_original") is not True
 or r.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or r.get("source_path")!=SOURCE or r.get("source_sha256")!=SOURCE_SHA or r.get("source_git_blob")!=blob(raw[SOURCE]) or r.get("source_bytes")!=len(raw[SOURCE])
 or any(r.get(k) is not False for k in ("geometry_produced","source_semantics_verified","visual_approval","production_activation"))
 or r.get("existing_runtime",{}).get("model_path")!=RUNTIME or r["existing_runtime"].get("model_git_blob")!=blob(raw[RUNTIME]) or r["existing_runtime"].get("model_bytes")!=len(raw[RUNTIME])
 or r["existing_runtime"].get("legacy_meta_git_blob")!=blob(raw[META]) or r["existing_runtime"].get("archived_input_art_sha256")!=m.get("art_sha256") or r["existing_runtime"].get("archived_input_matches_conditioning_icon") is not False
 or m.get("good")!=GOOD or m.get("model")!="stabilityai/TripoSR (MIT)" or m.get("tris")!=9999 or "PROJECT_ORIGINAL_ART" not in m.get("license_note","")
 or "TripoSR" not in raw["ASSET_SOURCES.md"].decode() or "PROJECT_ORIGINAL_ART" not in raw["ASSET_SOURCES.md"].decode()):raise ValueError("exact project original and separate supplement required")
 parents=r.get("conditioned_on",[])
 if len(parents)!=2 or {p.get("path") for p in parents}!={"assets/goods/nitrate.png","assets/goods3d_ai/nitrate.png"}:raise ValueError("exact conditioning parents")
 for p in parents:
  if p.get("sha256")!=sha(raw[p["path"]]) or p.get("git_blob")!=blob(raw[p["path"]]):raise ValueError("conditioning source changed")
 if (o.get("schema")!="sea-ledger-specimen-tray-source-local-observation-v1" or o.get("source_sha256")!=SOURCE_SHA or o.get("runtime_sha256")!=RUNTIME_SHA or o.get("source_receipt_sha256")!=RECEIPT_SHA or o.get("profile")!=PROFILE or any(o.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("exact observed source model proof missing")
 rec=json.loads(raw["data/ports.json"])["Goods"].get(GOOD)
 if not isinstance(rec,dict) or (rec.get("id"),rec.get("name"),rec.get("knowledgeId"))!=(GOOD,"초석","min_saltpeter") or json.loads(raw["data/goods3d.json"]).get(GOOD)!=GOOD:raise ValueError("exact existing direct visual specimen good changed")
 routes=['return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid','var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)','if ResourceLoader.exists(made):\n\t\treturn made']
 if any(raw["scripts/good_icon.gd"].decode().count(x)!=1 for x in routes):raise ValueError("direct existing GoodIcon route changed")
 scope={"good":GOOD,"canonical_record":rec,"runtime_path":"res://"+RUNTIME,"runtime_sha256":RUNTIME_SHA,"source_reference_sha256":SOURCE_SHA,"source_receipt_sha256":RECEIPT_SHA,"profile":PROFILE,"source_files":{p:{"blob":blob(v),"sha256":sha(v)} for p,v in raw.items()},"material_only":False,"direct_route_sha256":sha("\n".join(routes).encode()),"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
 scope["slot_scope_sha256"]=sha(encode(scope));return scope
def validate(stage,row,obs):
 sys.path.insert(0,str(native.GAME/"tools/goods3d"))
 from specimen_tray_check import check
 p=native.within(stage,row["candidate"]);actual=native.actual_glb(p);top=actual["topology"];lod=row["lod"];match=[r for r in obs["rows"] if r["lod"]==lod]
 if len(match)!=1:raise ValueError("exact PC and mobile output")
 e=match[0]
 if actual["sha256"]!=row["sha256"] or actual["sha256"]!=e["sha256"] or actual["bytes"]!=row["bytes"] or actual["bytes"]!=e["bytes"] or actual["triangles"]!=row["triangles"] or actual["triangles"]!=e["triangles"] or actual["joints"]!=0 or actual["clips"] or actual["triangles"]>(9000 if lod=="pc" else 3500) or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) or abs(row["fit_iou"]-e["fit_iou"])>1e-10 or row["fit_iou"]<.89 or row["edge_fit"]!=e["edge_fit"] or row["edge_fit"]["edge_iou"]<.70 or row["edge_fit"]["edge_iou"]<=obs["legacy_edge_fit"]["edge_iou"]+.25 or abs(row["edge_fit"]["depth_height_ratio"]-row["edge_fit"]["source_edge_ratio"])>.02:raise ValueError("exact static specimen_tray candidate refused")
 depth=check(p,row["open_tray"])
 if depth["ornament_overlap_count_gt_1mm"] or depth["open_cavity_ray_count"]!=135 or depth["max_inner_floor_height_error_m"]>.0001 or len(depth["contacts"])!=7 or any(q["floor_contact_vertices"]<3 or q["floor_height_error_m"]>.0001 or not q["floor_footprint_within_inner_extent"] or q["vertices_inside_tray_walls"] for q in depth["contacts"]) or depth!=e["sampled_depth_proof"]:raise ValueError("source support or open cavity geometry proof changed")
 return p,actual,depth
def native_import(exe,stage,path,actual,lod):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_import_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(native.GAME/PROBE),"--",str(path)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_IMPORT_ERROR","reason":str(e)[:160],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr);rows=[json.loads(x) for x in r.stdout.splitlines() if x.startswith("{")];m=rows[0] if len(rows)==1 else {}
 good=(r.returncode==0 and m.get("pass") is True and m.get("triangles")==actual["triangles"] and m.get("mesh_instances")==8 and m.get("normal_surfaces")==8 and m.get("uv_surfaces")==8 and m.get("materials")==8 and m.get("albedo_surfaces")==8 and not any("ERROR:" in x or "WARNING:" in x for x in r.stderr.splitlines()))
 return {"status":"NATIVE43_STATIC_IMPORT_PASS" if good else "HOLD_NATIVE_IMPORT","artifact":log.name,"sha256":native.digest(log),"metrics":m,"native_render_verified":False}
def run(job,jobpath,out,report,key,timeout):
 commit=report["source_commit"];current=identity(job,jobpath,commit)
 if any(key.get(k)!=v for k,v in current.items()):raise ValueError("exact scheduled specimen_tray identity changed")
 if any(version(k)!=v for k,v in DEPS.items()):raise ValueError("exact existing native dependencies")
 stage=out/"specimen_tray_profile";code=native.call(native.GAME/PRODUCER,["--source",native.GAME/RUNTIME,"--reference",native.GAME/SOURCE,"--receipt",native.GAME/RECEIPT,"--out",stage],out,min(timeout,120),report)
 if code:raise ValueError("exact specimen_tray maker refused input")
 manifest=native.within(stage,"manifest.json");m=native.read_json(manifest);o=native.read_json(native.GAME/OBSERVATION)
 if native.digest(manifest)!=o["manifest_sha256"] or m["profile"]!=PROFILE or (m["runtime_sha256"],m["source_sha256"],m["source_receipt_sha256"])!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA) or m["legacy_broad_iou"]!=o["legacy_broad_iou"] or m["legacy_edge_fit"]!=o["legacy_edge_fit"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")):raise ValueError("exact observed repeat manifest mismatch")
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated specimen_tray review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 outputs=[];proofs=[];exe=native.turkey_target43()
 for row in m["rows"]:
  p,a,depth=validate(stage,row,o);lod=row["lod"];probe=native_import(exe,stage,p,a,lod);proofs.append({"lod":lod,"candidate_sha256":a["sha256"],"depth":depth,"native":probe})
  outputs.append({**a,"lod":lod,"candidate":p.relative_to(out).as_posix(),"geometry_unchanged":False,"source_specimen_tray_open_support_proof":True,"native_import_status":probe["status"]})
  if probe.get("artifact"):
   f=native.within(stage,probe["artifact"]);outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"native_static_import_proof"})
 proof=stage/"static_import_receipt.json";proof.write_text(json.dumps({"schema":"sea-ledger-specimen-tray-static-import-proof-v1","target_43_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":proofs,"production_activation":False,"visual_approval":False,"native_render_verified":False},indent=2)+"\n")
 outputs.append({"candidate":proof.relative_to(out).as_posix(),"sha256":native.digest(proof),"artifact_kind":"proof"})
 if identity(job,jobpath,commit)!=current:raise ValueError("source changed during stage")
 report.update(status="REVIEW_HOLD",recipe_family=KIND,canonical_good=GOOD,profile=PROFILE,runtime_path=current["runtime_path"],runtime_sha256=RUNTIME_SHA,source_reference_sha256=SOURCE_SHA,source_receipt_sha256=RECEIPT_SHA,slot_scope_sha256=current["slot_scope_sha256"],outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(manifest),static_import_proof=proof.relative_to(out).as_posix(),static_import_proof_sha256=native.digest(proof),reason="Exact visual-only source open tray and seven generic pale ornamental forms; original slot unchanged, target 4.3 technical import required for downstream asset-only review",retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
