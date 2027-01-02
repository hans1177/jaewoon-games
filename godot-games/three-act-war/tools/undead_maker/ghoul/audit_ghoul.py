"""Independent final source/pose proof: exact native Ghoul rig/hand/claws, original motion channels."""
from ghoul_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';j,b=read_glb((P/'ghoul.glb').read_bytes());base,bb=read_glb(source('ghoul.glb'));human,hb=read_glb(source('human_m.glb'));s=j['skins'][0];old=base['skins'][0]
assert s['joints']==old['joints'] and len(s['joints'])==69;assert access(j,b,s['inverseBindMatrices']).tobytes()==access(base,bb,old['inverseBindMatrices']).tobytes()
for i in s['joints']:
 for k in ['name','rotation','scale','translation','matrix']:assert j['nodes'][i].get(k)==base['nodes'][i].get(k),(i,k)
bn={n['name']:i for i,n in enumerate(base['nodes'])};clips={}
for a in j['animations']:
 src=next(x for x in human['animations'] if x['name']==MOVES[a['name']]);dst={(c['target']['node'],c['target']['path']):c for c in a['channels']};nr=0;nt=0
 for c in src['channels']:
  name=human['nodes'][c['target']['node']]['name'];idx=bn.get(name,999);k=c['target']['path']
  if idx>=70:continue
  x=src['samplers'][c['sampler']];y=a['samplers'][dst[idx,k]['sampler']]
  assert access(human,hb,x['input']).tobytes()==access(j,b,y['input']).tobytes()
  vv=access(human,hb,x['output']);got=access(j,b,y['output'])
  if k=='rotation':assert vv.tobytes()==got.tobytes(),(a['name'],name);nr+=1
  elif k=='translation':
   assert name=='pelvis';o=np.array(human['nodes'][c['target']['node']]['translation']);z=np.array(base['nodes'][idx]['translation']);assert np.asarray(z+(vv-o)*1.066,np.float32).tobytes()==got.tobytes();nt+=1
 clips[a['name']]={'source':MOVES[a['name']],'exact_source_rotation_channels':nr,'retargeted_source_pelvis_channels':nt,'ground_parent_channel_count':len(a['channels'])-nr-nt}
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[]
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
a=GAtlas();m=Tagged(a);gp=global_pos(base);B={base['nodes'][i]['name']:k for k,i in enumerate(old['joints'])};pos={base['nodes'][i]['name']:gp[i] for i in old['joints']}
hand=source_arms(m,base,bb,a,B,pos);build_face(m,a,B);legs(m,a,B,pos);clothes(m,a,B,pos);pp,nn,uu,qq,ww,ff,bad=m.arrays();assert bad==0;dg=checker_degenerate_mask(pp,ff);ff=ff[~dg];hand['bits']['checker_weld_degenerate_faces_removed']=int(dg.sum())
p=j['meshes'][0]['primitives'][0];att=p['attributes'];v=access(j,b,att['POSITION']);f=access(j,b,p['indices']).reshape(-1,3);assert v.tobytes()==pp.tobytes() and f.tobytes()==ff.tobytes();assert access(j,b,att['JOINTS_0']).tobytes()==qq.tobytes() and access(j,b,att['WEIGHTS_0']).tobytes()==ww.tobytes()
tags=np.array(m.tags)[~dg];assert len(tags)==len(f);groups={k:np.unique(f[tags==k].ravel()) for k in set(tags)}
# The whole native source hand and claw selections preserve exact positions, weights
# and triangle sets. Reconstruct shape from original only, not from final output.
names=[base['nodes'][i]['name'] for i in old['joints']]
for md,tag in [('body','source_arms_hands'),('bits','source_claws')]:
 p0=next(z for z in base['meshes'] if z['name']==md)['primitives'][0];a0=p0['attributes'];v0=access(base,bb,a0['POSITION']);f0=access(base,bb,p0['indices']).reshape(-1,3);J=access(base,bb,a0['JOINTS_0']);W=access(base,bb,a0['WEIGHTS_0']);dom=J[np.arange(len(J)),W.argmax(1)];mask=np.array([any(t in names[k] for t in ['hand_','index_','pinky_','ring_','middle_','thumb_']) for k in dom]);sel=f0[mask[f0].sum(1)>=2];ix=np.unique(sel.ravel());dst=np.arange(len(ix))+(0 if md=='body' else hand['body']['vertices']);assert np.array_equal(v0[ix],v[dst]);assert np.array_equal(J[ix],qq[dst]);assert np.array_equal(W[ix],ww[dst]);original={tuple(sorted(x))for x in np.searchsorted(ix,sel)};retained={tuple(sorted(x))for x in np.searchsorted(dst,f[tags==tag])};assert retained<=original and len(original-retained)==(int(dg.sum()) if md=='bits' else 0)
# Actual emitted skin sampling, not nominal rest.
namespace={};exec(open(ROOT/'ghoul_ground.py').read().split('wr=Writer(j,b)')[0],namespace)
poses=namespace['poses'];deform=namespace['deform'];tracks=namespace['tracks'];report={};summ={}
for clip in j['animations']:
 tr=tracks(clip);d=max(x[0][-1] for x in tr.values());rows=[];r=[]
 for t in np.linspace(0,d,61):
  V=deform(poses(tr,float(t)));mins={k:float(V[ix,1].min()*1000) for k,ix in groups.items()};wr={}
  for sgn,side in [(1,'l'),(-1,'r')]:
   h=pos['hand_'+side];handids=groups['source_arms_hands'];handids=handids[np.linalg.norm(v[handids]-h,axis=1)<.080];armids=groups['bare_arm_flesh'];armids=armids[np.linalg.norm(v[armids]-h,axis=1)<.095];wr[side]=float(cKDTree(V[handids]).query(V[armids],k=1)[0].min()*1000)
  rows.append({'t':float(t),'minimum_group_y_mm':mins,'wrist_nearest_vertex_mm':wr,'bbox_min':V.min(0).tolist(),'bbox_max':V.max(0).tolist()})
 report[clip['name']]=rows;summ[clip['name']]={'min_group_floor_mm':{k:min(x['minimum_group_y_mm'][k] for x in rows)for k in groups},'max_wrist_nearest_mm':max(max(x['wrist_nearest_vertex_mm'].values()) for x in rows)}
 if clip['name']=='death':
  V=deform(poses(tr,d*.85));summ['death_center_gltf_xyz']=((V.min(0)+V.max(0))/2).tolist()
r={'glb_sha256':hashlib.sha256((P/'ghoul.glb').read_bytes()).hexdigest(),'native_69_source_rest_inverse_bind_exact':True,'source_original_hand_claw_topology_positions_weights_exact':hand,'motion':clips,'group_pose_summary':summ,'pose_samples':report,'wrist_metric_limitation':'nearest evaluated vertices, not signed volume clearance'}
(P/'ghoul_source_pose_audit.json').write_text(json.dumps(r,indent=2));print('source topology',hand,'motions',clips);print('pose summary',summ)
