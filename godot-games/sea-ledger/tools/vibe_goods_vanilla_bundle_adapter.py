#!/usr/bin/env python3
"""Existing direct vanilla_bundle trade good, source-specific geometry candidate; no adoption."""
import json,subprocess,sys
from pathlib import Path
from importlib.metadata import version
import vibe_native_job as native
from vibe_goods_container_adapter import tracked,sha,blob,encode
KIND="goods_vanilla_bundle_profile"
GOODS=frozenset(("vanilla",))
GOOD="vanilla"
PROFILE="exact_six_pod_bound_vanilla_source_v1"
PRODUCER="tools/goods3d/vanilla_bundle_profile.py"
CHECK="tools/goods3d/vanilla_bundle_check.py"
PROBE="tools/goods3d/vanilla_bundle_import_probe.gd"
OBSERVATION="tools/goods3d/vanilla_bundle_source_observation.json"
SOURCE="tools/goods3d/references/vanilla_side_rear_top_reference.png"
RECEIPT=SOURCE+".receipt.json"
RUNTIME="assets/goods3d_glb/vanilla.glb"
META="assets/goods3d_glb/vanilla.json"
ALLOWED={"schema","platform","kind","good"}
DEPS={"numpy":"2.3.5","scipy":"1.17.0","Pillow":"13.0.0"}
RUNTIME_SHA="e5fb847dbde781525a17a9d7e7ec6fd32a5c5db38472be460b06f2f4b574d3b8"
SOURCE_SHA="de1c97a401e2ef2cac0954b9d5a0ce5eb18386a6370b37661e36ee83ebbadf57"
RECEIPT_SHA="7bcc7a0163ed0979fbaae834e1bdc62ef8de2b899ba24d339b0e9d884ed52e9e"
def identity(job,jobpath,commit):
 if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!=KIND or set(job)-ALLOWED or job.get("good") not in GOODS:raise ValueError("only exact vanilla")
 paths=(RUNTIME,META,SOURCE,RECEIPT,OBSERVATION,PRODUCER,CHECK,PROBE,"tools/vibe_goods_vanilla_bundle_adapter.py","tools/vibe_goods_container_adapter.py",
 "tools/goods3d/feather_profile.py","tools/goods3d/feather_depth_check.py","tools/birds/compact_galliform_source.py","tools/birds/turkey_native_mesh.py","tools/birds/galliform_turkey.py","tools/fish/fish_gltf.py","ASSET_SOURCES.md","data/ports.json","data/goods3d.json","scripts/good_icon.gd","assets/goods/vanilla.png","assets/goods3d_ai/vanilla.png")
 raw={p:tracked(commit,p) for p in paths};r=json.loads(raw[RECEIPT]);o=json.loads(raw[OBSERVATION]);m=json.loads(raw[META])
 if (sha(raw[RUNTIME]),sha(raw[SOURCE]),sha(raw[RECEIPT]))!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA):raise ValueError("exact original revision changed")
 if (r.get("schema")!="sea-ledger-original-source-art-v1" or r.get("target_asset_key")!=GOOD or r.get("platform")!="godot" or r.get("source_origin")!="generated_original" or r.get("project_original") is not True
 or r.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or r.get("source_path")!=SOURCE or r.get("source_sha256")!=SOURCE_SHA or r.get("source_git_blob")!=blob(raw[SOURCE]) or r.get("source_bytes")!=len(raw[SOURCE])
 or any(r.get(k) is not False for k in ("geometry_produced","source_semantics_verified","visual_approval","production_activation"))
 or r.get("existing_runtime",{}).get("model_path")!=RUNTIME or r["existing_runtime"].get("model_git_blob")!=blob(raw[RUNTIME]) or r["existing_runtime"].get("model_bytes")!=len(raw[RUNTIME])
 or r["existing_runtime"].get("legacy_meta_git_blob")!=blob(raw[META]) or r["existing_runtime"].get("archived_input_art_sha256")!=m.get("art_sha256") or r["existing_runtime"].get("archived_input_matches_conditioning_icon") is not False
 or m.get("good")!=GOOD or m.get("model")!="stabilityai/TripoSR (MIT)" or m.get("tris")!=10000 or "PROJECT_ORIGINAL_ART" not in m.get("license_note","")
 or "TripoSR" not in raw["ASSET_SOURCES.md"].decode() or "PROJECT_ORIGINAL_ART" not in raw["ASSET_SOURCES.md"].decode()):raise ValueError("exact project original and separate supplement required")
 parents=r.get("conditioned_on",[])
 if len(parents)!=2 or {p.get("path") for p in parents}!={"assets/goods/vanilla.png","assets/goods3d_ai/vanilla.png"}:raise ValueError("exact conditioning parents")
 for p in parents:
  if p.get("sha256")!=sha(raw[p["path"]]) or p.get("git_blob")!=blob(raw[p["path"]]):raise ValueError("conditioning source changed")
 if (o.get("schema")!="sea-ledger-vanilla-bundle-source-local-observation-v1" or o.get("source_sha256")!=SOURCE_SHA or o.get("runtime_sha256")!=RUNTIME_SHA or o.get("source_receipt_sha256")!=RECEIPT_SHA or o.get("profile")!=PROFILE or any(o.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):raise ValueError("exact observed source model proof missing")
 rec=json.loads(raw["data/ports.json"])["Goods"].get(GOOD)
 if not isinstance(rec,dict) or (rec.get("id"),rec.get("name"),rec.get("knowledgeId"))!=(GOOD,"바닐라","bot_vanilla") or json.loads(raw["data/goods3d.json"]).get(GOOD)!=GOOD:raise ValueError("exact existing direct vanilla good changed")
 routes=['return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid','var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)','if ResourceLoader.exists(made):\n\t\treturn made']
 if any(raw["scripts/good_icon.gd"].decode().count(x)!=1 for x in routes):raise ValueError("direct existing GoodIcon route changed")
 scope={"good":GOOD,"canonical_record":rec,"runtime_path":"res://"+RUNTIME,"runtime_sha256":RUNTIME_SHA,"source_reference_sha256":SOURCE_SHA,"source_receipt_sha256":RECEIPT_SHA,"profile":PROFILE,"source_files":{p:{"blob":blob(v),"sha256":sha(v)} for p,v in raw.items()},"material_only":False,"direct_route_sha256":sha("\n".join(routes).encode()),"target_43_sha256":native.TURKEY_TARGET43_SHA if native.turkey_target43() else None}
 scope["slot_scope_sha256"]=sha(encode(scope));return scope
def validate(stage,row,obs):
 sys.path.insert(0,str(native.GAME/"tools/goods3d"))
 from vanilla_bundle_check import check
 p=native.within(stage,row["candidate"]);actual=native.actual_glb(p);top=actual["topology"];lod=row["lod"];match=[r for r in obs["rows"] if r["lod"]==lod]
 if len(match)!=1:raise ValueError("exact PC and mobile output")
 e=match[0]
 if actual["sha256"]!=row["sha256"] or actual["sha256"]!=e["sha256"] or actual["bytes"]!=row["bytes"] or actual["bytes"]!=e["bytes"] or actual["triangles"]!=row["triangles"] or actual["triangles"]!=e["triangles"] or actual["joints"]!=0 or actual["clips"] or actual["triangles"]>(9000 if lod=="pc" else 3500) or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) or abs(row["fit_iou"]-e["fit_iou"])>1e-10 or row["fit_iou"]<.80 or row["fit_iou"]<=obs["legacy_broad_iou"]+.15:raise ValueError("exact static vanilla_bundle candidate refused")
 depth=check(p)
 if depth["pod_overlap_count_over_1mm"]!=0 or len(depth["rope_contact"])!=6 or any(q["near_contact_vertices"]<1 or q["minimum_signed_vertex_distance_m"]<-.009 for q in depth["rope_contact"]) or depth!=e["sampled_depth_proof"]:raise ValueError("source pod separation or rope contact proof changed")
 return p,actual,depth
