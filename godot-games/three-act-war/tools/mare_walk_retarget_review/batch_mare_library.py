"""Exact Mare motion library: one isolated body review target, 132 original source clips.
No game activation, source mesh/texture copy, weapon compatibility promotion or finger synthesis.
"""
import copy, hashlib, json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from retarget_walk import sha,load,arr,skeleton,align,add,SOURCE_SHA,MAP as WALK_MAP,SEG as WALK_SEG
BASE_SHA="d949e908a2aac6f9ccc81815173a201853a23c77a66b8e0da5f09bae00e0cd7b"
REUSE={"run_shield":"4a599834f3706d2c36fec6e927c17575dacb65960181a077a1a619d8e758ecac",
       "shield_1":"8b4b96a3e5ac685c8698703fd6e80a4933ea2f03886256aaf19eb89548a0ae5b"}
EQUIP={"blade","katana","heavy","shield","dagger","pole","bow","sight","arch"}
GENERIC={"idle","walk","run","sprint","jump","leap","duck","guard","hit","hit_head","stagger","guard_break","riposte","knock_down","die_launch","get_up","die_back","dg_fwd","dg_roll","dg_roll_r","dg_slide","dg_slide_r","dodge","down","dg_tumble","dg_tumble_r","dg_high","dg_high_r","dg_cart","dg_cart_r","dg_aerial","dg_aerial_r","behind","die_front","die_spin","stun","kneel","taunt","victory"}
SOCIAL={"idle_b","idle_fold","idle_rail","talk","sit","sit_talk","give","drink"}
TOOLS={"fish_cast","fish_reel","chop","dig","hammer","saw","row","sweep","rope","cook","plant","pickup","climb","push","farm_harvest","farm_seed","farm_water","kneel_work","carry_walk","chop_tree"}
RANGED={"fire","pfire","aim"}
ONE_HAND={"slash1","slash2","slash3","thrust","blade_stab","block","parry"}
def family(name):
    q=name.split("_")
    if name=="block_shield" or (len(q)>1 and (q[0]=="shield" or (q[0]=="ult" and q[1]=="shield") or (q[0] in ("idle","walk","run") and q[1]=="shield"))):return "shield"
    if len(q)>1 and q[0] in ("idle","walk","run") and q[1] in EQUIP:return q[1]
    if len(q)>1 and q[0] in EQUIP:return q[0]
    if len(q)>1 and q[0]=="ult" and q[1] in EQUIP:return q[1]
    if name in GENERIC:return "generic_humanoid"
    if name in SOCIAL:return "social_context"
    if name in TOOLS:return "work_or_environment_context"
    if name in RANGED:return "ranged_context"
    if name in ONE_HAND:return "one_hand_context"
    return "unclassified_hold"
def route(f):
    if f=="shield":return "HOLD_SHIELD_EQUIPMENT_CONTACT"
    if f=="generic_humanoid":return "HOLD_HUMANOID_CONTACT_AND_GAMEPLAY"
    return "HOLD_OTHER_EQUIPMENT_OR_CONTEXT"
def digest(a):return hashlib.sha256(np.ascontiguousarray(a,dtype="<f4").tobytes()).hexdigest()
def put_glb(j,buf,out):
    while len(buf)%4:buf.append(0)
    j["buffers"][0]["byteLength"]=len(buf)
    z=json.dumps(j,separators=(",",":")).encode();z+=b" "*((-len(z))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(z)+8+len(buf))+struct.pack("<II",len(z),0x4E4F534A)+z+struct.pack("<II",len(buf),0x004E4942)+buf
    Path(out).write_bytes(result)
def read_clip(j,b,a):
    times=None;data={}
    for c in a["channels"]:
        sm=a["samplers"][c["sampler"]];assert sm.get("interpolation","LINEAR")=="LINEAR"
        t=arr(j,b,sm["input"])
        if times is None:times=t
        assert np.array_equal(times,t)
        key=(c["target"]["node"],c["target"]["path"]);assert key not in data
        data[key]=arr(j,b,sm["output"])
    assert np.isfinite(times).all() and np.all(np.diff(times[:,0])>0) and all(len(v)==len(times) and np.isfinite(v).all() for v in data.values())
    return times,data
