"""Native Blender closeup comparison and multi-phase full-side run audit."""
import bpy,math,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
def look(cam,target):cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
def light(pos,power,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.data.energy=power;o.data.size=5;look(o,target)
for role,path in [('source',ROOT/'input/horse.glb'),('v4',ROOT/'previous/cavalry_mount.glb'),('v5',out/'cavalry_mount.glb')]:
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene;rig=bpy.data.objects['horse'];ad=rig.animation_data
 for tr in ad.nla_tracks:tr.mute=True
 sad=bpy.data.objects.get('saddle');sadad=sad.animation_data if sad else None
 if sadad:
  for tr in sadad.nla_tracks:tr.mute=True
 if bpy.data.objects.get('Icosphere'):bpy.data.objects['Icosphere'].hide_render=True
 scene.render.engine='CYCLES';scene.cycles.samples=12;scene.cycles.use_denoising=False
 scene.render.resolution_x=480;scene.render.resolution_y=360;scene.render.resolution_percentage=100
 scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.55,.57,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.72;scene.view_settings.view_transform='AgX'
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));o=bpy.context.object;mat=bpy.data.materials.new('floor');mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.46,.48,.51,1);mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.85;o.data.materials.append(mat)
 light((3,-4,7),1200,(0,0,1));light((-4,-1,4),680,(0,0,1));light((0,5,5),1250,(0,0,1));bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
 def render(motion,frac,stem,close):
  action=bpy.data.actions.get(motion+'_horse') or bpy.data.actions.get(motion);assert action;ad.action=action
  if sadad and bpy.data.actions.get(motion+'_saddle'):sadad.action=bpy.data.actions[motion+'_saddle']
  a,b=action.frame_range;f=a+(b-a)*frac;scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update()
  if close:cam.location=(5,-.73,1.29);cam.data.ortho_scale=2.50;target=(0,-.73,.92)
  else:cam.location=(6,0,1.70);cam.data.ortho_scale=4.20;target=(0,-.1,1.27)
  look(cam,target);scene.render.filepath=str(out/(stem+'.png'));bpy.ops.render.render(write_still=True)
 for m,f in [('idle',.17),('walk',.35),('run',.23)]:render(m,f,role+'_'+m+'_foreleg_close',True)
 if role!='source':
  for k in range(8):render('run',k/8,role+'_run_phase_'+str(k),False)
