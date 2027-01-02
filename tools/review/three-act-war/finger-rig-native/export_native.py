"""Exact append of separate neutral-hand skin and reviewed digit joints to V10 GLB."""
import json,struct,copy,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
P=Path(__file__).parent;BASE=P.parent/'triwar-retarget-review/shield.glb';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(BASE)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8'
d=json.loads((P.parent/'finger-rig-review/neutral_finger_authoring.json').read_text());profile=json.loads((P/'blender_finger_export_profile.json').read_text());assert len(profile['joints'])==32 and profile['source_blend_sha256']=='328ea95053c967bbda355a24e5a3aabe0dff2eb650d09e087604d8db8eaa87f0'
def glb(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
old,raw=glb(BASE);j=copy.deepcopy(old);buf=bytearray(raw)
def put(a,ty,ct,target=None,limits=False):
 a=np.ascontiguousarray(a);buf.extend(b'\0'*(-len(buf)%4));i=len(j['bufferViews']);v={'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes}
 if target:v['target']=target
 j['bufferViews'].append(v);buf.extend(a.tobytes())
 ac={'bufferView':i,'componentType':ct,'count':len(a),'type':ty}
 if limits:ac.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
 j['accessors'].append(ac);return len(j['accessors'])-1
def read_acc(doc,bin,i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];k={'MAT4':16,'VEC3':3,'VEC4':4,'SCALAR':1}[a['type']];dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]
 return np.frombuffer(bin,dt,count=a['count']*k,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def matrix(n):
 if 'matrix' in n:return np.array(n['matrix']).reshape(4,4).T
 m=np.eye(4);m[:3,:3]=R.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0]);return m
def decompose(m):
 U,z,Vt=np.linalg.svd(m[:3,:3]);rot=U@Vt;assert np.linalg.det(rot)>.99999
 scale=np.diag(rot.T@m[:3,:3]);assert np.max(abs(m[:3,:3]-rot@np.diag(scale)))<2e-6
 return {'translation':m[:3,3].tolist(),'rotation':R.from_matrix(rot).as_quat().tolist(),'scale':scale.tolist()}
parents={k:i for i,n in enumerate(old['nodes']) for k in n.get('children',[])}
def globalmat(i):
 m=matrix(j['nodes'][i]);return globalmat(parents[i])@m if i in parents else m
names={n['name']:i for i,n in enumerate(old['nodes'])}
bodyjoints=old['skins'][0]['joints'];newjoints=[];restqs={};resterrors=[]
for name,b in profile['joints'].items():
 parent=names[b['parent']];world=np.array(b['rest_world_y_up']);local=np.linalg.inv(globalmat(parent))@world
 node={'name':name,**decompose(local)};idx=len(j['nodes']);j['nodes'].append(node);j['nodes'][parent].setdefault('children',[]).append(idx);parents[idx]=parent;names[name]=idx;newjoints.append(idx);restqs[name]=np.array(node['rotation']);resterrors.append(float(np.max(abs(globalmat(idx)-world))))
