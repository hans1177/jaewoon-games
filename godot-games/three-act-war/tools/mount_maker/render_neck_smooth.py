"""Actual native upper-neck closeups from V5 and V6 at identical studio cameras."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
def look(cam,target):cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
def light(pos,power,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.data.energy=power;o.data.size=5;look(o,target)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [];v5=Path(args[0]) if args else ROOT/'previous/cavalry_mount.glb'
for role,path in [('v7',v5),('v8',out/'cavalry_mount.glb')]:
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path));scene=bpy.context.scene;rig=bpy.data.objects['horse'];ad=rig.animation_data
 for tr in ad.nla_tracks:tr.mute=True
 sad=bpy.data.objects['saddle'].animation_data
 for tr in sad.nla_tracks:tr.mute=True
 if bpy.data.objects.get('Icosphere'):bpy.data.objects['Icosphere'].hide_render=True
 scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False;scene.render.resolution_x=480;scene.render.resolution_y=400;scene.render.resolution_percentage=100
 scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.55,.57,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=1.0;scene.view_settings.view_transform='AgX'
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));o=bpy.context.object;mat=bpy.data.materials.new('floor');mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.46,.48,.51,1);o.data.materials.append(mat)
 light((3,-4,7),1500,(0,0,1));light((-4,-1,4),900,(0,0,1));light((0,5,5),1250,(0,0,1));bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=1.80
 for motion,frac,views in [('idle',.17,['front','side','threequarter']),('walk',.35,['side','threequarter']),('run',.23,['side','threequarter'])]:
  action=bpy.data.actions[motion+'_horse'];ad.action=action;sad.action=bpy.data.actions[motion+'_saddle'];a,b=action.frame_range;f=a+(b-a)*frac;scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update()
  for v in views:
   target=(0,-.88,1.91)
   cam.location=(0,-6,2.25) if v=='front' else (6,-.88,2.25) if v=='side' else (4.24,-4.24,2.35)
   look(cam,target);scene.render.filepath=str(out/f'{role}_{motion}_neck_{v}.png');bpy.ops.render.render(write_still=True)
