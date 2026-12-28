#!/usr/bin/env python3
"""Opt-in bounded local Sea Ledger native capture -> existing Vibe manager cycles."""
import argparse
import collections
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time
import uuid
import vibe_active_stage as active
import vibe_native_batch as batch
import vibe_native_job as native

SCHEMA="sea-ledger-godot-vibe-run-v1"

def write_json(path,value):
    with path.open("x",encoding="utf-8") as f:
        f.write(json.dumps(value,ensure_ascii=False,indent=2,sort_keys=True)+"\n")

def stop_owned(process):
    if process.poll() is not None:return
    if os.name=="nt":
        subprocess.run(["taskkill","/PID",str(process.pid),"/T","/F"],capture_output=True,timeout=10,check=False)
    else:
        try:os.killpg(process.pid,signal.SIGTERM)
        except ProcessLookupError:pass
    try:process.wait(timeout=8)
    except subprocess.TimeoutExpired:
        if os.name!="nt":
            try:os.killpg(process.pid,signal.SIGKILL)
            except ProcessLookupError:pass
        process.wait(timeout=8)

def measured(command,cwd,log,env=None,deadline=None):
    """Real elapsed and optional sampled tree RSS; RSS sum includes shared pages."""
    try:import psutil
    except ImportError:psutil=None
    start=time.monotonic();peak=None;samples=0;expired=False
    with log.open("x",encoding="utf-8") as stream:
        process=subprocess.Popen([str(x) for x in command],cwd=cwd,env=env,stdout=stream,stderr=subprocess.STDOUT,
                                 start_new_session=os.name!="nt",creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name=="nt" else 0)
        try:
            while process.poll() is None:
                if psutil:
                    try:
                        p=psutil.Process(process.pid);rss=0
                        for node in [p]+p.children(recursive=True):
                            try:rss+=node.memory_info().rss
                            except (psutil.NoSuchProcess,psutil.AccessDenied):pass
                        peak=max(peak or 0,rss);samples+=1
                    except (psutil.NoSuchProcess,psutil.AccessDenied):pass
                if deadline and time.monotonic()-start>deadline:
                    expired=True;stop_owned(process);break
                time.sleep(.25)
        except KeyboardInterrupt:
            stop_owned(process);raise
    return {"exit_code":process.returncode,"elapsed_seconds":round(time.monotonic()-start,3),"timed_out":expired,
            "peak_sampled_tree_rss_bytes":peak,"rss_samples":samples,"memory_note":"sampled process-tree RSS sum, not unique memory or GPU RAM",
            "log":log.name}

def observed_info(receipt):
    rows=[x for x in receipt.get("assets",[]) if isinstance(x,dict)]
    return {"capture_mode":receipt.get("capture_mode"),"capture_context":receipt.get("capture_context"),
            "main_scene":receipt.get("main_scene"),"engine":receipt.get("engine"),"finish_reason":receipt.get("finish_reason"),
            "samples":receipt.get("samples",0),"slots":len(rows),"raw_observed_bytes":sum(int(r.get("bytes",0)) for r in rows),
            "source_surfaces":sum(len(m.get("source_surfaces",[])) for r in rows for m in r.get("meshes",{}).values()),
            "unattributed_visible_mesh_samples":receipt.get("unattributed_visible_mesh_samples",0)}

def batch_metrics(history,offset):
    events=batch.history_read(history/"history.jsonl")[offset:]
    completed=[e for e in events if e.get("event")=="completed"]
    points=[];jobs=[];reused=0
    for e in events:
        if e.get("status","").startswith("DUPLICATE_VERIFIED"):reused+=1
    for e in completed:
        a=float(e["began_unix"]);b=float(e["finished_unix"])
        points.extend([(a,1),(b,-1)])
        stage,r=batch.event_receipt(history,e)
        outputs=[{k:x[k] for k in ("sha256","bytes","triangles","joints","clips") if k in x} for x in r.get("outputs",[])]
        if r.get("recipe","").endswith("vibe_active_stage.py") and r.get("stage_manifest"):
            m=native.within(stage,r["stage_manifest"])
            if native.digest(m)==r.get("stage_manifest_sha256"):
                for row in native.read_json(m).get("rows",[]):
                    if not row.get("candidate"):continue
                    model=native.within(m.parent,row["candidate"])
                    item={"sha256":native.digest(model),"bytes":model.stat().st_size,"geometry_rig_animation_unchanged":row.get("geometry_rig_animation_unchanged"),"operations":row.get("operations",[])}
                    try:item["triangles"]=native.actual_glb(model)["triangles"]
                    except (ValueError,KeyError,TypeError,OSError,IndexError):item["mesh_measurement"]="unsupported by existing analyzer"
                    outputs.append(item)
        jobs.append({"key":e["key"],"status":r["status"],"elapsed_seconds":round(max(0,b-a),3),"reason":r.get("reason"),
                     "outputs":outputs,"visual_approval":False,"production_activation":False,
                     "material_counts":r.get("counts"),"job_receipt_sha256":e["job_receipt_sha256"]})
    running=peak=0
    for _,delta in sorted(points,key=lambda x:(x[0],x[1])):
        running+=delta;peak=max(peak,running)
    return {"actual_completed_jobs":len(jobs),"history_duplicate_events":reused,"actual_peak_worker_overlap":peak,
            "sum_job_seconds":round(sum(j["elapsed_seconds"] for j in jobs),3),"jobs":jobs}

