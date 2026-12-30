extends SceneTree
## Optional isolated native playback of the exact cephalopod candidate, no game placement.
func _initialize():
 var args=OS.get_cmdline_user_args()
 if args.size()!=3:
  quit(2);return
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 if doc.append_from_file(args[0],state)!=OK:
  quit(1);return
 var scene=doc.generate_scene(state)
 root.add_child(scene)
 await process_frame
 var aps=scene.find_children("*","AnimationPlayer",true,false)
 var sks=scene.find_children("*","Skeleton3D",true,false)
 if aps.size()!=1 or sks.size()!=1:
  quit(1);return
 var ap:AnimationPlayer=aps[0]
 var sk:Skeleton3D=sks[0]
 var fails=0
 var arm_count=int(args[2])
 var tips=[]
 for i in range(1,arm_count+1):
  var idx=sk.find_bone("arm_%d_4"%i)
  if idx<0:fails+=1
  else:tips.append(idx)
 if sk.get_bone_count()!=int(args[1]):fails+=1
 var rows=[]
 for name in ["Idle","Swim_Slow","Swim_Fast","Feed","Alert","Flee_Start"]:
  if not ap.has_animation(name):
   fails+=1;continue
  var anim=ap.get_animation(name)
  var loop=name in ["Idle","Swim_Slow","Swim_Fast","Feed"]
  anim.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
  ap.play(name,0.0,1.0)
  ap.advance(0.0)
  sk.force_update_all_bone_transforms()
  var starts=[]
  var maxdist=[]
  for tip in tips:
   starts.append(sk.get_bone_global_pose(tip).origin)
   maxdist.append(0.0)
  for k in range(24):
   ap.advance(anim.length/24.0)
   sk.force_update_all_bone_transforms()
   for i in range(tips.size()):
    maxdist[i]=maxf(maxdist[i],sk.get_bone_global_pose(tips[i]).origin.distance_to(starts[i]))
  var ending=[]
  var ok=tips.size()==arm_count
  for i in range(tips.size()):
   ending.append(sk.get_bone_global_pose(tips[i]).origin.distance_to(starts[i]))
   if maxdist[i]<=0.001 or (loop and ending[i]>.002):ok=false
  if not ok:fails+=1
  rows.append({"clip":name,"advance_steps":24,"each_arm_max_displacement":maxdist,"loop_endpoint":ending,"pass":ok})
 var mesh_count=0
 var tris=0
 for m in scene.find_children("*","MeshInstance3D",true,false):
  mesh_count+=1
  for i in range(m.mesh.get_surface_count()):
   tris+=m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
 print(JSON.stringify({"bones":sk.get_bone_count(),"arm_count":tips.size(),"triangles":tris,"mesh_count":mesh_count,"rows":rows,"failures":fails,"method":"actual AnimationPlayer.advance with per-arm global pose; no visual/gameplay proof"}))
 scene.queue_free()
 quit(0 if fails==0 and rows.size()==6 else 1)

