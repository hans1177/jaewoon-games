#!/usr/bin/env python3
"""One exact bald-eagle review revision, never a generic overwrite allowance.
Invoked only by the existing source lane and registration staging/verification.
The original model and canonical models registry row remain byte-identical.
"""
import hashlib,json,math,re,shutil,subprocess,sys
from pathlib import Path

SPECIES="bald_eagle"
ID="am_bald_eagle"
REVISION="bald_eagle_soaring_v1"
ROUTE="asset_only_revision"
SOURCE="tools/birds/references/bald_eagle_reference.png"
RECEIPT="tools/birds/references/bald_eagle_reference.receipt.json"
MAKER="tools/birds/raptor_family_source.py"
HELPER="tools/birds/raptor_review_revision.py"
PROFILE="tools/birds/raptor_family_profiles.json"
PROBE="tools/birds/compact_galliform_motion_probe.gd"
REGISTRY="data/native_knowledge_models.json"
SOURCE_SHA="93b14045f581b39e37e1eb4abbca472bd1edb3ef6d2875d11fb2db354955b612"
SOURCE_BLOB="354e357166b588fa13a3ae703ad1edd9bb465186"
RECEIPT_BLOB="ad6f0c46cda25ec6906564eb962d4983578a7439"
MAKER_BLOB="7b50c6b92272f7f1e45e6772505b541be02d1ee3"
OLD_CANDIDATE="b51028607c43c4eee92f7b06f730c4d210704c7ba52838b6febfbaab044f7f15"
OLD_PROOF="df346608465792063c5e0e3da19d0aa50b19db262a4ae23411eea8f61d18fade"
OLD_ASSET="assets/vibe_review/am_bald_eagle_review.glb"
OLD_EVIDENCE="tools/registration_evidence/am_bald_eagle_"+OLD_PROOF+".json"
ASSET_NAME="am_bald_eagle_review_soaring_v1"
ASSET="assets/vibe_review/"+ASSET_NAME+".glb"
STATUS="REVIEW_REVISION_REGISTERED_HOLD"
TARGET43="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
CLIPS={"Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"}
LOOPS={"Idle","Walk","Run","Fly_Flap","Fly_Glide"}
OLD_ROW={"asset":"am_bald_eagle_review","candidate_sha256":OLD_CANDIDATE,
 "canonical_bird_slot":{"card_id":ID,"life_species":None},"production_activation":False,
 "registration_proof_sha256":OLD_PROOF,"route":"asset_only","source_sha256":SOURCE_SHA,
 "status":"ASSET_REGISTERED_REVIEW_HOLD","visual_approval":False}

def digest(raw):return hashlib.sha256(raw).hexdigest()
def git(root,*args):return subprocess.check_output(["git","-C",str(root),*args],text=True,timeout=30).strip()
def blob(root,commit,rel):return git(root,"rev-parse",commit+":godot-games/sea-ledger/"+rel)
def obj(root,commit,rel,cap=8*1024*1024):
    ref=commit+":godot-games/sea-ledger/"+rel
    size=int(git(root,"cat-file","-s",ref))
    if not 0<size<=cap:raise ValueError("exact eagle revision evidence exceeds cap")
    raw=subprocess.check_output(["git","-C",str(root),"show",ref],timeout=30)
    if len(raw)!=size:raise ValueError("exact eagle revision evidence size mismatch")
    return raw
