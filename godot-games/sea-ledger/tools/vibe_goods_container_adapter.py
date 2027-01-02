#!/usr/bin/env python3
"""Exact existing closed-container profile adapter; separate from material-only goods.
Only trusted current Godot originals; no live replacement, new game slot or paid AI.
"""
import hashlib,json,re,struct,subprocess
from pathlib import Path
from importlib.metadata import version
import vibe_native_job as native

KIND="goods_container_profile"
GOOD="whale_oil"
GOODS=frozenset((GOOD,))
PROFILE="source_axisymmetric_closed_container_v1"
PRODUCER="tools/goods3d/container_profile.py"
OBSERVATION="tools/goods3d/whale_oil_closed_container_proof.json"
SOURCE="tools/goods3d/references/whale_oil_side_rear_top_reference.png"
RECEIPT=SOURCE+".receipt.json"
RUNTIME="assets/goods3d_glb/whale_oil.glb"
META="assets/goods3d_glb/whale_oil.json"
ALLOWED={"schema","platform","kind","good"}
DEPS={"numpy":"2.3.5","scipy":"1.17.0","Pillow":"13.0.0"}
RUNTIME_SHA="02e9bb479436b7c72919590e77ad38cbf8f96044b9fdafb3de02f63735f09c6f"
SOURCE_SHA="48cf93ee3ac91e9f54da67ab097f805ce99fe88c31b5a15e7a86344fbabb330f"
RECEIPT_SHA="422b48204e749328019736c30d7bc327f61957f78f314ee79173cea4c9ac002b"

def sha(raw):return hashlib.sha256(raw).hexdigest()
def blob(raw):return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
def encode(value):return json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=False).encode()
def tracked(commit,rel):
 p=native.GAME/rel
 if not p.is_file() or p.is_symlink() or not p.resolve().is_relative_to(native.GAME.resolve()):raise ValueError("missing exact Godot source "+rel)
 raw=p.read_bytes()
 want=subprocess.check_output(["git","-C",str(native.ROOT),"rev-parse",commit+":godot-games/sea-ledger/"+rel],text=True,timeout=10).strip()
 if blob(raw)!=want:raise ValueError("changed committed source "+rel)
 return raw

