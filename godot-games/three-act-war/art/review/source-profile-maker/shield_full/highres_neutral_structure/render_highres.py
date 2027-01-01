import bpy,os
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=os.path.abspath('shield_highres_neutral_review.glb'))
scene=bpy.context.scene
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
for o in scene.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.rotation_mode='QUATERNION';b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
scene.frame_set(1)
bpy.ops.object.camera_add(location=(0,-5.7,1.68));cam=bpy.context.object;point(cam,(0,0,1.68));cam.data.type='ORTHO';cam.data.ortho_scale=.49;scene.camera=cam
for loc,pow,size in [((2,-4,4),240,4),((-3,-1,2),180,3),((1,3,3),250,3)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,1.68))
scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=16;scene.cycles.use_denoising=False;scene.world.color=(.28,.28,.28);scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.28,.28,.28,1);scene.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.45;scene.view_settings.view_transform='Standard';scene.render.resolution_x=560;scene.render.resolution_y=560;scene.render.resolution_percentage=100
for tag,pos in [('front',(0,-5.7,1.68)),('profile',(5.7,0,1.68)),('threequarter',(3.4,-5.7,1.88))]:
 cam.location=pos;point(cam,(0,0,1.68));scene.render.filepath=os.path.abspath('shield_highres_'+tag+'.png');bpy.ops.render.render(write_still=True)
