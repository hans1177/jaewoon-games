"""Actual native Blender render on exact emitted body/gear review candidate."""
import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parent;args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else[];out=Path(args[args.index('--output')+1]) if '--output' in args else R/'output/renders';out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str((R.parent if '--baseline' in args else R)/'output/mortia.glb'));scene=bpy.context.scene
rig=next(o for o in scene.objects if o.type=='ARMATURE');mesh=[o for o in scene.objects if o.type=='MESH'];ad=rig.animation_data
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=450;scene.render.resolution_y=540;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.77,.77,.77,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.70;scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.12
def look(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(n,p,power,size):
 bpy.ops.object.light_add(type='AREA',location=p);o=bpy.context.object;o.name=n;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,(0,0,.8))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002));o=bpy.context.object;mat=bpy.data.materials.new('neutral floor');mat.diffuse_color=(.51,.52,.54,1);o.data.materials.append(mat)
area('key',(3,-4,5),820,4);area('fill',(-4,-2,3.5),550,4);area('rim',(0,4,5),740,3)
bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO'
views={'front':(0,-1,0),'side':(1,0,0),'rear':(0,1,0),'threequarter':(.707,-.707,0)}
# imported ground parent may own its own action; enable matching NLA tracks, not only rig.
objs=[o for o in scene.objects if o.animation_data]
for o in objs:
 for t in o.animation_data.nla_tracks:t.mute=True
def frame(m,f):
 if m=='rest':
  rig.data.pose_position='REST'
  for o in objs:o.animation_data.action=None
  scene.frame_set(0);bpy.context.view_layer.update();return 0
 rig.data.pose_position='POSE';chosen=[]
 for o in objs:
  ad=o.animation_data
  a=next((x for x in bpy.data.actions if x.name==m+'_'+o.name),None)
  if not a:
   a=next((t.strips[0].action for t in ad.nla_tracks if t.strips and (t.name==m or t.name.startswith(m+'_'))),None)
  if a:ad.action=a;chosen.append((o.name,a.name))
  else:ad.action=None
 assert rig.animation_data.action,(m,chosen)
 a=rig.animation_data.action;s,e=a.frame_range;t=s+(e-s)*f;scene.frame_set(int(t),subframe=t-int(t));bpy.context.view_layer.update();print(m,chosen,t,flush=True);return t
def bounds():
 dep=bpy.context.evaluated_depsgraph_get();q=[]
 for o in mesh:
  e=o.evaluated_get(dep);q += [e.matrix_world@v.co for v in e.data.vertices]
 return Vector(tuple(min(p[k]for p in q)for k in range(3))),Vector(tuple(max(p[k]for p in q)for k in range(3)))
jobs=[('rest',0,list(views))]if '--rest'in args else [('idle',.3,['front','side','threequarter']),('walk',.35,['front','side','threequarter']),('run',.45,['front','side','threequarter']),('attack',.5,['front','side','threequarter']),('hit',.45,['front','side','threequarter']),('death',1.,['front','side','threequarter'])]
if '--close' in args:jobs=[('rest',0,['rear'])]
r={'bones':[b.name for b in rig.data.bones],'triangles':sum(len(o.data.polygons)for o in mesh),'actions':sorted(a.name for a in bpy.data.actions),'frames':{}}
for m,t,vs in jobs:
 f=frame(m,t);lo,hi=bounds();target=(lo+hi)*.5
 if m!='death':target.z=max(.81,(lo.z+hi.z)*.5)
 r['frames'][m]={'frame':f,'bounds_min':list(lo),'bounds_max':list(hi),'views':vs}
 for v in vs:
  dv=Vector(views[v]);cam.location=target+dv*5+Vector((0,0,.08));cam.data.ortho_scale=max(2.18,max(hi.x-lo.x,hi.y-lo.y)*1.3)if m=='death'else max(2.18,(hi.z-lo.z)*1.16);look(cam,target)
  if '--close' in args:
   target=Vector((0,0,1.15));cam.location=target+dv*5+Vector((0,0,.08));cam.data.ortho_scale=1.0;look(cam,target);scene.render.resolution_x=600;scene.render.resolution_y=600
  scene.render.filepath=str(out/f'mortia_{m}_{v}.png');bpy.ops.render.render(write_still=True)
(out/'mortia_native_blender.json').write_text(json.dumps(r,indent=2));print('ACTUAL_RENDER',len(r['frames']),flush=True)
