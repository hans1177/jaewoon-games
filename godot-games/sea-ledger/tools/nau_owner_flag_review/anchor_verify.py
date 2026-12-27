"""Visual mast/cloth clearance receipt only; no ship gameplay or source geometry edits."""
import hashlib,json,pathlib,struct
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
p=pathlib.Path(__file__).parent/'fixture'/'nau.glb'; raw=p.read_bytes(); assert hashlib.sha256(raw).hexdigest()=='81bfe72c9ed7548d1a2389eadff7189534fc9ee2a35118de0d7f1c8b814e11ab'
n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);b=raw[n+28:];m=g['meshes'][0]['primitives'][0]; assert g['meshes'][0]['name']=='galleon_body'
def a(i):
 x=g['accessors'][i];v=g['bufferViews'][x['bufferView']];return np.frombuffer(b,dtype={5126:'<f4',5125:'<u4',5123:'<u2'}[x['componentType']],count=x['count']*{'VEC3':3,'VEC2':2,'SCALAR':1}[x['type']],offset=v.get('byteOffset',0)+x.get('byteOffset',0)).reshape(x['count'],-1)
P=a(m['attributes']['POSITION']);I=a(m['indices']).reshape(-1,3);uniq,inv=np.unique(np.round(P,4),axis=0,return_inverse=True);j=inv[I];ii,jj=j[:,[0,1,2]].ravel(),j[:,[1,2,0]].ravel();_,labels=connected_components(coo_matrix((np.ones(len(ii)),(ii,jj)),shape=(len(uniq),len(uniq))).tocsr(),directed=False);lab=labels[j[:,0]];q=P[I];mast=q[lab==139];cap=q[lab==154];assert len(mast)==52 and len(cap)==78
lo=np.array([-.13,26.12,-1.50]);hi=np.array([.13,26.90,-.40]);bb=(q.min(1)<=hi).all(1)&(q.max(1)>=lo).all(1);assert not (bb&(lab!=139)).any();
# Other source meshes must also not overlap the mast-local volume after source translation.
body_offset=np.array(g['nodes'][0]['translation']);other=[]
for node in g['nodes']:
 if 'mesh' not in node or node['mesh']==0:continue
 off=np.array(node.get('translation',[0,0,0]))-body_offset
 assert not any(k in node for k in ('matrix','rotation','scale'))
 for primitive in g['meshes'][node['mesh']]['primitives']:
  if 'indices' not in primitive:continue
  PP=a(primitive['attributes']['POSITION'])+off;ii=a(primitive['indices']).reshape(-1,3);qq=PP[ii];hit=(qq.min(1)<=hi).all(1)&(qq.max(1)>=lo).all(1);assert not hit.any();other.append({'mesh':node['name'],'overlapping_triangle_bounds':int(hit.sum())})
assert 'no flags' in g['nodes'][4]['extras']['notes']
r={'source_sha256':hashlib.sha256(raw).hexdigest(),'source_explicit_no_flags':True,'mast_component':139,'mast_triangles':len(mast),'mast_bounds':[mast.reshape(-1,3).min(0).tolist(),mast.reshape(-1,3).max(0).tolist()],'cap_component':154,'cap_triangles':len(cap),'cap_bounds':[cap.reshape(-1,3).min(0).tolist(),cap.reshape(-1,3).max(0).tolist()],'mast_local_center_xz':[0,-.3],'source_body_offset':body_offset.tolist(),'cloth_hoist_y':[26.22,26.88],'mast_radius_samples':[[26.1062,.210],[26.9062,.150]],'hoist_attachment_inset_m':.025,'cloth_width_m':.99,'cloth_height_m':.66,'cloth_padded_local_volume':[lo.tolist(),hi.tolist()],'mast_attachment_overlap_triangle_bounds':int(bb.sum()),'non_mast_body_overlap_triangle_bounds':int((bb&(lab!=139)).sum()),'other_source_meshes':other,'limitation':'AABB conservative static clearance excludes all non-mast source triangles; attachment is intentionally on mast and not a dedicated historical anchor. Native both-side visual check required. New generic game cosmetic regional symbol, not historical maritime ensign.'}
(pathlib.Path(__file__).parent/'anchor_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
