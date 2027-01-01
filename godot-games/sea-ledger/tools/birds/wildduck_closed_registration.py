#!/usr/bin/env python3
"""One exact source-backed closed mallard review revision through existing native registration.
No live route, no canonical-row replacement; actual rendered frame bundle retained."""
import hashlib,json,math,os,re,shutil,subprocess,sys,zipfile,tempfile
from pathlib import Path
from birds import raptor_review_revision as util
SPECIES="wildduck";ID="zoo_wildduck";REVISION="wildduck_closed_v1"
ROUTE="asset_only_wildduck_closed_revision"
ASSET_NAME="zoo_wildduck_review_closed_v1";ASSET="assets/vibe_review/"+ASSET_NAME+".glb"
REGISTRY="data/native_knowledge_models.json"
SOURCE="tools/birds/references/wildduck_reference.png"
RECEIPT="tools/birds/references/wildduck_reference.receipt.json"
MAKER="tools/birds/wildduck_closed_revision_source.py"
PROFILE="tools/birds/wildduck_closed_revision_profile.json"
HELPER="tools/birds/wildduck_closed_registration.py"
PROBE="tools/birds/compact_galliform_motion_probe.gd"
RENDER="tools/vibe_native_render.gd"
SOURCE_SHA="49959b1b8e0401770e2bb0f19b1becae59e10c3f505939044397e5cd15e4b636"
OLD_MODEL="a5486e649a0cb98742e346297b3e3236419c612e3a3de88d54d6e4579ef331cc"
OLD_PROOF="7000df2a697fe90b01b87309932ffd1e0480f78eb9b90985034c1c7618157ebf"
OLD_VISUAL="4805368b3e1884d67978964b46fb244eebb229f6c0339a45c4559361eb994e3c"
OLD_VISUAL_NAME="vibe-native-visual-5470772b3c22486de556234d07a4672b707fe1262cf2045049599f4974eb5d2c.json"
OLD_ASSET="assets/vibe_review/"+ID+"_review.glb"
OLD_EVIDENCE="tools/registration_evidence/"+ID+"_"+OLD_PROOF+".json"
MAKER_BLOB="f6f8728af122d17ebbc32d8e8f00bc3fb7568469"
PROFILE_BLOB="c0c362c3a1d15136b6a85ff5fd06b3fcf995a490"
PC="c1af733d12141ce6067baef296514c333f89c3667ed3bacdbfac8e179e3f24f8"
MOBILE="296e5c84dd6f50d5ddabadb51dbe50862290ca3bf9d0fd322f3fb4df87d75853"
TARGET43="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
# Immutable previously produced source-bound candidates. This route does not
# claim that the hosted generator reproduced the local byte digest; #564 proved
# that it did not. Existing native importer, motion and renderer independently
# verify the exact retained bytes without another geometry build.
RETAINED={
 "pc": {
  "model": "tools/birds/evidence/wildduck_closed_v1_pc_c1af733d12141ce6067baef296514c333f89c3667ed3bacdbfac8e179e3f24f8.glb",
  "receipt": "tools/birds/evidence/wildduck_closed_v1_pc_c1af733d12141ce6067baef296514c333f89c3667ed3bacdbfac8e179e3f24f8.receipt.json",
  "model_blob": "f80d6f3319761a6ee93a9045467d821641a729bf",
  "receipt_blob": "455e417631b5e974194386f8d58814ff843fc589",
  "model_sha256": "c1af733d12141ce6067baef296514c333f89c3667ed3bacdbfac8e179e3f24f8",
  "receipt_sha256": "af4e18f77ffd20cb5dbc0e7fc7115b2b8e2492c35346afe49de406b4dc553dcb",
  "bytes": 1889680,
  "file": "wildduck.glb"
 },
 "mobile": {
  "model": "tools/birds/evidence/wildduck_closed_v1_mobile_296e5c84dd6f50d5ddabadb51dbe50862290ca3bf9d0fd322f3fb4df87d75853.glb",
  "receipt": "tools/birds/evidence/wildduck_closed_v1_mobile_296e5c84dd6f50d5ddabadb51dbe50862290ca3bf9d0fd322f3fb4df87d75853.receipt.json",
  "model_blob": "7f84a64df0176fb4d889af4bd57dfb88782fc375",
  "receipt_blob": "1ac76d143bf3043dd12499d875709faa38defc1a",
  "model_sha256": "296e5c84dd6f50d5ddabadb51dbe50862290ca3bf9d0fd322f3fb4df87d75853",
  "receipt_sha256": "2af750f2675d40ee675931e7621e9ae574cb9165a8bc66aa1d6f01b41352f9f5",
  "bytes": 883768,
  "file": "wildduck_mobile.glb"
 }
}
PROFILE_SHA="af7e9ec0e6d7db0ec4d76407be86befd6c44ed7fbd357a1a182450b6023c4c1f"
CLIPS={"Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"}
PANELS={"side":[30,170,832,829],"front":[1047,22,1283,462],"dorsal":[785,485,1521,999]}
VIEWS=["side","front","dorsal","iso","motion","motion_phase_b"]
FILES=[x+".png" for x in VIEWS]+[x+"_mask.png" for x in ("side","front","dorsal")]+["capture.json","capture.log"]
PINNED={SOURCE:"d30b3964c7915865320c3aff3423130c9582640d",RECEIPT:"9f0cbdb1bec785e8834e72c9df48d049330ebf73",MAKER:MAKER_BLOB,PROFILE:PROFILE_BLOB,OLD_ASSET:"1b2666858542fb1433ad0811aa5c675a69dbb16c",OLD_EVIDENCE:"d5235c73b71fc2c501b1836c744360451605795f",
 "tools/birds/eider_family_source.py":"7bd4736ef8070b8620503e636566fa91ac758008","tools/birds/seabird_family_source.py":"8392c34ad4cf57a5e8c9623089668b5b01f01e40","tools/birds/raptor_family_source.py":"7b50c6b92272f7f1e45e6772505b541be02d1ee3","tools/birds/compact_galliform_source.py":"e835a84f34b4ee43154f4fa7529b8c15e5e29fcc","tools/birds/turkey_native_mesh.py":"08d1bf52c8468934a14b653b0e4b1a1f6f07bfbb","tools/birds/galliform_turkey.py":"a14644a3a503358718b5537e14daa03a59991f52","tools/fish/fish_gltf.py":"5c9aec1bdd067caa26ba5f81bf699e0bcb29baf3",PROBE:"7bc0f9eb4a0eb4d88f43d60556b6334afdfc1a73",RENDER:"7e79175c3c82b2873930a880c2e404dadb186024"}
