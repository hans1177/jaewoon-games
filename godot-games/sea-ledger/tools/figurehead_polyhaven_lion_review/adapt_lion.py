"""Authorized CC0 Poly Haven Lion Head adaptation, vintage decorative source, not historical artifact.
Remove only disconnected square plinth, simplify scan while preserving UV/material, visual mount fixture only.
"""
import bpy, bmesh, math, pathlib,json, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
P=pathlib.Path(__file__).resolve().parent
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(P/'source/lion_head_1k.gltf'))
o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
# weld only topology for component detection; do not modify original UV seams.
co=np.array([tuple(v.co) for v in o.data.vertices]);keys=np.round(co,6)
_,inv=np.unique(keys,axis=0,return_inverse=True)
groups=[set() for _ in range(len(np.unique(inv)))]
for p in o.data.polygons:
 ids=[int(inv[i]) for i in p.vertices]
 for i,j in zip(ids,ids[1:]+ids[:1]):groups[i].add(j);groups[j].add(i)
seen=set(); comps=[]
for v in range(len(groups)):
 if v in seen:continue
 seen.add(v);q=[v];component=[]
 while q:
  i=q.pop();component.append(i)
  for k in groups[i]:
   if k not in seen:seen.add(k);q.append(k)
 comps.append(component)
comps.sort(key=len,reverse=True)
assert len(comps)==2 and len(comps[1])<250, [len(c) for c in comps]
keep=set(comps[0]);plinth=set(comps[1]);remove=[i for i,k in enumerate(inv) if int(k) in plinth]
assert max(co[remove,2])<.040
# Source reference export for exact render; original raw downloaded remains untouched.
bpy.ops.export_scene.gltf(filepath=str(P/'lion_source_exact.glb'),export_format='GLB',export_apply=True, export_image_format='AUTO')
mesh=o.data;bm=bmesh.new();bm.from_mesh(mesh);bm.verts.ensure_lookup_table();bmesh.ops.delete(bm,geom=[bm.verts[i] for i in remove],context='VERTS')
bm.to_mesh(mesh);bm.free();mesh.update()
src_positions=[v.co.copy() for v in mesh.vertices]
src_polys=[tuple(p.vertices) for p in mesh.polygons]
before=len(src_polys);assert before>45000
bpy.context.view_layer.objects.active=o
# keep source texture seams by vertex groups? Blender collapse preserves loop UV interpolation.
m=o.modifiers.new('Visual 11k triangle LOD','DECIMATE');m.ratio=11000/before;m.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier=m.name)
o.data.calc_loop_triangles();after=len(o.data.loop_triangles)
assert after<=12000 and after>10000
# BVH exact nearest surface distances both directions in source units.
def bvh(pos,polys):return BVHTree.FromPolygons(pos,polys,all_triangles=True)
out_pos=[v.co.copy() for v in o.data.vertices];out_poly=[tuple(t.vertices) for t in o.data.loop_triangles]
s_bvh=bvh(src_positions,src_polys);t_bvh=bvh(out_pos,out_poly)
def nearest(tree,pts):
 return np.array([tree.find_nearest(v)[3] for v in pts])
fwd=nearest(t_bvh,src_positions);rev=nearest(s_bvh,out_pos)
errors={a:{'mean':float(x.mean()),'p95':float(np.percentile(x,95)),'max':float(x.max())} for a,x in [('source_to_candidate',fwd),('candidate_to_source',rev)]}
# Raw source local orientation +glTF Z => Blender -Y, rotate to local forward +X. Uniform scale.
# bottom mount intentionally in front of existing stem, not changing original ship.
o.rotation_euler.z=math.pi/2;o.scale=(8.4,)*3
o.location=(20.05,0,2.64-.03288558*8.4)
bpy.context.view_layer.update()
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
# No artificial color changes: original texture maps and normal preserved.
for p in o.data.polygons:p.use_smooth=True
bpy.ops.wm.save_as_mainfile(filepath=str(P/'lion_polyhaven_decorative_candidate.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'lion_polyhaven_decorative_candidate.glb'),export_format='GLB',export_apply=True,export_image_format='AUTO')
doc={'source_connected_components_exact_position_round6':[len(c) for c in comps],'removed_only_plinth_welded_vertices':len(comps[1]),'removed_source_corner_vertices':len(remove),'triangles_without_plinth':before,'triangles_decimated':after,'errors_meters_original_scan':errors,'mount_candidate_transform':{'rotation_blender_z':90,'scale':8.4,'position_blender':list(o.location),'source_base_z':.03288558,'base_height_raw':2.64},'visual_only':True}
(P/'geometry_receipt.json').write_text(json.dumps(doc,indent=2)+'\n')
print(doc)
