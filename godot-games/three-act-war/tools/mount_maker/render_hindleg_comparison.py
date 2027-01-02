"""Actual native upper-neck closeups from V5 and V6 at identical studio cameras."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
def look(cam,target):cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
def light(pos,power,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.data.energy=power;o.data.size=5;look(o,target)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [];v5=Path(args[0]) if args else ROOT/'previous/cavalry_mount.glb'
for role,path in [('v8',v5),('v9',out/'cavalry_mount.glb')]:
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path));scene=bpy.context.scene;rig=bpy.data.objects['horse'];ad=rig.animation_data
 for tr in ad.nla_tracks:tr.mute=True
 sad=bpy.data.objects['saddle'].animation_data
 for tr in sad.nla_tracks:tr.mute=True
 if bpy.data.objects.get('Icosphere'):bpy.data.objects['Icosphere'].hide_render=True
 scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False;scene.render.resolution_x=480;scene.render.resolution_y=400;scene.render.resolution_percentage=100
 scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.55,.57,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=1.0;scene.view_settings.view_transform='AgX'
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));o=bpy.context.object;mat=bpy.data.materials.new('floor');mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.46,.48,.51,1);o.data.materials.append(mat)
 light((3,-4,7),1200,(0,0,1));light((-4,-1,4),680,(0,0,1));light((0,5,5),1250,(0,0,1));bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=1.70
 for motion,frac,views in [('walk',f,(['side','rear','threequarter'] if f==.35 else ['side'])) for f in [.35,.125,.25,.50,.625,.75,.875]]+[('run',f,['side','rear'] if f==.23 else ['side']) for f in [.125,.23,.375,.625,.875]]:
  action=bpy.data.actions[motion+'_horse'];ad.action=action;sad.action=bpy.data.actions[motion+'_saddle'];a,b=action.frame_range;f=a+(b-a)*frac;scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update()
  for v in views:
   target=(0,.85,.80) if motion=='run' else (0,.75,.73);cam.data.ortho_scale=2.65 if motion=='run' else 1.70
   cam.location=(6,.85 if motion=='run' else .75,1.00) if v=='side' else (0,6,1.0) if v=='rear' else (4.24,-3.49,1.15)
   look(cam,target);scene.render.filepath=str(out/f'{role}_{motion}_{round(frac*1000):04d}_hind_{v}.png');bpy.ops.render.render(write_still=True)
