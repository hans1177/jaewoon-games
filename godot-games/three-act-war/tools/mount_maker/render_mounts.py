"""Render exact GLBs imported into Blender 4.x. Nine motion/view frames per role."""
import bpy, sys, math, json, os
from mathutils import Vector
from pathlib import Path
here=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
roles=[x for x in args if x in ['cavalry','knight']] or ['cavalry','knight']
test='--test' in args
out=here/'output'
def look(o,target):
 o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,power,size,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,target)
reports={}
for role in roles:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(out/(role+'_mount.glb')))
 scene=bpy.context.scene
 rig=bpy.data.objects['horse'];mesh=[o for o in scene.objects if o.type=='MESH' and o.name!='Icosphere']
 if bpy.data.objects.get('Icosphere'):bpy.data.objects['Icosphere'].hide_render=True
 scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
 scene.render.image_settings.file_format='PNG';scene.render.resolution_x=540;scene.render.resolution_y=420;scene.render.resolution_percentage=100
 scene.render.film_transparent=False
 scene.world=bpy.data.worlds.new('studio_world');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.19,.20,.23,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.55
 scene.view_settings.view_transform='AgX'
 # Neutral matte floor.
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));floor=bpy.context.object;floor.name='preview_floor'
 mat=bpy.data.materials.new('neutral slate');mat.diffuse_color=(.095,.115,.14,1);mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.095,.115,.14,1);mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.88;floor.data.materials.append(mat)
 area('key',(3,-4,7),1200,5,(0,0,1));area('fill',(-4,-1,4),680,5,(0,0,1));area('rim',(0,5,5),1250,4,(0,0,1))
 bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=3.65;cam.data.lens=50;cam.data.clip_end=100
 ad=rig.animation_data
 for track in ad.nla_tracks:track.mute=True
 saddle=bpy.data.objects['saddle'];sad=saddle.animation_data
 if sad:
  for track in sad.nla_tracks:track.mute=True
 reports[role]={'bones':[b.name for b in rig.data.bones],'actions':sorted([a.name for a in bpy.data.actions]),'saddle_parent':bpy.data.objects['saddle'].parent.name,'saddle_bone_source':'spine2','saddle_marker_native_parent':bpy.data.objects['saddle'].parent.name,'mesh_triangles':sum(len(o.data.polygons) for o in mesh),'frames':{}}
 for motion in (['idle'] if test else ['idle','walk','run']):
  action=bpy.data.actions[motion+'_horse'];ad.action=action
  if sad and bpy.data.actions.get(motion+'_saddle'):sad.action=bpy.data.actions[motion+'_saddle']
  start,end=action.frame_range;frame=start+(end-start)*({'idle':.17,'walk':.35,'run':.23}[motion]);scene.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update()
  # evaluate saddle point and pose motion. Native imported animation evaluated.
  reports[role]['frames'][motion]={'frame':frame,'duration_frames':end-start,'saddle_world_xyz':list(bpy.data.objects['saddle'].matrix_world.translation),'pose':{k:list(rig.pose.bones[k].matrix.translation) for k in ['head','spine2','fpaw_l','hpaw_l']}}
  for view in (['threequarter'] if test else ['front','side','threequarter']):
   if view=='front':cam.location=(0,-6,1.72);cam.data.ortho_scale=3.70;target=(0,0,1.30)
   elif view=='side':cam.location=(6,0,1.70);cam.data.ortho_scale=(4.20 if motion=='run' else 3.95);target=(0,-.1,1.27)
   else:cam.location=(4.24,-4.24,1.65);cam.data.ortho_scale=4.05;target=(0,-.10,1.27)
   look(cam,target);scene.render.filepath=str(out/(role+'_'+motion+'_'+view+'.png'));bpy.ops.render.render(write_still=True)
 (out/('native_blender_'+role+'.json')).write_text(json.dumps(reports[role],indent=2))
