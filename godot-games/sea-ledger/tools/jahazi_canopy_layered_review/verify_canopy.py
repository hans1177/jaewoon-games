import json,struct,hashlib,pathlib,copy,numpy as np
p=pathlib.Path(__file__).resolve().parent
def read(n):
 b=(p/n).read_bytes();l,t=struct.unpack_from('<II',b,12);return json.loads(b[20:20+l]),b[28+l:],b
a,x,raw=read('original.glb');b,y,new=read('canopy_candidate_v2.glb')
assert y[:len(x)]==x
for k in ['nodes','scenes','scene','animations','skins']:
 assert a.get(k)==b.get(k)
for i,m in enumerate(a['meshes']):
 if i!=15:assert m==b['meshes'][i]
for k in ['accessors','bufferViews','materials','textures','images','samplers']:
 assert a.get(k,[])==b.get(k,[])[:len(a.get(k,[]))]
p0=a['meshes'][15]['primitives'][0];p1=b['meshes'][15]['primitives'][0];assert p1['indices']==p0['indices'] and p1['attributes']['POSITION']==p0['attributes']['POSITION']
def arr(j,B,i):
 t=j['accessors'][i];v=j['bufferViews'][t['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[t['componentType']];n={'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1}[t['type']];return np.frombuffer(B,dtype=dt,count=t['count']*n,offset=v.get('byteOffset',0)+t.get('byteOffset',0)).reshape(-1,n)
rows=[]
for q in b['meshes'][15]['primitives']:
 ix=arr(b,y,q['indices']).reshape(-1,3);pos=arr(b,y,q['attributes']['POSITION'])[ix];uv=arr(b,y,q['attributes']['TEXCOORD_0'])[ix];dx=uv[:,1]-uv[:,0];dy=uv[:,2]-uv[:,0]
 rows.append({'triangles':len(ix),'geometry_degenerate':int(sum(np.linalg.norm(np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0]),axis=1)<1e-9)),'uv_degenerate':int(sum(abs(dx[:,0]*dy[:,1]-dx[:,1]*dy[:,0])<1e-9)),'normal_tangent_max_dot':float(np.max(np.abs(np.sum(arr(b,y,q['attributes']['NORMAL'])*arr(b,y,q['attributes']['TANGENT'])[:,:3],axis=1))))})
r={'old_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(new).hexdigest(),'original_binary_prefix_exact':True,'all_other_mesh_json_exact':len(a['meshes'])-1,'all_nodes_exact':len(a['nodes']),'original_top_accessor_indices_exact':True,'all_existing_materials_images_accessors_exact':True,'target_primitives':rows}
(p/'verify_receipt.json').write_text(json.dumps(r,indent=2));print(r)