def native_import(exe,stage,path,actual,lod):
 if not exe:return {"status":"HOLD_TARGET43_UNAVAILABLE","native_render_verified":False}
 log=stage/("native_import_"+lod+".log")
 try:r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(native.GAME/PROBE),"--",str(path)],capture_output=True,text=True,timeout=70)
 except subprocess.SubprocessError as e:return {"status":"HOLD_NATIVE_IMPORT_ERROR","reason":str(e)[:160],"native_render_verified":False}
 log.write_text(r.stdout+"\n"+r.stderr);rows=[json.loads(x) for x in r.stdout.splitlines() if x.startswith("{")];m=rows[0] if len(rows)==1 else {}
 good=(r.returncode==0 and m.get("pass") is True and m.get("triangles")==actual["triangles"] and m.get("mesh_instances")==7 and m.get("normal_surfaces")==7 and m.get("uv_surfaces")==7 and m.get("materials")==7 and m.get("albedo_surfaces")==7 and not any("ERROR:" in x or "WARNING:" in x for x in r.stderr.splitlines()))
 return {"status":"NATIVE43_STATIC_IMPORT_PASS" if good else "HOLD_NATIVE_IMPORT","artifact":log.name,"sha256":native.digest(log),"metrics":m,"native_render_verified":False}
