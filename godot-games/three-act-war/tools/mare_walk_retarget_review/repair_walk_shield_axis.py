"""Individual review correction: source-derived shield plate axis alignment on walk_shield only."""
import copy,json,sys,struct,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from retarget_walk import sha,load,arr,skeleton,align,add,SOURCE_SHA
from batch_mare_library import read_clip,put_glb,normalize_quat_sign
LIB_SHA="570452f2a1099937cf997e3473fe459adfdbb4c3524fbbf84484f06e7d49be89"
def unit(v):return v/np.linalg.norm(v)
def angle(a,b):return float(np.degrees(np.arccos(np.clip(np.dot(unit(a),unit(b)),-1,1))))
def signed_twist(a,b,axis):
    axis=unit(axis);a=unit(a-axis*np.dot(a,axis));b=unit(b-axis*np.dot(b,axis))
    return float(np.arctan2(np.dot(axis,np.cross(a,b)),np.dot(a,b)))
def joint_ids(j,b,pr):
    idx=pr["attributes"]["JOINTS_0"];a=j["accessors"][idx];v=j["bufferViews"][a["bufferView"]]
    typ={5121:"u1",5123:"<u2",5125:"<u4"}[a["componentType"]]
    assert v.get("byteStride",np.dtype(typ).itemsize*4)==np.dtype(typ).itemsize*4
    return np.frombuffer(b,dtype=typ,count=a["count"]*4,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,4)
