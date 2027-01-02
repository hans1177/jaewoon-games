"""Dense sampled geometric attachment screen across exact source poses.
Nearest barycentric samples are not a complete triangle collision certificate.
"""
from pathlib import Path
import json,numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation,Slerp
from glbcheck import load,trs
R=Path(__file__).resolve().parent
BC=np.array([[1,0,0],[0,1,0],[0,0,1],[.5,.5,0],[0,.5,.5],[.5,0,.5],[1/3,1/3,1/3],[.66,.17,.17],[.17,.66,.17],[.17,.17,.66]])
def samples(v,f):return np.einsum('bk,nkj->nbj',BC,v[f]).reshape(-1,3)
def near(v,fa,fb):return float(cKDTree(samples(v,fb)).query(samples(v,fa))[0].min()*1000)
def crossings(v,fa,fb):
 """Exact edge/triangle intersection for non-coplanar pairs; AABB broadphase."""
 A=v[fa];B=v[fb];lo=A.min(1);hi=A.max(1);blo=B.min(1);bhi=B.max(1)
 ix,iy=np.where(np.all((lo[:,None,:]<=bhi[None,:,:]+1e-8)&(hi[:,None,:]>=blo[None,:,:]-1e-8),axis=2))
 if not len(ix):return 0
 a=A[ix];b=B[iy]
 def directed(x,y):
  result=np.zeros(len(x),bool);e1=y[:,1]-y[:,0];e2=y[:,2]-y[:,0]
  for q in range(3):
   start=x[:,q];d=x[:,(q+1)%3]-start;h=np.cross(d,e2);det=np.einsum('ij,ij->i',e1,h);ok=np.abs(det)>1e-12;inv=np.zeros_like(det);inv[ok]=1/det[ok];sv=start-y[:,0];u=inv*np.einsum('ij,ij->i',sv,h);c=np.cross(sv,e1);vv=inv*np.einsum('ij,ij->i',d,c);t=inv*np.einsum('ij,ij->i',e2,c);result|=ok&(u>=-1e-7)&(vv>=-1e-7)&(u+vv<=1+1e-7)&(t>=-1e-7)&(t<=1+1e-7)
  return result
 return int(np.sum(directed(a,b)|directed(b,a)))
def inspect(role,diagname):
 J,acc=load(R/(role+'_structural.glb'));N=J['nodes'];pr=J['meshes'][0]['primitives'][0];at=pr['attributes'];P=acc(at['POSITION']);F=acc(pr['indices']).reshape(-1,3);j=acc(at['JOINTS_0']).astype(int);w=acc(at['WEIGHTS_0']);sk=J['skins'][0];joints=sk['joints'];ib=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);par={c:i for i,n in enumerate(N) for c in n.get('children',[])};names={N[k]['name']:i for i,k in enumerate(joints)};dom=j[np.arange(len(j)),w.argmax(1)];D=json.loads((R/diagname).read_text());c=next(x for x in D if x['faces']==64);cloth=F[c['face_ids']];exclude=np.ones(len(F),bool);exclude[c['face_ids']]=False;pelvis=F[exclude&(np.sum(dom[F]==names['pelvis'],axis=1)==3)]
 if role=='bone_archer':
  h=next(x for x in D if x['faces']==266);hand=F[h['face_ids']];wrist=F[-96:];exclude[h['face_ids']]=False;exclude[-96:]=False
  low=F[exclude&(np.sum(dom[F]==names['lowerarm_r'],axis=1)>=2)]
 def eval_pose(tracks,t):
  glob={}
  def g(k):
   if k not in glob:
    nd=N[k];vals={}
    for key in ['translation','rotation','scale']:
     z=tracks.get((k,key))
     if z is not None:
      ts,v=z;tt=np.clip(t,ts[0],ts[-1])
      vals[key]=Slerp(ts,Rotation.from_quat(v))([tt]).as_quat()[0] if key=='rotation' and len(ts)>1 else np.array([np.interp(tt,ts,v[:,q]) for q in range(v.shape[1])])
    glob[k]=(g(par[k]) if k in par else np.eye(4))@trs(nd,vals.get('translation'),vals.get('rotation'),vals.get('scale'))
   return glob[k]
  M=np.stack([g(k) for k in joints])@ib
  return np.einsum('nk,nkij,nj->ni',w,M[j],np.c_[P,np.ones(len(P))])[:,:3]
 rest=eval_pose({},0);result={}
 if role=='bone_archer':
  ed=np.unique(np.sort(np.r_[wrist[:,:2],wrist[:,1:],wrist[:,[2,0]]],1),axis=0);L=np.linalg.norm(rest[ed[:,0]]-rest[ed[:,1]],axis=1)
 for a in J['animations']:
  tr={}
  for c1 in a['channels']:
   s=a['samplers'][c1['sampler']];tr[c1['target']['node'],c1['target']['path']]=(acc(s['input']).ravel(),acc(s['output']))
  dur=max(x[0][-1] for x in tr.values());rows=[]
  for t in np.linspace(0,dur,25):
   v=eval_pose(tr,t);row={'cloth_nearest_pelvis_sample_mm':near(v,cloth,pelvis),'cloth_belt_intentional_intersections':crossings(v,cloth,pelvis)}
   if role=='bone_archer':row.update(wrist_nearest_forearm_sample_mm=near(v,wrist,low),wrist_nearest_source_hand_sample_mm=near(v,wrist,hand),wrist_forearm_intentional_intersections=crossings(v,wrist,low),wrist_hand_intentional_intersections=crossings(v,wrist,hand),max_wrist_edge_ratio=float(np.max(np.linalg.norm(v[ed[:,0]]-v[ed[:,1]],axis=1)/np.maximum(L,1e-9))))
   rows.append(row)
  result[a['name']]={k: [float(min(x[k] for x in rows)),float(max(x[k] for x in rows))] for k in rows[0]};result[a['name']]['sample_count']=25
 return result
res={r:inspect(r,d) for r,d in [('bones','bones_components.json'),('bone_archer','archer_components.json')]};res['limitation']='10 barycentric surface points per triangle and exact non-coplanar edge/triangle intersection of intended attachment pairs; not complete whole-body collision certification.'
(R/'structural_motion_contact.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
