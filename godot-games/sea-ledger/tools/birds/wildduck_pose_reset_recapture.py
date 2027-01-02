#!/usr/bin/env python3
"""One read-only recapture of the exact registered closed mallard.
The prior hosted capture accidentally carried sparse flight tracks into Idle.
No geometry build, no registry mutation, no visual/gameplay approval.
"""
import hashlib,json,math,os,shutil,subprocess
from pathlib import Path
from types import SimpleNamespace
from birds import wildduck_closed_registration as closed

RECIPE="wildduck_closed_pose_reset_v1"
HELPER="tools/birds/wildduck_pose_reset_recapture.py"
RENDERER="tools/birds/wildduck_pose_reset_render.gd"
SOURCE=closed.SOURCE
MODEL=closed.ASSET
PROOF_SHA="966585a37cae1d097225f2f8fb19fb98d4cf6dd2201ca7a0cd865358e12e77dc"
BUNDLE_SHA="cc21d1ebed0542ccdffe301f6354523f72d5acecc7ec5670bea778a50eefab77"
PROOF=closed.evidence_path(PROOF_SHA)
BUNDLE=closed.bundle_path(BUNDLE_SHA)
PINS={SOURCE:"d30b3964c7915865320c3aff3423130c9582640d",MODEL:"f80d6f3319761a6ee93a9045467d821641a729bf",PROOF:"228848cf94c896cbdcd29cc5eeec7a8227d3594e",BUNDLE:"feefe5b8988114b92ed0f55b163541f6671c09c3"}
DIGESTS={SOURCE:closed.SOURCE_SHA,MODEL:closed.PC,PROOF:PROOF_SHA,BUNDLE:BUNDLE_SHA}
PRIOR_REASONS=["SOURCE_RENDER_SILHOUETTE_MISMATCH_SIDE","SOURCE_RENDER_SILHOUETTE_MISMATCH_FRONT","INDEPENDENT_VISUAL_THRESHOLDS_NOT_CALIBRATED","TRUE_VENTRAL_OR_HIDDEN_SURFACE_UNVERIFIED","MONO_VIEW_MASKS_DO_NOT_PROVE_SEAM_SELF_INTERSECTION_OR_GROUND_CONTACT"]
FOLDER="wildduck_closed_pose_reset"
def committed(v,rel):
 p=v.GAME/rel
 if p.is_symlink() or not p.is_file():raise ValueError("exact recapture input missing")
 blob=v.lane.git("hash-object","--no-filters",str(p))
 if blob!=v.lane.git("rev-parse","HEAD:"+p.relative_to(v.lane.ROOT).as_posix()) or (rel in PINS and blob!=PINS[rel]) or (rel in DIGESTS and v.sha(p)!=DIGESTS[rel]):raise ValueError("exact recapture input changed")
 return p
def key(v):
 recipe={p:v.sha(committed(v,p)) for p in (HELPER,RENDERER)}
 identity={"recipe":RECIPE,"code":recipe,"source_sha256":closed.SOURCE_SHA,"candidate_sha256":closed.PC,"registration_proof_sha256":PROOF_SHA,"failed_visual_bundle_sha256":BUNDLE_SHA,"engine_sha256":v.lane.TARGET43}
 return hashlib.sha256(json.dumps(identity,sort_keys=True,separators=(",",":")).encode()).hexdigest()
def job(v):
 k=key(v)
 return {"row":{"species":closed.SPECIES,"key":k,"source_sha256":closed.SOURCE_SHA},"recipe_family":RECIPE,"visual_key":k,"visual_name":"vibe-native-visual-"+k+".json","folder":FOLDER,"candidate_sha256":closed.PC,"registration_proof_sha256":PROOF_SHA,"failed_visual_bundle_sha256":BUNDLE_SHA,"source_panels":closed.PANELS}
