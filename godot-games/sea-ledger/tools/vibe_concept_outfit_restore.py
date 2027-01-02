#!/usr/bin/env python3
"""Restore only absent paths from the previously merged and exercised three-outfit bundle."""
import argparse, hashlib, json, os, shutil, subprocess
from pathlib import Path
import vibe_concept_outfit_queue as q

APPROVED_COMMIT="541a8b1b652d0fddbbd8589f07566dee42149753"
MANIFEST_BLOB="c33905539f3c93cdb228658b7ac5f3c822601688"
HUMAN_BLOB="cd57c0313f7fae74ee3b59a58f1665c88b47dc8c"
GAME=q.GAME
SCHEMA="sea-ledger-vibe-exact-concept-restore-v1"

def git(game,*args):
    return subprocess.check_output(["git","-C",str(game),*args],env=q.env(),stderr=subprocess.PIPE,timeout=45)
def rel(path):
    return q.PROJECT_PREFIX+path
def blob(game,ref,path):
    entries=git(game,"ls-tree","-z","--full-tree",ref,"--",rel(path)).split(b"\0")
    entries=[x for x in entries if x]
    if not entries:return None
    if len(entries)!=1:raise ValueError("ambiguous Git tree path")
    info,name=entries[0].split(b"\t",1)
    mode,kind,oid=info.decode().split(" ")
    if name.decode()!=rel(path) or mode!="100644" or kind!="blob":raise ValueError("non-regular committed path")
    return oid
def exact_current(game,path,h=None,oid=None):
    obj=blob(game,"HEAD",path);p=q.inside(game,path)
    if obj is None or not p.is_file():raise ValueError("committed source missing: "+path)
    if oid and obj!=oid:raise ValueError("approved route/manifest changed: "+path)
    if h and not q.exact(p,h):raise ValueError("source bytes changed: "+path)
    if git(game,"hash-object","--",str(p)).decode().strip()!=obj:raise ValueError("checkout differs from HEAD: "+path)
    return obj

def inventory(game):
    exact_current(game,q.PROFILE_PATH,oid=MANIFEST_BLOB)
    exact_current(game,"scripts/human.gd",oid=HUMAN_BLOB)
    m=q.load_manifest(game)
    exact_current(game,m["recipe"],h=m["recipe_sha256"])
    rows=[];paths={}
    for r in m["profiles"]:
        missing=[];conflict=[]
        try:
            for p,h in r["input_sha256"].items():exact_current(game,p,h=h)
            for p,h in r["output_sha256"].items():
                obj=blob(game,"HEAD",p);f=q.inside(game,p)
                if obj is None:
                    if f.exists() or f.is_symlink():conflict.append(p)
                    else:missing.append(p)
                else:
                    try:exact_current(game,p,h=h)
                    except (ValueError,OSError,subprocess.SubprocessError):conflict.append(p)
            if conflict:rows.append({"profile":r["profile"],"status":"HOLD_OUTPUT_CONFLICT","paths":conflict});continue
            if not missing:rows.append({"profile":r["profile"],"status":"SKIP_PRESENT_EXACT"});continue
            for p in missing:
                if p in paths:raise ValueError("duplicate output")
                paths[p]={"sha256":r["output_sha256"][p],"size":r["output_bytes"][p],"profile":r["profile"]}
            rows.append({"profile":r["profile"],"status":"MISSING_APPROVED_OUTPUT","paths":missing})
        except (ValueError,OSError,subprocess.SubprocessError) as e:
            rows.append({"profile":r["profile"],"status":"HOLD_SOURCE","reason":str(e)[:160]})
    return {"schema":SCHEMA,"approval_commit":APPROVED_COMMIT,"base_head":git(game,"rev-parse","HEAD").decode().strip(),"rows":rows,"paths":paths}
def approved_snapshot(game):
    if git(game,"rev-parse",APPROVED_COMMIT+"^{commit}").decode().strip()!=APPROVED_COMMIT:raise ValueError("exact approved Git commit unavailable")
    if blob(game,APPROVED_COMMIT,q.PROFILE_PATH)!=MANIFEST_BLOB or blob(game,APPROVED_COMMIT,"scripts/human.gd")!=HUMAN_BLOB:raise ValueError("approved snapshot route mismatch")
def approved_bytes(game,path,row):
    if not blob(game,APPROVED_COMMIT,path):raise ValueError("approved output unavailable")
    data=git(game,"show",APPROVED_COMMIT+":"+rel(path))
    if len(data)!=row["size"] or hashlib.sha256(data).hexdigest()!=row["sha256"]:raise ValueError("approved output bytes mismatch")
    return data
def stage(game,out):
    out=out.resolve();game=game.resolve()
    if out==game or game in out.parents or out.exists():raise ValueError("expected new external stage")
    result=inventory(game)
    if not result["paths"]:return {**result,"status":"NO_APPROVED_MISSING_OUTPUT"}
    approved_snapshot(game)
    out.mkdir(parents=True)
    for p,row in result["paths"].items():
        dst=q.inside(out,p);dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(approved_bytes(game,p,row))
    (out/"restore.json").write_text(json.dumps(result,sort_keys=True)+"\n")
    return {**result,"status":"STAGED_PR_ONLY"}
def materialize(game,out):
    game=game.resolve();out=out.resolve()
    if out==game or game in out.parents:raise ValueError("expected external stage")
    marker=q.inside(out,"restore.json")
    if not marker.is_file() or marker.stat().st_size>65536:raise ValueError("missing staged proof")
    prior=json.loads(marker.read_text())
    if prior.get("schema")!=SCHEMA or prior.get("approval_commit")!=APPROVED_COMMIT:raise ValueError("wrong approved proof")
    current=inventory(game);approved_snapshot(game)
    # Recompute exact missing paths against the new main. Do not accept new
    # missing paths or restored/conflicting paths after staging.
    if not current["paths"] or current["paths"]!=prior["paths"]:raise ValueError("fresh main exact restore scope has changed")
    files={}
    for path,row in current["paths"].items():
        src=q.inside(out,path);data=approved_bytes(game,path,row)
        if not src.is_file() or src.read_bytes()!=data:raise ValueError("staged approved bytes changed")
        dst=q.inside(game,path)
        if dst.exists() or dst.is_symlink() or blob(game,"HEAD",path) is not None:raise ValueError("refusing overwrite")
        files[path]=data
    # All validations before any writes; exclusive create is the final guard.
    made=[]
    try:
        for path,data in files.items():
            dst=q.inside(game,path);dst.parent.mkdir(parents=True,exist_ok=True)
            with dst.open("xb") as f:f.write(data)
            made.append(dst)
    except Exception:
        for dst in made:dst.unlink()
        raise
    return {"route":"concept_exact_restore","paths":[rel(p) for p in files],"asset_count":len(files),"approval_commit":APPROVED_COMMIT,"source_head":current["base_head"],"production_activation":False,"already_approved_byte_restoration":True}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=("inventory","stage","materialize"));p.add_argument("--stage-dir",type=Path)
    a=p.parse_args();game=GAME.resolve()
    if a.mode=="inventory":r=inventory(game)
    elif a.stage_dir is None:raise ValueError("stage-dir required")
    elif a.mode=="stage":r=stage(game,a.stage_dir)
    else:r=materialize(game,a.stage_dir)
    print(json.dumps(r,sort_keys=True))
if __name__=="__main__":main()
