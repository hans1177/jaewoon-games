"""Independent emitted GLB 60Hz regional sampling including source exact key verification."""
import numpy as np,json
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation
from elysia_maker import read_glb,access,get_tracks,at,R
j,b=read_glb((R/'output/elysia.glb').read_bytes());js,bs=read_glb((R/'input/human_f.glb').read_bytes())
z=np.load(R/'output/elysia_regions.npz');A=j['meshes'][0]['primitives'][0]['attributes'];p=access(j,b,A['POSITION']);J=access(j,b,A['JOINTS_0']).astype(int);W=access(j,b,A['WEIGHTS_0']);IBM=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
f=z['f'];tags=z['tags'];rootidx=np.unique(f[np.isin(tags,['closed_coat'])].ravel());rootidx=rootidx[p[rootidx,1]>.96];torso=np.unique(f[np.isin(tags,['torso_armor','waist_root'])].ravel());parent={c:i for i,n in enumerate(j['nodes'])for c in n.get('children',[])}
names={'idle':'idle','walk':'walk','run':'run','attack':'give','hit':'hit','death':'die_back','block':'block'};result={};ids={n['name']:i for i,n in enumerate(j['nodes']) if 'name' in n}
for name,srcname in names.items():
 a,d,dur=get_tracks(j,b,name);_,sd,_=get_tracks(js,bs,srcname);exact=all(k in d and all(np.array_equal(x,y)for x,y in zip(d[k][:2],v[:2]))for k,v in sd.items());rows=[]
 for t in np.linspace(0,dur,int(np.ceil(dur*60))+1):
  G={}
  def fk(i):
   if i not in G:
    no=j['nodes'][i];m=np.eye(4);m[:3,:3]=Rotation.from_quat(at(d,(i,'rotation'),t,no.get('rotation',[0,0,0,1]))).as_matrix();m[:3,3]=at(d,(i,'translation'),t,no.get('translation',[0,0,0]));G[i]=(fk(parent[i])if i in parent else np.eye(4))@m
   return G[i]
  M=np.array([fk(i)for i in j['skins'][0]['joints']])@IBM
  pp=np.einsum('nvij,nj->nvi',M[J],np.c_[p,np.ones(len(p))]);q=(pp*W[:,:,None]).sum(1)[:,:3]
  wr=[]
  for side in ['l','r']:
   v=fk(ids['hand_'+side])[:3,3]-fk(ids['lowerarm_'+side])[:3,3];u=np.mean([fk(ids[f+'_01_'+side])[:3,3]for f in ['index','middle','ring','pinky']],0)-fk(ids['hand_'+side])[:3,3]
   wr.append(float(np.degrees(np.arccos(np.clip(np.dot(v,u)/(np.linalg.norm(v)*np.linalg.norm(u)),-1,1)))))
  rows.append([float(q[z[k],1].min()*1000)for k in ['bodyidx','footidx','coatidx']]+[float(np.max(cKDTree(q[torso]).query(q[rootidx])[0])*1000)]+wr)
 r=np.array(rows);cols=['body_floor','feet_floor','coat_floor','coat_root_max_nearest'];result[name]={'source_keys_exact':exact,'samples':len(rows),'mm':{k:{'min':float(r[:,i].min()),'max':float(r[:,i].max())}for i,k in enumerate(cols)},'wrist_bend_deg':{side:{'min':float(r[:,i+4].min()),'max':float(r[:,i+4].max())}for i,side in enumerate(['left','right'])}}
 print(name,result[name],flush=True)
(R/'output/elysia_pose_audit.json').write_text(json.dumps({'hz':60,'scope':'emitted GLB weighted world-space surface vertices; nearest vertex proxy not signed collision; wrist angle forearm direction to mean knuckle direction, twist excluded; no weapon/grip','clips':result},indent=2))
