"""Actual native Blender before/after comparison using same cameras and source animation phases."""
import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:]
role,variant=args[0:2];path=R/(role+('_structural' if variant=='after' else '')+'.glb');out=R/'renders';out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path))
scene=bpy.context.scene;rig=next(o for o in scene.objects if o.type=='ARMATURE');ad=rig.animation_data
scene.render.engine='CYCLES';scene.cycles.samples=48;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=480;scene.render.resolution_y=480;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.76,.76,.76,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.65
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.2
def look(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,power,size):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,(0,0,1))
area('key',(3,-4,5),650,4);area('fill',(-4,-2,3.5),420,4);area('rim',(0,4,5),640,3);bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
def set_motion(motion,frac):
 for o in scene.objects:
  if o.animation_data:
   for t in o.animation_data.nla_tracks:t.mute=True
   a=bpy.data.actions.get(motion+'_'+o.name)
   if not a and o==rig:a=bpy.data.actions.get(motion) or bpy.data.actions.get(motion+'_human')
   if a:o.animation_data.action=a
 a=ad.action;assert a and a.name.startswith(motion),(motion,a.name if a else None)
 s,e=a.frame_range;f=s+(e-s)*frac;scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update();return f
jobs=[('cloth_idle','idle',.12,'pelvis',Vector((.6,.8,.02)),.60,Vector((0,.08,-.11))),('cloth_walk','walk',.35,'pelvis',Vector((-.6,.8,.04)),.60,Vector((0,.08,-.11)))]
if role=='bone_archer':jobs += [('wrist_walk','walk',.35,'hand_r',Vector((-.72,-.62,.22)),.35,Vector((0,0,0))),('wrist_fire','fire',.49,'hand_r',Vector((-.65,-.63,.34)),.35,Vector((0,0,0)))]
report={}
for label,motion,frac,bone,dv,scale,offset in jobs:
 f=set_motion(motion,frac);target=rig.matrix_world@rig.pose.bones[bone].head+offset;cam.location=target+dv.normalized()*4;cam.data.ortho_scale=scale;look(cam,target);scene.render.filepath=str(out/(role+'_'+variant+'_'+label+'.png'));bpy.ops.render.render(write_still=True);report[label]={'animation':motion,'frame':f,'target':list(target),'direction':list(dv),'scale':scale}
(out/(role+'_'+variant+'_render.json')).write_text(json.dumps(report,indent=2));print('ACTUAL_RENDER_COMPLETE',role,variant,len(report))
