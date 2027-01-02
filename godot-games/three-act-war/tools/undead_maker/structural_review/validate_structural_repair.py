"""Compare active original/repaired GLB data, assert changes are only approved small regions."""
import json,hashlib,struct,sys,numpy as np
from pathlib import Path
from glbcheck import load
def raw_bin(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];return b[28+n:]
R=Path(__file__).resolve().parent
res={}
for role,diagname in [('bones','bones_components.json'),('bone_archer','archer_components.json')]:
 p=R/(role+'.glb');q=R/(role+'_structural.glb');J,A=load(p);K,B=load(q);assert all(J[k]==K[k] for k in ['nodes','skins','animations','materials','images','textures','samplers','scenes'])
 for a in J['animations']:
  for s in a['samplers']:
   for k in ['input','output']:assert np.array_equal(A(s[k]),B(s[k]))
 for sk in J['skins']:assert np.array_equal(A(sk['inverseBindMatrices']),B(sk['inverseBindMatrices']))
 b1,b2=raw_bin(p),raw_bin(q)
 for im in J['images']:
  v=J['bufferViews'][im['bufferView']];w=K['bufferViews'][im['bufferView']];assert b1[v['byteOffset']:v['byteOffset']+v['byteLength']]==b2[w['byteOffset']:w['byteOffset']+w['byteLength']]
 aa=J['meshes'][0]['primitives'][0];bb=K['meshes'][0]['primitives'][0];d=json.loads((R/diagname).read_text());cloth=next(x for x in d if x['faces']==64);cid=set(cloth['vertex_ids']);changed={}
 for n,i in aa['attributes'].items():
  x=A(i);y=B(bb['attributes'][n])[:len(x)];c=np.flatnonzero(np.any(x!=y,axis=1));changed[n]=len(c)
  assert set(c)<=cid if n in ['POSITION','NORMAL'] else len(c)==0
  if role=='bone_archer':
   hand=next(x for x in d if x['faces']==266);assert np.array_equal(x[hand['vertex_ids']],y[hand['vertex_ids']])
 f=A(aa['indices']);h=B(bb['indices']);assert np.array_equal(f,h[:len(f)])
 for m1,m2 in zip(J['meshes'][1:],K['meshes'][1:]):
  assert m1==m2
  for s in m1['primitives']:
   for n,i in {**s['attributes'],'indices':s['indices']}.items():assert np.array_equal(A(i),B(i))
 qcheck=json.loads((R/(role+'_structural_glbcheck.json')).read_text());assert qcheck['판정']=='구조 합격'
 res[role]={'changed_original_attribute_vertex_counts':changed,'all_original_indices_exact':True,'existing_skin_nodes_rest_inverse_binds_exact':True,'existing_animation_all_data_exact':True,'embedded_material_texture_exact':True,'original_hand_vertices_all_attributes_exact':True,'original_extra_props_all_geometry_exact':True if role=='bone_archer' else 'not_applicable_single_mesh','new_triangle_count':qcheck['면'],'checker_structure_pass':True,'model_sha256':hashlib.sha256(q.read_bytes()).hexdigest()}
(R/'structural_exact_verification.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
