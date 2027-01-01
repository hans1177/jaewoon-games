import sys;sys.path.insert(0,'.')
from source_overlay_search import *
from copy import deepcopy
r=json.loads(pathlib.Path('source-overlay-search.json').read_text());changed=keys;smooth=lambda x:x*x*x*(x*(6*x-15)+10);proof={};corr={};native=[]
for clip in ['shield_guard','shield_2']:
 frames=clips[clip];samples=np.array(r['clips'][clip]['samples']);path=np.array(r['clips'][clip]['weights']);ref=r['clips'][clip]['ref'];rows=[];previous=None;cro=[]
 for k,row in enumerate(frames):
  i=min(len(samples)-2,max(0,int(np.searchsorted(samples,k,side='right')-1)));w=smooth((k-samples[i])/(samples[i+1]-samples[i]));weight=path[i]*(1-w)+path[i+1]*w;p=pose(row);v=overlay(p,ref,k/(len(frames)-1),float(weight))
  assert v is not None,(clip,k);before=measure(p);after=measure(v);assert all(np.array_equal(p[n][i],v[n][i]) for n in names for i in range(3) if n not in changed or i!=1)
  d=max(min(q(v[n][1]).rotation_difference(q(p[n][1])).angle,2*math.pi-q(v[n][1]).rotation_difference(q(p[n][1])).angle) for n in changed);step=max(min(q(v[n][1]).rotation_difference(q(previous[n][1])).angle,2*math.pi-q(v[n][1]).rotation_difference(q(previous[n][1])).angle) for n in changed) if previous else 0;previous=v
  rows.append({'frame':k,'before':before,'after':after,'before_total':sum(before.values()),'after_total':sum(after.values()),'reference':ref,'overlay_weight':float(weight),'max_joint_delta_deg':float(np.degrees(d)),'max_joint_step_deg':float(np.degrees(step))});cro.append({n:v[n][1].tolist() for n in changed});native.append({'clip':clip,'frame':k,'names':changed,'rotations':cro[-1],'expected_shield_world':(world(v)['lowerarm_l']@mount).tolist()})
 proof[clip]=rows;corr[clip]=cro;print(clip,'samples',len(rows),'total',sum(x['before_total'] for x in rows),sum(x['after_total'] for x in rows),'peak',max(x['before_total'] for x in rows),max(x['after_total'] for x in rows),'max_delta',max(x['max_joint_delta_deg'] for x in rows),'body',sum(x['after']['body'] for x in rows),flush=True)
pathlib.Path('source-overlay-verification.json').write_text(json.dumps(proof,indent=2));pathlib.Path('source-overlay-native-poses.json').write_text(json.dumps({'changed_rotations_only':changed,'frames':native,'source_capture_sha':sha(pathlib.Path('../mare-native-review/mare_native_pose_capture.json').read_bytes())},indent=2));assert all(sum(x['after_total'] for x in rows)<sum(x['before_total'] for x in rows) for rows in proof.values())
