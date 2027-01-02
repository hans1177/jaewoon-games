import bpy, json
from pathlib import Path
from mathutils import Vector
P=Path(__file__).parent
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
for label,path in [('old',P.parent/'triwar-retarget-review/shield.glb'),('processed',P/'shield_scope_pbr.glb')]:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene
 for o in scene.objects:
  if o.type=='ARMATURE' and o.animation_data:
   for t in o.animation_data.nla_tracks:t.mute=True
   o.animation_data.action=None
   for bone in o.pose.bones:bone.matrix_basis.identity()
 scene.frame_set(1);bpy.context.view_layer.update()
 bpy.ops.object.camera_add(location=(2.3,-5.7,2.2));cam=bpy.context.object;point(cam,(0,0,.88));cam.data.type='ORTHO';cam.data.ortho_scale=2.30;scene.camera=cam
 for loc,pow,size in [((2,-4,4),240,4),((-3,-1,2),180,3),((1,3,3),250,3)]:
  bpy.ops.object.light_add(type='AREA',location=loc);obj=bpy.context.object;obj.data.energy=pow;obj.data.shape='DISK';obj.data.size=size;point(obj,(0,0,.9))
 scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.28,.28,.28,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.6
 scene.view_settings.view_transform='Standard';scene.render.resolution_x=720;scene.render.resolution_y=860;scene.render.resolution_percentage=100
 scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=48;scene.cycles.use_denoising=False
 scene.render.filepath=str(P/(label+'_full.png'));bpy.ops.render.render(write_still=True)
 # close-up uses same unchanged pose and actual image, frontal studio view of shoulders/chest/cloth.
 cam.location=(0,-5.7,1.22);point(cam,(0,0,1.21));cam.data.ortho_scale=1.05;scene.render.resolution_x=720;scene.render.resolution_y=720
 scene.render.filepath=str(P/(label+'_chest.png'));bpy.ops.render.render(write_still=True)
