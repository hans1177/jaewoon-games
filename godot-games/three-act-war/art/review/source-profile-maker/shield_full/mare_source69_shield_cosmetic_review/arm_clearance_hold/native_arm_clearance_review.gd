extends SceneTree
func _initialize():call_deferred("run")
func vec(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func quat(a:Array)->Quaternion:return Quaternion(a[0],a[1],a[2],a[3])
func run():
 var path="../mare-full-source-review/human_m.glb";assert(FileAccess.get_sha256(path)=="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661")
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file(path,st)==OK);var model=d.generate_scene(st,30.);root.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0];var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0];assert(sk.get_bone_count()==69 and ap.get_animation_list().size()==132)
 var capture=JSON.parse_string(FileAccess.get_file_as_string("../mare-native-review/mare_native_pose_capture.json"));var overlay=JSON.parse_string(FileAccess.get_file_as_string("source69-arm-native-overlays.json"));assert(FileAccess.get_sha256("../mare-native-review/mare_native_pose_capture.json")==overlay.source_capture_sha)
 var stat=JSON.parse_string(FileAccess.get_file_as_string("../mare-full-source-review/equipped/native_pose.json"));var lookup={};for c in capture.clips:lookup[c.summary.clip]=c.frames
 var sd={};for x in stat.bones:sd[x.name]=x.rotation
 var mp=stat.props.shield.original_local;var local=Transform3D(Basis(vec(mp[0]),vec(mp[1]),vec(mp[2])),vec(mp[3]));var plate=BoneAttachment3D.new();sk.add_child(plate);plate.bone_name="lowerarm_l";var visual=Node3D.new();plate.add_child(visual);visual.transform=local
 var maxerr=0.;var count=0;var fails=0;var changed=overlay.changed_rotations_only
 for r in overlay.frames:
  var row=lookup[r.clip][r.frame];var src={}
  for i in capture.names.size():
   var n=capture.names[i];var bi=sk.find_bone(n);assert(bi>=0);var v=row.pose[i];var rot=v[1]
   if n.begins_with("index_") or n.begins_with("middle_") or n.begins_with("ring_") or n.begins_with("pinky_") or n.begins_with("thumb_"):rot=sd[n]
   sk.set_bone_pose_position(bi,vec(v[0]));sk.set_bone_pose_rotation(bi,quat(rot));sk.set_bone_pose_scale(bi,vec(v[2]));src[n]=[sk.get_bone_pose_position(bi),sk.get_bone_pose_rotation(bi),sk.get_bone_pose_scale(bi)]
  for n in changed:sk.set_bone_pose_rotation(sk.find_bone(n),quat(r.rotations[n]))
  sk.force_update_all_bone_transforms()
  for n in capture.names:
   var bi=sk.find_bone(n)
   if sk.get_bone_pose_position(bi)!=src[n][0] or sk.get_bone_pose_scale(bi)!=src[n][2]:fails+=1
   if not n in changed and sk.get_bone_pose_rotation(bi)!=src[n][1]:fails+=1
  var T=sk.get_bone_global_pose(sk.find_bone("lowerarm_l"))*visual.transform;var m=r.expected_shield_world;var expected=Transform3D(Basis(Vector3(m[0][0],m[1][0],m[2][0]),Vector3(m[0][1],m[1][1],m[2][1]),Vector3(m[0][2],m[1][2],m[2][2])),Vector3(m[0][3],m[1][3],m[2][3]));var err=maxf(T.origin.distance_to(expected.origin),maxf(T.basis.x.distance_to(expected.basis.x),maxf(T.basis.y.distance_to(expected.basis.y),T.basis.z.distance_to(expected.basis.z))));maxerr=maxf(maxerr,err);if err>0.00001:fails+=1
  count+=1
 var out={"status":"HOLD_PARTIAL_SOURCE69_LEFT_ARM_REVIEW","clips":ap.get_animation_list().size(),"bones":sk.get_bone_count(),"source_native_capture_samples":count,"changed_rotations_only":changed,"original_mount_exact":visual.transform==local,"native_shield_world_max_error":maxerr,"native_failures":fails,"game_activation":false};var f=FileAccess.open("native-arm-clearance-result.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "));print(out);quit(fails)
