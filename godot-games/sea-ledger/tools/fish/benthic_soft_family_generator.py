#!/usr/bin/env python3
"""Source-driven soft benthic body, tube feet and anterior oral tentacles.
Uses existing deterministic glTF exporter; no fish rig, no game application."""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import label,binary_fill_holes,distance_transform_edt,map_coordinates,median_filter
from scipy.interpolate import PchipInterpolator
from scipy.signal import find_peaks
from fish_gltf import GLB
from body_master_check import inspect as body_check
PROFILES=json.loads(Path(__file__).with_name("benthic_soft_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
def source_path(species):return PROFILES[species]["source_path"]
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def crop(im,b):x,y,z,w=b;return im[y:w,x:z]
def mask(im):
 bg=np.median(im[:24,:24].reshape(-1,3),axis=0);m=np.max(abs(im-bg),axis=2)>32
 lab,_=label(m);ct=np.bincount(lab.ravel());ct[0]=0
 return binary_fill_holes(lab==ct.argmax())
def interp(mask,xs,side):
 bounds=np.array([[np.flatnonzero(mask[:,x])[0],np.flatnonzero(mask[:,x])[-1]] for x in xs])
 # Restrict small single-pixel aliasing, while preserving observed overall taper.
 for k in range(2):bounds[:,k]=median_filter(bounds[:,k],size=5)
 q=np.unique(np.r_[0,np.arange(2,len(xs)-2,5),len(xs)-1]).astype(int)
 return [PchipInterpolator(xs[q],bounds[q,k]) for k in range(2)]
def source_sample(im,ma,x,y):
 near=distance_transform_edt(~ma,return_distances=False,return_indices=True);a=im[near[0],near[1]]
 return np.stack([map_coordinates(a[:,:,i],[y,x],order=1,mode="nearest") for i in range(3)],-1)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
CLIPS={"Idle":(5,1,.015,.10,True),"Crawl_Slow":(4,1,.045,1.0,True),"Crawl_Start":(3,1,.045,1.0,False),"Crawl_Stop":(3,1,.045,1.0,False),"Contract":(3.6,1,.12,.25,False),"Extend":(3.6,1,.12,.25,False),"Feeding_Tentacles":(4.2,1,.008,.2,True),"Rest":(6,1,.004,.05,True)}
def envelope(name,t,loop):
 if loop:return 1.
 ease=t*t*(3.-2.*t)
 if name=="Crawl_Start":return ease
 if name=="Crawl_Stop":return 1.-ease
 if name in ("Contract","Extend"):return math.sin(math.pi*t)**.8
 return math.sin(math.pi*t)**.8
def produce(sp,reference,out,lod):
 pr=PROFILES[sp];out=Path(out);reference=Path(reference)
 if sha(reference)!=pr["source_sha256"] or "assets" in out.resolve().parts:raise ValueError("source/path mismatch")
 raw=np.asarray(Image.open(reference).convert("RGB"))
 if list(raw.shape)!=pr["source_shape"]:raise ValueError("source dimensions changed")
 out.mkdir(parents=True,exist_ok=False)
 s,t,a=(crop(raw,pr[k]) for k in ("side_crop","dorsal_crop","anterior_crop"))
 sm,tm=mask(s),mask(t);u,v=pr["body_x"];xs=np.arange(u,v+1);sa,_=interp(sm,xs,True);ta,tz=interp(tm,xs,False)
 va=np.asarray(pr["body_ventral_anchors"]);sz=PchipInterpolator(va[:,0],va[:,1])
 scale=pr["length_m"]/(v-u);smid=float((sa((u+v)/2)+sz((u+v)/2))/2);tmid=float((ta((u+v)/2)+tz((u+v)/2))/2)
 def xyz(x):
  return np.array([((ta(x)+tz(x))/2-tmid)*scale,(smid-(sa(x)+sz(x))/2)*scale,(.5-(x-u)/(v-u))*pr["length_m"]])
 def radii(x):return float((tz(x)-ta(x))/2*scale),float((sz(x)-sa(x))/2*scale)
 nr,nt,ns,nl,W,H=pr[lod]
 # Independent soft segments parented to root, not an axial fish chain.
 bu=np.linspace(u,v,pr["segments"]);pos=[np.zeros(3),*[xyz(x) for x in bu]]
 names=["root"]+[f"segment_{i:02d}" for i in range(len(bu))];parents=[None]+[0]*len(bu)
 for i,x in enumerate(bu):
  pos.append(xyz(x)+[0,-radii(x)[1],0]);names.append(f"tube_foot_group_{i:02d}");parents.append(i+1)
 mouth_center=xyz(u);orals=[];front_center=np.asarray(pr["oral_front_center"])
 # Front panel perspective is not orthographic; observed radial landmarks are
 # scaled into source lateral anterior thickness, depth remains inferred.
 for i,(root,tip) in enumerate(pr["oral_tentacles"]):
  r=np.asarray(root)-front_center;d=np.asarray(tip)-front_center
  # 160px source front head radius corresponds to local anterior body radius.
  k=radii(u+28)[0]/160
  q0=mouth_center+np.array([r[0]*k,-r[1]*k,-.0025])
  q1=mouth_center+np.array([d[0]*k,-d[1]*k,.007+np.linalg.norm(d-r)*k*.4])
  # Root is inside anterior body, visible protrusion extends ahead.
  pos.append(q0);names.append(f"oral_{i:02d}");parents.append(1);orals.append((q0,q1,len(pos)-1,np.asarray(tip)))
 pos=np.asarray(pos)
 def bind(x):
  i=int(np.clip(np.searchsorted(bu,x),1,len(bu)-1));f=float(np.clip((x-bu[i-1])/(bu[i]-bu[i-1]),0,1))
  return [i,i+1,0,0],[1-f,f,0,0]
 parts=[]
 def addpart(P,T,UV,J,A,material):
  P=np.asarray(P,float);T=np.asarray(T,np.uint32);UV=np.asarray(UV,float);J=np.asarray(J,np.uint8);A=np.asarray(A,np.float32)
  sign=np.einsum("ij,ij->i",P[T[:,0]],np.cross(P[T[:,1]],P[T[:,2]])).sum()
  if sign<0:T=T[:,::-1].copy()
  N=np.zeros_like(P);F=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
  if np.any(np.linalg.norm(F,axis=1)<1e-13):raise ValueError("degenerate mesh")
  for j in range(3):np.add.at(N,T[:,j],F)
  # Weld normals across UV-seam duplicates, never weld separate anatomical parts.
  _,inv=np.unique(np.round(P,8),axis=0,return_inverse=True);nn=np.zeros((inv.max()+1,3));np.add.at(nn,inv,N);N=norm(nn[inv])
  parts.append((P,T,N,UV,J,A,material))
 P=[];T=[];UV=[];J=[];A=[]
 xr=np.linspace(u,v,nr)
 for x in xr:
  c=xyz(x);rx,ry=radii(x)
  if min(rx,ry)<=0:raise ValueError("invalid body section")
  for j,a0 in enumerate(np.linspace(0,2*np.pi,nt+1)):
   # Flatten the underside slightly, leave the source dorsal arch curved.
   yy=math.cos(a0);yy=yy if yy>=0 else -((-yy)**.67)
   P.append(c+[rx*math.sin(a0),ry*yy,0]);UV.append([(x-u)/(v-u),j/nt]);j0,w0=bind(x);J.append(j0);A.append(w0)
 for i in range(nr-1):
  for j in range(nt):
   q=i*(nt+1)+j;r=q+nt+1;T.extend([(q,r+1,r),(q,q+1,r+1)])
 for x,i,rev in ((u,0,True),(v,nr-1,False)):
  k=len(P);c=xyz(x);c[2]+=(-.003 if rev else -.0007);P.append(c);UV.append([(x-u)/(v-u),.5]);j0,w0=bind(x);J.append(j0);A.append(w0)
  for j in range(nt):
   q=(k,i*(nt+1)+j,i*(nt+1)+j+1);T.append(q[::-1] if rev else q)
 addpart(P,T,UV,J,A,0)
 body_pts=np.asarray(P)
 # Source color around the body. Mirrored flank, observed dorsal, unseen sole inferred.
 xx,aa=np.meshgrid(np.linspace(u,v,W),np.linspace(0,2*np.pi,H))
 sy=(sa(xx)+sz(xx))/2-(sz(xx)-sa(xx))/2*np.cos(aa)*.9
 ty=(ta(xx)+tz(xx))/2+(tz(xx)-ta(xx))/2*np.sin(aa)*.9
 sc=source_sample(s,sm,xx,sy);tc=source_sample(t,tm,xx,ty);blend=np.clip((np.cos(aa)-.45)/.55,0,1)[...,None]
 skin=np.uint8(np.clip(sc*(1-blend)+tc*blend,0,255)+.5)
 # Source ventral hidden: no invented detailed tube-foot texture beneath. Slight
 # naturally darker cap at source-visible oral center, actual tentacle texture separate.
 skin[:,0]=np.asarray(raw[1110:1130,608:631]).reshape(-1,3).mean(0).astype(np.uint8)
 Image.fromarray(skin).save(out/"body.jpg",quality=92,subsampling=0)
 # Source-sample visible pale tube-foot and oral surfaces. Use atlas from actual
 # side foot strip and front oral cluster instead of arbitrary colors.
 fx0,fx1=pr["foot_peak_search"];fx=np.arange(fx0,fx1)
 bottom=np.array([np.flatnonzero(sm[:,x])[-1] for x in fx]);trend=median_filter(bottom,size=25);delta=bottom-trend
 pi,_=find_peaks(delta,prominence=pr["foot_peak_prominence"],distance=pr["foot_peak_distance"],height=pr["foot_peak_threshold"])
 if len(pi)<25:raise ValueError("source tube-foot contour missing")
 feet=[(int(fx[i]),int(bottom[i]),int(delta[i])) for i in pi]
 strip=s[280:331,fx0:fx1];Image.fromarray(strip).resize((1024,128),Image.Resampling.LANCZOS).save(out/"feet.jpg",quality=92)
 Image.fromarray(raw[1042:1222,500:705]).resize((512,512),Image.Resampling.LANCZOS).save(out/"oral.jpg",quality=94)
 def appendage(q0,q1,radius,mat,bind0,bind1,uv0,uv1):
  axis=norm(q1-q0);seed=np.array([1.,0,0]) if abs(axis[0])<.8 else np.array([0.,0,1.]);e=norm(np.cross(axis,seed));b=np.cross(axis,e)
  pp=[];tt=[];uv=[];jj=[];ww=[]
  for k,f in enumerate(np.linspace(0,1,nl)):
   c=q0+(q1-q0)*f;rr=radius*(1-.32*f)*(.72+.28*math.sin(math.pi*f))
   for j,th in enumerate(np.linspace(0,2*np.pi,ns+1)):
    pp.append(c+rr*(e*math.cos(th)+b*math.sin(th)));uv.append([uv0[0]*(1-f)+uv1[0]*f,uv0[1]*(1-f)+uv1[1]*f])
    # Body attachment exact at base; local foot/tentacle motion increases distally.
    ids,weights=bind0 if f<.2 else bind1
    jj.append(ids);ww.append(weights)
  for k in range(nl-1):
   for j in range(ns):
    x=k*(ns+1)+j;y=x+ns+1;tt.extend([(x,y+1,y),(x,x+1,y+1)])
  for k,c,rev,bindx,uvx in ((0,q0-axis*radius*.2,True,bind0,uv0),(nl-1,q1+axis*radius*.35,False,bind1,uv1)):
   idx=len(pp);pp.append(c);uv.append(uvx);jj.append(bindx[0]);ww.append(bindx[1])
   for j in range(ns):
    tri=(idx,k*(ns+1)+j,k*(ns+1)+j+1);tt.append(tri[::-1] if rev else tri)
  addpart(pp,tt,uv,jj,ww,mat)
 contact=[];footroots=[]
 for x,y,height in feet:
  c=xyz(x);rx,ry=radii(x);i=int(np.argmin(abs(bu-x)));anchor=i+1;footid=1+len(bu)+i
  length=max(5.,y-float(sz(x)))*scale;radius=max(2.5,min(4.,height*.26))*scale
  # One observed flank row and mirrored hidden row; roots inset into the same
  # body surface, all attachments retained. No external fin geometry.
  for sign in (-1,1):
   q0=c+np.array([sign*rx*.42,-ry*.86,0]);q1=np.array([q0[0]+sign*radius*.5,(smid-y)*scale,q0[2]])
   appendage(q0,q1,radius,1,bind(x),([footid,0,0,0],[1,0,0,0]),[(x-fx0)/(fx1-fx0),.40],[(x-fx0)/(fx1-fx0),min(.98,max(.45,(y-280)/51))]);footroots.append(q0)
 for q0,q1,bi,tip in orals:
  # Source anterior tip positions drive the observed arrangement, depth inferred.
  # First ring enters the anterior body: cap and tentacles intentionally overlap.
  appendage(q0,q1,.0015,2,([1,0,0,0],[1,0,0,0]),([bi,0,0,0],[1,0,0,0]),[(tip[0]-500)/205,.34],[(tip[0]-500)/205,(tip[1]-1042)/180])
 g=GLB("Sea Ledger source-derived soft benthic family");d=g.j
 for f in ("body","feet","oral"):
  tex=g.tx(out/(f+".jpg"),"image/jpeg");d["materials"].append({"name":f,"doubleSided":False,"pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"metallicFactor":0,"roughnessFactor":.63 if f=="body" else .53}})
 d["nodes"].append({"name":pr["key"],"children":[1]})
 for i,n in enumerate(names):d["nodes"].append({"name":n,"translation":(pos[i]-(pos[parents[i]] if parents[i] is not None else 0)).tolist()})
 for i,j in enumerate(parents):
  if j is not None:d["nodes"][j+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(pos),1,1));ib[:,3,:3]=-pos;d["skins"].append({"joints":list(range(1,len(pos)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
 prim=[]
 for mat in range(3):
  group=[p for p in parts if p[-1]==mat];ofs=np.cumsum([0]+[len(p[0]) for p in group[:-1]]);P=np.concatenate([p[0] for p in group]);T=np.concatenate([p[1]+o for p,o in zip(group,ofs)]);N,UV,J,A=[np.concatenate([p[k] for p in group]) for k in (2,3,4,5)]
  prim.append({"attributes":{"POSITION":g.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(UV.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(J,"VEC4",5121,34962),"WEIGHTS_0":g.acc(A.astype("<f4"),"VEC4",5126,34962)},"indices":g.acc(T.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat})
 d["meshes"].append({"name":sp,"primitives":prim});d["nodes"].append({"name":"skinned_soft_body","mesh":0,"skin":0});d["nodes"][0]["children"].append(len(d["nodes"])-1)
 # Independent segment translations and volume-tending radial scales: actual
 # propagating contractions, not fish yaw. Feet flex in groups, oral tips flex.
 nseg=len(bu)
 for name,(duration,cycles,amp,foot_amp,loop) in CLIPS.items():
  ts=np.linspace(0,duration,int(duration*24)+1,dtype=np.float32);an={"name":name,"samplers":[],"channels":[]};ti=g.acc(ts,"SCALAR",5126,mm=True)
  def channel(i,path,values,ty):
   ai=g.acc(np.asarray(values,dtype="<f4"),ty,5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":path}})
  for i in range(1,nseg+1):
   x=(bu[i-1]-u)/(v-u);tr=[];sc=[]
   for tt in ts/duration:
    phase=2*math.pi*cycles*(0. if loop and tt>=.999999 else tt)
    tt=float(tt);env=envelope(name,tt,loop)
    ease=tt*tt*(3.-2.*tt)
    if name in ("Contract","Extend"):
     shrink=1-amp*(ease if name=="Contract" else 1-ease);shift=0.;local=shrink
    else:
     shift=amp*.40*math.sin(phase-2*math.pi*x)*math.sin(math.pi*x)*env
     shrink=1-amp*.55*(.5-.5*math.cos(phase))*env
     local=np.clip(shrink-amp*.4*math.cos(phase-2*math.pi*x)*env,.82,1.18)
    z=pos[i,2]*shrink+pr["length_m"]*shift
    tr.append([pos[i,0],pos[i,1],z]);sc.append([local**-.5,local**-.5,local])
   channel(i,"translation",tr,"VEC3");channel(i,"scale",sc,"VEC3")
  for j in range(nseg):
   i=nseg+1+j;rest=pos[i]-pos[parents[i]];vals=[]
   for tt in ts/duration:
    phase=2*math.pi*(0. if loop and tt>=.999999 else tt)-2*math.pi*j/(nseg-1)
    env=envelope(name,float(tt),loop)
    vals.append(rest+[0,.0018*foot_amp*math.sin(phase)*env,0])
   channel(i,"translation",vals,"VEC3")
  for j in range(len(orals)):
   i=1+2*nseg+j;vals=[]
   for tt in ts/duration:
    phase=2*math.pi*(0. if loop and tt>=.999999 else tt)+j*.7;env=envelope(name,float(tt),loop)
    ang=(.15 if name=="Feeding_Tentacles" else .045)*math.sin(phase)*env
    vals.append([math.sin(ang/2),0,0,math.cos(ang/2)])
   channel(i,"rotation",vals,"VEC4")
  d["animations"].append(an)
 model=out/(pr["key"]+"_original.glb");g.save(model);topo=body_check(model);topo.pop("file",None);topo["fullModelPrintability"]="NOT_EVALUATED_INTENTIONAL_APPENDAGE_ATTACHMENTS"
 if not topo["closedOrientedBody"]:raise ValueError("body topology")
 receipt={"schema":"sea-ledger-benthic-soft-candidate-v1","species":sp,"lod":lod,"source_sha256":sha(reference),"glb":model.name,"glb_sha256":sha(model),"triangles":sum(len(p[1]) for p in parts),"joints":len(pos),"clips":list(CLIPS),"observed_foot_peaks":feet,"modeled_feet":len(footroots),"oral_tentacle_landmarks":pr["oral_tentacles"],"body_topology":topo,"attachment_basis":"subsurface tube-foot roots and anterior oral overlap intentional; hidden sole/rows inferred","status":"REVIEW_HOLD","limits":pr["limits"],"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--species",choices=SUPPORTED,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();r=produce(a.species,a.reference,a.output,a.lod);print(json.dumps({k:v for k,v in r.items() if k not in ("observed_foot_peaks","oral_tentacle_landmarks")}))
