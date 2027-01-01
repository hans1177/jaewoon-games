extends SceneTree
var fail := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fail += 1
		push_error(what)
func _initialize() -> void:
	call_deferred("run")
func import_glb(path: String) -> Array:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check(doc.append_from_file(path,state)==OK,"invalid GLB")
	var m := doc.generate_scene(state)
	root.add_child(m)
	var a: AnimationPlayer = m.find_children("*","AnimationPlayer",true,false)[0]
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var s: Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
	return [m,s,a]
func tracks(a: Animation) -> Array:
	var d := [a.length,a.loop_mode]
	for t in a.get_track_count():
		var keys := []
		for k in a.track_get_key_count(t):
			keys.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k)])
		d.append([a.track_get_path(t),a.track_get_type(t),keys])
	return d
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=4:
		quit(2)
		return
	var old := import_glb(args[0])
	var new := import_glb(args[1])
	var osk: Skeleton3D=old[1]
	var nsk: Skeleton3D=new[1]
	var oa: AnimationPlayer=old[2]
	var na: AnimationPlayer=new[2]
	check(osk.get_bone_count()==17 and nsk.get_bone_count()==17,"bone count")
	for i in osk.get_bone_count():
		check(osk.get_bone_name(i)==nsk.get_bone_name(i) and osk.get_bone_parent(i)==nsk.get_bone_parent(i) and osk.get_bone_rest(i)==nsk.get_bone_rest(i),"rest changed")
	for name in oa.get_animation_list():
		check(na.has_animation(name) and tracks(oa.get_animation(name))==tracks(na.get_animation(name)),"old clip changed")
	check(oa.get_animation_list().size()==6 and na.get_animation_list().size()==7,"unexpected clip count")
	var name := args[2]
	var duration := float(args[3])
	check(na.has_animation(name),"new walk missing")
	if na.has_animation(name):
		var clip := na.get_animation(name)
		check(absf(clip.length-duration)<0.00001,"source timing changed")
		na.play(name,0,1)
		na.advance(0)
		var thigh := nsk.find_bone("thigh.L")
		var arm := nsk.find_bone("upper_arm.R")
		var q0 := nsk.get_bone_pose_rotation(thigh)
		var a0 := nsk.get_bone_pose_rotation(arm)
		var qmax := 0.0
		var amax := 0.0
		for f in int(floor(duration*30.0))-1:
			na.advance(1.0/30.0)
			qmax = maxf(qmax, q0.angle_to(nsk.get_bone_pose_rotation(thigh)))
			amax = maxf(amax,a0.angle_to(nsk.get_bone_pose_rotation(arm)))
		check(qmax>0.03 and amax>0.03,"actual motion static")
		print("NATIVE clip length=",clip.length," active tracks=",clip.get_track_count()," thigh_delta=",qmax," arm_delta=",amax)
	print("MARE_MOTION_FAILURES=",fail)
	quit(1 if fail else 0)
