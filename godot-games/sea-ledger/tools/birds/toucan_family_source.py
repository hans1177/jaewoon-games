#!/usr/bin/env python3
"""Exact toucan bill and separately sourced observed spread wings, inactive source candidate."""
import hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from birds import compact_galliform_source as core
from birds import raptor_family_source as raw_views
from birds.psittacine_family_source import Macaw as SegmentedBillZygodactyl

def spread_view(path,p):
 if raw_views.sha(path)!=p["supplement_sha256"]:raise ValueError("exact spread supplement changed")
 with Image.open(path) as im:
  if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["spread_image_size"]:raise ValueError("exact spread format required")
  a=np.asarray(im,dtype=np.float32)
 h,w=a.shape[:2];bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if not np.array_equal(bg,np.array([210,210,210])):raise ValueError("exact spread background changed")
 mask=nd.binary_closing(np.max(abs(a-bg),axis=2)>p["spread_threshold"],iterations=3);lab,n=nd.label(mask);counts=np.bincount(lab.ravel());parts=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;parts.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 if len(parts)!=1 or list(parts[0][1])!=p["spread_bbox"]:raise ValueError("spread silhouette identity changed")
 i,b,n=parts[0];x0,y0,x1,y1=b
 if min(x0,y0,w-x1,h-y1)<10:raise ValueError("spread contour cropped")
 m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i);raw=a[y0:y1,x0:x1];inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
 return raw[nn[0],nn[1]],m,b,n
class Toucan(SegmentedBillZygodactyl):
 """Reuse only proven segmented bill, zygodactyl sockets and rig math; source shape is this bird."""
 def body(self,out):
  # Front original contains a projection of the long beak over the throat.
  # Remove only that observed occluder from the derived body color atlas,
  # not from the raw source or measured silhouette; actual bill is separate geometry.
  from PIL import ImageDraw
  original=self.f;im,mask,bb,count=original;cut=Image.new("1",(mask.shape[1],mask.shape[0]),0)
  ImageDraw.Draw(cut).polygon([(x-bb[0],y-bb[1]) for x,y in self.profile["front_bill_occlusion"]],fill=1)
  occlusion=nd.binary_dilation(np.asarray(cut,dtype=bool),iterations=8)&mask
  # Extend removal across the visible front bill's actual central width. Use
  # only adjacent observed neutral throat pixels for its hidden lower region.
  yy,xx=np.indices(mask.shape);gx=xx+bb[0];gy=yy+bb[1]
  occlusion|=((gx>=1253)&(gx<=1355)&(gy>=120)&(gy<=305))&mask
  valid=mask&~occlusion
  nn=nd.distance_transform_edt(~valid,return_distances=False,return_indices=True);mapped=im.copy();mapped[occlusion]=im[nn[0][occlusion],nn[1][occlusion]]
  neutral=valid&(im.min(2)>125)&((im.max(2)-im.min(2))<48)&(gy>=120)&(gy<=350)
  white=occlusion&(gy>=120)
  if neutral.sum()<1000:raise ValueError('observed neutral throat pixels insufficient')
  nw=nd.distance_transform_edt(~neutral,return_distances=False,return_indices=True);mapped[white]=im[nw[0][white],nw[1][white]]
  self.f=(mapped,mask,bb,count)
  try:super().body(out)
  finally:self.f=original
 def limbs(self):
  super().limbs()
  self.parts=[(x[0].replace("observed macaw","observed toucan"),*x[1:]) for x in self.parts]
 def wings(self,out):
  super().wings(out)
  self.parts=[(x[0].replace("observed red tail plate","observed black tail and white rump plate"),*x[1:]) for x in self.parts]

def produce(ref,supp,profile,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profile"]
 if d["schema"]!="sea-ledger-toucan-family-profile-v1" or p["runtime_species"]!="toucan" or p["visual_approval"] is not False or p["production_activation"] is not False:raise ValueError("exact toucan profile scope")
 v=raw_views.views(ref,p);spread=spread_view(supp,p);out.mkdir(parents=True,exist_ok=False)
 b=Toucan([v[0],v[1],spread],p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,"Idle":(2.2,True),"Walk":(1.05,True),"Run":(.75,True),"Peck":(.9,False),"Fly_Takeoff":(1.15,False),"Fly_Flap":(.75,True),"Fly_Glide":(1.8,True),"Fly_Land":(1.1,False),"Flee_Start":(1.,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-toucan-family-candidate-v1","species":"toucan","source_sha256":raw_views.sha(ref),"supplement_sha256":raw_views.sha(supp),"profile_sha256":raw_views.sha(profile),"source_panels":p["component_bounds"],"spread_bounds":p["spread_bbox"],"lod":lod,**r,"source_anatomy":"Original side/front and folded dorsal retained; spread dorsal independent exact supplement. Long source-shaped upper/lower bill and paired opposing digits. Hidden depth and underside inferred; source is creative, not a biological scan.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
