#!/usr/bin/env python3
"""Retain the already-produced dockhand geometry review as an immutable compact patch.
Not a body-fit approval, material adoption, new bake, or live game asset. Only
existing release transport and exact committed inputs are used.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess

import vibe_native_job as native
import vibe_outfit_stage as outfit
import vibe_native_source_lane as lane

KIND="compact_role_position_review"
SCHEMA="sea-ledger-vibe-compact-role-position-terminal-v1"
ROLE="m_dockhand"
BODY="assets/people/human_m.glb"
GARMENT="assets/people/dockhand_concept_m.glb"
ROUTE="scripts/human.gd"
OBS="tools/people/fit/dockhand_interlayer_fit_observation.json"
PATCH="tools/people/fit/dockhand_interlayer_position_patch.json"
ME="tools/vibe_layer_fit_retention.py"
RECIPE="tools/people/garment_layer_fit.py"
FIT="tools/people/garment_fit.py"
CAPTURE="tools/people/fit_pose_capture_dockhand.gd"
BODY_SHA="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661"
GARMENT_SHA="392e06494867eb8e478217f1aaae585fd77c61fb2d6396fe81126260f0238685"
CANDIDATE_SHA="cbf3f3d77bc7fc8a04e5e50b0030d878d92113922dfd8ec59bd10c27b0e13eab"
POSE_SHA="31edf58aefcf9286a451b82c32c7341447f32ecf26f9d8e11f2da15f671c19ea"
PATCH_SHA="d4c6bdba3d5c9794a472caaf87cd6268c6763ecb15342dd6baad0b2930e115e3"
ROUTE_BLOB="cd57c0313f7fae74ee3b59a58f1665c88b47dc8c"
HEX=re.compile(r"^[0-9a-f]{64}$")
COMMIT=re.compile(r"^[0-9a-f]{40}$")

def sha(b): return hashlib.sha256(b).hexdigest()
def encode(d): return (json.dumps(d,sort_keys=True,separators=(",",":"),ensure_ascii=False)+"\n").encode()
def require(cond,reason):
    if not cond:raise ValueError(reason)

def reconstruct(source,patch):
    """Exact in-memory byte reconstruction, never regenerate/simplify a mesh."""
    require(sha(source)==GARMENT_SHA and patch.get("schema")=="sea-ledger-dockhand-position-patch-v1","position source revision changed")
    require(patch.get("profile")=="male_dockhand" and patch.get("outer")=="dockhand_vest" and patch.get("under")=="dockhand_shirt"
            and patch.get("source_sha256")==GARMENT_SHA and patch.get("candidate_sha256")==CANDIDATE_SHA
            and patch.get("position_accessor")==16 and patch.get("byte_offset_bin")==436144 and patch.get("position_bytes")==12612
            and patch.get("changed_buffer_bytes")==5075 and patch.get("visual_approval") is False and patch.get("production_activation") is False,"invalid position patch identity")
    magic,version,total=struct.unpack_from("<4sII",source,0)
    require(magic==b"glTF" and version==2 and total==len(source),"invalid source GLB")
    n,kind=struct.unpack_from("<I4s",source,12)
    require(kind==b"JSON","invalid source JSON")
    j=json.loads(source[20:20+n]);bsize,bkind=struct.unpack_from("<I4s",source,20+n)
    require(bkind==b"BIN\0" and 28+n+bsize==len(source),"invalid source BIN")
    dest=bytearray(source[28+n:])
    node=next((x for x in j["nodes"] if x.get("name")=="dockhand_vest"),None)
    require(node is not None,"exact vest mesh absent")
    mesh=j["meshes"][node["mesh"]];require(len(mesh["primitives"])==1 and mesh["primitives"][0]["attributes"]["POSITION"]==16,"exact position accessor changed")
    a=j["accessors"][16];v=j["bufferViews"][a["bufferView"]]
    require(a["componentType"]==5126 and a["type"]=="VEC3" and a["count"]==1051 and "sparse" not in a
            and v.get("byteStride",12)==12 and a.get("byteOffset",0)+v.get("byteOffset",0)==436144
            and sum(p.get("bufferView")==a["bufferView"] for p in j["accessors"])==1,"unsupported position buffer")
    off=436144;size=12612;prior=bytes(dest[off:off+size]);new=base64.b64decode(patch["after_position_base64"],validate=True)
    require(len(new)==size and sha(prior)==patch["before_sha256"] and sha(new)==patch["after_sha256"] and sum(x!=y for x,y in zip(prior,new))==5075,"position patch bytes mismatch")
    dest[off:off+size]=new
    a["min"]=patch["min"];a["max"]=patch["max"]
    js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*((-len(js))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(dest))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(dest),b"BIN\0")+dest
    require(sha(result)==CANDIDATE_SHA,"exact reconstructed candidate digest changed")
    return len(result)

def identity(commit):
    paths={BODY,GARMENT,ROUTE,OBS,PATCH,ME,RECIPE,FIT,CAPTURE}
    inputs=outfit._committed_sources(commit,paths,paths)
    require(inputs[BODY]==BODY_SHA and inputs[GARMENT]==GARMENT_SHA and inputs[PATCH]==PATCH_SHA
            and outfit._blob((native.GAME/ROUTE).read_bytes())==ROUTE_BLOB,"exact original rig or active route changed")
    obs=native.read_json(native.GAME/OBS)
    require(obs.get("status")=="HOLD_REVIEW_ONLY" and obs.get("profile")=="male_dockhand" and obs.get("source_sha256")==BODY_SHA
            and obs.get("garment_sha256")==GARMENT_SHA and obs.get("candidate_sha256")==CANDIDATE_SHA and obs.get("pose_sha256")==POSE_SHA
            and obs.get("pose_count")==48 and obs.get("actual_native_bones")==69 and obs.get("sample_count")==36768
            and obs.get("old_negative2mm")==2421 and obs.get("new_negative2mm")==1702
            and obs.get("old_excess20mm")==1144 and obs.get("new_excess20mm")==0 and obs.get("new_negative_samples")==0 and obs.get("new_excess_samples")==0
            and obs.get("max_offset",1)<=.004001 and obs.get("native_original_and_candidate_pose_bytes_equal") is True
            and obs.get("reproduction_candidate_bytes_equal") is True and obs.get("tampered_pose_refused") is True
            and obs.get("all_other_glb_bin_bytes_equal") is True and obs.get("lower_body_fit_not_claimed") is True
            and obs.get("visual_approval") is False and obs.get("production_activation") is False,"exact native observation changed")
    scope={"kind":KIND,"role":ROLE,"source_files":inputs}
    return {"kind":KIND,"role":ROLE,"piece":"dockhand_vest","under":"dockhand_shirt",
            "runtime_path":"res://"+GARMENT,"runtime_sha256":GARMENT_SHA,"rig_sha256":BODY_SHA,
            "candidate_sha256":CANDIDATE_SHA,"candidate_bytes":2150192,"pose_sha256":POSE_SHA,
            "patch_sha256":inputs[PATCH],"observation_sha256":inputs[OBS],"source_files":inputs,
            "slot_scope_sha256":sha(encode(scope))}
def marker(i):return "vibe-native-role-"+i["slot_scope_sha256"]+".json"
def job_bytes(i,commit):
    require(COMMIT.fullmatch(commit) is not None,"exact commit required")
    return encode({"schema":"sea-ledger-vibe-position-reconstruction-receipt-v1","source_commit":commit,"identity":i,
                   "status":"REVIEW_HOLD","stage_only":True,"prior_native_pose_proof_retained":True,
                   "reconstructed_exact_candidate":True,"new_native_render":False,"native_render_verified":False,
                   "visual_approval":False,"production_activation":False})
def record_valid(i,r):
    try:
        if r.get("schema")!=SCHEMA or r.get("status")!="REVIEW_HOLD" or r.get("stage_only") is not True:return False
        if any(r.get(k)!=v for k,v in i.items()) or any(r.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation")):return False
        jsha=sha(job_bytes(i,r["source_commit"]))
        if r.get("job_receipt_sha256")!=jsha:return False
        files=r["artifacts"]
        expected={"position_patch":(i["patch_sha256"],PATCH),"profile_receipt":(i["observation_sha256"],OBS),"job_receipt":(jsha,"position_reconstruction_receipt.json")}
        if len(files)!=3 or set(f["kind"] for f in files)!=set(expected):return False
        for f in files:
            h,rel=expected[f["kind"]]
            if f.get("sha256")!=h or f.get("source_artifact")!=rel or f.get("name")!="vibe-native-blob-"+h+".json" or not 0<f["bytes"]<=65536:return False
        return lane.manifest_valid({**r,"candidate_sha256s":[i["patch_sha256"]]})
    except (ValueError,TypeError,KeyError):return False

def prior(i,assets,repo):
    item=assets.get(marker(i))
    if not item:return None
    try:
        require(item.get("state")=="uploaded" and 0<item["size"]<=16384,"position terminal metadata")
        raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
        require(len(raw)==item["size"] and "sha256:"+sha(raw)==item["digest"],"position terminal bytes changed")
        r=json.loads(raw)
        require(record_valid(i,r) and all(lane.matches_remote(assets.get(f["name"],{}),f) for f in r["artifacts"]),"position terminal/artifact mismatch")
        return {"role":ROLE,"kind":KIND,"status":"SKIP_PERSISTED_EXACT_POSITION_REVIEW","terminal":marker(i)}
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        return {"role":ROLE,"kind":KIND,"status":"HOLD_INVALID_POSITION_TERMINAL","reason":str(e)[:180]}

def retain(out,repo,commit):
    # Remove tokens even for source proof. No producer is invoked and no native
    # candidate is written: only the immutable already-proven compact patch.
    secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
    try:i=identity(commit)
    finally:os.environ.update(secrets)
    assets=lane.release_inventory(repo)
    found=prior(i,assets,repo)
    if found:return found
    # Existing exact durable terminal skips even in-memory reconstruction. Only a
    # genuinely new scope reaches this one bounded source verification.
    secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
    try:require(reconstruct((native.GAME/GARMENT).read_bytes(),native.read_json(native.GAME/PATCH))==i["candidate_bytes"],"candidate size changed")
    finally:os.environ.update(secrets)
    folder=out/"dockhand_position_review";folder.mkdir()
    job=folder/"position_reconstruction_receipt.json";job.write_bytes(job_bytes(i,commit))
    proof=folder/"publish";proof.mkdir()
    jsha=sha(job.read_bytes())
    files=[lane.collect_blob(proof,native.GAME/PATCH,i["patch_sha256"],"position_patch",PATCH),
           lane.collect_blob(proof,native.GAME/OBS,i["observation_sha256"],"profile_receipt",OBS),
           lane.collect_blob(proof,job,jsha,"job_receipt",job.name)]
    r={"schema":SCHEMA,**i,"source_commit":commit,"status":"REVIEW_HOLD","stage_only":True,
       "artifacts":files,"job_receipt_sha256":jsha,"native_render_verified":False,"visual_approval":False,"production_activation":False}
    require(record_valid(i,r),"invalid position terminal")
    new=[]
    for f in files:
        present=assets.get(f["name"])
        if present:require(lane.matches_remote(present,f),"immutable position artifact conflict")
        else:new.append(proof/f["name"])
    if new:lane.gh("release","upload",lane.TAG,*map(str,new),"--repo",repo)
    assets=lane.release_inventory(repo)
    require(all(lane.matches_remote(assets.get(f["name"],{}),f) for f in files),"position artifact upload not verified")
    mark=proof/marker(i);lane.dump(mark,r)
    require(mark.name not in assets,"unexpected immutable position terminal")
    lane.gh("release","upload",lane.TAG,str(mark),"--repo",repo)
    require((prior(i,lane.release_inventory(repo),repo) or {}).get("status")=="SKIP_PERSISTED_EXACT_POSITION_REVIEW","position terminal upload not verified")
    return {"role":ROLE,"kind":KIND,"status":"ROLE_POSITION_REVIEW_HOLD_PERSISTED","terminal":mark.name,"patch_bytes":files[0]["bytes"],"candidate_sha256":CANDIDATE_SHA}
