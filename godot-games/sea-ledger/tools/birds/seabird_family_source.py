#!/usr/bin/env python3
"""Source-specific open-wing seabird variant of existing avian maker.
Uses exact original gull/gannet/frigatebird masks; webbed toes and forked tail
are distinct observed features, hidden geometry remains a review candidate.
"""
import argparse,json
from pathlib import Path
import math
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from birds import compact_galliform_source as core
from birds import raptor_family_source as common
sha=common.sha
class Seabird(common.Raptor):
 def __init__(self,views,profile,lod):
  super().__init__(views,profile,lod)
  if self.profile['webbed_digits']==4:
   for lab,sign in (('L',1),('R',-1)):
    foot=self.rest['foot_'+lab];span=self.profile['front_toe_span_px']*self.fs;forward=abs(self.profile['side_forward_toe'][0]-self.profile['side_leg'][-1][0])*self.ss
    # Source gannet front view shows compact contiguous toe fan; 4th ray is inferred within visible web, not a separate hind-claw.
    for i,(dx,dz) in enumerate(((-.48,.56),(-.18,.94),(.18,1),(.48,.63)),1):
     tip=np.array([foot[0]+sign*span*dx,0,foot[2]+forward*dz]);bone=f'toe{i}_{lab}';self.rest[bone]=foot+np.array([sign*span*dx*.16,-foot[1]*.25,forward*dz*.13]);self.rest[f'toe{i}_tip_{lab}']=tip
 def web(self,lab):
  foot=self.rest['foot_'+lab];n=self.profile['webbed_digits'];fraction=self.profile['web_extent'];tips=[self.rest[f'toe{i}_tip_{lab}'] for i in range(1,n+1)]
  center=np.array([foot[0],.002,foot[2]+.002]);outline=np.array([center,*[center+fraction*(q-center) for q in tips]])
  # Distinct measured toe bases retain articulated digits; membrane remains planar source-inspired and is weighted to the foot.
  thick=max(.00035,self.profile['digit_radius_px']*self.ss*.13);p=np.vstack((outline+[0,thick,0],outline-[0,thick,0]));K=len(outline);tris=[]
  for i in range(1,K-1):tris.extend(((0,i,i+1),(K,K+i+1,K+i)))
  for i in range(K):j=(i+1)%K;tris.extend(((i,j,K+j),(i,K+j,K+i)))
  p,t,no=core.closed_mesh(p,tris);self.add('source web membrane '+lab,p,t,no,'foot_'+lab,2)
 def limbs(self):
  p=self.profile
  self.path('source measured tapered seabird bill',[self.side_world(x[:2]) for x in p['beak_curve']],[x[2]*self.ss for x in p['beak_curve']],'beak')
  for lab in ('L','R'):
   names=[n+'_'+lab for n in ('hip','knee','hock','foot')];r=[x*self.ss for x in p['leg_radii_px']]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a)
    self.tube('source measured leg '+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,5):
    bone=f'toe{k}_{lab}';root=self.rest[bone];end=self.rest[f'toe{k}_tip_{lab}'];foot=self.rest['foot_'+lab];tr=p['digit_radius_px']*self.ss
    d=core.unit(root-foot);self.tube('separate digit socket '+bone,foot-d*tr*.10,root+d*tr*.10,tr,tr*.80,'foot_'+lab)
    self.path('source toe ray '+bone,[root,root+(end-root)*.55+np.array([0,tr*.12,0]),end],[tr*.70,tr*.53,max(.00035,tr*.18)],bone)
   self.web(lab)
 def plate(self,name,box,center,mapper,bone,weight_fn=None,thickness=.0018):
  if name=='observed compact tail outline' and self.profile.get('forked_tail'):
   for i,b in enumerate(self.profile['forked_tail']):super().plate('observed fork tail branch '+str(i),b['box'],b['center'],mapper,bone,weight_fn,thickness)
  else:super().plate(name,box,center,mapper,bone,weight_fn,thickness)
 def pose(self,clip,t):
  # Existing avian gait/wing solver; source-specific longer seabird flight cadence in write.
  return super().pose(clip,t)
