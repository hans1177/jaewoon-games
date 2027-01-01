import bpy,os,math
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(os.environ["INPUT_GLB"]))
s=bpy.context.scene
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:
   b.rotation_mode='QUATERNION';b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
s.frame_set(1);target=(0,0,1.68)
bpy.ops.object.camera_add(location=(0,-5.7,1.93));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=.49;s.camera=cam
for loc,pow,size in [((2,-4,4),240,4),((-3,-1,2),180,3),((1,3,3),250,3)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.9))
s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.use_denoising=False;s.render.threads_mode='FIXED';s.render.threads=4
s.world.use_nodes=True;s.world.node_tree.nodes.get("Background").inputs["Color"].default_value=(.28,.28,.28,1);s.world.node_tree.nodes.get("Background").inputs["Strength"].default_value=.45;s.view_settings.view_transform='Standard'
label=os.environ["LABEL"]
if os.getenv("TURN")=="1":
 s.cycles.samples=8;s.render.resolution_x=384;s.render.resolution_y=384
 os.makedirs("frames",exist_ok=True)
 for i in range(36):
  a=i*2*math.pi/36;cam.location=(5.7*math.sin(a),-5.7*math.cos(a),1.88);point(cam,target);s.render.filepath=os.path.abspath(f'frames/face_{i:03}.png');bpy.ops.render.render(write_still=True)
else:
 s.cycles.samples=16;s.render.resolution_x=560;s.render.resolution_y=560
 for name,a in [('front',0),('threequarter',math.pi/4),('profile',math.pi/2)]:
  cam.location=(5.7*math.sin(a),-5.7*math.cos(a),1.88);point(cam,target);s.render.filepath=os.path.abspath(f'{label}_{name}.png');bpy.ops.render.render(write_still=True)
