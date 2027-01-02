"""Localized cavalry neck cross-sectional retarget against exact approved art.
Keeps all V5 animation/skin/node/UV/index data, poll/head and lower body unchanged.
"""
from pathlib import Path
import argparse,json,hashlib,math,io,numpy as np
from PIL import Image
from mount_maker import Writer,read_glb,access,sha_git,get_global,exact
ROOT=Path(__file__).resolve().parent
def smooth(x):
 x=np.clip(x,0,1);return x*x*(3-2*x)
def cross_points(P,F,y,zlo=.48,zhi=1.12):
 T=P[F];sel=(T[:,:,1].min(1)<=y)&(T[:,:,1].max(1)>=y);T=T[sel];out=[]
 for k in range(3):
  A=T[:,k];B=T[:,(k+1)%3];dy=B[:,1]-A[:,1];ok=(abs(dy)>1e-9)&((y-A[:,1])*(y-B[:,1])<=0);a=A[ok];b=B[ok];t=(y-a[:,1])/(b[:,1]-a[:,1]);q=a+(b-a)*t[:,None];out.extend(q[(q[:,2]>zlo)&(q[:,2]<zhi)])
 return np.array(out)
def sections(P,F):
 r={}
 for y in [1.70,1.80,1.90,2.,2.08,2.15]:
  q=cross_points(P,F,y);r[str(y)]={'front_width_m':float(np.ptp(q[:,0])),'side_depth_m':float(np.ptp(q[:,2])),'vertices_at_cut':len(q)}
 return r
def perpendicular(P,F,a,c):
 axis=(c-a)/np.linalg.norm(c-a);side=np.array([0,-axis[2],axis[1]]);side/=np.linalg.norm(side);out={}
 T=P[F]
 for t in [.2,.5,.8]:
  o=a*(1-t)+c*t;d=(T-o)@axis;Q=[]
  for k in range(3):
   A,B=T[:,k],T[:,(k+1)%3];u,v=d[:,k],d[:,(k+1)%3];m=(u*v<=0)&(abs(u-v)>1e-8)
   q=A[m]+(B[m]-A[m])*(u[m]/(u[m]-v[m]))[:,None];Q.extend(q[(np.linalg.norm(q-o,axis=1)<.65)&(q[:,2]<1.25)])
  q=np.array(Q);out[str(t)]={'front_width_m':float(np.ptp(q[:,0])),'sagittal_depth_m':float(np.ptp(q@side))}
 return out
def source_profile(src,px):
 A=np.array(src.convert('RGB')).astype(float)
 rows={}
 for y in [260,290,320,350]:
  a=A[y-2:y+3,20:292];bg=np.median(a[:,:7],axis=(0,1));m=np.where((np.linalg.norm(a-bg,axis=2)>20).sum(0)>=3)[0]+20
  rows[str(y)]={'foreground_width_px':int(len(m)),'bbox_width_px':int(m.max()-m.min()+1),'foreground_width_m_at_torso_scale':float(len(m)/px)}
 # source side neck cut along direction perpendicular to source shoulder/poll line
 n=np.array([254,171],float);n/=np.linalg.norm(n);side={}
 for x,y in [(933,330),(978,277),(1015,235)]:
  t=np.arange(-200,201);q=np.round(np.array([x,y])+t[:,None]*n).astype(int);rgb=A[q[:,1],q[:,0]];bg=A[q[:,1],310];m=np.linalg.norm(rgb-bg,axis=1)>20
  side[f'{x},{y}']={'foreground_width_px':int(m.sum()),'foreground_width_m_at_torso_scale':float(m.sum()/px)}
 return {'front_rows':rows,'side_perpendicular_cuts':side,'torso_scale_px_per_m':px}
