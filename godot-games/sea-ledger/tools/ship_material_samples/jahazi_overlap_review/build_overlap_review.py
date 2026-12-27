"""Read-only source role audit for actual full camera; native world matrix measured."""
import json,struct,numpy as np,pathlib,hashlib
root=pathlib.Path(__file__).resolve().parent;b=(root/'fixture'/'jahazi.glb').read_bytes();assert hashlib.sha256(b).hexdigest()=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934';n=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+n]);raw=b[n+28:]
def acc(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];return np.frombuffer(raw,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC3':3,'VEC2':2}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
import copy
old=copy.deepcopy(g);buf=bytearray(raw)
assert g['meshes'][0]['name']=='rowboat_body' and g['meshes'][3]['name']=='jahazi joined curved outer hull planks'
assert g['nodes'][4]['matrix']==[1.24,0,0,0,0,0,1.18,0,0,1.78,0,0,0,0,-.25,1]
p=g['meshes'][0]['primitives'][0];P=acc(p['attributes']['POSITION']);I=acc(p['indices']).reshape(-1,3);t=g['nodes'][0]['translation']
def world(P):return np.stack([-1.78*(P[:,2]+t[2]),1.18*(P[:,1]+t[1])-.25,-1.24*P[:,0]],1)
W=world(P.astype(float));p3=g['meshes'][3]['primitives'][0];Q=acc(p3['attributes']['POSITION']).astype(float);Q=np.stack([-Q[:,1],Q[:,2],-Q[:,0]],1)[acc(p3['indices']).reshape(-1,3)]
def shell(points):
 out=np.full(len(points),np.nan)
 for q in Q:
  side=np.sign(q[:,2].mean())
  if side==0:continue
  A=np.column_stack((q[1,:2]-q[0,:2],q[2,:2]-q[0,:2]))
  if abs(np.linalg.det(A))<1e-9:continue
  ids=np.where((np.sign(points[:,2])==side)&np.all(points[:,:2]>=q[:,:2].min(0)-1e-7,axis=1)&np.all(points[:,:2]<=q[:,:2].max(0)+1e-7,axis=1))[0]
  if not len(ids):continue
  bc=(points[ids,:2]-q[0,:2])@np.linalg.inv(A).T;good=(bc.min(1)>=-1e-7)&(bc.sum(1)<=1+1e-7)
  hits=ids[good];values=np.abs(q[0,2]+bc[good]@(q[1:,2]-q[0,2]));out[hits]=np.fmax(out[hits],values)
 return out
delta=np.abs(W[:,2])-shell(W);changed=delta>.0001
assert changed.sum()>0 and W[changed,0].min()>2.6 and W[changed,1].max()<.65
# Position change limited to actual penetrating vertices. No deletion or global scale.
C=P.copy();target=shell(W[changed])-.003;assert np.min(target)>0
C[changed,0]=(-np.sign(W[changed,2])*target/1.24).astype('<f4')
W2=world(C.astype(float));assert np.array_equal(P[~changed],C[~changed]) and np.array_equal(P[:,1:],C[:,1:])
samples=np.array([(i/8,j/8,1-(i+j)/8) for i in range(9) for j in range(9-i)])
selected=changed[I].any(1);SI=I[selected]
def measure(X):
 points=np.einsum('sc,tcd->tsd',samples,X[SI]).reshape(-1,3);d=np.abs(points[:,2])-shell(points);return {'samples':len(d),'covered':int(np.isfinite(d).sum()),'outside_over_1mm':int((d>.001).sum()),'maximum_outside_m':float(np.nanmax(d))}
before=measure(W);after=measure(W2)
def cross(X):return np.cross(X[I[:,1]]-X[I[:,0]],X[I[:,2]]-X[I[:,0]])
A=cross(W);B=cross(W2);oldarea=np.linalg.norm(A,axis=1);newarea=np.linalg.norm(B,axis=1);newdeg=int(((oldarea>1e-9)&(newarea<=1e-9)).sum());flips=int(((np.einsum('ij,ij->i',A,B)<0)&selected).sum())
offset=len(buf);assert offset%4==0;data=C.astype('<f4').tobytes();buf.extend(data);vi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data),'target':34962});ai=len(g['accessors']);g['accessors'].append({'bufferView':vi,'byteOffset':0,'componentType':5126,'count':len(C),'type':'VEC3','min':C.min(0).astype(float).tolist(),'max':C.max(0).astype(float).tolist()});p['attributes']['POSITION']=ai
assert g['meshes'][1:]==old['meshes'][1:] and g['nodes']==old['nodes'] and g['materials']==old['materials'] and g['images']==old['images'] and p['indices']==old['meshes'][0]['primitives'][0]['indices']
assert all(p['attributes'][k]==old['meshes'][0]['primitives'][0]['attributes'][k] for k in ['NORMAL','TEXCOORD_0']) and buf[:len(raw)]==raw
g['buffers'][0]['byteLength']=len(buf);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+buf;(root/'fixture'/'jahazi_overlap_review.glb').write_bytes(out)
r={'source_sha256':hashlib.sha256(b).hexdigest(),'candidate_sha256':hashlib.sha256(out).hexdigest(),'original_rowboat_vertices':len(P),'original_rowboat_triangles':len(I),'changed_vertices':int(changed.sum()),'affected_triangles':int(selected.sum()),'world_bounds_changed':[W[changed].min(0).tolist(),W[changed].max(0).tolist()],'maximum_inward_displacement_m':float(np.max(np.abs(W2[changed,2]-W[changed,2]))),'before':before,'after':after,'new_degenerate_triangles':newdeg,'triangle_normal_direction_flips':flips,'original_topology_UV_normals_indices_material_images_nodes_preserved':True,'all_other_17_meshes_exact':True,'source_not_overwritten':True,'scope':'appearance-only review copy; no physical or live changes; sampled coverage not analytic guarantee.'};(root/'overlap_geometry_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
