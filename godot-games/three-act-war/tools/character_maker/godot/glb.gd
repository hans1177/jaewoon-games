extends "res://taw/shot.gd"
## 내보낸 GLB 를 그대로 열어 찍는다(게임에 들어가는 모습 그대로 검수): GLB=파일 ANIMS=동작:시점:각도:가까이(1)
func _ready() -> void:
	stage(); var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(OS.get_environment("GLB"), st); var r: Node3D = d.generate_scene(st); vp.add_child(r); await get_tree().process_frame
	for q in vp.get_children(): if q is DirectionalLight3D: q.light_energy *= 2.6
	var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]; var sk: Skeleton3D = r.find_children("*", "Skeleton3D", true, false)[0]; var i := 0
	for a in OS.get_environment("ANIMS").split(","):
		var q := a.split(":"); ap.play(q[0]); ap.seek(ap.current_animation_length * float(q[1]), true); ap.pause(); await get_tree().process_frame
		if q[3] == "1": await shot("g_%d" % i, float(q[2]), sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin + Vector3(0, 0.05, 0), 1.0, 0.03)
		else: await shot("g_%d" % i, float(q[2]))
		i += 1
	get_tree().quit()
