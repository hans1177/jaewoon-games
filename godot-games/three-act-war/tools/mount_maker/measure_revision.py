"""Numerical source-track skin evaluation for tail fall and saddle contact.
Actual input: previous and new generated GLBs. Native engine poses separately tested.
"""
from pathlib import Path
import argparse,json,math,numpy as np
from scipy.spatial.transform import Rotation
from mount_maker import read_glb,access
root=Path(__file__).resolve().parent
parser=argparse.ArgumentParser();parser.add_argument('--previous',type=Path,help='directory containing previous revision GLBs');args=parser.parse_args()
prev=args.previous
now=root/'output'
fractions=[0,.1,.17,.23,.35,.5,.75,.9]
def pose(j,b,anim,frac):
 a=next(x for x in j['animations'] if x['name']==anim)
 channels={}
 for c in a['channels']:
  t=c['target'];s=a['samplers'][c['sampler']];channels[t['node'],t['path']]=access(j,b,s['output'])
 N=len(next(iter(channels.values())));k=round(frac*(N-1))
 global_m={}
 def f(i,parent):
  node=j['nodes'][i];T=np.eye(4)
  T[:3,:3]=Rotation.from_quat(channels.get((i,'rotation'),np.tile(node.get('rotation',[0,0,0,1]),(N,1)))[k]).as_matrix()
  T[:3,3]=channels.get((i,'translation'),np.tile(node.get('translation',[0,0,0]),(N,1)))[k]
  G=parent@T;global_m[i]=G
  for child in node.get('children',[]):f(child,G)
 f(j['scenes'][0]['nodes'][0],np.eye(4))
 ibm=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 return np.array([global_m[id]@inv for id,inv in zip(j['skins'][0]['joints'],ibm)])
def mesh(j,b,name):
 p=next(m for m in j['meshes'] if m['name']==name)['primitives'][0];a=p['attributes'];return (access(j,b,a['POSITION']),access(j,b,a['JOINTS_0']),access(j,b,a['WEIGHTS_0']),access(j,b,p['indices']).reshape(-1,3))
def deform(P,J,W,M):
 P4=np.c_[P,np.ones(len(P))]
 Q=np.zeros((len(P),3))
 for k in range(4):Q+=(np.einsum('nij,nj->ni',M[J[:,k]],P4)[:,:3]*W[:,k,None])
 return Q
def point_tri_dist2(P,T):
 # nearest constrained triangle plane point or closest segment
 A=T[:,0];B=T[:,1];C=T[:,2];u=B-A;v=C-A;w=P[None,:]-A
 n=np.cross(u,v);nn=np.einsum('ni,ni->n',n,n);d=np.einsum('ni,ni->n',n,w)
 dot=lambda x,y:np.einsum('ni,ni->n',x,y)
 uu=dot(u,u);uv=dot(u,v);vv=dot(v,v);wu=dot(w,u);wv=dot(w,v);den=uu*vv-uv*uv
 a=np.divide(wu*vv-wv*uv,den,out=np.zeros_like(den),where=den>1e-14);c=np.divide(wv*uu-wu*uv,den,out=np.zeros_like(den),where=den>1e-14)
 in_tri=(a>=0)&(c>=0)&(a+c<=1)&(nn>1e-14)
 dp=np.divide(d*d,nn,out=np.full_like(d,np.inf),where=in_tri)
 for U,V in [(A,B),(B,C),(C,A)]:
  edge=V-U;length=dot(edge,edge);r=P[None,:]-U;t=np.clip(np.divide(dot(r,edge),length,out=np.zeros_like(length),where=length>1e-14),0,1)
  ds=dot(r-edge*t[:,None],r-edge*t[:,None]);dp=np.minimum(dp,ds)
 return float(np.min(dp))
report={'source_animations':'original GLB channels and skin preserved; actual vertex matrices evaluated at nearest original time key','fractions':fractions,'variants':{}}
# new source_tack order: cloth first 88 verts (7+1)*(10+1), 140 tris, gold trim tubes then saddle top/bottom rows.
# infer actual bottom IDs from normals: source_tack top and bottom rows before side bevel, after gold trim. Gold tube: 11*4 +2 verts each=46*2=92; total 180 initial verts.
cloth_n=88;cloth_faces=140
start=cloth_n+92;rx=6;rz=8
bottom=[start+(iz*2+1)*(rx+1)+ix for iz in range(rz+1) for ix in range(rx+1)]
for role in ['cavalry','knight']:
 rows={}
 for version,folder in ([('previous',prev)] if prev else [])+[('revised',now)]:
  path=folder/(role+'_mount.glb');j,b=read_glb(path.read_bytes());P,J,W,F=mesh(j,b,'source_tack')
  tail=(P[:,2]<-.738)&(P[:,1]<1.525)
  ids=np.where(tail)[0];ys=P[ids,1];tip=ids[ys<=np.quantile(ys,.12)];rootids=ids[ys>=np.quantile(ys,.90)]
  out={}
  for motion in ['idle','walk','run']:
   vals=[];gaps=[]
   for f in fractions:
    D=deform(P,J,W,pose(j,b,motion,f))
    delta=D[tip].mean(0)-D[rootids].mean(0)
    tilt=math.degrees(math.atan2(np.linalg.norm(delta[[0,2]]),max(-delta[1],1e-6)))
    vals.append({'vertical_drop_m':round(float(-delta[1]),5),'rearward_m':round(float(-delta[2]),5),'tilt_deg_from_down':round(tilt,4)})
    if version=='revised':
     T=D[F[:cloth_faces]];ds=np.array([math.sqrt(point_tri_dist2(q,T)) for q in D[bottom]])
     gaps.append({'nearest_cloth_gap_median_m':round(float(np.median(ds)),6),'max_m':round(float(ds.max()),6)})
   out[motion]={'tail':vals,'saddle_underside_to_cloth':gaps}
  rows[version]=out
 report['variants'][role]=rows
(root/'output/revision_metrics.json').write_text(json.dumps(report,indent=2)+'\n')
for role,v in report['variants'].items():
 for version,x in v.items():
  print(role,version,'run .23',x['run']['tail'][3])
  if version=='revised':
   print('saddle median across clips',max(s['nearest_cloth_gap_median_m'] for a in x.values() for s in a['saddle_underside_to_cloth']),'max',max(s['max_m'] for a in x.values() for s in a['saddle_underside_to_cloth']))
