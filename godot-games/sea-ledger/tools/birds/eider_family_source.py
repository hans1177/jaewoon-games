#!/usr/bin/env python3
"""Existing seabird silhouette/rig reuse for the exact eider spread-wing source.
Separate explicit body clip and source wedge bill; existing bird profiles unchanged."""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from birds import seabird_family_source as sea
from birds import compact_galliform_source as core
from birds import raptor_family_source as common
sha=common.sha
class Eider(sea.Seabird):
 def body(self,out):
  original=(self.s,self.f)
  clipped=[]
  for view,polygon in zip(original,(self.profile["side_body_clip"],self.profile["front_body_clip"])):
   rgb,m,b,n=view;x,y,_,_=b
   im=Image.new("1",(m.shape[1],m.shape[0]));ImageDraw.Draw(im).polygon([(a-x,c-y) for a,c in polygon],fill=1)
   clipped.append((rgb,m&np.asarray(im,dtype=bool),b,n))
  self.s,self.f=clipped
  try:super().body(out)
  finally:self.s,self.f=original
 def limbs(self):
  # Reuse the exact seabird web/legs/attachment maker; substitute only bill
  # geometry because eider wedge is laterally broad and vertically flattened.
  super().limbs()
  self.parts=[p for p in self.parts if p[0]!="source measured tapered seabird bill"]
  pr=self.profile;pts=np.array([self.side_world(x[:2]) for x in pr["beak_curve"]]);rings=[];seg=12 if not self.mobile else 8
  for i,(p,curve,lr) in enumerate(zip(pts,pr["beak_curve"],pr["beak_lateral_radii_px"])):
   d=core.unit(pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]);u=np.array([1.,0,0]);v=core.unit(np.cross(d,u));ang=np.arange(seg)*2*np.pi/seg
   rings.append(p+lr*self.fs*np.cos(ang)[:,None]*u+curve[2]*self.ss*np.sin(ang)[:,None]*v)
  p,t,n=core.rings_mesh(rings);self.add("observed broad tapered eider bill",p,t,n,"beak",2)
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"][species]
 if species!="eider" or d["schema"]!="sea-ledger-seabird-family-profile-v1" or p["visual_approval"] or p["production_activation"]:raise ValueError("exact profile")
 v=common.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Eider(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;core.CLIPS={**old,"Idle":(2.4,True),"Walk":(1.2,True),"Run":(.84,True),"Peck":(1.,False),"Fly_Takeoff":(1.1,False),"Fly_Flap":(p["flight_flap_seconds"],True),"Fly_Glide":(2.4,True),"Fly_Land":(1.15,False),"Flee_Start":(1.05,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-eider-source-candidate-v1","species":species,"source_sha256":sha(ref),"profile_sha256":sha(profile),"source_panels":p["component_bounds"],"lod":lod,**r,"webbed_digits":3,"body_clip_basis":p["source_limit"],"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",required=True,choices=("eider",));a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