def exists(root,commit,rel):return bool(git(root,"ls-tree",commit,"--","godot-games/sea-ledger/"+rel))
def is_hex(v):return isinstance(v,str) and re.fullmatch(r"[0-9a-f]{64}",v) is not None
def baseline(root,game,commit):
    """Check immutable old model/evidence and exact source+new maker identity."""
    for rel,expected in ((SOURCE,SOURCE_BLOB),(RECEIPT,RECEIPT_BLOB),(MAKER,MAKER_BLOB)):
        path=game/rel
        if path.is_symlink() or not path.is_file() or blob(root,commit,rel)!=expected or git(root,"hash-object","--no-filters",str(path))!=expected:
            raise ValueError("exact eagle source/receipt/maker identity changed")
    if digest((game/SOURCE).read_bytes())!=SOURCE_SHA:raise ValueError("exact eagle source bytes changed")
    raw=obj(root,commit,REGISTRY)
    if (game/REGISTRY).is_symlink() or (game/REGISTRY).read_bytes()!=raw:raise ValueError("registry working bytes changed")
    registry=json.loads(raw)
    if registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or registry.get("models",{}).get(ID)!=OLD_ROW:
        raise ValueError("exact prior inactive eagle row changed")
    if digest(obj(root,commit,OLD_ASSET))!=OLD_CANDIDATE:raise ValueError("prior eagle model changed")
    proof_bytes=obj(root,commit,OLD_EVIDENCE)
    if digest(proof_bytes)!=OLD_PROOF:raise ValueError("prior eagle proof changed")
    proof=json.loads(proof_bytes);decision=proof.get("decision",{});rt=proof.get("runtime_proof",{})
    if (proof.get("schema")!="sea-ledger-native-knowledge-registration-v1" or proof.get("production_activation") is not False
        or decision.get("id")!=ID or decision.get("route")!="asset_only" or decision.get("candidate_sha256")!=OLD_CANDIDATE
        or decision.get("source_sha256")!=SOURCE_SHA or decision.get("canonical_bird_slot")!=OLD_ROW["canonical_bird_slot"]
        or rt.get("candidate_sha256")!=OLD_CANDIDATE or rt.get("engine_sha256")!=TARGET43 or rt.get("actual_godot_load") is not True
        or rt.get("actual_consumer_route") is not False or rt.get("asset_review_inactive") is not True):
        raise ValueError("prior inactive eagle evidence invalid")
    revisions=registry.get("review_revisions",{})
    if not isinstance(revisions,dict):raise ValueError("invalid existing revision registry")
    prior=revisions.get(ID)
    if prior is not None:
        if (not isinstance(prior,dict) or prior!=revision_row(prior.get("candidate_sha256"),prior.get("registration_proof_sha256"))
            or not is_hex(prior.get("candidate_sha256")) or not is_hex(prior.get("registration_proof_sha256"))):
            raise ValueError("existing eagle revision identity changed")
        if prior["candidate_sha256"]==OLD_CANDIDATE or digest(obj(root,commit,ASSET))!=prior["candidate_sha256"]:
            raise ValueError("existing eagle revision bytes changed")
        rb=obj(root,commit,evidence_path(prior["registration_proof_sha256"]))
        if digest(rb)!=prior["registration_proof_sha256"]:raise ValueError("existing revision proof bytes changed")
        rd=json.loads(rb);d=rd.get("decision",{});rt=rd.get("runtime_proof",{})
        if (rd.get("schema")!="sea-ledger-native-knowledge-registration-v1" or rd.get("production_activation") is not False
            or d.get("route")!=ROUTE or d.get("id")!=ID or d.get("revision")!=REVISION or d.get("source_sha256")!=SOURCE_SHA
            or d.get("maker_git_blob")!=MAKER_BLOB or d.get("candidate_sha256")!=prior["candidate_sha256"]
            or d.get("prior_candidate_sha256")!=OLD_CANDIDATE or d.get("prior_registration_proof_sha256")!=OLD_PROOF
            or d.get("production_activation") is not False or d.get("visual_approval") is not False
            or rt.get("candidate_sha256")!=prior["candidate_sha256"] or rt.get("engine_sha256")!=TARGET43
            or rt.get("actual_godot_load") is not True or rt.get("actual_consumer_route") is not False or rt.get("asset_review_inactive") is not True):
            raise ValueError("existing revision proof scope changed")
        return registry,True
    if exists(root,commit,ASSET):raise ValueError("unregistered revision path already exists")
    return registry,False

def job(native,game):
    rc=game/RECEIPT
    return {"schema":native.SCHEMA,"platform":"godot","kind":"missing_knowledge","species":SPECIES,
        "reference":str((game/SOURCE).resolve()),"reference_sha256":SOURCE_SHA,
        "reference_receipt_sha256":native.digest(rc),"reference_origin":"generated_original","reference_review":"approved_for_attempt",
        "reference_proof":"Exact prior inactive eagle review + source receipt "+native.digest(rc)+"; revised maker "+MAKER_BLOB+"; attempt only.",
        "requested_quality":"game_candidate","review_revision":REVISION}

