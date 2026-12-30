#!/usr/bin/env python3
"""Exact-source compact galliform specialist. Reuses the existing source
segmentation/continuous silhouette-loft and generic sagittal gait math.
Independent short-beaked, separated-toe, non-fan compact bird profile.
No waterfowl/turkey mesh reused; no active asset or taxonomy approval.
"""
import argparse, hashlib,json,math,sys,re
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial.transform import Rotation
try:
 from .turkey_native_mesh import read_source,sample,norm,unit
 from . import galliform_turkey as mathrig
except ImportError:
 from turkey_native_mesh import read_source,sample,norm,unit
 import galliform_turkey as mathrig
try:
 from ..fish.fish_gltf import GLB
except ImportError:
 sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"fish"))
 from fish_gltf import GLB

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text())
CLIPS={"Idle":(2.,True),"Walk":(.82,True),"Run":(.46,True),"Peck":(.8,False),"Alert":(.7,False),"Fly_Takeoff":(.58,False),"Fly_Flap":(.31,True),"Fly_Glide":(.72,True),"Fly_Land":(.68,False),"Flee_Start":(.47,False)}
def q(axis,deg):return mathrig.axis(axis,deg)
def qmul(a,b):return mathrig.qmul(tuple(a),tuple(b))
def qblend(a,b,t):
 a=np.asarray(a);b=np.asarray(b)
 if np.dot(a,b)<0:b=-b
 return tuple(unit(a*(1-t)+b*t))
def rgb_linear(rgb):
 s=np.clip(rgb/255.,0,1);return np.where(s<=.04045,s/12.92,((s+.055)/1.055)**2.4)
def closed_mesh(p,t):
 p=np.asarray(p,float);t=np.asarray(t,np.int32)
 a=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
 if np.any(np.linalg.norm(a,axis=1)<1e-11):raise ValueError("degenerate measured geometry")
 v=np.sum(np.einsum("ij,ij->i",p[t[:,0]],np.cross(p[t[:,1]],p[t[:,2]])))/6
 if v<0:t=t[:,::-1].copy()
 n=norm(p,t)
 weld=np.rint(p*1e7).astype(np.int64);_,inv=np.unique(weld,axis=0,return_inverse=True)
 z=inv[t];edges=np.sort(np.concatenate((z[:,[0,1]],z[:,[1,2]],z[:,[2,0]])),axis=1)
 _,counts=np.unique(edges,axis=0,return_counts=True)
 if np.any(counts!=2):raise ValueError("non-watertight measured component")
 return p,t,n
def rings_mesh(rings):
 n=len(rings[0]);p=np.asarray(rings).reshape(-1,3);t=[]
 for k in range(len(rings)-1):
  for i in range(n):
   j=(i+1)%n;a=k*n+i;b=k*n+j;c=a+n;d=b+n;t.extend(((a,c,b),(b,c,d)))
 for k in (0,len(rings)-1):
  idx=len(p);p=np.vstack((p,np.mean(rings[k],axis=0)))
  for i in range(n):
   a=k*n+i;b=k*n+(i+1)%n;t.append((idx,b,a) if k==0 else (idx,a,b))
 return closed_mesh(p,t)
def validate(reference,profile):
 d=read(profile)
 if (d.get("schema")!="sea-ledger-compact-galliform-profile-v1" or not re.fullmatch(r"[a-z][a-z0-9_]{0,79}",str(d.get("runtime_species",""))) or not str(d.get("display_label","")).strip()
  or not str(d.get("source_subject","")).startswith("creative_") or d.get("source_sha256")!=sha(reference)
  or d.get("visual_approval") is not False or d.get("production_activation") is not False):
  raise ValueError("exact game-aligned compact galliform profile identity refused")
 views=read_source(reference,d["source_sha256"])
 if [list(v[2]) for v in views]!=d.get("component_bounds"):raise ValueError("source layout changed")
 return d,views
