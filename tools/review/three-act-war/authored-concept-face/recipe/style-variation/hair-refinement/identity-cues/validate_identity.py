import bpy,json,hashlib
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np
P=Path(__file__).parent;rec=json.loads((P/'identity_receipt.json').read_text());names=['SuperHero_Male','Eyes','Eyebrows','Hair_SimpleParted']
def inspect(path):
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path));data={};out={}
 for name in names:
  o=bpy.data.objects[name];m=o.data;m.calc_loop_triangles();v=np.array([list(o.matrix_world@x.co) for x in m.vertices]);f=np.array([list(t.vertices) for t in m.loop_triangles]);_,first,inv=np.unique(np.round(v,7),axis=0,return_index=True,return_inverse=True);q=v[first];wf=inv[f];tree=BVHTree.FromPolygons([Vector(x) for x in q],wf.tolist(),all_triangles=True);data[name]=(v,f,wf,tree)
  hits=tree.overlap(tree);bad={tuple(sorted((i,j))) for i,j in hits if i!=j and not set(wf[i])&set(wf[j])};out[name]={'triangles':len(f),'self_pairs':len(bad)}
 h=data[names[0]][3];out['head_component_pairs']={k:len(h.overlap(data[k][3])) for k in names[1:]};out['head_intersection_ids']={k:[list(x) for x in sorted(set(h.overlap(data[k][3])))] for k in names[1:]}
 return data,out
a,A=inspect(P.parent/'hair_refined_exact_face_review.glb');b,B=inspect(P/'identity_cues_review.glb')
for n in names[1:]:assert np.array_equal(a[n][0],b[n][0]) and np.array_equal(a[n][1],b[n][1])
assert np.array_equal(a[names[0]][1],b[names[0]][1])
assert all(A[n]['self_pairs']==B[n]['self_pairs'] for n in names)
# Lower jaw/nose only; do not permit new or removed eye/brow/hair attachment pairs.
assert A['head_intersection_ids']==B['head_intersection_ids'],(A['head_component_pairs'],B['head_component_pairs'])
del A['head_intersection_ids'];del B['head_intersection_ids']
out={'status':'ACTUAL_STATIC_GEOMETRY_PROOF','baseline':A,'candidate':B,'exact_eye_brow_hair_geometry':True,'exact_head_triangle_indices':True,'exact_existing_head_component_intersection_pairs':True,'output_sha256':rec['output_glb_sha256'],'limits':'Actual Blender4.3.2 rest static proof only, visual/render and full rig acceptance not inferred.'}
(P/'identity_geometry_proof.json').write_text(json.dumps(out,indent=2)+'\n');print(out)