OLD_ROW={"asset":ID+"_review","candidate_sha256":OLD_MODEL,"canonical_bird_slot":{"card_id":None,"life_species":SPECIES},"production_activation":False,"registration_proof_sha256":OLD_PROOF,"route":"asset_only","source_sha256":SOURCE_SHA,"status":"ASSET_REGISTERED_REVIEW_HOLD","visual_approval":False}
for _retained in RETAINED.values():
 PINNED[_retained["model"]]=_retained["model_blob"];PINNED[_retained["receipt"]]=_retained["receipt_blob"]
def sha(raw):return hashlib.sha256(raw).hexdigest()
def evidence_path(ph):return "tools/registration_evidence/"+ID+"_revision_"+ph+".json"
def bundle_path(h):return "tools/registration_evidence/"+ID+"_visual_"+h+".zip"
def revision_row(proof,bundle):
 return {"revision":REVISION,"asset":ASSET_NAME,"route":ROUTE,"status":"REVIEW_REVISION_REGISTERED_HOLD","source_sha256":SOURCE_SHA,"maker_git_blob":MAKER_BLOB,"candidate_sha256":PC,"registration_proof_sha256":proof,"prior_candidate_sha256":OLD_MODEL,"prior_registration_proof_sha256":OLD_PROOF,"visual_bundle_sha256":bundle,"visual_approval":False,"production_activation":False}
