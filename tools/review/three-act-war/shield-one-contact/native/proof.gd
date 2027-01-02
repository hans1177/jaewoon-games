extends SceneTree
func _initialize():
 var args=OS.get_cmdline_user_args();var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file(args[0],st)==OK)
 var m=d.generate_scene(st,60.0);root.add_child(m);var sk=m.find_children("*","Skeleton3D",true,false)[0];var ap=m.find_children("*","AnimationPlayer",true,false)[0];var clip=ap.get_animation("mare_shield_1_review");assert(sk.get_bone_count()==17 and clip!=null and ap.get_animation_list().size()==7)
 var hand=sk.find_bone("hand.L");var forearm=sk.find_bone("forearm.L");var rhand=sk.find_bone("hand.R");var ok=sk.get_bone_parent(hand)==forearm;var found={}
 for mi in m.find_children("*","MeshInstance3D",true,false):
  var name=str(mi.name)
  if not (name.begins_with("CC0 fitted hand") or name.begins_with("Real rear leather shield grip") or name.begins_with("Real wrapped sword grip")):continue
  var v=mi.mesh.surface_get_arrays(0);var skin=mi.skin;var expected=hand if name.begins_with("CC0 fitted hand_L") else (forearm if name.begins_with("Real rear leather shield grip") else rhand)
  var used={}
  for i in v[Mesh.ARRAY_BONES].size():
   if v[Mesh.ARRAY_WEIGHTS][i]>0.0001:
    var bind=v[Mesh.ARRAY_BONES][i];var bone=skin.get_bind_bone(bind)
    if bone<0:bone=sk.find_bone(skin.get_bind_name(bind))
    used[bone]=true
  found[name]=used.keys();ok=ok and used.keys()==[expected]
 var report=JSON.parse_string(FileAccess.get_file_as_string(args[1]));var err=0.0;var minang=180.;var maxang=0.;var a0=sk.get_bone_rest(hand).basis.get_rotation_quaternion();ap.play("mare_shield_1_review")
 for row in report.left_frames:
  ap.seek(min(float(row.t),clip.length-0.000001),true);sk.force_update_all_bone_transforms();var q=sk.get_bone_pose_rotation(hand);var angle=rad_to_deg(a0.angle_to(q));angle=min(angle,360-angle);err=max(err,abs(angle-float(row.left_rest_delta_deg)));minang=min(minang,angle);maxang=max(maxang,angle)
 ok=ok and found.size()==4 and err<0.15
 var result={"ok":ok,"native_bones":sk.get_bone_count(),"clips":ap.get_animation_list().size(),"native_clip_length":clip.length,"native_wrist_samples":report.left_frames.size(),"max_gltf_vs_native_wrist_angle_error_deg":err,"native_left_wrist_min_deg":minang,"native_left_wrist_max_deg":maxang,"native_rigid_bone_indices":found,"no_candidate_exported":true,"raster":false};var f=FileAccess.open(args[2],FileAccess.WRITE);f.store_string(JSON.stringify(result));print("SHIELD_ONE_NATIVE ",JSON.stringify(result));quit(0 if ok else 4)
