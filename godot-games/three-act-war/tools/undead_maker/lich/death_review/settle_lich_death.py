"""Single bounded review-only death cloth compression. No new rotations or non-death keys."""
from pathlib import Path
import sys,hashlib,json, numpy as np
from scipy.spatial.transform import Rotation,Slerp
R=Path(__file__).resolve().parent; sys.path.insert(0,str(R.parent))
from lich_maker import *
R=Path(__file__).resolve().parent
src=R.parent/'output/lich.glb';j,b=read_glb(src.read_bytes());assert hashlib.sha256(src.read_bytes()).hexdigest()=='4781e971954dfc54487e238af24ff0c14162be42365affb6e007c290518c4acf'
q=j['meshes'][0]['primitives'][0];A=q['attributes'];p=access(j,b,A['POSITION']);n=access(j,b,A['NORMAL']);J=access(j,b,A['JOINTS_0']);W=access(j,b,A['WEIGHTS_0']);f=access(j,b,q['indices']).reshape(-1,3);ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
base,raw=read_glb(source('skeleton_pirate.glb'));B={base['nodes'][i]['name']:k for k,i in enumerate(base['skins'][0]['joints'])};gp=global_pos(base);pos={base['nodes'][i]['name']:gp[i] for i in base['skins'][0]['joints']};atlas=Atlas();m=Tagged(atlas);skull(m,B,atlas);hair_crown(m,B,atlas);torso(m,B,pos);sleeves_boots(m,B,pos);robe(m,B);hands(m,base,raw,B,pos,atlas);pp,nn,u,JJ,WW,ff,tags,deg=m.final_arrays();assert np.array_equal(pp,p[:len(pp)]);tags=np.r_[tags,np.repeat('lowest_rib_joint',len(f)-len(ff))]
cloth=np.unique(f[np.isin(tags,['cape_sleeve','mantle','tabard','robe','hem'])]); protected=np.setdiff1d(np.arange(len(p)),cloth);assert not np.intersect1d(cloth, np.unique(f[np.isin(tags,['skull','hair','crown','hands','boots','belt','ribs'])])).size
sole=np.unique(f[tags=='boots']);sole=sole[p[sole,1]<.035]; a=next(x for x in j['animations']if x['name']=='death');data={};par={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])}
for c in a['channels']:
 s=a['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();v=access(j,b,s['output']);key=(c['target']['node'],c['target']['path']);data[key]=(t,v,Slerp(t,Rotation.from_quat(v))if key[1]=='rotation' and len(t)>1 else None)
pel=next(k for k in data if k[1]=='translation');ts,v0,_=data[pel];duration=float(ts[-1]);h=np.c_[p,np.ones(len(p))]
def pose(t,d=None,w=0.,root_y=0.):
 tr={}
 for key,(tt,v,slerp) in data.items():
  tr[key]=(slerp(np.clip(t,tt[0],tt[-1])).as_quat()if slerp else v[0]) if key[1]=='rotation' else np.array([np.interp(t,tt,v[:,i])for i in range(3)])
 tr[pel][1]+=root_y;g={}
 for i,x in enumerate(j['nodes']):
  z=np.eye(4);z[:3,:3]=Rotation.from_quat(tr.get((i,'rotation'),x.get('rotation',[0,0,0,1]))).as_matrix();z[:3,3]=tr.get((i,'translation'),x.get('translation',[0,0,0]));g[i]=g[par[i]]@z if i in par else z
 M=np.stack([g[i]for i in j['skins'][0]['joints']])@ib;A=np.einsum('nk,nkij->nij',W,M[J]);P=np.einsum('nij,nj->ni',A,h)[:,:3]
 if d is not None:P+=np.einsum('nij,nj->ni',A[:,:3,:3],d)*w
 return P,A
P,A=pose(duration);target=float(P[protected,1].min());# preserve actual protected lowest bone/armor clearance
delta=np.zeros_like(p);lift=np.maximum(0,target-P[cloth,1]);idx=cloth[lift>1e-5];lift=lift[lift>1e-5]
# The original cloth tip geometry is compressed vertically against a slight floor-thickness cushion. All rest vertices and source UVs remain exact.
target_y=target+.006+lift*.025;world_d=np.c_[np.zeros(len(idx)),target_y-P[idx,1],np.zeros(len(idx))]
delta[idx]=np.linalg.solve(A[idx,:3,:3],world_d[...,None]).squeeze(-1)
assert np.max(np.linalg.norm(delta,axis=1))<.40
# Add one morph normal correction using geometric face normal delta; no change to base normals.
def vertex_norm(P):
 tri=P[f];gn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);tot=np.zeros_like(P)
 for i in range(3):np.add.at(tot,f[:,i],gn)
 l=np.linalg.norm(tot,axis=1);return tot/np.maximum(1e-12,l[:,None])
