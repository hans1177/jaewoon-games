#!/usr/bin/env python3
"""Independent visible-renderer motion proof for the exact persisted dolphin.
No model production, no replacement, no visual or gameplay approval.
"""
import argparse,hashlib,json,math,os,re,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_source_lane as lane
import vibe_native_job as native
import vibe_native_visual_lane as visual
SCHEMA="sea-ledger-vibe-dolphin-motion-recheck-v1"
PLAN="sea-ledger-vibe-dolphin-motion-plan-v1"
SOURCE="2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6"
CANDIDATES={"pc":"7bcd3117f6a10fb2e4157c7b483ec2b82885625284228b0f01cf5557767f28fb","mobile":"aab4b1233ee51c7d086fe415e55643b879594daec5469725f8933e8cab716ef0"}
TRIS={"pc":10416,"mobile":4136}
CLIPS=("Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive")
PROBE=GAME/"tools/fish/cetacean_motion_probe.gd"
PREFIX="vibe-native-motion-"
TRANSFER_SCHEMA="sea-ledger-vibe-dolphin-motion-transfer-v1"
BASELINE_KEY="230dfd16514041250ba698551dfe6793570dfab0cd715b0b8924a97a188e04a4"
BASELINE_MOTION_NAME="vibe-native-motion-7066467aea9529771adbb3bbb7dc8d8a4d89247b12d891e41255c3c6758521f5.json"
BASELINE_MOTION_SHA="dae6869e5117109e185ee96bed25bf749a91d0238b3b8423444f5660a7a21b8d"
def sha(p):return native.digest(p)
def candidate_rows(terminal,job):
    """Only exact content-addressed outputs of the existing dolphin source
    family; no caller-provided arbitrary hash or newer unrelated geometry.
    Current texture-only revisions must preserve the exact topology budget.
    """
    rows={x["lod"]:x for x in job.get("outputs",[]) if x.get("candidate","").endswith(".glb")}
    if set(rows)!={"pc","mobile"} or len([x for x in job.get("outputs",[]) if x.get("candidate","").endswith(".glb")])!=2:
        raise ValueError("exact PC/mobile candidate rows missing")
    for lod,row in rows.items():
        digest=row.get("sha256","")
        if (not lane.HEX.fullmatch(digest) or digest not in terminal.get("candidate_sha256s",[]) or row.get("triangles")!=TRIS[lod] or row.get("joints")!=13
            or tuple(row.get("clips",[]))!=CLIPS or any(row.get("topology",{}).get(k)!=0 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
            raise ValueError("exact source-family topology or content identity mismatch")
        matches=[f for f in terminal.get("artifacts",[]) if f.get("sha256")==digest and f.get("name","").endswith(".glb")]
        if len(matches)!=1 or matches[0].get("bytes")!=row.get("bytes") or not 0<row["bytes"]<=5*1024*1024:raise ValueError("exact durable candidate binding missing")
    if rows["pc"]["sha256"]==rows["mobile"]["sha256"]:raise ValueError("PC/mobile identity collision")
    return rows
def identity(terminal,job):
    if (terminal.get("species")!="dolphin" or terminal.get("source_sha256")!=SOURCE or terminal.get("status")!="REVIEW_HOLD"
        or job.get("reference_sha256")!=SOURCE or job.get("source_commit")!=terminal.get("source_commit") or job.get("recipe_family")!="cetacean"
        or job.get("status")!="REVIEW_HOLD" or job["native_43_motion_proof"].get("engine_sha256")!=lane.TARGET43
        or not ((job["native_43_motion_proof"].get("status")=="NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" and job.get("technical_motion_verified") is True and job.get("recipe")=="godot-games/sea-ledger/tools/fish/marine_native_stage.py")
            or (job["native_43_motion_proof"].get("status")=="NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING" and job.get("technical_motion_verified") is False and job.get("texture_only_motion_transfer_candidate") is True
                and job.get("recipe")=="godot-games/sea-ledger/tools/fish/dolphin_ventral_texture_repair.py" and lane.HEX.fullmatch(job.get("stage_manifest_sha256",""))
                and any(f.get("sha256")==job["stage_manifest_sha256"] and f.get("name","").endswith(".json") for f in terminal.get("artifacts",[]))))
        or any(x.get(k) is not False for x in (terminal,job) for k in ("production_activation","visual_approval"))):
        raise ValueError("not exact proven dummy-render dolphin lineage")
    rows=candidate_rows(terminal,job);hashes={lod:rows[lod]["sha256"] for lod in ("pc","mobile")}
    implementation=sha(Path(__file__))
    # Preserve the already-started exact old proof name; existing original
    # logs are independently revalidated under the current strict parser.
    # A different producer receipt or candidate never inherits this alias.
    if terminal.get("job_receipt_sha256")=="8687c5d58416a0b483ee3b280bebadbb39f88f5017f9600faf7607a6a47e58ae" and hashes==CANDIDATES:
        implementation="eb98db02f048d7870a1ba3981c654aa320578dc30ef0c457320fb73c2745956b"
    result={"native_key":terminal["key"],"source_sha256":SOURCE,"native_job_receipt_sha256":terminal["job_receipt_sha256"],"candidate_sha256s":hashes,
            "engine_sha256":lane.TARGET43,"probe_sha256":sha(PROBE),"implementation_sha256":implementation}
    if hashes!=CANDIDATES:
        from fish import vibe_dolphin_texture_transfer as tt
        result["texture_transfer_implementation_sha256"]=sha(Path(tt.__file__))
    return result
def actual_candidate(path,lod,digest):
    if path.is_symlink() or sha(path)!=digest:raise ValueError("motion recheck candidate changed")
    a=native.actual_glb(path)
    if a["triangles"]!=TRIS[lod] or a["joints"]!=13 or tuple(a["clips"])!=CLIPS or any(a["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):
        raise ValueError("real candidate geometry topology/rig changed")
    return a
def key(terminal,job):
    return hashlib.sha256(json.dumps(identity(terminal,job),sort_keys=True,separators=(",",":")).encode()).hexdigest()
def name(terminal,job):return PREFIX+key(terminal,job)+".json"
def payload(log,lod):
    lines=log.splitlines()
    if not any("Godot Engine v4.3.stable.official.77dcf97d8" in x for x in lines) or not any("OpenGL API" in x and "Compatibility" in x and "Using Device:" in x for x in lines):
        raise ValueError("actual compatible renderer engine context missing")
    for i,x in enumerate(lines):
        if "WARNING:" not in x and "ERROR:" not in x:continue
        if x=='WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver.' and i+1<len(lines) and lines[i+1].strip()=='at: set_use_vsync (platform/linuxbsd/x11/gl_manager_x11.cpp:360)':continue
        raise ValueError("unexpected native renderer/probe error")
    records=[]
    for line in lines:
        if not line.startswith("{"):continue
        try:
            d=json.loads(line)
            if d.get("engine")=="Godot4.3 native isolated playback":records.append(d)
        except (ValueError,AttributeError):pass
    if len(records)!=1:raise ValueError("ambiguous native motion metrics")
    m=records[0]
    if m.get("bone_count")!=13 or m.get("triangles")!=TRIS[lod] or m.get("failures")!=0 or m.get("production_activation") is not False or m.get("native_render_verified") is not False:
        raise ValueError("native probe scope/metrics mismatch")
    if [x.get("clip") for x in m.get("clips",[])]!=list(CLIPS):raise ValueError("incomplete native clip coverage")
    for x in m["clips"]:
        vals=[x[k] for k in ("tail_vertical_span","tail_horizontal_span","minimum_fin_rotation","max_position_step_120hz","max_rotation_step_rad","loop_endpoint","loop_rotation")]
        if any(type(n) not in (float,int) or not math.isfinite(n) or n<0 for n in vals):raise ValueError("invalid real native motion metric")
        y,h,fin,step,rot,end,erot=vals
        if not (x.get("pass") is True and y>.001 and fin>.005 and step<.04 and rot<.15
            and (x["clip"] not in ("Swim_Slow","Swim_Fast") or y>3*max(.001,h))
            and (x["clip"] not in ("Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed") or end<.001 and erot<.002)):
            raise ValueError("native motion metric criterion failed")
    joins=m.get("transitions",[])
    if [x.get("transition") for x in joins]!=[["Swim_Start","Swim_Slow"],["Swim_Slow","Swim_Stop"]]:raise ValueError("incomplete transition proof")
    if any(x.get("pass") is not True or not all(type(x[k]) in (int,float) and math.isfinite(x[k]) and x[k]>=0 for k in ("position_delta","rotation_delta")) or x["position_delta"]>=.001 or x["rotation_delta"]>=.002 for x in joins):
        raise ValueError("native transition criterion failed")
    return m
def validate(record,terminal,job,artifact_dir=None):
    try:
        if (record.get("schema")!=SCHEMA or record.get("identity")!=identity(terminal,job) or record.get("key")!=key(terminal,job)
            or record.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or record.get("native_renderer_context_verified") is not True
            or any(record.get(k) is not False for k in ("visual_approval","production_activation","visual_frame_verified"))):
            return False
        rows=record.get("proofs",[])
        if sorted(x["lod"] for x in rows)!=["mobile","pc"]:return False
        artifacts=record.get("artifacts",[])
        if len(artifacts)!=2:return False
        for x in rows:
            lod=x["lod"];a=next(f for f in artifacts if f.get("source_artifact")==lod)
            if (x.get("candidate_sha256")!=record["identity"]["candidate_sha256s"][lod] or x.get("exit_code")!=0 or x.get("log_sha256")!=a["sha256"] or a.get("kind")!="native_motion_recheck"
                or a["name"]!="vibe-native-blob-"+a["sha256"]+".log" or not lane.HEX.fullmatch(a["sha256"]) or not 0<a["bytes"]<=262144
                or x.get("metrics",{}).get("failures")!=0):return False
            if artifact_dir is not None:
                p=Path(artifact_dir)/a["name"]
                if p.is_symlink() or not p.is_file() or p.stat().st_size!=a["bytes"] or sha(p)!=a["sha256"] or payload(p.read_text(),lod)!=x["metrics"]:return False
        return True
    except (ValueError,OSError,KeyError,TypeError,StopIteration):return False
def transfer_metadata(record,terminal,job):
    try:
        return (record.get("schema")==TRANSFER_SCHEMA and record.get("key")==key(terminal,job) and record.get("identity")==identity(terminal,job)
            and record.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS_TRANSFER" and record.get("baseline_native_key")==BASELINE_KEY
            and record.get("baseline_candidate_sha256s")==CANDIDATES and record.get("baseline_job_receipt_sha256")=="8687c5d58416a0b483ee3b280bebadbb39f88f5017f9600faf7607a6a47e58ae"
            and record.get("baseline_motion_receipt_sha256")==BASELINE_MOTION_SHA and record.get("baseline_motion_name")==BASELINE_MOTION_NAME
            and sorted(record.get("comparisons",{}))==["mobile","pc"] and all(record.get(k) is False for k in ("visual_approval","production_activation","visual_frame_verified")))
    except (ValueError,KeyError,TypeError):return False

def fetch_baseline(folder,inventory,repo):
    """Retrieve exact original V4 native terminal and its independent proof."""
    folder.mkdir(exist_ok=False);n="vibe-native-v2-"+BASELINE_KEY+".json"
    if n not in inventory:raise ValueError("exact original baseline terminal absent")
    t=visual.remote_json(repo,inventory[n],folder/"terminal.json")
    row={"key":BASELINE_KEY,"species":"dolphin","source_sha256":SOURCE}
    if not lane.terminal_valid(row,folder/"terminal.json"):raise ValueError("baseline terminal invalid")
    a=next(f for f in t["artifacts"] if f["sha256"]==t["job_receipt_sha256"])
    visual.download(repo,a,inventory[a["name"]],folder/"job.json");j=native.read_json(folder/"job.json")
    if sha(folder/"job.json")!=t["job_receipt_sha256"] or identity(t,j)["candidate_sha256s"]!=CANDIDATES:raise ValueError("baseline exact native identity mismatch")
    motion_name=name(t,j)
    if motion_name!=BASELINE_MOTION_NAME:raise ValueError("baseline motion proof identity changed")
    if motion_name not in inventory:return t,j,None,"BASELINE_MOTION_PROOF_PENDING"
    p=folder/"motion_recheck.json";m=visual.remote_json(repo,inventory[motion_name],p)
    if m.get("status")=="HOLD" and m.get("identity")==identity(t,j) and m.get("key")==key(t,j) and m.get("production_activation") is False and m.get("visual_approval") is False:
        return t,j,None,"BASELINE_MOTION_PROOF_FAILED"
    if sha(p)!=BASELINE_MOTION_SHA or not validate(m,t,j) or any(not lane.matches_remote(inventory.get(f["name"],{}),f) for f in m["artifacts"]):raise ValueError("baseline exact independent motion proof invalid")
    for f in m["artifacts"]:visual.download(repo,f,inventory[f["name"]],folder/f["name"])
    if not validate(m,t,j,folder):raise ValueError("baseline real motion log validation failed")
    total=0
    for lod,digest in CANDIDATES.items():
        f0=next(f for f in t["artifacts"] if f["sha256"]==digest and f["name"].endswith(".glb"))
        if total+f0["bytes"]>5*1024*1024:raise ValueError("baseline retained candidate cap")
        visual.download(repo,f0,inventory[f0["name"]],folder/(lod+".glb"));actual_candidate(folder/(lod+".glb"),lod,digest);total+=f0["bytes"]
    return t,j,m,"BASELINE_MOTION_PROOF_VERIFIED"

def actual_transfer(terminal,job,baseline_terminal,baseline_job,baseline_motion,folder,base,pc_name="pc.glb",mobile_name="mobile.glb"):
    from fish import vibe_dolphin_texture_transfer as tt
    if baseline_motion is None or sha(base/"motion_recheck.json")!=BASELINE_MOTION_SHA or not validate(baseline_motion,baseline_terminal,baseline_job,base):raise ValueError("no independent clean original motion proof")
    current=identity(terminal,job)
    if current["candidate_sha256s"]==CANDIDATES:raise ValueError("not a revised texture candidate")
    checks={}
    for lod,n in (("pc",pc_name),("mobile",mobile_name)):
        actual_candidate(folder/n,lod,current["candidate_sha256s"][lod]);actual_candidate(base/(lod+".glb"),lod,CANDIDATES[lod])
        checks[lod]=tt.compare(base/(lod+".glb"),folder/n)
    return {"schema":TRANSFER_SCHEMA,"key":key(terminal,job),"identity":current,"status":"NATIVE43_TECHNICAL_MOTION_PASS_TRANSFER",
        "baseline_native_key":baseline_terminal["key"],"baseline_job_receipt_sha256":baseline_terminal["job_receipt_sha256"],"baseline_candidate_sha256s":CANDIDATES,
        "baseline_motion_name":name(baseline_terminal,baseline_job),"baseline_motion_receipt_sha256":sha(base/"motion_recheck.json"),
        "comparison_implementation_sha256":sha(Path(tt.__file__)),"comparisons":checks,
        "visual_frame_verified":False,"visual_approval":False,"production_activation":False}

def validate_technical(record,terminal,job,folder):
    if record.get("schema")!=TRANSFER_SCHEMA:return validate(record,terminal,job,folder)
    try:
        if not transfer_metadata(record,terminal,job):return False
        base=Path(folder)/"motion_baseline";t=native.read_json(base/"terminal.json");j=native.read_json(base/"job.json");m=native.read_json(base/"motion_recheck.json")
        if sha(base/"job.json")!=t["job_receipt_sha256"] or t.get("key")!=BASELINE_KEY:return False
        check=actual_transfer(terminal,job,t,j,m,Path(folder),base,"candidate.glb","mobile_candidate.glb")
        return check==record
    except (ValueError,OSError,KeyError,TypeError,StopIteration):return False

def persist_transfer(terminal,job,record,out,repo):
    if not transfer_metadata(record,terminal,job):raise ValueError("unsafe exact texture transfer record")
    path=out/name(terminal,job);lane.dump(path,record)
    lane.gh("release","upload",lane.TAG,str(path),"--repo",repo)
    a=lane.release_inventory(repo).get(path.name,{})
    if a.get("state")!="uploaded" or a.get("size")!=path.stat().st_size or a.get("digest")!="sha256:"+sha(path):raise ValueError("texture transfer durable publication mismatch")
    return path.name

def intake(terminal,job,inventory,folder,repo):
    """Fresh exact proof receipt and both retained logs; no new asset creation."""
    n=name(terminal,job)
    if n not in inventory:return None
    p=folder/"motion_recheck.json";d=visual.remote_json(repo,inventory[n],p)
    if d.get("schema")==TRANSFER_SCHEMA:
        if not transfer_metadata(d,terminal,job):raise ValueError("invalid existing texture transfer")
        base=folder/"motion_baseline";t,j,m,status=fetch_baseline(base,inventory,repo)
        if status!="BASELINE_MOTION_PROOF_VERIFIED" or not validate_technical(d,terminal,job,folder):raise ValueError("exact texture transfer proof mismatch")
        return d
    if not validate(d,terminal,job) or any(not lane.matches_remote(inventory.get(f["name"],{}),f) for f in d["artifacts"]):raise ValueError("invalid existing exact recheck")
    for f in d["artifacts"]:
        visual.download(repo,f,inventory[f["name"]],folder/f["name"])
    if not validate(d,terminal,job,folder):raise ValueError("exact remote recheck log proof mismatch")
    return d
def prepare(plan_path,out,repo):
    doc=lane.plan_read(plan_path);out=lane.external(out);out.mkdir(exist_ok=False)
    rows=[r for r in doc["rows"] if r["species"]=="dolphin" and r["source_sha256"]==SOURCE]
    decision={"status":"NO_EXACT_DOLPHIN_RECHECK_SOURCE"}
    jobs=[]
    if len(rows)==1:
        row=rows[0];inventory=lane.release_inventory(repo)
        if row["terminal_name"] in inventory:
            try:
                t=visual.remote_json(repo,inventory[row["terminal_name"]],out/"terminal.json")
                if not lane.terminal_valid(row,out/"terminal.json"):raise ValueError("native terminal identity mismatch")
                a=next(f for f in t["artifacts"] if f["sha256"]==t["job_receipt_sha256"])
                visual.download(repo,a,inventory[a["name"]],out/"job.json");j=native.read_json(out/"job.json")
                if sha(out/"job.json")!=t["job_receipt_sha256"]:raise ValueError("exact job receipt changed")
                n=name(t,j)
                if n in inventory:
                    old=visual.remote_json(repo,inventory[n],out/"motion_recheck.json")
                    if old.get("status")=="HOLD" and old.get("identity")==identity(t,j) and old.get("key")==key(t,j) and old.get("production_activation") is False and old.get("visual_approval") is False:
                        decision={"status":"SKIP_PERSISTED_EXACT_MOTION_HOLD"}
                    elif transfer_metadata(old,t,j):
                        decision={"status":"SKIP_PERSISTED_EXACT_TEXTURE_MOTION_TRANSFER"}
                    elif validate(old,t,j) and all(lane.matches_remote(inventory.get(f["name"],{}),f) for f in old["artifacts"]):
                        decision={"status":"SKIP_PERSISTED_EXACT_MOTION_PASS"}
                    else:decision={"status":"HOLD_INVALID_EXISTING_MOTION_RECEIPT"}
                else:
                    total=0
                    for lod,digest in identity(t,j)["candidate_sha256s"].items():
                        f=next(f for f in t["artifacts"] if f["sha256"]==digest and f["name"].endswith(".glb"))
                        if total+f["bytes"]>5*1024*1024:raise ValueError("recheck candidate intake cap")
                        visual.download(repo,f,inventory[f["name"]],out/(lod+".glb"));total+=f["bytes"]
                    pending=True
                    if identity(t,j)["candidate_sha256s"]!=CANDIDATES:
                        base=out/"motion_baseline";bt,bj,bm,status=fetch_baseline(base,inventory,repo)
                        if status=="BASELINE_MOTION_PROOF_VERIFIED":
                            try:
                                transfer=actual_transfer(t,j,bt,bj,bm,out,base)
                                decision={"status":"TRANSFERRED_EXACT_TEXTURE_ONLY_MOTION_PROOF","record":persist_transfer(t,j,transfer,out,repo)};pending=False
                            except ValueError as e:
                                decision={"status":"PENDING_EXACT_DOLPHIN_RECHECK","reason":"TEXTURE_TRANSFER_COMPARISON_FAILED: "+str(e)[:150]}
                        elif status=="BASELINE_MOTION_PROOF_PENDING":
                            decision={"status":"HOLD_BASELINE_MOTION_PROOF_PENDING"};pending=False
                    if pending:
                        jobs=[{"row":row,"key":key(t,j),"terminal_sha256":sha(out/"terminal.json"),"job_sha256":sha(out/"job.json")}]
                        decision={"status":"PENDING_EXACT_DOLPHIN_RECHECK"}
            except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:decision={"status":"HOLD","reason":str(e)[:200]}
    lane.dump(out/"plan.json",{"schema":PLAN,"source_commit":doc["source_commit"],"jobs":jobs})
    return {"pending":len(jobs),"decision":decision,"production_activation":False}
def read_plan(p):
    d=native.read_json(p)
    if d.get("schema")!=PLAN or d.get("source_commit")!=lane.git("rev-parse","HEAD") or len(d.get("jobs",[]))!=1:raise ValueError("motion recheck plan mismatch")
    x=d["jobs"][0];folder=p.parent;t=native.read_json(folder/"terminal.json");j=native.read_json(folder/"job.json")
    if sha(folder/"terminal.json")!=x["terminal_sha256"] or sha(folder/"job.json")!=x["job_sha256"] or sha(folder/"job.json")!=t["job_receipt_sha256"] or not lane.terminal_valid(x["row"],folder/"terminal.json") or x["key"]!=key(t,j):raise ValueError("motion recheck exact lineage changed")
    for lod,digest in identity(t,j)["candidate_sha256s"].items():
        p0=folder/(lod+".glb")
        actual_candidate(p0,lod,digest)
    return x,t,j
def run(plan_path,out):
    x,t,j=read_plan(plan_path);out=lane.external(out);out.mkdir(exist_ok=False);folder=plan_path.parent
    engine=Path(os.environ.get("VIBE_GODOT43_BIN","/invalid"))
    if not engine.is_file() or sha(engine)!=lane.TARGET43 or not shutil.which("xvfb-run"):raise RuntimeError("exact existing visible native runner unavailable")
    work=out/"fixture";work.mkdir();shutil.copyfile(PROBE,work/"probe.gd")
    (work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Exact dolphin native motion recheck"\n[display]\nwindow/size/viewport_width=128\nwindow/size/viewport_height=128\nwindow/vsync/vsync_mode=0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")};env["LIBGL_ALWAYS_SOFTWARE"]="1"
    proofs=[];artifacts=[];reason=None
    for lod in ("pc","mobile"):
        call=[shutil.which("xvfb-run"),"-a","-s","-screen 0 1024x768x24",str(engine),"--path",str(work),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","128x128","--script","res://probe.gd","--",str(folder/(lod+".glb"))]
        try:r=subprocess.run(call,env=env,capture_output=True,text=True,timeout=60)
        except subprocess.TimeoutExpired:raise RuntimeError("transient motion recheck timeout; no immutable result")
        raw=r.stdout+"\n"+r.stderr
        if "xvfb-run: error" in raw:raise RuntimeError("transient Xvfb unavailable")
        log=work/(lod+".log");log.write_text(raw)
        if log.stat().st_size>262144:raise ValueError("motion proof log cap")
        a=lane.collect_blob(out,log,sha(log),"native_motion_recheck",lod);artifacts.append(a)
        try:
            if r.returncode!=0:raise ValueError("visible native probe exit failure")
            m=payload(raw,lod);proofs.append({"lod":lod,"candidate_sha256":identity(t,j)["candidate_sha256s"][lod],"exit_code":r.returncode,"log_sha256":a["sha256"],"metrics":m})
        except ValueError as e:reason=str(e)
    doc={"schema":SCHEMA,"key":key(t,j),"identity":identity(t,j),"status":"HOLD" if reason else "NATIVE43_TECHNICAL_MOTION_PASS","reason":reason,
        "native_renderer_context_verified":not bool(reason),"visual_frame_verified":False,"visual_approval":False,"production_activation":False,"proofs":proofs,"artifacts":artifacts}
    if not reason and not validate(doc,t,j,out):raise ValueError("independent motion receipt rejected")
    lane.dump(out/name(t,j),doc)
    return {"status":doc["status"],"key":doc["key"],"reason":reason,"production_activation":False}
def upload(plan_path,out,repo):
    x,t,j=read_plan(plan_path);p=out/name(t,j);d=native.read_json(p)
    if d.get("status") not in ("HOLD","NATIVE43_TECHNICAL_MOTION_PASS") or d.get("identity")!=identity(t,j) or d.get("key")!=key(t,j) or d.get("production_activation") is not False or d.get("visual_approval") is not False or len(d.get("artifacts",[]))!=2:raise ValueError("unsafe motion proof terminal")
    if d["status"]=="NATIVE43_TECHNICAL_MOTION_PASS" and not validate(d,t,j,out):raise ValueError("invalid positive motion proof")
    assets=lane.release_inventory(repo);pending=[]
    for a in d["artifacts"]:
        f=out/a["name"]
        if f.is_symlink() or not f.is_file() or f.stat().st_size!=a["bytes"] or sha(f)!=a["sha256"] or not lane.BLOB.fullmatch(a["name"]):raise ValueError("changed motion proof bytes")
        if a["name"] in assets:
            if not lane.matches_remote(assets[a["name"]],a):raise ValueError("immutable motion log collision")
        else:pending.append(f)
    if pending:lane.gh("release","upload",lane.TAG,*map(str,pending),"--repo",repo)
    assets=lane.release_inventory(repo)
    if any(not lane.matches_remote(assets.get(a["name"],{}),a) for a in d["artifacts"]):raise ValueError("motion proof upload mismatch")
    prior=assets.get(p.name)
    if prior is None:lane.gh("release","upload",lane.TAG,str(p),"--repo",repo)
    final=lane.release_inventory(repo).get(p.name,{})
    if final.get("state")!="uploaded" or final.get("size")!=p.stat().st_size or final.get("digest")!="sha256:"+sha(p):raise ValueError("motion terminal upload mismatch")
    return {"record":p.name,"status":d["status"],"production_activation":False}
def main():
    q=argparse.ArgumentParser();sub=q.add_subparsers(dest="mode",required=True)
    for mode in ("prepare","run","upload"):
        p=sub.add_parser(mode);p.add_argument("--plan",type=Path,required=True);p.add_argument("--out",type=Path,required=True)
        if mode!="run":p.add_argument("--repo",required=True)
    a=q.parse_args();result=prepare(a.plan,a.out,a.repo) if a.mode=="prepare" else run(a.plan,a.out) if a.mode=="run" else upload(a.plan,a.out,a.repo)
    print(json.dumps(result,sort_keys=True))
if __name__=="__main__":main()