class Bird:
 def __init__(self,views,profile,lod):
  self.s,self.f,self.d=views;self.profile=profile;self.mobile=lod=="mobile";self.parts=[]
  self.height=float(profile["authoring_height_m"]);self.ss=self.height/(self.s[1].shape[0]-1);self.fs=self.height/(self.f[1].shape[0]-1)
  self.origin=profile["side_origin_x"];self.ground=self.s[2][3]-1;self.front_center=profile["front_center_x"]
  self.rest={};self.parents={};self.fold={};self.wing_repairs=[];self.wing_scale={};self.gait_factors={};self.gait_attempts={};self.dscale=(profile["side_tail_tip"][0]-profile["side_beak_tip"][0])*self.ss/self.d[1].shape[0]
  self.joint("root",None,[0,0,0]);self.joint("pelvis","root",self.side_world(profile["side_pelvis"]));self.joint("chest","pelvis",self.side_world(profile["side_chest"]))
  self.joint("neck","chest",self.side_world(profile["side_neck"]));self.joint("head","neck",self.side_world(profile["side_head"]));self.joint("beak","head",self.side_world(profile["side_beak_base"]))
  self.joint("tail","pelvis",self.side_world(profile["side_tail_base"]))
  for lab,sign in (("L",1),("R",-1)):
   cx=abs(profile["front_foot_centers"][lab]-self.front_center)*self.fs
   for k,name in enumerate(("hip","knee","hock","foot")):
    parent="pelvis" if k==0 else ("hip","knee","hock")[k-1]+"_"+lab
    self.joint(name+"_"+lab,parent,self.side_world(profile["side_leg"][k],sign*cx))
   foot=self.rest["foot_"+lab];front_len=abs(profile["side_forward_toe"][0]-profile["side_leg"][-1][0])*self.ss
   rear_len=abs(profile["side_rear_toe"][0]-profile["side_leg"][-1][0])*self.ss
   toe_span=profile["front_toe_span_px"]*self.fs
   for k,(dx,dz) in enumerate(((-toe_span*.42,front_len*.72),(0,front_len),(toe_span*.42,front_len*.72),(toe_span*.20,-rear_len))):
    root=foot+np.array([sign*dx*.15,-foot[1]*.25,dz*.12])
    tip=np.array([foot[0]+sign*dx,0,foot[2]+dz]);self.joint("toe%d_%s"%(k+1,lab),"foot_"+lab,root)
    self.joint("toe%d_tip_%s"%(k+1,lab),"toe%d_%s"%(k+1,lab),tip)
  self.names=list(self.rest)
 def side_world(self,point,x=0.):return np.array([x,(self.ground-point[1])*self.ss,(self.origin-point[0])*self.ss])
 def joint(self,name,parent,pos):
  if name in self.rest or (parent and parent not in self.rest):raise ValueError("invalid compact rig graph")
  self.rest[name]=np.asarray(pos,float);self.parents[name]=parent
 def source_colors(self,p,n):
  sx=self.origin-p[:,2]/self.ss-self.s[2][0];sy=self.ground-p[:,1]/self.ss-self.s[2][1]
  fx=self.front_center+p[:,0]/self.fs-self.f[2][0];fy=self.f[1].shape[0]-1-p[:,1]/self.fs
  a=sample(self.s[0],sx,sy);b=sample(self.f[0],fx,fy);w=np.abs(n[:,0])**3+.03;v=np.maximum(n[:,2],0)**3+.03
  return np.c_[rgb_linear((a*w[:,None]+b*v[:,None])/(w+v)[:,None]),np.ones(len(p))]
 def add(self,name,p,t,n,bone,material,uv=None,weights=None):
  self.parts.append((name,p,t,n,bone,material,uv,weights))
 def body_weights(self,p):
  y=p[:,1];z=p[:,2];pel=self.rest["pelvis"];ch=self.rest["chest"];neck=self.rest["neck"];head=self.rest["head"]
  nc=np.clip((y-ch[1])/max(.01,neck[1]-ch[1]),0,1)
  hd=np.clip((y-neck[1])/max(.01,head[1]-neck[1]),0,1)
  ct=np.clip((z-pel[2])/max(.01,ch[2]-pel[2]),0,1)
  ids=np.tile([self.names.index(n) for n in ("pelvis","chest","neck","head")],(len(p),1))
  w=np.stack(((1-nc)*(1-ct),(1-nc)*ct,nc*(1-hd),nc*hd),axis=1)
  return ids,w
 def body(self,out):
  sm=self.s[1];fm=self.f[1];hs,ws=sm.shape;hf,wf=fm.shape;x0,y0,_,_=self.s[2]
  rows=np.arange(0,self.profile["side_core_bottom_y"]-y0+1)
  lo=[];hi=[];width=[]
  b=self.profile["side_beak_base"];tip=self.profile["side_beak_tip"];tail=self.profile["side_tail_base"]
  for row in rows:
   x=np.flatnonzero(sm[row])+x0;yy=row+y0
   if self.profile["side_beak_cut_y"][0]<=yy<=self.profile["side_beak_cut_y"][1]:x=x[x>=b[0]-5]
   if yy>tail[1]-85:x=x[x<=tail[0]+26+max(0,yy-tail[1])*.65]
   lo.append((self.origin-x[-1])*self.ss if len(x) else np.nan);hi.append((self.origin-x[0])*self.ss if len(x) else np.nan)
   yf=int(round(row*hf/hs));fx=np.flatnonzero(fm[min(hf-1,yf)])
   width.append(max(.002,(fx[-1]-fx[0])*self.fs*.5) if len(fx)>2 else np.nan)
  def fill(v):
   a=np.asarray(v);ix=np.flatnonzero(np.isfinite(a))
   if len(ix)<.8*len(rows):raise ValueError("incomplete measured silhouette")
   return nd.gaussian_filter1d(np.interp(rows,ix,a[ix]),2)
  lo,hi,width=map(fill,(lo,hi,width));cnt,seg=(68,42) if not self.mobile else (34,22)
  rr=np.linspace(rows[0],rows[-1],cnt);lo=np.interp(rr,rows,lo);hi=np.interp(rr,rows,hi);xr=np.interp(rr,rows,width)
  taper=np.minimum(1,np.minimum((np.arange(cnt)+1)/3,(cnt-np.arange(cnt))/4))
  zr=np.maximum(.001,(hi-lo)*.5)*taper;xc=xr*taper;zc=(hi+lo)*.5;yy=(self.ground-(rr+y0))*self.ss
  th=np.arange(seg)*2*math.pi/seg
  rings=np.stack(np.broadcast_arrays(xc[:,None]*np.sin(th),yy[:,None],zc[:,None]+zr[:,None]*np.cos(th)),axis=-1)
  p,t,n=rings_mesh(rings)
  # Duplicated UV seam only; geometry accessor normals welded.
  uv0=np.stack(np.meshgrid(np.arange(seg)/seg,np.linspace(0,1,cnt)),axis=-1).reshape(-1,2);uv0=np.vstack((uv0,[.5,0],[.5,1]))
  # Duplicate crossing seam vertices with u=1 (texture interpolation continuity).
  pp=p.tolist();nn=n.tolist();uv=uv0.tolist();faces=[]
  for tri in t:
   tri=tri.tolist();us=[uv[x][0] for x in tri]
   if max(us)-min(us)>.6:
    for k,z in enumerate(tri):
     if uv[z][0]<.25:
      tri[k]=len(pp);pp.append(p[z].tolist());nn.append(n[z].tolist());uv.append([1,uv[z][1]])
   faces.append(tri)
  p=np.asarray(pp);n=np.asarray(nn);t=np.asarray(faces);uv=np.asarray(uv)
  size=768 if not self.mobile else 384;u,v=np.meshgrid(np.linspace(0,1,size),np.linspace(0,1,size))
  zmid=np.interp(v,np.linspace(0,1,cnt),zc);wx=np.interp(v,np.linspace(0,1,cnt),xc);wz=np.interp(v,np.linspace(0,1,cnt),zr);row=np.interp(v,np.linspace(0,1,cnt),rr)
  ang=u*2*np.pi;xx=wx*np.sin(ang);zz=zmid+wz*np.cos(ang)
  sx=self.origin-zz/self.ss-x0;sy=row;fx=self.front_center+xx/self.fs-self.f[2][0];fy=row*hf/hs
  a=sample(self.s[0],sx,sy);b=sample(self.f[0],fx,fy);wa=np.abs(np.sin(ang))**4+.03;wb=np.maximum(np.cos(ang),0)**4+.015
  atlas=(a*wa[...,None]+b*wb[...,None])/(wa+wb)[...,None]
  Image.fromarray(np.uint8(np.clip(atlas,0,255))).save(out/"body_atlas.png")
  self.add("continuous source silhouette loft",p,t,n,None,0,uv,self.body_weights(p))
  self.sections=cnt;self.body_envelope=(yy[::-1],zc[::-1],zr[::-1],xc[::-1])
 def tube(self,name,a,b,ra,rb,bone,material=2):
  a=np.asarray(a);b=np.asarray(b);d=unit(b-a)
  cross=unit(np.cross(d,[1,0,0] if abs(d[0])<.85 else [0,0,1]));v=unit(np.cross(d,cross));n=12 if not self.mobile else 8;theta=np.arange(n)*2*np.pi/n
  rings=[]
  for f,rad in ((0,ra*.75),(.18,ra),(.78,rb),(1,rb*.65)):
   rings.append((a+(b-a)*f)+rad*(cross*np.cos(theta)[:,None]+v*np.sin(theta)[:,None]))
  p,t,norms=rings_mesh(rings);self.add(name,p,t,norms,bone,material)
 def limbs(self):
  b=self.rest["beak"];tip=self.side_world(self.profile["side_beak_tip"]);r=self.profile["beak_radius_px"]*self.ss
  self.tube("short source beak",b,tip,r,.0014,"beak")
  for lab in ("L","R"):
   names=[n+"_"+lab for n in ("hip","knee","hock","foot")]
   r=[x*self.ss for x in self.profile["leg_radii_px"]]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=unit(b-a)
    self.tube("measured bent leg "+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,5):
    bone="toe%d_%s"%(k,lab);tip="toe%d_tip_%s"%(k,lab)
    root=self.rest[bone];end=self.rest[tip];foot=self.rest["foot_"+lab]
    d=unit(root-foot);self.tube("attached digit root "+bone,foot-d*.0015,root+d*.0015,.0031,.0027,"foot_"+lab)
    mid=root*.45+end*.55;mid[1]=max(.002,mid[1]+.0018)
    d0=unit(mid-root);d1=unit(end-mid)
    self.tube("proximal separated digit "+bone,root-d0*.001,mid+d0*.0009,.0027,.0018,bone)
    self.tube("distal separated digit "+bone,mid-d1*.0009,end,.0018,.0008,bone)
 def outline(self,box,center,angle_count):
  # Sample separated observed wing/tail mask, not a generic polygon.
  x0,y0,_,_=self.d[2];m=self.d[1]
  a,b,c,d=box;a-=x0;c-=x0;b-=y0;d-=y0
  mm=np.zeros_like(m);mm[max(0,b):min(m.shape[0],d+1),max(0,a):min(m.shape[1],c+1)]=m[max(0,b):min(m.shape[0],d+1),max(0,a):min(m.shape[1],c+1)]
  cx,cy=center[0]-x0,center[1]-y0
  if not mm[int(cy),int(cx)]:raise ValueError("wing center outside source")
  angles=np.arange(angle_count)*2*np.pi/angle_count;rr=np.arange(0,500,.5);edge=[]
  for th in angles:
   x=np.rint(cx+rr*np.cos(th)).astype(int);y=np.rint(cy+rr*np.sin(th)).astype(int)
   v=(x>=0)&(x<mm.shape[1])&(y>=0)&(y<mm.shape[0]);hit=np.zeros(len(rr),bool);hit[v]=mm[y[v],x[v]]
   ids=np.flatnonzero(hit)
   if not len(ids) or ids[0]!=0:raise ValueError("unmeasured wing radial boundary")
   r=rr[ids[-1]]-.2;edge.append([center[0]+r*np.cos(th),center[1]+r*np.sin(th)])
  return np.asarray(edge)
 def plate(self,name,box,center,mapper,bone,weight_fn=None,thickness=.0018):
  count=60 if not self.mobile else 32;rings=8 if not self.mobile else 4;edge=self.outline(box,center,count)
  p=[];uv=[];f=[];ends=[];source_xy=[]
  for top in (True,False):
   centerid=len(p);p.append(mapper(np.asarray(center),(thickness if top else -thickness)));source_xy.append(center)
   ringids=[]
   for k in range(1,rings+1):
    r=k/rings;ids=[]
    for e in edge:
     xy=np.asarray(center)+(e-center)*r;ids.append(len(p));p.append(mapper(xy,(thickness if top else -thickness)*(.35+.65*(1-r*r))));source_xy.append(xy)
    ringids.append(ids)
   for i in range(count):
    j=(i+1)%count;f.append([centerid,ringids[0][i],ringids[0][j]] if top else [centerid,ringids[0][j],ringids[0][i]])
    for k in range(rings-1):
     a,b,c,d=ringids[k][i],ringids[k][j],ringids[k+1][i],ringids[k+1][j]
     f.extend([[a,c,d],[a,d,b]] if top else [[a,d,c],[a,b,d]])
   ends.append(ringids[-1])
  for i in range(count):
   j=(i+1)%count;a,b=ends[0][i],ends[0][j];c,d=ends[1][i],ends[1][j];f.extend([[a,c,d],[a,d,b]])
  p,t,n=closed_mesh(p,f);xy=np.asarray(source_xy);x0,y0,_,_=self.d[2];uv=(xy-[x0,y0])/[self.d[1].shape[1]-1,self.d[1].shape[0]-1]
  self.add(name,p,t,n,bone,1,uv,weight_fn(xy) if weight_fn else None)
 def wings(self,out):
  self.names=list(self.rest)
  for lab,sign in (("L",1),("R",-1)):
   w=self.profile["dorsal_wings"][lab];anchor=np.asarray(w["anchor"]);box=w["box"]
   shoulder=self.side_world(self.profile["side_wing_root"],sign*self.profile["front_wing_root_lateral_px"]*self.fs)
   yy,zc,zr,xc=self.body_envelope;cy=float(np.interp(shoulder[1],yy,zc));rr=float(np.interp(shoulder[1],yy,zr));xx=float(np.interp(shoulder[1],yy,xc))
   surface=xx*math.sqrt(max(0,1-((shoulder[2]-cy)/max(rr,.001))**2))
   old_x=shoulder[0];shoulder[0]=sign*max(.012,surface-.0025)
   if surface<.012:raise ValueError("measured wing root outside core envelope")
   # Orthogonal compact wing folded basis: lateral span maps aft, dorsal chord maps down.
   F=np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
   if abs(np.linalg.det(F)-1)>1e-6:raise ValueError("fold basis")
   span=max(abs(box[0]-anchor[0]),abs(box[2]-anchor[0]))
   source_fold=self.side_world(self.profile["side_wing_tip"])-self.side_world(self.profile["side_wing_root"])
   span_ratio=min(1.,max(.45,abs(source_fold[2])/max(.001,span*self.dscale)))
   chord_ratio=min(1.,max(.55,abs(source_fold[1])/max(.001,(box[3]-box[1])*self.dscale)))
   def mapxy(xy,h):return shoulder+F@np.array([(xy[0]-anchor[0])*self.dscale*span_ratio,h,(anchor[1]-xy[1])*self.dscale*chord_ratio])
   self.wing_scale[lab]=np.array([1.,1./chord_ratio,1./span_ratio])
   self.wing_repairs.append({"wing":lab,"original_shoulder_x_m":float(old_x),"measured_surface_x_m":surface,"inward_anchor_x_m":float(shoulder[0]),"span_fold_ratio":span_ratio,"chord_fold_ratio":chord_ratio})
   bones=[]
   for i,x in enumerate((0,.40,.73,1.0)):
    name="wing_"+("shoulder","elbow","wrist","tip")[i]+"_"+lab;parent="chest" if i==0 else bones[-1]
    self.joint(name,parent,mapxy(anchor+np.array([sign*span*x,span*.13*x]),0));bones.append(name)
   self.names=list(self.rest)
   def weights(xy):
    frac=np.clip(abs(xy[:,0]-anchor[0])/span,0,1);stations=np.array([0,.40,.73,1.]);ii=np.clip(np.searchsorted(stations,frac,side="right")-1,0,2);r=(frac-stations[ii])/(stations[ii+1]-stations[ii])
    ids=np.array([[self.names.index(bones[k]),self.names.index(bones[k+1]),0,0] for k in ii]);return ids,np.stack((1-r,r,np.zeros(len(r)),np.zeros(len(r))),axis=1)
   # Defer skin index resolution until both wings appended; prior names order is stable.
   self.plate("observed dorsal wing "+lab,box,w["center"],mapxy,None,weights)
   self.fold[lab]=tuple(Rotation.from_matrix(F.T).as_quat())
  tb=self.profile["dorsal_tail"];base=self.rest["tail"];tip=self.side_world(self.profile["side_tail_tip"]);direction=unit(tip-base)
  side_len=np.linalg.norm(tip-base);anchor=np.asarray(tb["anchor"]);dy=tb["box"][3]-anchor[1]
  def tailmap(xy,h):
   p=base+direction*side_len*((xy[1]-anchor[1])/dy);return p+np.array([(xy[0]-anchor[0])*self.dscale*.65,h,0])
  self.plate("observed compact tail outline",tb["box"],tb["center"],tailmap,"tail",thickness=self.profile["tail_thickness_m"])
  Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/"dorsal_atlas.png")
  self.names=list(self.rest)
 def select_gait(self):
  # Bounded exact reachability control: choose largest existing gait factor
  # whose source-measured knee/hock/foot can reach every sampled target.
  for clip,values in (("Walk",(.40,.32,.24,.16,.08)),("Run",(.55,.44,.33,.22,.11))):
   self.gait_attempts[clip]=[]
   for factor in values:
    self.gait_factors[clip]=factor;ok=True
    try:
     for t in np.linspace(0,1,121):self.pose(clip,float(t))
    except ValueError:ok=False
    self.gait_attempts[clip].append({"factor":factor,"reachable":ok})
    if ok:break
   else:raise ValueError("no bounded reachable gait")
 def pose(self,clip,t):
  S=mathrig.smooth;P=mathrig.pulse;ID=mathrig.ID;qs={n:ID for n in self.names};tr=np.zeros(3)
  if clip in ("Walk","Run"):
   stance=.62 if clip=="Walk" else .54;factor=self.gait_factors.get(clip,.40 if clip=="Walk" else .55)
   for lab,offset in (("L",0.),("R",.5)):
    knee,hock,foot=[self.rest[n+"_"+lab] for n in ("knee","hock","foot")]
    l1=np.linalg.norm(hock-knee);l2=np.linalg.norm(foot-hock);phase=(t+offset)%1
    # Short gait constrained by exact measured segment lengths; no stretching.
    stride=factor*(l1+l2);lift=.12*(l1+l2)
    if phase<stance:z=foot[2]+stride*(.5-phase/stance);y=foot[1]
    else:u=(phase-stance)/(1-stance);z=foot[2]+stride*(-.5+S(u));y=foot[1]+lift*P(u)
    target=np.array([foot[0],y,z])
    try:hk=np.array(mathrig.solve_leg(tuple(knee),tuple(target),l1,l2))
    except ValueError:raise ValueError("measured compact galliform gait unreachable")
    qk=mathrig.align(tuple(hock-knee),tuple(hk-knee));qh=mathrig.align(tuple(foot-hock),tuple(target-hk))
    qs["knee_"+lab]=qk;qs["hock_"+lab]=mathrig.qmul(mathrig.qinv(qk),qh);qs["foot_"+lab]=mathrig.qinv(qh)
   qs["neck"]=q((1,0,0),2*math.sin(4*np.pi*t))
  elif clip=="Idle":qs["head"]=q((0,1,0),3*math.sin(2*np.pi*t))
  elif clip=="Peck":qs["neck"]=q((1,0,0),27*P(t));qs["head"]=q((1,0,0),21*P(t))
  elif clip=="Alert":qs["head"]=q((0,1,0),18*math.sin(2*np.pi*t)*P(t))
  else:
   deploy=1 if clip in ("Fly_Flap","Fly_Glide") else (S(t) if clip in ("Fly_Takeoff","Flee_Start") else 1-S(t))
   flap=0 if clip=="Fly_Glide" else math.sin(2*np.pi*t)*deploy
   for lab,sign in (("L",1),("R",-1)):
    qs["wing_shoulder_"+lab]=qmul(q((0,0,1),sign*32*flap),qblend(ID,self.fold[lab],deploy))
    qs["wing_elbow_"+lab]=q((1,0,0),sign*9*flap);qs["wing_wrist_"+lab]=q((1,0,0),sign*5*flap)
    qs["hip_"+lab]=q((1,0,0),-18*deploy)
   qs["tail"]=q((1,0,0),-5*deploy)
  return tr,qs
 def write(self,out,lod):
  g=GLB("Sea Ledger exact source compact galliform candidate");j=g.j
  t0=g.tx(out/"body_atlas.png","image/png");t1=g.tx(out/"dorsal_atlas.png","image/png")
  j["materials"]=[{"name":"continuous observed side/front plumage","pbrMetallicRoughness":{"baseColorTexture":{"index":t0},"roughnessFactor":.75,"metallicFactor":0}},{"name":"observed dorsal wing/short tail; underside inferred","pbrMetallicRoughness":{"baseColorTexture":{"index":t1},"roughnessFactor":.76,"metallicFactor":0}},{"name":"source-projected beak and toes","pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"roughnessFactor":.65,"metallicFactor":0}}]
  j["nodes"]=[{"name":self.profile["runtime_species"],"children":[1]}]
  for n in self.names:
   pa=self.parents[n];j["nodes"].append({"name":n,"translation":(self.rest[n]-(self.rest[pa] if pa else 0)).tolist()})
  for i,n in enumerate(self.names):
   pa=self.parents[n]
   if pa:j["nodes"][1+self.names.index(pa)].setdefault("children",[]).append(i+1)
  ib=np.tile(np.eye(4),(len(self.names),1,1));ib[:,3,:3]=-np.asarray([self.rest[n] for n in self.names])
  j["skins"]=[{"joints":list(range(1,len(self.names)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
  tris=0;primitives=[]
  for name,p,t,n,bone,mat,uv,weights in self.parts:
   if weights:ids,we=weights
   else:ids=np.tile([self.names.index(bone),0,0,0],(len(p),1));we=np.tile([1.,0,0,0],(len(p),1))
   if np.max(abs(we.sum(1)-1))>1e-6:raise ValueError("invalid skin weight")
   att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"JOINTS_0":g.acc(ids.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(we.astype("<f4"),"VEC4",5126,34962)}
   if uv is not None:att["TEXCOORD_0"]=g.acc(uv.astype("<f4"),"VEC2",5126,34962)
   else:att["COLOR_0"]=g.acc(self.source_colors(p,n).astype("<f4"),"VEC4",5126,34962)
   primitives.append({"attributes":att,"indices":g.acc(t.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":mat});tris+=len(t)
  # Existing mobile/PC native candidate budgets.
  if tris>(6000 if lod=="mobile" else 16000):raise ValueError("triangle budget")
  j["meshes"]=[{"name":"compact source bird","primitives":primitives}]
  j["nodes"].append({"name":"compact bird mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
  self.select_gait()
  for clip,(dur,loop) in CLIPS.items():
   tt=np.linspace(0,dur,max(20,int(dur*60)+1),dtype="<f4");frames=[self.pose(clip,float(t/dur)) for t in tt]
   ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":clip,"samplers":[],"channels":[]}
   for i,n in enumerate(self.names):
    arr=np.asarray([x[1][n] for x in frames],dtype="<f4")
    if not np.all(np.isfinite(arr)) or np.max(abs(np.linalg.norm(arr,axis=1)-1))>1e-5:raise ValueError("invalid rotation")
    if np.max(abs(arr-np.array([0,0,0,1])))<1e-6:continue
    ai=g.acc(arr,"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
   if clip in ("Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"):
    for lab in ("L","R"):
     values=[]
     for t in tt/dur:
      deploy=1. if clip in ("Fly_Flap","Fly_Glide") else (mathrig.smooth(float(t)) if clip in ("Fly_Takeoff","Flee_Start") else 1-mathrig.smooth(float(t)))
      values.append(1+(self.wing_scale[lab]-1)*deploy)
     ai=g.acc(np.asarray(values,dtype="<f4"),"VEC3",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":1+self.names.index("wing_shoulder_"+lab),"path":"scale"}})
   if not an["channels"]:raise ValueError("empty clip")
   j["animations"].append(an)
  key=self.profile["runtime_species"];file=out/(key+".glb" if lod=="pc" else key+"_mobile.glb");g.save(file)
  return {"file":file.name,"sha256":sha(file),"bytes":file.stat().st_size,"triangles":tris,"joints":len(self.names),"clips":list(CLIPS),"parts":len(self.parts),"loft_sections":self.sections,"gait_attempts":self.gait_attempts,"wing_root_fold_measurements":self.wing_repairs}
def produce(reference,profile,out,lod):
 d,views=validate(reference,profile);out.mkdir(parents=True,exist_ok=False)
 b=Bird(views,d,lod);b.body(out);b.limbs();b.wings(out);result=b.write(out,lod)
 receipt={"schema":"sea-ledger-compact-galliform-candidate-v1","runtime_species":d["runtime_species"],"display_label":d["display_label"],"source_subject":d["source_subject"],"source_sha256":sha(reference),"profile_sha256":sha(profile),"source_panels":d["component_bounds"],"lod":lod,**result,"inference":d.get("inference","Creative partridge-inspired source for existing Korean label; exact biological species, unseen depth/underside, concealed leg joints and wing-fold contact unverified."),"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",required=True,type=Path);p.add_argument("--profile",required=True,type=Path);p.add_argument("--output",required=True,type=Path);p.add_argument("--lod",required=True,choices=("pc","mobile"));a=p.parse_args();print(json.dumps(produce(a.reference,a.profile,a.output,a.lod),ensure_ascii=False))