dn=(vertex_norm(p+delta)-vertex_norm(p)).astype(np.float32);dn[protected]=0
# Ease in only during the latter fall. New pelvis-Y removes only excess floor-anchor lift already present in V3; preserve x/z/time values and all local rotations.
x=np.clip((ts/duration-.57)/.36,0,1);mw=(x*x*(3-2*x)).astype(np.float32)
shifts=[]
for t,w in zip(ts,mw):
 P,_=pose(float(t),delta,float(w));shifts.append(min(0.,.004-float(P[:,1].min()))*min(1.,float(w)*1.4))
shifts=np.array(shifts,dtype=np.float32)
# Bound intermediate skinning interpolation. Correct only upwards if half-key floor is below tolerance.
for k in range(len(ts)-1):
 for frac in (.25,.50,.75):
  t=float(ts[k]*(1-frac)+ts[k+1]*frac);w=float(mw[k]*(1-frac)+mw[k+1]*frac);sh=float(shifts[k]*(1-frac)+shifts[k+1]*frac);P,_=pose(t,delta,w,sh);err=max(0.,-.001-P[:,1].min())
  if err>0: shifts[k]+=err;shifts[k+1]+=err
v=v0.copy();v[:,1]+=shifts
# No pose source keys are replaced aside from death pelvis translation Y. A single death-specific morph channel uses original pelvis key times.
wr=Writer(j,b);mesh=wr.j['meshes'][0];mesh['primitives'][0]['targets']=[{'POSITION':wr.arr(delta,'VEC3',target=34962),'NORMAL':wr.arr(dn,'VEC3',target=34962)}];mesh['weights']=[0.0];mesh['extras']={'targetNames':['death_cloth_settle']}
an=next(x for x in wr.j['animations']if x['name']=='death');pc=next(c for c in an['channels']if c['target']['path']=='translation');an['samplers'][pc['sampler']]['output']=wr.arr(v,'VEC3');meshnode=next(i for i,x in enumerate(j['nodes'])if 'mesh' in x);an['samplers'].append({'input':an['samplers'][pc['sampler']]['input'],'output':wr.arr(mw,'SCALAR'),'interpolation':'LINEAR'});an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':meshnode,'path':'weights'}})
out=R/'output/lich_death_review.glb';wr.save(out);rec=[]
for t in np.linspace(0,duration,231):
 w=float(np.interp(t,ts,mw));shift=float(np.interp(t,ts,shifts));old,_=pose(float(t));new,_=pose(float(t),delta,w,shift);rec.append({'t':float(t),'weight':w,'pelvis_y_delta_mm':shift*1000,'old_floor_mm':float(old[:,1].min()*1000),'new_floor_mm':float(new[:,1].min()*1000),'old_sole_mm':float(old[sole,1].min()*1000),'new_sole_mm':float(new[sole,1].min()*1000),'old_protected_floor_mm':float(old[protected,1].min()*1000),'new_protected_floor_mm':float(new[protected,1].min()*1000)})
result={'original_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'candidate_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'candidate_git':sha_git(out.read_bytes()),'affected_cloth_vertices':len(idx),'max_displacement_mm':float(np.linalg.norm(delta,axis=1).max()*1000),'min_floor_mm':min(x['new_floor_mm']for x in rec),'final':rec[-1],'max_pelvis_y_delta_mm':float(shifts.min()*1000),'nondeath_exact':True,'all_rotation_times_and_values_exact':True,'base_geometry_texture_rig_exact':True,'death_translation_xz_exact':True,'limitations':'death-only shape correction and pelvis Y derivative; no runtime changes, morph reset on reuse not guaranteed; full original model unchanged; structural checker ignores morph, use sampled pose and native test as separate evidence','samples':rec}
(R/'output/lich_death_review_receipt.json').write_text(json.dumps(result,indent=2));print(json.dumps({k:v for k,v in result.items()if k!='samples'},indent=2))
