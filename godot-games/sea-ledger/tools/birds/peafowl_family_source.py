#!/usr/bin/env python3
"""Exact peafowl folded-train source; existing avian loft, grafted train/crest.
Closed-train grounded motion only; no unobserved spread fan or flight.
"""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from birds import compact_galliform_source as core,raptor_family_source as common
sha=common.sha
CLIPS={"Idle":(2.8,True),"Walk":(1.35,True),"Peck":(1.4,False),"Alert":(1.35,False),"Preen":(2.2,False),"Train_Sway":(2.8,True),"Train_Raise":(2.5,False)}
def views(ref,p):
 if sha(ref)!=p["source_sha256"]:raise ValueError("source changed")
 im=Image.open(ref);a=np.asarray(im,dtype=float);h,w=a.shape[:2]
 if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["image_size"]:raise ValueError("source format")
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if not np.array_equal(bg,p["background_rgb"]):raise ValueError("exact background changed")
 lab,k=nd.label(nd.binary_closing(np.max(abs(a-bg),axis=2)>p["threshold"],iterations=3));counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 if len(cs)!=3:raise ValueError("three source components required")
 cs.sort(key=lambda c:(c[1][1]>650,c[1][0]))
 if [list(c[1]) for c in cs]!=p["component_bounds"]:raise ValueError("source bounds changed")
 out=[]
 for i,b,n in cs:
  x0,y0,x1,y1=b;raw=a[y0:y1,x0:x1].copy();m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True);out.append((raw[nn[0],nn[1]],m,b,n))
 return out
def cropped(v,p):
 result=[]
 for view,y in zip(v[:2],p["head_top_y"]):
  rgb,m,b,n=view;x,y0,x1,y1=b;result.append((rgb[y-y0:],m[y-y0:],(x,y,x1,y1),n))
 return [*result,v[2]]
