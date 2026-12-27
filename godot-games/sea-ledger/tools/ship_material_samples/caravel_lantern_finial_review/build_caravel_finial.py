"""Shape-only decorative gold caps above clearly isolated stock stern lantern shapes, no material edits."""
from pathlib import Path
import struct,json,numpy as np,copy,hashlib
root=Path(__file__).resolve().parent;src=root/'fixture'/'caravel.glb';b=src.read_bytes()
assert hashlib.sha256(b).hexdigest()=='0be21269c18d81b7de740acc4fc95d3e541dfaa7d596732a75a369a3cdf8506e'
n=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+n]);old=copy.deepcopy(g);raw=b[n+28:];buf=bytearray(raw)
D={5126:'<f4',5123:'<u2',5125:'<u4'};C={'VEC3':3,'VEC2':2,'SCALAR':1}
def acc(i):
 a=old['accessors'][i];v=old['bufferViews'][a['bufferView']];return np.frombuffer(raw,dtype=D[a['componentType']],count=a['count']*C[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def add(x,typ,comp,target):
 x=np.ascontiguousarray(x,dtype=D[comp]);offset=len(buf);assert offset%4==0;data=x.tobytes();buf.extend(data)
 while len(buf)%4:buf.append(0)
 vi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data),'target':target});ai=len(g['accessors']);a={'bufferView':vi,'byteOffset':0,'componentType':comp,'count':len(x),'type':typ}
 if typ=='VEC3':a.update(min=x.min(0).astype(float).tolist(),max=x.max(0).astype(float).tolist())
 g['accessors'].append(a);return ai
m=g['meshes'][19];assert m['name']=='caravel_fittings_gold';p=m['primitives'][0];assert p['material']==13 and set(p['attributes'])=={'POSITION'}
P=acc(p['attributes']['POSITION']);I=acc(p['indices']).reshape(-1,3);assert P.shape==(306,3) and I.shape==(572,3)
assert (I[:28]<16).all() and ((I[28:56]>=16)&(I[28:56]<32)).all() and (I[56:]>=32).all()
W=acc(old['meshes'][18]['primitives'][0]['attributes']['POSITION']);assert np.isclose(W[:,1].max(),7.755)
Q=[];F=[]
for side in range(2):
 low=P[side*16:side*16+8];high=P[side*16+8:side*16+16];assert np.allclose(low[:,1],7.7) and np.allclose(high[:,1],8.25) and np.array_equal(low[:,[0,2]],high[:,[0,2]])
 center=low.mean(0);rad=low-center;assert np.allclose(np.linalg.norm(rad[:,[0,2]],axis=1),.286,atol=1e-5)
 def ring(y,scale):
  out=center+rad*scale;out[:,1]=y;return out
 # exact original lower attachment and same original top height, a restrained
 # shaped finial with collar and rising taper. No added functional parts.
 R=np.vstack([low,ring(7.79,1.0),ring(7.91,.84),ring(8.12,.40),ring(8.25,.19)]).astype('<f4');assert R[:8].tobytes()==low.tobytes()
 t=[];original=I[side*28:(side+1)*28]-side*16
 side_tri=original[:16];bottom=original[16:22];top=original[22:28]
 for j in range(4):t.extend(side_tri+j*8)
 t.extend(bottom);t.extend(top+24);t=np.asarray(t,dtype='<u4')
 assert len(t)==76 and np.min(np.linalg.norm(np.cross(R[t[:,1]]-R[t[:,0]],R[t[:,2]]-R[t[:,0]]),axis=1))>1e-8
 F.append(t+len(Q)*40);Q.append(R)
Q=np.vstack(Q);F=np.vstack(F);assert Q.shape==(80,3) and F.shape==(152,3)
# Original non-target gold parts preserve all authored corner bytes and original POSITION accessor.
remain=copy.deepcopy(p);remain['indices']=add(I[56:].reshape(-1,1),'SCALAR',5125,34963)
finial=copy.deepcopy(p);finial['indices']=add(F.reshape(-1,1),'SCALAR',5125,34963);finial['attributes']['POSITION']=add(Q,'VEC3',5126,34962)
m['primitives']=[remain,finial];assert g['nodes']==old['nodes'] and g['materials']==old['materials'] and g.get('images')==old.get('images') and all(a==old['meshes'][i] for i,a in enumerate(g['meshes']) if i!=19) and buf[:len(raw)]==raw
g['buffers'][0]['byteLength']=len(buf);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+buf;(root/'fixture'/'caravel_finial_review.glb').write_bytes(out)
r={'source_sha256':hashlib.sha256(b).hexdigest(),'candidate_sha256':hashlib.sha256(out).hexdigest(),'source_git_blob':'ca48d571ed495fccd2f5fe4b936987d7ee3b256f','source_mesh_index':19,'name':m['name'],'paired_old_triangles':56,'paired_new_triangles':152,'original_other_gold_triangles':516,'original_other_gold_corner_bytes_exact':True,'original_two_base_ring_positions_exact':16,'material_index_unchanged':13,'source_other_30_meshes_nodes_images_materials_buffer_prefix_exact':True,'source_cap_bottom_y':7.7,'source_cap_top_y':8.25,'source_cap_radius':.286,'new_cap_top_radius':.286*.19,'stock_lantern_like_window_mesh_index':18,'stock_lantern_top_y':7.755,'scope':'Visual decorative cap/finial shape only, not an authenticated historical item or functional mechanical modification. All original other geometry/materials unchanged.'};(root/'finial_geometry_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
