"""Read emitted GLB, actual skin sample at 60Hz (death120Hz)."""
import json,sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
sys.path.insert(0,'references');sys.path.insert(0,'..')
from undead_maker import read_glb,access,sha_git
p=Path('output/paladin.glb');j,b=read_glb(p.read_bytes());q=j['meshes'][0]['primitives'][0];a=q['attributes'];V=access(j,b,a['POSITION']).astype(float);P=np.c_[V,np.ones(len(V))];J=access(j,b,a['JOINTS_0']).astype(int);W=access(j,b,a['WEIGHTS_0']).astype(float);names=[j['nodes'][i]['name']for i in j['skins'][0]['joints']];N=j['nodes'];jn=j['skins'][0]['joints'];pa={c:i for i,n in enumerate(N)for c in n.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);D=J[np.arange(len(J)),W.argmax(1)]
def group(ns):return np.flatnonzero(np.isin(D,[names.index(n)for n in ns if n in names]))
feet={s:group(['foot_'+s,'ball_'+s])for s in 'lr'}
sole={s:x[V[x,1]<.055]for s,x in feet.items()}
groups={'head':group(['head']),'torso':group(['spine_01','spine_02','spine_03','pelvis']),'cloth':group([x for x in names if x.startswith('tab_')]),'knee':group([x for x in names if x.startswith('calf_')]),'leg':group([x for x in names if x.startswith('thigh_')]),'hands':group([x for x in names if any(k in x for k in ('hand','index','middle','ring','thumb','pinky'))])}
def sk(tr):
 G={}
 def f(i):
  if i not in G:
   n=N[i];m=np.eye(4);m[:3,:3]=tr.get((i,'rotation'),R.from_quat(n.get('rotation',[0,0,0,1])).as_matrix())*tr.get((i,'scale'),n.get('scale',[1,1,1]));m[:3,3]=tr.get((i,'translation'),n.get('translation',[0,0,0]));G[i]=(f(pa[i])if i in pa else np.eye(4))@m
  return G[i]
 M=np.stack([f(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],P)[:,:3]
res={}
for A in j['animations']:
 tracks=[]
 for c in A['channels']:
  z=A['samplers'][c['sampler']];x=access(j,b,z['input']).ravel();y=access(j,b,z['output']);k=c['target']['path'];tracks.append((c['target']['node'],k,x,y,Slerp(x,R.from_quat(y))if k=='rotation'and len(x)>1 else None))
 dur=max(float(x[-1])for _,_,x,_,_ in tracks);rate=120 if A['name']=='death'else 60;T=np.linspace(0,dur,int(round(dur*rate))+1);rows=[];prev={};prev_y={};maxdeg=0
 for i,k,x,y,s in tracks:
  if s:
   z=s(np.clip(T,x[0],x[-1]));d=np.degrees((z[:-1].inv()*z[1:]).magnitude());maxdeg=max(maxdeg,float((d/np.diff(T)).max()))
 for t in T:
  tr={}
  for i,k,x,y,s in tracks:
   tt=np.clip(t,x[0],x[-1]);tr[i,k]=s([tt]).as_matrix()[0]if s else np.array([np.interp(tt,x,y[:,c])for c in range(y.shape[1])])
  pp=sk(tr);row={'t':float(t),'mesh_floor_mm':float(pp[:,1].min()*1000),'regional_min_mm':{k:float(pp[x,1].min()*1000)for k,x in groups.items()if len(x)},'feet':{},'planted_frame_displacement_mm':{}}
  for s,x in sole.items():
   a=pp[x];lo=float(a[:,1].min()*1000);center=a.mean(0);row['feet'][s]=lo
   row['planted_frame_displacement_mm'][s]=float(np.linalg.norm(center[[0,2]]-prev[s][[0,2]])*1000) if s in prev and prev_y[s]<=15 and lo<=15 else None
   prev[s]=center;prev_y[s]=lo
  rows.append(row)
 res[A['name']]={'rate':rate,'max_angular_deg_s':maxdeg,'min_mesh_mm':min(r['mesh_floor_mm']for r in rows),'max_contact_step_mm':{s:max([r['planted_frame_displacement_mm'][s]for r in rows if r['planted_frame_displacement_mm'][s] is not None]or[0])for s in sole},'final':rows[-1],'rows':rows}
 print(A['name'],{k:v for k,v in res[A['name']].items()if k!='rows'},flush=True)
Path('output/paladin_independent_audit.json').write_text(json.dumps({'git':sha_git(p.read_bytes()),'samples':res,'limit':'Per-region dominant skin groups; torso can include waist attachment; planted displacement proxy based on center of bind low sole vertices, consecutive <=15mm; no physics approval.'},indent=2))
