"""One exact Mare human walk to existing skeleton stocky mobile review; motion only."""
import json,struct,sys,copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from retarget_walk import sha,load,arr,align,add,SOURCE_SHA
# The archived skeleton has importer-generated unit-scale roundoff up to 1.25e-5.
# Preserve scale values exactly in GLB. Use full affine rest positions; rotations
# use the orthonormal glTF quaternion instead of treating scale as rotation.
def skeleton(j):
    joints=j["skins"][0]["joints"]; names={j["nodes"][i]["name"]:i for i in joints}
    parents={c:i for i,n in enumerate(j["nodes"]) for c in n.get("children",[])}
    def glob(poses=None):
        rs={};ps={};bases={};poses=poses or {}
        for i in joints:
            n=j["nodes"][i];p=parents.get(i);r=Rotation.from_quat(poses.get((i,"rotation"),n.get("rotation",[0,0,0,1])))
            t=np.asarray(poses.get((i,"translation"),n.get("translation",[0,0,0])),dtype=float)
            scale=np.asarray(n.get("scale",[1,1,1]),dtype=float)
            assert np.allclose(scale,[1,1,1],rtol=0,atol=1.3e-5) and "matrix" not in n
            local_basis=r.as_matrix()@np.diag(scale)
            if p in rs:
                rs[i]=rs[p]*r;ps[i]=ps[p]+bases[p]@t;bases[i]=bases[p]@local_basis
            else:
                assert p not in joints
                rs[i]=r;ps[i]=t;bases[i]=local_basis
        return rs,ps
    return names,parents,joints,glob
TARGET_SHA="36b7fefd6fe319acaec347b6e8714833b8bdd8fca45087354d1a9086b902412c"
MAP={"pelvis":"pelvis","spine":"spine_01","chest":"spine_03","neck":"neck_01","head":"head"}
SEG={}
# Source physical left is +X _l, target physical left is +X _R.
for s, k in (("R","l"),("L","r")):
    for target,source,tc,sc in [
        ("upper","upperarm","fore","lowerarm"),("fore","lowerarm","hand","hand"),
        ("thigh","thigh","shin","calf"),("shin","calf","foot","foot"),("foot","foot",None,"ball")]:
        tn=target+"_"+s; sn=source+"_"+k; MAP[tn]=sn
        SEG[tn]=(tc+"_"+s if tc else None,sc+"_"+k)
def main(source,target,out):
    assert sha(source)==SOURCE_SHA and sha(target)==TARGET_SHA
    sj,sb=load(source);tj,tb=load(target);j=copy.deepcopy(tj);buf=bytearray(tb)
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    assert len(sjs)==69 and len(tjs)==19 and len(tj["animations"])==5
    assert len(set(MAP.values()))==len(MAP)==15
    sr,so=sg();tr,to=tg()
    for q in ["upperarm","thigh"]:
        assert so[sn[q+"_l"]][0]>0 and so[sn[q+"_r"]][0]<0
    for q in ["upper","thigh"]:
        assert to[tn[q+"_R"]][0]>0 and to[tn[q+"_L"]][0]<0
    a=next(x for x in sj["animations"] if x["name"]=="walk"); data={}
    times=None
    for c in a["channels"]:
        sm=a["samplers"][c["sampler"]]; assert sm.get("interpolation","LINEAR")=="LINEAR"
        t=arr(sj,sb,sm["input"]); 
        if times is None:times=t
        assert np.array_equal(times,t)
        k=(c["target"]["node"],c["target"]["path"]);data[k]=arr(sj,sb,sm["output"])
    assert len(times)==33 and abs(float(times[-1,0])-1.0833289623260498)<1e-7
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
    sh=so[sn["pelvis"]][1];th=to[tn["pelvis"]][1];ratio=th/sh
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
        trans.append(np.asarray(tj["nodes"][tn["pelvis"]]["translation"])+src_delta*ratio)
    clip={"name":"mare_walk_review","channels":[],"samplers":[]}
    ti=add(j,buf,times,"SCALAR")
    def channel(name,path,data,typ):
        out=add(j,buf,data,typ);n=len(clip["samplers"]);clip["samplers"].append({"input":ti,"output":out,"interpolation":"LINEAR"});clip["channels"].append({"sampler":n,"target":{"node":tn[name],"path":path}})
    for k,v in motions.items():channel(k,"rotation",v,"VEC4")
    channel("pelvis","translation",trans,"VEC3")
    j["animations"].append(clip);j["buffers"][0]["byteLength"]=len(buf)
    assert j["nodes"]==tj["nodes"] and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"] and j["animations"][:-1]==tj["animations"] and bytes(buf[:len(tb)])==tb
    z=json.dumps(j,separators=(",",":")).encode();z+=b" "*((-len(z))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(z)+8+len(buf))+struct.pack("<II",len(z),0x4E4F534A)+z+struct.pack("<II",len(buf),0x004E4942)+buf
    Path(out).write_bytes(result)
    info={"status":"REVIEW_ONLY_PARTIAL_WALK","source_sha256":SOURCE_SHA,"target_sha256":TARGET_SHA,"result_sha256":sha(out),"source_frames":len(times),"duration":float(times[-1,0]),"new_channels":len(clip["channels"]),"map":MAP,"source_segment_direction_error_degrees_max":max(segment_err),"pelvis_translation_scale":ratio,"root_hand_tabard_local_rest_preserved":True,"target_physical_left_suffix":"_R","target_physical_right_suffix":"_L","original_nodes_skins_meshes_and_animation_channels_unchanged":True,"original_bin_prefix_identical":True}
    print(json.dumps(info,indent=2))
if __name__=="__main__":main(*sys.argv[1:])
