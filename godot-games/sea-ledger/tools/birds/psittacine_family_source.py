#!/usr/bin/env python3
"""Source-pinned psittacine maker: paired opposing toes and upper/lower bill.
Existing silhouette loft, UV projection, wing rig and native motion format are reused.
Creative source is not a biological scan; hidden contacts remain review-only.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from birds import compact_galliform_source as core
from birds import raptor_family_source as shared
sha=shared.sha
class Psittacine(shared.Raptor):
 def __init__(self,views,profile,lod):
  super().__init__(views,profile,lod)
  # Two forward/two backward digits, distinct roots. Hidden phalanx depth inferred.
  for lab,sign in (('L',1),('R',-1)):
   foot=self.rest['foot_'+lab];span=profile['front_toe_span_px']*self.fs
   forward=abs(profile['side_forward_toe'][0]-profile['side_leg'][-1][0])*self.ss
   rear=abs(profile['side_rear_toe'][0]-profile['side_leg'][-1][0])*self.ss
   for i,(dx,dz) in enumerate(((-.40*span,.88*forward),(.20*span,forward),(-.25*span,-.78*rear),(.43*span,-rear)),1):
    root=foot+np.array([sign*dx*.19,-foot[1]*.24,dz*.16])
    end=np.array([foot[0]+sign*dx,0.,foot[2]+dz])
    self.rest[f'toe{i}_{lab}']=root;self.rest[f'toe{i}_tip_{lab}']=end
 def limbs(self):
  super().limbs()
  # Independently modeled broad lower mandible; not a second upper hook.
  self.path('source measured lower bill',[self.side_world(x[:2]) for x in self.profile['lower_bill_curve']],[x[2]*self.ss for x in self.profile['lower_bill_curve']],'beak')
 def wings(self,out):
  # Folded lateral view is pitched downward along the measured side shoulder-to-tip axis.
  # Keep source dorsal UVs and exact shoulder seating. Pitch is source-derived, not species alias.
  self.names=list(self.rest)
  for lab,sign in (('L',1),('R',-1)):
   w=self.profile['dorsal_wings'][lab];anchor=np.asarray(w['anchor']);box=w['box']
   shoulder=self.side_world(self.profile['side_wing_root'],sign*self.profile['front_wing_root_lateral_px']*self.fs)
   yy,zc,zr,xc=self.body_envelope;cy=float(np.interp(shoulder[1],yy,zc));rr=float(np.interp(shoulder[1],yy,zr));xx=float(np.interp(shoulder[1],yy,xc))
   surface=xx*math.sqrt(max(0,1-((shoulder[2]-cy)/max(rr,.001))**2));old_x=shoulder[0]
   if surface<.012:raise ValueError('measured wing root outside core envelope')
   shoulder[0]=sign*max(.012,surface-.0025)
   delta=self.side_world(self.profile['side_wing_tip'])-self.side_world(self.profile['side_wing_root'])
   pitch=math.degrees(math.atan2(delta[1],-delta[2]))
   F=core.Rotation.from_euler('x',pitch,degrees=True).as_matrix()@np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
   if abs(np.linalg.det(F)-1)>1e-6:raise ValueError('fold basis')
   span=max(abs(box[0]-anchor[0]),abs(box[2]-anchor[0]))
   span_ratio=min(1.,max(.45,np.linalg.norm(delta[1:])/max(.001,span*self.dscale)))
   chord_ratio=self.profile['folded_chord_ratio']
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
   self.plate('observed dorsal wing '+lab,box,w['center'],mapxy,None,weights)
   self.fold[lab]=tuple(core.Rotation.from_matrix(F.T).as_quat())
  tb=self.profile['dorsal_tail'];base=self.rest['tail'];tip=self.side_world(self.profile['side_tail_tip']);direction=core.unit(tip-base)
  normal=np.array([0.,-direction[2],direction[1]]);anchor=np.asarray(tb['anchor']);dy=tb['box'][3]-anchor[1]
  def tailmap(xy,h):
   return base+(tip-base)*((xy[1]-anchor[1])/dy)+np.array([(xy[0]-anchor[0])*self.dscale*.65,0.,0.])+normal*h
  self.plate('observed red tail plate',tb['box'],tb['center'],tailmap,'tail',thickness=self.profile['tail_thickness_m'])
  core.Image.fromarray(np.uint8(np.clip(self.d[0],0,255))).save(out/'dorsal_atlas.png')
  self.names=list(self.rest)
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t)
  if clip in ('Fly_Flap','Fly_Glide','Fly_Takeoff','Fly_Land','Flee_Start'):
   smooth=core.mathrig.smooth
   deploy=1. if clip in ('Fly_Flap','Fly_Glide') else (smooth(t) if clip in ('Fly_Takeoff','Flee_Start') else 1-smooth(t))
   phase=2*math.pi*t;flap=math.sin(phase)*deploy if clip!='Fly_Glide' else 0.
   for lab,sign in (('L',1),('R',-1)):
    # Parrot stroke has distinct elbow/wrist flex; no change to shared raptor.
    qs['wing_shoulder_'+lab]=core.qmul(core.q((0,0,1),sign*39*flap),core.qblend(core.mathrig.ID,self.fold[lab],deploy))
    qs['wing_elbow_'+lab]=core.q((1,0,0),sign*11*flap)
    qs['wing_wrist_'+lab]=core.q((1,0,0),sign*(8*flap+4*math.sin(phase-.55)*deploy if clip!='Fly_Glide' else 0.))
    qs['hip_'+lab]=core.q((1,0,0),-18*deploy)
   qs['tail']=core.q((1,0,0),-5*deploy+2*flap)
  return tr,qs

class Macaw(Psittacine):
 """Exact horizontal stance/long tail; existing opposite-digit rig, no parrot alias."""
 def __init__(self,v,p,lod):
  super().__init__(v,p,lod)
  # Existing dorsal scale is body length normalized with actual spread source.
  self.dscale=(p['side_tail_tip'][0]-p['side_beak_tip'][0])*self.ss/(self.d[2][3]-self.d[2][1])
 def body(self,out):
  # Pose registration: front width sampling along exact visible head/neck/chest/pelvis/leg landmarks.
  # Resampling only the in-memory derived projection; original source bytes remain stable.
  original_front=self.f;image,mask,bounds,n=original_front
  hf=mask.shape[0];hs=self.s[1].shape[0];y0=self.s[2][1];rows=np.asarray(self.profile['front_landmark_rows'],float)
  y_side=y0+np.arange(hf)*(hs-1)/max(1,hf-1)
  src_y=np.rint(np.interp(y_side,rows[:,0],rows[:,1])-bounds[1]).astype(int).clip(0,hf-1)
  self.f=(image[src_y],mask[src_y],bounds,n)
  # Remove only independently observed bill polygons from the side body silhouette.
  original_side=self.s;im,sm,bb,count=original_side;from PIL import Image,ImageDraw
  cut=Image.new('1',(sm.shape[1],sm.shape[0]),0);draw=ImageDraw.Draw(cut)
  for bill in self.profile['bill_silhouettes']:
   draw.polygon([(x-bb[0],y-bb[1]) for x,y in bill['boundary']],fill=1)
  keep=sm & ~np.asarray(cut,dtype=bool)
  limits=np.asarray(self.profile['side_face_boundary'],float)
  for row in range(sm.shape[0]):
   y=bb[1]+row
   if limits[0,0]<=y<=limits[-1,0]:
    x=int(np.interp(y,limits[:,0],limits[:,1]))-bb[0];keep[row,:max(0,x)]=False
  self.s=(im,keep,bb,count)
  try:super().body(out)
  finally:self.s=original_side;self.f=original_front
 def limbs(self):
  super().limbs()
  # Replace the two generic curved tubes with the actual distinct closed-jaw source silhouettes.
  self.parts=[x for x in self.parts if x[0] not in ('source measured decurved bill','source measured lower bill')]
  for bill in self.profile['bill_silhouettes']:
   contour=np.asarray(bill['boundary'],float);center=np.asarray(bill['center'],float)
   # Interpolate each observed polygon edge proportional to its real length.
   count=48 if not self.mobile else 24;arc=np.linalg.norm(np.roll(contour,-1,axis=0)-contour,axis=1);ends=np.r_[0,np.cumsum(arc)]
   t=np.linspace(0,ends[-1],count,endpoint=False);i=np.clip(np.searchsorted(ends,t,side='right')-1,0,len(contour)-1);w=(t-ends[i])/arc[i]
   edge=contour[i]+(np.roll(contour,-1,axis=0)[i]-contour[i])*w[:,None]
   pts=[];faces=[];rim=[];R=5 if not self.mobile else 3;depth=bill['half_width_px']*self.ss
   for sign in (1,-1):
    ci=len(pts);pts.append(self.side_world(center,sign*depth));rs=[]
    for k in range(1,R+1):
     f=k/R;ids=[]
     for xy in edge:
      ids.append(len(pts));pts.append(self.side_world(center+(xy-center)*f,sign*depth*(.04+.96*math.sqrt(max(0,1-f*f)))))
     rs.append(ids)
    for j in range(count):
     k=(j+1)%count;faces.append([ci,rs[0][j],rs[0][k]] if sign>0 else [ci,rs[0][k],rs[0][j]])
     for m in range(R-1):
      a,b,c,d=rs[m][j],rs[m][k],rs[m+1][j],rs[m+1][k]
      faces.extend([[a,c,d],[a,d,b]] if sign>0 else [[a,d,c],[a,b,d]])
    rim.append(rs[-1])
   for j in range(count):
    k=(j+1)%count;a,b=rim[0][j],rim[0][k];c,d=rim[1][j],rim[1][k];faces.extend([[a,c,d],[a,d,b]])
   pts,tri,n=core.closed_mesh(pts,faces);self.add('observed macaw '+bill['name']+' closed bill',pts,tri,n,'beak',2)

def produce(ref,profile,species,out,lod):
 d=json.loads(Path(profile).read_text());p=d['profiles'][species]
 if d['schema']!='sea-ledger-psittacine-family-profile-v1' or species!=p['runtime_species'] or p['visual_approval'] is not False or p['production_activation'] is not False:raise ValueError('profile invalid')
 v=shared.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=(Macaw if species=='macaw' else Psittacine)(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,'Idle':(2.2,True),'Walk':(1.05,True),'Run':(.69,True),'Peck':(.85,False),'Fly_Takeoff':(1.1,False),'Fly_Flap':(.58,True),'Fly_Glide':(1.8,True),'Fly_Land':(1.05,False),'Flee_Start':(.95,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={'schema':'sea-ledger-psittacine-family-candidate-v1','species':species,'source_sha256':sha(ref),'profile_sha256':sha(profile),'source_panels':p['component_bounds'],'foreground_threshold':p['threshold'],'lod':lod,**r,'digit_layout':'two-forward-two-backward per foot; hidden socket depths inferred','source_anatomy':('Exact horizontal side, upright front landmark registration, red-yellow-blue spread dorsal wings and elongated tapered red tail; independently source-shaped upper/lower closed bill, two forward/two rear toes. Hidden underside and depth inferred.' if species=='macaw' else 'Exact visible side/front/dorsal plumage and red tail, independently shaped upper hook and lower mandible. Hidden underside, wing folding, socket contact and biological scale are inferred.'),'visual_approval':False,'native_render_verified':False,'production_activation':False,'status':'REVIEW_HOLD'}
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');return receipt
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--profiles',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))
