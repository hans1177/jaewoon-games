#!/usr/bin/env python3
"""Exact source69 local equipment overlay review. No production asset writes."""
import argparse,collections,copy,hashlib,json,math,sys
from pathlib import Path
from validate_mare_source_native import require,exact,glb,members
HERE=Path(__file__).resolve().parent
def digest(b):return hashlib.sha256(b).hexdigest()
def qdiff(a,b):return min(math.dist(a,b),math.dist(a,[-v for v in b]))
def mul(a,b):return [[sum(a[i][k]*b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
def tf(v):
    p,q,s=v;x,y,z,w=q;l=math.sqrt(sum(a*a for a in q));require(abs(l-1)<1e-4,"invalid rotation")
    x,y,z,w=(a/l for a in q)
    R=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
    return [[R[i][j]*s[j] for j in range(3)]+[p[i]] for i in range(3)]+[[0,0,0,1]]
def world(p,parents,names):
    out={}
    for n in names:
        v=tf(p[n]);par=parents.get(n);out[n]=mul(out[par],v) if par in out else v
    return out
def maxdiff(a,b):return max(abs(a[i][j]-b[i][j])for i in range(4)for j in range(4))
def apply_reviewed_rotations(source, rotations, allowed):
    """Reusable local-only operation on a complete equipped pose; no new motion or automatic approval."""
    require(set(rotations)==set(allowed) and set(allowed)<=set(source),"unexpected equipment rotation channels")
    out=copy.deepcopy(source)
    for n,q in rotations.items():
        require(len(q)==4 and all(math.isfinite(x)for x in q) and abs(math.sqrt(sum(x*x for x in q))-1)<1e-4,"invalid rotation")
        out[n][1]=list(q)
    require(all(source[n][k]==out[n][k]for n in source for k in range(3)if n not in allowed or k!=1),"protected pose changed")
    return out
def run(p,prior,body,shield,mace,decor,static,folder):
    require(p["schema"]==1,"schema mismatch")
    exact(prior,p["source_profile_sha256"],"original profile");base=json.loads(prior.read_text())
    for role,path in (("body",body),("shield",shield),("mace",mace)):exact(path,base["sources"][role]["sha256"],role)
    exact(decor,base["evidence"]["cosmetic_model"]["sha256"],"decorative shield")
    exact(static,base["archive_members"]["wardrobe"]["equipped/native_pose.json"],"equipped static pose")
    files={k:exact(folder/e["filename"],e["sha256"],k) for k,e in p["evidence"].items()}
    arcs={k:members(files[k],p["archive_members"][k]) for k in ("walk","run","attack","mace")}
    d,_=glb(body);nodes=d["nodes"];parents={nodes[c]["name"]:n["name"]for n in nodes for c in n.get("children",[])}
    jn={nodes[i]["name"]for i in d["skins"][0]["joints"]}; require(len(jn)==69 and len(d["animations"])==132,"source structure")
    stat=json.loads(static.read_text());sd={x["name"]:x["rotation"]for x in stat["bones"]}
    require(stat["props"]["shield"]["bone"]=="lowerarm_l" and stat["props"]["mace"]["bone"]=="hand_r","equipment mount changed")
    allowed=p["allowed_rotation_roles"];require(set(allowed)<=jn and len(allowed)==11,"role mismatch")
    prev_cap=[];prev_overlay=[];blocks=[];midtotal=0;rows_total=0;native_results={}
    for stage in p["stages"]:
        name=stage["name"];a=arcs[name];cb=a[stage["capture"]];c=json.loads(cb);o=json.loads(a[stage["overlay"]]);r=json.loads(a[stage["receipt"]]);n=json.loads(a[stage["native"]])
        require(c["source_model_sha256"]==r["source_sha"]==base["sources"]["body"]["sha256"] and c["source_joints"]==69 and c["source_clips"]==132 and c["failures"]==0 and set(c["names"])==jn,"stage capture mismatch")
        require(o["source_capture_sha"]==digest(cb)==r[stage["capture_hash_field"]] and o["changed"]==n["changed_rotations_only"]==allowed,"overlay capture mismatch")
        require(len(c["frames"])==len(o["frames"])==n["source_native_capture_samples"]==stage["total"] and c["frames"][:len(prev_cap)]==prev_cap and o["frames"][:len(prev_overlay)]==prev_overlay,"previous capture/overlay changed")
        require(n["native_failures"]==0 and n["bones"]==69 and n["clips"]==132 and n["foot_global_max_delta_m"]==0 and n["original_mount_exact"] and n["game_activation"] is False and r["source_original132_unchanged"],"native stage mismatch")
        require(r[stage["preserved_field"]] and (name=="walk" or r[stage["prefix_field"]]),"stage preservation mismatch")
        rr=r["rows"];require(len(rr)==stage["new"] and [x["i"]for x in rr]==list(range(stage["total"]-stage["new"],stage["total"])),"collision row mismatch")
        if name=="walk":
            require(all(x["after_pairs"]==x["body_after"]==0 for x in rr),"walk collision")
            h=json.loads(a["shield_ready_halfkey_receipt.json"])
            require(h["actual_transition_halfkeys"]==len(h["rows"])==h["clear"]==208 and all(x["pairs"]==x["body_pairs"]==0 for x in h["rows"]) and h["cycle_wrap_midpoint_pairs"]==0,"walk midpoint collision");half=208
        else:
            require(all(x["pairs"]==x["body"]==x["half_pairs"]==0 for x in rr) and r["new_clear"]==r["midpoints_clear"]==stage["new"],"new stage collision");half=stage["new"]
        rows_total+=len(rr);midtotal+=half;blocks.append({"stage":name,"keys":len(rr),"midpoints":half,"total_keys":stage["total"],"max_retained_pairs":0})
        native_results[name]={"mount_max_error":n["native_shield_world_max_error"],"foot_global_max_delta_m":n["foot_global_max_delta_m"],"dummy_cleanup_warning":b'Parameter "m" is null' in a[stage["native_log"]]}
        prev_cap=c["frames"];prev_overlay=o["frames"];names=c["names"]
    require(rows_total==651 and midtotal==650,"integrated counts mismatch")
    foot=["pelvis","thigh_l","thigh_r","calf_l","calf_r","foot_l","foot_r","ball_l","ball_r"]
    digits=[n for n in names if n.startswith(("index_","middle_","ring_","pinky_","thumb_"))];require(len(digits)==30,"digit mapping")
    local=stat["props"]["shield"]["original_local"];mount=[[local[j][i]for j in range(3)]+[local[3][i]]for i in range(3)]+[[0,0,0,1]]
    max_mount=0.;footmax=0.;central=0;phases=collections.Counter();rightmax=0.
    for i,(row,o) in enumerate(zip(prev_cap,prev_overlay)):
        require(o["i"]==i and row["phase"]==o["phase"] and row["phase_frame"]==o["phase_frame"],"frame mismatch")
        src={n:copy.deepcopy(v)for n,v in zip(names,row["pose"])}
        # Existing equipped grip function, performed before this layer; not raw source digit pose.
        for n in digits:src[n][1]=copy.deepcopy(sd[n])
        out=apply_reviewed_rotations(src,o["rotations"],allowed)
        w0=world(src,parents,names);w1=world(out,parents,names)
        footmax=max(footmax,max(maxdiff(w0[n],w1[n])for n in foot))
        max_mount=max(max_mount,maxdiff(mul(w1["lowerarm_l"],mount),o["shield_world"]))
        if row["phase"]=="block" and 15<=row["phase_frame"]<=35:
            require(all(qdiff(src[n][1],out[n][1])<1e-6 for n in allowed),"central block changed");central+=1
        if row["phase"]=="attack":rightmax=max(rightmax,maxdiff(w0["hand_r"],w1["hand_r"]))
        phases[row["phase"]]+=1
    require(footmax==0 and central==21 and max_mount<1e-5 and phases["attack"]==90,"independent pose application/mount mismatch")
    ma=json.loads(arcs["mace"]["joint_attack_mace_visual_audit.json"]);loc=json.loads(arcs["mace"]["joint_attack_mace_contact_localization.json"])
    require(len(ma["rows"])==ma["keys"]==90 and all(q["source_pairs"]==q["new_pairs"] and q["source_body"]==q["new_body"] for q in ma["rows"]) and ma["source_peak_pairs"]==ma["candidate_peak_pairs"]==560 and ma["source_sum_pairs"]==ma["candidate_sum_pairs"]==50318,"mace baseline differs")
    require(len(loc)==4 and all(q["all_vertices_dominant_right_hand_or_digit"] for q in loc),"mace localization mismatch")
    return {"status":"REVIEW_ONLY_HOLD","body_sha256":base["sources"]["body"]["sha256"],"source_clips":132,"source_joints":69,
        "recipe":{"allowed_rotation_roles":allowed,"equipped_digit_initialization_count":len(digits),"independent_applied_keys":651,"protected_source_local_exact":True,"independent_foot_matrix_max_delta":footmax,"independent_shield_mount_matrix_max_error":max_mount,"central_source_block_keys_exact":central,"phase_counts":dict(phases),"attack_right_hand_world_matrix_change_max":rightmax},
        "retained_sampled_shield_clearance":{"keys":rows_total,"midpoints":midtotal,"max_pairs":0,"stages":blocks,"native":native_results},
        "mace_baseline":{"attack_keys":90,"source_candidate_peak":560,"source_candidate_sum":50318,"source_path_m":ma["source_right_hand_path_m"],"candidate_path_m":ma["candidate_right_hand_path_m"],"localized_frames":4,"scope":ma["scope"]},
        "retained_video_sha256":p["evidence"]["video"]["sha256"],"unresolved":p["unresolved"],"visual_approval":False,"game_registration":False,"production_activation":False,"next_character_ready":False,"universal_maker_verified":False}
def main():
    a=argparse.ArgumentParser(description=__doc__)
    for n in ("profile","body","shield","mace","decor","static","evidence"):a.add_argument("--"+n,type=Path,required=True)
    a.add_argument("--source-profile",type=Path,default=HERE/"mare-source-native.profile.json")
    x=a.parse_args()
    try:r=run(json.loads(x.profile.read_text()),x.source_profile,x.body,x.shield,x.mace,x.decor,x.static,x.evidence)
    except (ValueError,OSError,KeyError,TypeError,IndexError) as e:print(json.dumps({"status":"REJECT_MISSING_OR_MISMATCHED_EVIDENCE","reason":str(e),"visual_approval":False}));return 2
    print(json.dumps(r,indent=2,sort_keys=True));return 0
if __name__=="__main__":raise SystemExit(main())
