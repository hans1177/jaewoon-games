import bpy,sys,pathlib,math
from mathutils import Vector
src,label=sys.argv[sys.argv.index('--')+1:sys.argv.index('--')+3];clips=sys.argv[sys.argv.index('--')+3:]
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(pathlib.Path(src).resolve()));s=bpy.context.scene;rigs=[o for o in s.objects if o.type=='ARMATURE'];print('RIGS',[(o.name,len(o.data.bones)) for o in rigs],flush=True)
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.matrix_basis.identity()
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=2.50;s.camera=cam
for loc,pow,size in [((2,-4,4),220,4.0),((-3,-1,2),125,3.0),((1,3,3),180,3.0)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.9))
s.world=bpy.data.worlds.new('review');s.world.use_nodes=True;s.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.25,.25,.25,1);s.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.5;s.view_settings.view_transform='AgX';s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=8;s.cycles.use_denoising=False;s.cycles.seed=3;s.render.threads_mode='FIXED';s.render.threads=6;s.render.resolution_y=640;s.render.resolution_x=540;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.render.fps=24
for clip in clips:
 assert len(rigs)==1,(rigs,clip)
 rig=rigs[0];acts=[a for a in bpy.data.actions if a.name==clip or a.name.startswith(clip+'_') or a.name.startswith(clip+' ')];assert len(acts)==1,(clip,[a.name for a in acts]);a=acts[0];rig.animation_data_create();rig.animation_data.action=a;f0,f1=a.frame_range;frame=f0+(f1-f0)*.27;s.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update();print('ACTUAL',clip,frame,flush=True)
 for k,loc in enumerate([(0,-5.8,1.48),(2.8,-5.8,1.45)]):
  cam.location=loc;point(cam,(.05,0,.95));s.render.filepath=str(pathlib.Path(f'{label}_{clip}_{k}.png').resolve());bpy.ops.render.render(write_still=True)