def folded_views(profile_file,p):
 # Cormorant original has spread wings in the two upper views. They cannot
 # stand in for a resting body cross-section. Read independently pinned
 # genuine folded side/front views; retain the old image's open dorsal.
 d=p["folded_supplement"]; path=Path(profile_file).resolve().parents[2]/d["path"]
 if path.is_symlink() or not path.is_file() or sha(path)!=d["sha256"]:raise ValueError("exact folded supplement required")
 im=Image.open(path)
 if im.format!="PNG" or im.mode!="RGB" or list(im.size)!=d["image_size"]:raise ValueError("folded supplement format changed")
 a=np.asarray(im,dtype=np.float32);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if bg.min()<175:raise ValueError("neutral folded supplement background required")
 mask=nd.binary_closing(np.max(abs(a-bg),axis=2)>d["threshold"],iterations=3)
 lab,k=nd.label(mask);counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 cs.sort(key=lambda c:c[1][0])
 if len(cs)!=2 or [list(c[1]) for c in cs]!=d["component_bounds"]:raise ValueError("exact separate folded side/front masks required")
 out=[]
 for i,b,n in cs:
  x0,y0,x1,y1=b
  if min(x0,y0,w-x1,h-y1)<d["required_margin_px"]:raise ValueError("folded view touches frame margin")
  raw=a[y0:y1,x0:x1].copy();m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
  out.append((raw[nn[0],nn[1]],m,b,n))
 return out


