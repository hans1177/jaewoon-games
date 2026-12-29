#!/usr/bin/env python3
"""Source-specific open-wing seabird variant of existing avian maker.
Uses exact original gull/gannet/frigatebird masks; webbed toes and forked tail
are distinct observed features, hidden geometry remains a review candidate.
"""
import argparse,json
from pathlib import Path
import numpy as np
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
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-seabird-family-profile-v1' or species!=p['runtime_species'] or p['visual_approval'] or p['production_activation']:raise ValueError('profile invalid')
 v=common.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Seabird(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;f=p['flight_flap_seconds'];core.CLIPS={**old,'Idle':(2.4,True),'Walk':(1.05,True),'Run':(.75,True),'Peck':(1.,False),'Fly_Takeoff':(1.2,False),'Fly_Flap':(f,True),'Fly_Glide':(2.4,True),'Fly_Land':(1.15,False),'Flee_Start':(1.05,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={'schema':'sea-ledger-seabird-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'webbed_digits':p['webbed_digits'],'web_extent':p['web_extent'],'forked_tail_branches':len(p.get('forked_tail',[])),'source_anatomy':'Exact source masks, visible bill/tail/feet; species-specific web membrane topology, inferred concealed lateral dimensions, toe layout, underside and wing fold require review. No anatomy scan approval.','visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
