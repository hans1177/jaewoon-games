extends SceneTree
func _initialize():call_deferred("run")
func run():
 var args=OS.get_cmdline_user_args()
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 if doc.append_from_file(args[0],state)!=OK:push_error("append failed");quit(1);return
 var model=doc.generate_scene(state)
 root.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
 var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
 var expected=["Idle","Walk","Run","Peck","Alert","Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"]
 var tris=0
 for mesh in model.find_children("*","MeshInstance3D",true,false):
  for si in range(mesh.mesh.get_surface_count()):
   tris+=mesh.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX].size()/3
 if sk.get_bone_count()!=39 or ap.get_animation_list().size()!=10:push_error("rig/clip mismatch");quit(2);return
 var data={}
 for clip in expected:
  if not ap.has_animation(clip):push_error("missing clip "+clip);quit(3);return
  var duration=ap.get_animation(clip).length
  var miny=999.0
  var maxy=-999.0
  var span_min=999.0
  var span_max=-999.0
  for i in range(17):
   ap.play(clip)
   ap.seek(duration*i/16.,true)
   ap.advance(0)
   sk.force_update_all_bone_transforms()
   var l=sk.get_bone_global_pose(sk.find_bone("wing_tip_L")).origin
   var r=sk.get_bone_global_pose(sk.find_bone("wing_tip_R")).origin
   miny=minf(miny,l.y)
   maxy=maxf(maxy,l.y)
   span_min=minf(span_min,abs(l.x-r.x))
   span_max=maxf(span_max,abs(l.x-r.x))
  data[clip]={"duration":duration,"tip_y_delta":maxy-miny,"wingspan_min":span_min,"wingspan_max":span_max}
 print("NATIVE_DOVE_PROOF ",JSON.stringify({"godot":Engine.get_version_info().string,"joints":sk.get_bone_count(),"triangles":tris,"clip_data":data}))
 if data["Fly_Flap"].tip_y_delta<.05 or data["Fly_Glide"].wingspan_max<data["Idle"].wingspan_max*1.5:push_error("flight extent failed");quit(4);return
 quit(0)