def make(input_path,output_path,report_path):
 raw=input_path.read_bytes();j,b=read_glb(raw);w=Writer(raw);j1=w.j;g=get_global(j);nm={n['name']:i for i,n in enumerate(j['nodes'])};P=access(j,b,j['meshes'][0]['primitives'][0]['attributes']['POSITION']);F=access(j,b,j['meshes'][0]['primitives'][0]['indices']).reshape(-1,3)
 old=sections(P,F);px=387/(g[nm['shl_l']][2]-g[nm['hip_l']][2]);source=source_profile(Image.open(io.BytesIO(exact(ROOT/'input/cavalry_horse.png'))),px)
 mid=old['2.0'];target=source['front_rows']['290']['foreground_width_m_at_torso_scale'];target_side=source['side_perpendicular_cuts']['978,277']['foreground_width_m_at_torso_scale']
 lateral=float(np.clip(target/mid['front_width_m']-1,.20,.70));depth=float(np.clip(target_side/mid['side_depth_m']-1,.15,.31))
 def warp(points,tack=False):
  p=np.asarray(points,float);x,y,z=p.T
  # Neck1/neck2 centerline stays fixed. Muscle bulk peaks at mid-neck, blends
  # into lower chest and tapers before poll/jaw. Head, ears, hooves unchanged.
  c=np.interp(y,[1.52,1.79,2.09,2.23],[.567,.799,.963,1.153])
  bell=np.exp(-((y-1.99)/.15)**2)
  mask=bell*smooth((y-1.48)/.22)*smooth((2.18-y)/.19)*smooth((z-.43)/.19)*smooth((1.22-z)/.16)
  if tack:
   # Add the underlying skin's displacement, not proportionally enlarge the
   # hair curtain or tack itself. Keep the original offset from the neck.
   half=np.interp(y,[1.70,1.80,1.90,2.,2.08,2.15],[old[str(k)]['front_width_m']/2 for k in [1.7,1.8,1.9,2.,2.08,2.15]])
   xx=x+np.sign(x)*lateral*mask*np.minimum(abs(x),half)
   zz=z+np.sign(z-c)*depth*mask*np.minimum(abs(z-c),.18)
   return np.c_[xx,y,zz]
  return np.c_[x*(1+lateral*mask),y,c+(z-c)*(1+depth*mask)]
 reports={};newP=None
 for m0,m in zip(j['meshes'],j1['meshes']):
  q0=m0['primitives'][0];q=m['primitives'][0];a=q['attributes'];P0=access(j,b,q0['attributes']['POSITION']);N=access(j,b,q0['attributes']['NORMAL']);fn=lambda p:warp(p,m['name']=='source_tack');Q=fn(P0);D=np.linalg.norm(Q-P0,axis=1);I=np.where(D>1e-8)[0]
  if m['name'] not in ['body','source_tack']:
   assert D.max()<1e-7 or m['name'] in ['ears','mouth'];continue
  # source head (above cutoff) and lower foreleg remain exact. Reins and mane
  # use the same deformation field, not an unrelated clothing offset.
  Q[D<=1e-8]=P0[D<=1e-8];N1=N.copy()
  if len(I):
   J=np.stack([(fn(P0[I]+v)-fn(P0[I]-v))/(2e-4) for v in np.eye(3)*1e-4],axis=2)
   det=np.linalg.det(J);assert np.min(det)>.20
   n=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N[I]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10);N1[I]=n
   a['POSITION']=w.arr(Q,'VEC3',limits=True);a['NORMAL']=w.arr(N1,'VEC3')
  else:det=np.array([1.])
  reports[m['name']]={'moved_vertices':len(I),'max_move_m':float(D.max()),'jacobian_min':float(det.min()),'unchanged_head_vertices':int(np.sum((P0[:,1]>=2.18)&(D<=1e-8))),'unchanged_lower_body_vertices':int(np.sum((P0[:,1]<1.48)&(D<=1e-8)))}
  if m['name']=='body':newP=Q
 w.save(output_path);r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(output_path.read_bytes()),'output_sha256':hashlib.sha256(output_path.read_bytes()).hexdigest(),'source_profile':source,'lateral_strength':lateral,'sagittal_depth_strength':depth,'old_sections':old,'new_sections':sections(newP,F),'old_perpendicular_sections':perpendicular(P,F,g[nm['neck1']],g[nm['neck2']]),'new_perpendicular_sections':perpendicular(newP,F,g[nm['neck1']],g[nm['neck2']]),'mesh_changes':reports,'note':'Source cross-sections are pixel-mask measured, not universal detector. Body side depth horizontal slice vs source perpendicular cut only approximate; thickness strength bounded.'};report_path.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({k:v for k,v in r.items() if k!='source_profile'}))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/neck_refine.json');a=p.parse_args();make(a.input,a.output,a.report)