def queue(batch,native,commit,out,jobs,scan):
    """One exact registered-source exception in the existing planner only."""
    rows=[r for r in scan if r.get("species")==SPECIES and r.get("family")=="birds"]
    if len(rows)!=1 or rows[0].get("status")!="SKIP_REGISTERED_EXACT_REVIEW":return
    row=rows[0]
    try:
        _,done=baseline(batch.ROOT,batch.GAME,commit)
        if done:
            row.update(status="SKIP_REGISTERED_EXACT_REVIEW_REVISION",reason="EXACT_APPEND_ONLY_REVISION_RETAINED")
            return
        if len(jobs)>=batch.MAX_JOBS:
            row.update(status="DEFERRED",reason="BOUNDED_REVIEW_REVISION_CAP");return
        if any(native.read_json(out/j["job"]).get("species")==SPECIES for j in jobs):raise ValueError("duplicate eagle attempt")
        filename="birds_bald_eagle_review_revision.json"
        with (out/filename).open("x",encoding="utf-8") as f:json.dump(job(native,batch.GAME),f,sort_keys=True,separators=(",",":"))
        jobs.append({"job":filename})
        row.update(status="QUEUED_ATTEMPT_ONLY",reason="EXACT_INACTIVE_REVIEW_REVISION",review_revision=REVISION)
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        # Preserve all original paths and prior registry even if scope drifts.
        row.update(status="HOLD_REGISTERED_REVISION_REQUIRED",reason=str(e)[:220])

def evidence_path(ph):return "tools/registration_evidence/"+ID+"_revision_"+ph+".json"
def revision_row(candidate,proof):
    return {"revision":REVISION,"asset":ASSET_NAME,"route":ROUTE,"status":STATUS,
        "source_sha256":SOURCE_SHA,"maker_git_blob":MAKER_BLOB,"candidate_sha256":candidate,
        "registration_proof_sha256":proof,"prior_candidate_sha256":OLD_CANDIDATE,
        "prior_registration_proof_sha256":OLD_PROOF,"visual_approval":False,"production_activation":False}

def row_matches(row):
    return row.get("species")==SPECIES and row.get("source_sha256")==SOURCE_SHA and row.get("recipe_family")=="raptor_source" and row.get("review_revision")==REVISION

def artifact(reg,t,rel,expected,ext):
    rows=[a for a in t["artifacts"] if a.get("source_artifact")==rel and a.get("sha256")==expected and a["name"].endswith(ext)]
    if len(rows)!=1:raise ValueError("exact eagle candidate/proof artifact absent")
    return rows[0]
def download(reg,repo,inventory,t,rel,expected,ext,dest):
    a=artifact(reg,t,rel,expected,ext)
    if not reg.lane.matches_remote(inventory.get(a["name"],{}),a):raise ValueError("exact eagle remote artifact mismatch")
    reg.visual.download(repo,a,inventory[a["name"]],dest)
    if reg.sha(dest)!=expected:raise ValueError("downloaded eagle artifact changed")