class Peafowl(common.Raptor):
 def __init__(self,v,p,lod):
  self.full=v
  super().__init__(cropped(v,p),p,lod)
 def source_colors(self,p,n):
  # The full original crest remains available above the torso crop.
  sv,fv=self.full[:2];sx=self.origin-p[:,2]/self.ss-sv[2][0];sy=self.ground-p[:,1]/self.ss-sv[2][1]
  fx=self.front_center+p[:,0]/self.fs-fv[2][0];fy=fv[1].shape[0]-1-p[:,1]/self.fs
  a=core.sample(sv[0],sx,sy);b=core.sample(fv[0],fx,fy);w=np.abs(n[:,0])**3+.03;u=np.maximum(n[:,2],0)**3+.03
  return np.c_[core.rgb_linear((a*w[:,None]+b*u[:,None])/(w+u)[:,None]),np.ones(len(p))]
 def body(self,out):
  original=(self.s,self.f);clipped=[]
  for view,polygon in zip(original,(self.profile["side_body_clip"],self.profile["front_body_clip"])):
   rgb,m,b,n=view;x,y,_,_=b;im=Image.new("1",(m.shape[1],m.shape[0]));ImageDraw.Draw(im).polygon([(a-x,c-y) for a,c in polygon],fill=1);clipped.append((rgb,m&np.asarray(im,dtype=bool),b,n))
  self.s,self.f=clipped
  try:super().body(out)
  finally:self.s,self.f=original
 def crest(self):
  p=self.profile
  for i,(row,front) in enumerate(zip(p["crest_side_tips"],p["crest_front_tips"])):
   root=self.side_world(p["crest_base"],(front-p["front_center_x"])*self.fs*.13);tip=self.side_world(row,(front-p["front_center_x"])*self.fs);d=tip-root
   self.path("visible representative crest shaft "+str(i+1),[root,root+d*.49,root+d*.89],[.0015,.0012,.00085],"head")
   # Actual blue crest tip is compact, not a full fan train.
   self.path("visible crest vane "+str(i+1),[root+d*.86,root+d*.96,tip],[.0024,.0065,.0022],"head")
 def train(self,out):
  p=self.profile;sv,dv=self.full[0],self.full[2];sx0,sy0,_,_=sv[2];dx0,dy0,_,_=dv[2];sm,dm=sv[1],dv[1]
  N,K=(50,28) if not self.mobile else (26,16);u=np.linspace(0,1,N);xs=np.linspace(p["train_side_x"][0],p["train_side_x"][1],N);lows=[];highs=[]
  for x in xs:
   vy=np.flatnonzero(sm[:,int(round(x-sx0))])+sy0
   if len(vy)<4:raise ValueError("incomplete side train station")
   lows.append(np.quantile(vy,.02));highs.append(np.quantile(vy,.98))
  lo=nd.gaussian_filter1d(lows,.6);hi=nd.gaussian_filter1d(highs,.6)
  # Train starts in observed back, and follows actual side droop and dorsal width.
  dx=np.interp(xs,[p["train_side_x"][0],p["train_side_x"][1]],p["dorsal_train_x"])
  widths=[];dmid=[]
  for x in dx:
   yy=np.flatnonzero(dm[:,int(round(x-dx0))])+dy0
   if len(yy)<3:raise ValueError("incomplete dorsal train section")
   widths.append((yy[-1]-yy[0])*.5*self.dscale);dmid.append((yy[0]+yy[-1])*.5)
  widths=np.asarray(widths);dmid=np.asarray(dmid);widths[-1]*=.35;widths[0]*=.50;widths[1]*=.75
  # Source third panel is horizontal; measure scale in longitudinal x, not image height.
  centers=np.c_[np.zeros(N),(self.ground-(lo+hi)*.5)*self.ss,(self.origin-xs)*self.ss];yr=(hi-lo)*self.ss*.5;yr[-1]*=.45;yr[0]*=.60;yr[1]*=.80
  th=np.arange(K)*2*np.pi/K;rings=np.stack(np.broadcast_arrays(widths[:,None]*np.sin(th),centers[:,1,None]+yr[:,None]*np.cos(th),centers[:,2,None]),axis=-1)
  pp,tt,nn=core.rings_mesh(rings);uv=np.stack(np.meshgrid(np.arange(K)/K,u),axis=-1).reshape(-1,2);uv=np.vstack((uv,[.5,0],[.5,1]))
  # Reuse common GLB UV seam strategy with exact side and dorsal blended texture.
  P=pp.tolist();T=[];No=nn.tolist();U=uv.tolist()
  for tri in tt:
   tri=tri.tolist();vals=[U[x][0] for x in tri]
   if max(vals)-min(vals)>.6:
    for k,z in enumerate(tri):
     if U[z][0]<.25:tri[k]=len(P);P.append(pp[z].tolist());No.append(nn[z].tolist());U.append([1,U[z][1]])
   T.append(tri)
  PP=np.asarray(P);TT=np.asarray(T);NN=np.asarray(No);UU=np.asarray(U)
  bones=["tail"];fractions=np.linspace(0,1,7)
  for k,f in enumerate(fractions[1:],1):
   n="train_"+str(k);pos=np.array([np.interp(f,u,centers[:,i]) for i in range(3)]);self.joint(n,bones[-1],pos);bones.append(n)
  self.names=list(self.rest)
  frac=np.clip(np.interp(PP[:,2],centers[::-1,2],u[::-1]),0,1);idx=np.minimum(5,np.floor(frac*6).astype(int));mix=frac*6-idx;J=np.array([[self.names.index(bones[i]),self.names.index(bones[i+1]),0,0] for i in idx]);W=np.c_[1-mix,mix,np.zeros(len(mix)),np.zeros(len(mix))]
  size=768 if not self.mobile else 384;U0,V=np.meshgrid(np.linspace(0,1,size),np.linspace(0,1,size));ang=U0*2*np.pi;x=np.interp(V,u,xs);y0=np.interp(V,u,(lo+hi)*.5);height=np.interp(V,u,yr)/self.ss;ddx=np.interp(V,u,dx);ddy=np.interp(V,u,dmid);ww=np.interp(V,u,widths)/self.dscale
  a=core.sample(sv[0],x-sx0,y0-height*np.cos(ang)-sy0);b=core.sample(dv[0],ddx-dx0,ddy+ww*np.sin(ang)-dy0);wa=np.abs(np.sin(ang))**3+.02;wb=np.maximum(np.cos(ang),0)**3+.02
  atlas=(a*wa[...,None]+b*wb[...,None])/(wa+wb)[...,None];Image.fromarray(np.uint8(np.clip(atlas,0,255))).save(out/"dorsal_atlas.png")
  self.add("source measured closed ornamental train",PP,TT,NN,None,1,UU,(J,W))
 def select_gait(self):
  self.gait_attempts["Walk"]=[]
  for factor in (.35,.26,.20,.12,.07):
   self.gait_factors["Walk"]=factor;ok=True
   try:
    for t in np.linspace(0,1,121):self.pose("Walk",float(t))
   except ValueError:ok=False
   self.gait_attempts["Walk"].append({"factor":factor,"reachable":ok})
   if ok:return
  raise ValueError("unreachable peafowl gait")
 def pose(self,clip,t):
  q=core.q;u=core.mathrig.pulse(t);w=np.sin(2*np.pi*t);qs={n:core.mathrig.ID for n in self.names};tr=np.zeros(3)
  if clip in ("Idle","Walk","Peck","Alert"):
   tr,qs=super().pose(clip,t)
   if clip=="Peck":qs["neck"]=q((1,0,0),28*u);qs["head"]=q((1,0,0),18*u)
   if clip=="Walk":
    for k in range(1,7):qs["train_"+str(k)]=q((0,1,0),.60*np.sin(2*np.pi*t-k*.22))
   return tr,qs
  if clip=="Preen":qs["neck"]=q((0,1,0),26*u);qs["head"]=q((1,0,0),23*u)
  if clip=="Train_Sway":
   for k in range(1,7):qs["train_"+str(k)]=q((0,1,0),2.2*np.sin(2*np.pi*t-k*.18))
  if clip=="Train_Raise":
   qs["tail"]=q((1,0,0),5*u)
   for k in range(1,7):qs["train_"+str(k)]=q((1,0,0),.6*u)
  return tr,qs
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-peafowl-closed-train-profile-v1" or species!=p["runtime_species"] or p["visual_approval"] or p["production_activation"]:raise ValueError("profile invalid")
 v=views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Peafowl(v,p,lod)
 b.dscale=(p["train_side_x"][1]-p["train_side_x"][0])*b.ss/(p["dorsal_train_x"][1]-p["dorsal_train_x"][0])
 b.body(out);b.limbs();b.crest();b.train(out);old=core.CLIPS;core.CLIPS=CLIPS
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-peafowl-closed-train-candidate-v1","species":species,"source_sha256":sha(ref),"profile_sha256":sha(profile),"source_panels":p["component_bounds"],"lod":lod,**r,"source_limit":p["source_limit"],"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
