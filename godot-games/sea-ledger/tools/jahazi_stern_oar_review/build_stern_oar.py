"""Exact Jahazi steering decoration visual blade candidate; no mechanical/gameplay changes."""
import pathlib,hashlib,struct,json,copy,numpy as np
root=pathlib.Path(__file__).resolve().parent;p=root/'fixture';raw=(p/'jahazi.glb').read_bytes();assert hashlib.sha256(raw).hexdigest()=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934';n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);old=copy.deepcopy(g);orig=raw[n+28:];buf=bytearray(orig);m=g['meshes'][14];assert m['name']=='jahazi aft steer oar and horizontal tiller';pr=m['primitives'][0];assert pr['material']==7
D={5126:'<f4',5123:'<u2'};C={'VEC3':3,'SCALAR':1}
def acc(i):
 a=old['accessors'][i];v=old['bufferViews'][a['bufferView']];return np.frombuffer(orig,dtype=D[a['componentType']],count=a['count']*C[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def add(x,typ,comp,target):
 x=np.ascontiguousarray(x,dtype=D[comp]);offset=len(buf);assert offset%4==0;data=x.tobytes();buf.extend(data)
 while len(buf)%4:buf.append(0)
 vi=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data),'target':target});ai=len(g['accessors']);a={'bufferView':vi,'byteOffset':0,'componentType':comp,'count':len(x),'type':typ}
 if typ=='VEC3':a.update(min=x.min(0).astype(float).tolist(),max=x.max(0).astype(float).tolist())
 g['accessors'].append(a);return ai
P=acc(pr['attributes']['POSITION']);I=acc(pr['indices']).reshape(-1,3);assert P.shape==(54,3) and I.shape==(54,3);assert (I[:18]<18).all() and (I[18:]>=18).all()
low=P[:9].astype(float);top=P[9:18].astype(float);B=low.mean(0);A=top.mean(0);d=(B-A)/np.linalg.norm(B-A);u=np.array([1.,0.,0.]);v=np.cross(d,u);v/=np.linalg.norm(v);rad=top-A;assert np.max(np.abs((low-B)-rad))<1e-6;assert abs(np.dot(d,u))<1e-6
# Keep original upper attachment ring and actual contact with tiller at t≈.137/r=.114.
# All changes below the mounted upper t=.24 region. Original axis and lower center retained.
profile=[(0.,1.,1.),(.24,1.,1.),(.36,.52,.52),(.58,.16,.84),(.88,.14,1.01),(1.,.10,.70)]
Q=[]
for t,sx,sy in reversed(profile):
 c=A+(B-A)*t;q=c+(rad@u)[:,None]*u*sx+(rad@v)[:,None]*v*sy
 if t==0.:q=top.copy()
 elif t==.24:q=top+(B-A)*t
 Q.append(q)
Q=np.vstack(Q+[B[None,:],A[None,:]]).astype('<f4');assert np.array_equal(Q[45:54],P[9:18])
F=[]
for j in range(0,45,9):
 for k in range(9):
  a=j+k;c=j+(k+1)%9;F.extend([(a,c,a+9),(c,c+9,a+9)])
for j,center,axis in [(0,54,d),(45,55,-d)]:
 for k in range(9):
  a=j+k;c=j+(k+1)%9;tri=(a,c,center)
  if np.dot(np.cross(Q[c]-Q[a],Q[center]-Q[a]),axis)<0:tri=(c,a,center)
  F.append(tri)
F=np.asarray(F,dtype='<u2');assert len(F)==108 and np.min(np.linalg.norm(np.cross(Q[F[:,1]]-Q[F[:,0]],Q[F[:,2]]-Q[F[:,0]]),axis=1))>1e-8
# Preserve both original tiller side arms (36 triangles) exact source position accessor and index subset.
rest=copy.deepcopy(pr);rest['indices']=add(I[18:].reshape(-1,1),'SCALAR',5123,34963)
mat=copy.deepcopy(g['materials'][7]);mat['name']='Jahazi steering paddle wood visual candidate';mat['pbrMetallicRoughness']['baseColorFactor']=[.41,.27,.13,1.];mi=len(g['materials']);g['materials'].append(mat);m['primitives']=[rest,{'attributes':{'POSITION':add(Q,'VEC3',5126,34962)},'indices':add(F.reshape(-1,1),'SCALAR',5123,34963),'material':mi}]
assert buf[:len(orig)]==orig and g['nodes']==old['nodes'] and g['images']==old['images'] and g['materials'][:-1]==old['materials'] and all(x==old['meshes'][i] for i,x in enumerate(g['meshes']) if i!=14)
g['buffers'][0]['byteLength']=len(buf);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4);out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+buf;(p/'jahazi_oar_review.glb').write_bytes(out)
r={'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(out).hexdigest(),'source_mesh_index':14,'source_mesh_name':m['name'],'source_material_index':7,'old_steering_visual_triangles':18,'new_steering_visual_triangles':108,'new_vertices':56,'original_upper_attachment_9_positions_exact':True,'original_upper_mount_region_t0_to_024_preserved_radius':True,'original_axis_upper_lower_centers':[A.tolist(),B.tolist()],'original_bottom_center_preserved':True,'original_tiller_arms36tri_corner_bytes_exact':True,'original_binary_prefix_all_other_nodes_meshes_images_materials_exact':True,'blade_profile_t_transverse_axis_scales':profile,'original_diameter_m':float(2*np.max(abs(rad@u))),'candidate_lower_blade_transverse_thickness_m':float(2*np.max(abs(rad@u))*.14),'candidate_lower_blade_broad_width_m':float(2*np.max(abs(rad@v))*1.01),'design_limit':'Visual inference: credible flattened wooden steering-paddle silhouette, source original attachment and axis retained, no real mechanical performance/rig/pivot/physics/navigation claim. Original bow HOLD not included.'};(root/'oar_geometry_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
