#!/usr/bin/env python3
"""Source-calibrated elongated marine vertebrate loft. Existing GLB exporter.
Independent from fish fin/7-bone rig. No gameplay registration or source overwrite."""
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import label, binary_fill_holes, distance_transform_edt, map_coordinates
from scipy.interpolate import PchipInterpolator
from fish_gltf import GLB
from body_master_check import inspect as body_check
PROFILES=json.loads(Path(__file__).with_name("elongate_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
def source_path(species): return PROFILES[species]["source_path"]
def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def contour(im,pr):
    bg=np.median(im[:32,:32].reshape(-1,3),axis=0)
    labels,_=label(np.max(np.abs(im-bg),axis=2)>pr["threshold"])
    cnt=np.bincount(labels.ravel());cnt[0]=0
    mask=binary_fill_holes(labels==cnt.argmax())
    yy,xx=np.where(mask);lo,hi=int(xx.min()),int(xx.max())
    if hi-lo<pr["minimum_contour_length"] or min(yy)<8 or max(yy)>im.shape[0]-8:raise ValueError("incomplete source contour")
    xs=np.arange(lo,hi+1)
    y0=[];y1=[]
    for x in xs:
        y=np.flatnonzero(mask[:,x])
        if len(y)==0:raise ValueError("source has absent axial cross section")
        y0.append(y.min());y1.append(y.max())
    # Pixel evidence sampled at 5px: PCHIP preserves nonuniform taper and paddle.
    q=np.unique(np.r_[0,np.arange(2,len(xs)-2,5),len(xs)-1]).astype(int)
    u=(xs[q]-lo)/(hi-lo)
    return mask,(lo,hi),PchipInterpolator(u,np.array(y0)[q]),PchipInterpolator(u,np.array(y1)[q])
def rgba_sample(im,mask,x,y):
    near=distance_transform_edt(~mask,return_distances=False,return_indices=True)
    fill=im[near[0],near[1]]
    return np.stack([map_coordinates(fill[:,:,i],[y,x],order=1,mode="nearest") for i in range(3)],-1)
def normalize(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def quat(a,axis):
    q=np.zeros(4);q[axis]=math.sin(a/2);q[3]=math.cos(a/2);return q
# Deliberately no reuse of fixed seven-bone fish motion; traveling tangent phase
# along long spine, relative local rotations prevent cumulative yaw runaway.
CLIPS={"Idle":(3.0,1,.12,0,0,True),"Idle_Look":(2,1,.16,.12,0,True),
 "Swim_Slow":(2.2,1,.42,0,0,True),"Swim_Fast":(1.25,2,.68,0,0,True),
 "Swim_Start":(1.6,1,.52,0,0,False),"Swim_Stop":(1.6,1,.50,0,0,False),
 "Turn_L":(2,1,.38,.58,0,False),"Turn_R":(2,1,.38,-.58,0,False),
 "Feed":(2.0,1,.19,0,0,True),"Alert":(1.3,1,.28,0,0,False),
 "Flee_Start":(.95,2,.78,.12,0,False),"Surface":(2.0,1,.38,0,-.20,False),
 "Dive":(2.0,1,.38,0,.20,False)}
def rotation_tracks(profile,ts,u,clip):
    dur,cycles,amp,turn,pitch,loop=clip
    tracks=np.zeros((len(ts),len(u)+1,4),float);tracks[:,:,3]=1
    yaw=[]
    for k,t in enumerate(ts/dur):
        envelope=1 if loop else max(0,math.sin(math.pi*float(t)))**.7
        if t>=1-1e-7 and loop:t=0
        if not loop:
            if clip==CLIPS["Swim_Start"]:envelope=.05+.95*float(t)
            elif clip==CLIPS["Swim_Stop"]:envelope=1-.95*float(t)
        wave=2*math.pi*cycles*t
        tangents=(amp*(.10+.90*u**1.05)*np.sin(wave-2*math.pi*profile["waves"]*u)+turn*u)*envelope
        # Tangent is global heading, relative delta is joint rotation.
        local=np.diff(np.r_[0,tangents]);yaw.append(local)
        tracks[k,0]=quat(pitch*envelope,0)
        for bi,a in enumerate(local,1):tracks[k,bi]=quat(a,1)
    return tracks,np.asarray(yaw)
def produce(species,reference,out,lod):
    pr=PROFILES[species];reference=Path(reference);out=Path(out)
    if sha(reference)!=pr["source_sha256"]:raise ValueError("exact source mismatch")
    if "assets" in out.resolve().parts:raise ValueError("candidate scratch only")
    out.mkdir(parents=True,exist_ok=False)
    raw=np.asarray(Image.open(reference).convert("RGB"))
    if list(raw.shape)!=pr["source_shape"]:raise ValueError("source dimensions")
    s,t=raw[:pr["split_y"]],raw[pr["split_y"]:]
    sm,sb,sa,sz=contour(s,pr);tm,tb,ta,tz=contour(t,pr)
    if abs((sb[1]-sb[0])/(tb[1]-tb[0])-1)>.015:raise ValueError("inconsistent view length")
    ls,lt=sb[1]-sb[0],tb[1]-tb[0];scale=pr["length_m"]/ls
    smid=float((sa(.5)+sz(.5))/2);tmid=float((ta(.5)+tz(.5))/2)
    def center(u):return np.array([((ta(u)+tz(u))/2-tmid)*pr["length_m"]/lt,(smid-(sa(u)+sz(u))/2)*scale,(.5-u)*pr["length_m"]])
    def radii(u):return float((tz(u)-ta(u))/2*pr["length_m"]/lt),float((sz(u)-sa(u))/2*scale)
    nr,nt,W,H=pr[lod]
    # Ring ends are inset two pixels; real silhouette end poles close the body.
    us=np.linspace(2/ls,1-2/ls,nr);angles=np.linspace(0,2*np.pi,nt+1)
    P=[];UV=[];T=[]
    for i,u in enumerate(us):
        c=center(u);rx,ry=radii(u)
        if min(rx,ry)<=0:raise ValueError("degenerate axial section")
        for a in angles:
            P.append(c+np.array([rx*math.sin(a),ry*math.cos(a),0]));UV.append([u,a/(2*np.pi)])
    for i in range(nr-1):
        for j in range(nt):
            a=i*(nt+1)+j;b=a+nt+1;T.extend([(a,b+1,b),(a,a+1,b+1)])
    for u,i,rev in ((0,0,True),(1,nr-1,False)):
        k=len(P);P.append(center(u));UV.append([u,.5])
        for j in range(nt):
            row=(k,i*(nt+1)+j,i*(nt+1)+j+1);T.append(row[::-1] if rev else row)
    P=np.asarray(P);UV=np.asarray(UV);T=np.asarray(T,dtype=np.uint32)
    vol=np.einsum("ij,ij->i",P[T[:,0]],np.cross(P[T[:,1]],P[T[:,2]])).sum()/6
    if vol<0:T=T[:,::-1].copy()
    N=np.zeros_like(P);F=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
    if np.any(np.linalg.norm(F,axis=1)<1e-12):raise ValueError("degenerate face")
    for k in range(3):np.add.at(N,T[:,k],F)
    for i in range(nr):
        a=i*(nt+1);z=a+nt;N[a]=N[z]=N[a]+N[z]
    N=normalize(N)
    # Source color around body: true dorsal top; two lateral views mirror observed
    # left panel. Underside comes from low lateral contour (inferred, not measured).
    uu,aa=np.meshgrid(np.linspace(0,1,W),np.linspace(0,2*np.pi,H))
    sx=sb[0]+uu*ls;tx=tb[0]+uu*lt
    sy=(sa(uu)+sz(uu))/2-(sz(uu)-sa(uu))/2*np.cos(aa)*.91
    ty=(ta(uu)+tz(uu))/2+(tz(uu)-ta(uu))/2*np.sin(aa)*.91
    sc=rgba_sample(s,sm,sx,sy);tc=rgba_sample(t,tm,tx,ty)
    blend=np.clip((np.cos(aa)-.55)/.45,0,1)[...,None]
    rgb=np.uint8(np.clip(sc*(1-blend)+tc*blend,0,255)+.5)
    Image.fromarray(rgb).save(out/"body.jpg",quality=94,subsampling=0)
    # Root plus long axial chain. Four-weight array with adjacent linear pair,
    # preserving smooth deformation and exact continuous paddle-tail geometry.
    bu=np.linspace(.025,.99,pr["joints"]-1)
    pos=np.array([[0,0,0],*[center(u) for u in bu]])
    names=["root","head"]+[f"spine_{k:02d}" for k in range(1,len(bu)-1)]+["tail"]
    J=[];A=[]
    for u in UV[:,0]:
        i=int(np.clip(np.searchsorted(bu,u),1,len(bu)-1))
        f=float(np.clip((u-bu[i-1])/(bu[i]-bu[i-1]),0,1));J.append([i,i+1,0,0]);A.append([1-f,f,0,0])
    J=np.asarray(J,dtype=np.uint8);A=np.asarray(A,dtype=np.float32)
    g=GLB("Sea Ledger exact elongated marine family");d=g.j
    tex=g.tx(out/"body.jpg","image/jpeg")
    d["materials"].append({"name":"skin","doubleSided":False,"pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"metallicFactor":0,"roughnessFactor":.58}})
    d["nodes"].append({"name":pr["key"],"children":[1]})
    for i,n in enumerate(names):
        d["nodes"].append({"name":n,"translation":(pos[i]-(pos[i-1] if i else 0)).tolist()})
        if i:d["nodes"][i].setdefault("children",[]).append(i+1)
    ib=np.tile(np.eye(4),(len(pos),1,1));ib[:,3,:3]=-pos
    d["skins"].append({"joints":list(range(1,len(pos)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
    prim={"attributes":{"POSITION":g.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(UV.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(J,"VEC4",5121,34962),"WEIGHTS_0":g.acc(A.astype("<f4"),"VEC4",5126,34962)},"indices":g.acc(T.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":0}
    d["meshes"].append({"name":species,"primitives":[prim]});d["nodes"].append({"name":"skinned_body","mesh":0,"skin":0});d["nodes"][0]["children"].append(len(d["nodes"])-1)
    max_local=0
    for name,clip in CLIPS.items():
        dur=clip[0];ts=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32)
        tracks,yaw=rotation_tracks(pr,ts,bu,clip);max_local=max(max_local,float(np.abs(yaw).max()))
        an={"name":name,"samplers":[],"channels":[]};ti=g.acc(ts,"SCALAR",5126,mm=True)
        for i in range(len(pos)):
            ai=g.acc(tracks[:,i].astype("<f4"),"VEC4",5126)
            an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":i,"target":{"node":i+1,"path":"rotation"}})
        d["animations"].append(an)
    model=out/(pr["key"]+"_original.glb");g.save(model)
    topo=body_check(model)
    if not topo["closedOrientedBody"]:raise ValueError("closed body topology failed")
    topo.pop("file",None);topo["fullModelPrintability"]="NOT_EVALUATED"
    tail=.95;rx,ry=radii(tail)
    receipt={"schema":"sea-ledger-elongate-family-candidate-v1","species":species,"lod":lod,"source_sha256":sha(reference),"glb":model.name,"glb_sha256":sha(model),"triangles":len(T),"joints":len(pos),"clips":list(CLIPS),"mesh_surfaces":1,"source_bounds":{"lateral":sb,"dorsal":tb},"tail_vertical_to_lateral_radius_ratio":ry/rx,"max_local_yaw_rad":max_local,"body_topology":topo,"physical_scale_basis":pr["length_basis"],"status":"REVIEW_HOLD","source_anatomy_limit":pr["anatomy"],"native_render_verified":False,"visual_approval":False,"production_activation":False}
    (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--species",choices=SUPPORTED,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.species,a.reference,a.output,a.lod)))