class Cormorant(Seabird):
 """Separate folded body, exact original opened wings, long-neck flight."""
 def __init__(self,views,profile,lod):
  super().__init__(views,profile,lod)
  # Both spread-wing views are measured in the original source. Scale the
  # dorsal span by the actual frontal wingspan/standing-height ratio,
  # rather than using the bent-neck dorsal length as a side proxy.
  f=profile["component_bounds"][1];d=profile["component_bounds"][2]
  front_span=f[2]-f[0];front_height=f[3]-f[1];dorsal_span=d[2]-d[0]
  self.dscale=float(self.height*front_span/front_height/dorsal_span)
  if not np.isfinite(self.dscale) or self.dscale<=0:raise ValueError("invalid exact spread-wing calibration")
  # Exact folded side shows separate near/far leg silhouettes.
  for lab,sign in (("L",1),("R",-1)):
   side=profile["side_leg_by_side"][lab];cx=abs(profile["front_foot_centers"][lab]-self.front_center)*self.fs
   for k,name in enumerate(("hip","knee","hock","foot")):self.rest[name+"_"+lab]=self.side_world(side[k],sign*cx)
   foot=self.rest["foot_"+lab];span=profile["front_toe_span_px"]*self.fs
   forward=abs(profile["side_forward_toe_by_side"][lab][0]-side[-1][0])*self.ss
   for i,(dx,dz) in enumerate(((-.48,.56),(-.18,.94),(.18,1),(.48,.63)),1):
    tip=np.array([foot[0]+sign*span*dx,0.,foot[2]+forward*dz])
    self.rest[f"toe{i}_{lab}"]=foot+np.array([sign*span*dx*.16,-foot[1]*.25,forward*dz*.13])
    self.rest[f"toe{i}_tip_{lab}"]=tip
  self.flight_pitch=float(profile["flight_pitch_degrees"])
  self.motion_calibration={"standing_height_m":self.height,"frontal_open_span_px":front_span,"frontal_standing_height_px":front_height,"dorsal_open_span_px":dorsal_span,"dorsal_scale_m_per_px":self.dscale,"flight_pitch_degrees":self.flight_pitch}
 def wings(self,out):
  super().wings(out)
  # The source's folded feathers slant aft AND downward. Rotate the exact
  # dorsal plate and joints into that diagonal; uniform deployed scaling
  # avoids shear on unfolding the original observed source.
  delta=self.side_world(self.profile["side_wing_tip"])-self.side_world(self.profile["side_wing_root"])
  angle=math.atan2(abs(delta[1]),abs(delta[2]))
  rot=core.Rotation.from_rotvec(np.array([-angle,0.,0.])).as_matrix()
  for lab in ("L","R"):
   repair=next(x for x in self.wing_repairs if x["wing"]==lab)
   w=self.profile["dorsal_wings"][lab];anchor=w["anchor"];box=w["box"]
   span=max(abs(box[0]-anchor[0]),abs(box[2]-anchor[0]))
   ratio=float(np.clip(np.linalg.norm(delta)/(span*self.dscale),.45,1.))
   adj=np.diag([ratio,ratio/repair["chord_fold_ratio"],ratio/repair["span_fold_ratio"]])
   transform=rot@adj;shoulder=self.rest["wing_shoulder_"+lab].copy()
   for name in ("elbow","wrist","tip"):
    key="wing_"+name+"_"+lab;self.rest[key]=shoulder+transform@(self.rest[key]-shoulder)
   for i,part in enumerate(self.parts):
    if part[0]!="observed dorsal wing "+lab:continue
    name,p,t,n,bone,mat,uv,weights=part
    p,t,n=core.closed_mesh(shoulder+(p-shoulder)@transform.T,t)
    self.parts[i]=(name,p,t,n,bone,mat,uv,weights);break
   else:raise ValueError("missing exact dorsal wing part")
   self.fold[lab]=tuple(core.Rotation.from_matrix(core.Rotation.from_quat(self.fold[lab]).as_matrix()@rot.T).as_quat())
   self.wing_scale[lab]=np.full(3,1./ratio)
   repair.update({"span_fold_ratio":ratio,"chord_fold_ratio":ratio,"source_fold_angle_degrees":math.degrees(angle),"uniform_flight_scale":1./ratio})
 def web(self,lab):
  # Preserve the existing closed membrane geometry, but attach each outer
  # web ray to its own independently articulated digit. The center remains
  # attached to the foot, so the inferred membrane bends with all four toes.
  super().web(lab)
  name,p,t,n,bone,mat,uv,_=self.parts[-1]
  if name!="source web membrane "+lab or len(p)!=10:raise ValueError("exact four-ray membrane required")
  ids=np.zeros((len(p),4),int);weights=np.zeros((len(p),4),float);weights[:,0]=1.
  for i in range(len(p)):
   ray=i%5;name_bone="foot_"+lab if ray==0 else f"toe{ray}_{lab}"
   ids[i,0]=self.names.index(name_bone)
  self.parts[-1]=(name,p,t,n,None,mat,uv,(ids,weights))
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t);S=core.mathrig.smooth;P=core.mathrig.pulse
  if clip=="Idle":
   qs["neck"]=core.q((1,0,0),2.4*math.sin(2*math.pi*t))
   qs["head"]=core.q((0,1,0),6.*math.sin(2*math.pi*t))
  elif clip=="Peck":
   qs["neck"]=core.q((1,0,0),19.*P(t));qs["head"]=core.q((1,0,0),11.*P(t))
  elif clip in ("Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"):
   deploy=1. if clip in ("Fly_Flap","Fly_Glide") else (S(t) if clip in ("Fly_Takeoff","Flee_Start") else 1.-S(t))
   pitch=self.flight_pitch*deploy;neck=12.*deploy
   # Cormorants extend the neck and tuck the four-webbed feet in flight.
   qs["pelvis"]=core.q((1,0,0),pitch);qs["neck"]=core.q((1,0,0),neck)
   qs["head"]=core.q((1,0,0),-pitch-neck);qs["tail"]=core.q((1,0,0),-11.*deploy)
   phase=2*math.pi*t;flap=math.sin(phase)
   sweep=(26.*flap-4.*flap*flap)*deploy if clip!="Fly_Glide" else 3.*deploy
   elbow=9.*math.sin(phase-.36)*deploy if clip!="Fly_Glide" else 2.*deploy
   wrist=6.*math.sin(phase-.62)*deploy if clip!="Fly_Glide" else 1.*deploy
   for lab,sign in (("L",1),("R",-1)):
    qs["wing_shoulder_"+lab]=core.qmul(core.q((1,0,0),-pitch),core.qmul(core.q((0,0,1),sign*sweep),core.qblend(core.mathrig.ID,self.fold[lab],deploy)))
    qs["wing_elbow_"+lab]=core.q((0,0,1),sign*elbow);qs["wing_wrist_"+lab]=core.q((0,0,1),sign*wrist)
    qs["hip_"+lab]=core.q((1,0,0),28.*deploy);qs["knee_"+lab]=core.q((1,0,0),16.*deploy)
    qs["hock_"+lab]=core.q((1,0,0),-34.*deploy);qs["foot_"+lab]=core.q((1,0,0),-10.*deploy)
    for k in range(1,5):qs[f"toe{k}_{lab}"]=core.q((1,0,0),14.*deploy)
  return tr,qs


