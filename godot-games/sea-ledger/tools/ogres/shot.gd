extends SceneTree
## 큰 사람형 괴물 촬영: godot --path . -s tools/ogres/shot.gd -- <종,종,…> <모드 look|act> <out.png>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var B = load("res://scripts/ogre.gd")
	var H = load("res://scripts/human.gd")
	var r3 := Node3D.new()
	root.add_child(r3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.40, 0.42)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.78, 0.86)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	r3.add_child(env)
	for q in [[Vector3(-38, 38, 0), Color(1.0, 0.93, 0.82), 1.4, true], [Vector3(-15, -140, 0), Color(0.6, 0.72, 1.0), 0.6, false]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = q[3]
		r3.add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.27, 0.25, 0.20)
	fl.material_override = fm
	r3.add_child(fl)
	var ks := a[0].split(",")
	var plays := [["idle", 0.0, 0.0], ["heavy_guard", 0.0, 35.0], ["heavy_1", 0.42, -40.0], ["taunt", 0.45, 20.0], ["walk", 0.3, 150.0]] if a[1] == "act" else [["idle", 0.0, 12.0]]
	var n := ks.size() * plays.size()
	var i := 0
	for k in ks:
		for p in plays:
			var m = B.new()
			r3.add_child(m)
			m.build({"kind": k})
			m.position = Vector3((i - (n - 1) * 0.5) * 2.1, 0, 0)
			m.rotation_degrees.y = p[2] if a[1] == "act" else [14, -14][i % 2]
			m.play(p[0], 0.0)
			m.anim.seek(p[1], true)
			m.anim.pause()
			i += 1
	var man = H.new()
	r3.add_child(man)
	man.build(H.for_nation("portugal"))
	man.position = Vector3(-(n * 0.5 + 0.35) * 2.1, 0, 0)
	man.rotation_degrees.y = 20
	var cam := Camera3D.new()
	r3.add_child(cam)
	cam.fov = 22
	cam.position = Vector3(-0.9, 1.7, maxf(8.0, 3.1 * (n + 1)))
	cam.look_at(Vector3(-0.9, 1.45, 0))
	for f in 20: await process_frame
	root.get_texture().get_image().save_png(a[2])
	quit()
