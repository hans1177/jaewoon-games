import bpy, json, pathlib, collections, bmesh
from mathutils.bvhtree import BVHTree
p=pathlib.Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(p/'cinnamon_candidate_v4.blend'))
rows=[]
for ob in bpy.context.scene.objects:
 if ob.type!='MESH':continue
 me=ob.data; bm=bmesh.new();bm.from_mesh(me);bm.faces.ensure_lookup_table()
 nonman=sum(not e.is_manifold for e in bm.edges)
 bm.free();me.calc_loop_triangles()
 verts=[v.co for v in me.vertices];tris=[tuple(t.vertices) for t in me.loop_triangles];tree=BVHTree.FromPolygons(verts,tris,all_triangles=True)
 pairs=tree.overlap(tree);nonadj=[(i,j) for i,j in pairs if i<j and not (set(tris[i])&set(tris[j]))]
 rows.append({'object':ob.name,'vertices':len(verts),'triangles':len(tris),'nonmanifold_edges':nonman,'nonadjacent_self_intersections':len(nonadj)})
print(json.dumps(rows));(p/'mesh_check.json').write_text(json.dumps(rows,indent=2))
