"""Reimport actual static GLB in Blender; compare exact corner correspondence within float tolerance."""
import bpy,json,hashlib
import numpy as np
from pathlib import Path
from collections import Counter
P=Path(__file__).parent;ROOT=P.parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
rec=json.loads((P/'render_receipt.json').read_text());assert sha(P/'authored_palette_review.glb')==rec['glb_sha256'];data=json.loads((ROOT/'fitted_jaw_only.json').read_text());uvs=json.loads((ROOT/'source_uv.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(P/'authored_palette_review.glb'))
names=['SuperHero_Male','Eyes','Eyebrows'];result={}
def tri(q):return min(tuple(q[i:]+q[:i]) for i in range(3))
for name in names:
 o=bpy.data.objects[name];m=o.data;m.calc_loop_triangles();assert len(m.uv_layers)>0;uv=m.uv_layers[0]
 expected=np.array([(*data[name]['vertices'][i],*q) for j,t in enumerate(data[name]['triangles']) for i,q in zip(t,uvs[name]['uv'][j])])
 actual=np.array([(*tuple(o.matrix_world@m.vertices[i].co),*tuple(uv.data[l].uv)) for t in m.loop_triangles for i,l in zip(t.vertices,t.loops)])
 assert expected.shape==actual.shape
 q,inv=np.unique(np.round(expected,8),axis=0,return_inverse=True);ids=[];max_geo=max_uv=0.
 for i in range(0,len(actual),128):
  z=actual[i:i+128];dist=np.sum((z[:,None]-q[None])**2,axis=2);idx=np.argmin(dist,axis=1);ids.extend(idx.tolist());diff=np.abs(z-q[idx]);max_geo=max(max_geo,float(diff[:,:3].max()));max_uv=max(max_uv,float(diff[:,3:].max()))
 a=Counter(tri(list(x)) for x in inv.reshape(-1,3));b=Counter(tri(list(x)) for x in np.array(ids).reshape(-1,3));diff=sum((a-b).values())+sum((b-a).values())
 material=m.materials[0];images=[n.image for n in material.node_tree.nodes if n.bl_idname=='ShaderNodeTexImage' and n.image]
 result[name]={'triangles':len(m.loop_triangles),'expected_triangles':len(data[name]['triangles']),'oriented_triangle_multiset_diff':diff,'max_position_component_error_m':max_geo,'max_uv0_component_error':max_uv,'material':material.name,'embedded_image_dims':[list(x.size) for x in images]}
 print(name,result[name],flush=True)
 assert max_geo<2e-6 and max_uv<2e-6 and diff==0
 assert (len(images)==1 and list(images[0].size)==[512,512]) if name=='Eyes' else not images
 assert len(m.materials)==1
out={'status':'STATIC_GLTF_REIMPORT_PROOF','engine':'Blender 4.3.2 glTF importer','input_sha256':rec['glb_sha256'],'surfaces':result,'limits':'Static isolated mesh, world geometry/UV0 triangle verified within 2e-6 float-serialization tolerance. No gameplay, rig, target Godot4.3 proof.'}
(P/'static_export_receipt.json').write_text(json.dumps(out,indent=2)+'\n');print(out)
