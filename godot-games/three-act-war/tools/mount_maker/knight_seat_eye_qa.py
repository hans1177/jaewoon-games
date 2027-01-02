"""Strict final seat/eye geometry, actual 539 support and deterministic V11 proof."""
from pathlib import Path
import json,tempfile,subprocess,sys,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from mount_maker import read_glb,access,sha_git,exact
from cavalry_finish import mesh
from foreleg_refine import tracks_for,frame_world,deform
ROOT=Path(__file__).resolve().parent;old=ROOT/'previous/knight_mount.glb';new=ROOT/'output/knight_mount.glb';j0,b0=read_glb(old.read_bytes());j,b=read_glb(new.read_bytes());assert j['nodes']==j0['nodes'] and j['skins']==j0['skins'] and j['animations']==j0['animations'] and j['materials']==j0['materials']
oldatlas=j0['bufferViews'][j0['images'][0]['bufferView']];ao=oldatlas['byteOffset'];ae=ao+oldatlas['byteLength'];assert b[:ao]==b0[:ao] and b[ae:len(b0)]==b0[ae:]
assert sha_git((ROOT/'output/cavalry_mount.glb').read_bytes())=='90cba695e488189bb342a8d9aaaf1d7fad91f208'
for name in ['body','ears','mouth']:
 A,F=mesh(j,b,name);B,G=mesh(j0,b0,name);assert np.array_equal(F,G)
 for k in B:assert np.array_equal(A[k],B[k])
A,F=mesh(j,b,'open_ribs_and_bone_limbs');B,G=mesh(j0,b0,'open_ribs_and_bone_limbs')
for k in B:assert np.array_equal(A[k][F[:1944]],B[k][G[:1944]])
C,H=mesh(j,b,'source_tack');D,I=mesh(j0,b0,'source_tack')
for k in D:assert np.array_equal(C[k][H[:316]],D[k][I[:316]])
proof=json.load(open(ROOT/'output/knight_seat_eye.json'));lo,hi=proof['seat_face_range'];S=H[lo:hi];edges={}
for f in S:
 for i,k in zip(f,np.roll(f,-1)):
  e=tuple(sorted([int(i),int(k)]));edges[e]=edges.get(e,0)+1
assert len(S)==392 and all(v==2 for v in edges.values());T=C['POSITION'][S]
def ray_top(T,x,z):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B[:,[0,2]]-A[:,[0,2]];v=C[:,[0,2]]-A[:,[0,2]];d=np.array([x,z])-A[:,[0,2]];det=u[:,0]*v[:,1]-u[:,1]*v[:,0];ok=abs(det)>1e-10
 q=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],det,out=np.zeros_like(det),where=ok);r=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],det,out=np.zeros_like(det),where=ok);m=ok&(q>=-1e-6)&(r>=-1e-6)&(q+r<=1.000001)
 return None if not m.any() else float(np.max(A[m,1]+q[m]*(B[m,1]-A[m,1])+r[m]*(C[m,1]-A[m,1])))
samples=[ray_top(T,x,z)for x in np.linspace(-.15,.15,9)for z in np.linspace(-.34,.38,9)];assert all(s is not None for s in samples);marker=next(n for n in j['nodes']if n['name']=='saddle');mid=ray_top(T,marker['translation'][0],marker['translation'][2]);assert .025<marker['translation'][1]-mid<.075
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
 out[motion]={'samples':len(times),'hoof_min_delta_m':float(abs(f0-f1).max()),'global_min_delta_m':float(abs(u-v).max()),'new_penetration_over_10mm_deeper':int(((v<u-.010)&(v<0)).sum()),'new_hover_over20mm':int(((u<=.015)&(v>.020)).sum())}
with tempfile.TemporaryDirectory(dir=ROOT) as d:
 d=Path(d);q=d/'mount.glb';r=d/'report.json';subprocess.run([sys.executable,str(ROOT/'knight_seat_eye.py'),'--input',str(old),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL);assert q.read_bytes()==new.read_bytes() and r.read_bytes()==(ROOT/'output/knight_seat_eye.json').read_bytes()
r={'old_git':sha_git(old.read_bytes()),'new_git':sha_git(new.read_bytes()),'exact_passed_cavalry':'90cba695e488189bb342a8d9aaaf1d7fad91f208','exact_all_source_rig_20_clips_760_rotations_and_saddle_marker':True,'exact_body_hoof_ears_mouth_and_ribs_non_eye':True,'deterministic_rerun':True,'mesh_rows':rows,'support_539':out,'actual_seat_shell_faces':len(S),'actual_manifold_edges':len(edges),'actual_boundary_edges':sum(v!=2 for v in edges.values()),'seat_surface_vertical_ray_coverage':len(samples),'actual_marker_rest_gap_m':float(marker['translation'][1]-mid),'actual_center_y_m':mid,'actual_concavity_range_m':[float(max(samples)-mid),float(min(samples)-mid)]};(ROOT/'output/knight_seat_eye_qa.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r))