def baseline(root,game,commit):
 for rel,expected in PINNED.items():
  if util.blob(root,commit,rel)!=expected:raise ValueError("exact mallard recipe/source changed:"+rel)
  if rel not in (OLD_ASSET,) and ((game/rel).is_symlink() or not (game/rel).is_file() or (game/rel).read_bytes()!=util.obj(root,commit,rel)):raise ValueError("exact checkout input changed:"+rel)
 registry_raw=util.obj(root,commit,REGISTRY)
 if (game/REGISTRY).read_bytes()!=registry_raw:raise ValueError("registry bytes changed")
 registry=json.loads(registry_raw)
 if registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or registry.get("models",{}).get(ID)!=OLD_ROW:raise ValueError("exact old mallard review changed")
 if sha(util.obj(root,commit,OLD_ASSET))!=OLD_MODEL or sha(util.obj(root,commit,SOURCE))!=SOURCE_SHA:raise ValueError("exact old model or source bytes changed")
 raw=util.obj(root,commit,OLD_EVIDENCE);proof=json.loads(raw);d=proof.get("decision",{});r=proof.get("runtime_proof",{})
 if sha(raw)!=OLD_PROOF or d.get("id")!=ID or d.get("candidate_sha256")!=OLD_MODEL or d.get("source_sha256")!=SOURCE_SHA or d.get("metrics",{}).get("topology",{}).get("welded_boundary_edges")!=1032 or r.get("engine_sha256")!=TARGET43 or r.get("actual_godot_load") is not True or r.get("asset_review_inactive") is not True or proof.get("production_activation") is not False:raise ValueError("old exact registered proof mismatch")
 prior=registry.get("review_revisions",{}).get(ID)
 if prior is not None:
  ph=prior.get("registration_proof_sha256","");bh=prior.get("visual_bundle_sha256","")
  if not util.is_hex(ph) or not util.is_hex(bh) or prior!=revision_row(ph,bh) or sha(util.obj(root,commit,ASSET))!=PC or sha(util.obj(root,commit,bundle_path(bh)))!=bh or sha(util.obj(root,commit,evidence_path(ph)))!=ph:raise ValueError("existing mallard revision identity changed")
  return registry,True
 if util.exists(root,commit,ASSET):raise ValueError("unregistered revision path occupied")
 return registry,False
def readiness(root,game,commit):
 try:return not baseline(root,game,commit)[1]
 except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):return False
def old_visual(raw):
 d=json.loads(raw)
 if sha(raw)!=OLD_VISUAL or d.get("species")!=SPECIES or d.get("candidate_sha256")!=OLD_MODEL or d.get("source_sha256")!=SOURCE_SHA or d.get("status")!="RENDER_DIAGNOSTICS_HOLD" or d.get("native_renderer_capture") is not True or d.get("native_render_verified") is not True or d.get("visual_approval") is not False or d.get("production_activation") is not False or d.get("rest_topology",{}).get("welded_boundary_edges")!=1032 or not {"SOURCE_RENDER_SILHOUETTE_MISMATCH_SIDE","SOURCE_RENDER_SILHOUETTE_MISMATCH_DORSAL","REST_TOPOLOGY_REPAIR_REQUIRED"}<=set(d.get("repair_reasons",[])):raise ValueError("prior actual failed visual evidence changed")
 return d
def prepare(reg,commit,out,repo):
 if not readiness(reg.ROOT,reg.GAME,commit):return None
 try:
  assets=reg.lane.release_inventory(repo);item=assets[OLD_VISUAL_NAME];path=out/"wildduck_prior_visual.json"
  reg.visual.remote_json(repo,item,path);old_visual(path.read_bytes())
  return {"species":SPECIES,"route":ROUTE,"revision":REVISION,"prior_candidate_sha256":OLD_MODEL,"prior_visual_receipt_sha256":OLD_VISUAL}
 except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):return None
