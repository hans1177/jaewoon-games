import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
P=Path(__file__).parent;BASE=P.parent/'triwar-retarget-review/shield.glb'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(BASE)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8'
def load(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
j,b=load(BASE);old=copy.deepcopy(j);buf=bytearray(b)
K={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16};DT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}
def arr(doc,bin,i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];k=K[a['type']];dt=np.dtype(DT[a['componentType']]);assert v.get('byteStride',k*dt.itemsize)==k*dt.itemsize
 return np.frombuffer(bin,dtype=dt,count=a['count']*k,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def put(data,ac,target):
 ac=copy.deepcopy(ac);buf.extend(b'\0'*(-len(buf)%4));ac['bufferView']=len(j['bufferViews']);ac.pop('byteOffset',None);ac['count']=len(data);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':data.nbytes,'target':target});buf.extend(data.tobytes())
 for k,f in [('min',np.min),('max',np.max)]:
  if k in ac:ac[k]=f(data,axis=0).tolist()
 j['accessors'].append(ac);return len(j['accessors'])-1
r={}
for meshid,s,skin in [(4,'L',7),(5,'R',10)]:
 p0=old['meshes'][meshid]['primitives'][0];src,sb=load(P/f'hand.{s}.seated.glb');assert src['nodes'][0].get('translation') is None
 sp=src['meshes'][0]['primitives'][0];atts={}
 for k,i in sp['attributes'].items():atts[k]=put(arr(src,sb,i),src['accessors'][i],34962)
 xyz=arr(src,sb,sp['attributes']['POSITION']);nor=arr(src,sb,sp['attributes']['NORMAL']);count=len(xyz);tri=arr(src,sb,sp['indices']).reshape(-1,3);area=np.linalg.norm(np.cross(xyz[tri[:,1]]-xyz[tri[:,0]],xyz[tri[:,2]]-xyz[tri[:,0]]),axis=1);bad=area<1e-12
 q=np.zeros((count,4),dtype='<u2');q[:,0]=skin;w=np.zeros((count,4),dtype='<f4');w[:,0]=1
 atts['JOINTS_0']=put(q,{'componentType':5123,'type':'VEC4'},34962);atts['WEIGHTS_0']=put(w,{'componentType':5126,'type':'VEC4'},34962)
 p={'attributes':atts,'indices':put(tri[~bad].reshape(-1,1),src['accessors'][sp['indices']],34963),'material':p0['material']};j['meshes'][meshid]['primitives'][0]=p
 r[s]={'old_triangles':old['accessors'][p0['indices']]['count']//3,'new_triangles':int((~bad).sum()),'removed_degenerate':int(bad.sum()),'nonfinite_normal':int((~np.isfinite(nor)).sum()),'new_vertex_count':count,'skin_joint_index':skin,'bounds':[xyz.min(0).tolist(),xyz.max(0).tolist()]}
assert j['nodes']==old['nodes'] and j['skins']==old['skins'] and j['animations']==old['animations'] and j['materials']==old['materials'] and j['images']==old['images'] and bytes(buf[:len(b)])==b
assert all(j['meshes'][i]==old['meshes'][i] for i in range(len(j['meshes'])) if i not in (4,5))
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*(-len(js)%4);buf.extend(b'\0'*(-len(buf)%4));out=P/'shield_hands_v11_seated_assessment.glb';out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
r.update({'base_sha256':sha(BASE),'candidate_sha256':sha(out),'exact_body_skin_animation_source_albedo':True,'original_grip_meshes_exact':True,'status':'HOLD visual and contact assessment pending'})
(P/'merge_seated_receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
