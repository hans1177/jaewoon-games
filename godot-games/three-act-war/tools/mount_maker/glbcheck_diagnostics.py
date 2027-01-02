"""Companion evidence, not a replacement or modification of main glbcheck.py.

Identify exact source-derived components and deformation flags with the same
nine sample times and threshold. Compare checker position-weld representatives
against real indexed edge endpoints and complete triangle connectivity.
"""
from pathlib import Path
import json,sys,importlib.util,numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
spec=importlib.util.spec_from_file_location('glbcheck',sys.argv[1]);g=importlib.util.module_from_spec(spec);spec.loader.exec_module(g)
def run(path):
 J,acc=g.load(path);N=J['nodes'];par={c:i for i,n in enumerate(N) for c in n.get('children',[])};P=[];F=[];SK=[];names=[];JT=[];WT=[];idx=0
 def world(loc):
  W={}
  def a(i):
   if i not in W:W[i]=(a(par[i]) if i in par else np.eye(4))@loc[i]
   return W[i]
  return [a(i)for i in range(len(N))]
 rest=[g.trs(n)for n in N]
 for i,n in enumerate(N):
  if 'mesh'not in n:continue
  m=J['meshes'][n['mesh']]
  for q in m['primitives']:
   a=q['attributes'];v=acc(a['POSITION']).astype(float);f=acc(q['indices']).astype(int).reshape(-1,3);sk=J['skins'][n['skin']];j=acc(a['JOINTS_0']).astype(int);w=acc(a['WEIGHTS_0']).astype(float);SK.append((idx,idx+len(v),sk['joints'],acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)));P.append(v);F.append(f+idx);JT.append(j);WT.append(w);names.extend([m['name']]*len(v));idx+=len(v)
 P,F,JT,WT=map(np.concatenate,(P,F,JT,WT));names=np.array(names);bones=[N[i]['name'] for i in J['skins'][0]['joints']]
 def skin(loc):
  W=world(loc);o=np.zeros_like(P)
  for a,b,js,ib in SK:
   M=np.stack([W[x]for x in js])@ib;o[a:b]=np.einsum('nk,nkij,nj->ni',WT[a:b],M[JT[a:b]],np.c_[P[a:b],np.ones(b-a)])[:,:3]
  return o
 V=skin(rest);mm=np.ptp(V[:,1])/1900;_,wd=np.unique((P/max(np.ptp(P,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);wd=wd.ravel();G=wd[F];dg=(G[:,0]==G[:,1])|(G[:,1]==G[:,2])|(G[:,0]==G[:,2]);G=G[~dg];F=F[~dg]
 e=np.sort(np.r_[G[:,:2],G[:,1:],G[:,[2,0]]],1);u,c=np.unique(e,axis=0,return_counts=True)
 rep=np.zeros(wd.max()+1,int);rep[wd]=np.arange(len(wd));A=rep[u[c==2,0]];B=rep[u[c==2,1]];L0=np.linalg.norm(V[A]-V[B],axis=1)
 phys=np.sort(np.r_[F[:,:2],F[:,1:],F[:,[2,0]]],1);E=np.unique(phys,axis=0);EA,EB=E.T;PL0=np.linalg.norm(V[EA]-V[EB],axis=1)
 ncomp,l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[G[:,0]];bc=np.array([[1,0,0],[0,1,0],[0,0,1],[.5,.5,0],[0,.5,.5],[.5,0,.5],[1/3,1/3,1/3],[.66,.17,.17],[.17,.66,.17],[.17,.17,.66]]);pts=np.einsum('bk,nkj->nbj',bc,V[F]).reshape(-1,3);pl=np.repeat(lf,10);cnt=np.bincount(lf);components=[]
 for i in np.where((cnt>0)&(cnt<400))[0]:
  v=np.unique(F[lf==i]);q=pts[pl==i];r=pts[pl!=i];d=float(cKDTree(r).query(q)[0].min())
  if d/mm>15:
   triids=np.flatnonzero(lf==i);head=F[names[F[:,0]]=='body'];# Ray parity at each component vertex, +X, with deterministic non-axis degeneracy jitter.
   T=V[head];inside=[]
   for x in V[v]:
    origin=x+np.array([0,1e-8,2e-8]);D=np.array([1.,0.,0.]);a=T[:,0];e1=T[:,1]-a;e2=T[:,2]-a;h=np.cross(D,e2);det=np.sum(e1*h,axis=1);ok=abs(det)>1e-10;inv=np.divide(1,det,out=np.zeros_like(det),where=ok);s=origin-a;u1=np.einsum('ij,ij->i',s,h)*inv;q1=np.cross(s,e1);v1=(q1@D)*inv;t=np.einsum('ij,ij->i',e2,q1)*inv;hits=np.unique(np.round(t[ok&(u1>=0)&(v1>=0)&(u1+v1<=1)&(t>0)],6));inside.append(len(hits)%2)
   components.append(dict(faces=int(cnt[i]),mesh=np.unique(names[v]).tolist(),gap_sample_m=d,gap_normalized_mm=d/mm,rest_center=V[v].mean(0).tolist(),rest_bounds=[V[v].min(0).tolist(),V[v].max(0).tolist()],body_ray_inside_vertices=int(sum(inside)),component_vertices=len(v),dominant_bones={bones[k]:int(n)for k,n in zip(*np.unique(JT[v,WT[v].argmax(1)],return_counts=True))}))
 def bins(mask,aa,bb):
  sel=np.flatnonzero(mask);keys=[(names[aa[k]],names[bb[k]],bones[JT[aa[k],WT[aa[k]].argmax()]],bones[JT[bb[k],WT[bb[k]].argmax()]])for k in sel];groups={}
  for k in keys:
   x=' / '.join(k);groups[x]=groups.get(x,0)+1
  return sorted(groups.items(),key=lambda x:-x[1])[:12]
 rows={}
 for an in J['animations']:
  ch=[]
  for x in an['channels']:
   s=an['samplers'][x['sampler']];ch.append((x['target'].get('node'),x['target']['path'],acc(s['input']).ravel().astype(float),acc(s['output']).astype(float),s.get('interpolation','LINEAR')))
  T=max(q[2][-1]for q in ch);peak=(-1,None);physical=(-1,None)
  for t in np.linspace(0,T,9):
   loc=list(rest);S={}
   for nd,pa,ti,va,ip in ch:
    if nd is None or pa=='weights':continue
    if ip=='CUBICSPLINE':va=va.reshape(len(ti),3,-1)[:,1]
    i=int(np.clip(np.searchsorted(ti,t)-1,0,max(len(ti)-2,0)));j=min(i+1,len(ti)-1);h=0 if j==i else np.clip((t-ti[i])/(ti[j]-ti[i]),0,1);a_,b_=va[i],va[j]
    if pa=='rotation' and a_@b_<0:b_=-b_
    S.setdefault(nd,{})[pa]=a_*(1-h)+b_*h
   for nd,x in S.items():loc[nd]=g.trs({k:v for k,v in N[nd].items()if k!='matrix'},x.get('translation'),x.get('rotation'),x.get('scale'))
   O=skin(loc);L=np.linalg.norm(O[A]-O[B],axis=1);st=(L>L0*2.2)&(L-L0>25*mm);pct=100*st.mean()
   if pct>peak[0]:peak=(pct,dict(time_s=t,count=int(st.sum()),total=len(st),top_mesh_bone_pairs=bins(st,A,B)))
   PL=np.linalg.norm(O[EA]-O[EB],axis=1);pst=(PL>PL0*2.2)&(PL-PL0>25*mm);ppct=100*pst.mean()
   if ppct>physical[0]:physical=(ppct,dict(time_s=t,count=int(pst.sum()),total=len(pst),top_mesh_bone_pairs=bins(pst,EA,EB)))
  rows[an['name']]=dict(checker_welded_percent=peak[0],checker_peak=peak[1],actual_indexed_percent=physical[0],actual_indexed_peak=physical[1])
 return dict(path=str(path),actual_height_m=float(np.ptp(V[:,1])),full_connectivity_detached=components,stretch=rows)
r={q:run(p)for q,p in [('cavalry',Path('output/cavalry_mount.glb')),('source',Path('../../../sea-ledger/assets/beasts/horse.glb'))]}
Path('output/glbcheck_diagnostics.json').write_text(json.dumps(r,indent=2)+'\n')
for q,x in r.items():
 print(q,x['full_connectivity_detached']);print([(m,round(a['checker_welded_percent'],2),round(a['actual_indexed_percent'],2),a['checker_peak']['top_mesh_bone_pairs'][:3])for m,a in sorted(x['stretch'].items(),key=lambda kv:-kv[1]['checker_welded_percent'])[:5]])
