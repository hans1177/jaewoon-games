extends SceneTree
## 짐승 촬영: godot --path . -s tools/beasts/shot.gd -- <종> <모드 look|gait|act> <out.png>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var B = load("res://scripts/beast.gd")
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.40, 0.42)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.78, 0.86)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root3.add_child(env)
	for q in [[Vector3(-42, 48, 0), Color(1.0, 0.93, 0.82), 1.5, true], [Vector3(-15, -140, 0), Color(0.6, 0.72, 1.0), 0.6, false]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = q[3]
		root3.add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.27, 0.25, 0.20)
	fl.material_override = fm
	root3.add_child(fl)
	var cam := Camera3D.new()
	root3.add_child(cam)
	cam.fov = 24
	if a[1] == "farm":   # 가축 모아 보기: 이름,이름… farm (윗줄 동작 여섯)
		var ns: PackedStringArray = a[0].split(",")
		var ac := ["idle", "walk", "graze", "lie", "sit_loop", "lick"]
		for i in ns.size():
			for j in 5:
				var b = B.new()
				root3.add_child(b)
				b.build(ns[i], 14)
				var k: float = 0.62 / float(b._info[ns[i]].size[1])
				b.scale = Vector3.ONE * k
				b.position = Vector3((j - 2) * 1.35, 0, -i * 1.6)
				b.rotation_degrees.y = [90, 62, 90, 60, 25][j]
				var c: String = ac[j] if b.clips.has(ac[j]) else ("trot" if j == 4 else "graze")
				b.play(c, 0.0)
				b.anim.seek(3.1, true)
		e.background_color = Color(0.45, 0.50, 0.52)
		cam.fov = 15.5
		cam.position = Vector3(0, 7.6, 15.5)
		cam.look_at(Vector3(0, 0.1, -(ns.size() - 1) * 0.8))
	elif a[1] == "look":
		for i in 3:
			var b = B.new()
			root3.add_child(b)
			b.build(a[0], 14)
			b.position = [Vector3(-1.05, 0, 0), Vector3(0.62, 0, 0.35), Vector3(1.75, 0, -0.3)][i]
			b.rotation_degrees.y = [90, 32, -20][i]
			b.play(["idle", "guard", "idle"][i])
		cam.fov = 21
		cam.position = Vector3(0, 0.95, 6.6)
		cam.look_at(Vector3(0.05, 0.5, 0))
	elif a[1] == "heads":   # 얼굴 셋: 정면 · 비스듬히 · 옆
		e.background_color = Color(0.30, 0.31, 0.32)
		fl.visible = false
		cam.fov = 5.6
		var bs: Array = []
		for i in 3:
			var b = B.new()
			root3.add_child(b)
			b.build(a[0], 18)
			b.rotation_degrees.y = [90, 0, 42][i]
			bs.append(b)
		await process_frame
		var hb: int = bs[0].skel.find_bone("head")
		var ns: Vector3 = bs[0].skel.get_bone_global_pose(bs[0].skel.find_bone("nose")).origin
		var hd: Vector3 = bs[0].skel.get_bone_global_pose(hb).origin
		var hl := maxf(ns.distance_to(hd), 0.02)
		for i in 3:
			var k: float = 0.20 / hl
			bs[i].scale = Vector3.ONE * k
			var c: Vector3 = (hd * 0.6 + ns * 0.4) * k
			bs[i].position = Vector3((i - 1) * 0.55, 0, 0) - c.rotated(Vector3.UP, bs[i].rotation.y)
		cam.position = Vector3(0, 0.05, 13.5)
		cam.look_at(Vector3(0, 0.05, 0))
	elif a[1] == "face":
		var b = B.new()
		root3.add_child(b)
		b.build(a[0], 18)
		b.rotation_degrees.y = 28
		e.background_color = Color(0.16, 0.13, 0.10)
		fl.visible = false
		cam.fov = 13
		var h: Vector3 = b.skel.get_bone_global_pose(b.skel.find_bone("head")).origin.rotated(Vector3.UP, b.rotation.y)
		cam.position = h + Vector3(0.05, 0.05, 2.7)
		cam.look_at(h + Vector3(0.05, -0.02, 0))
	else:
		var rows: Array = [["walk", 8], ["trot", 8], ["run", 8]] if a[1] == "gait" else ([["bite", 8], ["claw", 8], ["pounce", 8], ["howl", 8]] if a[1] == "act" else [["knock_down", 8], ["get_up", 8], ["die", 8], ["stagger", 4], ["sit", 2], ["sniff", 2]])
		var y := 0
		var n := 0
		for r in rows:
			for i in r[1]:
				var b = B.new()
				root3.add_child(b)
				b.build(a[0], 6)
				b.set_process(false)
				b.position = Vector3((n % 8 - 3.5) * 2.0, -(n / 8) * 1.75, 0)
				b.rotation_degrees.y = 90 if a[1] == "gait" else 62
				b.play(r[0], 0.0)
				b.anim.seek(b.anim.current_animation_length * i / float(r[1]) * 0.97, true)
				b.anim.pause()
				n += 1
		fl.visible = false
		cam.fov = 26
		cam.position = Vector3(0, -(n / 8 - 1) * 0.875 + 0.45, 36)
		cam.fov = 14.5 if n > 24 else 13
		cam.look_at(cam.position * Vector3(1, 1, 0))
	for i in 20: await process_frame
	root.get_texture().get_image().save_png(a[2])
	quit()
