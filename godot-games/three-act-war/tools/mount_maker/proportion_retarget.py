"""Source-relative rest retarget; retains original 760 bone-rotation tracks."""
from pathlib import Path
import argparse,json,math,hashlib
import numpy as np
from scipy.spatial.transform import Rotation
from mount_maker import read_glb,Writer,access,sha_git
ROOT=Path(__file__).resolve().parent
def smooth(v):
 t=np.clip(v,0,1);return t*t*(3-2*t)
def warp(P,ankle_strength=.33):
 P=np.asarray(P,float);x,y,z=P.T
 lift=.18*np.clip(y/.9,0,1)
 neck=smooth((z-.55)/.69)*smooth((y-.94)/.45)
 n=smooth((z-.60)/.12)*smooth((1.30-z)/.18)*smooth((y-.92)/.36)
 cy=np.interp(z,[.55,.85,1.068,1.28],[1.336,1.526,1.736,1.84])
 yy=y+lift+.21*neck-.24*n*(y-cy);zz=z-.125*neck
 xx=x*(1-.20*n-.06*neck)
 leg=(1-smooth((y-.56)/.34))*smooth((y-.135)/.065)*smooth((np.abs(z)-.33)/.16)
 leg*=1-.42*np.exp(-((y-.43)/.065)**2)
 leg*=1-.32*np.exp(-((y-.18)/.043)**2)
 cx=np.sign(x)*np.where(z<0,np.interp(y,[.15,.33,.80],[.211,.211,.227]),np.interp(y,[.15,.44,.81],[.191,.191,.22]))
 cz=np.where(z<0,np.interp(y,[.15,.33,.80],[-.868,-.873,-.639]),np.interp(y,[.15,.44,.81],[.706,.658,.568]))
 xx=xx-ankle_strength*leg*(x-cx);zz=zz-ankle_strength*leg*(z-cz)
 return np.stack([xx,yy,zz],axis=-1)
def matrix_world(j):
 G={};parent={}
 def rec(i,p):
  n=j['nodes'][i];g=np.eye(4);g[:3,:3]=Rotation.from_quat(n.get('rotation',[0,0,0,1])).as_matrix();g[:3,3]=n.get('translation',[0,0,0]);G[i]=(G[p]@g if p is not None else g);parent[i]=p
  for ch in n.get('children',[]):rec(ch,i)
 rec(j['scenes'][0]['nodes'][0],None);return G,parent
