"""Audit nine remaining shield-family clips individually; correct run_shield only."""
import copy,json,sys,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from retarget_walk import sha,load,arr,skeleton,align,add,SOURCE_SHA
from batch_mare_library import read_clip,put_glb,normalize_quat_sign
from repair_walk_shield_axis import unit,angle,signed_twist,joint_ids
BASE_SHA="8357d8e4cdaa296970eba041956155da9aa99eff8632c47659891f605d494184"
CLASSES={"idle_shield":"idle","run_shield":"locomotion","shield_guard":"guard","shield_chain":"combo",
"shield_1":"attack_1","shield_2":"attack_2","shield_3":"attack_3","ult_shield":"ultimate","block_shield":"block"}
def xyz_range(points):
    p=np.asarray(points);return (p.max(0)-p.min(0)).tolist()
def main(src,lib,out,receiptfile):
    assert sha(src)==SOURCE_SHA and sha(lib)==BASE_SHA
    sj,sb=load(src);tj,tb=load(lib);j=copy.deepcopy(tj);buf=bytearray(tb)
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    sr,so=sg();tr,to=tg();assert len(sjs)==69 and len(tjs)==17 and len(tj["animations"])==137
    sfore=sn["lowerarm_l"];shand=sn["hand_l"];assert so[shand][0]>0
    fx=unit(so[shand]-so[sfore]);nz=unit(np.array([1.0,0.0,0.0])-fx*fx[0])
    fore=tn["forearm.L"];hand=tn["hand.L"];tv=to[hand]-to[fore];axis=unit(tv)
    positions=[]
    for name in ("Convex heraldic shield","Real rear leather shield grip"):
        node=next(n for n in tj["nodes"] if n["name"]==name)
        assert not any(k in node for k in ("matrix","translation","rotation","scale"))
        for pr in tj["meshes"][node["mesh"]]["primitives"]:
            ids=joint_ids(tj,tb,pr);w=arr(tj,tb,pr["attributes"]["WEIGHTS_0"]);used=np.unique(ids[w>0])
            assert len(used)==1 and tj["skins"][node["skin"]]["joints"][int(used[0])]==fore
            if name=="Convex heraldic shield":positions.append(arr(tj,tb,pr["attributes"]["POSITION"]))
    p=np.concatenate(positions);center=p.mean(0);evals,evecs=np.linalg.eigh(np.cov(p.T));assert evals[0]<evals[1]*.1
    normal=evecs[:,0];fo=to[fore];outward=center-(fo+axis*np.dot(center-fo,axis));normal*=np.sign(np.dot(normal,outward))
    local_plate=tr[fore].inv().apply(normal)
    source={a["name"]:a for a in sj["animations"]};target={a["name"]:i for i,a in enumerate(tj["animations"])}
    assert all(n in source and "mare_"+n+"_review" in target for n in CLASSES)
    audits=[];run_ctx=None
    for name,role in CLASSES.items():
        st,sd=read_clip(sj,sb,source[name]);idx=target["mare_"+name+"_review"];tt,td=read_clip(tj,tb,tj["animations"][idx])
        assert np.array_equal(st,tt)
        before=[];directions=[];signed=[];source_feet=[[],[]];target_feet=[[],[]]
        for i in range(len(st)):
            ar,ap=sg({k:v[i] for k,v in sd.items()});br,bp=tg({k:v[i] for k,v in td.items()})
            source_axis=ar[sfore].apply(sr[sfore].inv().apply(fx))
            source_normal=ar[sfore].apply(sr[sfore].inv().apply(nz))
            plate=br[fore].apply(local_plate)
            before.append(angle(plate,source_normal))
            directions.append(angle(bp[hand]-bp[fore],source_axis))
            signed.append(np.degrees(signed_twist(plate,source_normal,source_axis)))
            for k,(a,b) in enumerate([("foot_l","foot.L"),("foot_r","foot.R")]):
                source_feet[k].append(ap[sn[a]]);target_feet[k].append(bp[tn[b]])
        e={"source_clip":name,"role":role,"source_frames":len(st),"duration":float(st[-1,0]),"source_time_sha256":hashlib.sha256(st.tobytes()).hexdigest(),"plate_error_deg_min_mean_max":[min(before),float(np.mean(before)),max(before)],"source_axis_twist_deg_min_max":[min(signed),max(signed)],"forearm_direction_error_deg_max":max(directions),"source_foot_local_range_m":[xyz_range(a) for a in source_feet],"target_foot_local_range_m":[xyz_range(a) for a in target_feet],"status":"AUDITED_DEFECT_REVIEW_HOLD_NO_CORRECTION" if name!="run_shield" else "RUN_INDIVIDUAL_CORRECTION_SELECTED","activation":False}
        audits.append(e)
        if name=="run_shield":run_ctx=(idx,st,sd,td,e)
    assert run_ctx is not None
    idx,times,sd,td,e=run_ctx
    rt,rd=read_clip(sj,sb,source["run"])
    assert np.array_equal(times,rt) and len(times)==23
    lower=["pelvis","thigh_l","calf_l","foot_l","ball_l","thigh_r","calf_r","foot_r","ball_r"]
    assert all(np.array_equal(sd[(sn[n],"rotation")],rd[(sn[n],"rotation")]) for n in lower)
    assert np.array_equal(sd[(sn["pelvis"],"translation")],rd[(sn["pelvis"],"translation")])
    # Explicit single clip profile justified by actual audit, not blanket action correction.
    assert e["plate_error_deg_min_mean_max"][0]>110 and e["forearm_direction_error_deg_max"]<0.001
    assert abs(e["source_axis_twist_deg_min_max"][1]-e["source_axis_twist_deg_min_max"][0])<0.001
    twist=np.radians(np.mean(e["source_axis_twist_deg_min_max"]))
    newf=[];newh=[];after=[];direrror=[];handpos=[];handrot=[];feet=[]
    for i in range(len(times)):
        ar,ap=sg({k:v[i] for k,v in sd.items()});br,bp=tg({k:v[i] for k,v in td.items()})
        source_axis=ar[sfore].apply(sr[sfore].inv().apply(fx));source_normal=ar[sfore].apply(sr[sfore].inv().apply(nz))
        corrected=Rotation.from_rotvec(unit(source_axis)*twist)*br[fore]
        newf.append((br[tp[fore]].inv()*corrected).as_quat());newh.append((corrected.inv()*br[hand]).as_quat())
        after.append(angle(corrected.apply(local_plate),source_normal))
        direrror.append(angle(corrected.apply(tr[fore].inv().apply(tv)),source_axis))
        poses={k:v[i] for k,v in td.items()};poses[(fore,"rotation")]=newf[-1];poses[(hand,"rotation")]=newh[-1]
        cr,cp=tg(poses);handpos.append(float(np.linalg.norm(cp[hand]-bp[hand])));handrot.append(float((cr[hand].inv()*br[hand]).magnitude()))
        feet.append(max(float(np.linalg.norm(cp[tn[q]]-bp[tn[q]])) for q in ("foot.L","foot.R")))
    assert max(after)<2 and max(direrror)<0.001 and max(handpos)<1e-7 and max(handrot)<1e-7 and max(feet)<1e-9
    edits={(fore,"rotation"):normalize_quat_sign(np.asarray(newf)),(hand,"rotation"):normalize_quat_sign(np.asarray(newh))}
    dst=j["animations"][idx];found=set()
    for c in dst["channels"]:
        k=(c["target"]["node"],c["target"]["path"])
        if k in edits:
            dst["samplers"][c["sampler"]]["output"]=add(j,buf,edits[k],"VEC4");found.add(k)
    assert found==set(edits)
    assert j["nodes"]==tj["nodes"] and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"]
    assert all(aa==bb for i,(aa,bb) in enumerate(zip(j["animations"],tj["animations"])) if i!=idx)
    assert bytes(buf[:len(tb)])==tb
    put_glb(j,buf,out);oj,ob=load(out);ot,od=read_clip(oj,ob,oj["animations"][idx])
    assert np.array_equal(ot,times) and all(np.array_equal(od[k],td[k]) for k in td if k not in edits)
    e.update({"status":"RUN_SOURCE_AXIS_REPAIRED_TECHNICAL_REVIEW_HOLD","source_grounded_twist_deg":float(np.degrees(twist)),"plate_error_after_deg_min_mean_max":[min(after),float(np.mean(after)),max(after)],"forearm_direction_after_max_deg":max(direrror),"hand_position_delta_max_m":max(handpos),"hand_rotation_delta_max_rad":max(handrot),"foot_position_delta_max_m":max(feet),"lower_body_source_generic_run_equal":True,"modified_tracks":["forearm.L rotation","hand.L rotation"]})
    info={"status":"NINE_SHIELD_CLIPS_AUDITED_ONE_INDIVIDUAL_REPAIR_REVIEW_HOLD","source_sha256":SOURCE_SHA,"base_library_sha256":BASE_SHA,"result_sha256":sha(out),"preserved_prior_walk_shield_axis_review":True,"audited_remaining_shield_clips":len(audits),"corrected_clip":"run_shield","unchanged_other_136_clips":True,"target_mesh_skin_assets_unchanged":True,"target_original_bin_prefix_identical":True,"contact_scope":"In-place source/target local foot motion only; world foot planting, armor/gear/hand contact HOLD. Large twist is measured source normal alignment, not visual approval.","audits":audits,"activation":False}
    Path(receiptfile).write_text(json.dumps(info,indent=2)+"\n")
    print(json.dumps(info,indent=2))
if __name__=="__main__":main(*sys.argv[1:])
