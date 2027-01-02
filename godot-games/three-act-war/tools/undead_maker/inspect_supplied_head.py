import bpy,sys,math,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
for filename,expected in [('bone_head_lite.glb','34733201f25ffec970df262211544ddd104edc93'),('bone_head.json','35b1084cbba28f38d6af9b9eda50ac41d6baddb8')]:
 raw=(root/'input'/filename).read_bytes();assert hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()==expected
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root/'input/bone_head_lite.glb'))
s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=18;s.cycles.use_denoising=False;s.render.resolution_x=420;s.render.resolution_y=420
s.world=bpy.data.worlds.new('studio');s.world.use_nodes=True;s.world.node_tree.nodes['Background'].inputs[0].default_value=(.8,.8,.8,1);s.world.node_tree.nodes['Background'].inputs[1].default_value=.65
def look(o,t):o.rotation_euler=(Vector(t)-o.location).to_track_quat('-Z','Y').to_euler()
for loc,pow in [((1,-2,2),170),((-1,-1,1),110),((1,2,2),100)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.size=2;look(o,(0,0,0))
bpy.ops.object.camera_add();o=bpy.context.object;s.camera=o;o.data.type='ORTHO';o.data.ortho_scale=.47;s.render.image_settings.file_format='PNG'
for label,loc in [('front',(0,-2,0)),('side',(2,0,0)),('threequarter',(1.4,-1.4,.05))]:
 o.location=loc;look(o,(0,0,0));s.render.filepath=str(root/'output'/f'supplied_head_{label}.png');bpy.ops.render.render(write_still=True)