def retarget(path,dst):
 raw=path.read_bytes();j0,b=read_glb(raw);w=Writer(raw);j=w.j;g0,parents=matrix_world(j)
 profile=json.loads((path.parent/'build_receipt.json').read_text())['variants'][path.name.split('_')[0]]['source_profile'];strength=float(np.clip(.34+(.42-profile['ankle_hoof_ratio'])*.35,.29,.37));warp_fn=lambda P:warp(P,strength)
 ids=j['skins'][0]['joints'];old=np.array([g0[i][:3,3] for i in ids]);new=warp_fn(old);g1={}
 for i,p in zip(ids,new):
  par=g1.get(parents[i],g0[parents[i]]);G=g0[i].copy();G[:3,3]=p;g1[i]=G;j['nodes'][i]['translation']=(np.linalg.inv(par)@np.r_[p,1])[:3].tolist()
 ib=np.array([np.linalg.inv(g1[i]).T.reshape(-1) for i in ids]);j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4',target=None)
 old_ib=access(j0,b,j0['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);new_ib=ib.reshape(-1,4,4).transpose(0,2,1)
 oldfeet=[];newfeet=[];fj=[];fw=[];tiny_faces_removed={}
 for mesh in j['meshes']:
  for prim in mesh['primitives']:
   a=prim['attributes'];P=access(j0,b,a['POSITION']);N=access(j0,b,a['NORMAL']);Q=warp_fn(P)
   D=np.stack([(warp_fn(P+v)-warp_fn(P-v))/(2.e-4) for v in np.eye(3)*1.e-4],axis=2)
   norm=np.einsum('nij,nj->ni',np.linalg.inv(D).transpose(0,2,1),N);norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-10)
   a['POSITION']=w.arr(Q,'VEC3',limits=True);a['NORMAL']=w.arr(norm,'VEC3')
   F=access(j0,b,prim['indices']).reshape(-1,3);A=np.linalg.norm(np.cross(Q[F[:,1]]-Q[F[:,0]],Q[F[:,2]]-Q[F[:,0]]),axis=1);keep=A>=1e-6
   tiny_faces_removed[mesh['name']]=int((~keep).sum())
   if not keep.all():prim['indices']=w.arr(F[keep].astype(np.uint32).reshape(-1),'SCALAR',5125,34963)
   if mesh['name']=='body':
    f=F[keep].reshape(-1);pick=np.unique(f[P[f,1]<.145]);oldfeet.append(P[pick]);newfeet.append(Q[pick]);fj.append(access(j0,b,a['JOINTS_0'])[pick]);fw.append(access(j0,b,a['WEIGHTS_0'])[pick])
 P=np.concatenate(oldfeet);Q=np.concatenate(newfeet);J=np.concatenate(fj);W=np.concatenate(fw);P4=np.c_[P,np.ones(len(P))];Q4=np.c_[Q,np.ones(len(Q))]
 marker=next(i for i,n in enumerate(j['nodes']) if n['name']=='saddle');seat=warp_fn(np.array([j0['nodes'][marker]['translation']]))[0];local=(np.linalg.inv(g1[4])@np.r_[seat,1])[:3]
 j['nodes'][marker]['translation']=seat.tolist();j['nodes'][marker]['extras']['source_local_offset']=local.tolist()
 stats={};rottracks=0
 def frames(nodes,tracks,count,ibm):
  G={}
  for i in ids:
   node=nodes[i];q=tracks.get((i,'rotation'),np.tile(node.get('rotation',[0,0,0,1]),(count,1)));t=tracks.get((i,'translation'),np.tile(node.get('translation',[0,0,0]),(count,1)))
   M=np.tile(np.eye(4),(count,1,1));M[:,:3,:3]=Rotation.from_quat(q).as_matrix();M[:,:3,3]=t;G[i]=G[parents[i]]@M if parents[i] in G else M
  return G,np.stack([G[i]@ibm[k] for k,i in enumerate(ids)],axis=1)
 def lowest(V,M):
  Y=np.zeros((len(M),len(V)))
  for k in range(4):Y+=np.einsum('fni,ni->fn',M[:,J[:,k],1,:],V)*W[:,k][None,:]
  return Y.min(axis=1)
 for anim,a0 in zip(j['animations'],j0['animations']):
  tr={}
  for c in a0['channels']:
   s=a0['samplers'][c['sampler']];t=c['target'];tr[t['node'],t['path']]=access(j0,b,s['output'])
  count=len(tr[(2,'translation')]);ntr=dict(tr);ntr[2,'translation']=tr[2,'translation']+np.array(j['nodes'][2]['translation'])-np.array(j0['nodes'][2]['translation'])
  G0,M0=frames(j0['nodes'],tr,count,old_ib);G1,M1=frames(j['nodes'],ntr,count,new_ib);oldy=lowest(P4,M0);newy=lowest(Q4,M1)
  delta=oldy-newy if anim['name'] in ('idle','walk','trot','run') else np.zeros(count)
  ntr[2,'translation'][:,1]+=delta;G1,M1=frames(j['nodes'],ntr,count,new_ib);corrected=lowest(Q4,M1);err=corrected-oldy
  saddle=G1[4]@np.r_[local,1];rotation=Rotation.from_matrix(G1[4][:,:3,:3]).as_quat()
  for k in range(1,count):
   if np.dot(rotation[k-1],rotation[k])<0:rotation[k]*=-1
  for c in anim['channels']:
   t=c['target'];s=anim['samplers'][c['sampler']]
   if t['node']==2 and t['path']=='translation':s['output']=w.arr(ntr[2,'translation'],'VEC3',target=None)
   elif t['node']==marker:s['output']=w.arr(saddle[:,:3] if t['path']=='translation' else rotation,'VEC3' if t['path']=='translation' else 'VEC4',target=None)
   elif t['path']=='rotation':rottracks+=1
  stats[anim['name']]={'frames':count,'foot_min_old_range_m':[float(oldy.min()),float(oldy.max())],'foot_min_new_range_m':[float(corrected.min()),float(corrected.max())],'pelvis_contact_adjustment_max_m':float(abs(delta).max()),'foot_min_error_max_m':float(abs(err).max())}
 w.save(dst)
 nodes={j0['nodes'][i]['name']:{'old_world':old[k].tolist(),'new_world':new[k].tolist()} for k,i in enumerate(ids)}
 return {'source_intermediate_sha256':hashlib.sha256(raw).hexdigest(),'final_git_blob':sha_git(dst.read_bytes()),'final_sha256':hashlib.sha256(dst.read_bytes()).hexdigest(),'source_rotation_tracks_unchanged':rottracks,'source_ankle_hoof_ratio':profile['ankle_hoof_ratio'],'ankle_contraction':strength,'tiny_faces_removed':tiny_faces_removed,'rest_nodes':nodes,'local_rotation_rest_unchanged':True,'saddle_rest_xyz':seat.tolist(),'saddle_source_local':local.tolist(),'clips':stats}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--intermediate',type=Path,default=ROOT/'intermediate');p.add_argument('--output',type=Path,default=ROOT/'output');a=p.parse_args();a.output.mkdir(exist_ok=True)
 r={k:retarget(a.intermediate/f'{k}_mount.glb',a.output/f'{k}_mount.glb') for k in ['cavalry','knight']}
 (a.output/'proportion_retarget.json').write_text(json.dumps(r,indent=2)+'\n')
 for k,v in r.items():print(k,v['final_git_blob'],v['source_rotation_tracks_unchanged'],{n:(v['clips'][n]['pelvis_contact_adjustment_max_m'],v['clips'][n]['foot_min_error_max_m']) for n in ['idle','walk','run']})
