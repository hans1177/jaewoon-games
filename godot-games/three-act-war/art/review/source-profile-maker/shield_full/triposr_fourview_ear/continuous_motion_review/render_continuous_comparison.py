import bpy,pathlib,math,json,hashlib
from mathutils import Vector
P=pathlib.Path(__file__).parent;src=P/'continuous_review.glb';assert hashlib.sha256(src.read_bytes()).hexdigest()=='bbcbb69b4969ffc99c6b91efbc95ce6e554df4cbba3863af50760ebec7c1b476';r=json.loads((P/'continuous_review.json').read_text());tl=r['timeline'];sources=r['source_clips'];new=r['output_clip'];bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(src));s=bpy.context.scene;rig=next(o for o in s.objects if o.type=='ARMATURE')
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for tr in o.animation_data.nla_tracks:tr.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.matrix_basis.identity()
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=2.65;s.camera=cam;cam.location=(2.8,-5.8,1.45);point(cam,(.05,0,.95))
for loc,pow,size in [((2,-4,4),220,4.0),((-3,-1,2),125,3.0),((1,3,3),180,3.0)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.9))
s.world=bpy.data.worlds.new('review');s.world.use_nodes=True;s.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.25,.25,.25,1);s.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.5;s.view_settings.view_transform='AgX';s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=6;s.cycles.use_denoising=False;s.cycles.seed=3;s.render.threads_mode='FIXED';s.render.threads=6;s.render.resolution_y=432;s.render.resolution_x=360;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.render.fps=24
acts={}
for name in sources+[new]:
 cand=[a for a in bpy.data.actions if a.name==name or a.name.startswith(name+'_') or a.name.startswith(name+' ')];assert len(cand)==1,(name,[a.name for a in cand]);acts[name]=cand[0]
count=math.ceil(tl['end']*24);dur={k:(a.frame_range[1]-a.frame_range[0])/24 for k,a in acts.items()};print('ACTUAL',count,dur,flush=True)
for ver in ['before','after']:
 dirs=P/(ver+'_frames');dirs.mkdir(exist_ok=True)
 for i in range(count):
  t=min(i/24,tl['end']);name=new;x=t
  if ver=='before':
   if t<tl['walk_run_start']:name=sources[0];x=t%dur[name]
   elif t<tl['action_exact_start']:name=sources[1];x=(t-tl['walk_run_start'])%dur[name]
   else:name=sources[2];x=min(t-tl['action_exact_start'],dur[name])
  a=acts[name];rig.animation_data.action=a;f0,f1=a.frame_range;frame=min(f0+x*24,f1);s.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update();s.render.filepath=str(dirs/f'frame_{i:04d}.png');bpy.ops.render.render(write_still=True)
(P/'continuous-render-receipt.json').write_text(json.dumps({'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'actual_render_fps':24,'frames_each':count,'seconds':count/24,'before':'hard cuts at source walk/run and exact action start','after':new,'same_camera_lighting':True,'silent':True,'native_raster':False},indent=2))
