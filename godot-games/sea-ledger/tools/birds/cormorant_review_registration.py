#!/usr/bin/env python3
"""One exact append-only motion revision of a retained cormorant, no geometry maker."""
import json,re,shutil,subprocess,os,math
from pathlib import Path
from birds import cormorant_motion_revision as motion
class gitobj:
    @staticmethod
    def git(root,*args):return subprocess.check_output(["git","-C",str(root),*args],text=True,timeout=30).strip()
    @staticmethod
    def blob(root,commit,rel):return gitobj.git(root,"rev-parse",commit+":godot-games/sea-ledger/"+rel)
    @staticmethod
    def exists(root,commit,rel):return bool(gitobj.git(root,"ls-tree",commit,"--","godot-games/sea-ledger/"+rel))
    @staticmethod
    def is_hex(v):return isinstance(v,str) and re.fullmatch(r"[0-9a-f]{64}",v) is not None
    @staticmethod
    def obj(root,commit,rel):
        ref=commit+":godot-games/sea-ledger/"+rel
        n=int(gitobj.git(root,"cat-file","-s",ref))
        if not 0<n<=8*1024*1024:raise ValueError("exact review evidence exceeds cap")
        raw=subprocess.check_output(["git","-C",str(root),"show",ref],timeout=30)
        if len(raw)!=n:raise ValueError("exact object bytes mismatch")
        return raw


SPECIES="cormorant"
ID=motion.ID
REVISION=motion.REVISION
ROUTE="asset_only_cormorant_motion_revision"
ASSET_NAME=motion.ASSET.removesuffix(".glb")
ASSET="assets/vibe_review/"+motion.ASSET
IMPORT=ASSET+".import"
OLD_ASSET="assets/vibe_review/zoo_cormorant_review.glb"
OLD_EVIDENCE="tools/registration_evidence/"+ID+"_"+motion.OLD_PROOF+".json"
REGISTRY="data/native_knowledge_models.json"
MAKER="tools/birds/cormorant_motion_revision.py"
PROBE="tools/birds/cormorant_motion_probe.gd"
HELPER="tools/birds/cormorant_review_registration.py"
MAKER_BLOB="d6220d3975d915f3e5c4b40c92fbd1be88610eec"
EXACT="ed9e55a42a874fe70cd0aa38efd9c4945168a0e3ffdd3333191c392ff59615f1"
SOURCE_FILES={
 "tools/birds/references/cormorant_reference.png":"fefbe8dfaf13041b338e3fa4aa90326afa2dc3e6",
 "tools/birds/references/cormorant_reference.receipt.json":"8005003401ff5bd331418c7cd4484285484be060",
 "tools/birds/supplements/cormorant_folded_side_front.png":"828e206cc7730d94fee715c16cf8279ba2477ca1",
 "tools/birds/supplements/cormorant_folded_side_front.receipt.json":"9a9e973289c65e5a3c0d07eb5560fc7892ef0a25"}
OLD_ROW={"asset":"zoo_cormorant_review","candidate_sha256":motion.OLD_CANDIDATE,
 "canonical_bird_slot":{"card_id":ID,"life_species":None},"production_activation":False,
 "registration_proof_sha256":motion.OLD_PROOF,"route":"asset_only","source_sha256":motion.SOURCE_SHA,
 "status":"ASSET_REGISTERED_REVIEW_HOLD","visual_approval":False}
def evidence_path(ph):return "tools/registration_evidence/"+ID+"_revision_"+ph+".json"
def import_bytes(rel):
    return ('[remap]\nimporter="scene"\ntype="PackedScene"\n[deps]\nsource_file="res://'+rel+
            '"\n[params]\nmeshes/generate_lods=false\nanimation/fps=30\nanimation/remove_immutable_tracks=false\n').encode()
def revision_row(ph):
    return {"revision":REVISION,"asset":ASSET_NAME,"route":ROUTE,"status":"REVIEW_REVISION_REGISTERED_HOLD",
      "source_sha256":motion.SOURCE_SHA,"maker_git_blob":MAKER_BLOB,"candidate_sha256":EXACT,
      "registration_proof_sha256":ph,"prior_candidate_sha256":motion.OLD_CANDIDATE,
      "prior_registration_proof_sha256":motion.OLD_PROOF,"import_sha256":motion.sha(import_bytes(ASSET)),
      "visual_approval":False,"production_activation":False}
