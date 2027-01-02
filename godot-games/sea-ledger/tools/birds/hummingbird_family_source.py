#!/usr/bin/env python3
"""Exact original hummingbird specialist, no runtime activation.
Representative miniature scale and source-measured needle bill, not exact taxonomic scan.
Uses existing silhouette/rig machinery; rapid visible flight is intentionally display-slowed.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from birds import compact_galliform_source as core
from birds import raptor_family_source as shared
sha=shared.sha
def source_span_calibration(views,p):
 """Source landmarks and mask pixels in authored units, not candidate-derived bounds."""
 s,_,d=views
 ss=float(p['authoring_height_m'])/(s[1].shape[0]-1)
 scale=(p['side_tail_tip'][0]-p['side_beak_tip'][0])*ss/d[1].shape[0]
 if not math.isfinite(scale) or scale<=0:raise ValueError('invalid source calibration')
 mask=d[1];x0,y0,_,_=d[2];wings={}
 for lab,sign in (('L',1),('R',-1)):
  w=p['dorsal_wings'][lab];a=w['anchor'];box=w['box'];ax,ay=a[0]-x0,a[1]-y0
  if not (0<=ax<mask.shape[1] and 0<=ay<mask.shape[0] and mask[ay,ax]):raise ValueError('source wing anchor missing')
  lo=max(0,box[0]-x0);hi=min(mask.shape[1],box[2]-x0+1);top=max(0,box[1]-y0);bottom=min(mask.shape[0],box[3]-y0+1)
  _,xs=np.nonzero(mask[top:bottom,lo:hi])
  if not len(xs):raise ValueError('source wing outer mask missing')
  outer=int((xs.max() if sign>0 else xs.min())+lo+x0);pixels=sign*(outer-a[0])
  if pixels<=0:raise ValueError('invalid measured wing direction')
  wings[lab]={'anchor_x_px':int(a[0]),'outer_x_px':outer,'lateral_pixels':pixels,'lateral_span_m':pixels*scale}
 # Two source pixels account for raster sampling and float precision; not a percentage/absolute bird size waiver.
 return {'source_sha256':p['source_sha256'],'scale_m_per_dorsal_pixel':scale,'tolerance_m':2*scale,'wings':wings}

class Hummingbird(shared.Raptor):
 def __init__(self,views,profile,lod):
  super().__init__(views,profile,lod)
  self.source_calibration=source_span_calibration(views,profile)
  # The tiny perching feet have three forward rays and one rear ray; no raptor talon sizing.
  for lab,sign in (('L',1),('R',-1)):
   # Side image exposes two independently offset feet; preserve measured offsets.
   xs=self.rest['foot_'+lab][0];points=profile['side_leg_by_side'][lab]
   for n,point in zip(('hip','knee','hock','foot'),points):self.rest[n+'_'+lab]=self.side_world(point,xs)
   foot=self.rest['foot_'+lab];span=profile['front_toe_span_px']*self.fs
   toes=profile['side_toe_by_side'][lab]
   forward=abs(toes['forward'][0]-points[-1][0])*self.ss
   rear=abs(toes['rear'][0]-points[-1][0])*self.ss
   for i,(dx,dz) in enumerate(((-.44*span,.68*forward),(0.,forward),(.44*span,.68*forward),(.12*span,-rear)),1):
    root=foot+np.array([sign*dx*.17,-foot[1]*.23,dz*.14]);end=np.array([foot[0]+sign*dx,0.,foot[2]+dz])
    self.rest[f'toe{i}_{lab}']=root;self.rest[f'toe{i}_tip_{lab}']=end
 def limbs(self):
  p=self.profile
  self.path('source measured slender nectar bill',[self.side_world(x[:2]) for x in p['beak_curve']],[x[2]*self.ss for x in p['beak_curve']],'beak')
  for lab in ('L','R'):
   names=[n+'_'+lab for n in ('hip','knee','hock','foot')];r=[x*self.ss for x in p['leg_radii_px']]
   for k in range(3):
    a,b=self.rest[names[k]],self.rest[names[k+1]];d=core.unit(b-a)
    self.tube('small feathered leg '+names[k],a-d*r[k]*.3,b+d*r[k+1]*.3,r[k],r[k+1],names[k])
   for k in range(1,5):
    bone=f'toe{k}_{lab}';foot=self.rest['foot_'+lab];root=self.rest[bone];end=self.rest[f'toe{k}_tip_{lab}'];tr=p['digit_radius_px']*self.ss
    d=core.unit(root-foot);self.tube('tiny toe socket '+bone,foot-d*tr*.1,root+d*tr*.12,tr,tr*.8,'foot_'+lab)
    delta=end-root;self.path('slender perch toe '+bone,[root,root+delta*.52,end],[tr*.78,tr*.53,max(.000075,tr*.17)],bone)
 def wings(self,out):
  # Folded lateral view is pitched downward along the measured side shoulder-to-tip axis.
  # Keep source dorsal UVs and exact shoulder seating. Pitch is source-derived, not species alias.
  self.names=list(self.rest)
  for lab,sign in (('L',1),('R',-1)):
   w=self.profile['dorsal_wings'][lab];anchor=np.asarray(w['anchor']);box=w['box']
   shoulder=self.side_world(self.profile['side_wing_root'],sign*self.profile['front_wing_root_lateral_px']*self.fs)
   yy,zc,zr,xc=self.body_envelope;cy=float(np.interp(shoulder[1],yy,zc));rr=float(np.interp(shoulder[1],yy,zr));xx=float(np.interp(shoulder[1],yy,xc))
   surface=xx*math.sqrt(max(0,1-((shoulder[2]-cy)/max(rr,.001))**2));old_x=shoulder[0]
   if surface<self.height*.015:raise ValueError('measured wing root outside core envelope')
   shoulder[0]=sign*max(self.height*.015,surface-self.height*.006)
   delta=self.side_world(self.profile['side_wing_tip'])-self.side_world(self.profile['side_wing_root'])
   pitch=math.degrees(math.atan2(delta[1],-delta[2]))
   F=core.Rotation.from_euler('x',pitch,degrees=True).as_matrix()@np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
   if abs(np.linalg.det(F)-1)>1e-6:raise ValueError('fold basis')
   span=self.source_calibration['wings'][lab]['lateral_pixels']
   span_ratio=min(1.,max(.45,np.linalg.norm(delta[1:])/max(.001,span*self.dscale)))
   # The fold basis is rotated into y/z; equal local scales preserve the
   # exact source span AND chord after inverse unfolding. Unequal y/z scale
   # distorts a pitched plane and inflates the deployed miniature wing.
   chord_ratio=span_ratio
   def mapxy(xy,h):return shoulder+F@np.array([(xy[0]-anchor[0])*self.dscale*span_ratio,h,(anchor[1]-xy[1])*self.dscale*chord_ratio])
   self.wing_scale[lab]=np.array([1.,1./chord_ratio,1./span_ratio])
   self.wing_repairs.append({'wing':lab,'original_shoulder_x_m':float(old_x),'measured_surface_x_m':surface,'inward_anchor_x_m':float(shoulder[0]),'span_fold_ratio':span_ratio,'chord_fold_ratio':chord_ratio,'side_measured_pitch_deg':pitch})
   bones=[]
   for i,x in enumerate((0,.40,.73,1.)):
    name='wing_'+('shoulder','elbow','wrist','tip')[i]+'_'+lab;parent='chest' if i==0 else bones[-1]
    self.joint(name,parent,mapxy(anchor+np.array([sign*span*x,span*.13*x]),0));bones.append(name)
   self.names=list(self.rest)
   def weights(xy):
    frac=np.clip(abs(xy[:,0]-anchor[0])/span,0,1);stations=np.array([0,.40,.73,1.]);ii=np.clip(np.searchsorted(stations,frac,side='right')-1,0,2);r=(frac-stations[ii])/(stations[ii+1]-stations[ii])
    ids=np.array([[self.names.index(bones[k]),self.names.index(bones[k+1]),0,0] for k in ii]);return ids,np.stack((1-r,r,np.zeros(len(r)),np.zeros(len(r))),axis=1)
   self.plate('observed dorsal wing '+lab,box,w['center'],mapxy,None,weights,thickness=self.height*.004)
   self.fold[lab]=tuple(core.Rotation.from_matrix(F.T).as_quat())
  tb=self.profile['dorsal_tail'];base=self.rest['tail'];tip=self.side_world(self.profile['side_tail_tip']);direction=core.unit(tip-base)
  normal=np.array([0.,-direction[2],direction[1]]);anchor=np.asarray(tb['anchor']);dy=tb['box'][3]-anchor[1]
  def tailmap(xy,h):
   return base+(tip-base)*((xy[1]-anchor[1])/dy)+np.array([(xy[0]-anchor[0])*self.dscale*.65,0.,0.])+normal*h
  self.plate('observed dark tail plate',tb['box'],tb['center'],tailmap,'tail',thickness=self.profile['tail_thickness_m'])
  core.Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/'dorsal_atlas.png')
  self.names=list(self.rest)
 def select_gait(self):
  # Small perching bird: compatibility clips use short flex, not long-legged IK gait.
  self.gait_attempts={k:[{'kind':'source-sized perch flex','solver':'joint_rotation','physical_gait_approval':False}] for k in ('Walk','Run')}
 def pose(self,clip,t):
  if clip in ('Walk','Run'):
   qs={n:core.mathrig.ID for n in self.names};tr=np.zeros(3)
   for lab,offset in (('L',0.),('R',.5)):
    phase=2*math.pi*(t+offset);amp=6 if clip=='Walk' else 10
    qs['knee_'+lab]=core.q((1,0,0),amp*math.sin(phase))
    qs['hock_'+lab]=core.q((1,0,0),-amp*.72*math.sin(phase))
    qs['foot_'+lab]=core.q((1,0,0),amp*.25*math.sin(phase))
   return tr,qs
  tr,qs=super().pose(clip,t)
  if clip in ('Fly_Flap','Fly_Glide','Fly_Takeoff','Fly_Land','Flee_Start'):
   S=core.mathrig.smooth;deploy=1. if clip in ('Fly_Flap','Fly_Glide') else (S(t) if clip in ('Fly_Takeoff','Flee_Start') else 1-S(t))
   # Display-readable figure-eight sweep with pronation; not measured biological Hz.
   cycles={'Fly_Flap':4,'Fly_Takeoff':5,'Fly_Land':4,'Flee_Start':5}.get(clip,0);phase=2*math.pi*cycles*t
   sweep=math.sin(phase)*deploy;lift=math.sin(phase*2)*deploy
   for lab,sign in (('L',1),('R',-1)):
    stroke=core.qmul(core.q((0,1,0),sign*37*sweep),core.q((0,0,1),sign*(10*sweep+12*lift)))
    qs['wing_shoulder_'+lab]=core.qmul(stroke,core.qblend(core.mathrig.ID,self.fold[lab],deploy))
    qs['wing_elbow_'+lab]=core.q((1,0,0),sign*9*sweep)
    qs['wing_wrist_'+lab]=core.q((0,0,1),sign*20*sweep)
    qs['hip_'+lab]=core.q((1,0,0),-24*deploy)
    qs['knee_'+lab]=core.q((1,0,0),32*deploy)
    qs['hock_'+lab]=core.q((1,0,0),-36*deploy)
   qs['tail']=core.q((1,0,0),-7*deploy+4*lift)
   qs['chest']=core.q((1,0,0),-6*deploy)
  elif clip=='Peck':
   qs['neck']=core.q((1,0,0),5*core.mathrig.pulse(t));qs['head']=core.q((1,0,0),8*core.mathrig.pulse(t))
  return tr,qs
def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-hummingbird-family-profile-v1' or species!=p['runtime_species'] or p.get('folded_scale_policy')!='uniform_source_mask_reversible' or p['visual_approval'] is not False or p['production_activation'] is not False:raise ValueError('profile invalid')
 v=shared.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Hummingbird(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,'Idle':(1.8,True),'Walk':(.85,True),'Run':(.7,True),'Peck':(.65,False),'Fly_Takeoff':(.8,False),'Fly_Flap':(.5,True),'Fly_Glide':(1.2,True),'Fly_Land':(.8,False),'Flee_Start':(.8,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={'schema':'sea-ledger-hummingbird-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'source_wing_calibration':b.source_calibration,'source_anatomy':'Visible exact green/red/white source and measured slender bill; representative creative miniature scale. Concealed underside, sockets and folded contact inferred. Display-visible slowed wing stroke, not biologically measured frequency; Walk/Run are compatibility perch steps, Fly_Glide is extended-wing inspection pose, no behavioral approval.','visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
