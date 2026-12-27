"""Exact source-only visual bow ornament taper; no source hull/rig/physical changes."""
import pathlib,hashlib,struct,json,copy,numpy as np
root=pathlib.Path(__file__).resolve().parent; p=root/'fixture';raw=(p/'jahazi.glb').read_bytes();assert hashlib.sha256(raw).hexdigest()=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934';n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);old=copy.deepcopy(g);orig=raw[n+28:];buf=bytearray(orig);m=g['meshes'][9];assert m['name']=='jahazi woven details and high prow carvings';pr=m['primitives'][0];assert pr['material']==11
D={5126:'<f4',5123:'<u2',5125:'<u4'};C={'VEC3':3,'SCALAR':1}
def acc(i):
 a=old['accessors'][i];v=old['bufferViews'][a['bufferView']];return np.frombuffer(orig,dtype=D[a['componentType']],count=a['count']*C[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def add(x,typ,comp,target):
 x=np.ascontiguousarray(x,dtype=D[comp]);offset=len(buf);assert offset%4==0;data=x.tobytes();buf.extend(data)
 while len(buf)%4:buf.append(0)
 vi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data),'target':target});ai=len(g['accessors']);a={'bufferView':vi,'byteOffset':0,'componentType':comp,'count':len(x),'type':typ}
 if typ=='VEC3':a.update(min=x.min(0).astype(float).tolist(),max=x.max(0).astype(float).tolist())
 g['accessors'].append(a);return ai
P=acc(pr['attributes']['POSITION']);I=acc(pr['indices']).reshape(-1,3);assert P.shape==(36,3) and I.shape==(36,3);assert (I[:18]<18).all() and (I[18:]>=18).all();assert (P[:18,1]<0).all() and (P[18:,1]>0).all()
low=P[:9].astype(float);top=P[9:18].astype(float);lo=low.mean(0);hi=top.mean(0);assert np.max(np.abs((low-lo)-(top-hi)))<1e-6;rad=low-lo
# Shape-only bow target derived from exact outer shell boundary: x=±.16,
# y=-3.9, vertical z=.64..2.12. Retain original attachment ring bytes.
# Add a continuous smooth-sided join with near-flush aft edge, not a
# freestanding projectile. No material change, no other source edits.
hp=old['meshes'][3]['primitives'][0];H=acc(hp['attributes']['POSITION'])
edge=H[np.isclose(H[:,1],-3.9)];assert len(edge)==14 and np.allclose(abs(edge[:,0]),.16)
assert np.isclose(edge[:,2].min(),.64) and np.isclose(edge[:,2].max(),2.12)
# Ordered corresponding 9-point rings. The stock oblique root remains exact.
x=rad[:,0]/np.max(np.abs(rad[:,0]));y=rad[:,1]/np.max(np.abs(rad[:,1]))
def ring(z,cy,rx,ry):return np.column_stack([x*rx,cy+y*ry,np.full(9,z)])
R=[low,ring(1.29,-3.91,.185,.13),ring(1.63,-3.92,.185,.12),ring(1.92,-3.92,.18,.10),ring(2.115,-3.915,.175,.085)]
newtop=np.array([0.,-3.915,2.14]);Q=np.vstack(R+[newtop]).astype('<f4')
assert Q[:9].tobytes()==P[:9].tobytes()
F=[]
for j in range(0,36,9):
 for k in range(9):
  a=j+k;c=j+(k+1)%9;F.extend([(a,c,a+9),(c,c+9,a+9)])
for k in range(9):
 a=36+k;c=36+(k+1)%9;tri=(a,c,45)
 if np.cross(Q[c]-Q[a],Q[45]-Q[a])[2]<0:tri=(c,a,45)
 F.append(tri)
F=np.asarray(F,dtype='<u2');assert len(F)==81 and np.min(np.linalg.norm(np.cross(Q[F[:,1]]-Q[F[:,0]],Q[F[:,2]]-Q[F[:,0]]),axis=1))>1e-8
rear=copy.deepcopy(pr);rear['indices']=add(I[18:].reshape(-1,1),'SCALAR',5123,34963)
front={'attributes':{'POSITION':add(Q,'VEC3',5126,34962)},'indices':add(F.reshape(-1,1),'SCALAR',5123,34963),'material':pr['material']}
m['primitives']=[rear,front];assert buf[:len(orig)]==orig and g['nodes']==old['nodes'] and g['images']==old['images'] and g['materials']==old['materials'];assert all(x==old['meshes'][i] for i,x in enumerate(g['meshes']) if i!=9)
g['buffers'][0]['byteLength']=len(buf);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+buf;(p/'jahazi_bow_join_review.glb').write_bytes(out)
r={'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(out).hexdigest(),'source_mesh_index':9,'source_mesh_name':m['name'],'source_material_index':11,'old_front_triangles':18,'new_front_triangles':81,'old_front_vertices':18,'new_front_vertices':46,'new_front_tip_cap_triangles':9,'original_lower_ring_corner_bytes_exact':True,'original_rear_triangles':18,'original_rear_position_indices_bytes_exact':True,'source_buffer_prefix_exact':True,'all_other_original_mesh_nodes_images_materials_exact':True,'original_front_bounds':[P[:18].min(0).tolist(),P[:18].max(0).tolist()],'candidate_front_bounds':[Q.min(0).tolist(),Q.max(0).tolist()],'original_top_ring_center':hi.tolist(),'new_tip_center':newtop.tolist(),'protrusion_from_hull_bow_original_m':float(-3.9-P[:18,1].min()),'protrusion_from_hull_bow_candidate_m':float(-3.9-Q[:,1].min()),'bottom_ring_unchanged':True,'design_limit':'Visual-only continuous near-flush bow cover inferred from exact source shell edge; original root, rear component, material11, other meshes, rig/collision/physics/game untouched. No historical identification or structural engineering claim.'};(root/'bow_join_geometry_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