def baseline(root,game,commit):
    if gitobj.blob(root,commit,MAKER)!=MAKER_BLOB:raise ValueError("exact motion maker changed")
    for rel,b in SOURCE_FILES.items():
        if gitobj.blob(root,commit,rel)!=b:raise ValueError("exact cormorant source identity changed")
    reg_bytes=gitobj.obj(root,commit,REGISTRY)
    if (game/REGISTRY).is_symlink() or (game/REGISTRY).read_bytes()!=reg_bytes:raise ValueError("registry bytes changed")
    registry=json.loads(reg_bytes)
    if registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or registry.get("models",{}).get(ID)!=OLD_ROW:
        raise ValueError("prior cormorant registry row changed")
    raw=gitobj.obj(root,commit,OLD_ASSET);proof=gitobj.obj(root,commit,OLD_EVIDENCE)
    motion.validate_prior(raw,proof)
    prior=registry.get("review_revisions",{}).get(ID)
    if prior is not None:
        ph=prior.get("registration_proof_sha256","")
        if not gitobj.is_hex(ph) or prior!=revision_row(ph):raise ValueError("existing motion revision identity changed")
        if motion.sha(gitobj.obj(root,commit,ASSET))!=EXACT or gitobj.obj(root,commit,IMPORT)!=import_bytes(ASSET):
            raise ValueError("retained cormorant revision model/import changed")
        ev=gitobj.obj(root,commit,evidence_path(ph));p=json.loads(ev)
        if motion.sha(ev)!=ph or p.get("production_activation") is not False or p.get("decision",{}).get("route")!=ROUTE or p.get("decision",{}).get("candidate_sha256")!=EXACT:
            raise ValueError("retained cormorant revision proof changed")
        return registry,raw,proof,True
    if any(gitobj.exists(root,commit,p) for p in (ASSET,IMPORT)):raise ValueError("unregistered revision occupied")
    return registry,raw,proof,False
def readiness(root,game,commit):
    try:
        _,_,_,done=baseline(root,game,commit)
        return not done
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):return False
def prepare(reg,commit):
    if not readiness(reg.ROOT,reg.GAME,commit):return None
    return {"species":SPECIES,"route":ROUTE,"revision":REVISION,"prior_candidate_sha256":motion.OLD_CANDIDATE,"candidate_sha256":EXACT}
def scope(reg,commit):
    paths=[REGISTRY,MAKER,PROBE,HELPER,OLD_ASSET,OLD_EVIDENCE,*SOURCE_FILES,"scripts/asset_review.gd",
      "scripts/model_view.gd","scripts/fishing_view.gd","data/knowledge.json","assets/animals/zoo_herring_original.glb",
      "tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd","tools/vibe_native_source_lane.py",
      "tools/fish/vibe_asset_only_registration.py","export_presets.cfg"]
    return {p:gitobj.blob(reg.ROOT,commit,p) for p in paths}
