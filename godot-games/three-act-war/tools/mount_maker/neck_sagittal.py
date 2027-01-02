"""V7 cavalry sagittal neck profile: station-wise source-guided asymmetrical warp.
No transverse width, source rig, anim, skin, indices, UV or knight changes.
Source landmarks are hand annotated on the exact approved side drawing.
"""
from pathlib import Path
import argparse,hashlib,json,numpy as np
from PIL import Image,ImageDraw
from mount_maker import Writer,read_glb,access,sha_git,get_global
ROOT=Path(__file__).resolve().parent
def smooth(v):
 v=np.clip(v,0,1);return v*v*(3-2*v)
def profile(P,F,a,c):
 axis=(c-a)/np.linalg.norm(c-a);side=np.array([0,-axis[2],axis[1]]);T=P[F];rows={}
 for t in [.2,.4,.6,.8]:
  o=a+(c-a)*t;d=(T-o)@axis;Q=[]
  for k in range(3):
   A,B=T[:,k],T[:,(k+1)%3];u,v=d[:,k],d[:,(k+1)%3];m=(u*v<=0)&(abs(u-v)>1e-8);q=A[m]+(B[m]-A[m])*(u[m]/(u[m]-v[m]))[:,None];Q.extend(q[(np.linalg.norm(q-o,axis=1)<.65)&(q[:,2]<1.25)])
  q=np.array(Q);r=(q-o)@side;rows[str(t)]={'crest_m':float(r.min()),'throat_m':float(r.max()),'sagittal_depth_m':float(np.ptp(r)),'transverse_m':float(np.ptp(q[:,0]))}
 return rows
def source_profile(px):
 A=np.array(Image.open(ROOT/'input/cavalry_horse.png').convert('RGB')).astype(float);a=np.array([933,330]);c=np.array([1015,235]);axis=(c-a)/np.linalg.norm(c-a);side=np.array([-axis[1],axis[0]]);rows={}
 # Anatomical body edge underneath overlapping hair manually annotated conservatively,
 # separate from exterior foreground. Throat side is direct background segmentation.
 crest=[-75,-77,-68,-67]
 for i,t in enumerate([.2,.4,.6,.8]):
  o=a+(c-a)*t;q=np.round(o+np.arange(-200,201)[:,None]*side).astype(int);rgb=A[q[:,1],q[:,0]];bg=A[q[:,1],310];m=np.linalg.norm(rgb-bg,axis=1)>20;idx=np.where(m)[0]-200
  rows[str(t)]={'center_px':o.tolist(),'normal_px':side.tolist(),'mane_outer_px':int(idx.min()),'body_crest_manual_px':crest[i],'throat_px':int(idx.max()),'body_depth_m':float((idx.max()-crest[i])/px),'outer_depth_m':float(np.ptp(idx)/px)}
 return {'landmarks_px':{'shoulder':[884,460],'withers':[779,324],'poll':[1080,145],'neck_base_center':a.tolist(),'neck_upper_center':c.tolist()},'scale_px_per_m':px,'sections':rows}
def make(inp,out,report):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);g=get_global(j);nm={n['name']:i for i,n in enumerate(j['nodes'])};q=j['meshes'][0]['primitives'][0];P=access(j,b,q['attributes']['POSITION']);F=access(j,b,q['indices']).reshape(-1,3);a=g[nm['neck1']];c=g[nm['neck2']];axis=(c-a)/np.linalg.norm(c-a);side=np.array([0,-axis[2],axis[1]]);length=np.linalg.norm(c-a)
 old=profile(P,F,a,c);px=387/(g[nm['shl_l']][2]-g[nm['hip_l']][2]);src=source_profile(px)
 ts=[-.85,-.35,0,.2,.4,.6,.8,1.,1.35];neg=[0,.10,.17,0,0,0,0,.12,0];pos=[0,.30,.90,0,0,0,0,.7,0]
 for i,t in enumerate([.2,.4,.6,.8],3):
  o=old[str(t)];s=src['sections'][str(t)];neg[i]=float(np.clip((-s['body_crest_manual_px']/px)/abs(o['crest_m'])-1,.15,.60));pos[i]=float(np.clip((s['throat_px']/px)/o['throat_m']-1,.65,1.65))
 from scipy.interpolate import PchipInterpolator
 nfun=PchipInterpolator(ts,neg,extrapolate=False);pfun=PchipInterpolator(ts,pos,extrapolate=False)
 def warp(points,tack=False):
  p=np.asarray(points,float);x,y,z=p.T;d=p-a;t=d@axis/length;r=d@side;T=np.clip(t,ts[0],ts[-1]);k=np.where(r<0,nfun(T),pfun(T))
  center=a+t[:,None]*(c-a); rlo=np.maximum((2.18-center[:,1])/side[1],(.22-center[:,2])/side[2]); rhi=np.minimum((1.48-center[:,1])/side[1],(1.34-center[:,2])/side[2]); cap=.88*np.maximum(np.where(r<0,r-rlo,rhi-r),0)
  # Offset the mane/tack with the adjacent body, not by scaling their own depth.
  clamp=np.interp(T,[0,.2,.4,.6,.8,1],[.22,.20,.19,.17,.15,.14]);clamp=np.where(r<0,clamp,.115)
  v=np.sign(r)*np.minimum(abs(r),clamp) if tack else r
  wanted=abs(v*k); movement=np.where(cap>1e-10,cap*(-np.expm1(-wanted/np.maximum(cap,1e-10))),0); return p+(np.sign(r)*movement)[:,None]*side
 changes={};new=None
 for m0,m in zip(j['meshes'],w.j['meshes']):
  q=m0['primitives'][0];A=m['primitives'][0]['attributes'];X=access(j,b,q['attributes']['POSITION']);N=access(j,b,q['attributes']['NORMAL'])
  if m['name'] not in ['body','source_tack']:continue
  fn=lambda p:warp(p,m['name']=='source_tack');Y=fn(X);D=np.linalg.norm(Y-X,axis=1);I=np.where(D>1e-8)[0];Y[D<=1e-8]=X[D<=1e-8];NN=N.copy()
  J=np.stack([(fn(X[I]+v)-fn(X[I]-v))/(2e-4)for v in np.eye(3)*1e-4],axis=2);det=np.linalg.det(J)
  n=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N[I]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10);NN[I]=n
  assert det.min()>.1,det.min()
  A['POSITION']=w.arr(Y,'VEC3',limits=True);A['NORMAL']=w.arr(NN,'VEC3');changes[m['name']]={'moved':len(I),'max_m':float(D.max()),'min_jacobian':float(det.min())}
  if m['name']=='body':new=Y
 w.save(out);r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'source_profile':src,'old_body_profile':old,'new_body_profile':profile(new,F,a,c),'station_crest_stretch':neg,'station_throat_stretch':pos,'mesh_changes':changes,'note':'Shoulder/poll/withers are approximate hand annotations. Source pose and 3D rig differ; profile normalized by front/hind shoulder distance; body crest underneath mane is estimated, outer mane and throat measured from foreground. X untouched.'};report.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/neck_sagittal.json');a=p.parse_args();make(a.input,a.output,a.report)
