"""Actual native Blender views of V10/V11 head socket and saddle seating cavity."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
def look(cam,target):cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
def light(pos,power,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.data.energy=power;o.data.size=4;look(o,target)
for role,path in [('v10',ROOT/'previous/knight_mount.glb'),('v11',out/'knight_mount.glb')]:
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path));scene=bpy.context.scene;rig=bpy.data.objects['horse'];ad=rig.animation_data
 for tr in ad.nla_tracks:tr.mute=True
 sad=bpy.data.objects['saddle'].animation_data
 for tr in sad.nla_tracks:tr.mute=True
 if bpy.data.objects.get('Icosphere'):bpy.data.objects['Icosphere'].hide_render=True
 a=bpy.data.actions['idle_horse'];ad.action=a;sad.action=bpy.data.actions['idle_saddle'];f=a.frame_range[0]+(a.frame_range[1]-a.frame_range[0])*.17;scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update()
 scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_x=540;scene.render.resolution_y=440;scene.render.resolution_percentage=100
 scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.55,.57,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=1.0;scene.view_settings.view_transform='AgX'
 light((3,-4,7),1500,(0,0,1));light((-4,-1,4),900,(0,0,1));light((0,5,5),1250,(0,0,1));bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
 for typ,views,target,scale in [('eye',['front','side','threequarter'],(0,-1.22,2.24),.72),('seat',['top','side','threequarter'],(0,-.04,1.92),1.30)]:
  cam.data.ortho_scale=scale
  for v in views:
   x,y,z=target
   cam.location=(x,y-5,z+.03) if v=='front' else (x+5,y,z+.03) if v=='side' else (x+3.5,y-3.5,z+(1.5 if typ=='seat' else .10)) if v=='threequarter' else (x+.05,y-.08,z+5)
   look(cam,target);scene.render.filepath=str(out/f'{role}_{typ}_{v}.png');bpy.ops.render.render(write_still=True)
