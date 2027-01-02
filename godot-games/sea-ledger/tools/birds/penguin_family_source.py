#!/usr/bin/env python3
"""Flightless upright marine bird; exact source masks and existing avian loft/rig.
Standing flippers are not flying wings; swimming remains in-place animation.
"""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from birds import seabird_family_source as sea
from birds import compact_galliform_source as core,raptor_family_source as common
sha=common.sha
CLIPS={"Idle":(2.8,True),"Walk":(1.6,True),"Preen":(2.2,False),"Alert":(1.2,False),"Swim_Stroke":(1.15,True),"Swim_Glide":(2.4,True),"Dive":(1.8,False),"Surface":(1.8,False)}
def views(ref,p):
 if sha(ref)!=p["source_sha256"]:raise ValueError("source changed")
 im=Image.open(ref);a=np.asarray(im,dtype=float);h,w=a.shape[:2]
 if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["image_size"]:raise ValueError("source format")
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if not np.array_equal(bg,p["background_rgb"]):raise ValueError("exact neutral gray source changed")
 lab,k=nd.label(nd.binary_closing(np.max(abs(a-bg),axis=2)>p["threshold"],iterations=3));counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 if len(cs)!=3:raise ValueError("three source views required")
 cs.sort(key=lambda c:c[1][0]);cs=[cs[0],*sorted(cs[1:],key=lambda c:c[1][1])]
 if [list(c[1]) for c in cs]!=p["component_bounds"]:raise ValueError("source bounds changed")
 out=[]
 for i,b,n in cs:
  x0,y0,x1,y1=b;raw=a[y0:y1,x0:x1].copy();m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True);out.append((raw[nn[0],nn[1]],m,b,n))
 return out
