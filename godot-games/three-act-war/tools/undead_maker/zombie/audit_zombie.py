"""Independent final GLB audit of exact source rig/local channels/hand topology."""
from zombie_maker import *
P=ROOT/'output';j,b=read_glb((P/'zombie.glb').read_bytes());s,sb=read_glb(source('human_m.glb'));a=j['skins'][0];o=s['skins'][0]
assert len(a['joints'])==69 and a['joints']==o['joints'];assert access(j,b,a['inverseBindMatrices']).tobytes()==access(s,sb,o['inverseBindMatrices']).tobytes()
for i in a['joints']:
 for k in ['name','rotation','scale','translation','matrix']:
  assert j['nodes'][i].get(k)==s['nodes'][i].get(k),(i,k)
clips={}
for z in j['animations']:
 old=next(x for x in s['animations'] if x['name']==MOVES[z['name']]);d={(x['target']['node'],x['target']['path']):x for x in z['channels']};n=0
 for x in old['channels']:
  k=(x['target']['node'],x['target']['path'])
  if k[0]>=70:continue
  p=old['samplers'][x['sampler']];q=z['samplers'][d[k]['sampler']]
  for key in ['input','output']:assert access(s,sb,p[key]).tobytes()==access(j,b,q[key]).tobytes(),(z['name'],k,key)
  n+=1
 clips[z['name']]={'exact_local_channels':n,'parent_floor_channels_only':len(z['channels'])-n,'source':MOVES[z['name']]}
# Re-evaluate exact skin/hand mesh selection and verify active vertices and weights.
p=next(m for m in s['meshes'] if m['name']=='body')['primitives'][0];at=p['attributes'];v=access(s,sb,at['POSITION']);J=access(s,sb,at['JOINTS_0']);W=access(s,sb,at['WEIGHTS_0']);f=access(s,sb,p['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)];js=[s['nodes'][i]['name'] for i in o['joints']];arm=np.array([any(t in js[k] for t in ['upperarm','lowerarm','hand_','index_','pinky_','ring_','middle_','thumb_','clavicle']) for k in dom]);sel=f[arm[f].sum(1)>=2];ix=np.unique(sel.ravel());p2=j['meshes'][0]['primitives'][0];a2=p2['attributes'];f2=access(j,b,p2['indices']).reshape(-1,3)
assert v[ix].tobytes()==access(j,b,a2['POSITION'])[:len(ix)].tobytes()
assert J[ix].astype(np.uint16).tobytes()==access(j,b,a2['JOINTS_0'])[:len(ix)].tobytes()
assert W[ix].tobytes()==access(j,b,a2['WEIGHTS_0'])[:len(ix)].tobytes()
sets1={tuple(sorted(q)) for q in np.searchsorted(ix,sel)};sets2={tuple(sorted(q))for q in f2[:len(sel)]};assert sets1==sets2
r={'sha256':hashlib.sha256((P/'zombie.glb').read_bytes()).hexdigest(),'original_69_joint_names_rest_exact':True,'inverse_bind_matrices_exact':True,'source_arm_hand_vertices':len(ix),'source_arm_hand_faces_exact':len(sel),'source_arm_hand_positions_weights_indices_exact':True,'animations':clips,'no_weapon_mesh':len(j['meshes'])==1}
(P/'zombie_source_audit.json').write_text(json.dumps(r,indent=2));print(r)
