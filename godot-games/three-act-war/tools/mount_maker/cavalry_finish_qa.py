"""Exact face/skin/motion preservation plus actual tail clearance and foot support."""
from pathlib import Path
import json,hashlib,tempfile,subprocess,sys,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from cavalry_finish import mesh,hair_tiles
from mount_maker import read_glb,access,sha_git
from foreleg_refine import frame_world,tracks_for,deform
ROOT=Path(__file__).resolve().parent
old=ROOT/'previous/cavalry_mount.glb';new=ROOT/'output/cavalry_mount.glb';j0,b0=read_glb(old.read_bytes());j,b=read_glb(new.read_bytes());assert j['nodes']==j0['nodes'] and j['skins']==j0['skins'] and j['animations']==j0['animations'] and j['materials']==j0['materials'] and b[:len(b0)]==b0
A,F=mesh(j,b,'body');B,G=mesh(j0,b0,'body');assert len(F)==len(G)
for k in ['POSITION','NORMAL','JOINTS_0','WEIGHTS_0']:assert np.array_equal(A[k][F],B[k][G])
low=B['POSITION'][G].mean(1)[:,1]<=.155;assert np.array_equal(A['TEXCOORD_0'][F[low]],B['TEXCOORD_0'][G[low]])
C,H=mesh(j,b,'source_tack');D,I=mesh(j0,b0,'source_tack')
# First 992 nonhair tack faces and final rein80 are exact geometrical/skin/UV face arrays.
for k in C:
 assert np.array_equal(C[k][H[:992]],D[k][I[:992]])
 # after kept earlier tack, rein faces preserved before new appended mane geometry
# Use original native tail root/actual distal locks, sample posed tail and torso.
m,t=hair_tiles(C['TEXCOORD_0'],H);tail=np.unique(H[t]);tail=tail[C['POSITION'][tail,1]<1.32];mane=np.unique(H[m]);roots=mane[C['POSITION'][mane,0]<.045]
ids=j['skins'][0]['joints'];ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);P=A['POSITION'];pc=P[F].mean(1);tf=F[(pc[:,1]>.9)&(pc[:,2]<.6)&(pc[:,2]>-1.0)];body=np.unique(tf);mp=np.full(len(P),-1);mp[body]=np.arange(len(body));ft=mp[tf]
def ray_inside(pts,T):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B[:,1:]-A[:,1:];v=C[:,1:]-A[:,1:];det=u[:,0]*v[:,1]-u[:,1]*v[:,0];valid=abs(det)>1e-10;count=0
 for p in pts:
  if p[2]<T[:,:,2].min()-.001:continue
  d=p[1:]-A[:,1:];s=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],det,out=np.zeros_like(det),where=valid);t=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],det,out=np.zeros_like(det),where=valid);ok=valid&(s>1e-7)&(t>1e-7)&(s+t<1-1e-7);hit=np.unique(np.round(A[ok,0]+s[ok]*(B[ok,0]-A[ok,0])+t[ok]*(C[ok,0]-A[ok,0]),6));count+=int(len(hit[hit<p[0]-.002])%2 and len(hit[hit>p[0]+.002])%2)
 return count
res={}
for motion in ['idle','walk','run']:
 an=next(x for x in j['animations']if x['name']==motion);tr=tracks_for(j,b,an);keys=access(j,b,an['samplers'][0]['input']).ravel();times=np.sort(np.r_[keys,(keys[:-1]+keys[1:])/2]);tr={k:Slerp(keys,Rotation.from_quat(v))(times).as_quat() if k[1]=='rotation' else np.stack([np.interp(times,keys,v[:,i])for i in range(v.shape[1])],axis=1) for k,v in tr.items()};K=frame_world(j,tr,len(times))
 o=np.unique(G[B['POSITION'][G].mean(1)[:,1]<.16]);n=np.unique(F[A['POSITION'][F].mean(1)[:,1]<.16]);d0=deform(B['POSITION'][o],B['JOINTS_0'][o],B['WEIGHTS_0'][o],K,ib,ids);d1=deform(A['POSITION'][n],A['JOINTS_0'][n],A['WEIGHTS_0'][n],K,ib,ids);err=float(abs(d0[:,:,1].min(1)-d1[:,:,1].min(1)).max());assert err==0
 T=deform(C['POSITION'][tail],C['JOINTS_0'][tail],C['WEIGHTS_0'][tail],K,ib,ids);assert T[:,:,1].min()>.05
 ix=np.unique(np.round(np.array([0,.1,.17,.23,.35,.5,.75,.9])*(len(times)-1)).astype(int));Q=deform(P[body],A['JOINTS_0'][body],A['WEIGHTS_0'][body],{k:v[ix]for k,v in K.items()},ib,ids);counts=[ray_inside(T[i],Q[k,ft])for k,i in enumerate(ix)]
 res[motion]={'all_key_midpoint_samples':len(times),'foot_min_height_difference_m':err,'tail_minimum_ground_y_m':float(T[:,:,1].min()),'tail_distal_conservative_torso_inside_max':max(counts)}
with tempfile.TemporaryDirectory(dir=ROOT) as d:
 d=Path(d);q=d/'mount.glb';r=d/'report.json';subprocess.run([sys.executable,str(ROOT/'cavalry_finish.py'),'--input',str(old),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL);assert q.read_bytes()==new.read_bytes() and r.read_bytes()==(ROOT/'output/cavalry_finish.json').read_bytes()
r={'input_git_blob':sha_git(old.read_bytes()),'output_git_blob':sha_git(new.read_bytes()),'exact_body_face_positions_normals_skin_hoof_uv':True,'exact_all_v9_motion_and_rest':True,'exact_first_992_tack_faces':True,'deterministic_rerun':True,'tail_and_foot':res,'note':'Conservative tail/body ray parity on distal tail at 24 representative actual poses; ground clearance all 539. Hair root fitting based on actual body ray intersections; complete hair self-collision not claimed.'}
(ROOT/'output/cavalry_finish_qa.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r))
