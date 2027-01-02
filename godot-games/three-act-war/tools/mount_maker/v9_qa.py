"""Strict V8/V9 scope, actual hindleg angle/skin strain and deterministic replay."""
from pathlib import Path
import argparse,hashlib,json,tempfile,subprocess,sys,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from mount_maker import read_glb,access,sha_git
from foreleg_refine import frame_world,tracks_for,deform
ROOT=Path(__file__).resolve().parent
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path,default=ROOT/'previous/cavalry_mount.glb');a=p.parse_args();old=a.baseline;new=ROOT/'output/cavalry_mount.glb';j0,b0=read_glb(old.read_bytes());j,b=read_glb(new.read_bytes());src,bs=read_glb((ROOT/'input/horse.glb').read_bytes())
assert j['nodes']==j0['nodes'] and j['meshes']==j0['meshes'] and j['skins']==j0['skins'] and j['images']==j0['images'] and j['materials']==j0['materials'] and b[:len(b0)]==b0
assert sha_git((ROOT/'output/knight_mount.glb').read_bytes())=='7ca1f79076a603dbabd21afb343c1ec54b06cc19';nm={n['name']:i for i,n in enumerate(j['nodes'])};ids=j['skins'][0]['joints'];q=j['meshes'][0]['primitives'][0];P=access(j,b,q['attributes']['POSITION']);J=access(j,b,q['attributes']['JOINTS_0']);W=access(j,b,q['attributes']['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
changed=[];exact=0;orig_rot_exact=0;source_changed=[]
for a0,a1,aso in zip(j0['animations'],j['animations'],src['animations']):
 assert a0['name']==a1['name']==aso['name'];t0=tracks_for(j0,b0,a0);t1=tracks_for(j,b,a1);ts=tracks_for(src,bs,aso);ns={n['name']:i for i,n in enumerate(src['nodes'])}
 for k,v in t0.items():
  assert k in t1
  name=j['nodes'][k[0]]['name'];label=a0['name']+'/'+name+'/'+k[1]
  if not np.array_equal(v,t1[k]):assert k[1]=='rotation' and a0['name'] in ['walk','run'] and name.startswith(('hip_','knee_','hock_','hpaw_'));changed.append(label)
  else:exact+=1
  if k[1]=='rotation' and name in ns and (ns[name],k[1]) in ts:
   if np.array_equal(ts[(ns[name],k[1])],t1[k]):orig_rot_exact+=1
   else:source_changed.append(label)
assert len(changed)==16 and len(source_changed)==32,(len(changed),len(source_changed))
# Actual hind thigh/hock/pastern surface area deformation relative to rest;
# support pose sample matches native preview .35 walk, use 8 fractions as QA.
sides={};cent=P[F].mean(1)
for s,sign in [('l',1),('r',-1)]:
 f=F[(cent[:,0]*sign>0)&(cent[:,2]<-.45)&(cent[:,1]<1.30)];I=np.unique(f);rev=np.full(len(P),-1);rev[I]=np.arange(len(I));ff=rev[f];area0=np.linalg.norm(np.cross(P[f[:,1]]-P[f[:,0]],P[f[:,2]]-P[f[:,0]]),axis=1);rows={}
 for motion in ['idle','walk','run']:
  per={}
  for version,js,bs in [('v8',j0,b0),('v9',j,b)]:
   an=next(x for x in js['animations']if x['name']==motion);tr=tracks_for(js,bs,an);keys=access(js,bs,an['samplers'][0]['input']).ravel();times=keys[-1]*np.array([0,.125,.25,.35,.5,.625,.75,.875,1.]);tr={k:Slerp(keys,Rotation.from_quat(v))(times).as_quat() if k[1]=='rotation' else np.stack([np.interp(times,keys,v[:,i])for i in range(v.shape[1])],axis=1) for k,v in tr.items()};G=frame_world(js,tr,len(times));D=deform(P[I],J[I],W[I],G,ib,ids);Ar=np.linalg.norm(np.cross(D[:,ff[:,1]]-D[:,ff[:,0]],D[:,ff[:,2]]-D[:,ff[:,0]]),axis=2)/np.maximum(area0,1e-12);seq=[nm[f'{x}_{s}']for x in ['hip','knee','hock','hpaw','htoe']];X=np.stack([G[i][:,:3,3]for i in seq],axis=1);V=np.diff(X,axis=1);ang=np.degrees(np.arctan2(V[:,:,2],-V[:,:,1]));turn=(np.diff(ang,axis=1)+180)%360-180
   per[version]={'pose_samples':[{'fraction':float(t/keys[-1]),'sagittal_segment_angles_deg':ang[k].tolist(),'sagittal_joint_turn_deg':turn[k].tolist(),'skin_area_ratio_p05':float(np.percentile(Ar[k],5)),'skin_faces_under_half_area':int((Ar[k]<.5).sum()),'skin_faces_over_double_area':int((Ar[k]>2).sum())}for k,t in enumerate(times)],'area_ratio_p05':float(np.percentile(Ar,5)),'under_half_area_count':int((Ar<.5).sum()),'over_double_area_count':int((Ar>2).sum())}
  rows[motion]=per
 sides[s]=rows
with tempfile.TemporaryDirectory(dir=ROOT) as d:
 d=Path(d);q=d/'v9.glb';r=d/'report.json';subprocess.run([sys.executable,str(ROOT/'hindleg_refine.py'),'--input',str(old),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL,env={**__import__('os').environ,'OPENBLAS_NUM_THREADS':'1'});assert q.read_bytes()==new.read_bytes() and r.read_bytes()==(ROOT/'output/hindleg_refine.json').read_bytes()
r={'v8_git':sha_git(old.read_bytes()),'v9_git':sha_git(new.read_bytes()),'knight_git':'7ca1f79076a603dbabd21afb343c1ec54b06cc19','exact_geometry_skin_rest_uv_indices_material_texture_pelvis_saddle':True,'changed_v9_rotation_tracks':changed,'exact_v8_other_tracks':exact,'all_prior_v5_foreleg_corrected_tracks_exact':True,'source_rotation_tracks_exact':orig_rot_exact,'source_rotation_tracks_changed_total':len(source_changed),'deterministic_rerun':True,'posed_skin_and_angle_samples':sides}
for filename in ['build_receipt.json','structural_validation.json','proportion_retarget.json','maker_qa.json']:
 f=ROOT/'output'/filename;x=json.loads(f.read_text());v=x['variants']['cavalry'] if 'variants' in x else x['cavalry'];v['v9_hindleg_git_blob']=r['v9_git'];v['v9_base_git_blob']=r['v8_git']
 if filename in ['build_receipt.json','structural_validation.json']:
  v['git_blob']=r['v9_git'];v['sha256']=hashlib.sha256(new.read_bytes()).hexdigest()
  if filename=='build_receipt.json':v['bytes']=new.stat().st_size
 f.write_text(json.dumps(x,indent=2,ensure_ascii=False)+'\n')
(ROOT/'output/v9_qa.json').write_text(json.dumps(r,indent=2)+'\n')
print('exact',orig_rot_exact,len(changed),'skin',json.dumps({s:{m:{v:{k:x[k] for k in ['area_ratio_p05','under_half_area_count','over_double_area_count']}for v,x in a.items()}for m,a in d.items()}for s,d in sides.items()}));print('identified walk right',sides['r']['walk']['v8']['pose_samples'][3],sides['r']['walk']['v9']['pose_samples'][3])
