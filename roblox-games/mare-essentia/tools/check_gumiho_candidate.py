import bpy
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath='/tmp/gumiho-animated.glb')
rigs=[x for x in bpy.context.scene.objects if x.type=='ARMATURE']
assert len(rigs)==1 and len(rigs[0].data.bones)==42
rig=rigs[0]; clips={tr.name:tr for tr in rig.animation_data.nla_tracks}
assert set(clips)=={'Idle','Run','Lunge','HitReact','Collapse','TailSweep','MoonLeap','TailFlurry'},clips
for name,tr in clips.items():
 for t in clips.values():t.mute=t!=tr
 f0,f1=tr.strips[0].frame_start,tr.strips[0].frame_end
 def pose(f):
  bpy.context.scene.frame_set(round(f))
  return [v for b in rig.pose.bones for row in b.matrix for v in row]
 poses=[pose(f0+(f1-f0)*i/4) for i in range(5)]
 change=max(abs(a-b) for p in poses[1:] for a,b in zip(poses[0],p))
 assert change>.014,(name,change)
 print('VERIFIED',name,round(change,4))