def metrics(log):
    if "ERROR:" in log or "WARNING:" in log or len(log.encode())>65536:raise ValueError("native cormorant motion log refused")
    rows=[json.loads(line) for line in log.splitlines() if line.startswith("{")]
    if len(rows)!=1:raise ValueError("unique actual native cormorant result required")
    m=rows[0]
    if m.get("engine")!="4.3-stable (official)" or m.get("bones")!=39 or m.get("old_clips")!=10 or m.get("new_total_clips")!=15 or m.get("errors")!=[] or any(m.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified")):raise ValueError("native motion proof incomplete")
    if len(m.get("rows",[]))!=5 or {r["clip"] for r in m["rows"]}!=set(motion.CLIPS):raise ValueError("exact aquatic clip set required")
    for r in m["rows"]:
        clip=r["clip"]
        for k in ("max_adjacent_step_m","maximum_motion_m","folded_wing_delta_rad","left_right_leg_delta_rad"):
            if not math.isfinite(float(r[k])) or float(r[k])<0:raise ValueError("invalid motion metric")
        if r["samples"]<90 or r["max_adjacent_step_m"]>=.04 or r["maximum_motion_m"]<=.005 or r["folded_wing_delta_rad"]>=.0001:raise ValueError("native motion gate refused")
        if motion.CLIPS[clip][1] and not 0<=r["loop_seam"]<.0001:raise ValueError("native loop seam refused")
        if clip=="Swim_Stroke" and r["left_right_leg_delta_rad"]>=.0001:raise ValueError("stroke synchronization refused")
        if clip=="Swim_Surface" and r["left_right_leg_delta_rad"]<=.15:raise ValueError("surface alternating feet refused")
    return m
def native_editor(reg,out,raw,candidate,commit):
    exe=reg.native.turkey_target43()
    if not exe or motion.sha(Path(exe).read_bytes())!=motion.TARGET43:raise ValueError("official 4.3 unavailable")
    out.mkdir();(out/"assets/vibe_review").mkdir(parents=True)
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Exact cormorant aquatic review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    for rel,b in ((OLD_ASSET,raw),(ASSET,candidate)):
        (out/rel).write_bytes(b);(out/(rel+".import")).write_bytes(import_bytes(rel))
    (out/"motion.gd").write_bytes(gitobj.obj(reg.ROOT,commit,PROBE))
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    logs={}
    for key,args in (("import",["--editor","--import","--quit"]),("motion",["--script","motion.gd","--","res://"+OLD_ASSET,"res://"+ASSET])):
        p=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(out),*args],capture_output=True,text=True,env=env,timeout=100)
        rawlog=p.stdout+p.stderr;(out/(key+".log")).write_text(rawlog)
        if p.returncode!=0 or "ERROR:" in rawlog or "WARNING:" in rawlog:raise ValueError("actual native cormorant "+key+" refused")
        logs[key]=rawlog
    for rel in (OLD_ASSET,ASSET):
        text=(out/(rel+".import")).read_text()
        if not all(line in text for line in ("animation/remove_immutable_tracks=false","animation/fps=30","meshes/generate_lods=false")):raise ValueError("editor did not retain exact import profile")
    return {"metrics":metrics(logs["motion"]),"import_log":logs["import"],"motion_log":logs["motion"],"editor_imported_packed_scene":True,
      "import_sha256":motion.sha(import_bytes(ASSET)),"engine_sha256":motion.TARGET43,"production_activation":False}
def stage(reg,j,plan_path,out,commit,registry):
    from fish import vibe_asset_only_registration as assets
    before,raw,oldproof,done=baseline(reg.ROOT,reg.GAME,commit)
    if done or before!=registry or j!=prepare(reg,commit):raise ValueError("exact cormorant revision request changed")
    candidate,receipt=motion.append(raw,oldproof)
    if motion.sha(candidate)!=EXACT:raise ValueError("exact append-only candidate differs")
    p=out/motion.ASSET;p.write_bytes(candidate)
    measured=assets.geometry(reg,p);prior_metrics=json.loads(oldproof)["decision"]["metrics"]
    if measured["joints"]!=39 or set(measured["clips"])!=set(motion.PRIOR_CLIPS)|set(motion.CLIPS) or any(measured[k]!=prior_metrics[k] for k in ("triangles","joints","topology")):
        raise ValueError("existing cormorant geometry changed")
    editor=native_editor(reg,out/"editor_fixture",raw,candidate,commit)
    test=json.loads(json.dumps(registry));test["models"][ID]={**OLD_ROW,"candidate_sha256":EXACT,"registration_proof_sha256":"0"*64}
    runtime=reg.runtime_probe(p,ID,test,out/"runtime_fixture",commit,asset_only=True,cormorant_motion_profile=True)
    if not assets.proof_ok(reg,runtime,ID,EXACT):raise ValueError("existing inactive review consumer proof refused")
    decision={**revision_row(""),"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","id":ID,"metrics":measured,"motion_receipt":receipt,"editor_proof":editor}
    decision.pop("registration_proof_sha256")
    dest=out/"candidate_stage";dest.mkdir()
    reg.lane.dump(dest/"registration_proof.json",{"schema":reg.SCHEMA,"source_commit":commit,"decision":decision,"runtime_proof":runtime,"production_activation":False})
    ph=reg.sha(dest/"registration_proof.json");after=json.loads(json.dumps(registry));after.setdefault("review_revisions",{})[ID]=revision_row(ph)
    (dest/"native_knowledge_models.json").write_text(json.dumps(after,indent=2,sort_keys=True)+"\n")
    (dest/motion.ASSET).write_bytes(candidate);(dest/(motion.ASSET+".import")).write_bytes(import_bytes(ASSET))
    files={motion.ASSET:ASSET,motion.ASSET+".import":IMPORT,"native_knowledge_models.json":REGISTRY,"registration_proof.json":evidence_path(ph)}
    reg.lane.dump(dest/"registration_manifest.json",{"schema":"sea-ledger-native-registration-stage-v1","source_commit":commit,"id":ID,"route":ROUTE,
      "status":"STAGED_PR_ONLY","files":[{"local":k,"path":v,"sha256":reg.sha(dest/k)} for k,v in files.items()],"scope":scope(reg,commit),
      "direct_main_write":False,"production_activation":False})
    return {"species":SPECIES,"status":"STAGED_PR_ONLY","route":ROUTE,"manifest":"candidate_stage/registration_manifest.json"}