def run(job,jobpath,out,report,key,timeout):
 commit=report["source_commit"];current=identity(job,jobpath,commit)
 if any(key.get(k)!=v for k,v in current.items()):raise ValueError("exact scheduled vanilla_bundle identity changed")
 if any(version(k)!=v for k,v in DEPS.items()):raise ValueError("exact existing native dependencies")
 stage=out/"vanilla_bundle_profile";code=native.call(native.GAME/PRODUCER,["--source",native.GAME/RUNTIME,"--reference",native.GAME/SOURCE,"--receipt",native.GAME/RECEIPT,"--out",stage],out,min(timeout,120),report)
 if code:raise ValueError("exact vanilla_bundle maker refused input")
 manifest=native.within(stage,"manifest.json");m=native.read_json(manifest);o=native.read_json(native.GAME/OBSERVATION)
 if native.digest(manifest)!=o["manifest_sha256"] or m["profile"]!=PROFILE or (m["runtime_sha256"],m["source_sha256"],m["source_receipt_sha256"])!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA) or m["legacy_broad_iou"]!=o["legacy_broad_iou"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")):raise ValueError("exact observed repeat manifest mismatch")
 (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated vanilla_bundle review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 outputs=[];proofs=[];exe=native.turkey_target43()
 for row in m["rows"]:
  p,a,depth=validate(stage,row,o);lod=row["lod"];probe=native_import(exe,stage,p,a,lod);proofs.append({"lod":lod,"candidate_sha256":a["sha256"],"depth":depth,"native":probe})
  outputs.append({**a,"lod":lod,"candidate":p.relative_to(out).as_posix(),"geometry_unchanged":False,"source_vanilla_bundle_contact_proof":True,"native_import_status":probe["status"]})
  if probe.get("artifact"):
   f=native.within(stage,probe["artifact"]);outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":native.digest(f),"artifact_kind":"native_static_import_proof"})
 proof=stage/"static_import_receipt.json";proof.write_text(json.dumps({"schema":"sea-ledger-vanilla-bundle-static-import-proof-v1","target_43_sha256":native.TURKEY_TARGET43_SHA if exe else None,"rows":proofs,"production_activation":False,"visual_approval":False,"native_render_verified":False},indent=2)+"\n")
 outputs.append({"candidate":proof.relative_to(out).as_posix(),"sha256":native.digest(proof),"artifact_kind":"proof"})
 if identity(job,jobpath,commit)!=current:raise ValueError("source changed during stage")
 report.update(status="REVIEW_HOLD",recipe_family=KIND,canonical_good=GOOD,profile=PROFILE,runtime_path=current["runtime_path"],runtime_sha256=RUNTIME_SHA,source_reference_sha256=SOURCE_SHA,source_receipt_sha256=RECEIPT_SHA,slot_scope_sha256=current["slot_scope_sha256"],outputs=outputs,stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(manifest),static_import_proof=proof.relative_to(out).as_posix(),static_import_proof_sha256=native.digest(proof),reason="Exact source-backed six-pod bound vanilla geometry; original slot unchanged, target 4.3 technical import required for downstream asset-only review",retry_same_identity=False,visual_approval=False,native_render_verified=False,production_activation=False)
