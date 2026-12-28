import bpy,sys
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
r=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
assert len(r.data.bones)==11
a={v.name:v for v in r.animation_data.nla_tracks}
assert set(a)=={'Idle','SurfaceRise','TwinWave','FogPulse','GreatSwell','Dissolve'}
for n,track in a.items():
 for x in a.values():x.mute=x!=track
 st=track.strips[0]
 def pose(f):
  bpy.context.scene.frame_set(round(f));return [z for b in r.pose.bones for row in b.matrix for z in row]
 orig=pose(st.frame_start);delta=max(abs(a-b) for t in (.25,.5,.75,1) for a,b in zip(orig,pose(st.frame_start+(st.frame_end-st.frame_start)*t)))
 assert delta>.01,(n,delta)
 print(n,round(delta,4))
ms=[o for o in bpy.context.scene.objects if o.type=='MESH']
for o in ms:o.data.calc_loop_triangles()
print('TRIANGLES',sum(len(o.data.loop_triangles) for o in ms))
