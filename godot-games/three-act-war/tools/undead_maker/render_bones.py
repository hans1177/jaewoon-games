"""Native Blender imported GLB render and inspection. No game runtime touched."""
import bpy,sys,math,json
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
model=Path(args[args.index('--model')+1]) if '--model' in args else out/'bones.glb'
if '--output' in args:out=Path(args[args.index('--output')+1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(model))
scene=bpy.context.scene
rig=next(o for o in scene.objects if o.type=='ARMATURE');mesh=[o for o in scene.objects if o.type=='MESH']
ad=rig.animation_data
for t in ad.nla_tracks:t.mute=True
print('RIG',rig.name,len(rig.data.bones),'MESH',[(o.name,len(o.data.polygons)) for o in mesh],'ACT',[a.name for a in bpy.data.actions],flush=True)
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=540;scene.render.resolution_y=640;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('studio');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.76,.76,.76,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.65
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.35
def look(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,power,size,target):
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;look(o,target)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));floor=bpy.context.object;floor.name='preview_floor'
mat=bpy.data.materials.new('neutral shale');mat.use_nodes=True;mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.54,.55,.57,1);mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.658;floor.data.materials.append(mat)
area('key',(3,-4,5),650,4,(0,0,1));area('fill',(-4,-2,3.5),420,4,(0,0,1));area('rim',(0,4,5),640,3,(0,0,1))
bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.clip_end=100
# glTF +Z forward converts to Blender -Y. For face closeups use animated head world.
viewdirs={'front':(0,-1,0),'side':(1,0,0),'rear':(0,1,0),'threequarter':(.707,-.707,0)}
reports={'bones':[b.name for b in rig.data.bones],'mesh_triangles':sum(len(o.data.polygons) for o in mesh),'actions':sorted(a.name for a in bpy.data.actions),'frames':{}}
def set_motion(motion,frac):
 a=next(x for x in bpy.data.actions if x.name==motion or x.name.startswith(motion+'_'));ad.action=a
 start,end=a.frame_range;frame=start+(end-start)*frac;scene.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update()
 return frame
for motion in (['idle'] if '--test' in args or '--idle-only' in args else ['idle','walk','attack']):
 frame=set_motion(motion,{'idle':.12,'walk':.35,'attack':.36}[motion]);head=rig.matrix_world@rig.pose.bones['head'].head
 reports['frames'][motion]={'frame':frame,'head_world':list(head)}
 for v in (['threequarter'] if '--test' in args else list(viewdirs)):
  dv=Vector(viewdirs[v]);target=Vector((0,0,.99));cam.location=target+dv*5+Vector((0,0,.17));cam.data.ortho_scale=2.65;look(cam,target);scene.render.filepath=str(out/('bones_'+motion+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
# Face closeups from idle exact pose, rendered as direct native screenshot.
set_motion('idle',.12);head=rig.matrix_world@rig.pose.bones['head'].head
for v in ([] if '--skip-face' in args else ['front','side'] if '--test' in args else ['front','threequarter','side']):
 dv=Vector(viewdirs[v]);target=head+Vector((0,-.06,.07));cam.location=target+dv*4;cam.data.ortho_scale=.57;look(cam,target);scene.render.filepath=str(out/('bones_face_'+v+'.png'));bpy.ops.render.render(write_still=True)
(out/'bones_native_blender.json').write_text(json.dumps(reports,indent=2))
