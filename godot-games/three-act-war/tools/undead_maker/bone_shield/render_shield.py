"""Native Blender imported GLB render and inspection. No game runtime touched."""
import bpy,sys,math,json
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent;out=ROOT/'output'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
model=Path(args[args.index('--model')+1]) if '--model' in args else out/'bone_shield.glb'
if '--output' in args:out=Path(args[args.index('--output')+1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(model))
scene=bpy.context.scene
rig=next(o for o in scene.objects if o.type=='ARMATURE');mesh=[o for o in scene.objects if o.type=='MESH']
ad=rig.animation_data
for obj in scene.objects:
 if obj.animation_data:
  for t in obj.animation_data.nla_tracks:t.mute=True
print('RIG',rig.name,len(rig.data.bones),'MESH',[(o.name,len(o.data.polygons)) for o in mesh],'ACT',[a.name for a in bpy.data.actions],flush=True)
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=False;scene.render.image_settings.file_format='PNG';scene.render.resolution_x=480;scene.render.resolution_y=580;scene.render.resolution_percentage=100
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
 a=bpy.data.actions.get(motion+'_human') or bpy.data.actions.get(motion);assert a;ad.action=a
 for obj in scene.objects:
  if obj==rig or not obj.animation_data:continue
  pa=bpy.data.actions.get(motion+'_'+obj.name)
  if pa:obj.animation_data.action=pa
 start,end=a.frame_range;frame=start+(end-start)*frac;scene.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update()
 return frame
if '--repair-closeups' in args:
 def pos(key):return rig.matrix_world@rig.pose.bones[key].head
 # All proof cameras use the same source animation phase, optics and light for V6/V7.
 jobs=[
  ('neck_walk','walk',.35,['head','neck_01'],Vector((.707,-.707,.04)),.56,Vector((0,-.025,.011))),
  ('neck_attack','attack',.36,['head','neck_01'],Vector((1.,-.12,-.03)),.56,Vector((0,-.025,.011))),
  ('forearm_walk','walk',.35,['upperarm_r','lowerarm_r','hand_r'],Vector((-.6,-.8,.04)),.66,Vector((0,0,0))),
  ('thigh_walk','walk',.35,['thigh_l','calf_l','thigh_r','calf_r'],Vector((.707,-.707,.04)),.80,Vector((0,0,0))),
  ('shoulder_attack','attack',.36,['upperarm_l'],Vector((.75,.6,-.24)),.62,Vector((0,0,.015))),
  ('shoulder_walk','walk',.35,['upperarm_r'],Vector((-.75,-.6,-.22)),.62,Vector((0,0,.015))),
 ]
 scene.render.resolution_x=600;scene.render.resolution_y=600;scene.cycles.samples=24
 for label,motion,frac,keys,dv,scale,offset in jobs:
  frame=set_motion(motion,frac);target=sum((pos(k) for k in keys),Vector())/len(keys)+offset
  cam.location=target+dv.normalized()*4;cam.data.ortho_scale=scale;look(cam,target)
  scene.render.filepath=str(out/('repair_'+label+'.png'));bpy.ops.render.render(write_still=True)
  reports['frames'][label]={'frame':frame,'animation':motion,'camera_target':list(target),'view_direction':list(dv),'ortho_scale':scale}
 (out/'repair_render_receipt.json').write_text(json.dumps(reports,indent=2))
 raise SystemExit
if '--body-only' in args:
 # Diagnostic neutral rest only: hide the separate shield and flexible straps to compare
 # body silhouette against the approved unequipped source sheet; the GLB itself is unchanged.
 rig.data.pose_position='REST'
 for obj in scene.objects:
  if obj.name.startswith('shield_plate') or obj.name.startswith('shield_grip_strap'):obj.hide_render=True
 for v in ['front','side','rear']:
  dv=Vector(viewdirs[v]);target=Vector((0,0,.99));cam.location=target+dv*5+Vector((0,0,.03));cam.data.ortho_scale=2.65;look(cam,target);scene.render.filepath=str(out/('shield_body_'+v+'.png'));bpy.ops.render.render(write_still=True)
 raise SystemExit
for motion in (['idle'] if '--test' in args or '--idle-only' in args else ['idle','walk','run','block','attack']):
 frame=set_motion(motion,{'idle':.12,'walk':.35,'run':.45,'block':.52,'attack':.36}[motion]);head=rig.matrix_world@rig.pose.bones['head'].head
 reports['frames'][motion]={'frame':frame,'head_world':list(head)}
 for v in (['threequarter'] if '--test' in args else ['front','side','threequarter']):
  dv=Vector(viewdirs[v]);target=Vector((0,0,.99));cam.location=target+dv*5+Vector((0,0,.17));cam.data.ortho_scale=2.65;look(cam,target);scene.render.filepath=str(out/('shield_'+motion+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
# Face closeups from idle exact pose, rendered as direct native screenshot.
set_motion('idle',.12);head=rig.matrix_world@rig.pose.bones['head'].head
for v in ([] if '--skip-face' in args else ['front','side'] if '--test' in args else ['front','threequarter','side']):
 dv=Vector(viewdirs[v]);target=head+Vector((0,-.06,.07));cam.location=target+dv*4;cam.data.ortho_scale=.57;look(cam,target);scene.render.filepath=str(out/('shield_face_'+v+'.png'));bpy.ops.render.render(write_still=True)
(out/'shield_native_blender.json').write_text(json.dumps(reports,indent=2))
