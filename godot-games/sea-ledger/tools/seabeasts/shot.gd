extends SceneTree
## 바다 괴물 촬영: godot --path . -s tools/seabeasts/shot.gd -- <종,종> <look|hit> <out.png>
class Fake extends Control:
	var gone_t := 0.0
	var fx = null
	var sea = null
	var main := {"quality": "high"}
	var stage_no := 2
	func _water(_p): return 0.0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var B = load("res://scripts/sea_beast.gd")
	var r := Node3D.new()
	root.add_child(r)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.50, 0.56, 0.60)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.70, 0.78, 0.86)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	r.add_child(env)
	for q in [[Vector3(-34, 40, 0), Color(1.0, 0.94, 0.84), 1.4, true], [Vector3(-15, -140, 0), Color(0.6, 0.72, 1.0), 0.6, false]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = q[3]
		l.directional_shadow_max_distance = 220
		r.add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.05, 0.13, 0.17)
	fm.roughness = 0.25
	fl.material_override = fm
	r.add_child(fl)
	var ks := a[0].split(",")
	var cam := Camera3D.new()
	r.add_child(cam)
	cam.fov = 40
	var im: Image
	for i in ks.size():
		var v := Fake.new()
		root.add_child(v)
		var b = B.new()
		r.add_child(b)
		b.build(ks[i], v)
		b.t = 3.0 + i
		b.rotation.y = 0.0
		cam.position = Vector3(-46, 15, -34)
		cam.look_at(Vector3(0, 8, 6))
		if a[1] == "face":
			cam.position = Vector3(-15, 9, -24)
			cam.look_at(Vector3(0, 4.5, -1))
			if b.head and B.LONG.has(ks[i]):   # 긴 몸은 머리를 따라간다
				for z in 30:
					b.tick(1.0 / 30.0, 0.0)
				var hp: Vector3 = b.head.global_position
				var dd := 3.4 + float(B.LONG[ks[i]][0]) * 3.6
				cam.position = hp + Vector3(-0.80, 0.18, -0.95) * dd
				cam.look_at(hp + b.head.global_basis * Vector3(0, 0, -float(B.LONG[ks[i]][0]) * 0.9))
		if a[1] == "hit": b.strike(2, Vector3(-16, 0, -22), 1.0, 14.0)
		for f in 12: 
			b.tick(0.08 if a[1] == "hit" else 0.02, 0.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var g := root.get_texture().get_image()
		g.convert(Image.FORMAT_RGB8)
		if im == null: im = Image.create(g.get_width() * mini(2, ks.size()), g.get_height() * ((ks.size() + 1) / 2), false, Image.FORMAT_RGB8)
		im.blit_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i((i % 2) * g.get_width(), (i / 2) * g.get_height()))
		b.queue_free()
	im.save_png(a[2])
	quit()
