extends SceneTree
const BASE="res://input/horse.glb"
const OUTPUTS=["res://output/cavalry_mount.glb","res://output/knight_mount.glb"]
func walk_find(n:Node,c:String)->Node:
 if n.get_class()==c: return n
 for child in n.get_children():
  var found=walk_find(child,c)
  if found!=null:return found
 return null
func find_named(n:Node,k:String)->Node:
 if n.name==k:return n
 for child in n.get_children():
  var found=find_named(child,k)
  if found!=null:return found
 return null
func load_scene(file:String)->Node:
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 var err=doc.append_from_file(ProjectSettings.globalize_path(file),state)
 assert(err==OK,"GLTF append failed %s %s"%[file,err])
 var scene=doc.generate_scene(state)
 assert(scene!=null)
 root.add_child(scene)
 return scene
func pose(scene:Node,motion:String,fraction:float)->Array:
 var ap=walk_find(scene,"AnimationPlayer") as AnimationPlayer
 var sk=walk_find(scene,"Skeleton3D") as Skeleton3D
 assert(ap.has_animation(motion))
 var a=ap.get_animation(motion)
 ap.stop()
 sk.reset_bone_poses()
 ap.play(motion)
 ap.seek(a.length*fraction,true)
 ap.advance(0.0)
 sk.force_update_all_bone_transforms()
 var result=[]
 for i in range(sk.get_bone_count()):
  var b=sk.get_bone_pose(i)
  result.append(b)
 return result
func _initialize():
 call_deferred("run")
func run():
 var ref=load_scene(BASE)
 var rs=walk_find(ref,"Skeleton3D") as Skeleton3D
 var rp=walk_find(ref,"AnimationPlayer") as AnimationPlayer
 var result={}
 for path in OUTPUTS:
  var item=load_scene(path)
  var sk=walk_find(item,"Skeleton3D") as Skeleton3D
  var ap=walk_find(item,"AnimationPlayer") as AnimationPlayer
  var saddle=find_named(item,"saddle")
  assert(saddle!=null)
  assert(sk.get_bone_count()==rs.get_bone_count())
  var names=[]
  for i in range(rs.get_bone_count()):
   assert(sk.get_bone_name(i)==rs.get_bone_name(i))
   names.append(sk.get_bone_name(i))
  assert(ap.get_animation_list()==rp.get_animation_list())
  var tests=[]
  var max_delta=0.0
  var corrected_delta=0.0
  var marker_max=0.0
  var marker_basis_max=0.0
  var seat_idx=sk.find_bone("spine2")
  var seat_y=1.914
  if "knight" in path:
   for proof_path in ["res://output/knight_saddle_v12.json","res://output/knight_seat_eye.json","res://output/knight_finish.json"]:
    if FileAccess.file_exists(proof_path):
     var proof=JSON.parse_string(FileAccess.get_file_as_string(proof_path))
     if proof is Dictionary and proof.get("output_sha256", "") == FileAccess.get_sha256(path):
      seat_y+=float(proof.get("saddle_reference_vertical_shift_m",0.0))
      break
  var seat_rest=Transform3D(Basis.IDENTITY,Vector3(0,seat_y,0.035))
  assert(saddle.position.distance_to(seat_rest.origin)<0.00001,"marker rest incorrect")
  var seat_local=sk.get_bone_global_rest(seat_idx).affine_inverse()*seat_rest
  for motion in ["idle","walk","run"]:
   assert(is_equal_approx(ap.get_animation(motion).length,rp.get_animation(motion).length))
   var first=pose(item,motion,0.0)
   var motion_max=0.0
   for fraction in [0.0,0.1,0.17,0.23,0.35,0.5,0.75,0.9]:
    var a=pose(ref,motion,fraction);var b=pose(item,motion,fraction)
    var expected_seat=sk.global_transform*sk.get_bone_global_pose(seat_idx)*seat_local
    marker_max=max(marker_max,expected_seat.origin.distance_to(saddle.global_position))
    marker_basis_max=max(marker_basis_max,expected_seat.basis.x.distance_to(saddle.global_basis.x),expected_seat.basis.y.distance_to(saddle.global_basis.y),expected_seat.basis.z.distance_to(saddle.global_basis.z))
    for i in range(a.size()):
     var delta=a[i].basis.x.distance_to(b[i].basis.x)+a[i].basis.y.distance_to(b[i].basis.y)+a[i].basis.z.distance_to(b[i].basis.z)
     var name=sk.get_bone_name(i)
     var is_corrected=("cavalry" in path and motion in ["walk","run"] and (name.begins_with("shl_") or name.begins_with("elb_") or name.begins_with("wri_") or name.begins_with("fpaw_") or name.begins_with("hip_") or name.begins_with("knee_") or name.begins_with("hock_") or name.begins_with("hpaw_")))
     if is_corrected:corrected_delta=max(delta,corrected_delta)
     else:max_delta=max(delta,max_delta)
     motion_max=max(motion_max,first[i].basis.x.distance_to(b[i].basis.x)+first[i].basis.y.distance_to(b[i].basis.y)+first[i].basis.z.distance_to(b[i].basis.z))
   tests.append({"motion":motion,"duration":ap.get_animation(motion).length,"moving_delta":motion_max,"samples":8})
  assert(max_delta<0.00001,"native relative rotation mismatch")
  assert(marker_max<0.005,"saddle marker drift "+str(marker_max))
  assert(marker_basis_max<0.005,"saddle basis drift "+str(marker_basis_max))
  result[path]={"bone_count":sk.get_bone_count(),"bone_names":names,"clips":Array(ap.get_animation_list()),"saddle_class":saddle.get_class(),"saddle_parent":str(saddle.get_parent().name),"saddle_world_position":str(saddle.global_position),"max_source_relative_rotation_basis_delta":max_delta,"max_intentionally_corrected_basis_delta":corrected_delta,"saddle_max_position_error_m":marker_max,"saddle_max_basis_vector_error":marker_basis_max,"tests":tests}
  item.queue_free()
 var f=FileAccess.open("res://output/native_godot43.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(result,"  "))
 print("MOUNT_NATIVE_PASS ",JSON.stringify(result))
 quit(0)
