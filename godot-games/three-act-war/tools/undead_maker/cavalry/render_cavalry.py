"""Actual Blender native mounted model render, no generated artwork."""
import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parent;args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
out=Path(args[args.index('--output')+1]) if '--output'in args else R/'renders';out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(R/'output/cavalry.glb'))
scene=bpy.context.scene;rigs=[o for o in scene.objects if o.type=='ARMATURE'];mesh=[o for o in scene.objects if o.type=='MESH'];print('RIGS',[(o.name,len(o.data.bones)) for o in rigs],'OBJECTS',[(o.name,o.type,o.parent.name if o.parent else None) for o in scene.objects],'ACTIONS',[a.name for a in bpy.data.actions],flush=True)
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=640;scene.render.resolution_y=640;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.76,.76,.76,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.65
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.2
def look(o,t):o.rotation_euler=(Vector(t)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,power,size):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,(0,0,1.7))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002));floor=bpy.context.object;mat=bpy.data.materials.new('neutral floor');mat.diffuse_color=(.54,.55,.57,1);floor.data.materials.append(mat)
area('key',(4,-5,7),1100,5);area('fill',(-5,-3,5),750,5);area('rim',(0,5,6),1050,4);bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
viewdirs={'front':(0,-1,0),'side':(1,0,0),'threequarter':(.707,-.707,0)}
def set_motion(name,frac):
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
 print(name,'selected',selected,flush=True)
 assert all(o.name in selected for o in rigs),(name,[o.name for o in rigs],selected)
 action=rigs[0].animation_data.action;start,end=action.frame_range;t=start+(end-start)*frac;scene.frame_set(int(t),subframe=t-int(t));bpy.context.view_layer.update();return t,selected
jobs={'idle':.12,'walk':.35,'run':.45,'attack':.45,'hit':.50,'death':.85}
if '--test'in args:jobs={'idle':.12,'death':.85};viewdirs={'threequarter':(.707,-.707,0),'side':(1,0,0)}
if '--clip'in args:k=args[args.index('--clip')+1];jobs={k:jobs[k]}
if '--rear'in args:viewdirs={'rear':(0,1,0)}
if '--death-final'in args:jobs={'death':1.0};viewdirs={'left_side':(-1,0,0),'left_threequarter':(-.707,-.707,0),'front':(0,-1,0)}
if '--head'in args:jobs={'idle':.12};viewdirs={'front':(0,-1,0),'side':(1,0,0),'threequarter':(.707,-.707,0)}
report={'actual_armature_counts':[len(o.data.bones) for o in rigs],'actual_mesh_triangle_counts':[(o.name,len(o.data.polygons)) for o in mesh],'frames':{}}
for name,frac in jobs.items():
 f,acts=set_motion(name,frac);report['frames'][name]={'frame':f,'actions':acts,'views':list(viewdirs)}
 for v,d in viewdirs.items():
  target=Vector((0,-.14,1.75));dv=Vector(d);scale=4.65
  if '--death-final'in args:target=Vector((-.35,-.22,.50));scale=5.1
  if '--head'in args:
   rr=next(r for r in rigs if len(r.data.bones)==69);target=rr.matrix_world@rr.pose.bones['rider_head'].head+Vector((0,0,.10));scale=.70
  cam.location=target+dv*8+Vector((0,0,.10));cam.data.ortho_scale=scale;look(cam,target);scene.render.filepath=str(out/('cavalry_'+name+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
(out/'cavalry_native_blender.json').write_text(json.dumps(report,indent=2));print('ACTUAL_RENDER_COMPLETE',len(jobs)*len(viewdirs),flush=True)