assert max(resterrors)<2e-6
oldib=read_acc(old,raw,old['skins'][0]['inverseBindMatrices']);assert len(oldib)==17
newib=np.array([np.linalg.inv(globalmat(i)).T.flatten() for i in newjoints],'<f4')
ib=put(np.vstack([oldib,newib]),'MAT4',5126)
newskin={'joints':bodyjoints+newjoints,'inverseBindMatrices':ib,'name':'NeutralFingerReview49'}
j['skins'].append(newskin);si=len(j['skins'])-1;lookup={j['nodes'][i]['name']:k for k,i in enumerate(newskin['joints'])}
j['materials'].append({'name':'Neutral CC0 hand technical scaffold only','doubleSided':True,'pbrMetallicRoughness':{'baseColorFactor':[.50,.50,.50,1],'metallicFactor':0,'roughnessFactor':.85}})
mid=len(j['materials'])-1
for s,p in d.items():
 v=np.array(p['vertices'],np.float32)[:,[0,2,1]]*[1,1,-1];v=v.astype('<f4');faces=[(f[0],f[k],f[k+1]) for f in p['faces'] for k in range(1,len(f)-1)];f=np.array(faces,'<u4')
 q=v[f];nf=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]);normal=np.zeros_like(v)
 for k in range(3):np.add.at(normal,f[:,k],nf)
 normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-9)
 jo=np.zeros((len(v),4),'<u2');we=np.zeros((len(v),4),'<f4')
 for i,row in enumerate(p['weights']):
  for k,(name,value) in enumerate(row.items()):jo[i,k]=lookup[name];we[i,k]=value
 assert np.max(abs(we.sum(1)-1))<2e-7 and np.isfinite(normal).all()
 at={'POSITION':put(v,'VEC3',5126,34962,True),'NORMAL':put(normal.astype('<f4'),'VEC3',5126,34962),'JOINTS_0':put(jo,'VEC4',5123,34962),'WEIGHTS_0':put(we,'VEC4',5126,34962)}
 mesh={'name':'CC0 neutral finger review.'+s,'primitives':[{'attributes':at,'indices':put(f.reshape(-1,1),'SCALAR',5125,34963),'material':mid}]};mi=len(j['meshes']);j['meshes'].append(mesh)
 ni=len(j['nodes']);j['nodes'].append({'name':mesh['name'],'mesh':mi,'skin':si});j['nodes'][names['ShieldRig']]['children'].append(ni)
times=np.array([[0],[11/24],[23/24]],'<f4');ti=put(times,'SCALAR',5126,limits=True)
for action,filter_ in [('finger_curl_review',lambda n:not n.startswith('finger_palm.')),('finger_index_left_review',lambda n:n.startswith('index.') and n.endswith('.L'))]:
 anim={'name':action,'samplers':[],'channels':[]}
 for name,b in profile['joints'].items():
  if not filter_(name):continue
  qs=(R.from_quat(restqs[name])*R.from_quat(b['basis_quaternions_xyzw'])).as_quat()
  for k in range(1,len(qs)):
   if qs[k-1]@qs[k]<0:qs[k]*=-1
  out=put(qs.astype('<f4'),'VEC4',5126);n=len(anim['samplers']);anim['samplers'].append({'input':ti,'output':out,'interpolation':'LINEAR'});anim['channels'].append({'sampler':n,'target':{'node':names[name],'path':'rotation'}})
 j['animations'].append(anim)
assert j['skins'][0]==old['skins'][0] and j['animations'][:5]==old['animations'] and j['meshes'][:31]==old['meshes'] and j['accessors'][:len(old['accessors'])]==old['accessors'] and bytes(buf[:len(raw)])==raw
for i,b in enumerate(old['nodes']):
 n=copy.deepcopy(j['nodes'][i]);n.pop('children',None);bb=copy.deepcopy(b);bb.pop('children',None);assert n==bb
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*(-len(js)%4);buf.extend(b'\0'*(-len(buf)%4));dest=P/'finger_native_scaffold.glb';dest.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
report={'status':'TECHNICAL_SCAFFOLD_ONLY','source_glb_sha256':sha(BASE),'output_sha256':sha(dest),'source_blend_profile_sha256':sha(P/'blender_finger_export_profile.json'),'original_nodes_transforms_and_skin0_exact':True,'original_body_mesh_accessors_and_animations_exact':True,'original_bin_prefix_exact':True,'body_joints':17,'new_finger_joints':32,'neutral_skin_joints':49,'new_rest_matrix_max_delta':max(resterrors),'curl_channels':len(j['animations'][-2]['channels']),'independent_index_channels':len(j['animations'][-1]['channels']),'native_pending':True,'game_registration':False,'visual_approval':False}
(P/'export_receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))

