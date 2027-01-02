import bpy,sys,json
from pathlib import Path
base=Path(__file__).resolve().parent
report={}
for filename in ['input/horse.glb','output/cavalry_mount.glb','output/knight_mount.glb']:
 report[filename]={}
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(base/filename))
 rig=bpy.data.objects['horse'];ad=rig.animation_data
 for tr in ad.nla_tracks:tr.mute=True
 print(filename)
 for motion in ['idle','walk','run']:
  a=bpy.data.actions[motion+'_horse'];ad.action=a
  vals=[]
  for fraction in [0,.1,.17,.23,.35,.5,.75,.9]:
   f=a.frame_range[0]+(a.frame_range[1]-a.frame_range[0])*fraction;bpy.context.scene.frame_set(int(f),subframe=f-int(f));dg=bpy.context.evaluated_depsgraph_get()
   z=[]
   for obj in bpy.context.scene.objects:
    if obj.type!='MESH' or obj.name=='Icosphere':continue
    ev=obj.evaluated_get(dg);me=ev.to_mesh();z.extend([(ev.matrix_world@v.co).z for v in me.vertices]);ev.to_mesh_clear()
   vals.append(round(min(z),4))
  print(motion,vals)
  report[filename][motion]=vals

(base/"output/ground_samples.json").write_text(json.dumps({"fractions":[0,.1,.17,.23,.35,.5,.75,.9],"minimum_world_z_m":report},indent=2)+"\n")
