"""Review-only: append one allowlisted shield-specific Mare action to verified V10+walk."""
import copy, json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from select_motion_source import select
from retarget_walk import sha, load, arr, skeleton, align, add, SOURCE_SHA, MAP as WALK_MAP, SEG as WALK_SEG
TARGET_SHA="d949e908a2aac6f9ccc81815173a201853a23c77a66b8e0da5f09bae00e0cd7b"
MAP=copy.deepcopy(WALK_MAP)
SEG=copy.deepcopy(WALK_SEG)
def main(source,target,out,source_clip):
    assert source_clip in ("run_shield","shield_1")
    role={"run_shield":"run","shield_1":"attack"}[source_clip]
    route=select(source,"shield_sword",role)
    assert route["status"]=="REVIEW_NATIVE_PASS_VISUAL_HOLD" and route["source_clip"]==source_clip and route["activation"] is False
    if source_clip in ("run_shield","shield_1"):
        for s in ("L","R"):
            MAP["hand."+s]="hand_"+s.lower();SEG["hand."+s]=(None,"middle_01_"+s.lower())
    assert sha(source)==SOURCE_SHA and sha(target)==TARGET_SHA
    sj,sb=load(source);tj,tb=load(target);j=copy.deepcopy(tj);buf=bytearray(tb)
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    assert len(sjs)==69 and len(tjs)==17 and len(tj["animations"])==6 and tj["animations"][-1]["name"]=="mare_walk_review"
    assert len(set(MAP.values()))==len(MAP)==16
    sr,so=sg();tr,to=tg()
    for q in ["upperarm","thigh"]:
        assert so[sn[q+"_l"]][0]>0 and so[sn[q+"_r"]][0]<0
    for q in ["upper_arm","thigh"]:
        assert to[tn[q+".L"]][0]>0 and to[tn[q+".R"]][0]<0
    a=next(x for x in sj["animations"] if x["name"]==source_clip); data={}
    times=None
    for c in a["channels"]:
        sm=a["samplers"][c["sampler"]]; assert sm.get("interpolation","LINEAR")=="LINEAR"
        t=arr(sj,sb,sm["input"]); 
        if times is None:times=t
        assert np.array_equal(times,t)
        k=(c["target"]["node"],c["target"]["path"]);data[k]=arr(sj,sb,sm["output"])
    expected={"run_shield":(23,0.7499970197677612),"shield_1":(79,1.2999999523162842)}[source_clip]
    assert len(times)==expected[0] and abs(float(times[-1,0])-expected[1])<1e-7
    # Construct an alignment from target source-rest segment to Mare source-rest segment.
    # Global source movement is then applied to the target's alignment. Child pose
    # is factored through the target's actual transformed parent, not copied local Euler angles.
    alignment={}
    for k,(tc,sc) in SEG.items():
        tid=tn[k];sid=sn[MAP[k]]
        tv=(to[tn[tc]]-to[tid]) if tc else tr[tid].apply([0,1,0])
        sv=so[sn[sc]]-so[sid]
        alignment[k]=align(tv,sv)
    motions={k:[] for k in MAP}; trans=[]; segment_err=[]
    sh=so[sn["pelvis"]][1];th=to[tn["hips"]][1];ratio=th/sh
    for i in range(len(times)):
        poses={k:v[i] for k,v in data.items()}; ar,ap=sg(poses)
        loc={};world={}
        for tid in tjs:
            n=tj["nodes"][tid]; k=n["name"]; parent=tp.get(tid)
            parent_rot=world.get(parent,Rotation.identity())
            if k in MAP:
                sid=sn[MAP[k]]
                desired=ar[sid]*sr[sid].inv()*alignment.get(k,Rotation.identity())*tr[tid]
                local=parent_rot.inv()*desired
                q=local.as_quat()
                if motions[k] and np.dot(q,motions[k][-1])<0:q=-q
                motions[k].append(q)
                world[tid]=parent_rot*local
                if k in SEG:
                    tc,sc=SEG[k];tv=(to[tn[tc]]-to[tid]) if tc else tr[tid].apply([0,1,0])
                    pred=desired.apply(tr[tid].inv().apply(tv)); sv=ap[sn[sc]]-ap[sid]
                    if np.linalg.norm(sv)>1e-8:
                        segment_err.append(float(np.degrees(np.arccos(np.clip(np.dot(pred,sv)/np.linalg.norm(pred)/np.linalg.norm(sv),-1,1)))))
            else:
                world[tid]=parent_rot*Rotation.from_quat(n.get("rotation",[0,0,0,1]))
        src_delta=data[(sn["pelvis"],"translation")][i]-np.asarray(sj["nodes"][sn["pelvis"]]["translation"])
        trans.append(np.asarray(tj["nodes"][tn["hips"]]["translation"])+src_delta*ratio)
    clip={"name":"mare_"+source_clip+"_review","channels":[],"samplers":[]}
    ti=add(j,buf,times,"SCALAR")
    def channel(name,path,data,typ):
        out=add(j,buf,data,typ);n=len(clip["samplers"]);clip["samplers"].append({"input":ti,"output":out,"interpolation":"LINEAR"});clip["channels"].append({"sampler":n,"target":{"node":tn[name],"path":path}})
    for k,v in motions.items():channel(k,"rotation",v,"VEC4")
    channel("hips","translation",trans,"VEC3")
    j["animations"].append(clip);j["buffers"][0]["byteLength"]=len(buf)
    assert j["nodes"]==tj["nodes"] and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"] and j["animations"][:-1]==tj["animations"] and bytes(buf[:len(tb)])==tb
    z=json.dumps(j,separators=(",",":")).encode();z+=b" "*((-len(z))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(z)+8+len(buf))+struct.pack("<II",len(z),0x4E4F534A)+z+struct.pack("<II",len(buf),0x004E4942)+buf
    Path(out).write_bytes(result)
    info={"status":"REVIEW_ONLY_PARTIAL_SHIELD_MOTION","source_clip":source_clip,"source_sha256":SOURCE_SHA,"target_sha256":TARGET_SHA,"result_sha256":sha(out),"source_frames":len(times),"duration":float(times[-1,0]),"new_channels":len(clip["channels"]),"map":MAP,"source_segment_direction_error_degrees_max":max(segment_err),"pelvis_translation_scale":ratio,"root_local_rest_preserved":True,"hand_local_rest_preserved":False,"original_nodes_skins_meshes_and_animation_channels_unchanged":True,"original_bin_prefix_identical":True}
    print(json.dumps(info,indent=2))
if __name__=="__main__":main(*sys.argv[1:])
