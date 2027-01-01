#!/usr/bin/env python3
"""Exact pelican side/front/folded original plus independent spread dorsal.
Separate closed upper bill and source-observed throat pouch, four web rays,
slow wing strokes and swimming. Concealed depth/pouch deformation inferred;
no active asset, no mouth-opening claim.
"""
import argparse,math,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from birds import seabird_family_source as seabird
from birds import raptor_family_source as common
from birds import compact_galliform_source as core
sha=common.sha

def spread_view(path,p):
 d=p['spread_supplement']
 if sha(path)!=d['sha256']:raise ValueError('exact dorsal source changed')
 im=Image.open(path)
 if im.mode!='RGB' or im.format!='PNG' or list(im.size)!=d['image_size']:raise ValueError('source format changed')
 a=np.asarray(im,dtype=float);h,w=a.shape[:2]
 bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 if list(bg)!=d['background_rgb']:raise ValueError('exact source background changed')
 m=nd.binary_closing(np.max(abs(a-bg),axis=2)>d['threshold'],iterations=3);l,n=nd.label(m);cnt=np.bincount(l.ravel())
 cs=[(i,(b[1].start,b[0].start,b[1].stop,b[0].stop),int(cnt[i])) for i,b in enumerate(nd.find_objects(l),1) if b and cnt[i]>w*h*.015]
 if len(cs)!=1 or list(cs[0][1])!=d['bbox']:raise ValueError('exact spread source silhouette changed')
 i,b,N=cs[0];x0,y0,x1,y1=b
 # Only this exact replacement may use its independently pinned tighter
 # but fully connected multi-threshold observed extent, not arbitrary source.
 if d['sha256']=='69ca65e8b0141817e7658ceb4929eee1c0dc3bf58246234b0cd689b8a7ecbe8e':
  for th in (8,18):
   mm=nd.binary_closing(np.max(abs(a-bg),axis=2)>th,iterations=3);ll,nn=nd.label(mm);cc=np.bincount(ll.ravel())
   bb=[(b[1].start,b[0].start,b[1].stop,b[0].stop) for j,b in enumerate(nd.find_objects(ll),1) if b and cc[j]>w*h*.015]
   if len(bb)!=1 or list(bb[0])!=d[f'threshold{th}_bbox']:raise ValueError('exact replacement full extent changed')
   xx0,yy0,xx1,yy1=bb[0]
   if min(xx0,yy0,w-xx1,h-yy1)<15:raise ValueError('replacement source edge clipped')
 elif min(x0,y0,w-x1,h-y1)<18:raise ValueError('spread source frame margin')
 mask=nd.binary_fill_holes(l[y0:y1,x0:x1]==i);raw=a[y0:y1,x0:x1];inner=nd.binary_erosion(mask,iterations=2);nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
 return raw[nn[0],nn[1]],mask,b,N