def verify(reg,stage,current,m):
    from fish import vibe_asset_only_registration as assets
    registry,raw,oldproof,done=baseline(reg.ROOT,reg.GAME,current)
    if done or current!=reg.lane.git("rev-parse","HEAD") or m.get("schema")!="sea-ledger-native-registration-stage-v1" or m.get("id")!=ID or m.get("route")!=ROUTE or m.get("status")!="STAGED_PR_ONLY" or m.get("direct_main_write") is not False or m.get("production_activation") is not False or m.get("scope")!=scope(reg,current):raise ValueError("revision publish scope changed")
    proof_path=reg.native.within(stage,"registration_proof.json");ph=reg.sha(proof_path);p=reg.native.read_json(proof_path);d=p["decision"];r=p["runtime_proof"];ed=d["editor_proof"]
    exact,receipt=motion.append(raw,oldproof)
    model=reg.native.within(stage,motion.ASSET)
    if p.get("schema")!=reg.SCHEMA or p.get("source_commit")!=m["source_commit"] or p.get("production_activation") is not False or d.get("status")!="ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or d.get("id")!=ID or any(d.get(k)!=v for k,v in revision_row("").items() if k!="registration_proof_sha256" and k!="status") or model.read_bytes()!=exact or motion.sha(exact)!=EXACT or d.get("motion_receipt")!=receipt or d.get("metrics")!=assets.geometry(reg,model) or not assets.proof_ok(reg,r,ID,EXACT):raise ValueError("exact revision proof changed")
    if ed.get("engine_sha256")!=motion.TARGET43 or ed.get("editor_imported_packed_scene") is not True or ed.get("import_sha256")!=motion.sha(import_bytes(ASSET)) or ed.get("production_activation") is not False or ed.get("metrics")!=metrics(ed["motion_log"]) or any(x in ed["import_log"] for x in ("ERROR:","WARNING:")):raise ValueError("exact editor proof changed")
    files={motion.ASSET:ASSET,motion.ASSET+".import":IMPORT,"native_knowledge_models.json":REGISTRY,"registration_proof.json":evidence_path(ph)}
    if len(m["files"])!=4 or {f["local"]:f["path"] for f in m["files"]}!=files or reg.native.within(stage,motion.ASSET+".import").read_bytes()!=import_bytes(ASSET):raise ValueError("exact scoped revision paths changed")
    for f in m["files"]:
        if reg.sha(reg.native.within(stage,f["local"]))!=f["sha256"]:raise ValueError("revision staged bytes changed")
        if f["path"]!=REGISTRY and gitobj.exists(reg.ROOT,current,f["path"]):raise ValueError("existing asset preserved")
    want=json.loads(json.dumps(registry));want.setdefault("review_revisions",{})[ID]=revision_row(ph)
    if reg.native.read_json(stage/"native_knowledge_models.json")!=want:raise ValueError("canonical registry row changed")
    return {"ready":True,"route":ROUTE,"asset_count":1,"source_commit":m["source_commit"],"paths":[(reg.GAME/f["path"]).relative_to(reg.ROOT).as_posix() for f in m["files"]]}
