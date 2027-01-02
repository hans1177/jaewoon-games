extends SceneTree
## Actual upright body/tail/dorsal fin playback in isolated Godot; not gameplay.
func _initialize():
 var args=OS.get_cmdline_user_args()
 if args.size()!=1:
  quit(2);return
 var doc=GLTFDocument.new()
 var st=GLTFState.new()
 if doc.append_from_file(args[0],st)!=OK:
  quit(2);return
 var scene=doc.generate_scene(st)
 root.add_child(scene)
 await process_frame
 var aps=scene.find_children("*","AnimationPlayer",true,false)
 var sks=scene.find_children("*","Skeleton3D",true,false)
 if aps.size()!=1 or sks.size()!=1:
  quit(2);return
 var ap:AnimationPlayer=aps[0]
 var sk:Skeleton3D=sks[0]
 var rt=sk.find_bone("root")
 var t=sk.find_bone("tail_19")
 var mid=sk.find_bone("tail_13")
 var fin=sk.find_bone("dorsal_1")
 if min(rt,t,mid,fin)<0:
  quit(2);return
 var rows=[]
 var fail=0
 for name in ["Hover","Swim_Up","Swim_Down","Turn_L","Turn_R","Tail_Curl","Tail_Release","Rest"]:
  if not ap.has_animation(name):
   fail+=1;continue
  var an=ap.get_animation(name)
  var loop=name in ["Hover","Swim_Up","Swim_Down","Rest"]
  an.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
  ap.play(name,0.0,1.0);ap.advance(0)
  sk.force_update_all_bone_transforms()
  var start=sk.get_bone_global_pose(t).origin
  var start_dist=start.distance_to(sk.get_bone_global_pose(mid).origin)
  var max_delta=0.0
  var fmin=INF
  var fmax=-INF
  var nmin=INF
  var nmax=-INF
  for k in range(73):
   if k>0:ap.advance(an.length/72.0)
   sk.force_update_all_bone_transforms()
   var tp=sk.get_bone_global_pose(t).origin
   max_delta=maxf(max_delta,tp.distance_to(start))
   var fa=sk.get_bone_pose_rotation(fin).get_euler().y
   fmin=minf(fmin,fa);fmax=maxf(fmax,fa)
   var ra=sk.get_bone_pose_rotation(rt).get_euler().x
   nmin=minf(nmin,ra);nmax=maxf(nmax,ra)
  var end=sk.get_bone_global_pose(t).origin
  var end_dist=end.distance_to(sk.get_bone_global_pose(mid).origin)
  var ok=fmax-fmin>.015 and max_delta>.00001 and (not loop or end.distance_to(start)<.0001)
  if name=="Tail_Curl":ok=ok and end_dist<start_dist-.00015
  if name=="Tail_Release":ok=ok and end_dist>start_dist+.00015
  if not ok:fail+=1
  rows.append({"clip":name,"tail_max_displacement_m":max_delta,"tail_endpoint_delta_m":end.distance_to(start),"tail_tip_to_distal_mid_change_m":end_dist-start_dist,"fin_yaw_span_rad":fmax-fmin,"root_pitch_span_rad":nmax-nmin,"pass":ok})
 var tris=0
 var surfaces=0
 for m in scene.find_children("*","MeshInstance3D",true,false):
  surfaces+=m.mesh.get_surface_count()
  for j in range(m.mesh.get_surface_count()):tris+=m.mesh.surface_get_arrays(j)[Mesh.ARRAY_INDEX].size()/3
 print(JSON.stringify({"bones":sk.get_bone_count(),"triangles":tris,"surfaces":surfaces,"rows":rows,"failures":fail}))
 scene.queue_free()
 quit(0 if fail==0 and rows.size()==8 and sk.get_bone_count()==24 else 1)