class Pelican(seabird.Seabird):
 def __init__(self,views,p,lod):
  super().__init__(views,p,lod)
  # Source side crop includes the pouch and bill. Remove only their traced
  # visible contour before the continuous feathered body loft; it must not
  # turn the throat pouch into a giant generic body protrusion.
  pix,mask,b,N=self.s;x0,y0,_,_=b
  cut=Image.new('1',(mask.shape[1],mask.shape[0]));ImageDraw.Draw(cut).polygon([(x-x0,y-y0) for x,y in p['bill_pouch_outline']],fill=1)
  body=mask & ~np.asarray(cut,dtype=bool)
  self.s=(pix,body,b,N)
  # Longitudinal distance from source side tip/tail calibrates the deployed
  # dorsal scale; independently observed photographic pose discrepancy retained.
  self.dscale=float((p['side_tail_tip'][0]-p['side_beak_tip'][0])*self.ss/(self.d[2][3]-self.d[2][1]))
  self.flight_pitch=float(p['flight_pitch_degrees'])
  self.motion_calibration={'standing_height_m':self.height,'deployed_dorsal_scale_m_per_px':self.dscale,'dorsal_px_span':self.d[2][2]-self.d[2][0],'flight_pitch_degrees':self.flight_pitch}
  for lab,sign in (('L',1),('R',-1)):
   side=p['side_leg_by_side'][lab];cx=abs(p['front_foot_centers'][lab]-self.front_center)*self.fs
   for k,name in enumerate(('hip','knee','hock','foot')):self.rest[name+'_'+lab]=self.side_world(side[k],sign*cx)
   foot=self.rest['foot_'+lab];span=p['front_toe_span_px']*self.fs;forward=abs(p['side_forward_toe_by_side'][lab][0]-side[-1][0])*self.ss
   for i,(dx,dz) in enumerate(((-.48,.58),(-.18,.95),(.18,1.),(.48,.62)),1):
    self.rest[f'toe{i}_{lab}']=foot+np.array([sign*span*dx*.16,-foot[1]*.25,forward*dz*.13])
    self.rest[f'toe{i}_tip_{lab}']=np.array([foot[0]+sign*span*dx,0.,foot[2]+forward*dz])
 def bill_loft(self,name,rows):
  # x, top/bottom side pixels, half transverse width in source-equivalent
  # frontal pixels. Tapered closed rings retain the actual curved bill/pouch
  # outline; lateral cross-section and hidden underside inferred.
  K=24 if not self.mobile else 12;angles=np.arange(K)*2*np.pi/K;rr=[]
  for x,y0,y1,r in rows:
   center=self.side_world((x,(y0+y1)/2))
   rr.append(center+np.c_[r*self.fs*np.sin(angles),((y1-y0)/2)*self.ss*np.cos(angles),np.zeros(K)])
  p,t,n=core.rings_mesh(rr);self.add(name,p,t,n,'beak',2)
 def limbs(self):
  p=self.profile
  self.bill_loft('source closed long upper bill',p['upper_bill_sections'])
  self.bill_loft('source separate gular pouch',p['pouch_sections'])
  # Pelican has four webbed rays; 3 front extrema observed, concealed fourth
  # ray inferred within contiguous membrane. Each ray is independently bound.
  for lab in ('L','R'):
   names=[n+'_'+lab for n in ('hip','knee','hock','foot')];r=[x*self.ss for x in p['leg_radii_px']]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];u=core.unit(b-a)
    self.tube('source measured short leg '+names[k],a-u*r[k]*.3,b+u*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,5):
    bone=f'toe{k}_{lab}';root=self.rest[bone];end=self.rest[f'toe{k}_tip_{lab}'];foot=self.rest['foot_'+lab];tr=p['digit_radius_px']*self.ss
    v=core.unit(root-foot);self.tube('attached web ray socket '+bone,foot-v*tr*.1,root+v*tr*.1,tr,tr*.8,'foot_'+lab)
    self.path('articulated web ray '+bone,[root,root+(end-root)*.55+np.array([0,tr*.12,0]),end],[tr*.70,tr*.53,max(.00035,tr*.18)],bone)
   self.web(lab)
 def web(self,lab):
  super().web(lab)
  name,p,t,n,bone,mat,uv,_=self.parts[-1]
  if name!="source web membrane "+lab or len(p)!=10:raise ValueError("exact four-ray membrane required")
  ids=np.zeros((len(p),4),int);weights=np.zeros((len(p),4),float);weights[:,0]=1.
  for i in range(len(p)):
   ray=i%5;ids[i,0]=self.names.index("foot_"+lab if ray==0 else f"toe{ray}_{lab}")
  self.parts[-1]=(name,p,t,n,None,mat,uv,(ids,weights))
 def wings(self,out):
  # Existing exact open-dorsal plate fold calibration, same closed mesh/skin.
  # Call Cormorant's fold as an unbound method is invalid for super(); reuse
  # source-independent core then bounded measured diagonal rest adjustment.
  super().wings(out)
  delta=self.side_world(self.profile['side_wing_tip'])-self.side_world(self.profile['side_wing_root'])
  angle=math.atan2(abs(delta[1]),abs(delta[2]));rot=core.Rotation.from_rotvec(np.array([-angle,0.,0.])).as_matrix()
  for lab in ('L','R'):
   repair=next(x for x in self.wing_repairs if x['wing']==lab);w=self.profile['dorsal_wings'][lab];anchor=w['anchor'];box=w['box']
   span=max(abs(box[0]-anchor[0]),abs(box[2]-anchor[0]))
   ratio=float(np.clip(np.linalg.norm(delta)/(span*self.dscale),.45,1.));transform=rot@np.diag([ratio,ratio/repair['chord_fold_ratio'],ratio/repair['span_fold_ratio']]);shoulder=self.rest['wing_shoulder_'+lab].copy()
   for n in ('elbow','wrist','tip'):
    k='wing_'+n+'_'+lab;self.rest[k]=shoulder+transform@(self.rest[k]-shoulder)
   for i,part in enumerate(self.parts):
    if part[0]!='observed dorsal wing '+lab:continue
    name,p,t,n,bone,mat,uv,weights=part;p,t,n=core.closed_mesh(shoulder+(p-shoulder)@transform.T,t);self.parts[i]=(name,p,t,n,bone,mat,uv,weights);break
   else:raise ValueError('missing unmodified dorsal source wing')
   self.fold[lab]=tuple(core.Rotation.from_matrix(core.Rotation.from_quat(self.fold[lab]).as_matrix()@rot.T).as_quat());self.wing_scale[lab]=np.full(3,1./ratio)
   repair.update(span_fold_ratio=ratio,chord_fold_ratio=ratio,source_fold_angle_degrees=math.degrees(angle),uniform_flight_scale=1./ratio)
 def pose(self,clip,t):
  if clip in ('Swim_Stroke','Swim_Glide'):
   tr=np.zeros(3);qs={n:core.mathrig.ID for n in self.names};ph=2*math.pi*t
   qs['pelvis']=core.q((1,0,0),5.+1.2*math.sin(ph));qs['head']=core.q((1,0,0),-5.-.6*math.sin(ph))
   for lab,off in (('L',0.),('R',math.pi)):
    stroke=math.sin(ph+off) if clip=='Swim_Stroke' else .13*math.sin(ph+off)
    qs['hip_'+lab]=core.q((1,0,0),-7.+15.*stroke);qs['knee_'+lab]=core.q((1,0,0),19.*stroke)
    qs['hock_'+lab]=core.q((1,0,0),-17.*stroke);qs['foot_'+lab]=core.q((1,0,0),-14.*stroke)
    for i in range(1,5):qs[f'toe{i}_{lab}']=core.q((1,0,0),9.*stroke)
   return tr,qs
  tr,qs=super().pose(clip,t);S=core.mathrig.smooth
  if clip in ('Fly_Takeoff','Fly_Flap','Fly_Glide','Fly_Land','Flee_Start'):
   deploy=1. if clip in ('Fly_Flap','Fly_Glide') else (S(t) if clip in ('Fly_Takeoff','Flee_Start') else 1.-S(t))
   pitch=self.flight_pitch*deploy;qs['pelvis']=core.q((1,0,0),pitch);qs['neck']=core.q((1,0,0),-.62*pitch);qs['head']=core.q((1,0,0),-.38*pitch-15.*deploy)
   qs['tail']=core.q((1,0,0),-8.*deploy)
   ph=2*math.pi*t;s=math.sin(ph);sweep=(30.*s-5.*s*s)*deploy if clip!='Fly_Glide' else 2.*deploy
   elbow=8.*math.sin(ph-.35)*deploy if clip!='Fly_Glide' else 2.*deploy;wrist=9.*math.sin(ph-.55)*deploy if clip!='Fly_Glide' else 1.*deploy
   for lab,sign in (('L',1),('R',-1)):
    qs['wing_shoulder_'+lab]=core.qmul(core.q((1,0,0),-pitch),core.qmul(core.q((0,0,1),sign*sweep),core.qblend(core.mathrig.ID,self.fold[lab],deploy)))
    qs['wing_elbow_'+lab]=core.q((0,0,1),sign*elbow);qs['wing_wrist_'+lab]=core.q((0,0,1),sign*wrist)
    qs['hip_'+lab]=core.q((1,0,0),22.*deploy);qs['knee_'+lab]=core.q((1,0,0),13.*deploy);qs['hock_'+lab]=core.q((1,0,0),-25.*deploy);qs['foot_'+lab]=core.q((1,0,0),-10.*deploy)
    for i in range(1,5):qs[f'toe{i}_{lab}']=core.q((1,0,0),13.*deploy)
  return tr,qs

