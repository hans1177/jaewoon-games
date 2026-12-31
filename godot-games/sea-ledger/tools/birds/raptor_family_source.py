#!/usr/bin/env python3
"""Large soaring-bird specialization of the existing avian silhouette/rig maker.
Exact source-native profiles: hooked bill, separated curved claws, source wings/tail.
No unrelated bird mesh, no biological scan claim, no activation.
"""
import argparse,json,hashlib,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from birds import compact_galliform_source as core

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def views(ref,p):
 if sha(ref)!=p['source_sha256']:raise ValueError('exact source changed')
 im=Image.open(ref)
 if im.mode!='RGB' or im.format!='PNG' or list(im.size)!=p['image_size']:raise ValueError('source format changed')
 a=np.asarray(im,dtype=np.float32);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if bg.min()<175:raise ValueError('neutral source background required')
 mask=nd.binary_closing(np.max(abs(a-bg),axis=2)>p['threshold'],iterations=3);lab,k=nd.label(mask);counts=np.bincount(lab.ravel());cs=[]
 for i,bb in enumerate(nd.find_objects(lab),1):
  if bb and counts[i]>w*h*.015:
   y,x=bb;cs.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
 if len(cs)!=3:raise ValueError('exact three source views required')
 cs.sort(key=lambda c:c[1][0]);cs=[cs[0],*sorted(cs[1:],key=lambda c:c[1][1])]
 if [list(c[1]) for c in cs]!=p['component_bounds']:raise ValueError('exact mask component bounds changed')
 out=[]
 for i,b,n in cs:
  x0,y0,x1,y1=b;raw=a[y0:y1,x0:x1].copy();m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
  inner=nd.binary_erosion(m,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True);out.append((raw[nn[0],nn[1]],m,b,n))
 return out
class Raptor(core.Bird):
 def path(self,name,points,radii,bone):
  points=np.asarray(points);radii=np.asarray(radii);K=12 if not self.mobile else 8;rs=[]
  for i,(pt,r) in enumerate(zip(points,radii)):
   d=core.unit(points[min(i+1,len(points)-1)]-points[max(0,i-1)]);u=core.unit(np.cross(d,[1.,0,0] if abs(d[0])<.85 else [0.,1,0]));v=core.unit(np.cross(d,u));ang=np.arange(K)*2*np.pi/K
   rs.append(pt+r*(np.cos(ang)[:,None]*u+np.sin(ang)[:,None]*v))
  p,t,n=core.rings_mesh(rs);self.add(name,p,t,n,bone,2)
 def limbs(self):
  p=self.profile
  self.path('source measured decurved bill',[self.side_world(x[:2]) for x in p['beak_curve']],[x[2]*self.ss for x in p['beak_curve']],'beak')
  for lab in ('L','R'):
   names=[n+'_'+lab for n in ('hip','knee','hock','foot')];r=[x*self.ss for x in p['leg_radii_px']]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a)
    self.tube('measured leg '+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,5):
    bone='toe%d_%s'%(k,lab);tip='toe%d_tip_%s'%(k,lab);root=self.rest[bone];end=self.rest[tip];foot=self.rest['foot_'+lab];delta=end-root
    tr=p['digit_radius_px']*self.ss;claw=p['claw_curve_px']*self.ss
    d=core.unit(root-foot);self.tube('attached digit '+bone,foot-d*tr*.12,root+d*tr*.12,tr,tr*.85,'foot_'+lab)
    self.path('separate toe '+bone,[root,root+delta*.44+np.array([0,tr*.35,0]),root+delta*.78+np.array([0,tr*.18,0])],[tr*.82,tr*.70,tr*.45],bone)
    # Measured representative curvature from visible side/front bill/claw, not four identical exact observed toes.
    base=root+delta*.74+np.array([0,tr*.18,0]);direction=core.unit(delta+np.array([0,tr*.10,0]));mid=base+direction*claw*.52+np.array([0,claw*.12,0]);tippos=base+direction*claw*.72-np.array([0,claw*.42,0]);tippos[1]=max(.0008,tippos[1])
    self.path('curved distal claw '+bone,[base,mid,tippos],[tr*.46,tr*.30,max(.00035,tr*.08)],bone)
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t)
  # Large soaring cadence: restrained wing angles and no domestic-style peck.
  if clip=='Peck':qs['neck']=core.q((1,0,0),10*core.mathrig.pulse(t));qs['head']=core.q((1,0,0),20*core.mathrig.pulse(t))
  return tr,qs


