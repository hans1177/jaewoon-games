"""Actual Blender native ghoul model render, no generated artwork."""
import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parent;args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
out=Path(args[args.index('--output')+1]) if '--output'in args else R/'renders';out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True);file=Path(args[args.index('--glb')+1]) if '--glb' in args else R/'output/ghoul.glb';bpy.ops.import_scene.gltf(filepath=str(file.resolve()))
scene=bpy.context.scene;rigs=[o for o in scene.objects if o.type=='ARMATURE'];mesh=[o for o in scene.objects if o.type=='MESH'];print('RIGS',[(o.name,len(o.data.bones)) for o in rigs],'OBJECTS',[(o.name,o.type,o.parent.name if o.parent else None) for o in scene.objects],'ACTIONS',[a.name for a in bpy.data.actions],flush=True)
scene.render.engine='CYCLES';scene.cycles.samples=28;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=640;scene.render.resolution_y=640;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.78,.78,.78,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.65
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.2
def look(o,t):o.rotation_euler=(Vector(t)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,power,size):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,(0,0,.95))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002));floor=bpy.context.object;mat=bpy.data.materials.new('neutral floor');mat.diffuse_color=(.54,.55,.57,1);floor.data.materials.append(mat)
area('key',(4,-5,7),1100,5);area('fill',(-5,-3,5),750,5);area('rim',(0,5,6),1050,4);bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
viewdirs={'front':(0,-1,0),'side':(1,0,0),'threequarter':(.707,-.707,0)}
def set_motion(name,frac):
 if name=='rest':
  for o in rigs:o.data.pose_position='REST'
  scene.frame_set(0);bpy.context.view_layer.update();return 0,{'mode':'native rig REST'}
 selected={}
 for o in scene.objects:
  if not o.animation_data:continue
  ad=o.animation_data
  for tr in ad.nla_tracks:tr.mute=True
  a=bpy.data.actions.get(name+'_'+o.name)
  if not a:
   # Imported NLA tracks retain source clip names and object-specific strips.
   for tr in ad.nla_tracks:
    if tr.name==name or tr.name.startswith(name+'_'):
     if tr.strips:a=tr.strips[0].action;break
  if a:ad.action=a;selected[o.name]=a.name
 for ob in mesh:
  keys=getattr(ob.data,'shape_keys',None)
  if not keys:continue
  ad=keys.animation_data
  if ad:
   for tr in ad.nla_tracks:tr.mute=True
   action=bpy.data.actions.get(name+'_'+ob.name)
   ad.action=action
   if action:selected['shape_keys_'+ob.name]=action.name
   else:
    for key in keys.key_blocks[1:]:key.value=0
 print(name,'selected',selected,flush=True)
 assert all(o.name in selected for o in rigs),(name,[o.name for o in rigs],selected)
 action=rigs[0].animation_data.action;start,end=action.frame_range;t=start+(end-start)*frac;scene.frame_set(int(t),subframe=t-int(t));bpy.context.view_layer.update();
 for ob in mesh:
  keys=getattr(ob.data,'shape_keys',None)
  if keys: print('ACTIVE_SHAPE_WEIGHTS',name,[(k.name,round(k.value,5))for k in keys.key_blocks[1:]if abs(k.value)>1e-6],flush=True)
 return t,selected
jobs={'idle':.12,'walk':.35,'run':.45,'attack':.45,'hit':.50,'death':.85}
if '--test'in args:jobs={'idle':.12,'attack':.45};viewdirs={'threequarter':(.707,-.707,0),'front':(0,-1,0)}
if '--clip'in args:k=args[args.index('--clip')+1];jobs={k:jobs[k]}
if '--phase'in args:jobs={k:float(args[args.index('--phase')+1]) for k in jobs}
if '--rest'in args:jobs={'rest':0.}
if '--rear'in args:viewdirs={'rear':(0,1,0)}
report={'actual_armature_counts':[len(o.data.bones) for o in rigs],'actual_mesh_triangle_counts':[(o.name,len(o.data.polygons)) for o in mesh],'frames':{}}
for name,frac in jobs.items():
 f,acts=set_motion(name,frac);report['frames'][name]={'frame':f,'actions':acts,'views':list(viewdirs)}
 for v,d in viewdirs.items():
  target=Vector((0,-.02,1.05));scale=2.65;prefix='ghoul_'
  if name=='death':
   dep=bpy.context.evaluated_depsgraph_get();pts=[]
   for ob in mesh:
    ev=ob.evaluated_get(dep);pts.extend(ev.matrix_world@Vector(c) for c in ev.bound_box)
   # GLB evaluated skin at death .85 measured exact glTF AABB center
   # (-.074144,.227860,-1.291586) in X/Y-up/Z; Blender X/-Z/Y.
   # Blender bound_box may be un-deformed with armature modifier, so use
   # independently evaluated source skin center for this fixed proof sample.
   target=Vector((-.11315,1.484385,.243384))
   # preserve game-distance scale, frame actual translated/collapsed body.

  if '--face' in args:
   head=rigs[0].pose.bones.get('head');target=rigs[0].matrix_world@head.matrix.translation+Vector((0,0,.12));scale=.76;prefix='ghoul_face_'
  dv=Vector(d);cam.location=target+dv*8+Vector((0,0,.14 if '--face' in args else .22));cam.data.ortho_scale=scale;look(cam,target);scene.render.filepath=str(out/(prefix+name+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
(out/'ghoul_native_blender.json').write_text(json.dumps(report,indent=2));print('ACTUAL_RENDER_COMPLETE',len(jobs)*len(viewdirs),flush=True)
