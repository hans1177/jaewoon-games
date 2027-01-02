#!/usr/bin/env python3
"""Optional successor review preserving 147/151/152 historical evidence boundaries."""
import argparse, collections, itertools, json, math, sys, zipfile
from pathlib import Path
from validate_revision152 import exact, glb, inspect as inspect_lineage, member, require

HERE=Path(__file__).resolve().parent

def key(row): return row["repeat"],row["state"],row["t"]

def run(profile,prior,base,previous,current,old_evidence,new_evidence):
    require(profile["schema"]==1,"schema mismatch")
    exact(prior,profile["previous152_profile_sha256"],"152 stance profile")
    oldprofile=json.loads(prior.read_text())
    lineage=inspect_lineage(oldprofile,previous,current,old_evidence,base)
    require(lineage["candidate_sha256"]==profile["candidate_sha256"] and lineage["previous_sha256"]==profile["previous_sha256"],"lineage differs")
    paths={k:exact(new_evidence/e["filename"],e["sha256"],k) for k,e in profile["retained_files"].items()}
    with zipfile.ZipFile(paths["archive"]) as z:
        data={n:member(z,n,h) for n,h in profile["archive_members"].items()}
    require(paths["summary"].read_bytes()==data["auto-stance-summary.json"],"summary mismatch")
    s=json.loads(data["auto-stance-summary.json"])
    require(s["source152_sha256"]==lineage["candidate_sha256"] and s["previous151_sha256"]==lineage["previous_sha256"],"wrong exact controller revision")
    require(s["status"]=="HOLD_REVIEW_ONLY_AUTO_COMBAT_LATERAL_STANCE" and all(s[k] is False for k in ("native_raster","new_render","visual_approval","game_registration")),"invalid HOLD evidence")
    require(data["previous151-summary.json"]==(old_evidence/oldprofile["retained_files"]["auto_summary"]["filename"]).read_bytes(),"comparison predecessor summary mismatch")
    r=json.loads(data["native-auto-cycle-final152.json"]);m=json.loads(data["native-final152-exact-mesh-proof.json"])
    poses=json.loads(data["native-final152-poses.json"]);comp=json.loads(data["auto-stance-comparison.json"])
    require(m["source_sha256"]==s["source152_sha256"] and r["source_clip_count"]==s["clips"]==152 and r["bones"]==s["joints"]==51,"runtime evidence model mismatch")
    require(s["source_clips"]==["mare_idle_shield_review",oldprofile["candidate_clip"]],"controller bound to wrong motion")
    require(len(r["rows"])==r["sample_count"]==s["native_samples"]==len(poses["samples"])==len(comp["rows"])==748 and r["failures"]==s["native_failures"]==0,"native rows mismatch")
    require(len(m["rows"])==s["native_runtime_pose_mesh_replay_samples"]==898 and m["native_pose_samples"]==748 and m["render_pose_samples"]==len(poses["render_frames"])==150 and max(x["plate_pairs"] for x in m["rows"])==s["native_runtime_pose_mesh_replay_max_plate_pairs"]==0 and min(x["boot_floor_m"] for x in m["rows"])==s["native_runtime_pose_mesh_replay_min_floor_m"],"mesh replay mismatch")
    require(min(x["floor"] for x in r["rows"])==r["min_floor_m"]==s["native_floor_min_m"],"runtime floor mismatch")
    order=[(rep,state,len(list(g))) for (rep,state),g in itertools.groupby(r["rows"],key=lambda x:(x["repeat"],x["state"]))]
    require(order==[(i,state,count) for i in (0,1) for state,count in oldprofile["runtime_state_sequence"]],"runtime sequence mismatch")
    require([key(x) for x in r["rows"]]==[key(x) for x in poses["samples"]]==[key(x) for x in comp["rows"]]==[key(x) for x in m["rows"][:748]],"runtime row time/state mismatch")
    computed={}
    for state in sorted({x["state"] for x in comp["rows"]}):
        rr=[x for x in comp["rows"] if x["state"]==state]
        computed[state]={"samples":len(rr),"min_gap_mm":[min(x[k] for x in rr)*1000 for k in ("gap_prev_m","gap_new_m")],
            "negative_gap_samples":[sum(x[k]<0 for x in rr) for k in ("gap_prev_m","gap_new_m")],
            "min_floor_mm":[min(x[k] for x in rr)*1000 for k in ("floor_prev_m","floor_new_m")],"max_pose_delta":max(x["max_pose_delta"] for x in rr)}
    require(computed==comp["states"]==s["comparison"],"summary differs from comparison rows")
    # Independently recompare actual retained 151/152 native local pose rows; no render.
    with zipfile.ZipFile(old_evidence/oldprofile["retained_files"]["auto_archive"]["filename"]) as z:
        prev=json.loads(member(z,"native-final151-poses.json",oldprofile["auto_archive_members"]["native-final151-poses.json"]))
    require(prev["names"]==poses["names"] and len(prev["names"])==51 and [key(x) for x in prev["samples"]]==[key(x) for x in poses["samples"]],"previous pose sequence mismatch")
    doc,_=glb(current); clip=next(c for c in doc["animations"] if c["name"]==oldprofile["candidate_clip"])
    tracks=[(doc["nodes"][c["target"]["node"]]["name"],c["target"]["path"]) for c in clip["channels"]]
    require(len(tracks)==49,"runtime clip shape mismatch")
    names={n:i for i,n in enumerate(poses["names"])}; changed=set(); maximum=collections.defaultdict(float)
    for p,q in zip(prev["samples"],poses["samples"]):
        for name,path in tracks:
            i=names[name]; k=1 if path=="rotation" else 0; a=p["pose"][i][k]; b=q["pose"][i][k]
            delta=math.dist(a,b)
            if path=="rotation":delta=min(delta,math.dist(a,[-v for v in b]))
            if delta>1e-6:changed.add(name+" "+path)
            maximum[q["state"]]=max(maximum[q["state"]],delta)
    require(sorted(changed)==comp["changed_runtime_tracks"]==s["changed_runtime_tracks"],"pose track comparison mismatch")
    for state,v in maximum.items():require(math.isclose(v,computed[state]["max_pose_delta"],abs_tol=1e-12),"pose delta state mismatch: "+state)
    require(all(maximum[k]==0 for k in ("attack","ready","ready_return","recover")),"non-approach action changed")
    require(s["attack_unchanged"] and s["source_attack_fast_residual"],"attack limitations changed")
    return {"status":"REVIEW_ONLY_HOLD","candidate_sha256":s["source152_sha256"],"prior151_to152_lineage_verified":True,"candidate152_structure":lineage["candidate152_structure"],
       "latest152_auto_controller":{"native_samples":748,"two_cycle_sequence":order,"native_failures":0,"mesh_pose_samples":898,"max_plate_body_triangle_pairs":0,
         "min_floor_m":s["native_floor_min_m"],"replay_min_floor_m":s["native_runtime_pose_mesh_replay_min_floor_m"],"comparison":computed,
         "independent_retained_49_track_pose_compare":sorted(changed),"independent_max_delta_by_state":maximum,"native_source_key_local_max_error":m["native_source_key_local_max_error"],
         "native_dummy_mesh_shutdown_error_observed":b'Parameter "m" is null' in data["native-auto-cycle-final152.log"],"attack_speed_residual":True,
         "native_raster":False,"new_render":False},"unresolved":profile["unresolved"],"owner_direction":profile["owner_direction"],
         "next_character_ready":False,"universal_maker_verified":False,"visual_approval":False,"game_registration":False,"production_activation":False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ("profile","previous","current","previous-evidence","latest-evidence"):p.add_argument("--"+n,type=Path,required=True)
    p.add_argument("--prior-profile",type=Path,default=HERE/"shield-full152.profile.json")
    p.add_argument("--base-profile",type=Path,default=HERE/"shield-full147.profile.json")
    x=p.parse_args()
    try:r=run(json.loads(x.profile.read_text()),x.prior_profile,x.base_profile,x.previous,x.current,x.previous_evidence,x.latest_evidence)
    except (ValueError,OSError,KeyError,IndexError,StopIteration,TypeError,zipfile.BadZipFile) as e:
        print(json.dumps({"status":"REJECT_MISSING_OR_MISMATCHED_EVIDENCE","reason":str(e),"visual_approval":False}));return 2
    print(json.dumps(r,indent=2,sort_keys=True));return 0
if __name__=="__main__":raise SystemExit(main())
