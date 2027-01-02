#!/usr/bin/env python3
"""Append five source-rig-specific cormorant aquatic clips, no mesh rebake.
Exact currently retained review candidate only; output stays separate/inactive.
Research inspiration: Ribak et al. J Exp Biol 208 (2005), DOI 10.1242/jeb.018856
and 211 (2008), DOI 10.1242/jeb.018895. Authored game motion, not measured kinematics.
"""
import argparse, hashlib, json, math, struct
from pathlib import Path

ID="zoo_cormorant"
REVISION="cormorant_swim_v1"
ASSET="zoo_cormorant_review_swim_v1.glb"
OLD_CANDIDATE="04f194a75aa95da1e3505781523a0a12c3ed0170701a92b721c4fa18f501eb91"
OLD_PROOF="fdc96ee704f152963e5f7a97d42450c212a6e8b477efbdf3e124ec8f74a663a8"
SOURCE_SHA="1140416be42a9ae7566e943ae7df1f753bb3eb6df7199d2065c9c50987d72d25"
FOLDED_SOURCE_SHA="eaa56b2b570190938d3601fdf6014bef639d8d663f7fcbeba314a071601c93b1"
TARGET43="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
CLIPS={"Swim_Surface":(1.12,True),"Swim_Stroke":(.82,True),"Swim_Glide":(1.52,True),"Dive":(1.05,False),"Surface":(1.15,False)}
PRIOR_CLIPS=["Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"]
LEGS=("hip","knee","hock","foot")
WINGS=("wing_shoulder","wing_elbow","wing_wrist","wing_tip")
def sha(b):return hashlib.sha256(b).hexdigest()
def glb_read(raw):
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("invalid exact GLB")
    n,t=struct.unpack_from("<I4s",raw,12)
    if t!=b"JSON":raise ValueError("missing GLB JSON")
    j=json.loads(raw[20:20+n]);size,typ=struct.unpack_from("<I4s",raw,20+n)
    b=raw[28+n:]
    if typ!=b"BIN\x00" or size!=len(b) or len(j["buffers"])!=1 or j["buffers"][0]["byteLength"]!=len(b):raise ValueError("unsupported GLB buffer")
    return j,b
def glb_write(j,b):
    js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode()
    js+=b" "*((-len(js))%4)
    if len(b)%4:raise ValueError("animation append misaligned")
    return struct.pack("<4sII",b"glTF",2,28+len(js)+len(b))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(b),b"BIN\x00")+b
def validate_prior(raw,proof):
    if sha(raw)!=OLD_CANDIDATE or sha(proof)!=OLD_PROOF:raise ValueError("not exact retained cormorant model/registration proof")
    p=json.loads(proof);d=p["decision"];r=p["runtime_proof"]
    if p.get("schema")!="sea-ledger-native-knowledge-registration-v1" or p.get("production_activation") is not False or any(d.get(k)!=v for k,v in {"id":ID,"route":"asset_only","candidate_sha256":OLD_CANDIDATE,"source_sha256":SOURCE_SHA,"visual_approval":False,"production_activation":False}.items()) or r.get("candidate_sha256")!=OLD_CANDIDATE or r.get("engine_sha256")!=TARGET43 or r.get("actual_godot_load") is not True or r.get("asset_review_inactive") is not True or r.get("actual_consumer_route") is not False:
        raise ValueError("exact prior inactive native proof changed")
def smooth(u):return u*u*(3.-2.*u)
def mix(a,b,u):return a+(b-a)*u
def curve(keys,t):
    if t<=keys[0][0]:return keys[0][1]
    for (x,a),(y,b) in zip(keys,keys[1:]):
        if t<=y:return tuple(mix(i,j,smooth((t-x)/(y-x))) for i,j in zip(a,b))
    return keys[-1][1]
def quat_x(deg):
    a=math.radians(deg)*.5
    return (math.sin(a),0.,0.,math.cos(a))
# Hip, knee, hock, foot and toe pitch. Both webbed feet drive the underwater
# power stroke together. Long glide is explicit; surface paddles alternate.
SURFACE=[(0.,(-18.,-22.,34.,12.,-8.)),(.25,(20.,-5.,-8.,-6.,7.)),(.50,(35.,8.,-24.,-13.,8.)),(.77,(-8.,-25.,29.,14.,-8.)),(1.,(-18.,-22.,34.,12.,-8.))]
STROKE=[(0.,(-30.,-32.,47.,20.,-12.)),(.24,(35.,12.,-18.,-14.,9.)),(.40,(52.,8.,-32.,-18.,4.)),(.73,(52.,8.,-32.,-18.,4.)),(1.,(-30.,-32.,47.,20.,-12.))]
GLIDE=(52.,8.,-32.,-18.,4.)
def pose(clip,u):
    wave=math.sin(2*math.pi*u)
    if clip=="Swim_Surface":
        pitch=30.+1.2*wave;neck=-15.;head=-15.;tail=-4.+2.*wave
        legs={"L":curve(SURFACE,u%1.),"R":curve(SURFACE,(u+.5)%1.)}
    elif clip=="Swim_Stroke":
        power=math.sin(math.pi*min(1.,u/.42)) if u<.42 else 0.
        pitch=47.+2.5*power;neck=13.-1.8*power;head=-12.;tail=-8.-7.*power
        legs={s:curve(STROKE,u%1.) for s in ("L","R")}
    elif clip=="Swim_Glide":
        pitch=47.+.8*wave;neck=13.;head=-12.;tail=-8.+2.*wave
        legs={s:GLIDE for s in ("L","R")}
    elif clip=="Dive":
        t=smooth(u);pitch,neck,head,tail=curve([(0.,(30.,-15.,-15.,-4.)),(.55,(74.,15.,-14.,-23.)),(1.,(47.,13.,-12.,-8.))],u)
        legs={s:tuple(mix(a,b,t) for a,b in zip(curve(SURFACE,0. if s=="L" else .5),GLIDE)) for s in ("L","R")}
    else:
        # Start at underwater glide, a rising pitch arc, then the same
        # surface posture. Position through the water stays gameplay-owned.
        pitch,neck,head,tail=curve([(0.,(47.,13.,-12.,-8.)),(.55,(22.,-8.,-18.,-2.)),(1.,(30.,-15.,-15.,-4.))],u)
        legs={s:tuple(mix(a,b,smooth(u)) for a,b in zip(GLIDE,curve(SURFACE,0. if s=="L" else .5))) for s in ("L","R")}
    q={"root":0.,"pelvis":pitch,"chest":0.,"neck":neck,"head":head,"tail":tail}
    for side in ("L","R"):
        angles=legs[side]
        for name,angle in zip(LEGS,angles[:4]):q[name+"_"+side]=angle
        for i in range(1,5):q[f"toe{i}_{side}"]=angles[4]
        # The prior rest wing mesh is already folded. Explicitly set every
        # wing joint and shoulder scale to rest to avoid prior flight carryover.
        for name in WINGS:q[name+"_"+side]=0.
    return q
