"""Read emitted GLB, actual skin sample at 60Hz (death120Hz)."""
import json,sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
from scipy.spatial import ConvexHull,cKDTree
sys.path.insert(0,'references');sys.path.insert(0,'..')
from undead_maker import read_glb,access,sha_git
p=Path(sys.argv[1] if len(sys.argv)>1 else 'output/kyle_pose_fixed.glb');j,b=read_glb(p.read_bytes());q=j['meshes'][0]['primitives'][0];a=q['attributes'];V=access(j,b,a['POSITION']).astype(float);P=np.c_[V,np.ones(len(V))];J=access(j,b,a['JOINTS_0']).astype(int);W=access(j,b,a['WEIGHTS_0']).astype(float);names=[j['nodes'][i]['name']for i in j['skins'][0]['joints']];N=j['nodes'];jn=j['skins'][0]['joints'];pa={c:i for i,n in enumerate(N)for c in n.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);D=J[np.arange(len(J)),W.argmax(1)]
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
 M=np.stack([f(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],P)[:,:3],M
rg=np.load('output/kyle_regions.npz');body=rg['body_idx'];shield=rg['shield_idx'];sword=rg['sword_idx'];body_clear=np.setdiff1d(body,np.r_[rg['handl'],rg['handr']]);origin=rg['grip_l'];normal=rg['shield_n'];shield_center=rg['shield_c'];old_n=np.array([.7583500369204348,.6400419707950804,.12349695187948745]);lh=names.index('hand_l')
# Source shield local panel basis reconstructed from emitted first front face geometry.
first=rg['f'][np.flatnonzero(rg['tags']=='shield_plate')[0]];Q=V[first]-shield_center;Q-=np.outer(Q@normal,normal);up=Q[np.argmax(np.linalg.norm(Q,axis=1))];up/=np.linalg.norm(up);right=np.cross(up,normal);right/=np.linalg.norm(right);basis=np.stack([right,up,normal],axis=1)
outline=np.array([(372,101),(615,207),(614,410),(602,500),(566,602),(498,717),(373,859),(249,732),(185,625),(136,500),(117,408),(116,209)],float);xy=np.c_[(outline[:,0]-372)/250*.325,(480-outline[:,1])/380*.475];eq=ConvexHull(xy).equations
def intrusion(pp,m,idx):
 q=(pp[idx]-m[:3,3])@np.linalg.inv(m[:3,:3]).T-shield_center;z=q@basis[:,2];sel=(z>=-.032)&(z<=.052);a=q[sel]@basis[:,:2];return int(np.count_nonzero(np.all(a@eq[:,:2].T+eq[:,2]<=0,axis=1)))if len(a)else 0
cape=np.unique(rg['f'][rg['tags']=='waist_cape']);cape_top=cape[V[cape,1]>1.70];torso=np.intersect1d(groups['torso'],np.unique(rg['f'][rg['tags']=='body']));torso=torso[(V[torso,1]>1.45)&(V[torso,1]<1.84)&(abs(V[torso,0])<.30)];res={}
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
  pp,M=sk(tr);row={'t':float(t),'body_floor_mm':float(pp[body,1].min()*1000),'shield_floor_mm':float(pp[shield,1].min()*1000),'sword_floor_mm':float(pp[sword,1].min()*1000),'shield_body_volume_proxy':intrusion(pp,M[lh],body_clear),'shield_left_hand_volume_proxy':intrusion(pp,M[lh],rg['handl']),'mesh_floor_mm':float(pp[:,1].min()*1000),'cape_root_nearest_max_mm':float(cKDTree(pp[torso]).query(pp[cape_top])[0].max()*1000),'shield_grip_nearest_mm':float(cKDTree(pp[rg['handl']]).query(pp[rg['gripidx']])[0].min()*1000),'sword_grip_nearest_mm':float(cKDTree(pp[rg['handr']]).query(pp[sword])[0].min()*1000),'regional_min_mm':{k:float(pp[x,1].min()*1000)for k,x in groups.items()if len(x)},'feet':{},'planted_frame_displacement_mm':{}}
  for s,x in sole.items():
   a=pp[x];lo=float(a[:,1].min()*1000);foot_center=a.mean(0);row['feet'][s]=lo
   row['planted_frame_displacement_mm'][s]=float(np.linalg.norm(foot_center[[0,2]]-prev[s][[0,2]])*1000) if s in prev and prev_y[s]<=15 and lo<=15 else None
   prev[s]=foot_center;prev_y[s]=lo
  rows.append(row)
 res[A['name']]={'rate':rate,'max_angular_deg_s':maxdeg,'min_mesh_mm':min(r['mesh_floor_mm']for r in rows),'min_shield_mm':min(r['shield_floor_mm']for r in rows),'min_sword_mm':min(r['sword_floor_mm']for r in rows),'max_body_volume_proxy':max(r['shield_body_volume_proxy']for r in rows),'max_left_hand_volume_proxy':max(r['shield_left_hand_volume_proxy']for r in rows),'max_cape_root_nearest_mm':max(r['cape_root_nearest_max_mm']for r in rows),'max_shield_grip_nearest_mm':max(r['shield_grip_nearest_mm']for r in rows),'max_sword_grip_nearest_mm':max(r['sword_grip_nearest_mm']for r in rows),'max_contact_step_mm':{s:max([r['planted_frame_displacement_mm'][s]for r in rows if r['planted_frame_displacement_mm'][s] is not None]or[0])for s in sole},'final':rows[-1],'rows':rows}
 print(A['name'],{k:v for k,v in res[A['name']].items()if k!='rows'},flush=True)
Path(sys.argv[2] if len(sys.argv)>2 else 'output/kyle_independent_audit.json').write_text(json.dumps({'git':sha_git(p.read_bytes()),'samples':res,'limit':'Per-region dominant skin groups; torso can include waist attachment; planted displacement proxy based on center of bind low sole vertices, consecutive <=15mm; shield volume proxy in left hand local conservative slab and convex outline, not triangle/physics collision.'},indent=2))
