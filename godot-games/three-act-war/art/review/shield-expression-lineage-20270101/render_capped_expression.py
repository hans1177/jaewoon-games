import bpy,os,math
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.abspath('shield_capped_expression_review.glb'));s=bpy.context.scene
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:
   b.rotation_mode='QUATERNION';b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
s.frame_set(1)
head=next(o for o in s.objects if o.type=='MESH' and o.data.shape_keys is not None and len(o.data.shape_keys.key_blocks)==7)
keys=head.data.shape_keys.key_blocks
names=['review_eye_left_closure','review_eye_right_closure','review_eyebrows_left_down','review_eyebrows_right_down','review_mouth_corner_puller','review_mouth_open']
assert all(n in keys for n in names)
bpy.ops.object.camera_add(location=(.8,-5.7,1.88));cam=bpy.context.object;point(cam,(0,0,1.68));cam.data.type='ORTHO';cam.data.ortho_scale=.49;s.camera=cam
for loc,pow,size in [((2,-4,4),240,4),((-3,-1,2),180,3),((1,3,3),250,3)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.9))
s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.use_denoising=False;s.cycles.samples=8;s.render.threads_mode='FIXED';s.render.threads=4
s.world.use_nodes=True;s.world.node_tree.nodes.get("Background").inputs["Color"].default_value=(.28,.28,.28,1);s.world.node_tree.nodes.get("Background").inputs["Strength"].default_value=.45;s.view_settings.view_transform='Standard'
s.render.resolution_x=384;s.render.resolution_y=384
os.makedirs('frames',exist_ok=True)
# Neutral -> capped blink -> brow -> smile -> mouth-open -> neutral.
for i in range(48):
 for name in names:keys[name].value=0
 for start,end,indices in [(2,11,[0,1]),(12,22,[2,3]),(23,33,[4]),(34,45,[5])]:
  if start<=i<=end:
   w=math.sin(math.pi*(i-start)/(end-start))**2
   for k in indices:keys[names[k]].value=w
 bpy.context.view_layer.update()
 s.render.filepath=os.path.abspath(f'frames/expr_{i:03}.png');bpy.ops.render.render(write_still=True)
