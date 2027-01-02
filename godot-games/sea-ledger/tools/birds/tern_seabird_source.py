#!/usr/bin/env python3
"""Exact common-tern supplement. Reuse existing seabird geometry/rig, no live placement."""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial.transform import Rotation
from birds import seabird_family_source as seabird
from birds import compact_galliform_source as core
def views(ref,p):
 if seabird.sha(ref)!=p["source_sha256"]:raise ValueError("exact source changed")
 im=Image.open(ref)
 if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["image_size"]:raise ValueError("source format changed")
 a=np.asarray(im,dtype=np.float32);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if not np.array_equal(bg,p["background_rgb"]):raise ValueError("exact supplemental background changed")
 mask=nd.binary_closing(np.max(abs(a-bg),axis=2)>p["threshold"],iterations=3);lab,k=nd.label(mask);counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 # New supplement has top side/front, lower complete dorsal. Preserve exact measured ordering.
 cs.sort(key=lambda c:c[1][1]);cs[:2]=sorted(cs[:2],key=lambda c:c[1][0])
 if [list(c[1]) for c in cs]!=p["component_bounds"]:raise ValueError("exact source panel bounds changed")
 out=[]
 for i,b,n in cs:
  x0,y0,x1,y1=b;raw=a[y0:y1,x0:x1].copy();m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True);out.append((raw[nn[0],nn[1]],m,b,n))
 return out
class Tern(seabird.Seabird):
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
   F=Rotation.from_euler('x',self.profile['fold_pitch_degrees'],degrees=True).as_matrix() @ np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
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
  tb=self.profile["dorsal_tail"];base=self.rest["tail"];tip=self.side_world(self.profile["side_tail_tip"]);direction=core.unit(tip-base)
  side_len=np.linalg.norm(tip-base);anchor=np.asarray(tb["anchor"]);dy=tb["box"][3]-anchor[1]
  def tailmap(xy,h):
   p=base+direction*side_len*((xy[1]-anchor[1])/dy);return p+np.array([(xy[0]-anchor[0])*self.dscale*.65,h,0])
  self.plate("observed compact tail outline",tb["box"],tb["center"],tailmap,"tail",thickness=self.profile["tail_thickness_m"])
  Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/"dorsal_atlas.png")
  self.names=list(self.rest)
 def plate(self,name,box,center,mapper,bone,weight_fn=None,thickness=.0018):
  if name!="observed compact tail outline":
   return super().plate(name,box,center,mapper,bone,weight_fn,thickness)
  tb=self.profile["dorsal_tail"];base=self.rest["tail"];anchor=np.asarray(tb["anchor"]);dy=tb["box"][3]-anchor[1]
  for i,b in enumerate(self.profile["forked_tail"]):
   tip=self.side_world(self.profile["fork_side_tips"][i])
   def mapxy(xy,h):
    return base+(tip-base)*((xy[1]-anchor[1])/dy)+np.array([(xy[0]-anchor[0])*self.dscale*.65,h,0])
   core.Bird.plate(self,"observed fork tail branch "+str(i),b["box"],b["center"],mapxy,bone,weight_fn,thickness)
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-tern-seabird-profile-v1" or species!="tern" or p["visual_approval"] or p["production_activation"]:raise ValueError("profile invalid")
 v=views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Tern(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;f=p["flight_flap_seconds"];core.CLIPS={**old,"Idle":(2.4,True),"Walk":(1.05,True),"Run":(.75,True),"Peck":(1.,False),"Fly_Takeoff":(1.2,False),"Fly_Flap":(f,True),"Fly_Glide":(2.4,True),"Fly_Land":(1.15,False),"Flee_Start":(1.05,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-tern-seabird-candidate-v1","species":species,"source_sha256":seabird.sha(ref),"profile_sha256":seabird.sha(profile),"source_panels":p["component_bounds"],"lod":lod,**r,"webbed_digits":p["webbed_digits"],"forked_tail_branches":len(p["forked_tail"]),"source_anatomy":"Measured complete three-view supplement; hidden shoulder/depth and toe joints inferred; underside/fold review pending.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
