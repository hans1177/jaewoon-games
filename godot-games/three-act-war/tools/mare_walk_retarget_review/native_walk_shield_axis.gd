extends SceneTree
const BASE_SHA:="570452f2a1099937cf997e3473fe459adfdbb4c3524fbbf84484f06e7d49be89"
const FIX_SHA:="8357d8e4cdaa296970eba041956155da9aa99eff8632c47659891f605d494184"
const CLIP:="mare_walk_shield_review"
var fail:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		fail+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func imported(path:String,hash:String)->Array:
	check(FileAccess.get_sha256(path)==hash,"wrong exact GLB hash")
	var d:=GLTFDocument.new()
	var st:=GLTFState.new()
	check(d.append_from_file(path,st)==OK,"GLB import")
	var m:=d.generate_scene(st)
	root.add_child(m)
	var s:Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
	var a:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false)[0]
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [m,s,a]
func track(a:Animation,t:int)->Array:
	var out:=[a.track_get_type(t),a.track_get_path(t),a.track_get_interpolation_type(t)]
	for k in a.track_get_key_count(t):
		out.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k)])
	return out
func clip(a:Animation)->Array:
	var out:=[a.length,a.loop_mode]
	for t in a.get_track_count():out.append(track(a,t))
	return out
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	var o:=imported(args[0],BASE_SHA)
	var n:=imported(args[1],FIX_SHA)
	var os:Skeleton3D=o[1]
	var ns:Skeleton3D=n[1]
	var oa:AnimationPlayer=o[2]
	var na:AnimationPlayer=n[2]
	check(os.get_bone_count()==17 and ns.get_bone_count()==17,"rig count")
	for i in os.get_bone_count():
		check(os.get_bone_name(i)==ns.get_bone_name(i) and os.get_bone_parent(i)==ns.get_bone_parent(i) and os.get_bone_rest(i)==ns.get_bone_rest(i),"rest changed")
	check(oa.get_animation_list().size()==137 and na.get_animation_list().size()==137 and oa.get_animation_list()==na.get_animation_list(),"clip count/names")
	var unchanged:=0
	for name in oa.get_animation_list():
		if name==CLIP:continue
		check(clip(oa.get_animation(name))==clip(na.get_animation(name)),"non-target clip changed "+name)
		unchanged+=1
	var old:=oa.get_animation(CLIP)
	var new:=na.get_animation(CLIP)
	check(old.length==new.length and old.loop_mode==new.loop_mode and old.get_track_count()==new.get_track_count(),"clip layout changed")
	var changed:=[]
	for t in old.get_track_count():
		if track(old,t)!=track(new,t):
			var path:=String(old.track_get_path(t))
			check(path==String(new.track_get_path(t)),"path changed")
			check(old.track_get_type(t)==Animation.TYPE_ROTATION_3D and new.track_get_type(t)==Animation.TYPE_ROTATION_3D,"nonrotation changed")
			check(path.ends_with(":forearm.L") or path.ends_with(":hand.L"),"unexpected changed target track "+path)
			check(old.track_get_key_count(t)==new.track_get_key_count(t),"key count changed")
			for k in old.track_get_key_count(t):check(old.track_get_key_time(t,k)==new.track_get_key_time(t,k),"key time changed")
			changed.append(path)
	check(changed.size()==2,"expected two corrected tracks")
	oa.play(CLIP,0,1)
	na.play(CLIP,0,1)
	oa.advance(0)
	na.advance(0)
	var max_pos:=0.0
	var max_other_rot:=0.0
	var max_foot:=0.0
	var max_hand_pos:=0.0
	var max_hand_rot:=0.0
	var min_forearm_twist:=INF
	var max_forearm_twist:=0.0
	for f in 66:
		var t:=old.length*float(f)/65.0
		oa.seek(t,true)
		na.seek(t,true)
		check(oa.current_animation_position==na.current_animation_position,"native timing changed")
		for i in os.get_bone_count():
			var name:=os.get_bone_name(i)
			var a:=os.get_bone_global_pose(i)
			var b:=ns.get_bone_global_pose(i)
			var p:=a.origin.distance_to(b.origin)
			var r:=a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())
			max_pos=maxf(max_pos,p)
			if name=="forearm.L":
				min_forearm_twist=minf(min_forearm_twist,r)
				max_forearm_twist=maxf(max_forearm_twist,r)
			else:
				max_other_rot=maxf(max_other_rot,r)
			if name=="hand.L":
				max_hand_pos=maxf(max_hand_pos,p)
				max_hand_rot=maxf(max_hand_rot,r)
			if name.begins_with("foot."):max_foot=maxf(max_foot,p)
	check(max_pos<0.0001 and max_foot<0.00001 and max_other_rot<0.005,"unwanted body/hand/foot change")
	check(min_forearm_twist>2.0 and max_forearm_twist<2.2,"measured forearm correction missing")
	print("INDIVIDUAL_NATIVE unchanged=",unchanged," changed=",changed," duration=",old.length," sampled=66 position_delta_max_m=",max_pos," other_rotation_delta_max_rad=",max_other_rot," foot_delta_max_m=",max_foot," hand_pos_delta_max_m=",max_hand_pos," hand_rotation_delta_max_rad=",max_hand_rot," forearm_twist_rad=",min_forearm_twist,"/",max_forearm_twist)
	print("WALK_SHIELD_AXIS_FAILURES=",fail)
	quit(1 if fail else 0)