class Albatross(Cormorant):
 """Exact folded body and long narrow observed wings; three attached webbed
 front toes, no fabricated fourth foot ray. Large, slow soaring cadence."""
 def __init__(self,views,profile,lod):
  Seabird.__init__(self,views,profile,lod)
  f=profile["component_bounds"][1];d=profile["component_bounds"][2]
  front_span=f[2]-f[0];front_height=f[3]-f[1];dorsal_span=d[2]-d[0]
  self.dscale=float(self.height*front_span/front_height/dorsal_span)
  if not np.isfinite(self.dscale) or self.dscale<=0:raise ValueError("invalid exact albatross span calibration")
  for lab,sign in (("L",1),("R",-1)):
   side=profile["side_leg_by_side"][lab];cx=abs(profile["front_foot_centers"][lab]-self.front_center)*self.fs
   for k,name in enumerate(("hip","knee","hock","foot")):self.rest[name+"_"+lab]=self.side_world(side[k],sign*cx)
   foot=self.rest["foot_"+lab];span=profile["front_toe_span_px"]*self.fs
   forward=abs(profile["side_forward_toe_by_side"][lab][0]-side[-1][0])*self.ss
   for i,(dx,dz) in enumerate(((-.43,.72),(0,1.),(.43,.72)),1):
    self.rest[f"toe{i}_{lab}"]=foot+np.array([sign*span*dx*.16,-foot[1]*.25,forward*dz*.13])
    self.rest[f"toe{i}_tip_{lab}"]=np.array([foot[0]+sign*span*dx,0.,foot[2]+forward*dz])
   # Preserve the existing 39-joint rig without visible invented hind anatomy.
   self.rest["toe4_"+lab]=foot+np.array([0.,-.003,-.002])
   self.rest["toe4_tip_"+lab]=foot+np.array([0.,-.004,-.003])
  self.flight_pitch=float(profile["flight_pitch_degrees"])
  self.motion_calibration={"standing_height_m":self.height,"frontal_open_span_px":front_span,"frontal_standing_height_px":front_height,"dorsal_open_span_px":dorsal_span,"dorsal_scale_m_per_px":self.dscale,"flight_pitch_degrees":self.flight_pitch,"visible_webbed_front_digits":3,"visible_hind_digit":False}
 def limbs(self):
  p=self.profile
  self.path("source measured tapered albatross bill",[self.side_world(x[:2]) for x in p["beak_curve"]],[x[2]*self.ss for x in p["beak_curve"]],"beak")
  for lab in ("L","R"):
   names=[n+"_"+lab for n in ("hip","knee","hock","foot")];r=[x*self.ss for x in p["leg_radii_px"]]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a)
    self.tube("source measured leg "+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,4):
    bone=f"toe{k}_{lab}";root=self.rest[bone];end=self.rest[f"toe{k}_tip_{lab}"];foot=self.rest["foot_"+lab];tr=p["digit_radius_px"]*self.ss
    d=core.unit(root-foot);self.tube("separate digit socket "+bone,foot-d*tr*.10,root+d*tr*.10,tr,tr*.80,"foot_"+lab)
    self.path("source toe ray "+bone,[root,root+(end-root)*.55+np.array([0,tr*.12,0]),end],[tr*.70,tr*.53,max(.00035,tr*.18)],bone)
   self.web(lab)
 def web(self,lab):
  Seabird.web(self,lab)
  name,p,t,n,bone,mat,uv,_=self.parts[-1]
  if name!="source web membrane "+lab or len(p)!=8:raise ValueError("exact three-ray membrane required")
  ids=np.zeros((len(p),4),int);weights=np.zeros((len(p),4),float);weights[:,0]=1.
  for i in range(len(p)):
   ray=i%4;ids[i,0]=self.names.index("foot_"+lab if ray==0 else f"toe{ray}_{lab}")
  self.parts[-1]=(name,p,t,n,None,mat,uv,(ids,weights))
 def pose(self,clip,t):
  tr,qs=Seabird.pose(self,clip,t);S=core.mathrig.smooth;P=core.mathrig.pulse
  if clip=="Idle":
   qs["neck"]=core.q((1,0,0),1.8*math.sin(2*math.pi*t));qs["head"]=core.q((0,1,0),5.*math.sin(2*math.pi*t))
  elif clip=="Peck":
   qs["neck"]=core.q((1,0,0),18.*P(t));qs["head"]=core.q((1,0,0),15.*P(t))
  elif clip in ("Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"):
   deploy=1. if clip in ("Fly_Flap","Fly_Glide") else (S(t) if clip in ("Fly_Takeoff","Flee_Start") else 1.-S(t))
   pitch=self.flight_pitch*deploy;qs["pelvis"]=core.q((1,0,0),pitch)
   qs["neck"]=core.q((1,0,0),-.35*pitch);qs["head"]=core.q((1,0,0),-.55*pitch)
   qs["tail"]=core.q((1,0,0),-7.*deploy)
   phase=2*math.pi*t;flap=math.sin(phase)
   sweep=(18.*flap-3.*flap*flap)*deploy if clip!="Fly_Glide" else 2.*deploy
   elbow=5.*math.sin(phase-.36)*deploy if clip!="Fly_Glide" else 1.*deploy
   wrist=4.*math.sin(phase-.62)*deploy if clip!="Fly_Glide" else .5*deploy
   for lab,sign in (("L",1),("R",-1)):
    qs["wing_shoulder_"+lab]=core.qmul(core.q((1,0,0),-pitch),core.qmul(core.q((0,0,1),sign*sweep),core.qblend(core.mathrig.ID,self.fold[lab],deploy)))
    qs["wing_elbow_"+lab]=core.q((0,0,1),sign*elbow);qs["wing_wrist_"+lab]=core.q((0,0,1),sign*wrist)
    qs["hip_"+lab]=core.q((1,0,0),32.*deploy);qs["knee_"+lab]=core.q((1,0,0),18.*deploy)
    qs["hock_"+lab]=core.q((1,0,0),-38.*deploy);qs["foot_"+lab]=core.q((1,0,0),-12.*deploy)
    for k in range(1,4):qs[f"toe{k}_{lab}"]=core.q((1,0,0),12.*deploy)
  return tr,qs

