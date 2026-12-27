extends SceneTree
## 나라별 인물 줄 세우기: 한 줄에 주인공 남·녀 + 주민 넷. godot --path . -s tools/people/lineup.gd -- 나라,나라,… 출력.png [동작] [돌림각]
func _init() -> void: run.call_deferred()

func run() -> void:
	await process_frame
	await process_frame
	var H = load("res://scripts/human.gd")
	var GS = root.get_node("GameState")
	var arg := OS.get_cmdline_user_args()
	var ns: Array = Array(arg[0].split(","))
	var act: String = arg[2] if arg.size() > 2 else "idle"
	var yaw := float(arg[3]) if arg.size() > 3 else 0.0
	var W := Vector2i(1920, 540)
	var sheet := Image.create(W.x, W.y * ns.size(), false, Image.FORMAT_RGB8)
	var v := SubViewport.new()
	v.size = W
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	cam.fov = 15.0
	v.add_child(cam)
	cam.position = Vector3(0, 1.35, 8.6)
	cam.look_at(Vector3(0, 0.98, 0))
	for n in ns.size():
		var nid: String = ns[n]
		GS.new_game(nid)
		var all: Array = []
		var h: Dictionary = H.for_nation(nid)
		all.append(h)
		var g: Dictionary = H.DEFAULT.duplicate(true)
		g.sex = "f"
		all.append(H.nation_look(nid, g))
		var fk = load("res://scripts/port_folk.gd").new()
		fk.pid = GS.port_id
		var c := str(GS.port(GS.port_id).country)
		fk.kin = c if H.NATION.has(c) else "portugal"
		fk.rng.seed = hash(GS.port_id + "folk")
		for j in [[0, "sweep"], [1, "talk"], [3, "carry"], [7, "guard"], [6, "hammer"], [2, "talk"]]: all.append(fk.look(j[0], j[1]))
		var men: Array = []
		for i in all.size():
			var l: Dictionary = all[i]
			if i < 2: l.arms = ""
			var m: Node3D = H.new()
			v.add_child(m)
			m.build(l)
			m.position = Vector3((i - (all.size() - 1) * 0.5) * 0.93, 0, 0)
			m.rotation_degrees.y = yaw
			var a: String = act if act != "work" else ["idle", "talk", "sweep", "walk", "carry", "idle", "hammer", "give"][i % 8]
			m.play(a, 0.0)
			if act != "clip": m.alive(Callable(), true)
			men.append(m)
		for i in 50: await process_frame
		await RenderingServer.frame_post_draw
		var im := v.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, W), Vector2i(0, n * W.y))
		for m in men: m.queue_free()
		fk.free()
		print("LINE ", nid, " ", all.map(func(l): return "%s/%s/%s/%s" % [l.outfit, l.hat, l.hair, l.shoes]))
	sheet.save_png(arg[1])
	quit()
