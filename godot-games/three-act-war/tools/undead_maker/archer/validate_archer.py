"""Independent role checks, reads exact source and built asset; no game registration."""
import sys,json,hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from scipy.spatial import cKDTree
from archer_source import GIT_ARCHER
from bone_archer_maker import MAPPING
root=Path(__file__).resolve().parent
p=root/'output/bone_archer.glb';j,b=read_glb(p.read_bytes());base,bb=read_glb((root/'input/skeleton_pirate.glb').read_bytes());src,sb=read_glb((root/'input/human_m.glb').read_bytes())
r=json.loads((root/'output/bone_archer_receipt.json').read_text())
assert j['nodes'][:70]==base['nodes'][:70] or all({k:v for k,v in a.items() if k!='children'}=={k:v for k,v in c.items() if k!='children'} for a,c in zip(j['nodes'][:70],base['nodes'][:70]))
assert j['skins']==base['skins'];assert np.array_equal(access(j,b,j['skins'][0]['inverseBindMatrices']),access(base,bb,base['skins'][0]['inverseBindMatrices']))
assert len(j['images'])==len(j['materials'])==1
m=j['meshes'][0]['primitives'][0];P=access(j,b,m['attributes']['POSITION']);N=access(j,b,m['attributes']['NORMAL']);U=access(j,b,m['attributes']['TEXCOORD_0']);J=access(j,b,m['attributes']['JOINTS_0']);W=access(j,b,m['attributes']['WEIGHTS_0']);F=access(j,b,m['indices']).reshape(-1,3)
assert np.isfinite(P).all() and np.isfinite(N).all() and np.isfinite(U).all();assert np.max(abs(W.sum(1)-1))<1e-5
joint_nodes=j['skins'][0]['joints'];names={n['name']:i for i,n in enumerate(j['nodes'])};bn={j['nodes'][k]['name']:i for i,k in enumerate(joint_nodes)}
bind=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
parents={k:i for i,n in enumerate(j['nodes']) for k in n.get('children',[])}
first=sum(v for k,v in r['body_triangles'].items() if k!='prop')
bowids=np.unique(F[first:first+360].ravel());bodyids=np.unique(F[:first].ravel());dom=J[np.arange(len(J)),W.argmax(1)]
intentional={bn['hand_l']}|{v for k,v in bn.items() if k.endswith('_l') and k.split('_')[0] in ['index','middle','ring','pinky','thumb']}
handids=bodyids[np.isin(dom[bodyids],list(intentional))];otherids=bodyids[~np.isin(dom[bodyids],list(intentional))]
def motion(ani):
 source=next(a for a in src['animations'] if a['name']==MAPPING[ani['name']]);smap={(src['nodes'][c['target']['node']]['name'],c['target']['path']):source['samplers'][c['sampler']] for c in source['channels']}
 tracks={};keys=0
 for c in ani['channels']:
  n=j['nodes'][c['target']['node']]['name'];path=c['target']['path'];sp=ani['samplers'][c['sampler']];t=access(j,b,sp['input']).ravel();v=access(j,b,sp['output']);tracks[n,path]=(t,v)
  if (n,path) in smap:
   ss=smap[n,path];assert np.array_equal(t,access(src,sb,ss['input']).ravel())
   if path=='rotation':assert np.array_equal(v,access(src,sb,ss['output']));keys+=len(t)
 duration=max(t.max() for t,v in tracks.values());ts=np.unique(np.r_[np.linspace(0,duration,32),[.62,1.05,1.75] if ani['name']=='fire' else []]);minimum=[];grip=[];strings=[];nock=[]
 def interp(k,t,default):
  if k not in tracks:return default
  times,val=tracks[k];t=np.clip(t,times[0],times[-1])
  return Slerp(times,Rotation.from_quat(val))([t]).as_quat()[0] if k[1]=='rotation' else np.array([np.interp(t,times,val[:,q]) for q in range(val.shape[1])])
 for t in ts:
  G={}
  for i,n in enumerate(j['nodes'][:70]):
   M=np.eye(4);nm=n['name'];M[:3,:3]=Rotation.from_quat(interp((nm,'rotation'),t,[0,0,0,1])).as_matrix();M[:3,3]=interp((nm,'translation'),t,n.get('translation',[0,0,0]));G[i]=G[parents[i]]@M if i in parents else M
  mats=np.stack([G[k]@bind[q] for q,k in enumerate(joint_nodes)])
  v=(np.einsum('vjik,vk->vji',mats[J],np.c_[P,np.ones(len(P))])*W[:,:,None]).sum(1)[:,:3]
  nearest=cKDTree(v[otherids]).query(v[bowids])[0];minimum.append(float(nearest.min()));grip.append(float(cKDTree(v[handids]).query(v[bowids])[0].min()))
  def endpoints(n):
   a=interp((n,'translation'),t,[0,0,0]);q=interp((n,'rotation'),t,[0,0,0,1]);scale=interp((n,'scale'),t,[1,1,1]);return a,a+Rotation.from_quat(q).apply([0,scale[1],0])
  a,c=endpoints('bowstring_upper');d,e=endpoints('bowstring_lower');strings.append(float(np.linalg.norm(c-d)))
  if ani['name']=='fire' and 1.05<=t<=1.70:
   R=(G[names['index_02_r']][:3,3]+G[names['middle_02_r']][:3,3])/2;ar=interp(('nocked_arrow','translation'),t,[0,0,0]);nock.append(float(np.linalg.norm(ar-R)))
 return {'rotation_keys_exact':keys,'samples':len(ts),'bow_other_body_nearest_vertex_min_mm':min(minimum)*1000,'samples_bow_other_body_under_3mm':sum(x<.003 for x in minimum),'bow_left_hand_nearest_vertex_min_max_mm':[min(grip)*1000,max(grip)*1000],'string_segment_endpoint_gap_max_mm':max(strings)*1000,'full_draw_nock_error_max_mm':max(nock,default=0)*1000,'note':'nearest-vertex screening is not triangle intersection proof; visual HOLD where needed'}
res={'bones_v7_unchanged':sha_git((root/'baseline/bones.glb').read_bytes())=='12f763b641b0d9d56e46a0520729f049c26d8adc','skeleton_rest_and_inverse_bind_exact':True,'rotation_tracks':{a['name']:motion(a) for a in j['animations']},'material':1,'images':1,'triangle_count':r['triangle_count'],'glb_sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
(root/'output/bone_archer_exact_qa.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
