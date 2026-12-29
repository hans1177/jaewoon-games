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
def sha(p):return native.digest(p)
def identity(terminal,job):
    if (terminal.get("species")!="dolphin" or terminal.get("source_sha256")!=SOURCE or terminal.get("status")!="REVIEW_HOLD"
        or job.get("reference_sha256")!=SOURCE or job.get("source_commit")!=terminal.get("source_commit")
        or job.get("status")!="REVIEW_HOLD" or job.get("native_43_motion_proof",{}).get("status")!="NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD"
        or job["native_43_motion_proof"].get("engine_sha256")!=lane.TARGET43 or job.get("technical_motion_verified") is not True
        or any(x.get(k) is not False for x in (terminal,job) for k in ("production_activation","visual_approval"))):
        raise ValueError("not exact proven dummy-render dolphin lineage")
    rows={x["lod"]:x for x in job["outputs"] if x.get("candidate","").endswith(".glb")}
    if set(rows)!=set(CANDIDATES) or any(rows[lod].get("sha256")!=digest or digest not in terminal["candidate_sha256s"] or rows[lod].get("triangles")!=TRIS[lod] or rows[lod].get("joints")!=13 or tuple(rows[lod].get("clips",[]))!=CLIPS for lod,digest in CANDIDATES.items()):
        raise ValueError("exact candidate identities changed")
    return {"native_key":terminal["key"],"source_sha256":SOURCE,"native_job_receipt_sha256":terminal["job_receipt_sha256"],"candidate_sha256s":CANDIDATES,
            "engine_sha256":lane.TARGET43,"probe_sha256":sha(PROBE),"implementation_sha256":sha(Path(__file__))}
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
            if (x.get("candidate_sha256")!=CANDIDATES[lod] or x.get("exit_code")!=0 or x.get("log_sha256")!=a["sha256"] or a.get("kind")!="native_motion_recheck"
                or a["name"]!="vibe-native-blob-"+a["sha256"]+".log" or not lane.HEX.fullmatch(a["sha256"]) or not 0<a["bytes"]<=262144
                or x.get("metrics",{}).get("failures")!=0):return False
            if artifact_dir is not None:
                p=Path(artifact_dir)/a["name"]
                if p.is_symlink() or not p.is_file() or p.stat().st_size!=a["bytes"] or sha(p)!=a["sha256"] or payload(p.read_text(),lod)!=x["metrics"]:return False
        return True
    except (ValueError,OSError,KeyError,TypeError,StopIteration):return False
def intake(terminal,job,inventory,folder,repo):
    """Fresh exact proof receipt and both retained logs; no new asset creation."""
    n=name(terminal,job)
    if n not in inventory:return None
    p=folder/"motion_recheck.json";d=visual.remote_json(repo,inventory[n],p)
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
                    elif validate(old,t,j) and all(lane.matches_remote(inventory.get(f["name"],{}),f) for f in old["artifacts"]):
                        decision={"status":"SKIP_PERSISTED_EXACT_MOTION_PASS"}
                    else:decision={"status":"HOLD_INVALID_EXISTING_MOTION_RECEIPT"}
                else:
                    total=0
                    for lod,digest in CANDIDATES.items():
                        f=next(f for f in t["artifacts"] if f["sha256"]==digest and f["name"].endswith(".glb"))
                        if total+f["bytes"]>5*1024*1024:raise ValueError("recheck candidate intake cap")
                        visual.download(repo,f,inventory[f["name"]],out/(lod+".glb"));total+=f["bytes"]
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
    for lod,digest in CANDIDATES.items():
        p0=folder/(lod+".glb")
        if p0.is_symlink() or sha(p0)!=digest:raise ValueError("motion recheck candidate changed")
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
            m=payload(raw,lod);proofs.append({"lod":lod,"candidate_sha256":CANDIDATES[lod],"exit_code":r.returncode,"log_sha256":a["sha256"],"metrics":m})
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
