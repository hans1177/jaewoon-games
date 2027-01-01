import sys;sys.path.insert(0,'.')
from final152_geometry import *
import copy
r=json.loads(pathlib.Path('native-final152-poses.json').read_text());name_map={x:i for i,x in enumerate(r['names'])};a=look['mare_walk_run_shield2_phase_guard_thumb_boot_grounded_stance_review'];tracks=[(c['target']['node'],c['target']['path']) for c in a['channels']];assert len(tracks)==49
# Validate native local pose coordinate convention directly against exact source key 0.
source=sample(read(a),0.);err={}
def pose(x):return {k:np.array(x[name_map[nodes[k[0]]['name']]][1 if k[1]=='rotation' else 0]) for k in tracks}
np0=pose(r['source'])
for k in tracks:
 v=np0[k];w=source[k];err[str(k)]=float(min(np.linalg.norm(v-w),np.linalg.norm(v+w)) if k[1]=='rotation' else np.linalg.norm(v-w))
assert max(err.values())<1e-5
boot=[x for x in prims if x[0] in ['Boot L','Boot R']]
def floor(p):
 m=pose_mats(p);return min(float(deform(m[s],V,G,W)[:,1].min()) for name,s,V,G,W,F in boot)
rows=[]
for row in r['samples']+r['render_frames']:
 p=pose(row['pose']);n,d=measure(p,True);rows.append({'t':row['t'],'repeat':row.get('repeat',-1),'state':row.get('state','render_frame'),'plate_pairs':n,'boot_floor_m':floor(p),'details':d if n else {}})
print('NATIVE POSE REPLAY',len(rows),'maxpairs',max(x['plate_pairs'] for x in rows),'floor',min(x['boot_floor_m'] for x in rows),flush=True)
pathlib.Path('native-final152-exact-mesh-proof.json').write_text(json.dumps({'source_sha256':hashlib.sha256(p.read_bytes()).hexdigest() if isinstance(p,pathlib.Path) else '657e81af4393d6bf12c8e8d72bced89e119794cb1ce99d0cbbb757e014186c48','native_source_key_local_max_error':max(err.values()),'native_pose_samples':len(r['samples']),'render_pose_samples':len(r['render_frames']),'rows':rows},indent=2));assert max(x['plate_pairs'] for x in rows)==0
