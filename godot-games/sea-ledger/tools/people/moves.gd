extends SceneTree
## 동작 살펴보기: 한 줄에 한 동작을 같은 간격으로 열 장. godot --path . --fixed-fps 24 -s tools/people/moves.gd -- 동작,동작,… 출력.png [나라] [돌림각] [초]
func _init() -> void: run.call_deferred()

func run() -> void:
	await process_frame
	await process_frame
	var H = load("res://scripts/human.gd")
	var GS = root.get_node("GameState")
	var arg := OS.get_cmdline_user_args()
	var ns: Array = Array(arg[0].split(","))
	var nid: String = arg[2] if arg.size() > 2 else "portugal"
	var yaw := float(arg[3]) if arg.size() > 3 else 0.0
	var sec := float(arg[4]) if arg.size() > 4 else 0.0
	var W := Vector2i(1920, 340)
	var one := Vector2i(192, 340)
	var sheet := Image.create(W.x, W.y * ns.size(), false, Image.FORMAT_RGB8)
	var v := SubViewport.new()
	v.size = one
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(v)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.44, 0.46)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.80, 0.90)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	v.add_child(env)
	for q in [[Vector3(-38, 32, 0), Color(1.0, 0.94, 0.84), 1.25], [Vector3(-14, -140, 0), Color(0.6, 0.75, 1.0), 0.6]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = float(q[2]) > 1.0
		l.directional_shadow_max_distance = 14.0
		v.add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 8)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.36, 0.34, 0.31)
	fl.material_override = fm
	v.add_child(fl)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 15.5
	v.add_child(cam)
	cam.position = Vector3(0, 1.45, 8.2)
	cam.look_at(Vector3(0, 0.96, 0))
	GS.new_game(nid)
	for n in ns.size():
		var l: Dictionary = H.for_nation(nid)
		var act: String = ns[n].get_slice(":", 0)
		l.arms = ns[n].get_slice(":", 1) if ns[n].contains(":") else ""
		var m: Node3D = H.new()
		v.add_child(m)
		m.build(l)
		m.rotation_degrees.y = yaw
		m.play("idle", 0.0)
		m.alive(Callable(), true)
		for i in 10: await process_frame
		if act.is_valid_float(): m.move(float(act))
		else: m.play(act, 0.1)
		var len_: float = sec if sec > 0.0 else (float(m.body.job.len) / m.body.speed if m.body.get("job") else m.anim.current_animation_length)
		var step := maxi(1, int(len_ * 24.0 / 10.0))
		for j in 10:
			for i in step: await process_frame
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, one), Vector2i(j * one.x, n * W.y))
		m.queue_free()
		print("MOVE ", act, " ", len_)
	sheet.save_png(arg[1])
	quit()
