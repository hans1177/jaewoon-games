import bpy,json
from mathutils.bvhtree import BVHTree
from pathlib import Path
import os
from pathlib import Path
D=Path(os.environ.get('COIF_STAGE',str(Path.cwd()))).resolve()
bpy.ops.wm.open_mainfile(filepath=str(D/'lisbon_coif_v9_HOLD.blend'))
orig=next(o for o in bpy.data.objects if o.name.startswith('Lisbon fitted linen cap V9'))
rig=orig.parent; before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(D/'lisbon_coif_v9_HOLD.glb'))
items=[o for o in set(bpy.data.objects)-before if o.type=='MESH'];assert len(items)==1
o=items[0];x=rig.matrix_world@rig.data.bones['Head'].matrix_local@o.matrix_world
o.matrix_world=x;bpy.context.view_layer.update()
def world(o):
 dg=bpy.context.evaluated_depsgraph_get();ev=o.evaluated_get(dg);m=ev.to_mesh();m.calc_loop_triangles()
 v=[ev.matrix_world@p.co for p in m.vertices];f=[tuple(t.vertices)for t in m.loop_triangles];ev.to_mesh_clear();return v,f
def tree(o):
 v,f=world(o);return BVHTree.FromPolygons(v,f,all_triangles=True)
v,f=world(o);ov,of=world(orig)
tree0=tree(orig);tree1=tree(o);maxerr=max(max(tree0.find_nearest(p)[3] for p in v),max(tree1.find_nearest(p)[3] for p in ov))
others={a.name:len(tree1.overlap(tree(a))) for a in before if a.type=='MESH' and a!=orig}
print('roundtrip',len(v),len(f),maxerr,others)
(D/'glb_roundtrip_metrics.json').write_text(json.dumps({'scope':'exported GLB fresh Blender re-import, then exact source Head rest world bone attachment','triangles':len(f),'max_bidirectional_vertex_to_surface_m':maxerr,'contacts':others},indent=2))
