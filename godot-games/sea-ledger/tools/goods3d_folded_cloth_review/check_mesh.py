import bpy
from mathutils.bvhtree import BVHTree
import json
obj=bpy.data.objects.get('cloth_folded_continuous')
m=obj.data;m.calc_loop_triangles()
verts=[v.co for v in m.vertices]
tris=[tuple(t.vertices) for t in m.loop_triangles]
tree=BVHTree.FromPolygons(verts,tris,all_triangles=True,epsilon=0)
other=BVHTree.FromPolygons(verts,tris,all_triangles=True,epsilon=0)
pairs=tree.overlap(other)
# Actual BVH overlap reports triangle intersections. Exclude shared indexed vertices and same face.
nonadj=[]
for i,j in pairs:
 if i>=j or set(tris[i])&set(tris[j]):continue
 nonadj.append((i,j))
print('FOLDED_BVH',json.dumps({'triangles':len(tris),'raw_overlap_pairs':len(pairs),'nonadjacent_overlap_pairs':len(nonadj),'examples':nonadj[:8]}))
