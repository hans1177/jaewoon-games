#!/usr/bin/env python3
"""Oriental turtle dove source-calibrated review candidate. No activation."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from birds import compact_galliform_source as core
from birds import raptor_family_source as shared

def views(ref,p):
 if core.sha(ref)!=p["source_sha256"]:raise ValueError("exact source changed")
 im=Image.open(ref)
 if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["image_size"]:raise ValueError("exact source format")
 a=np.asarray(im,dtype=np.float32);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if list(bg)!=p["background_rgb"]:raise ValueError("exact background changed")
 mask=nd.binary_closing(np.max(abs(a-bg),axis=2)>p["threshold"],iterations=3)
 lab,k=nd.label(mask);counts=np.bincount(lab.ravel());cs={}
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs[(x.start,y.start,x.stop,y.stop)]=i
 if set(cs)!=set(map(tuple,p["component_bounds"])):raise ValueError("unexpected source panels")
 out=[]
 for b in p["component_bounds"]:
  i=cs[tuple(b)];x0,y0,x1,y1=b
  m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2)
  nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
  raw=a[y0:y1,x0:x1]
  out.append((raw[nn[0],nn[1]],m,b,int(counts[i])))
 return out

class Dove(core.Bird):
 path=shared.Raptor.path
 limbs=shared.Raptor.limbs
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t)
  if clip in ("Walk","Run"):
   # Distinct head-bobbing cadence; grounded reachability remains inherited.
   qs["neck"]=core.q((1,0,0),5*math.sin(4*math.pi*t))
   qs["head"]=core.q((1,0,0),-3*math.sin(4*math.pi*t))
  if clip in ("Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"):
   S=core.mathrig.smooth
   deploy=1 if clip in ("Fly_Flap","Fly_Glide") else (S(t) if clip in ("Fly_Takeoff","Flee_Start") else 1-S(t))
   phase=2*math.pi*t;flap=0 if clip=="Fly_Glide" else math.sin(phase)*deploy
   for lab,sign in (("L",1),("R",-1)):
    qs["wing_shoulder_"+lab]=core.qmul(core.q((0,0,1),sign*44*flap),core.qblend(core.mathrig.ID,self.fold[lab],deploy))
    qs["wing_elbow_"+lab]=core.q((0,0,1),sign*10*math.sin(phase-.45)*deploy if clip!="Fly_Glide" else 0)
    qs["wing_wrist_"+lab]=core.q((0,0,1),sign*7*math.sin(phase-.65)*deploy if clip!="Fly_Glide" else 0)
   qs["tail"]=core.q((1,0,0),-8*deploy)
  return tr,qs

def produce(reference,profile,out,lod):
 p=json.loads(profile.read_text())
 if p["schema"]!="sea-ledger-oriental-turtle-dove-profile-v1" or p["runtime_species"]!="pigeon" or p["species"]!="Streptopelia orientalis" or p["visual_approval"] or p["production_activation"]:raise ValueError("wrong game species/approval")
 v=views(reference,p);out.mkdir(parents=True,exist_ok=False)
 b=Dove(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,"Walk":(.79,True),"Run":(.5,True),"Fly_Takeoff":(.72,False),"Fly_Flap":(.40,True),"Fly_Glide":(.8,True),"Fly_Land":(.74,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-oriental-turtle-dove-candidate-v1","runtime_species":"pigeon","taxon":p["species"],"source_sha256":core.sha(reference),"profile_sha256":core.sha(profile),"source_panels":p["component_bounds"],"lod":lod,**r,"source_anatomy":"Exact observed side/front/dorsal source masks and plumage; unseen depth/underside, occluded joints and toe curvatures inferred; review pending.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
 return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profile",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profile,x.output,x.lod),ensure_ascii=False))