class RaptorSoaring(Raptor):
 """Separate source-calibrated soaring profile; no changes to ground-fowl or parrot."""
 def __init__(self,v,p,lod):
  super().__init__(v,p,lod)
  # Use corresponding shoulder-to-tail anchors, not standing side bounding-box width.
  a=np.asarray(p['side_wing_root'],float);b=np.asarray(p['side_tail_base'],float)
  roots=np.mean([p['dorsal_wings'][x]['anchor'] for x in ('L','R')],axis=0)
  tail=np.asarray(p['dorsal_tail']['anchor'],float)
  measured=np.linalg.norm(b-a)*self.ss/np.linalg.norm(tail-roots)
  # Never demand expansion beyond existing measured fold geometry limits.
  caps=[]
  sf=self.side_world(p['side_wing_tip'])-self.side_world(p['side_wing_root'])
  for lab in ('L','R'):
   w=p['dorsal_wings'][lab];box=w['box'];x=w['anchor'][0]
   span=max(abs(box[0]-x),abs(box[2]-x))
   caps.extend([abs(sf[2])/(span*.45),abs(sf[1])/((box[3]-box[1])*.55)])
  old=self.dscale;self.dscale=float(min(measured,*caps))
  if not np.isfinite(self.dscale) or self.dscale<old*.95:raise ValueError('inconsistent soaring source anchors')
  self.flight_pitch=float(np.clip(math.degrees(math.atan2(abs((b-a)[1]),abs((b-a)[0])))-10.,25.,48.))
  self.flight_calibration={'source_shoulder_to_tail_scale_m_per_px':float(measured),'old_dorsal_scale_m_per_px':float(old),'bounded_dorsal_scale_m_per_px':self.dscale,'body_pitch_degrees':self.flight_pitch}
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t)
  if clip not in ('Fly_Takeoff','Fly_Flap','Fly_Glide','Fly_Land','Flee_Start'):return tr,qs
  S=core.mathrig.smooth
  deploy=1. if clip in ('Fly_Flap','Fly_Glide') else (S(t) if clip in ('Fly_Takeoff','Flee_Start') else 1.-S(t))
  pitch=self.flight_pitch*deploy;qs['pelvis']=core.q((1,0,0),pitch)
  qs['neck']=core.q((1,0,0),-.29*pitch);qs['head']=core.q((1,0,0),-.42*pitch)
  qs['tail']=core.q((1,0,0),-9.*deploy)
  phase=2*math.pi*t
  # The large wing powers down with a stronger sweep, wrist following the shoulder.
  sweep=math.sin(phase);shoulder=(40.*sweep-8.*sweep*sweep)*deploy if clip!='Fly_Glide' else 4.*deploy
  elbow=12.*math.sin(phase-.38)*deploy if clip!='Fly_Glide' else 3.*deploy
  wrist=17.*math.sin(phase-.65)*deploy if clip!='Fly_Glide' else 2.*deploy
  for lab,sign in (('L',1),('R',-1)):
   # Counter-rotate body pitch before unfolding so dorsal wing plane stays aerodynamic.
   qs['wing_shoulder_'+lab]=core.qmul(core.q((1,0,0),-pitch),core.qmul(core.q((0,0,1),sign*shoulder),core.qblend(core.mathrig.ID,self.fold[lab],deploy)))
   qs['wing_elbow_'+lab]=core.q((0,0,1),sign*elbow)
   qs['wing_wrist_'+lab]=core.q((0,0,1),sign*wrist)
   qs['wing_tip_'+lab]=core.q((0,1,0),sign*3.*deploy)
   qs['hip_'+lab]=core.q((1,0,0),35.*deploy)
   qs['knee_'+lab]=core.q((1,0,0),18.*deploy)
   qs['hock_'+lab]=core.q((1,0,0),-33.*deploy)
   qs['foot_'+lab]=core.q((1,0,0),-15.*deploy)
   for k in range(1,5):qs['toe%d_%s'%(k,lab)]=core.q((1,0,0),(21. if k<4 else -17.)*deploy)
  return tr,qs

def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-raptor-family-profile-v1' or species!=p['runtime_species'] or p['visual_approval'] or p['production_activation']:raise ValueError('profile invalid')
 v=views(ref,p);out.mkdir(parents=True,exist_ok=False);b=(RaptorSoaring if species=="bald_eagle" else Raptor)(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,'Idle':(2.8,True),'Walk':(1.25,True),'Run':(.8,True),'Peck':(1.15,False),'Fly_Takeoff':(1.35,False),'Fly_Flap':(1.22 if species=='bald_eagle' else .95,True),'Fly_Glide':(2.4,True),'Fly_Land':(1.25,False),'Flee_Start':(1.1,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={**({'flight_calibration':b.flight_calibration} if isinstance(b,RaptorSoaring) else {}),'schema':'sea-ledger-raptor-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'source_anatomy':'exact source masked plumage/wing/tail, source-measured hooked bill and representative curved claws; hidden underside, depth, occluded toes and feather gaps inferred, review pending','visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