def prepare(reg,d,out,repo,inventory):
    matches=[r for r in d["rows"] if row_matches(r)]
    if len(matches)!=1:return None
    row=matches[0];commit=d["source_commit"];folder=out/SPECIES
    try:
        _,done=baseline(reg.ROOT,reg.GAME,commit)
        if done or folder.exists() or row["terminal_name"] not in inventory:return None
        folder.mkdir()
        t=reg.visual.remote_json(repo,inventory[row["terminal_name"]],folder/"terminal.json")
        if (not reg.lane.terminal_valid(row,folder/"terminal.json") or t.get("status")!="REVIEW_HOLD"
            or any(not reg.lane.matches_remote(inventory.get(a["name"],{}),a) for a in t["artifacts"])):
            raise ValueError("exact eagle revision terminal unavailable")
        js=[a for a in t["artifacts"] if a.get("sha256")==t["job_receipt_sha256"]]
        if len(js)!=1:raise ValueError("exact eagle native job receipt absent")
        reg.visual.download(repo,js[0],inventory[js[0]["name"]],folder/"job.json")
        j=reg.native.read_json(folder/"job.json")
        download(reg,repo,inventory,t,j["stage_manifest"],j["stage_manifest_sha256"],".json",folder/"manifest.json")
        m=reg.native.read_json(folder/"manifest.json")
        parent=Path(j["stage_manifest"]).parent
        for lod in ("pc","mobile"):
            r=next(x for x in m["rows"] if x["lod"]==lod)
            download(reg,repo,inventory,t,(parent/r["candidate"]).as_posix(),r["sha256"],".glb",folder/(lod+".glb"))
            download(reg,repo,inventory,t,(parent/r["receipt"]).as_posix(),r["receipt_sha256"],".json",folder/(lod+"_receipt.json"))
            n=r["native"]
            download(reg,repo,inventory,t,(parent/n["artifact"]).as_posix(),n["sha256"],".log",folder/(lod+"_motion.log"))
        if sum(p.stat().st_size for p in folder.iterdir())>8*1024*1024:raise ValueError("exact eagle revision bundle exceeds durable cap")
        if not evidence(reg,row,folder):raise ValueError("exact eagle revision native evidence refused")
        return {"species":SPECIES,"route":ROUTE,"row":row,"terminal_sha256":reg.sha(folder/"terminal.json")}
    except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
        print("Exact eagle review revision HOLD: "+str(e)[:180],file=sys.stderr)
        return None

def motion_metrics(log):
    if len(log.encode("utf-8"))>65536 or "ERROR:" in log or "WARNING:" in log:raise ValueError("native eagle motion log refused")
    values=[json.loads(line) for line in log.splitlines() if line.startswith("{")]
    if len(values)!=1:raise ValueError("unique native motion result missing")
    v=values[0];rows=v.get("rows",[])
    if (v.get("engine")!="4.3-stable (official)" or v.get("bones")!=39 or v.get("failures")!=0
        or len(rows)!=10 or {x["clip"] for x in rows}!=CLIPS or not math.isfinite(float(v["deployed_wing_span_m"]))):
        raise ValueError("native eagle motion identity mismatch")
    for x in rows:
        if (x.get("pass") is not True or not math.isfinite(float(x["max_step_m"])) or float(x["max_step_m"])>=.035
            or (x["clip"] in LOOPS and (not math.isfinite(float(x["seam_m"])) or float(x["seam_m"])>=.001))
            or not math.isfinite(float(x["minimum_motion"])) or (x["clip"]!="Fly_Glide" and float(x["minimum_motion"])<=.00005)):
            raise ValueError("native eagle motion gate refused")
    return v

