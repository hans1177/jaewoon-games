"""One bounded geometric attachment-offset search on exact candidate source motions.
Static hand-space shape only. Counts are body-vertex volume proxy, not triangle collision."""
import sys,json,math
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
from scipy.spatial import ConvexHull
sys.path.insert(0,'references');sys.path.insert(0,'..')
from undead_maker import read_glb,access,sha_git,unit
PTH=Path('output/shieldman.glb');j,b=read_glb(PTH.read_bytes());q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']).astype(float);V=np.c_[P,np.ones(len(P))];J=access(j,b,a['JOINTS_0']).astype(int);W=access(j,b,a['WEIGHTS_0']).astype(float);N=j['nodes'];jn=j['skins'][0]['joints'];names=[N[i]['name']for i in jn];pa={c:i for i,n in enumerate(N)for c in n.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);rg=np.load('output/shieldman_regions.npz');body=np.setdiff1d(rg['body_idx'],np.r_[rg['handl'],rg['handr']])
origin=np.array([.5446400046348572,1.2720599174499512,.2996099889278412]);normal=unit([.7583500369204348,.6400419707950804,.12349695187948745])
def tracks(A):
 tr={}
 for c in A['channels']:
  s=A['samplers'][c['sampler']];x=access(j,b,s['input']).ravel();y=access(j,b,s['output']);k=c['target']['path'];tr[c['target']['node'],k]=(x,y,Slerp(x,R.from_quat(y))if k=='rotation'and len(x)>1 else None)
 return tr,max(float(x[0][-1])for x in tr.values())
def pose(tr,t):
 G={}
 def f(i):
  if i not in G:
   no=N[i];m=np.eye(4);r=no.get('rotation',[0,0,0,1]);p=no.get('translation',[0,0,0]);
   if (i,'rotation')in tr:
    x,y,s=tr[i,'rotation'];r=s([np.clip(t,x[0],x[-1])]).as_quat()[0]if s else y[0]
   if (i,'translation')in tr:
    x,y,s=tr[i,'translation'];p=[np.interp(t,x,y[:,k])for k in range(y.shape[1])]
   m[:3,:3]=R.from_quat(r).as_matrix()*np.array(no.get('scale',[1,1,1]));m[:3,3]=p;G[i]=(f(pa[i])if i in pa else np.eye(4))@m
  return G[i]
 return np.stack([f(i)for i in jn])@ib
Ai=next(a for a in j['animations']if a['name']=='idle');tr,_=tracks(Ai);M0=pose(tr,.38)[names.index('hand_l')];u0=np.linalg.inv(M0[:3,:3])@np.array([0.,1,0]);up=unit(u0-normal*(normal@u0));right=unit(np.cross(up,normal));basis=np.stack([right,up,normal],axis=1)
outline=np.array([(372,101),(615,207),(614,410),(602,500),(566,602),(498,717),(373,859),(249,732),(185,625),(136,500),(117,408),(116,209)],float);xy=np.c_[(outline[:,0]-372)/250*.325,(480-outline[:,1])/380*.475];eq=ConvexHull(xy).equations
rows=[]
for a in j['animations']:
 tr,dur=tracks(a)
 for t in np.linspace(0,dur,17):
  M=pose(tr,t);mm=M[names.index('hand_l')];p=np.einsum('ni,nijk,nk->nj',W[body],M[J[body]],V[body])[:,:3];p=(p-mm[:3,3])@np.linalg.inv(mm[:3,:3]).T-origin; p=p[np.linalg.norm(p,axis=1)<.66];rows.append((a['name'],float(t),p))
print('total nearby',sum(len(x[2])for x in rows),flush=True)
# broad low-amplitude search around original orientation; preserve outward-facing
# idle direction and grip rigid anchor; offset range limited to 5 cm.
def score(rx,ry,off):
 B=basis@R.from_euler('xy',[rx,ry],degrees=True).as_matrix();nn=B[:,2]
 if (unit(M0[:3,:3]@nn)@np.array([0.,0.,1.]))<.72:return None
 vals=[]
 for c,t,p in rows:
  z=p@nn-off;sel=(z>=-.032)&(z<=.052)
  v=p[sel]@B[:,:2]
  cnt=int(np.count_nonzero(np.all(v@eq[:,:2].T+eq[:,2]<=0,axis=1)))if len(v)else 0
  vals.append(cnt)
 return {'pitch':rx,'yaw':ry,'offset':off,'max':max(vals),'sum':sum(vals),'by_clip':{c:max([v for v,x in zip(vals,rows)if x[0]==c])for c in set(x[0]for x in rows)}}
baseline=score(0,0,.076);xs=[]
for rx in [-20,-10,0,10,20]:
 for ry in [-20,-10,0,10,20]:
  for off in [.076,.096,.116]:
   z=score(rx,ry,off)
   if z is not None:xs.append(z)
best=min(xs,key=lambda x:(x['max'],x['sum'],abs(x['pitch'])+abs(x['yaw'])+100*abs(x['offset']-.076)))
out={'source_git':sha_git(PTH.read_bytes()),'samples':len(rows),'baseline':baseline,'best':best,'candidates':len(xs),'definition':'Body vertex inside projected convex source silhouette and conservative slab in left-hand local frame; excludes both hand geometry, not triangle/physics collision.'}
Path('output/shield_attachment_search.json').write_text(json.dumps(out,indent=2));print(out,flush=True)