def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-seabird-family-profile-v1' or species!=p['runtime_species'] or p['visual_approval'] or p['production_activation']:raise ValueError('profile invalid')
 v=common.views(ref,p)
 if species in ("cormorant","albatross"):
  side,front=folded_views(profile,p);v=[side,front,v[2]]
 out.mkdir(parents=True,exist_ok=False);b=(Albatross if species=="albatross" else Cormorant if species=="cormorant" else Seabird)(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;f=p['flight_flap_seconds'];core.CLIPS={**old,'Idle':(2.4,True),'Walk':(1.05,True),'Run':(.75,True),'Peck':(1.,False),'Fly_Takeoff':(1.2,False),'Fly_Flap':(f,True),'Fly_Glide':(2.4,True),'Fly_Land':(1.15,False),'Flee_Start':(1.05,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={**({'folded_supplement_sha256':p['folded_supplement']['sha256'],'motion_calibration':b.motion_calibration} if isinstance(b,Cormorant) else {}),'schema':'sea-ledger-seabird-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'webbed_digits':p['webbed_digits'],'web_extent':p['web_extent'],'forked_tail_branches':len(p.get('forked_tail',[])),'source_anatomy':('Exact original long narrow open dorsal wing/tail and pinned folded side/front; source bill and three independently articulated webbed front toes, no visible fourth toe geometry; concealed depth, underside and fold remain inferred; review only.' if isinstance(b,Albatross) else 'Exact original open dorsal wing/tail and independent pinned folded side/front; narrow hooked bill, long neck and source webbed feet. Concealed lateral depths, fourth toe ray, underside, and folding inferred; review only.' if isinstance(b,Cormorant) else 'Exact source masks, visible bill/tail/feet; species-specific web membrane topology, inferred concealed lateral dimensions, toe layout, underside and wing fold require review. No anatomy scan approval.'),'visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