def evidence(reg,row,folder):
    t=reg.native.read_json(folder/"terminal.json");j=reg.native.read_json(folder/"job.json");m=reg.native.read_json(folder/"manifest.json")
    if (not row_matches(row) or not reg.lane.terminal_valid(row,folder/"terminal.json") or t.get("status")!="REVIEW_HOLD"
        or reg.sha(folder/"job.json")!=t["job_receipt_sha256"] or j.get("recipe_family")!="raptor_source" or j.get("status")!="REVIEW_HOLD"
        or j.get("reference_sha256")!=SOURCE_SHA or j.get("source_commit")!=t.get("source_commit") or reg.sha(folder/"manifest.json")!=j.get("stage_manifest_sha256")
        or m.get("schema")!="sea-ledger-raptor-stage-v1" or m.get("species")!=SPECIES or m.get("source_sha256")!=SOURCE_SHA
        or m.get("profile_sha256")!=reg.sha(reg.committed(PROFILE,reg.lane.git("rev-parse","HEAD"))) or m.get("native_runner_sha256")!=TARGET43
        or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
        or sorted((r["lod"],r["sha256"]) for r in m["rows"])!=sorted((r["lod"],r["sha256"]) for r in j.get("outputs",[]))
        or any(d.get(k) is not False for d in (j,m) for k in ("production_activation","visual_approval","native_render_verified"))):
        raise ValueError("exact eagle revision stage identity mismatch")
    data={}
    for r in m["rows"]:
        lod=r["lod"];p=folder/(lod+".glb");rc=folder/(lod+"_receipt.json");log=folder/(lod+"_motion.log");n=r["native"]
        candidate=reg.native.read_json(rc);metrics=motion_metrics(log.read_text(encoding="utf-8"))
        if (reg.sha(p)!=r["sha256"] or r["sha256"] not in t["candidate_sha256s"] or r["sha256"]==OLD_CANDIDATE
            or reg.sha(rc)!=r["receipt_sha256"] or reg.sha(log)!=n["sha256"] or n.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or n.get("metrics")!=metrics
            or candidate.get("schema")!="sea-ledger-raptor-family-candidate-v1" or candidate.get("source_sha256")!=SOURCE_SHA
            or candidate.get("species")!=SPECIES or candidate.get("lod")!=lod or candidate.get("sha256")!=r["sha256"]
            or candidate.get("profile_sha256")!=m["profile_sha256"] or not candidate.get("flight_calibration")
            or any(candidate.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
            raise ValueError("exact eagle revised motion/geometry evidence changed")
        measured=reg.native.check_bird_file(p,r["sha256"],lod)
        if measured["measured_issues"] or measured["joints"]!=39 or set(measured["clips"])!=CLIPS:
            raise ValueError("eagle revision geometry gate refused")
        data[lod]={"sha256":r["sha256"],"receipt_sha256":r["receipt_sha256"],"motion_sha256":n["sha256"],
            "motion_log_text":log.read_text(encoding="utf-8"),"motion":metrics,"triangles":measured["triangles"]}
    return data

def scope(reg,commit):
    from fish import vibe_asset_only_registration as assets
    values=assets.scope(reg,SPECIES,commit)
    for rel in (MAKER,HELPER,PROFILE,PROBE,OLD_ASSET,OLD_EVIDENCE):
        values[rel]=blob(reg.ROOT,commit,rel)
    return values

def cleanup_native_check(exe,folder,model,lod,probe_raw):
    """Same exact measured probe plus explicit post-result renderer cleanup."""
    if not exe or hashlib.sha256(Path(exe).read_bytes()).hexdigest()!=TARGET43:
        raise ValueError("official target4.3 binary identity refused")
    script=probe_raw.decode("utf-8")
    end="\tquit(0 if failed==0 else 1)"
    if script.count(end)!=1:raise ValueError("exact existing eagle motion probe cleanup anchor changed")
    cleanup='\tfor child in scene.find_children("*","MeshInstance3D",true,false):\n\t\tchild.mesh=null\n\troot.remove_child(scene)\n\tscene.free()\n\tawait process_frame\n'
    probe=folder/("motion_cleanup_"+lod+".gd");probe.write_text(script.replace(end,cleanup+end))
    log=folder/("native_motion_"+lod+".log")
    p=subprocess.run([str(exe),"--headless","--path",str(folder),"--script",str(probe),"--",str(model)],capture_output=True,text=True,timeout=70)
    log.write_text(p.stdout+"\n"+p.stderr)
    if p.returncode!=0:raise ValueError("actual cleaned native eagle motion refused")
    raw=log.read_text(encoding="utf-8");metrics=motion_metrics(raw)
    return {"status":"NATIVE43_TECHNICAL_MOTION_PASS","artifact":log.name,"sha256":digest(raw.encode("utf-8")),"metrics":metrics,"native_render_verified":False}

def stage(reg,j,plan_path,out,commit,registry):
    from fish import vibe_asset_only_registration as assets
    row=j["row"];folder=plan_path.parent/SPECIES
    before,done=baseline(reg.ROOT,reg.GAME,commit)
    if done or before!=registry or reg.sha(folder/"terminal.json")!=j["terminal_sha256"]:raise ValueError("exact prior eagle revision already exists or changed")
    # Reconstruct and verify current exact producer identity; unrelated receipt strings cannot select a revision.
    request=job(reg.native,reg.GAME)
    request_path=folder/"revision_request.json";reg.lane.dump(request_path,request)
    expected,_=reg.lane.batch.job_key(request,request_path,commit)
    if expected!=row["key"]:raise ValueError("exact eagle native revision job key changed")
    variants=evidence(reg,row,folder)
    # Re-measure the exact already-registered GLB on this host, without rebaking.
    probe=out/"prior_motion";probe.mkdir()
    (probe/"project.godot").write_text("config_version=5\n[application]\nconfig/name=\"Review revision baseline\"\n[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\n")
    prior=probe/"prior.glb";prior.write_bytes(obj(reg.ROOT,commit,OLD_ASSET))
    old=cleanup_native_check(reg.native.turkey_target43(),probe,prior,"prior",obj(reg.ROOT,commit,PROBE))
    if old.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or not old.get("artifact"):raise ValueError("fresh actual prior native motion proof refused")
    oldlog=(probe/old["artifact"]).read_text(encoding="utf-8")
    oldmetrics=motion_metrics(oldlog)
    if oldmetrics!=old.get("metrics") or digest(oldlog.encode("utf-8"))!=old.get("sha256"):raise ValueError("exact prior motion receipt changed")
    verify_span(oldmetrics,variants)
    candidate=folder/"pc.glb";metrics=assets.geometry(reg,candidate)
    test=json.loads(json.dumps(registry))
    # Isolated existing native import probe only: canonical row is never staged/changed.
    test["models"][ID]={**OLD_ROW,"candidate_sha256":reg.sha(candidate),"registration_proof_sha256":"0"*64}
    runtime=reg.runtime_probe(candidate,ID,test,out/"runtime_fixture",commit,asset_only=True)
    if not assets.proof_ok(reg,runtime,ID,reg.sha(candidate)):raise ValueError("fresh actual inactive eagle import proof missing")
    decision={"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","route":ROUTE,"id":ID,"revision":REVISION,
        "source_sha256":SOURCE_SHA,"maker_git_blob":MAKER_BLOB,"prior_candidate_sha256":OLD_CANDIDATE,"prior_registration_proof_sha256":OLD_PROOF,
        "candidate_sha256":reg.sha(candidate),"metrics":metrics,"native_key":row["key"],"native_terminal_sha256":j["terminal_sha256"],
        "native_job_receipt_sha256":reg.sha(folder/"job.json"),"stage_manifest_sha256":reg.sha(folder/"manifest.json"),"variants":variants,
        "prior_motion_log_text":oldlog,"prior_motion_sha256":old["sha256"],"visual_approval":False,"production_activation":False}
    dest=out/"candidate_stage";dest.mkdir()
    reg.lane.dump(dest/"registration_proof.json",{"schema":reg.SCHEMA,"source_commit":commit,"decision":decision,"runtime_proof":runtime,"production_activation":False})
    ph=reg.sha(dest/"registration_proof.json");after=json.loads(json.dumps(registry))
    after.setdefault("review_revisions",{})[ID]=revision_row(decision["candidate_sha256"],ph)
    (dest/"native_knowledge_models.json").write_text(json.dumps(after,indent=2,sort_keys=True)+"\n")
    local=ASSET_NAME+".glb";shutil.copyfile(candidate,dest/local)
    manifest={"schema":"sea-ledger-native-registration-stage-v1","source_commit":commit,"id":ID,"route":ROUTE,
        "status":"STAGED_PR_ONLY","files":[{"local":local,"path":ASSET,"sha256":decision["candidate_sha256"]},
        {"local":"native_knowledge_models.json","path":REGISTRY,"sha256":reg.sha(dest/"native_knowledge_models.json")},
        {"local":"registration_proof.json","path":evidence_path(ph),"sha256":ph}],
        "scope":scope(reg,commit),"direct_main_write":False,"production_activation":False}
    reg.lane.dump(dest/"registration_manifest.json",manifest)
    return {"species":SPECIES,"status":"STAGED_PR_ONLY","route":ROUTE,"manifest":"candidate_stage/registration_manifest.json"}

def verify_span(old,variants):
    base=float(old["deployed_wing_span_m"])
    if not 1.75<=base<=1.95:raise ValueError("exact old eagle deployed span outside observed range")
    for lod in ("pc","mobile"):
        m=variants[lod]["motion"]
        span=float(m["deployed_wing_span_m"])
        if not (2.10<=span<=2.35 and span>=base*1.15):
            raise ValueError("source-bounded eagle wingspan improvement not established")
    if abs(float(variants["pc"]["motion"]["deployed_wing_span_m"])-float(variants["mobile"]["motion"]["deployed_wing_span_m"]))>.02:
        raise ValueError("eagle variant wingspan mismatch")

def verify(reg,stage,current,m):
    from fish import vibe_asset_only_registration as assets
    registry,done=baseline(reg.ROOT,reg.GAME,current)
    if (done or current!=reg.lane.git("rev-parse","HEAD") or m.get("schema")!="sea-ledger-native-registration-stage-v1"
        or m.get("route")!=ROUTE or m.get("id")!=ID or m.get("status")!="STAGED_PR_ONLY"
        or m.get("direct_main_write") is not False or m.get("production_activation") is not False
        or not re.fullmatch(r"[0-9a-f]{40}",m.get("source_commit","")) or m.get("scope")!=scope(reg,current)):
        raise ValueError("exact append-only eagle revision publication scope changed")
    proof_path=reg.native.within(stage,"registration_proof.json");ph=reg.sha(proof_path)
    proof=reg.native.read_json(proof_path);d=proof["decision"];rt=proof["runtime_proof"];local=ASSET_NAME+".glb";p=reg.native.within(stage,local);sha=reg.sha(p)
    if (proof.get("schema")!=reg.SCHEMA or proof.get("source_commit")!=m["source_commit"] or proof.get("production_activation") is not False
        or d.get("status")!="ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or d.get("route")!=ROUTE or d.get("id")!=ID or d.get("revision")!=REVISION
        or d.get("source_sha256")!=SOURCE_SHA or d.get("maker_git_blob")!=MAKER_BLOB or d.get("prior_candidate_sha256")!=OLD_CANDIDATE
        or d.get("prior_registration_proof_sha256")!=OLD_PROOF or d.get("candidate_sha256")!=sha or d.get("metrics")!=assets.geometry(reg,p)
        or d.get("visual_approval") is not False or d.get("production_activation") is not False or not assets.proof_ok(reg,rt,ID,sha)
        or any(not is_hex(d.get(k)) for k in ("native_key","native_terminal_sha256","native_job_receipt_sha256","stage_manifest_sha256","prior_motion_sha256"))):
        raise ValueError("exact eagle revision proof changed")
    variants=d["variants"]
    if set(variants)!={"pc","mobile"} or variants["pc"]["sha256"]!=sha or variants["pc"]["triangles"]!=d["metrics"]["triangles"]:
        raise ValueError("revision variant identities changed")
    for lod,v in variants.items():
        if (any(not is_hex(v.get(k)) for k in ("sha256","receipt_sha256","motion_sha256")) or v["sha256"]==OLD_CANDIDATE
            or digest(v["motion_log_text"].encode("utf-8"))!=v["motion_sha256"] or motion_metrics(v["motion_log_text"])!=v["motion"]):
            raise ValueError("revision motion bytes changed")
    if digest(d["prior_motion_log_text"].encode("utf-8"))!=d["prior_motion_sha256"]:raise ValueError("prior native motion bytes changed")
    verify_span(motion_metrics(d["prior_motion_log_text"]),variants)
    expected={local:ASSET,"native_knowledge_models.json":REGISTRY,"registration_proof.json":evidence_path(ph)}
    if len(m["files"])!=3 or {f["local"]:f["path"] for f in m["files"]}!=expected:raise ValueError("exact revision path allowlist changed")
    for f in m["files"]:
        if reg.sha(reg.native.within(stage,f["local"]))!=f["sha256"]:raise ValueError("staged revision bytes changed")
        if f["path"]!=REGISTRY and ((reg.GAME/f["path"]).exists() or exists(reg.ROOT,current,f["path"])):raise ValueError("old review and all existing assets preserved")
    want=json.loads(json.dumps(registry));want.setdefault("review_revisions",{})[ID]=revision_row(sha,ph)
    if reg.native.read_json(stage/"native_knowledge_models.json")!=want:raise ValueError("revision registry changes canonical species rows")
    return {"ready":True,"route":ROUTE,"asset_count":1,"paths":[(reg.GAME/f["path"]).relative_to(reg.ROOT).as_posix() for f in m["files"]],"source_commit":m["source_commit"]}
