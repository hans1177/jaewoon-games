"""Path-pinned private candidate; no original geometry/UV/material edits."""
import hashlib,json,struct, pathlib,copy
import numpy as np
SOURCE=pathlib.Path('nau_v7m_review.glb')
OUTPUT=pathlib.Path('nau_hull_v9b_review.glb')
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()=='4852d26e04c983cf515f42e3b932b31473ba32562e2f40a9022d9d64a744b313'
raw=SOURCE.read_bytes(); jlen=struct.unpack_from('<I',raw,12)[0]
g=json.loads(raw[20:20+jlen]); bin_len=struct.unpack_from('<I',raw,20+jlen)[0]; oldbin=raw[28+jlen:28+jlen+bin_len]
outbin=bytearray(oldbin)
original_doc=copy.deepcopy(g)
D={5126:'<f4',5123:'<u2',5125:'<u4'}
C={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def read(doc,data,i):
 a=doc['accessors'][i]; v=doc['bufferViews'][a['bufferView']]
 assert not v.get('byteStride') and not a.get('sparse')
 p=v.get('byteOffset',0)+a.get('byteOffset',0)
 return np.frombuffer(data,dtype=D[a['componentType']],count=a['count']*C[a['type']],offset=p).reshape(-1,C[a['type']])
def add(arr,typ,comptype,target):
 arr=np.ascontiguousarray(arr,dtype=D[comptype]); offset=len(outbin)
 assert offset%4==0
 b=arr.tobytes();outbin.extend(b)
 while len(outbin)%4:outbin.append(0)
 v=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(b),'target':target})
 a=len(g['accessors']);rec={'bufferView':v,'componentType':comptype,'count':arr.shape[0],'type':typ,'byteOffset':0}
 if target==34962 and typ=='VEC3':
  rec['min']=arr.min(0).astype(float).tolist();rec['max']=arr.max(0).astype(float).tolist()
 g['accessors'].append(rec);return a
def connectivity(q,I):
 _,inv=np.unique(q,axis=0,return_inverse=True);parent=np.arange(inv.max()+1)
 def find(x):
  while parent[x]!=x:x=parent[x]
  return x
 def union(x,y):
  a,b=find(x),find(y)
  if a!=b:parent[b]=a
 for a,b,c in inv[I]:union(a,b);union(a,c)
 return np.array([find(x) for x in inv[I[:,0]]])
node=next(n for n in g['nodes'] if n.get('name')=='galleon_body')
mesh=g['meshes'][node['mesh']];assert len(mesh['primitives'])==3
p=mesh['primitives'][0]; old_attributes=p['attributes'].copy()
P=read(g,oldbin,p['attributes']['POSITION']);U=read(g,oldbin,p['attributes']['TEXCOORD_0'])
I=read(g,oldbin,p['indices']).reshape(-1,3)
assert len(I)==13301 and len(P)==19440
L=connectivity(np.hstack([np.round(P*10000),np.round(U*1000000)]).astype(np.int64),I)
G=connectivity(np.round(P*10000).astype(np.int64),I)
T=P[I];C0=T.mean(1); cr=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);A=np.linalg.norm(cr,axis=1)/2;N=cr/np.maximum(np.linalg.norm(cr,axis=1)[:,None],1e-10)
largest=max(set(G),key=lambda x:A[G==x].sum());assert (G==largest).sum()==3805
IDs=[14893,2409,2755,2743,951,2820,16402,13239,2837,2636,15523]
select=np.isin(L,IDs)
assert select.sum()==1527 and np.all(G[select]==largest)
# True longitudinal tangent follows curved hull section, not world Z.
# Exclude exact four tiny failed faces instead of relabeling the entire source UV island.
candidate_ix=np.flatnonzero(select); c=C0[select]; n=N[select]; a=A[select]
rad=np.stack([c[:,0]/3.8,np.zeros(len(c)),c[:,2]/11],1);rad=rad/np.maximum(np.linalg.norm(rad,axis=1)[:,None],1e-12)
outward=(n*rad).sum(1)
d=U[I[select,1:]]-U[I[select,:1]];dp=T[select,1:]-T[select,:1];v=np.linalg.solve(d,dp)[:,1]
h=np.cross(n,[0,1,0]);h=h/np.maximum(np.linalg.norm(h,axis=1)[:,None],1e-12);v=v/np.maximum(np.linalg.norm(v,axis=1)[:,None],1e-12)
align=abs((v*h).sum(1)); bad=(outward<=0)|(align<.75)
# Seven earlier islands have rare tiny tangent deviation <.75; exclude all failures in complete union.
bad_ix=candidate_ix[bad]; select[bad_ix]=False
assert set([1687,3462,3668,2871]).issubset(set(bad_ix))
records=[]
for q in IDs:
 m=(L==q)&select;a=A[m];c=C0[m];n=N[m]
 r=np.stack([c[:,0]/3.8,np.zeros(len(c)),c[:,2]/11],1);r=r/np.maximum(np.linalg.norm(r,axis=1)[:,None],1e-12);score=(n*r).sum(1)
 w=U[I[m]];t=T[m];di=w[:,1:]-w[:,:1];dp=t[:,1:]-t[:,:1];det=np.linalg.det(di);assert np.all(abs(det)>1e-10)
 tangent=np.linalg.solve(di,dp);uv_v=tangent[:,1];uv_u=tangent[:,0]
 H=np.cross(n,[0,1,0]);H=H/np.maximum(np.linalg.norm(H,axis=1)[:,None],1e-12)
 vl=np.abs((uv_v/np.linalg.norm(uv_v,axis=1)[:,None]*H).sum(1))
 assert np.all(score>0) and np.all(vl>=.75) and (score*a).sum()/a.sum()>.82 and (vl*a).sum()/a.sum()>.92
 records.append({'island_id':q,'triangles':int(m.sum()),'area_m2':float(a.sum()),'radial_outward_area_weighted':float((score*a).sum()/a.sum()),'v_curved_longitudinal_area_weighted':float((vl*a).sum()/a.sum()),'v_m_per_uv':float((np.linalg.norm(uv_v,axis=1)*a).sum()/a.sum()),'u_m_per_uv':float((np.linalg.norm(uv_u,axis=1)*a).sum()/a.sum())})
