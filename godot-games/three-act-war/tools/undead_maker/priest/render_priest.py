"""Native Blender source-specific review render of emitted Royal model, no game edits."""
import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parent;P=R/'output';args=sys.argv[sys.argv.index('--')+1:]if '--'in sys.argv else[];folder=Path(args[args.index('--output')+1])if '--output'in args else P/'renders';folder.mkdir(parents=True,exist_ok=True)
model=Path(args[args.index('--model')+1])if '--model'in args else P/'priest.glb';bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(model));scene=bpy.context.scene
rig=next(o for o in scene.objects if o.type=='ARMATURE');mesh=[o for o in scene.objects if o.type=='MESH' and ('Body' in o.name or 'priest_mesh' in o.name)];ad=rig.animation_data
for t in ad.nla_tracks:t.mute=True
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=450;scene.render.resolution_y=540;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.77,.77,.77,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.70;scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.05
def look(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(n,p,power,size):
 bpy.ops.object.light_add(type='AREA',location=p);o=bpy.context.object;o.name=n;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,(0,0,1))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002));o=bpy.context.object;mat=bpy.data.materials.new('neutral floor');mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.50,.52,.53,1);mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.72;o.data.materials.append(mat)
area('key',(3,-4,5),850,4);area('fill',(-4,-2,3.5),600,4);area('rim',(0,4,5),780,3)
bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.clip_end=100
views={'front':(0,-1,0),'side':(1,0,0),'rear':(0,1,0),'threequarter':(.707,-.707,0)}
def frame(m,f):
 if m=='rest':
  rig.data.pose_position='REST';scene.frame_set(0);bpy.context.view_layer.update();return 0.
 rig.data.pose_position='POSE';a=next(x for x in bpy.data.actions if x.name==m or x.name.startswith(m+'_'));ad.action=a;s,e=a.frame_range;p=s+(e-s)*f;scene.frame_set(int(p),subframe=p-int(p));bpy.context.view_layer.update();return p
def bounds():
 dep=bpy.context.evaluated_depsgraph_get();q=[]
 for o in mesh:
  e=o.evaluated_get(dep);q += [e.matrix_world@v.co for v in e.data.vertices]
 lo=Vector(tuple(min(p[k] for p in q) for k in range(3)));hi=Vector(tuple(max(p[k] for p in q) for k in range(3)));return lo,hi
job=[('rest',0,list(views))]if '--rest'in args else [('idle',.15,['front','side','threequarter']),('walk',.35,['front','side','threequarter']),('run',.45,['front','side','threequarter']),('attack',.45,['front','side','threequarter']),('block',.45,['front','side','threequarter']),('hit',.45,['front','side','threequarter']),('death',1.,['front','side','threequarter'])]
if '--head'in args:job=[('idle',.15,['front','side','threequarter'])]
if '--body'in args:job=[('rest',0,['front','side','rear','threequarter'])]
if '--death'in args:job=[('death',1.,['front','side','threequarter'])]
if '--test'in args:job=[('rest',0,['front','threequarter']),('idle',.15,['front','threequarter'])]
r={'model':model.name,'bones':[b.name for b in rig.data.bones],'triangles':sum(len(o.data.polygons)for o in mesh),'actions':sorted(a.name for a in bpy.data.actions),'frames':{}}
for m,t,vs in job:
 p=frame(m,t);lo,hi=bounds();target=(lo+hi)*.5
 if m!='death':target.z=(lo.z+hi.z)*.5
 if '--head'in args:target=rig.matrix_world@rig.pose.bones['head'].head+Vector((0,0,.09))
 if '--body'in args:target=Vector((0,0,.84))
 r['frames'][m]={'frame':p,'bounds_min':list(lo),'bounds_max':list(hi),'views':vs}
 for v in vs:
  dv=Vector(views[v]);cam.location=target+dv*5+Vector((0,0,.12));cam.data.ortho_scale=.58 if '--head'in args else 2.15 if '--body'in args else max(2.9,(hi.z-lo.z)*1.26,max(hi.x-lo.x,hi.y-lo.y)*1.35);look(cam,target);scene.render.filepath=str(folder/('priest_'+m+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
(folder/'priest_native_blender.json').write_text(json.dumps(r,indent=2));print(json.dumps(r),flush=True)
