"""Verify native Godot fixture arrays against the exact portable GLB (requires numpy)."""
import struct,json,numpy as np
from pathlib import Path
b=Path('nau_hull_v9b_review.glb').read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);raw=b[28+n:]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];nc={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']];return np.frombuffer(raw,dtype=dt,count=a['count']*nc,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,nc)
nat=json.load(open('native_arrays.json'));lookup={(m['name'],i):p for m in j['meshes'] for i,p in enumerate(m['primitives'])}
out=[]
for x in nat:
 pr=lookup[x['name'],x['surface']];at=pr['attributes'];a=acc(at['POSITION']);A=acc(pr['indices']).reshape(-1,3);b=np.array(x['position'],dtype=np.float32);B=np.array(x['index']).reshape(-1,3)
 assert A.shape==B.shape
 # Godot uses clockwise triangle winding; source glTF is CCW.
 sa=a[A];na=b[B][:,[0,2,1]];pd=np.linalg.norm(sa-na,axis=2);uv=0.;no=0.
 if 'TEXCOORD_0' in at:uv=float(np.max(np.abs(acc(at['TEXCOORD_0'])[A]-np.array(x['uv'],dtype=np.float32)[B][:,[0,2,1]])))
 if 'NORMAL'in at:no=float(np.max(np.linalg.norm(acc(at['NORMAL'])[A]-np.array(x['normal'],dtype=np.float32)[B][:,[0,2,1]],axis=2)))
 assert float(pd.max())<1e-6 and uv==0 and no<.0002
 assert x['basis']==[[1,0,0],[0,1,0],[0,0,1]]
 off=0 if x['name'].startswith('nau mizzen') else -2.491110324859619
 assert abs(x['origin'][2]-off)<1e-6 and x['origin'][:2]==[0,0]
 out.append({'name':x['name'],'surface':x['surface'],'triangles':len(A),'corner_position_max_m':float(pd.max()),'corner_uv_max':uv,'corner_normal_max':no,'source_missing_normal':'NORMAL' not in at,'source_offset_verified':True})
assert len(out)==18 and sum(x['triangles'] for x in out)==21654
report={'engine':'Godot 4.3 official 77dcf97d8','flag':64,'flag_source':'https://github.com/godotengine/godot/blob/4.3-stable/modules/gltf/gltf_document.cpp','triangle_order':'same, expected reversed winding','triangles':21654,'surfaces':18,'corner_position_max_m':max(x['corner_position_max_m'] for x in out),'corner_uv_max':max(x['corner_uv_max'] for x in out),'corner_normal_max':max(x['corner_normal_max'] for x in out),'all_source_offsets_verified':True,'surface_records':out}
json.dump(report,open('native_geometry_receipt.json','w'),indent=2);print(report)
