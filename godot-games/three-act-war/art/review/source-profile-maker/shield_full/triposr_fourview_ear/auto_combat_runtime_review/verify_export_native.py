import sys;sys.path.insert(0,'.')
from final151_geometry import *
import copy
r=json.loads(pathlib.Path('native-final151-poses.json').read_text());name_map={x:i for i,x in enumerate(r['names'])};a=look['mare_walk_run_shield2_phase_guard_thumb_boot_grounded_review'];tracks=[(c['target']['node'],c['target']['path']) for c in a['channels']];assert len(tracks)==49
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
pathlib.Path('native-final151-exact-mesh-proof.json').write_text(json.dumps({'source_sha256':hashlib.sha256(p.read_bytes()).hexdigest() if isinstance(p,pathlib.Path) else '049c1e4d30e6ea9ef4be036bef72196e21b3411fc1bf76c2b39769ee78991127','native_source_key_local_max_error':max(err.values()),'native_pose_samples':len(r['samples']),'render_pose_samples':len(r['render_frames']),'rows':rows},indent=2));assert max(x['plate_pairs'] for x in rows)==0
# This temporary animation is a literal offline capture of the actual native poses, not a replacement controller or production GLB.
jj=copy.deepcopy(j);bb=bytearray(buf);ac=copy.deepcopy(a);ac['name']='native_auto_cycle_capture_only';frames=r['render_frames']
def pack(values,typ):
 v=np.ascontiguousarray(values,dtype='<f4');bb.extend(b'\0'*((-len(bb))%4));vi=len(jj['bufferViews']);jj['bufferViews'].append({'buffer':0,'byteOffset':len(bb),'byteLength':v.nbytes});bb.extend(v.tobytes());i=len(jj['accessors']);jj['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(v),'type':typ});return i
for c in ac['channels']:
 k=(c['target']['node'],c['target']['path']);sm=ac['samplers'][c['sampler']];v=np.array([pose(row['pose'])[k] for row in frames],dtype=np.float32)
 if k[1]=='rotation':
  for i in range(1,len(v)):
   if v[i]@v[i-1]<0:v[i]*=-1
 sm['input']=pack(np.array([row['t'] for row in frames]),'SCALAR');sm['output']=pack(v,'VEC4' if k[1]=='rotation' else 'VEC3')
jj['animations'].append(ac);jj['buffers'][0]['byteLength']=len(bb);z=json.dumps(jj,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out=pathlib.Path('native_auto_cycle_capture_only.glb');out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(bb))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(bb),0x004E4942)+bb);print('PREVIEW_CAPTURE',hashlib.sha256(out.read_bytes()).hexdigest(),flush=True)