# Exact source UV coverage texture only for a material feather, never transparency.
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
S=2048; img=Image.new('L',(S,S)); draw=ImageDraw.Draw(img)
for uvtri in U[I[select]]:
 draw.polygon([(float(x*(S-1)),float(y*(S-1))) for x,y in uvtri],fill=255)
inside=np.asarray(img)>0
dist=distance_transform_edt(inside); f=np.clip((dist-1.0)/4.0,0,1); f=f*f*(3-2*f)
mask=np.rint(f*255).astype(np.uint8);Image.fromarray(mask).save('hull_uv_feather.png',compress_level=9)
# Preserve old primitive attrs, replace only its index list; selected faces use compact exact copy.
old_i_type=g['accessors'][p['indices']]['componentType']
p['indices']=add(I[~select].reshape(-1,1),'SCALAR',old_i_type,34963)
chosen=I[select]; used,rev=np.unique(chosen.reshape(-1),return_inverse=True)
attrs={}
for key,aidx in old_attributes.items():
 a=g['accessors'][aidx]; attrs[key]=add(read(original_doc,oldbin,aidx)[used],a['type'],a['componentType'],34962)
newp=copy.deepcopy(p);newp['attributes']=attrs;newp['indices']=add(rev.reshape(-1,1),'SCALAR',5123,34963)
mesh['primitives'].append(newp)
# Check exact source per-corner attributes/indices (same order within each subset).
assert np.array_equal(read(g,outbin,p['indices']).reshape(-1,3),I[~select])
for key,aidx in old_attributes.items():
 src=read(original_doc,oldbin,aidx)[chosen]
 dst=read(g,outbin,attrs[key])[read(g,outbin,newp['indices']).reshape(-1,3)]
 assert src.tobytes()==dst.tobytes(),key
assert outbin[:len(oldbin)]==oldbin
assert g['nodes']==original_doc['nodes'] and g['images']==original_doc['images'] and g['materials']==original_doc['materials']
assert all(g['meshes'][i]==original_doc['meshes'][i] for i in range(len(g['meshes'])) if i!=node['mesh'])
assert mesh['primitives'][1:3]==original_doc['meshes'][node['mesh']]['primitives'][1:3]
g['buffers'][0]['byteLength']=len(outbin)
jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4)
result=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(outbin))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(outbin),b'BIN\0')+outbin
OUTPUT.write_bytes(result)
receipt={'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(result).hexdigest(),'source_mixed_triangles':13301,'residual_triangles':int((~select).sum()),'selected_triangles':int(select.sum()),'selected_compact_vertices':len(used),'selected_area_m2':float(A[select].sum()),'excluded_face_indices':bad_ix.tolist(),'excluded_area_m2':float(A[bad_ix].sum()),'hull_feather_sha256':hashlib.sha256(pathlib.Path('hull_uv_feather.png').read_bytes()).hexdigest(),'source_binary_prefix_byte_exact':True,'positions_normals_uv_corner_bytes_exact':True,'all_original_nodes_images_materials_other_meshes_exact':True,'largest_mixed_component_triangles':3805,'selected_island_records':records,'selected_original_face_index_sha256':hashlib.sha256(np.flatnonzero(select).astype('<u4').tobytes()).hexdigest(),'notes':'Conservative outward brown hull UV islands using true curved tangent and exact failed-face exclusion; no interior/cyan/white/unknown patches, optional optical feather only. Visual overlay must confirm external plank identity.'}
pathlib.Path('hull_partition_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
