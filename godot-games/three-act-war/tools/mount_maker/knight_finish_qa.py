"""Exact knight rig/hoof preservation + native pose-based support and shape QA."""
from pathlib import Path
import json,tempfile,subprocess,sys,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from mount_maker import read_glb,access,sha_git
from cavalry_finish import mesh
from foreleg_refine import tracks_for,frame_world,deform
ROOT=Path(__file__).resolve().parent;old=ROOT/'previous/knight_mount.glb';new=ROOT/'output/knight_mount.glb';j0,b0=read_glb(old.read_bytes());j,b=read_glb(new.read_bytes());assert j['skins']==j0['skins'] and j['materials']==j0['materials'] and b[:len(b0)]==b0
marker=next(i for i,n in enumerate(j['nodes'])if n['name']=='saddle');assert all(n==j0['nodes'][i]for i,n in enumerate(j['nodes'])if i!=marker)
changed=0
for a0,a1 in zip(j0['animations'],j['animations']):
 assert a0['name']==a1['name'] and a0['channels']==a1['channels'];t0=tracks_for(j0,b0,a0);t1=tracks_for(j,b,a1)
 for k,v in t0.items():
  if k==(marker,'translation'):
   assert not np.array_equal(v,t1[k]);changed+=1
  else:assert np.array_equal(v,t1[k])
assert changed==20
for name in ['body','ears','mouth']:
 A,F=mesh(j,b,name);B,G=mesh(j0,b0,name);assert np.array_equal(F,G)
 for k in A:assert np.array_equal(A[k],B[k])
# Rib cage triangles exactly retained; source all 20 motion tracks preserved.
A,F=mesh(j,b,'open_ribs_and_bone_limbs');B,G=mesh(j0,b0,'open_ribs_and_bone_limbs')
for k in A:assert np.array_equal(A[k][F[:1944]],B[k][G[:1944]])
rows={}
for m in j['meshes']:
 x,f=mesh(j,b,m['name']);p=x['POSITION'][f];areas=np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1);norm=np.linalg.norm(x['NORMAL'][np.unique(f)],axis=1);assert areas.min()>1e-9 and norm.min()>.98 and norm.max()<1.02
 rows[m['name']]={'triangles':len(f),'minimum_area2':float(areas.min()),'normal_min':float(norm.min()),'normal_max':float(norm.max())}
ids=j['skins'][0]['joints'];ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);out={}
for motion in ['idle','walk','run']:
 an=next(x for x in j['animations']if x['name']==motion);tr=tracks_for(j,b,an);keys=access(j,b,an['samplers'][0]['input']).ravel();times=np.sort(np.r_[keys,(keys[1:]+keys[:-1])/2]);tr={k:Slerp(keys,Rotation.from_quat(v))(times).as_quat() if k[1]=='rotation' else np.stack([np.interp(times,keys,v[:,i])for i in range(v.shape[1])],axis=1) for k,v in tr.items()};G=frame_world(j,tr,len(times));rr={}
 for tag,jj,bb in [('before',j0,b0),('after',j,b)]:
  mins=[];foot=None
  for m in jj['meshes']:
   A,F=mesh(jj,bb,m['name']);I=np.unique(F);D=deform(A['POSITION'][I],A['JOINTS_0'][I],A['WEIGHTS_0'][I],G,ib,ids);mn=D[:,:,1].min(1);mins.append(mn)
   if m['name']=='body':foot=mn
  rr[tag]={'global':np.min(np.stack(mins),axis=0),'hoof':foot}
 u=rr['before']['global'];v=rr['after']['global'];f0=rr['before']['hoof'];f1=rr['after']['hoof'];assert np.array_equal(f0,f1)
 out[motion]={'samples':len(times),'hoof_min_delta_m':float(abs(f0-f1).max()),'global_min_delta_m':float(abs(u-v).max()),'new_penetration_over_10mm_deeper':int(((v<u-.010)&(v<0)).sum()),'new_hover_over20mm':int(((u<=.015)&(v>.020)).sum()),'old_global_min_m':float(u.min()),'new_global_min_m':float(v.min())}
with tempfile.TemporaryDirectory(dir=ROOT) as d:
 d=Path(d);q=d/'mount.glb';r=d/'report.json';subprocess.run([sys.executable,str(ROOT/'knight_finish.py'),'--input',str(old),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL);assert q.read_bytes()==new.read_bytes() and r.read_bytes()==(ROOT/'output/knight_finish.json').read_bytes()
r={'old_git':sha_git(old.read_bytes()),'new_git':sha_git(new.read_bytes()),'exact_source_rig_20_clips_760_rotations':True,'actual_saddle_marker_retargeted_translation_tracks':20,'exact_body_hoof_ears_mouth_and_ribs':True,'deterministic_rerun':True,'mesh_rows':rows,'support_539':out};(ROOT/'output/knight_finish_qa.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r))