def append_clip(j,buf,name,times,channels):
    clip={"name":name,"channels":[],"samplers":[]};ti=add(j,buf,times,"SCALAR")
    for node,path,v in channels:
        typ={"rotation":"VEC4","translation":"VEC3"}[path]
        out=add(j,buf,v,typ);n=len(clip["samplers"])
        clip["samplers"].append({"input":ti,"output":out,"interpolation":"LINEAR"})
        clip["channels"].append({"sampler":n,"target":{"node":node,"path":path}})
    j["animations"].append(clip)
def normalize_quat_sign(q):
    q=q.copy()
    d=np.sum(q[1:]*q[:-1],axis=1);sign=np.concatenate(([1.0],np.cumprod(np.where(d<0,-1.0,1.0))))
    return q*sign[:,None]
def main(src,base,prior_run,prior_attack,out,manifest_path):
    assert sha(src)==SOURCE_SHA and sha(base)==BASE_SHA
    sj,sb=load(src);tj,tb=load(base);j=copy.deepcopy(tj);buf=bytearray(tb)
    assert len(sj["animations"])==132 and len({x["name"] for x in sj["animations"]})==132
    assert len(tj["animations"])==6 and tj["animations"][-1]["name"]=="mare_walk_review"
    sn,sp,sjs,sg=skeleton(sj);tn,tp,tjs,tg=skeleton(tj)
    assert len(sjs)==69 and len(tjs)==17
    sr,so=sg();tr,to=tg()
    for q in ["upperarm","thigh"]:assert so[sn[q+"_l"]][0]>0 and so[sn[q+"_r"]][0]<0
    for q in ["upper_arm","thigh"]:assert to[tn[q+".L"]][0]>0 and to[tn[q+".R"]][0]<0
    mapping=copy.deepcopy(WALK_MAP);seg=copy.deepcopy(WALK_SEG)
    for s in ("L","R"):
        mapping["hand."+s]="hand_"+s.lower();seg["hand."+s]=(None,"middle_01_"+s.lower())
    assert len(mapping)==16 and len(set(mapping.values()))==16
    alignment={}
    vtarget={}
    for k,(tc,sc) in seg.items():
        tid=tn[k];sid=sn[mapping[k]]
        tv=(to[tn[tc]]-to[tid]) if tc else tr[tid].apply([0,1,0])
        sv=so[sn[sc]]-so[sid]
        alignment[k]=align(tv,sv);vtarget[k]=tv
    ratio=to[tn["hips"]][1]/so[sn["pelvis"]][1]
    # Preserve the already-verified reviewed two variants at exact source values.
    reuse={}
    for k,p in [("run_shield",prior_run),("shield_1",prior_attack)]:
        assert sha(p)==REUSE[k]; rj,rb=load(p)
        assert rj["nodes"]==tj["nodes"] and rj["skins"]==tj["skins"] and rj["animations"][:-1]==tj["animations"]
        reuse[k]=read_clip(rj,rb,rj["animations"][-1])
    wt,wd=read_clip(tj,tb,tj["animations"][-1]);inventory=[];source_layout=None
    for a in sj["animations"]:
        name=a["name"]; times,data=read_clip(sj,sb,a); n=len(times)
        assert len(data)==39
        if source_layout is None: source_layout=set(data)
        assert set(data)==source_layout
        fam=family(name)
        name_out="mare_"+name+"_review"; err=None
        if name=="walk":
            assert np.array_equal(times,wt)
            channels=[(k[0],k[1],v) for k,v in wd.items()]
            status="PRESERVED_USER_LIKED_REVIEW_ONLY"
        elif name in reuse:
            rt,rd=reuse[name];assert np.array_equal(times,rt)
            channels=[(k[0],k[1],v) for k,v in rd.items()]
            append_clip(j,buf,name_out,times,channels);status="PRESERVED_PRIOR_TECHNICAL_REVIEW"
        else:
            sw={};pos={}
            for sid in sjs:
                node=sj["nodes"][sid];parent=sp.get(sid)
                local=Rotation.from_quat(data.get((sid,"rotation"),node.get("rotation",[0,0,0,1])))
                t=np.asarray(data.get((sid,"translation"),node.get("translation",[0,0,0])),dtype=float)
                if parent in sw:
                    sw[sid]=sw[parent]*local;pos[sid]=pos[parent]+sw[parent].apply(t)
                else:
                    sw[sid]=local;pos[sid]=t
            world={};channels=[];errors=[]
            for tid in tjs:
                node=tj["nodes"][tid];k=node["name"];parent=tp.get(tid)
                pr=world.get(parent,Rotation.identity())
                if k in mapping:
                    sid=sn[mapping[k]]
                    desired=sw[sid]*sr[sid].inv()*alignment.get(k,Rotation.identity())*tr[tid]
                    local=pr.inv()*desired
                    q=normalize_quat_sign(local.as_quat());assert q.shape==(n,4)
                    channels.append((tid,"rotation",q));world[tid]=desired
                    if k in seg:
                        tc,sc=seg[k]
                        pred=desired.apply(tr[tid].inv().apply(vtarget[k]));actual=pos[sn[sc]]-pos[sid]
                        dot=np.sum(pred*actual,axis=-1)/np.linalg.norm(pred,axis=-1)/np.linalg.norm(actual,axis=-1)
                        errors.append(float(np.max(np.degrees(np.arccos(np.clip(dot,-1,1))))))
                else:world[tid]=pr*Rotation.from_quat(node.get("rotation",[0,0,0,1]))
            src_delta=data[(sn["pelvis"],"translation")]-np.asarray(sj["nodes"][sn["pelvis"]]["translation"])
            trans=np.asarray(tj["nodes"][tn["hips"]]["translation"])+src_delta*ratio
            channels.append((tn["hips"],"translation",trans))
            assert len(channels)==17 and all(np.isfinite(v).all() for _,_,v in channels)
            err=max(errors);assert err<0.001
            append_clip(j,buf,name_out,times,channels);status="BATCH_RETARGET_REVIEW_ONLY"
        inventory.append({"source_clip":name,"review_clip":name_out,"family":fam,"shield_route":route(fam),"source_frames":n,"duration_seconds":float(times[-1,0]),"source_time_sha256":digest(times),"source_channels":39,"review_channels":len(channels),"conversion":status,"direct_segment_direction_error_deg":err,"activation":False})
    assert len(j["animations"])==137 and len({a["name"] for a in j["animations"]})==137
    assert len(inventory)==132 and sum(x["source_frames"] for x in inventory)==13826
    assert all(x["family"]!="unclassified_hold" for x in inventory),[x for x in inventory if x["family"]=="unclassified_hold"]
    assert j["nodes"]==tj["nodes"] and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"] and j["animations"][:6]==tj["animations"] and bytes(buf[:len(tb)])==tb
    put_glb(j,buf,out)
    # Independently reopen generated bytes and check all original source timestamp arrays.
    oj,ob=load(out); lookup={a["name"]:a for a in oj["animations"]}
    for item in inventory:
        t,d=read_clip(oj,ob,lookup[item["review_clip"]])
        assert len(t)==item["source_frames"] and digest(t)==item["source_time_sha256"] and len(d)==item["review_channels"]
    for name,(rt,rd) in reuse.items():
        at,ad=read_clip(oj,ob,lookup["mare_"+name+"_review"]);assert np.array_equal(at,rt) and ad.keys()==rd.keys() and all(np.array_equal(ad[k],rd[k]) for k in rd)
    manifest={"status":"BATCH_TECHNICAL_REVIEW_HOLD_NO_ACTIVATION","source_sha256":SOURCE_SHA,"target_base_sha256":BASE_SHA,"result_sha256":sha(out),"source_bones":69,"target_bones":17,"source_clips":132,"source_total_times":13826,"total_target_clips":137,"preserved_original_target_clips":5,"preserved_accepted_review_walk":True,"preserved_prior_hold_variants":list(REUSE),"motion_only":True,"all_original_target_mesh_skin_assets_unchanged":True,"fallback":"HOLD_NO_GENERIC_FALLBACK","activation":False,"entries":inventory}
    Path(manifest_path).write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n")
    print(json.dumps({k:v for k,v in manifest.items() if k!="entries"},indent=2))
    from collections import Counter
    print("families",dict(Counter(x["family"] for x in inventory)))
if __name__=="__main__":main(*sys.argv[1:])
