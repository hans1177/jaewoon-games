extends SceneTree

const Adapter = preload("res://humanoid_review_map.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func snapshot(skel: Skeleton3D, anim: AnimationPlayer) -> Array:
	var data := []
	for i in skel.get_bone_count():
		data.append([skel.get_bone_name(i), skel.get_bone_parent(i), skel.get_bone_rest(i)])
	for name in anim.get_animation_list():
		var a := anim.get_animation(name)
		var clip := [name, a.length, a.loop_mode]
		for track in a.get_track_count():
			var keys := []
			for k in a.track_get_key_count(track):
				keys.append([a.track_get_key_time(track,k),a.track_get_key_value(track,k)])
			clip.append([a.track_get_path(track),a.track_get_type(track),keys])
		data.append(clip)
	return data

func test_file(path: String, rig: String, count: int) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check(doc.append_from_file(path,state) == OK, "GLB import failed: " + path)
	var model := doc.generate_scene(state)
	if model == null:
		check(false,"missing generated scene: " + path)
		return
	root.add_child(model)
	var skeletons := model.find_children("*","Skeleton3D",true,false)
	var players := model.find_children("*","AnimationPlayer",true,false)
	if skeletons.size() != 1 or players.size() != 1:
		check(false,"expected one skeleton and one player in " + path)
		model.queue_free()
		return
	var skel: Skeleton3D = skeletons[0]
	var anim: AnimationPlayer = players[0]
	var before := snapshot(skel,anim)
	var result := Adapter.describe(skel,rig)
	check(result.get("status") == "REVIEW_PARTIAL_HUMANOID_NOT_RETARGET_READY", str(result))
	if result.has("bone_map"):
		check(result.mapped == count,"mapped count")
		check(result.missing_required.size()==2 and result.missing_required.has("LeftShoulder") and result.missing_required.has("RightShoulder"),"exact missing shoulders expected")
		var bm: BoneMap = result.bone_map
		check(bm.get_skeleton_bone_name("LeftUpperArm") == ("upper_arm.L" if rig=="shield_v10" else "upper_R"),"physical left identity")
	var names := []
	for name in anim.get_animation_list():
		names.append(String(name).to_lower())
	for clip in ["idle","walk","attack","hit","death"]:
		check(names.has(clip),"missing clip "+clip)
	check(snapshot(skel,anim)==before,"input bones/rest or animations changed")
	check(Adapter.describe(skel,"unknown").status=="HOLD_UNKNOWN_RIG","unknown rig must HOLD")
	var left_index := skel.find_bone("upper_arm.L" if rig=="shield_v10" else "upper_R")
	var left_name := skel.get_bone_name(left_index)
	var left_rest := skel.get_bone_rest(left_index)
	var wrong_side := left_rest
	wrong_side.origin.x = -absf(wrong_side.origin.x)
	skel.set_bone_rest(left_index,wrong_side)
	check(Adapter.describe(skel,rig).status=="HOLD_LATERAL_REST","mirrored rest must HOLD")
	skel.set_bone_rest(left_index,left_rest)
	skel.set_bone_name(left_index,"tampered_upper_arm")
	check(Adapter.describe(skel,rig).status=="HOLD_BONE_MISSING_OR_DUPLICATE","wrong name must HOLD")
	skel.set_bone_name(left_index,left_name)
	check(snapshot(skel,anim)==before,"negative-test restoration failed")
	print(rig, " status=",result.get("status"), " mapped=",result.get("mapped")," missing=",result.get("missing_required")," names=",names)
	model.queue_free()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:
		push_error("pass exact shield and bones GLB paths")
		quit(2)
		return
	test_file(args[0],"shield_v10",17)
	test_file(args[1],"bones_stocky_mobile",18)
	print("REVIEW_MAP_FAILURES=",failures)
	quit(1 if failures else 0)
