"""Measure actual final seat-wall underside-edge vertices against blanket triangles.
Excludes unreferenced virtual seat-bottom points. Unsigned nearest-surface gap,
not a penetration or complete rider collision test.
"""
from pathlib import Path
import json,math,numpy as np
from scipy.spatial.transform import Rotation
from mount_maker import read_glb,access
ROOT=Path(__file__).resolve().parent
fractions=[0,.1,.17,.23,.35,.5,.75,.9]
def mesh(j,b):
 p=next(m for m in j['meshes'] if m['name']=='source_tack')['primitives'][0];a=p['attributes']
 return [access(j,b,a[k]) for k in ['POSITION','NORMAL','JOINTS_0','WEIGHTS_0']]+[access(j,b,p['indices']).reshape(-1,3)]
def pose(j,b,motion,frac):
 a=next(a for a in j['animations'] if a['name']==motion);T={}
 for c in a['channels']:
  s=a['samplers'][c['sampler']];t=c['target'];v=access(j,b,s['output']);T[t['node'],t['path']]=v[round(frac*(len(v)-1))]
 G={}
 def r(i,p):
  n=j['nodes'][i];M=np.eye(4);M[:3,:3]=Rotation.from_quat(T.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix();M[:3,3]=T.get((i,'translation'),n.get('translation',[0,0,0]));G[i]=p@M
  for c in n.get('children',[]):r(c,G[i])
 r(j['scenes'][0]['nodes'][0],np.eye(4));ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 return np.array([G[i]@m for i,m in zip(j['skins'][0]['joints'],ib)])
def deform(P,J,W,M):
 D=np.zeros((len(P),3));Q=np.c_[P,np.ones(len(P))]
 for k in range(4):D+=np.einsum('nij,nj->ni',M[J[:,k]],Q)[:,:3]*W[:,k,None]
 return D
def gap(P,T):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B-A;v=C-A;w=P-A;dot=lambda a,b:np.einsum('ni,ni->n',a,b)
 n=np.cross(u,v);nn=dot(n,n);d=dot(n,w);uu=dot(u,u);uv=dot(u,v);vv=dot(v,v);wu=dot(w,u);wv=dot(w,v);den=uu*vv-uv*uv
 s=np.divide(wu*vv-wv*uv,den,out=np.zeros_like(den),where=den>1e-14);t=np.divide(wv*uu-wu*uv,den,out=np.zeros_like(den),where=den>1e-14)
 ds=np.divide(d*d,nn,out=np.full_like(d,np.inf),where=(s>=0)&(t>=0)&(s+t<=1)&(nn>1e-14))
 for U,V in [(A,B),(B,C),(C,A)]:
  e=V-U;r=P-U;dd=dot(e,e);t=np.clip(np.divide(dot(r,e),dd,out=np.zeros_like(dd),where=dd>1e-14),0,1);x=r-e*t[:,None];ds=np.minimum(ds,dot(x,x))
 return math.sqrt(float(ds.min()))

proof=json.loads((ROOT/'output/knight_saddle_v12.json').read_text());I=np.array(proof['underside_vertex_ids'])
def check(path):
 j,b=read_glb(path.read_bytes());P,N,J,W,F=mesh(j,b);report={}
 for motion in ['idle','walk','run']:
  vals=[]
  for f in [0,.10,.17,.23,.35,.5,.75,.9,1.0]:
   D=deform(P,J,W,pose(j,b,motion,f));T=D[F[:140]];d=[gap(q,T)for q in D[I]];vals.append({'fraction':f,'median_m':float(np.median(d)),'max_m':float(max(d)),'min_m':float(min(d))})
  report[motion]=vals
 return report
a=check(ROOT/'previous/knight_v11.glb');b=check(ROOT/'output/knight_mount.glb');assert a==b
r={'actual_underside_vertices':len(I),'actual_pose_count':27,'before':a,'after':b,'all_actual_underside_blanket_gap_samples_exact':True,'max_gap_m':max(x['max_m']for v in b.values()for x in v),'max_median_gap_m':max(x['median_m']for v in b.values()for x in v),'note':'Point to actual posed blanket triangle, all underside vertices; unsigned nearest gap, collision checked separately.'}
(ROOT/'output/knight_saddle_v12_contact.json').write_text(json.dumps(r,indent=2)+'\n');print('V12_CONTACT',r['max_gap_m'],r['max_median_gap_m'])