def main(src,lib,out,receipt):
    assert sha(src)==SOURCE_SHA and sha(lib)==LIB_SHA
    sj,sb=load(src);tj,tb=load(lib);j=copy.deepcopy(tj);buf=bytearray(tb)
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    sr,so=sg();tr,to=tg()
    assert len(sjs)==69 and len(tjs)==17 and len(tj["animations"])==137
    sw=next(a for a in sj["animations"] if a["name"]=="walk_shield")
    gw=next(a for a in sj["animations"] if a["name"]=="walk")
    target_i=next(i for i,a in enumerate(tj["animations"]) if a["name"]=="mare_walk_shield_review")
    target=tj["animations"][target_i]
    times,sd=read_clip(sj,sb,sw);gt,gd=read_clip(sj,sb,gw);tt,td=read_clip(tj,tb,target)
    assert len(times)==33 and np.array_equal(times,gt) and np.array_equal(times,tt)
    lower=["pelvis","thigh_l","calf_l","foot_l","ball_l","thigh_r","calf_r","foot_r","ball_r"]
    assert all(np.array_equal(sd[(sn[n],"rotation")],gd[(sn[n],"rotation")]) for n in lower)
    assert np.array_equal(sd[(sn["pelvis"],"translation")],gd[(sn["pelvis"],"translation")])
    # Existing Mare human.gd _pose() attaches shield to lowerarm_l,
    # with source outward +X projected orthogonally to its rest forearm axis.
    sfore=sn["lowerarm_l"];shand=sn["hand_l"]
    assert so[shand][0]>0
    fx=unit(so[shand]-so[sfore]);nz=unit(np.array([1.0,0.0,0.0])-fx*fx[0])
    fore=tn["forearm.L"];hand=tn["hand.L"];tv=to[hand]-to[fore];axis=unit(tv)
    # Actual target shield plate and real grip both rigidly bound to forearm.L.
    positions=[]
    for name in ("Convex heraldic shield","Real rear leather shield grip"):
        node=next(n for n in tj["nodes"] if n["name"]==name)
        assert not any(k in node for k in ("matrix","translation","rotation","scale"))
        for pr in tj["meshes"][node["mesh"]]["primitives"]:
            ids=joint_ids(tj,tb,pr);w=arr(tj,tb,pr["attributes"]["WEIGHTS_0"])
            used=np.unique(ids[w>0]);assert len(used)==1 and tj["skins"][node["skin"]]["joints"][int(used[0])]==fore
            if name=="Convex heraldic shield":positions.append(arr(tj,tb,pr["attributes"]["POSITION"]))
    p=np.concatenate(positions);center=p.mean(0);evals,evecs=np.linalg.eigh(np.cov(p.T));assert evals[0]<evals[1]*0.1
    normal=evecs[:,0];fo=to[fore];outward=center-(fo+axis*np.dot(center-fo,axis))
    normal*=np.sign(np.dot(normal,outward))
    old_alignment=align(tv,fx);projected=old_alignment.apply(normal)
    twist=signed_twist(projected,nz,fx)
    assert abs(np.degrees(twist))>90
    newf=[];newh=[];before=[];after=[];direrr=[];hand_pos=[];hand_angle=[]
    local_plate=tr[fore].inv().apply(normal)
    for i in range(len(times)):
        ar,ap=sg({k:v[i] for k,v in sd.items()})
        br,bp=tg({k:v[i] for k,v in td.items()})
        source_axis=ar[sfore].apply(sr[sfore].inv().apply(fx))
        source_normal=ar[sfore].apply(sr[sfore].inv().apply(nz))
        old_normal=br[fore].apply(local_plate)
        before.append(angle(old_normal,source_normal))
        corrected=Rotation.from_rotvec(unit(source_axis)*twist)*br[fore]
        new_local=br[tp[fore]].inv()*corrected
        new_hand=corrected.inv()*br[hand]
        newf.append(new_local.as_quat());newh.append(new_hand.as_quat())
        after.append(angle(corrected.apply(local_plate),source_normal))
        direrr.append(angle(corrected.apply(tr[fore].inv().apply(tv)),source_axis))
        poses={k:v[i] for k,v in td.items()}
        poses[(fore,"rotation")]=newf[-1];poses[(hand,"rotation")]=newh[-1]
        cr,cp=tg(poses)
        hand_pos.append(float(np.linalg.norm(cp[hand]-bp[hand])))
        hand_angle.append(float((cr[hand].inv()*br[hand]).magnitude()))
    assert min(before)>110 and max(after)<2 and max(direrr)<0.001 and max(hand_pos)<1e-7 and max(hand_angle)<1e-7
    edits={(fore,"rotation"):normalize_quat_sign(np.asarray(newf)),(hand,"rotation"):normalize_quat_sign(np.asarray(newh))}
    dst=j["animations"][target_i];found=set()
    for c in dst["channels"]:
        k=(c["target"]["node"],c["target"]["path"])
        if k in edits:
            sampler=dst["samplers"][c["sampler"]];sampler["output"]=add(j,buf,edits[k],"VEC4");found.add(k)
    assert found==set(edits)
    assert j["nodes"]==tj["nodes"] and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"]
    assert all(aa==bb for i,(aa,bb) in enumerate(zip(j["animations"],tj["animations"])) if i!=target_i)
    assert bytes(buf[:len(tb)])==tb
    put_glb(j,buf,out)
    oj,ob=load(out);ot,od=read_clip(oj,ob,oj["animations"][target_i])
    assert np.array_equal(ot,tt) and all(np.array_equal(od[k],td[k]) for k in td if k not in edits)
    info={"status":"WALK_SHIELD_INDIVIDUAL_EQUIPMENT_AXIS_REVIEW_HOLD","source_sha256":SOURCE_SHA,"base_library_sha256":LIB_SHA,"result_sha256":sha(out),"clip":"mare_walk_shield_review","original_times_sha256":hashlib.sha256(times.tobytes()).hexdigest(),"source_frames":len(times),"duration":float(times[-1,0]),"modified_tracks":["forearm.L rotation","hand.L rotation"],"plate_rigid_forearm_bind_verified":True,"source_axis_reference":"Sea Ledger human.gd _pose shield lowerarm_l, local +X projected perpendicular to forearm","twist_degrees":float(np.degrees(twist)),"plate_normal_error_before_deg":[min(before),max(before)],"plate_normal_error_after_deg":[min(after),max(after)],"forearm_direction_error_max_deg":max(direrr),"hand_global_position_delta_max_m":max(hand_pos),"hand_global_orientation_delta_max_rad":max(hand_angle),"lower_body_source_walk_identity":True,"unchanged_other_136_clips":True,"target_meshes_skins_unchanged":True,"target_original_bin_prefix_identical":True,"activation":False,"contact_status":"HOLD: in-place clip has no observed world root displacement; gear/body/hand fit after large twist not visually approved"}
    Path(receipt).write_text(json.dumps(info,indent=2)+"\n");print(json.dumps(info,indent=2))
if __name__=="__main__":main(*sys.argv[1:])
