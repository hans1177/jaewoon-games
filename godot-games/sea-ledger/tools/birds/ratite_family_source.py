#!/usr/bin/env python3
"""Actual flightless source family: source silhouette torso/neck, grounded gait.
No fabricated flight wings, source-specific toes and bill. Rear/dorsal source
is recorded and available in atlas; side/front loft depth remains inferred.
"""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
from birds import compact_galliform_source as core
from birds import raptor_family_source as common
sha=common.sha
CLIPS={'Idle':(2.8,True),'Walk':(1.35,True),'Run':(.85,True),'Peck':(1.4,False),'Alert':(1.15,False),'Graze':(2.,True),'Flee_Run':(1.2,False)}
class Ratite(common.Raptor):
 def __init__(self,views,p,lod):
  self.s,self.f,self.d=views;self.profile=p;self.mobile=lod=='mobile';self.parts=[];self.rest={};self.parents={};self.fold={};self.wing_scale={};self.gait_factors={};self.gait_attempts={};self.wing_repairs=[]
  self.height=float(p['authoring_height_m']);self.ss=self.height/(self.s[1].shape[0]-1);self.fs=self.height/(self.f[1].shape[0]-1);self.origin=p['side_origin_x'];self.ground=self.s[2][3]-1;self.front_center=p['front_center_x']
  self.joint('root',None,[0,0,0]);self.joint('pelvis','root',self.side_world(p['side_pelvis']));self.joint('chest','pelvis',self.side_world(p['side_chest']));self.joint('neck','chest',self.side_world(p['side_neck']));parent='neck'
  self.neck_chain=['neck']
  for i,pt in enumerate(p.get('neck_intermediate',[])):
   n='neck_segment_'+str(i+1);self.joint(n,parent,self.side_world(pt));self.neck_chain.append(n);parent=n
  self.joint('head',parent,self.side_world(p['side_head']));self.joint('beak','head',self.side_world(p['side_beak_base']))
  for lab,sign in (('L',1),('R',-1)):
   lateral=abs(p['front_foot_centers'][lab]-self.front_center)*self.fs
   for k,name in enumerate(('hip','knee','hock','foot')):
    parent='pelvis' if k==0 else ('hip','knee','hock')[k-1]+'_'+lab;self.joint(name+'_'+lab,parent,self.side_world(p['side_leg'][k],sign*lateral))
   foot=self.rest['foot_'+lab];span=p['front_toe_span_px']*self.fs;forward=abs(p['side_forward_toe'][0]-p['side_leg'][-1][0])*self.ss
   for i,(dx,dz) in enumerate(p['toe_rays'],1):
    root=foot+np.array([sign*span*dx*.17,-foot[1]*.20,forward*dz*.15]);tip=np.array([foot[0]+sign*span*dx,.0008,foot[2]+forward*dz]);b=f'toe{i}_{lab}';self.joint(b,'foot_'+lab,root);self.joint(f'toe{i}_tip_{lab}',b,tip)
  self.names=list(self.rest)
 def body_weights(self,vertices):
  y,z=vertices[:,1],vertices[:,2];pel=self.rest["pelvis"];ch=self.rest["chest"];chain=["chest",*self.neck_chain,"head"];heights=np.array([self.rest[k][1] for k in chain]);
  if np.any(np.diff(heights)<=0):raise ValueError("source neck station order")
  ids=np.zeros((len(vertices),4),int);w=np.zeros((len(vertices),4))
  for i,(yy,zz) in enumerate(zip(y,z)):
   if yy<=heights[0]:
    f=np.clip((zz-pel[2])/max(.01,ch[2]-pel[2]),0,1);ids[i,:2]=[self.names.index("pelvis"),self.names.index("chest")];w[i,:2]=[1-f,f]
   else:
    k=min(len(heights)-2,max(0,int(np.searchsorted(heights,yy,side="right")-1)));f=np.clip((yy-heights[k])/(heights[k+1]-heights[k]),0,1);ids[i,:2]=[self.names.index(chain[k]),self.names.index(chain[k+1])];w[i,:2]=[1-f,f]
  return ids,w
 def limbs(self):
  p=self.profile
  self.path('source measured flightless bill',[self.side_world(x[:2]) for x in p['beak_curve']],[x[2]*self.ss for x in p['beak_curve']],'beak')
  for lab in ('L','R'):
   names=[n+'_'+lab for n in ('hip','knee','hock','foot')];r=[x*self.ss for x in p['leg_radii_px']]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a);self.tube('source measured terrestrial leg '+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for i,radscale in enumerate(p['toe_radius_scale'],1):
    bone=f'toe{i}_{lab}';root=self.rest[bone];end=self.rest[f'toe{i}_tip_{lab}'];foot=self.rest['foot_'+lab];tr=p['digit_radius_px']*self.ss*radscale;d=core.unit(root-foot);self.tube('separate target-source digit socket '+bone,foot-d*tr*.10,root+d*tr*.10,tr,tr*.85,'foot_'+lab)
    delta=end-root;self.path('source digit '+bone,[root,root+delta*.45+np.array([0,tr*.4,0]),root+delta*.82+np.array([0,tr*.2,0]),end],[tr*.8,tr*.75,tr*.50,max(.00035,tr*.18)],bone)
 def pose(self,clip,t):
  if clip in ('Walk','Run','Idle','Peck','Alert'):
   tr,qs=super().pose(clip,t)
   if clip=='Peck':
    for n in self.neck_chain:qs[n]=core.q((1,0,0),self.profile['peck_neck_degrees']/len(self.neck_chain)*core.mathrig.pulse(t))
    qs['head']=core.q((1,0,0),self.profile['peck_head_degrees']*core.mathrig.pulse(t))
   return tr,qs
  if clip=='Flee_Run':return super().pose('Run',core.mathrig.smooth(t))
  if clip=='Graze':
   q={n:core.mathrig.ID for n in self.names};u=core.mathrig.pulse(t)
   for n in self.neck_chain:q[n]=core.q((1,0,0),self.profile['peck_neck_degrees']*.65/len(self.neck_chain)*u)
   q['head']=core.q((1,0,0),self.profile['peck_head_degrees']*.75*u);return np.zeros(3),q
  raise ValueError('no flight or unsupported motion')
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-ratite-family-profile-v1' or species!=p['runtime_species'] or p['visual_approval'] or p['production_activation']:raise ValueError('profile invalid')
 v=common.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Ratite(v,p,lod);b.body(out);b.limbs();Image.fromarray(np.uint8(np.clip(b.d[0],0,255))).save(out/'dorsal_atlas.png')
 old=core.CLIPS;core.CLIPS=CLIPS
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={'schema':'sea-ledger-ratite-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'toe_count_per_foot':len(p['toe_rays']),'forward_toe_count':p['forward_toe_count'],'flightless':True,'source_anatomy':'source-specific standing silhouette/neck, bill and actual visible digit count; depth, concealed limbs and feather overhang inferred. No fake flight or wing skin. Rear/dorsal atlas retained but not substituted for observed side/front body.','visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
