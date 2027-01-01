extends SceneTree
const Layer=preload("res://shield_idle_block_review_layer.gd")
func _initialize():call_deferred("run")
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func q(a:Array)->Quaternion:return Quaternion(a[0],a[1],a[2],a[3])
func mat(a:Array)->Transform3D:return Transform3D(Basis(Vector3(a[0][0],a[1][0],a[2][0]),Vector3(a[0][1],a[1][1],a[2][1]),Vector3(a[0][2],a[1][2],a[2][2])),Vector3(a[0][3],a[1][3],a[2][3]))
func run():
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file("../mare-full-source-review/human_m.glb",st)==OK);var model=d.generate_scene(st,30.);root.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0];var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
 var cap=JSON.parse_string(FileAccess.get_file_as_string("native_idle_block_capture.json"));var ov=JSON.parse_string(FileAccess.get_file_as_string("shield_idle_block_overlay.json"));assert(FileAccess.get_sha256("native_idle_block_capture.json")==ov.source_capture_sha)
 assert(sk.get_bone_count()==69 and ap.get_animation_list().size()==132 and ap.has_animation("idle_shield") and ap.has_animation("block_shield"))
 var stat=JSON.parse_string(FileAccess.get_file_as_string("../mare-full-source-review/equipped/native_pose.json"));var digits={};for x in stat.bones:digits[x.name]=x.rotation
 var mp=stat.props.shield.original_local;var local=Transform3D(Basis(v(mp[0]),v(mp[1]),v(mp[2])),v(mp[3]))
 var layer=Layer.new(ov);var bad=0;var maxerr=0.;var count=0
 if layer.apply(sk,"idle","shield_guard",0.):bad+=1
 for k in range(2):
  var clip=cap.clips[k];var route="idle" if k==0 else "defense";var target=ov.states[k];assert(clip.clip==target.source_clip and target.frames.size()==clip.frames.size())
  for r in clip.frames:
   var src={}
   for i in cap.names.size():
    var n=cap.names[i];var b=sk.find_bone(n);var p=r.pose[i];var rot=p[1]
    if n.begins_with("index_") or n.begins_with("middle_") or n.begins_with("ring_") or n.begins_with("pinky_") or n.begins_with("thumb_"):rot=digits[n]
    sk.set_bone_pose_position(b,v(p[0]));sk.set_bone_pose_rotation(b,q(rot));sk.set_bone_pose_scale(b,v(p[2]));src[n]=[sk.get_bone_pose_position(b),sk.get_bone_pose_rotation(b),sk.get_bone_pose_scale(b)]
   sk.force_update_all_bone_transforms()
   if not layer.apply(sk,route,clip.clip,r.time):bad+=1
   for n in cap.names:
    var b=sk.find_bone(n)
    if sk.get_bone_pose_position(b)!=src[n][0] or sk.get_bone_pose_scale(b)!=src[n][2]:bad+=1
    if n not in ov.changed and not sk.get_bone_pose_rotation(b).is_equal_approx(src[n][1]) and not sk.get_bone_pose_rotation(b).is_equal_approx(-src[n][1]):bad+=1
   var expected=mat(target.frames[int(r.i)].shield_world);var actual=sk.get_bone_global_pose(sk.find_bone("lowerarm_l"))*local
   var err=maxf(actual.origin.distance_to(expected.origin),maxf(actual.basis.x.distance_to(expected.basis.x),maxf(actual.basis.y.distance_to(expected.basis.y),actual.basis.z.distance_to(expected.basis.z))))
   maxerr=maxf(maxerr,err);if err>0.00001:bad+=1
   count+=1
 var receipt={"source_clips":132,"bones":69,"sample_count":count,"max_shield_mount_error":maxerr,"native_failures":bad,"idle":"idle_shield","defense":"block_shield","game_activation":false};print(JSON.stringify(receipt));var f=FileAccess.open("native_idle_block_verify.json",FileAccess.WRITE);f.store_string(JSON.stringify(receipt,"  "));f.close();quit(bad)
