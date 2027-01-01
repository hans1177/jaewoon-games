"""Restore only three exact original face NORMAL payloads lost to exporter roundtrip."""
import json,struct,hashlib
from pathlib import Path
import numpy as np
P=Path(__file__).parent
def read(p):
 raw=p.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);return raw,j,28+n
def get(j,b,off,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]);cols={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 start=off+v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',cols*dt.itemsize)
 return np.ndarray((a['count'],cols),dtype=dt,buffer=b,offset=start,strides=(stride,dt.itemsize)),start,stride,cols*dt.itemsize
a,j,off=read(P.parent/'stylized_variant_review.glb');b,J,Off=read(P/'hair_refined_review.glb');result=bytearray(b);sha=lambda x:hashlib.sha256(x).hexdigest()
assert sha(a)=='e446a9907ecf106251ebd8fb46513cdcd889dbb3c65393ba81a192aa53f34631'
assert sha(b)==json.loads((P/'refinement_receipt.json').read_text())['output_glb_sha256']
assert j['materials']==J['materials']
allowed=set();proof={}
for name in ['SuperHero_Male','Eyes','Eyebrows']:
 n=next(x for x in j['nodes'] if x['name']==name);N=next(x for x in J['nodes'] if x['name']==name);p=j['meshes'][n['mesh']]['primitives'][0];q=J['meshes'][N['mesh']]['primitives'][0];assert p['attributes'].keys()==q['attributes'].keys()
 audit={}
 for k in p['attributes']:
  x,*_=get(j,a,off,p['attributes'][k]);y,start,stride,width=get(J,result,Off,q['attributes'][k]);assert x.shape==y.shape and x.dtype==y.dtype
  err=float(np.max(np.abs(x-y)))
  if k=='NORMAL':
   for i in range(len(y)):allowed.update(range(start+i*stride,start+i*stride+width))
   y[:]=x
  assert np.array_equal(x,y);audit[k]={'exact_final_payload':True,'pre_restore_max_component_delta':err}
 x,*_=get(j,a,off,p['indices']);y,*_=get(J,result,Off,q['indices']);assert np.array_equal(x,y);audit['indices']={'exact_final_payload':True};proof[name]=audit
changes={i for i,(x,y) in enumerate(zip(b,result)) if x!=y};assert changes and changes<=allowed
path=P/'hair_refined_exact_face_review.glb';path.write_bytes(result)
rec={'status':'EXACT_FACE_SERIALIZATION_REPAIR_REVIEW_HOLD','old_variant_sha256':sha(a),'subdivision_export_sha256':sha(b),'final_sha256':sha(result),'changed_bytes_only_original_face_normals':len(changes),'face_payload_proof':proof,'unchanged_outside_face_normal_bytes':True,'identical_material_json':True,'limits':'Actual original face NORMAL arrays restored after Blender float conversion. Hair subdivision, material, UV, geometry, all other bytes unchanged from initial new GLB.'}
(P/'face_exact_restore_receipt.json').write_text(json.dumps(rec,indent=2)+'\n');print(rec)