def scope(reg,commit):
 paths=[*PINNED,REGISTRY,HELPER,"tools/birds/raptor_review_revision.py","tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd","tools/vibe_native_visual_lane.py","tools/vibe_native_source_lane.py","tools/fish/vibe_asset_only_registration.py","scripts/model_view.gd","scripts/fishing_view.gd","scripts/asset_review.gd","data/knowledge.json","assets/animals/zoo_herring_original.glb","export_presets.cfg"]
 return {p:util.blob(reg.ROOT,commit,p) for p in paths}
def retained_input(game,lod):
 # baseline() pins Git blobs and exact checkout bytes before this is called.
 # Also bind receipt semantic lineage and the original local hash independently.
 d=RETAINED[lod];model=game/d["model"];receipt=game/d["receipt"]
 if model.is_symlink() or receipt.is_symlink() or not model.is_file() or not receipt.is_file():raise ValueError("exact retained mallard input missing")
 if model.stat().st_size!=d["bytes"] or sha(model.read_bytes())!=d["model_sha256"] or sha(receipt.read_bytes())!=d["receipt_sha256"]:raise ValueError("exact retained mallard input bytes changed")
 r=json.loads(receipt.read_bytes())
 expected={"schema":"sea-ledger-wildduck-closed-revision-candidate-v1","species":SPECIES,"source_sha256":SOURCE_SHA,"profile_sha256":PROFILE_SHA,"prior_candidate_sha256":OLD_MODEL,"prior_registration_proof_sha256":OLD_PROOF,"prior_visual_receipt_sha256":OLD_VISUAL,"lod":lod,"file":d["file"],"sha256":d["model_sha256"],"bytes":d["bytes"],"triangles":{"pc":13536,"mobile":4416}[lod],"joints":39,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
 if any(r.get(k)!=v for k,v in expected.items()) or set(r.get("clips",[]))!=CLIPS or r.get("webbed_digits")!=3:raise ValueError("exact retained mallard producer receipt changed")
 return model,r,{"kind":"retained_exact_local_source_production","producer_git_blob":MAKER_BLOB,"profile_git_blob":PROFILE_BLOB,"model_git_blob":d["model_blob"],"model_sha256":d["model_sha256"],"receipt_git_blob":d["receipt_blob"],"receipt_sha256":d["receipt_sha256"],"hosted_generator_reproduced":False}
def check_geometry(reg,model,lod):
 from fish import vibe_asset_only_registration as assets
 got=assets.geometry(reg,model);top=got["topology"]
 if got["joints"]!=39 or set(got["clips"])!=CLIPS or got["triangles"]!={"pc":13536,"mobile":4416}[lod] or any(top[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):raise ValueError("exact closed mallard geometry refused")
 return got
def compare_capture(reg,source,items):
 from PIL import Image
 import numpy as np,io
 cap=json.loads(items["capture.json"]);rows=cap.get("rows",[])
 rawlog=items["capture.log"].decode("utf-8");lines=rawlog.splitlines()
 if any(("ERROR:" in l or "WARNING:" in l) and not (l=="WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver." and i+1<len(lines) and lines[i+1].strip()=="at: set_use_vsync (platform/linuxbsd/x11/gl_manager_x11.cpp:360)") for i,l in enumerate(lines)):raise ValueError("actual renderer log refused")
 json_rows=[json.loads(l) for l in lines if l.startswith("{")]
 if json_rows!=[cap]:raise ValueError("actual capture/log receipt mismatch")
 if cap.get("schema")!="sea-ledger-native-render-v1" or cap.get("engine")!="4.3-stable (official)" or cap.get("engine_hash")!="77dcf97d82cbfe4e4615475fa52ca03da645dbd8" or cap.get("display")=="headless" or not cap.get("adapter") or cap.get("production_activation") is not False or cap.get("visual_approval") is not False or [r.get("name") for r in rows]!=VIEWS:raise ValueError("actual visible native renderer identity refused")
 if rows[0].get("direction")!=[1,0,0] or rows[0].get("up")!=[0,1,0] or rows[2].get("direction")!=[0,1,0] or rows[2].get("up")!=[0,0,1]:raise ValueError("source-facing camera convention changed")
 a,b=rows[-2:]
 if a.get("clip")!="Fly_Flap" or b.get("clip")!="Fly_Flap" or a.get("phase")!=.35 or b.get("phase")!=.85 or a.get("camera_size")!=b.get("camera_size") or sha(items["motion.png"])==sha(items["motion_phase_b.png"]):raise ValueError("actual distinct flight frame evidence missing")
 metrics={};reasons=[]
 for name in VIEWS:
  im=Image.open(io.BytesIO(items[name+".png"])).convert("RGB")
  if im.size!=(512,512) or np.asarray(im).std()<3:raise ValueError("actual rendered frame empty")
  if name not in PANELS:continue
  m=np.asarray(Image.open(io.BytesIO(items[name+"_mask.png"])).convert("RGB"));mask=m.min(axis=2)>200
  if m.shape!=(512,512,3) or not 500<mask.sum()<512*512*.85:raise ValueError("invalid actual native mask")
  metrics[name]=reg.visual.compare(source,mask,PANELS[name])
  if mask[:2].any() or mask[-2:].any() or mask[:,:2].any() or mask[:,-2:].any():reasons.append("RENDER_CLIPPED_"+name.upper())
  if metrics[name]["iou"]<.65:reasons.append("SOURCE_RENDER_SILHOUETTE_MISMATCH_"+name.upper())
  if metrics[name]["render_major_components"]!=1:reasons.append("RENDER_FRAGMENTED_OUTLINE_"+name.upper())
 return {"native_renderer_capture":True,"native_render_verified":True,"source_projection_diagnostics":metrics,"repair_reasons":reasons+["INDEPENDENT_VISUAL_THRESHOLDS_NOT_CALIBRATED","TRUE_VENTRAL_OR_HIDDEN_SURFACE_UNVERIFIED","MONO_VIEW_MASKS_DO_NOT_PROVE_SEAM_SELF_INTERSECTION_OR_GROUND_CONTACT"],"capture_receipt_sha256":sha(items["capture.json"]),"artifacts":{k:sha(v) for k,v in items.items()},"visual_approval":False,"production_activation":False}
def render(reg,engine,out,model,source):
 from PIL import Image
 out.mkdir();(out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Exact mallard closed revision visual"\n[display]\nwindow/size/viewport_width=512\nwindow/size/viewport_height=512\nwindow/vsync/vsync_mode=0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 shutil.copyfile(reg.GAME/RENDER,out/"capture.gd")
 xvfb=shutil.which("xvfb-run")
 if not xvfb:raise ValueError("existing hosted Xvfb unavailable")
 env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")};env["LIBGL_ALWAYS_SOFTWARE"]="1"
 args=[xvfb,"-a","-s","-screen 0 1024x768x24",str(engine),"--path",str(out),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","512x512","--script","res://capture.gd","--",str(model),str(out),SPECIES]
 r=subprocess.run(args,capture_output=True,text=True,timeout=90,env=env);raw=r.stdout+"\n"+r.stderr;(out/"capture.log").write_text(raw)
 lines=raw.splitlines()
 if r.returncode or any(("ERROR:" in l or "WARNING:" in l) and not (l=="WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver." and i+1<len(lines) and lines[i+1].strip()=="at: set_use_vsync (platform/linuxbsd/x11/gl_manager_x11.cpp:360)") for i,l in enumerate(lines)):raise ValueError("exact native rendering refused")
 items={k:(out/k).read_bytes() for k in FILES};metrics=compare_capture(reg,Image.open(source).convert("RGB"),items)
 return items,metrics
def stage(reg,j,plan_path,out,commit,registry):
 from fish import vibe_asset_only_registration as assets
 before,done=baseline(reg.ROOT,reg.GAME,commit)
 if done or before!=registry or j!={"species":SPECIES,"route":ROUTE,"revision":REVISION,"prior_candidate_sha256":OLD_MODEL,"prior_visual_receipt_sha256":OLD_VISUAL}:raise ValueError("exact request changed")
 priorraw=(plan_path.parent/"wildduck_prior_visual.json").read_bytes();old_visual(priorraw)
 engine=reg.native.turkey_target43()
 if not engine or sha(Path(engine).read_bytes())!=TARGET43:raise ValueError("official target4.3 unavailable")
 variants={};work=out/"producer";work.mkdir();(work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Mallard motion proof"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 for lod,want in (("pc",PC),("mobile",MOBILE)):
  archived,r,retained=retained_input(reg.GAME,lod)
  folder=work/lod;folder.mkdir();model=folder/r["file"];shutil.copyfile(archived,model)
  if reg.sha(model)!=want:raise ValueError("exact retained mallard input bytes changed")
  geo=check_geometry(reg,model,lod)
  motion=util.cleanup_native_check(engine,work,model,lod,util.obj(reg.ROOT,commit,PROBE))
  log=(work/motion["artifact"]).read_text(encoding="utf-8")
  variants[lod]={"sha256":want,"receipt":r,"retained_input":retained,"motion_log":log,"motion":motion,"geometry":geo}
 candidate=work/"pc"/variants["pc"]["receipt"]["file"]
 items,visual=render(reg,engine,out/"native_render",candidate,reg.GAME/SOURCE)
 # The independent diagnostics remain HOLD even if all silhouettes pass.
 # Current activation remains explicitly false. Preserve actual images, masks,
 # exact source, mobile proof and logs; no repeat generation during materialize.
 test=json.loads(json.dumps(registry));test["models"][ID]={**OLD_ROW,"candidate_sha256":PC,"registration_proof_sha256":"0"*64}
 runtime=reg.runtime_probe(candidate,ID,test,out/"runtime_fixture",commit,asset_only=True)
 if not assets.proof_ok(reg,runtime,ID,PC):raise ValueError("actual inactive candidate load refused")
 dest=out/"candidate_stage";dest.mkdir();bundle=dest/"visual_evidence.zip"
 with zipfile.ZipFile(bundle,"w",compression=zipfile.ZIP_DEFLATED) as z:
  for k,v in items.items():z.writestr(k,v)
  z.writestr("prior_visual.json",priorraw)
  z.writestr("mobile.glb",(work/"mobile"/variants["mobile"]["receipt"]["file"]).read_bytes())
 bh=reg.sha(bundle)
 decision={**revision_row("",bh),"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","id":ID,"variants":variants,"actual_visual":visual};decision.pop("registration_proof_sha256")
 reg.lane.dump(dest/"registration_proof.json",{"schema":reg.SCHEMA,"source_commit":commit,"decision":decision,"runtime_proof":runtime,"production_activation":False})
 ph=reg.sha(dest/"registration_proof.json");after=json.loads(json.dumps(registry));after.setdefault("review_revisions",{})[ID]=revision_row(ph,bh)
 (dest/"native_knowledge_models.json").write_text(json.dumps(after,indent=2,sort_keys=True)+"\n")
 shutil.copyfile(candidate,dest/(ASSET_NAME+".glb"))
 files={ASSET_NAME+".glb":ASSET,"native_knowledge_models.json":REGISTRY,"registration_proof.json":evidence_path(ph),"visual_evidence.zip":bundle_path(bh)}
 reg.lane.dump(dest/"registration_manifest.json",{"schema":"sea-ledger-native-registration-stage-v1","source_commit":commit,"id":ID,"route":ROUTE,"status":"STAGED_PR_ONLY","files":[{"local":k,"path":v,"sha256":reg.sha(dest/k)} for k,v in files.items()],"scope":scope(reg,commit),"direct_main_write":False,"production_activation":False})
 return {"species":SPECIES,"status":"STAGED_PR_ONLY","route":ROUTE,"manifest":"candidate_stage/registration_manifest.json","actual_visual":visual}
def verify(reg,stage,current,m):
 from fish import vibe_asset_only_registration as assets
 from PIL import Image
 registry,done=baseline(reg.ROOT,reg.GAME,current)
 if done or current!=reg.lane.git("rev-parse","HEAD") or m.get("schema")!="sea-ledger-native-registration-stage-v1" or m.get("id")!=ID or m.get("route")!=ROUTE or m.get("status")!="STAGED_PR_ONLY" or m.get("scope")!=scope(reg,current) or m.get("production_activation") is not False or m.get("direct_main_write") is not False:raise ValueError("exact revision scope changed")
 proof=reg.native.within(stage,"registration_proof.json");ph=reg.sha(proof);p=reg.native.read_json(proof);d=p["decision"];runtime=p["runtime_proof"]
 model=reg.native.within(stage,ASSET_NAME+".glb");bundle=reg.native.within(stage,"visual_evidence.zip");bh=reg.sha(bundle)
 if p.get("schema")!=reg.SCHEMA or p.get("source_commit")!=m["source_commit"] or p.get("production_activation") is not False or d.get("status")!="ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or d.get("id")!=ID or any(d.get(k)!=v for k,v in revision_row("",bh).items() if k not in ("registration_proof_sha256","status")) or reg.sha(model)!=PC or not assets.proof_ok(reg,runtime,ID,PC):raise ValueError("exact revision proof changed")
 if d["variants"]["pc"]["geometry"]!=check_geometry(reg,model,"pc") or set(d["variants"])!={"pc","mobile"}:raise ValueError("revision geometry proof changed")
 with zipfile.ZipFile(bundle) as z:
  names=FILES+["prior_visual.json","mobile.glb"]
  info=z.infolist()
  if bundle.stat().st_size>8*1024*1024 or len(info)!=len(names) or set(z.namelist())!=set(names) or sum(x.file_size for x in info)>10*1024*1024 or any(x.file_size>3*1024*1024 for x in info):raise ValueError("visual evidence bundle scope refused")
  items={k:z.read(k) for k in FILES};old_visual(z.read("prior_visual.json"))
  mobile=z.read("mobile.glb")
  if sha(mobile)!=MOBILE:raise ValueError("mobile candidate identity changed")
  with tempfile.TemporaryDirectory(dir=stage.parent) as tmp:
   mp=Path(tmp)/"mobile.glb";mp.write_bytes(mobile)
   if d["variants"]["mobile"]["geometry"]!=check_geometry(reg,mp,"mobile"):raise ValueError("mobile geometry proof changed")
 if compare_capture(reg,Image.open(reg.GAME/SOURCE).convert("RGB"),items)!=d.get("actual_visual"):raise ValueError("actual renderer comparison changed")
 for lod,want in (("pc",PC),("mobile",MOBILE)):
  v=d["variants"][lod];mr=v["motion"];receipt=v["receipt"];log=v["motion_log"]
  _,retained_receipt,retained=retained_input(reg.GAME,lod)
  if receipt!=retained_receipt or v.get("retained_input")!=retained:raise ValueError("exact retained mallard producer receipt changed")
  if v["sha256"]!=want or receipt.get("sha256")!=want or receipt.get("source_sha256")!=SOURCE_SHA or receipt.get("prior_candidate_sha256")!=OLD_MODEL or any(receipt.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or mr.get("sha256")!=sha(log.encode()) or mr.get("metrics")!=util.motion_metrics(log):raise ValueError("exact motion receipt changed")
 files={ASSET_NAME+".glb":ASSET,"native_knowledge_models.json":REGISTRY,"registration_proof.json":evidence_path(ph),"visual_evidence.zip":bundle_path(bh)}
 if len(m["files"])!=4 or {f["local"]:f["path"] for f in m["files"]}!=files:raise ValueError("exact scoped paths changed")
 for f in m["files"]:
  if reg.sha(reg.native.within(stage,f["local"]))!=f["sha256"] or (f["path"]!=REGISTRY and util.exists(reg.ROOT,current,f["path"])):raise ValueError("existing review or evidence overwritten")
 want=json.loads(json.dumps(registry));want.setdefault("review_revisions",{})[ID]=revision_row(ph,bh)
 if reg.native.read_json(stage/"native_knowledge_models.json")!=want:raise ValueError("canonical review row changed")
 return {"ready":True,"route":ROUTE,"asset_count":1,"source_commit":m["source_commit"],"paths":[(reg.GAME/f["path"]).relative_to(reg.ROOT).as_posix() for f in m["files"]]}
