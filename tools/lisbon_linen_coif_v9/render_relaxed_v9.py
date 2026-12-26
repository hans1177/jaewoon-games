import bpy,math,json
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
import os
from pathlib import Path
D=Path(os.environ.get('COIF_STAGE',str(Path.cwd()))).resolve()
bpy.ops.wm.open_mainfile(filepath=str(D/'lisbon_coif_v9_HOLD.blend'))
from pathlib import Path
scene=bpy.context.scene
rigs=[o for o in bpy.data.objects if o.type=='ARMATURE']
def rot(r,name,axis,a):
 p=r.pose.bones[name];B=p.bone.matrix_local.to_3x3()
 p.rotation_mode='QUATERNION';p.rotation_quaternion=(B.inverted()@Matrix.Rotation(math.radians(a),3,axis)@B).to_quaternion()
for rig in rigs:
 rot(rig,'upperarm_l','Y',72)
 rot(rig,'upperarm_r','Y',-72)
 # Small forward elbow flex, local orientation preserving realistic angle.
 rot(rig,'lowerarm_l','Z',-6)
 rot(rig,'lowerarm_r','Z',6)
bpy.context.view_layer.update()
def tree(o):
 e=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=e.to_mesh();m.calc_loop_triangles()
 v=[e.matrix_world@x.co for x in m.vertices];f=[tuple(x.vertices) for x in m.loop_triangles];e.to_mesh_clear()
 return BVHTree.FromPolygons(v,f,all_triangles=True)
cap=next(o for o in bpy.data.objects if o.name.startswith('Lisbon fitted linen cap V9')); t=tree(cap)
r={o.name:len(t.overlap(tree(o))) for o in bpy.data.objects if o.type=='MESH' and o!=cap}
print('Relaxed cap contacts',r);(D/'relaxed_metrics.json').write_text(json.dumps({'scope':'one controlled arms-down source Blender pose; not a game pose or full outfit review','contacts':r},indent=2))
cam=scene.camera
def at(obj,t): obj.rotation_euler=(Vector(t)-obj.location).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_x=720; scene.render.resolution_y=900;cam.data.ortho_scale=.53; scene.cycles.samples=36
for label,loc in [('front',(0,-1.5,1.60)),('three_quarter',(.85,-1.35,1.62)),('back',(.15,1.5,1.62))]:
 cam.location=loc;at(cam,(0,0,1.55));scene.render.filepath=str(D/('coif_v9_relaxed_'+label+'.png'));bpy.ops.render.render(write_still=True)
