import sys;sys.path.insert(0,'.')
from source69_geometry import *
from copy import deepcopy
r=json.loads(pathlib.Path('source69-arm-search.json').read_text());changed=['upperarm_l','lowerarm_l','hand_l','upperarm_tw_l'];smooth=lambda x:x*x*x*(x*(6*x-15)+10);proof={};corr={};native=[]
for clip in ['shield_guard','shield_2']:
 frames=clips[clip];samples=np.array(r['clips'][clip]['samples']);path=np.array(r['clips'][clip]['selected']);rows=[];previous=None;cro=[]
 for k,row in enumerate(frames):
  i=min(len(samples)-2,max(0,int(np.searchsorted(samples,k,side='right')-1)));w=smooth((k-samples[i])/(samples[i+1]-samples[i]));x,y,z,pole=path[i]*(1-w)+path[i+1]*w;p=pose(row)
  v=p if abs(x)+abs(y)+abs(z)+abs(pole)<1e-10 else solve(p,np.array([x,y,z]),pole)
  assert v is not None,(clip,k);before=measure(p);after=measure(v);assert all(np.array_equal(p[n][i],v[n][i]) for n in names for i in range(3) if n not in changed or i!=1)
  d=max(min(q(v[n][1]).rotation_difference(q(p[n][1])).angle,2*math.pi-q(v[n][1]).rotation_difference(q(p[n][1])).angle) for n in changed);step=max(min(q(v[n][1]).rotation_difference(q(previous[n][1])).angle,2*math.pi-q(v[n][1]).rotation_difference(q(previous[n][1])).angle) for n in changed) if previous else 0;previous=v
  rows.append({'frame':k,'before':before,'after':after,'before_total':sum(before.values()),'after_total':sum(after.values()),'offset':[float(x),float(y),float(z)],'pole_deg':float(pole),'max_joint_delta_deg':float(np.degrees(d)),'max_joint_step_deg':float(np.degrees(step))});cro.append({n:v[n][1].tolist() for n in changed});native.append({'clip':clip,'frame':k,'names':changed,'rotations':cro[-1],'expected_shield_world':(world(v)['lowerarm_l']@mount).tolist()})
 proof[clip]=rows;corr[clip]=cro;print(clip,'samples',len(rows),'total',sum(x['before_total'] for x in rows),sum(x['after_total'] for x in rows),'peak',max(x['before_total'] for x in rows),max(x['after_total'] for x in rows),'max_delta',max(x['max_joint_delta_deg'] for x in rows),'body',sum(x['after']['body'] for x in rows),flush=True)
pathlib.Path('source69-arm-verification.json').write_text(json.dumps(proof,indent=2));pathlib.Path('source69-arm-native-overlays.json').write_text(json.dumps({'changed_rotations_only':changed,'frames':native,'source_capture_sha':sha(pathlib.Path('../mare-native-review/mare_native_pose_capture.json').read_bytes())},indent=2));assert all(sum(x['after_total'] for x in rows)<sum(x['before_total'] for x in rows) for rows in proof.values())
# Offline review-only capture: append a single new pose-capture clip on exact original source-motion capture.
capfile=P/'equipped/native_motion_capture_only.glb';b=capfile.read_bytes();assert sha(b)=='9db3d9d282342095f49074570978aa8e38465e00221a2e7ca825f0a22c15d1d4';g,b0=glb(b);orig=deepcopy(g);bb=bytearray(b0);a=deepcopy(g['animations'][-1]);assert a['name']=='original_bodylayer_actual_capture_view_only';a['name']='source69_arm_clearance_capture_review_only';rows=json.loads((P/'equipped/motion_frames.json').read_text());frames=rows['frames'];assert len(frames)==154
# Existing capture world travel retained. Source correction local rotations taken from 60Hz source frame index.
def pack(v):
 v=np.ascontiguousarray(v,dtype='<f4');bb.extend(b'\0'*((-len(bb))%4));vi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':len(bb),'byteLength':v.nbytes});bb.extend(v.tobytes());i=len(g['accessors']);g['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(v),'type':'VEC4'});return i
for c in a['channels']:
 n=g['nodes'][c['target']['node']]['name'];k=c['target']['path'];sm=a['samplers'][c['sampler']]
 if n not in changed or k!='rotation':continue
 v=acc(orig,b0,sm['output']);assert len(v)==len(frames)
 for i,row in enumerate(frames):
  if row['clip'] in corr:v[i]=corr[row['clip']][row['source_frame']][n]
 for i in range(1,len(v)):
  if v[i]@v[i-1]<0:v[i]*=-1
 sm['output']=pack(v)
for row in frames:
 c=row['clip'];i=row['source_frame'];p=pose(clips[c][i]);p['Root'][0]=p['Root'][0]+np.array(row['root']);m=world(p);baseline=m['lowerarm_l']@mount;assert np.max(np.abs(baseline-np.array(row['props_world_matrices']['shield'])))<1e-5
 if c in corr:
  for n,q0 in corr[c][i].items():p[n][1]=np.array(q0)
  row['props_world_matrices']['shield']=(world(p)['lowerarm_l']@mount).tolist()
rows['capture_only_review']=True;pathlib.Path('corrected_motion_frames.json').write_text(json.dumps(rows,indent=2));g['animations'].append(a);assert g['animations'][:-1]==orig['animations'] and g['nodes']==orig['nodes'] and g['skins']==orig['skins'] and g['meshes']==orig['meshes'] and bb[:len(b0)]==b0;g['buffers'][0]['byteLength']=len(bb);z=json.dumps(g,separators=(',',':'),ensure_ascii=False).encode();z+=b' '*((-len(z))%4);out=pathlib.Path('source69_arm_capture_review.glb');out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(bb))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(bb),0x004E4942)+bb);print('review capture sha',sha(out.read_bytes()),flush=True)
