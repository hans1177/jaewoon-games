import bpy,os,pathlib,math,json,hashlib
from mathutils import Vector
P=pathlib.Path(__file__).parent
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);src=pathlib.Path(os.environ['FINAL_MODEL']);assert hashlib.sha256(src.read_bytes()).hexdigest()==os.environ['FINAL_SHA'];bpy.ops.import_scene.gltf(filepath=str(src));s=bpy.context.scene;rig=next(o for o in s.objects if o.type=='ARMATURE')
print('ACTIONS',[(a.name,tuple(a.frame_range)) for a in bpy.data.actions],flush=True)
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
s.world.use_nodes=True;s.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.25,.25,.25,1);s.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.5;s.view_settings.view_transform='AgX';s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=12;s.cycles.use_denoising=False;s.cycles.seed=3;s.render.threads_mode='FIXED';s.render.threads=8;s.render.resolution_y=520;s.render.resolution_x=432;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.render.fps=24
dirs=P/'phase_guard_video_frames';dirs.mkdir(exist_ok=True)
segments=[('mare_walk_run_shield2_phase_guard_review',108)]
index=0;report=[]
for clip,count in segments:
 candidates=[a for a in bpy.data.actions if a.name==clip or a.name.startswith(clip+'_') or a.name.startswith(clip+' ')]
 assert len(candidates)==1,(clip,[a.name for a in candidates]);a=candidates[0];rig.animation_data.action=a;f0,f1=a.frame_range;length=(f1-f0)/24;report.append(dict(clip=clip,action=a.name,actual_frame_range=[f0,f1],actual_duration=length,render_frames=count))
 for k in range(count):
  # Existing native clip at original timing, repeated in-place for periodic preview. No new keys.
  t=f0+min(k,f1-f0)
  s.frame_set(int(t),subframe=t-int(t));bpy.context.view_layer.update();s.render.filepath=str(dirs/f'frame_{index:04d}.png');bpy.ops.render.render(write_still=True);index+=1
(P/'phase_guard_video_receipt.json').write_text(json.dumps({'source':str(src.name),'source_sha256':os.environ['FINAL_SHA'],'clips':report,'render_fps':24,'frames':index,'duration_s':index/24,'silent':True,'native_raster':False},indent=2))
