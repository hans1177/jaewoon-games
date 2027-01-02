"""Read-only diagnostics for exact GLB checker false-positive / component gaps."""
from pathlib import Path
import numpy as np,sys,json
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from glbcheck import load,trs
J,acc=load(sys.argv[1]);N=J['nodes'];par={c:i for i,n in enumerate(N) for c in n.get('children',[])};world={}
def g(i):
 if i not in world:world[i]=(g(par[i]) if i in par else np.eye(4))@trs(N[i])
 return world[i]
P=[];V=[];F=[];nodes=[];weights=[];joints=[]
for i,n in enumerate(N):
 if 'mesh' not in n:continue
 for p in J['meshes'][n['mesh']]['primitives']:
  a=p['attributes'];v=acc(a['POSITION']).astype(float);f=acc(p['indices']).reshape(-1,3)
  if 'skin'in n:
   sk=J['skins'][n['skin']];js=acc(a['JOINTS_0']).astype(int);w=acc(a['WEIGHTS_0']).astype(float);ib=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);M=np.stack([g(x) for x in sk['joints']])@ib
   W=np.einsum('nk,nkij,nj->ni',w,M[js],np.c_[v,np.ones(len(v))])[:,:3];weights.extend(w);joints.extend(js)
  else:W=(np.c_[v,np.ones(len(v))]@g(i).T)[:,:3];weights.extend(np.zeros((len(v),4)));joints.extend(np.zeros((len(v),4),int))
  F.append(f+sum(len(x) for x in P));P.append(v);V.append(W);nodes.extend([i]*len(v))
P,V,F=map(np.concatenate,(P,V,F));nodes=np.array(nodes);weights=np.asarray(weights);joints=np.asarray(joints)
H=np.ptp(V[:,1]);mm=H/1900
_,wd=np.unique((P/max(np.ptp(P,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);G=wd[F];dg=(G[:,0]==G[:,1])|(G[:,1]==G[:,2])|(G[:,0]==G[:,2]);G=G[~dg];Fg=F[~dg];nu=wd.max()+1;_,l=connected_components(coo_matrix((np.ones(len(G)*2),(np.r_[G[:,0],G[:,1]],np.r_[G[:,1],G[:,2]])),shape=(nu,nu)),False);lf=l[G[:,0]];cnt=np.bincount(lf);T3=V[Fg];bc=np.array([[1,0,0],[0,1,0],[0,0,1],[.5,.5,0],[0,.5,.5],[.5,0,.5],[1/3,1/3,1/3],[.66,.17,.17],[.17,.66,.17],[.17,.17,.66]]);pts=np.einsum('bk,nkj->nbj',bc,T3).reshape(-1,3);pl=np.repeat(lf,10)
out=[]
for i in np.where((cnt>0)&(cnt<400))[0]:
 mask=pl==i;q=pts[mask];r=pts[~mask];dd,nearest=cKDTree(r).query(q);closest=dd.argmin();dist=dd[closest]/mm
 if dist>12:
  ids=np.unique(Fg[lf==i]);rids=np.flatnonzero(~mask);closest_other=pl[rids[nearest[closest]]];nids=np.unique(Fg[lf==closest_other])
  out.append(dict(component=int(i),faces=int(cnt[i]),distance_mm=float(dist),center_m=q.mean(0).tolist(),bbox_min_m=V[ids].min(0).tolist(),bbox_max_m=V[ids].max(0).tolist(),own_point_m=q[closest].tolist(),nearest_point_m=r[nearest[closest]].tolist(),nearest_faces=int(cnt[closest_other]),node_names=[N[k]['name'] for k in np.unique(nodes[ids])],own_dominant_joints=np.unique(joints[ids,weights[ids].argmax(1)]).tolist(),nearest_dominant_joints=np.unique(joints[nids,weights[nids].argmax(1)]).tolist(),vertex_ids=ids.tolist(),face_ids=np.flatnonzero(lf==i).tolist()))
print(json.dumps(out,indent=2))