def append(prior,proof):
    validate_prior(prior,proof)
    j,b=glb_read(prior);old_b=b;old_j=json.loads(json.dumps(j));data=bytearray(b)
    if [a["name"] for a in j["animations"]]!=PRIOR_CLIPS or len(j["skins"])!=1 or len(j["skins"][0]["joints"])!=39:raise ValueError("prior rig/clip identity changed")
    idx={n["name"]:i for i,n in enumerate(j["nodes"])}
    targets=set(pose("Swim_Stroke",0.))
    if not targets<=set(idx) or any(j["nodes"][idx[n]].get("rotation",[0,0,0,1])!=[0,0,0,1] or j["nodes"][idx[n]].get("scale",[1,1,1])!=[1,1,1] for n in targets):raise ValueError("unsupported nonidentity prior rest rotation")
    def accessor(vals,kind,count,ext=None):
        buf=struct.pack("<"+"f"*len(vals),*vals);offset=len(data)
        if offset%4:raise ValueError("unaligned animation")
        data.extend(buf);view=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(buf)})
        aid=len(j["accessors"]);a={"bufferView":view,"componentType":5126,"count":count,"type":kind}
        if ext:a.update(ext)
        j["accessors"].append(a);return aid
    for clip,(duration,loop) in CLIPS.items():
        n=math.ceil(duration*120)+1;times=[duration*i/(n-1) for i in range(n)]
        ti=accessor(times,"SCALAR",n,{"min":[0.],"max":[duration]})
        a={"name":clip,"samplers":[],"channels":[]}
        samples=[pose(clip,i/(n-1)) for i in range(n)]
        def channel(name,path,vals,kind):
            k=len(a["samplers"]);oi=accessor(vals,kind,n)
            a["samplers"].append({"input":ti,"output":oi,"interpolation":"LINEAR"})
            a["channels"].append({"sampler":k,"target":{"node":idx[name],"path":path}})
        for name in sorted(targets):channel(name,"rotation",[v for sample in samples for v in quat_x(sample[name])],"VEC4")
        for side in ("L","R"):channel("wing_shoulder_"+side,"scale",[1.,1.,1.]*n,"VEC3")
        j["animations"].append(a)
    j["buffers"][0]["byteLength"]=len(data)
    out=glb_write(j,bytes(data));new,new_b=glb_read(out)
    keys=set(old_j)-{"animations","accessors","bufferViews","buffers"}
    if set(new)!=set(old_j) or any(old_j[k]!=new[k] for k in keys) or old_j["animations"]!=new["animations"][:len(old_j["animations"])] or old_j["accessors"]!=new["accessors"][:len(old_j["accessors"])] or old_j["bufferViews"]!=new["bufferViews"][:len(old_j["bufferViews"])] or old_b!=new_b[:len(old_b)]:
        raise ValueError("existing mesh/buffer/rig/animation bytes changed")
    return out,{"schema":"sea-ledger-cormorant-motion-only-revision-v1","species":"cormorant","id":ID,"revision":REVISION,"asset":ASSET,"source_sha256":SOURCE_SHA,"folded_supplement_sha256":FOLDED_SOURCE_SHA,"prior_candidate_sha256":OLD_CANDIDATE,"prior_registration_proof_sha256":OLD_PROOF,"candidate_sha256":sha(out),"prior_bin_bytes":len(old_b),"new_bin_bytes":len(new_b),"mesh_skin_node_material_texture_and_prior_clip_json_exact":True,"prior_binary_prefix_exact":True,"required_import_option":{"animation/remove_immutable_tracks":False},"new_clips":list(CLIPS),"existing_clips":PRIOR_CLIPS,"research_doi":["10.1242/jeb.018856","10.1242/jeb.018895"],"status":"REVIEW_HOLD","visual_approval":False,"production_activation":False,"native_render_verified":False,"native_motion_approval":False}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--prior",type=Path,required=True);p.add_argument("--proof",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
    if a.prior.is_symlink() or a.proof.is_symlink() or "assets" in a.out.resolve().parts:raise ValueError("review-only output required")
    out,receipt=append(a.prior.read_bytes(),a.proof.read_bytes())
    a.out.mkdir(parents=True,exist_ok=False)
    with (a.out/ASSET).open("xb") as f:f.write(out)
    (a.out/"receipt.json").write_text(json.dumps(receipt,sort_keys=True,indent=2)+"\n")
    print(json.dumps(receipt,sort_keys=True))
if __name__=="__main__":main()