def produce(ref,supplement,profile,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profile']
 if d['schema']!='sea-ledger-pelican-family-profile-v1' or p['runtime_species']!='pelican' or p['visual_approval'] or p['production_activation']:raise ValueError('profile invalid')
 v=common.views(ref,p);spread=spread_view(supplement,p)
 out.mkdir(parents=True,exist_ok=False);b=Pelican((v[0],v[1],spread),p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;core.CLIPS={**old,'Idle':(2.9,True),'Walk':(1.3,True),'Run':(.96,True),'Peck':(1.4,False),'Fly_Takeoff':(1.8,False),'Fly_Flap':(1.7,True),'Fly_Glide':(2.6,True),'Fly_Land':(1.7,False),'Flee_Start':(1.5,False),'Swim_Stroke':(1.6,True),'Swim_Glide':(2.4,True)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={'schema':'sea-ledger-pelican-family-candidate-v1','species':'pelican','source_sha256':sha(ref),'supplement_sha256':sha(supplement),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'motion_calibration':b.motion_calibration,'gular_pouch':'separate closed observed profile; hidden depth inferred; no open mouth claim','webbed_digits':4,'webbed_fourth_ray':'inferred within visible contiguous membrane, no scientific anatomy approval','lod':lod,**r,'visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--supplement',type=Path,required=True);a.add_argument('--profile',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.supplement,x.profile,x.output,x.lod)))
