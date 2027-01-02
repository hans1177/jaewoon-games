#!/usr/bin/env python3
"""Optional exact revision-152 review; retain 147 contract unchanged; no promotion."""
import argparse, collections, hashlib, itertools, json, struct, sys, zipfile
from pathlib import Path
from validate_review import check_structure, require, sha, load_glb

def glb(path):
    d=load_glb(path); b=path.read_bytes(); n=struct.unpack_from("<I",b,12)[0]; off=20+n
    size,kind=struct.unpack_from("<I4s",b,off)
    require(kind==b"BIN\0" and off+8+size==len(b),"invalid GLB BIN")
    return d,b[off+8:]

def exact(path,digest,label):
    require(path.is_file() and not path.is_symlink() and sha(path)==digest,label+" missing/hash mismatch")
    return path

def member(z,name,digest):
    require(z.namelist().count(name)==1,"missing/duplicate evidence member: "+name)
    b=z.read(name); require(hashlib.sha256(b).hexdigest()==digest,"member hash mismatch: "+name)
    return b

def inspect(profile,previous,current,folder,base_profile):
    require(profile["schema"]==1,"schema mismatch")
    exact(base_profile,profile["base_profile_sha256"],"147 structural profile")
    common=json.loads(base_profile.read_text())
    exact(previous,profile["previous_sha256"],"151 model")
    exact(current,profile["candidate_sha256"],"152 model")
    a,ab=glb(previous); b,bb=glb(current)
    common["expected_structure"]["clips"]=151
    a_structure=check_structure(a,common)
    common["expected_structure"]["clips"]=152
    b_structure=check_structure(b,common)
    for k in ("nodes","meshes","skins","materials","images","textures","scenes","samplers"):
        require(a.get(k)==b.get(k),"unexpected revision structural change: "+k)
    for k in ("accessors","bufferViews","animations"):
        require(a[k]==b[k][:len(a[k])],"prior array changed: "+k)
    require(len(b["animations"])==len(a["animations"])+1 and len(b["accessors"])==len(a["accessors"])+6 and len(b["bufferViews"])==len(a["bufferViews"])+6 and bb.startswith(ab),"not exact append-only model revision")
    old=next(c for c in a["animations"] if c["name"]==profile["previous_clip"]); new=b["animations"][-1]
    require(new["name"]==profile["candidate_clip"] and new["channels"]==old["channels"] and len(new["channels"])==49 and len(new["samplers"])==len(old["samplers"]),"revision clip channels differ")
    changed=[]
    for channel in new["channels"]:
        i=channel["sampler"]; prev=old["samplers"][i]; cur=new["samplers"][i]
        if prev!=cur:
            require({k:v for k,v in prev.items() if k!="output"}=={k:v for k,v in cur.items() if k!="output"} and cur["output"]>=len(a["accessors"]),"non-output motion mutation")
            changed.append([b["nodes"][channel["target"]["node"]]["name"],channel["target"]["path"]])
    require(changed==profile["updated_tracks"],"unexpected changed animation tracks")
    paths={k:exact(folder/e["filename"],e["sha256"],k) for k,e in profile["retained_files"].items()}
    with zipfile.ZipFile(paths["stance_archive"]) as z:
        stance=json.loads(member(z,"stance_audit_receipt.json",profile["stance_receipt_sha256"]))
    require(stance["source_sha256"]==profile["previous_sha256"] and stance["result_sha256"]==profile["candidate_sha256"] and stance["source_clip"]==old["name"] and stance["result_clip"]==new["name"],"stance is for different revision")
    require(stance["native_prior_151_clips_exact"] and stance["native_34_mesh_arrays_exact"] and stance["native_51_joints_exact"] and stance["native_pose_delta"]==0 and stance["native_rest_delta"]==0,"stance prior evidence mismatch")
    with zipfile.ZipFile(paths["auto_archive"]) as z:
        members={n:member(z,n,h) for n,h in profile["auto_archive_members"].items()}
    summary=json.loads(paths["auto_summary"].read_text()); require(paths["auto_summary"].read_bytes()==members["auto-cycle-summary.json"],"summary not exact archived evidence")
    runtime=json.loads(members["native-auto-cycle-final151.json"]);mesh=json.loads(members["native-final151-exact-mesh-proof.json"])
    require(summary["source151_sha256"]==mesh["source_sha256"]==profile["previous_sha256"],"auto controller proof must be exact previous151, not latest152")
    require(runtime["source_clip_count"]==151 and runtime["sample_count"]==len(runtime["rows"])==summary["native_sample_count"]==748 and runtime["failures"]==summary["native_failures"]==0 and runtime["bones"]==51,"runtime samples/count mismatch")
    seq=[(rep,state,len(list(g))) for (rep,state),g in itertools.groupby(runtime["rows"],key=lambda r:(r["repeat"],r["state"]))]
    order=profile["runtime_state_sequence"]
    require(seq==[(i,state,count) for i in (0,1) for state,count in order],"two-run state order mismatch")
    for i,(state,count) in enumerate(order):
        rows=[r for r in runtime["rows"] if r["state"]==state]; s=summary["states"][state]
        require(len(rows)==s["samples"]==count*2 and min(r["floor"] for r in rows)==s["min_floor_m"] and max(r["plate_step_m"] for r in rows)==s["max_plate_step_m"] and max(r["root_step_m"] for r in rows)==s["max_root_step_m"] and max(r["max_bone_step_deg"] for r in rows)==s["max_bone_step_deg"],"state summary mismatch: "+state)
    require(len(mesh["rows"])==summary["native_runtime_pose_mesh_replay_samples"]==898 and mesh["native_pose_samples"]==748 and mesh["render_pose_samples"]==150 and max(r["plate_pairs"] for r in mesh["rows"])==summary["native_runtime_pose_mesh_replay_max_pairs"]==0 and min(r["boot_floor_m"] for r in mesh["rows"])==summary["native_runtime_pose_mesh_replay_min_floor_m"],"prior native mesh replay disagrees")
    return {"status":"REVIEW_ONLY_HOLD","previous151_structure":a_structure,"candidate152_structure":b_structure,
       "previous_sha256":profile["previous_sha256"],"candidate_sha256":profile["candidate_sha256"],"prior_151_animations_accessors_views_and_BIN_prefix_exact":True,
       "updated_tracks":changed,"stance_candidate152_retained_reconstructed_receipt":stance,
       "previous151_auto_controller":{"samples":748,"mesh_replay_samples":898,"native_failures":0,"plate_triangle_pairs_max":0,"state_sequence_two_runs":seq,"states":summary["states"],"native_floor_min_m":summary["native_min_floor_m"],"attack_speed_residual":summary["source_attack_speed_residual"],"headless_dummy_mesh_shutdown_error_observed": b'Parameter "m" is null' in members["native-auto-cycle-final151.log"],"offline_capture_glb_sha256":summary["offline_capture_sha256"],"not_revalidated_with_new152_clip":True},
       "retained_media_hashes":{k:profile["retained_files"][k]["sha256"] for k in ("previous151_video","stance152_image")},
       "unresolved":profile["unresolved"],"owner_direction":profile["owner_direction"],"next_character_ready":False,"universal_maker_verified":False,"visual_approval":False,"game_registration":False,"production_activation":False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ("profile","previous","current","evidence"):p.add_argument("--"+n,type=Path,required=True)
    p.add_argument("--base-profile",type=Path,default=Path(__file__).with_name("shield-full147.profile.json"))
    x=p.parse_args()
    try:r=inspect(json.loads(x.profile.read_text()),x.previous,x.current,x.evidence,x.base_profile)
    except (ValueError,OSError,KeyError,IndexError,StopIteration,TypeError,struct.error,zipfile.BadZipFile) as e:
        print(json.dumps({"status":"REJECT_MISSING_OR_MISMATCHED_EVIDENCE","reason":str(e),"visual_approval":False}));return 2
    print(json.dumps(r,indent=2,sort_keys=True));return 0
if __name__=="__main__":raise SystemExit(main())