def retryable(result):
    for r in result.get("rows",[]):
        if r.get("status")=="DEFERRED_NEXT_CYCLE":return True
        limit=1 if r.get("recipe")=="active_fish" else 2
        if r.get("status")=="HOLD" and r.get("recipe_id") and 0<int(r.get("attempts",0))<limit and r.get("reason")=="no verified candidate or NO_CHANGE; see immutable batch history":return True
    return False

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--history-dir",type=Path,required=True)
    p.add_argument("--godot",type=Path,help="exact Godot 4.3 installed executable for native capture")
    p.add_argument("--receipt",type=Path,help="consume an existing finalized actual interactive capture instead of starting a game")
    p.add_argument("--review-scenario",choices=("port","fish-deck","fish-haul"),help="existing native debug scene, explicitly not eligible for active processing")
    p.add_argument("--seconds",type=int,default=120)
    p.add_argument("--quality",choices=("low","high"),help="explicit existing game quality; default unchanged")
    p.add_argument("--window",choices=("pc","mobile-preview"),help="optional window size, not a physical device")
    p.add_argument("--workers",type=int,default=2)
    p.add_argument("--max-slots",type=int,default=8)
    p.add_argument("--timeout",type=int,default=120)
    p.add_argument("--cycles",type=int,default=2)
    p.add_argument("--interval",type=int,default=15)
    p.add_argument("--soft-normal-review",action="store_true")
    p.add_argument("--fish-references",type=Path)
    p.add_argument("--capture-only",action="store_true")
    p.add_argument("--dry",action="store_true",help="only manager inventory; never process")
    a=p.parse_args();history=a.history_dir.resolve()
    if history.is_relative_to(native.ROOT.resolve()) or not 1<=a.seconds<=900 or not 1<=a.workers<=4 or not 1<=a.max_slots<=64 or not 1<=a.timeout<=900 or not 1<=a.cycles<=12 or not 15<=a.interval<=300:
        raise SystemExit("external history and bounded duration/workers/slots/timeout/cycles/interval required")
    if bool(a.receipt)==bool(a.godot) or (a.review_scenario and a.receipt):raise SystemExit("choose exactly one Godot capture or existing receipt")
    commit=subprocess.check_output(["git","-C",str(native.ROOT),"rev-parse","HEAD"],text=True).strip()
    observer=native.GAME/"tools/vibe_active_capture.gd"
    if not active.tracked(commit,"godot-games/sea-ledger/tools/vibe_active_capture.gd",observer.read_bytes()):
        raise SystemExit("HOLD: active observer differs from committed source")
    if subprocess.check_output(["git","-C",str(native.ROOT),"diff","--name-only","HEAD","--","godot-games/sea-ledger/scripts","godot-games/sea-ledger/scenes","godot-games/sea-ledger/data","godot-games/sea-ledger/assets"],text=True).strip():
        raise SystemExit("HOLD: capture source modified; use exact committed game")
    run=history/"sessions"/uuid.uuid4().hex;run.mkdir(parents=True)
    capture=run/"active_capture.json"
    result={"schema":SCHEMA,"source_commit":commit,"production_activation":False,"visual_approval":False,"cycles":[]}
    if a.godot:
        engine=a.godot.resolve()
        if not engine.is_file():raise SystemExit("Godot executable missing")
        version=subprocess.check_output([str(engine),"--version"],text=True,timeout=10).strip()
        if not version.startswith("4.3"):raise SystemExit("exact Godot 4.3 required")
        profile=run/"disposable_profile";profile.mkdir()
        env=os.environ.copy()
        for name,folder in [("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache"),("APPDATA","appdata"),("LOCALAPPDATA","localappdata"),("HOME","home"),("USERPROFILE","home")]:
            loc=profile/folder;loc.mkdir(exist_ok=True);env[name]=str(loc)
        args=[engine,"--path",native.GAME,"--audio-driver","Dummy"]
        if a.window:args+=["--resolution","1280x720" if a.window=="pc" else "800x360","--windowed"]
        args+=["--script","res://tools/vibe_active_capture.gd","--",
               "--source-commit="+commit,"--active-use-receipt="+str(capture),"--active-use-seconds="+str(a.seconds)]
        if a.quality:args+=["--quality="+a.quality]
        result.update(requested_quality=a.quality,window_profile=a.window)
        if a.review_scenario:
            args+=["--shot="+str(run/"existing_scene.png")]
            args+=["--shot-port"] if a.review_scenario=="port" else ["--shot-ui="+("fish_deck" if a.review_scenario=="fish-deck" else "fish_haul")]
        result["capture_execution"]=measured(args,native.GAME,run/"native_capture.log",env,a.seconds+120)
        result["engine"]=version
    else:
        capture.write_bytes(a.receipt.read_bytes())
        result["capture_execution"]={"source":"existing receipt, no new game started"}
    if not capture.is_file():
        result.update(status="HOLD_NO_CAPTURE");write_json(run/"run_receipt.json",result);print(json.dumps(result));return
    try:
        receipt=native.read_json(capture);result["observation"]=observed_info(receipt);result["capture_sha256"]=native.digest(capture)
    except (ValueError,KeyError,TypeError,OSError) as e:
        result.update(status="HOLD_MALFORMED_CAPTURE",reason=str(e)[:500]);write_json(run/"run_receipt.json",result);print(json.dumps(result));return
    if a.review_scenario:
        result.update(status="NATIVE_REVIEW_SCENARIO_ONLY" if receipt.get("capture_mode")=="native_main_scenario" and result["capture_execution"]["exit_code"]==0 and not result["capture_execution"]["timed_out"] else "HOLD_CAPTURE_INCOMPLETE")
        screenshot=run/"existing_scene.png"
        if screenshot.is_file():result["review_screenshot_sha256"]=native.digest(screenshot)
    elif a.godot and (result["capture_execution"]["timed_out"] or result["capture_execution"]["exit_code"]!=0):
        result.update(status="HOLD_CAPTURE_INCOMPLETE")
    else:
        try:
            active.validate_capture(receipt,commit)
            if not receipt.get("assets"):raise ValueError("no visible active assets in capture")
            if a.capture_only:result.update(status="ACTIVE_CAPTURE_ONLY")
            else:
                result["status"]="MANAGEMENT_CYCLE"
                for i in range(a.cycles):
                    offset=len(batch.history_read(history/"history.jsonl"))
                    args=[sys.executable,native.GAME/"tools/vibe_active_manage.py","--receipt",capture,"--history-dir",history,
                          "--workers",str(a.workers),"--max-slots",str(a.max_slots),"--timeout",str(a.timeout)]
                    if a.soft_normal_review:args.append("--soft-normal-review")
                    if a.fish_references:args.extend(["--fish-references",a.fish_references.resolve()])
                    if a.dry:args.append("--dry")
                    log=run/f"manager_{i+1}.log"
                    measurement=measured(args,native.GAME,log)
                    cycle={"execution":measurement,**batch_metrics(history,offset)}
                    result["cycles"].append(cycle)
                    if measurement["exit_code"]!=0:
                        cycle["status"]="HOLD_MANAGER_REFUSED";result["status"]="HOLD_MANAGER_REFUSED";break
                    summary=json.loads(log.read_text())
                    mr=native.within(history,summary["run"]+"/result.json");m=native.read_json(mr)
                    cycle.update(result=summary["run"]+"/result.json",counts=m.get("counts",{}),capture_sha256=m.get("capture_sha256"))
                    if a.dry or not retryable(m) or i+1==a.cycles:break
                    time.sleep(a.interval)
        except (ValueError,KeyError,TypeError,OSError) as e:result.update(status="HOLD",reason=str(e)[:500])
    write_json(run/"run_receipt.json",result)
    print(json.dumps({"session":run.relative_to(history).as_posix(),"status":result["status"],"observation":result["observation"],"cycles":len(result["cycles"]),"production_activation":False},indent=2))

if __name__=="__main__":main()