class Penguin(sea.Seabird):
 def __init__(self,v,p,lod):
  super().__init__(v,p,lod)
  # The source shows three visible webbed fore-digits, no exposed hind digit.
  for lab in ("L","R"):
   for name in ("toe4_"+lab,"toe4_tip_"+lab):
    del self.rest[name];del self.parents[name]
  self.names=list(self.rest)
 def body(self,out):
  from PIL import ImageDraw
  original=(self.s,self.f);clipped=[]
  for view,polygon in zip(original,(self.profile["side_body_clip"],self.profile["front_body_clip"])):
   rgb,m,b,n=view;x,y,_,_=b;im=Image.new("1",(m.shape[1],m.shape[0]));ImageDraw.Draw(im).polygon([(a-x,c-y) for a,c in polygon],fill=1);clipped.append((rgb,m&np.asarray(im,dtype=bool),b,n))
  self.s,self.f=clipped
  try:super().body(out)
  finally:self.s,self.f=original
 def limbs(self):
  p=self.profile; self.path("source observed tapered penguin bill",[self.side_world(x[:2]) for x in p["beak_curve"]],[x[2]*self.ss for x in p["beak_curve"]],"beak")
  for lab in ("L","R"):
   names=[n+"_"+lab for n in ("hip","knee","hock","foot")];r=[x*self.ss for x in p["leg_radii_px"]]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a);self.tube("source short leg "+names[k],a-d*r[k]*.28,b+d*r[k+1]*.28,r[k],r[k+1],names[k])
   for k in range(1,4):
    bone=f"toe{k}_{lab}";root=self.rest[bone];end=self.rest[f"toe{k}_tip_{lab}"];foot=self.rest["foot_"+lab];tr=p["digit_radius_px"]*self.ss;d=core.unit(root-foot)
    self.tube("digit socket "+bone,foot-d*tr*.10,root+d*tr*.10,tr,tr*.8,"foot_"+lab)
    self.path("source front webbed digit "+bone,[root,root+(end-root)*.55+np.array([0,tr*.12,0]),root+(end-root)*.88,end],[tr*.85,tr*.67,tr*.38,max(.00035,tr*.15)],bone)
   self.web(lab)
 def flippers(self,out):
  p=self.profile;yy,zc,zr,xc=self.body_envelope
  for lab,sign in (("L",1),("R",-1)):
   sections=np.asarray(p["standing_flipper_sections"],float)
   shoulder=self.side_world(p["side_wing_root"],sign*p["front_wing_root_lateral_px"]*self.fs)
   center=float(np.interp(shoulder[1],yy,zc));rad=float(np.interp(shoulder[1],yy,zr));width=float(np.interp(shoulder[1],yy,xc));surface=width*np.sqrt(max(0,1-((shoulder[2]-center)/max(.001,rad))**2))
   if surface<.015:raise ValueError("flipper root outside body envelope")
   shoulder[0]=sign*(surface-.005)
   rs=[];n=14 if not self.mobile else 10;theta=np.arange(n)*2*np.pi/n;count=28 if not self.mobile else 14
   for i,y in enumerate(np.linspace(sections[0,0],sections[-1,0],count)):
    lo,hi,fl,fh=[float(np.interp(y,sections[:,0],sections[:,k])) for k in range(1,5)]
    mid=self.side_world(((lo+hi)*.5,y),sign*((fl+fh)*.5-self.front_center)*self.fs)
    direction=np.array([sign*(fh-fl)*self.fs*.5,0,-(hi-lo)*self.ss*.5]);normal=core.unit(np.cross(direction,[0,1,0]));thick=p["flipper_thickness_m"]*.5*(.25+.75*np.sin(np.pi*i/(count-1)))
    if i==0:mid=shoulder
    ring=mid+direction*np.cos(theta)[:,None]+normal*thick*np.sin(theta)[:,None];rs.append(ring)
   tip=np.mean(rs[-1],axis=0);sh="flipper_shoulder_"+lab;ti="flipper_tip_"+lab
   self.joint(sh,"chest",shoulder);self.joint(ti,sh,tip);self.names=list(self.rest)
   pp,tt,nn=core.rings_mesh(rs);self.add("observed standing side/front paddle "+lab,pp,tt,nn,sh,2)
   self.wing_repairs.append({"flipper":lab,"anchored_inside_x_m":float(shoulder[0]),"measured_surface_x_m":float(surface),"source_standing_span_m":float(np.linalg.norm(tip-shoulder)),"dorsal_pose_inferred":True})
  sections=np.asarray(p["standing_tail_sections"],float);rings=[];theta=np.arange(12 if not self.mobile else 8)*2*np.pi/(12 if not self.mobile else 8)
  for y,lo,hi,rx in sections:
   mid=self.side_world(((lo+hi)*.5,y));rings.append(mid+np.c_[rx*self.fs*np.sin(theta),np.zeros(len(theta)),(hi-lo)*self.ss*.5*np.cos(theta)])
  pp,tt,nn=core.rings_mesh(rings);self.add("observed side short stiff tail",pp,tt,nn,"tail",2)
  Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/"dorsal_atlas.png")
 def select_gait(self):
  self.gait_attempts["Walk"]=[]
  for factor in (.26,.20,.15,.10,.07):
   self.gait_factors["Walk"]=factor;ok=True
   try:
    for t in np.linspace(0,1,121):self.pose("Walk",float(t))
   except ValueError:ok=False
   self.gait_attempts["Walk"].append({"factor":factor,"reachable":ok})
   if ok:return
  raise ValueError("unreachable source short waddle")
 def pose(self,clip,t):
  q=core.q;u=core.mathrig.pulse(t);s=core.mathrig.smooth(t);w=np.sin(2*np.pi*t);qs={n:core.mathrig.ID for n in self.names};tr=np.zeros(3)
  if clip=="Walk":
   tr,qs=super().pose(clip,t)
   for lab,sign in (("L",1),("R",-1)):qs["flipper_shoulder_"+lab]=q((0,0,1),sign*4*w)
   qs["head"]=q((0,0,1),3*w);return tr,qs
  if clip=="Idle":qs["head"]=q((0,1,0),3*w)
  elif clip=="Alert":qs["head"]=q((0,1,0),15*w*u)
  elif clip=="Preen":qs["neck"]=q((1,0,0),-14*u);qs["head"]=q((0,1,0),38*u)
  else:
   level=s if clip=="Dive" else (1-s if clip=="Surface" else 1.);stroke=w if clip=="Swim_Stroke" else (.12*w if clip=="Swim_Glide" else 0.)
   qs["root"]=q((1,0,0),70*level);qs["head"]=q((1,0,0),-8*level+2*w)
   for lab,sign in (("L",1),("R",-1)):
    qs["flipper_shoulder_"+lab]=core.qmul(q((0,0,1),sign*(34*level+24*stroke)),q((1,0,0),15*stroke))
    qs["hip_"+lab]=q((1,0,0),-13*level)
   qs["tail"]=q((1,0,0),8*level+5*stroke)
  return tr,qs
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-penguin-family-profile-v1" or species!=p["runtime_species"] or p["visual_approval"] or p["production_activation"]:raise ValueError("profile invalid")
 v=views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Penguin(v,p,lod);b.body(out);b.limbs();b.flippers(out)
 old=core.CLIPS;core.CLIPS=CLIPS
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-penguin-source-candidate-v1","species":species,"source_sha256":sha(ref),"profile_sha256":sha(profile),"source_panels":p["component_bounds"],"lod":lod,**r,"webbed_digits":3,"source_limit":p["source_limit"],"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