def baseline(v):
 registry=v.native.read_json(committed(v,closed.REGISTRY))
 if registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or registry.get("models",{}).get(closed.ID)!=closed.OLD_ROW or registry.get("review_revisions",{}).get(closed.ID)!=closed.revision_row(PROOF_SHA,BUNDLE_SHA):raise ValueError("exact registered mallard revision changed")
 for rel in (SOURCE,MODEL,PROOF,BUNDLE):committed(v,rel)
 proof=v.native.read_json(v.GAME/PROOF);d=proof.get("decision",{});r=proof.get("runtime_proof",{});old=d.get("actual_visual",{})
 if proof.get("schema")!="sea-ledger-native-knowledge-registration-v1" or proof.get("production_activation") is not False or d.get("candidate_sha256")!=closed.PC or d.get("source_sha256")!=closed.SOURCE_SHA or d.get("visual_bundle_sha256")!=BUNDLE_SHA or old.get("repair_reasons")!=PRIOR_REASONS or old.get("native_render_verified") is not True or old.get("native_renderer_capture") is not True or old.get("visual_approval") is not False or old.get("production_activation") is not False or r.get("candidate_sha256")!=closed.PC or r.get("engine_sha256")!=v.lane.TARGET43 or r.get("actual_godot_load") is not True or r.get("asset_review_inactive") is not True:raise ValueError("prior actual mallard proof changed")
 topo=d["variants"]["pc"]["geometry"]["topology"]
 if any(topo[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("registered mallard topology proof changed")
 return topo
def validate_job(v,j):
 return j==job(v)
def valid(v,j,d):
 if not validate_job(v,j) or any(d.get(k)!=value for k,value in {"schema":v.SCHEMA,"visual_key":j["visual_key"],"recipe_family":RECIPE,"species":closed.SPECIES,"source_sha256":closed.SOURCE_SHA,"candidate_sha256":closed.PC,"registration_proof_sha256":PROOF_SHA,"failed_visual_bundle_sha256":BUNDLE_SHA,"status":"RENDER_DIAGNOSTICS_HOLD","pose_reset_each_capture":True,"native_renderer_capture":True,"native_render_verified":True,"visual_approval":False,"production_activation":False}.items()):return False
 if d.get("rest_topology")!=baseline(v):return False
 reasons=d.get("repair_reasons")
 if not isinstance(reasons,list) or not set(PRIOR_REASONS[2:])<=set(reasons):return False
 rows=d.get("artifacts",[])
 if not isinstance(rows,list) or len(rows)!=len(closed.FILES) or {x.get("source_artifact") for x in rows}!=set(closed.FILES):return False
 names=set();total=0
 for f in rows:
  m=v.lane.BLOB.fullmatch(f.get("name",""))
  if not m or m.group(1)!=f.get("sha256") or f["name"] in names or not 0<f.get("bytes",0)<=v.lane.MAX_BLOB:return False
  names.add(f["name"]);total+=f["bytes"]
 return total<=v.MAX_VISUAL_BYTES
def prepare(v,out,repo,assets,jobs,decisions):
 registry=v.native.read_json(committed(v,closed.REGISTRY))
 if not registry.get("review_revisions",{}).get(closed.ID):return False
 try:
  baseline(v);j=job(v)
  if j["visual_name"] in assets:
   d=v.remote_json(repo,assets[j["visual_name"]],out/j["visual_name"])
   if not valid(v,j,d) or any(not v.lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]):raise ValueError("exact recapture immutable result changed")
   decisions.append({"species":closed.SPECIES,"status":"SKIP_PERSISTED_EXACT_POSE_RESET_RECAPTURE"});return True
  fd=out/FOLDER;fd.mkdir()
  shutil.copyfile(v.GAME/MODEL,fd/"candidate.glb");shutil.copyfile(v.GAME/SOURCE,fd/"source.png")
  jobs.append(j);decisions.append({"species":closed.SPECIES,"status":"PENDING_EXACT_REGISTERED_POSE_RESET_RECAPTURE"})
 except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):decisions.append({"species":closed.SPECIES,"status":"HOLD_EXACT_POSE_RESET_INTAKE"})
 return True
