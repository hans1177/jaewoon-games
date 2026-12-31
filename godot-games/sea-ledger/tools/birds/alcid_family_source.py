#!/usr/bin/env python3
"""Exact-source Atlantic puffin family. Original folded art is conserved; a
separate true dorsal spread image supplies deployed flight wing contours.
Shared avian loft, skin and gait; three webbed toes, deep laterally thin bill.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from birds import compact_galliform_source as core
from birds import penguin_family_source as marine
sha=marine.sha
CLIPS={**core.CLIPS,"Idle":(2.3,True),"Walk":(1.1,True),"Run":(.72,True),"Peck":(.75,False),"Fly_Takeoff":(.66,False),"Fly_Flap":(.21,True),"Fly_Glide":(.42,True),"Fly_Land":(.72,False),"Flee_Start":(.63,False),"Swim_Stroke":(.74,True),"Swim_Glide":(1.4,True),"Dive":(1.1,False),"Surface":(1.1,False)}
def spread_view(ref,p):
 if sha(ref)!=p["spread_sha256"]:raise ValueError("exact puffin wing supplement changed")
 im=Image.open(ref)
 if im.mode!="RGB" or im.format!="PNG" or list(im.size)!=p["spread_image_size"]:raise ValueError("spread source format")
 a=np.asarray(im,dtype=float);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if not np.array_equal(bg,p["spread_background_rgb"]):raise ValueError("spread background")
 lab,k=nd.label(nd.binary_closing(np.max(abs(a-bg),axis=2)>p["spread_threshold"],iterations=3));counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 if len(cs)!=1 or list(cs[0][1])!=p["spread_bounds"]:raise ValueError("exact spread mask changed")
 i,b,n=cs[0];x,y,x1,y1=b
 if min(x,y,w-x1,h-y1)<min(w,h)*.035:raise ValueError("wing supplement edge-clipped")
 m=nd.binary_fill_holes(lab[y:y1,x:x1]==i);rgb=a[y:y1,x:x1]
 inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
 return rgb[nn[0],nn[1]],m,b,n
class Puffin(marine.Penguin):
 def __init__(self,views,profile,lod,spread):
  super().__init__(views,profile,lod);self.original_folded_dorsal=self.d;self.d=spread
  self.dscale=np.linalg.norm(np.asarray(profile["side_tail_base"])-np.asarray(profile["side_wing_root"]))*self.ss/max(1.,np.linalg.norm(np.asarray(profile["dorsal_tail"]["anchor"])-np.mean([profile["dorsal_wings"][lab]["anchor"] for lab in ("L","R")],axis=0)))
 def body(self,out):
  # Source side and front stand at different camera scales. Register actual
  # eye/neck/chest/belly/foot rows before using the existing loft.
  original_front=self.f;image,m,b,n=original_front;hf=m.shape[0];hs=self.s[1].shape[0]
  rows=np.asarray(self.profile["front_landmark_rows"],float);sy=self.s[2][1]+np.arange(hf)*(hs-1)/(hf-1)
  iy=np.rint(np.interp(sy,rows[:,0],rows[:,1])-b[1]).astype(int).clip(0,hf-1)
  # Clip original front body before positional resampling, as the two views
  # are exactly pinned and the limb geometry is separately created.
  clip=Image.new("1",(m.shape[1],m.shape[0]));ImageDraw.Draw(clip).polygon([(x-b[0],y-b[1]) for x,y in self.profile["front_body_clip"]],fill=1)
  original_side=self.s;im,sm,bb,nside=original_side
  mask=Image.new("1",(sm.shape[1],sm.shape[0]));ImageDraw.Draw(mask).polygon([(x-bb[0],y-bb[1]) for x,y in self.profile["side_body_clip"]],fill=1)
  self.s=(im,sm&np.asarray(mask,dtype=bool),bb,nside)
  self.f=(image[iy],(m&np.asarray(clip,dtype=bool))[iy],b,n)
  try:core.Bird.body(self,out)
  finally:self.s=original_side;self.f=original_front
 def limbs(self):
  # The existing marine webbed foot constructor preserves three observed
  # anterior toes plus membrane; replace generic conical bill, not feet.
  marine.Penguin.limbs(self)
  self.parts=[x for x in self.parts if x[0]!="source observed tapered penguin bill"]
  p=self.profile;edge=np.asarray(p["bill_boundary"],float);center=np.asarray(p["bill_center"],float)
  length=np.linalg.norm(np.roll(edge,-1,axis=0)-edge,axis=1);cum=np.r_[0,np.cumsum(length)];N=48 if not self.mobile else 24
  tt=np.linspace(0,cum[-1],N,endpoint=False);idx=np.clip(np.searchsorted(cum,tt,side="right")-1,0,len(edge)-1);r=(tt-cum[idx])/length[idx]
  edge=edge[idx]+(np.roll(edge,-1,axis=0)[idx]-edge[idx])*r[:,None]
  pts=[];faces=[];ends=[];rings=5 if not self.mobile else 3;depth=p["bill_half_width_px"]*self.fs
  for sign in (1,-1):
   ci=len(pts);pts.append(self.side_world(center,sign*depth));rs=[]
   for k in range(1,rings+1):
    f=k/rings;ii=[]
    for xy in edge:
     ii.append(len(pts));pts.append(self.side_world(center+(xy-center)*f,sign*depth*(.04+.96*math.sqrt(max(0,1-f*f)))))
    rs.append(ii)
   for j in range(N):
    k=(j+1)%N;faces.append([ci,rs[0][j],rs[0][k]] if sign>0 else [ci,rs[0][k],rs[0][j]])
    for m in range(rings-1):
     a,b,c,d=rs[m][j],rs[m][k],rs[m+1][j],rs[m+1][k]
     faces.extend([[a,c,d],[a,d,b]] if sign>0 else [[a,d,c],[a,b,d]])
   ends.append(rs[-1])
  for j in range(N):
   k=(j+1)%N;a,b=ends[0][j],ends[0][k];c,d=ends[1][j],ends[1][k];faces.extend([[a,c,d],[a,d,b]])
  pp,tri,nn=core.closed_mesh(pts,faces);self.add("observed deep narrow Atlantic puffin closed bill",pp,tri,nn,"beak",2)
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
   delta=self.side_world(self.profile["side_wing_tip"])-self.side_world(self.profile["side_wing_root"])
   pitch=math.degrees(math.atan2(delta[1],-delta[2]))
   F=core.Rotation.from_euler("x",pitch,degrees=True).as_matrix()@np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
   if abs(np.linalg.det(F)-1)>1e-6:raise ValueError("fold basis")
   span=max(abs(box[0]-anchor[0]),abs(box[2]-anchor[0]))
   source_fold=self.side_world(self.profile["side_wing_tip"])-self.side_world(self.profile["side_wing_root"])
   span_ratio=min(1.,max(.45,np.linalg.norm(source_fold[1:])/max(.001,span*self.dscale)))
   chord_ratio=self.profile["folded_chord_ratio"]
   def mapxy(xy,h):
    point=shoulder+F@np.array([(xy[0]-anchor[0])*self.dscale*span_ratio,h,(anchor[1]-xy[1])*self.dscale*chord_ratio])
    # Folded feather plate follows the measured body envelope, not a flat
    # cardboard plane. Only bounded lateral seating, root remains anchored.
    y,z=point[1:];local_z=float(np.interp(y,yy,zc));local_r=float(np.interp(y,yy,zr));local_x=float(np.interp(y,yy,xc))
    u=(z-local_z)/max(local_r,.001)
    if yy[0]<=y<=yy[-1] and abs(u)<.97:
     skin=local_x*math.sqrt(1-u*u)
     frac=min(1.,abs(xy[0]-anchor[0])/max(span,1.))
     correction=np.clip(skin+.0015-sign*point[0]-h,-.012,.012)*core.mathrig.smooth(min(1.,frac/.22))
     point[0]+=sign*correction
    return point
   self.wing_scale[lab]=np.array([1.,1./chord_ratio,1./span_ratio])
   self.wing_repairs.append({"wing":lab,"original_shoulder_x_m":float(old_x),"measured_surface_x_m":surface,"inward_anchor_x_m":float(shoulder[0]),"span_fold_ratio":span_ratio,"chord_fold_ratio":chord_ratio,"side_measured_pitch_deg":pitch})
   bones=[]
   for i,x in enumerate((0,.40,.73,1.0)):
    name="wing_"+("shoulder","elbow","wrist","tip")[i]+"_"+lab;parent="chest" if i==0 else bones[-1]
    self.joint(name,parent,mapxy(anchor+np.array([sign*span*x,span*.13*x]),0));bones.append(name)
   self.names=list(self.rest)
   def weights(xy):
    frac=np.clip(abs(xy[:,0]-anchor[0])/span,0,1);stations=np.array([0,.40,.73,1.]);ii=np.clip(np.searchsorted(stations,frac,side="right")-1,0,2);r=(frac-stations[ii])/(stations[ii+1]-stations[ii])
    ids=np.array([[self.names.index(bones[k]),self.names.index(bones[k+1]),0,0] for k in ii]);return ids,np.stack((1-r,r,np.zeros(len(r)),np.zeros(len(r))),axis=1)
   # Defer skin index resolution until both wings appended; prior names order is stable.
   self.plate("observed dorsal wing "+lab,box,w["center"],mapxy,None,weights,thickness=.0038)
   self.fold[lab]=tuple(core.Rotation.from_matrix(F.T).as_quat())
  tb=self.profile["dorsal_tail"];base=self.rest["tail"];tip=self.side_world(self.profile["side_tail_tip"]);direction=core.unit(tip-base)
  side_len=np.linalg.norm(tip-base);anchor=np.asarray(tb["anchor"]);dy=tb["box"][3]-anchor[1]
  def tailmap(xy,h):
   p=base+direction*side_len*((xy[1]-anchor[1])/dy);return p+np.array([(xy[0]-anchor[0])*self.dscale*.65,h,0])
  self.plate("observed puffin short tail outline",tb["box"],tb["center"],tailmap,"tail",thickness=self.profile["tail_thickness_m"])
  Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/"dorsal_atlas.png")
  self.names=list(self.rest)
 def select_gait(self):
  return core.Bird.select_gait(self)
 def pose(self,clip,t):
  if clip in ("Idle","Walk","Run","Peck","Alert"):
   return core.Bird.pose(self,clip,t)
  smooth=core.mathrig.smooth(t);wave=math.sin(2*math.pi*t);qs={n:core.mathrig.ID for n in self.names};tr=np.zeros(3)
  swimming=clip in ("Swim_Stroke","Swim_Glide","Dive","Surface")
  level=1. if clip in ("Fly_Flap","Fly_Glide","Swim_Stroke","Swim_Glide") else (smooth if clip in ("Fly_Takeoff","Flee_Start","Dive") else 1-smooth)
  stroke=0 if clip in ("Fly_Glide","Swim_Glide","Dive","Surface") else wave*level
  # Flight stroke is fast and shallow-tucked. Underwater wing propulsion is
  # slower, wider swept and separately authored, not a repeated flight clip.
  pitch=(56. if swimming else 22.)*level
  qs["pelvis"]=core.q((1,0,0),pitch);qs["neck"]=core.q((1,0,0),-.26*pitch);qs["head"]=core.q((1,0,0),-.16*pitch)
  for lab,sign in (("L",1),("R",-1)):
   sh=(42. if swimming else 36.)*stroke
   unfold=level if not swimming else .73*level
   qs["wing_shoulder_"+lab]=core.qmul(core.q((1,0,0),-pitch),core.qmul(core.q((0,0,1),sign*sh),core.qblend(core.mathrig.ID,self.fold[lab],unfold)))
   qs["wing_elbow_"+lab]=core.q((1,0,0),sign*(13. if swimming else 7.)*stroke)
   qs["wing_wrist_"+lab]=core.q((0,0,1),sign*(17. if swimming else 8.)*stroke)
   qs["hip_"+lab]=core.q((1,0,0),-19.*level)
   qs["foot_"+lab]=core.q((1,0,0),9.*stroke)
  qs["tail"]=core.q((1,0,0),-6.*level+3.*stroke)
  return tr,qs
def produce(ref,spread,profile,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"]["puffin"]
 if d["schema"]!="sea-ledger-alcid-family-profile-v1" or p["runtime_species"]!="puffin" or p["visual_approval"] is not False or p["production_activation"] is not False:raise ValueError("profile invalid")
 v=marine.views(ref,p);sv=spread_view(spread,p)
 out.mkdir(parents=True,exist_ok=False);b=Puffin(v,p,lod,sv);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;core.CLIPS=CLIPS
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-alcid-family-candidate-v1","runtime_species":"puffin","source_sha256":sha(ref),"spread_sha256":sha(spread),"profile_sha256":sha(profile),"source_panels":p["component_bounds"],"spread_bounds":p["spread_bounds"],"lod":lod,**r,"webbed_digits":3,"source_limit":"Original exact folded views plus separate exact spread view. Underwing/hidden surfaces inferred; flight and in-place underwater wing movement are game animations, not physical simulation.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--spread",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.spread,x.profiles,x.output,x.lod)))
