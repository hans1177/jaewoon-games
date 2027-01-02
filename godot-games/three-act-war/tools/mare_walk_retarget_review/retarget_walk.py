"""Review-only: one exact Sea Ledger male walk to exact shield V10, no asset release."""
import hashlib, json, struct, sys, copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
SOURCE_SHA="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661"
TARGET_SHA="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
MAP={"hips":"pelvis","spine":"spine_03","neck":"neck_01","head":"head"}
SEG={}
for s in ("L","R"):
    k=s.lower()
    for target,source,tc,sc in [
        ("upper_arm","upperarm","forearm","lowerarm"),("forearm","lowerarm","hand","hand"),
        ("thigh","thigh","shin","calf"),("shin","calf","foot","foot"),("foot","foot",None,"ball")]:
        tn=target+"."+s; sn=source+"_"+k; MAP[tn]=sn
        SEG[tn]=(tc+"."+s if tc else None,sc+"_"+k)
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def load(path):
    d=Path(path).read_bytes()
    assert d[:4]==b"glTF" and struct.unpack_from("<I",d,8)[0]==len(d)
    n=struct.unpack_from("<I",d,12)[0]; j=json.loads(d[20:20+n])
    off=20+n; m,typ=struct.unpack_from("<II",d,off); assert typ==0x004E4942
    return j,d[off+8:off+8+m]
def arr(j,b,i):
    a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]]
    assert a["componentType"]==5126 and "sparse" not in a
    dim={"SCALAR":1,"VEC3":3,"VEC4":4}[a["type"]]; assert v.get("byteStride",4*dim)==4*dim
    return np.frombuffer(b,dtype="<f4",count=a["count"]*dim,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,dim).copy()
def skeleton(j):
    js=j["skins"][0]["joints"]; names={j["nodes"][i]["name"]:i for i in js}
    parents={c:i for i,n in enumerate(j["nodes"]) for c in n.get("children",[])}
    def glob(poses=None):
        rs={};ps={};poses=poses or {}
        for i in js:
            n=j["nodes"][i];p=parents.get(i);r=Rotation.from_quat(poses.get((i,"rotation"),n.get("rotation",[0,0,0,1])))
            t=np.asarray(poses.get((i,"translation"),n.get("translation",[0,0,0])),dtype=float)
            assert np.allclose(n.get("scale",[1,1,1]),[1,1,1],rtol=0,atol=3e-7) and "matrix" not in n
            if p in rs:rs[i]=rs[p]*r;ps[i]=ps[p]+rs[p].apply(t)
            else:
                assert p not in js
                rs[i]=r;ps[i]=t
        return rs,ps
    return names,parents,js,glob
def align(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b);cross=np.cross(a,b); d=np.clip(np.dot(a,b),-1,1)
    if np.linalg.norm(cross)<1e-9:
        if d>0:return Rotation.identity()
        raise ValueError("opposed rest vectors: explicit correction required")
    return Rotation.from_rotvec(cross/np.linalg.norm(cross)*np.arccos(d))
def add(j,buf,values,typ):
    v=np.ascontiguousarray(values,dtype="<f4")
    while len(buf)%4:buf.append(0)
    i=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":len(buf),"byteLength":v.nbytes});buf.extend(v.tobytes())
    a=len(j["accessors"]);j["accessors"].append({"bufferView":i,"componentType":5126,"count":len(v),"type":typ,"min":v.min(axis=0).tolist(),"max":v.max(axis=0).tolist()});return a
def main(source,target,out):
    assert sha(source)==SOURCE_SHA and sha(target)==TARGET_SHA
    sj,sb=load(source);tj,tb=load(target);j=copy.deepcopy(tj);buf=bytearray(tb)
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    assert len(sjs)==69 and len(tjs)==17 and len(tj["animations"])==5
    assert len(set(MAP.values()))==len(MAP)==14
    sr,so=sg();tr,to=tg()
    for q in ["upperarm","thigh"]:
        assert so[sn[q+"_l"]][0]>0 and so[sn[q+"_r"]][0]<0
    for q in ["upper_arm","thigh"]:
        assert to[tn[q+".L"]][0]>0 and to[tn[q+".R"]][0]<0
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
    clip={"name":"mare_walk_review","channels":[],"samplers":[]}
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
    info={"status":"REVIEW_ONLY_PARTIAL_WALK","source_sha256":SOURCE_SHA,"target_sha256":TARGET_SHA,"result_sha256":sha(out),"source_frames":len(times),"duration":float(times[-1,0]),"new_channels":len(clip["channels"]),"map":MAP,"source_segment_direction_error_degrees_max":max(segment_err),"pelvis_translation_scale":ratio,"root_and_hand_local_rest_preserved":True,"original_nodes_skins_meshes_and_animation_channels_unchanged":True,"original_bin_prefix_identical":True}
    print(json.dumps(info,indent=2))
if __name__=="__main__":main(*sys.argv[1:])