def render(v,j,root,out,exe):
 from PIL import Image
 if not validate_job(v,j):raise ValueError("exact recapture job changed")
 topo=baseline(v);fd=root/FOLDER;model=fd/"candidate.glb";source=fd/"source.png"
 if v.sha(model)!=closed.PC or v.sha(source)!=closed.SOURCE_SHA or v.sha(Path(exe))!=v.lane.TARGET43:raise ValueError("exact recapture model/source/engine changed")
 work=fd/"render";work.mkdir()
 (work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Exact mallard pose reset recapture"\n[display]\nwindow/size/viewport_width=512\nwindow/size/viewport_height=512\nwindow/vsync/vsync_mode=0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 shutil.copyfile(committed(v,RENDERER),work/"capture.gd");xvfb=shutil.which("xvfb-run")
 if not xvfb:raise ValueError("existing hosted Xvfb unavailable")
 env={k:val for k,val in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")};env["LIBGL_ALWAYS_SOFTWARE"]="1"
 args=[xvfb,"-a","-s","-screen 0 1024x768x24",str(exe),"--path",str(work),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","512x512","--script","res://capture.gd","--",str(model),str(work),closed.SPECIES]
 r=subprocess.run(args,capture_output=True,text=True,timeout=90,env=env);(work/"capture.log").write_text(r.stdout+"\n"+r.stderr)
 if r.returncode:raise ValueError("exact pose-reset visible renderer failed")
 items={k:(work/k).read_bytes() for k in closed.FILES}
 cap=json.loads(items["capture.json"]);rows=cap["rows"]
 if cap.get("pose_reset_each_capture") is not True or any(x.get("pose_reset_before_capture") is not True or x.get("bones")!=39 or not math.isfinite(float(x["wing_span_m"])) for x in rows):raise ValueError("actual per-view reset evidence missing")
 idle=[float(x["wing_span_m"]) for x in rows if x["clip"]=="Idle"]
 if len(idle)!=3 or max(idle)-min(idle)>1e-6 or abs(idle[0]-.181556597352028)>1e-5:raise ValueError("fresh folded Idle pose differs")
 if abs(float(rows[2]["wing_span_m"])-.950021892786026)>1e-5:raise ValueError("fresh glide span differs")
 m=closed.compare_capture(SimpleNamespace(visual=v),Image.open(source).convert("RGB"),items)
 artifacts=[]
 for k in closed.FILES:
  p=work/k
  kind="native_mask" if k.endswith("_mask.png") else ("native_color_frame" if k.endswith(".png") else ("native_renderer_log" if k.endswith(".log") else "native_renderer_receipt"))
  artifacts.append(v.lane.collect_blob(out,p,v.sha(p),kind,k))
 doc={"schema":v.SCHEMA,"visual_key":j["visual_key"],"recipe_family":RECIPE,"species":closed.SPECIES,"source_sha256":closed.SOURCE_SHA,"candidate_sha256":closed.PC,"registration_proof_sha256":PROOF_SHA,"failed_visual_bundle_sha256":BUNDLE_SHA,"status":"RENDER_DIAGNOSTICS_HOLD","pose_reset_each_capture":True,"posed_wing_spans_m":{x["name"]:x["wing_span_m"] for x in rows},"native_renderer_capture":True,"native_render_verified":True,"source_projection_diagnostics":m["source_projection_diagnostics"],"rest_topology":topo,"repair_reasons":m["repair_reasons"],"visual_approval":False,"production_activation":False,"artifacts":artifacts}
 if not valid(v,j,doc):raise ValueError("exact recapture terminal refused")
 v.lane.dump(out/j["visual_name"],doc)
 return {"species":closed.SPECIES,"status":doc["status"],"repair_reasons":doc["repair_reasons"],"source_projection_diagnostics":doc["source_projection_diagnostics"],"visual_key":doc["visual_key"]}