def identity(job,jobpath,commit):
 if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!=KIND or set(job)-ALLOWED or job.get("good") not in GOODS:
  raise ValueError("exact closed container profile only")
 paths=(RUNTIME,META,SOURCE,RECEIPT,OBSERVATION,PRODUCER,"tools/vibe_goods_container_adapter.py",
        "ASSET_SOURCES.md","data/ports.json","data/goods3d.json","scripts/good_icon.gd","assets/goods/whale_oil.png","assets/goods3d_ai/whale_oil.png")
 raw={p:tracked(commit,p) for p in paths};rece=json.loads(raw[RECEIPT]);obs=json.loads(raw[OBSERVATION]);meta=json.loads(raw[META])
 if (sha(raw[RUNTIME]),sha(raw[SOURCE]),sha(raw[RECEIPT]))!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA):
  raise ValueError("unreviewed original or reference revision; preserve live source")
 if (rece.get("schema")!="sea-ledger-original-source-art-v1" or rece.get("target_asset_key")!=GOOD or rece.get("platform")!="godot"
     or rece.get("source_origin")!="generated_original" or rece.get("project_original") is not True
     or rece.get("source_path")!=SOURCE or rece.get("source_sha256")!=SOURCE_SHA or rece.get("source_git_blob")!=blob(raw[SOURCE])
     or rece.get("source_bytes")!=len(raw[SOURCE]) or any(rece.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation"))
     or rece.get("existing_runtime",{}).get("model_path")!=RUNTIME or rece["existing_runtime"].get("model_git_blob")!=blob(raw[RUNTIME])
     or rece["existing_runtime"].get("model_bytes")!=len(raw[RUNTIME]) or rece["existing_runtime"].get("legacy_meta_git_blob")!=blob(raw[META])
     or rece["existing_runtime"].get("archived_input_art_sha256")!=meta.get("art_sha256")
     or rece["existing_runtime"].get("archived_input_matches_conditioning_icon") is not False
     or meta.get("good")!=GOOD or meta.get("model")!="stabilityai/TripoSR (MIT)" or meta.get("tris")!=9999
     or "PROJECT_ORIGINAL_ART" not in meta.get("license_note","")
     or "TripoSR" not in raw["ASSET_SOURCES.md"].decode() or "PROJECT_ORIGINAL_ART" not in raw["ASSET_SOURCES.md"].decode()):
  raise ValueError("exact existing project original and separate generated supplement provenance required")
 parents=rece.get("conditioned_on",[])
 if len(parents)!=2 or {x.get("path") for x in parents}!={"assets/goods/whale_oil.png","assets/goods3d_ai/whale_oil.png"}:
  raise ValueError("exact current Godot conditioning parents required")
 for parent in parents:
  body=raw[parent["path"]]
  if parent.get("sha256")!=sha(body) or parent.get("git_blob")!=blob(body):raise ValueError("conditioning source changed")
 if (obs.get("schema")!="sea-ledger-goods-closed-container-candidate-proof-v1" or obs.get("source_sha256")!=SOURCE_SHA
     or obs.get("source_receipt_sha256")!=RECEIPT_SHA or obs.get("existing_runtime_sha256")!=RUNTIME_SHA
     or obs.get("source_git_blob")!=blob(raw[SOURCE]) or obs.get("source_receipt_git_blob")!=blob(raw[RECEIPT])
     or obs.get("existing_runtime_git_blob")!=blob(raw[RUNTIME])
     or obs.get("candidate_status")!="REVIEW_HOLD" or any(obs.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
  raise ValueError("exact measured container source observation absent")
 rec=json.loads(raw["data/ports.json"])["Goods"].get(GOOD)
 if not isinstance(rec,dict) or rec.get("id")!=GOOD or json.loads(raw["data/goods3d.json"]).get(GOOD)!=GOOD:
  raise ValueError("existing exact direct trade slot missing")
 icon=raw["scripts/good_icon.gd"].decode()
 routes=['return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid',
         'var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)',
         'if ResourceLoader.exists(made):\n\t\treturn made']
 if any(icon.count(x)!=1 for x in routes):raise ValueError("direct existing GoodIcon route changed")
 scope={"good":GOOD,"canonical_record":rec,"runtime_path":"res://"+RUNTIME,"runtime_sha256":RUNTIME_SHA,
        "source_reference_sha256":SOURCE_SHA,"source_receipt_sha256":RECEIPT_SHA,"profile":PROFILE,
        "source_files":{p:{"blob":blob(v),"sha256":sha(v)} for p,v in raw.items()},
        "material_only":False,"direct_route_sha256":sha("\n".join(routes).encode())}
 scope["slot_scope_sha256"]=sha(encode(scope))
 return scope

def validate_profile(candidate,receipt_path,observation_path,variant):
 if variant not in ("pc","mobile"):raise ValueError("unknown container variant")
 receipt_raw=receipt_path if isinstance(receipt_path,bytes) else receipt_path.read_bytes();rec=json.loads(receipt_raw);obs=json.loads(observation_path.read_bytes())
 row=[x for x in rec["outputs"] if x.get("variant")==variant];old=[x for x in obs["outputs"] if x.get("variant")==variant]
 if len(row)!=1 or len(old)!=1:raise ValueError("exact two-LOD container proof required")
 r,o=row[0],old[0]
 if (sha(receipt_raw)!=obs.get("actual_recipe_receipt_sha256") or rec.get("profile")!=PROFILE
     or rec.get("runtime_sha256")!=RUNTIME_SHA or rec.get("source_sha256")!=SOURCE_SHA or rec.get("source_receipt_sha256")!=RECEIPT_SHA
     or rec.get("candidate_status")!="REVIEW_HOLD" or rec.get("source_bounds")!=obs.get("source_bounds")
     or sorted(x.get("variant") for x in rec["outputs"])!=["mobile","pc"]
     or abs(rec["legacy_rear_iou_same_metric"]-obs["legacy_rear_iou"])>1e-10
     or abs(r["rear_iou_same_metric"]-o["rear_iou"])>1e-10 or r["rear_iou_same_metric"]<.95
     or r["rear_iou_same_metric"]<=rec["legacy_rear_iou_same_metric"]+.02
     or any(rec.get(k) is not False or obs.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified"))):
  raise ValueError("exact measured source-baked container proof mismatch")
 actual=native.actual_glb(candidate);top=actual["topology"]
 if (actual["sha256"]!=r["sha256"] or actual["sha256"]!=o["sha256"] or actual["bytes"]!=r["bytes"] or actual["bytes"]!=o["bytes"]
     or actual["triangles"]!=r["triangles"] or actual["triangles"]!=o["triangles"] or actual["joints"]!=0 or actual["clips"]
     or actual["triangles"]>(8000 if variant=="pc" else 3500)
     or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
  raise ValueError("exact closed static container GLB proof mismatch")
 # Local actual official 4.3 import observation is accepted only for exact bytes.
 native_obs=obs.get("native_import",{})
 facts=native_obs.get(variant,{})
 if (native_obs.get("binary_sha256")!="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
     or native_obs.get("pass") is not True or native_obs.get("total")!=3 or facts.get("triangles")!=actual["triangles"]
     or facts.get("normals")!=1 or facts.get("uv")!=1 or facts.get("materials")!=2 or facts.get("textures")!=2 or facts.get("albedo")!=2):
  raise ValueError("exact observed native source-baked import proof mismatch")
 return actual

def run(job,jobpath,out,report,key,timeout):
 commit=report["source_commit"];current=identity(job,jobpath,commit)
 if any(key.get(k)!=v for k,v in current.items()):raise ValueError("scheduled container identity changed")
 if any(version(k)!=v for k,v in DEPS.items()):raise ValueError("exact existing native dependencies required")
 stage=out/"container_profile"
 result=native.call(native.GAME/PRODUCER,["--source",native.GAME/RUNTIME,"--reference",native.GAME/SOURCE,
      "--receipt",native.GAME/RECEIPT,"--out",stage],out,min(timeout,120),report)
 if result:raise ValueError("existing exact source container maker refused input")
 manifest=native.within(stage,"container_receipt.json");variants=[]
 for lod in ("pc","mobile"):
  p=native.within(stage,lod+".glb");a=validate_profile(p,manifest,native.GAME/OBSERVATION,lod)
  variants.append({**a,"lod":lod,"candidate":p.relative_to(out).as_posix(),"geometry_unchanged":False,"source_closed_container_proof":True})
 if identity(job,jobpath,commit)!=current:raise ValueError("source changed during container staging")
 report.update(status="REVIEW_HOLD",recipe_family=KIND,canonical_good=GOOD,profile=PROFILE,runtime_path=current["runtime_path"],
    runtime_sha256=current["runtime_sha256"],source_reference_sha256=SOURCE_SHA,source_receipt_sha256=RECEIPT_SHA,
    slot_scope_sha256=current["slot_scope_sha256"],outputs=variants,stage_manifest=manifest.relative_to(out).as_posix(),
    stage_manifest_sha256=native.digest(manifest),reason="Exact source-backed closed static contour and material improvement; original game slot untouched")
