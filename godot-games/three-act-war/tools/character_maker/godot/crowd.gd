extends "res://taw/shot.gd"
func _ready() -> void:
	stage(); vp.size = Vector2i(1280, 720); vp.msaa_3d = Viewport.MSAA_2X
	var d := GLTFDocument.new(); var s := GLTFState.new(); print("열기 ", d.append_from_file(OS.get_environment("TAW") + "/out_shield.glb", s)); var one: Node = d.generate_scene(s)
	var ap0: AnimationPlayer = one.find_children("*", "AnimationPlayer", true, false)[0]; print("동작 ", ap0.get_animation_list()); var mi: MeshInstance3D = one.find_children("*", "MeshInstance3D", true, false)[0]; print("덩어리 ", one.find_children("*", "MeshInstance3D", true, false).size(), " 재질 ", mi.mesh.get_surface_count(), " 뼈 ", one.find_children("*", "Skeleton3D", true, false)[0].get_bone_count())
	var L := []
	for i in 60:
		var q: Node3D = one.duplicate(); vp.add_child(q); q.position = Vector3((i % 12 - 5.5) * 1.5 + (0.75 if (i / 12) % 2 else 0.0), 0, -(i / 12) * 1.9); var ap: AnimationPlayer = q.find_children("*", "AnimationPlayer", true, false)[0]
		var k: String = ["idle", "walk", "attack", "block", "run", "attack2"][(i * 7 + i / 5) % 6]; ap.play(k); ap.seek(fposmod(i * 0.37, ap.current_animation_length), true); ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; L.append(ap)
	c.fov = 34; c.position = Vector3(0, 5.2, 15.5); c.look_at(Vector3(0, 0.6, -3))
	await get_tree().process_frame
	var t := Time.get_ticks_usec(); for f in 60: for a in L: a.advance(1.0 / 60.0)
	print("60명 동작 계산 한 장면 ", snappedf((Time.get_ticks_usec() - t) / 60000.0, 0.01), "ms")
	await get_tree().process_frame; await get_tree().process_frame; vp.get_texture().get_image().save_png(OS.get_environment("TAW") + "/crowd.png")
	for a in L: a.get_parent().visible = a == L[0]
	L[0].play("idle"); L[0].seek(0.5, true); var w: Node3D = L[0].get_parent(); w.position = Vector3.ZERO; vp.size = Vector2i(480, 640); c.fov = 30
	await shot("lite_a", 20.0); await shot("lite_b", 180.0); await shot("lite_f", 20.0, Vector3(0, 1.6, 0.03), 1.3, 0.03); get_tree().quit()
