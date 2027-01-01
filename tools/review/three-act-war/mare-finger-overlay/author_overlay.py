"""Original technical relaxed/curl/release overlay on exact existing neutral-hand rig. No Mare digit data."""
import hashlib,json,pathlib,struct,sys,copy,math
import numpy as np
from scipy.spatial.transform import Rotation as R
P=pathlib.Path(sys.argv[1]);O=pathlib.Path(sys.argv[2]);assert not O.exists();raw=P.read_bytes();pin='2fe26ab324f2b39f9033ae5241b48d2b5d5e15d4072ab9b4982c6a18e01a2753';assert hashlib.sha256(raw).hexdigest()==pin
l=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+l]);B=raw[28+l:];old=copy.deepcopy(j);buf=bytearray(B);names={n['name']:i for i,n in enumerate(j['nodes'])};digits=j['skins'][1]['joints'][17:];assert len(digits)==32
curl=next(a for a in j['animations'] if a['name']=='finger_curl_review');assert len(curl['channels'])==30
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];c={'VEC4':4,'SCALAR':1}[a['type']];assert a['componentType']==5126;return np.frombuffer(B,'<f4',count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
# Use measured and previously independently authored hinge axes from exact original technical rig.
axis={}
for ch in curl['channels']:
 i=ch['target']['node'];q=acc(curl['samplers'][ch['sampler']]['output']);rest=R.from_quat(j['nodes'][i]['rotation']);v=(rest.inv()*R.from_quat(q[1])).as_rotvec();assert .05<np.linalg.norm(v)<.8;axis[i]=v
for side in 'LR':
 i=names['finger_palm.'+side];k=names['index.01.'+side];rv=R.from_quat(j['nodes'][k]['rotation']).apply(axis[k]);axis[i]=rv/np.linalg.norm(rv)*math.radians(2.0)
def put(a,ty,limits=False):
 a=np.ascontiguousarray(a,dtype='<f4');buf.extend(b'\0'*(-len(buf)%4));v=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes});buf.extend(a.tobytes());i=len(j['accessors']);ac={'bufferView':v,'componentType':5126,'count':len(a),'type':ty}
 if limits:ac.update(min=a.min(0).tolist(),max=a.max(0).tolist())
 j['accessors'].append(ac);return i
# C2 easing (zero velocity and acceleration at endpoints) and distinct, measured-axis motion. No weapon grip pose.
smooth=lambda x:(lambda t:t*t*t*(10-15*t+6*t*t))(np.clip(x,0,1))
T=np.linspace(0,2.0,121);ti=put(T[:,None],'SCALAR',True);stats={}
for label,sides in [('finger_relaxed_curl_release_both_review','LR'),('finger_relaxed_curl_release_left_review','L'),('finger_relaxed_curl_release_right_review','R')]:
 a={'name':label,'samplers':[],'channels':[]};report={}
 for i in digits:
  name=j['nodes'][i]['name'];side=name[-1]
  if side not in sides:continue
  finger=name.split('.')[0];phase=int(name.split('.')[1]) if finger!='finger_palm' else 0
  delays={'little':.0,'ring':.055,'middle':.105,'index':.165,'thumb':.23,'finger_palm':.0};delay=delays[finger]+max(phase-1,0)*.032+(0.045 if side=='R' and len(sides)==2 else 0)
  f=smooth((T-.12-delay)/.58)*(1-smooth((T-1.06-delay)/.56));assert f[0]==0 and f[-1]==0
  amplitude={'little':.56,'ring':.61,'middle':.65,'index':.58,'thumb':.46,'finger_palm':1.0}[finger]
  q=(R.from_quat(j['nodes'][i]['rotation'])*R.from_rotvec(f[:,None]*axis[i][None,:]*amplitude)).as_quat();q[0]=j['nodes'][i]['rotation'];q[-1]=q[0]
  for k in range(1,len(q)):
   if np.dot(q[k],q[k-1])<0:q[k]*=-1
  o=put(q,'VEC4');n=len(a['samplers']);a['samplers'].append({'input':ti,'output':o,'interpolation':'LINEAR'});a['channels'].append({'sampler':n,'target':{'node':i,'path':'rotation'}})
  report[name]={'delay_s':delay,'peak_deg':float(np.rad2deg(np.linalg.norm(axis[i])*amplitude*f.max())),'peak_time_s':float(T[np.argmax(f)])}
 j['animations'].append(a);stats[label]=report
assert j['animations'][:7]==old['animations'] and bytes(buf[:len(B)])==B and all(j[k]==old[k] for k in ['nodes','skins','meshes','materials','textures','images'])
assert all(c['target']['node'] in digits and c['target']['path']=='rotation' for a in j['animations'][7:] for c in a['channels'])
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*(-len(js)%4);O.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
report={'status':'ORIGINAL_AUTHORED_TECHNICAL_OVERLAY_HOLD','input_sha256':pin,'output_sha256':hashlib.sha256(O.read_bytes()).hexdigest(),'channels':[len(a['channels']) for a in j['animations'][7:]],'frame_samples':121,'duration_s':2.,'original_7_clips_and_bin_prefix_exact':True,'body_geometry_skin_material_nodes_exact':True,'motion_provenance':'original authoring using earlier technical hinge axes; not copied from Mare or mocap','weapon_grip':'HOLD_NO_APPROVED_CONTACT','curves':stats,'native_pending':True,'game_registration':False,'visual_approval':False};O.with_suffix('.json').write_text(json.dumps(report,indent=2));print(report['output_sha256'],report['channels'])
