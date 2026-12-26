extends SceneTree
## 사람 검수 사진: godot --path . -s tools/people/shot.gd -- 이름 (face|body|walk|types)
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var what: String = a[0]
	var H = load("res://scripts/human.gd")
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.15, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.68, 0.80)
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	for q in [[Vector3(-32, 38, 0), Color(1.0, 0.93, 0.82), 1.15], [Vector3(-15, -140, 0), Color(0.55, 0.68, 1.0), 0.45]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]; l.light_color = q[1]; l.light_energy = q[2]; l.shadow_enabled = q[2] > 1.0
		w.add_child(l)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(40, 40)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.19, 0.18); fl.material_override = fm
	w.add_child(fl)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 26
	var list: Array = []
	match what:
		"types":
			for sx in ["m", "f"]:
				for t in H.TYPES:
					var d: Dictionary = H.TYPES[t]
					list.append({"sex": sx, "type": t, "skin": d.skin, "hair_col": d.hair, "eye": d.eye, "hair": H.HAIRS[sx][list.size() % 3], "beard": ("full" if list.size() % 3 == 0 else "") if sx == "m" else ""})
		"walk", "run", "idle":
			for i in 5: list.append({"sex": "m"})
			for i in 5: list.append({"sex": "f", "hair": "braid01"})
		"moves", "moves2":
			for n in (H.MOVES.slice(3, 13) if what == "moves" else H.MOVES.slice(13)):
				for j in 3: list.append({"sex": "m" if list.size() / 3 % 2 == 0 else "f", "arms": "admiral" if n in ["guard", "slash1", "slash2", "slash3", "thrust"] else ("explorer" if n == "aim" else ""), "outfit": ["voyager", "sailor", "hunter"][list.size() / 3 % 3], "hair": "short02"})
		"nations":
			for n in H.NATION:
				list.append(H.nation_look(n, H.DEFAULT.merged({"sex": "m" if list.size() % 2 == 0 else "f", "beard": "full" if list.size() % 4 == 0 else ""}, true)))
		"asia", "asia_back":
			for q in [["m", "sangtu", "gat", ["manggeon"], ""], ["m", "sangtu", "", ["manggeon"], "full"], ["m", "ming", "", [], "full"], ["m", "ming", "square", [], ""], ["m", "chonmage", "", [], ""], ["m", "sohatsu", "", [], ""], ["f", "daenggi", "", [], ""], ["f", "jjok", "", [], ""], ["f", "ssang", "", [], ""], ["f", "suihatsu", "", [], ""], ["f", "sohatsu", "", [], ""], ["f", "braid01", "gat", [], ""]]:
				list.append({"sex": q[0], "hair": q[1], "hat": q[2], "acc": q[3], "beard": q[4], "type": "east_asia", "skin": 1, "hair_col": "black", "outfit": "jeogori", "shoes": "shoes_low"})
		"wear", "wear_back":
			var o := [["voyager", "beret", "admiral", "med", "boots_tall"], ["sailor", "bandana", "raider", "north", "shoes_low"], ["merchant", "beret", "merchant", "med", "shoes_low"], ["hunter", "wide", "explorer", "west_africa", "boots_tall"], ["caftan", "turban", "navigator", "west_asia", "shoes_low"], ["jeogori", "", "guard", "east_asia", "shoes_low"]]
			for i in 12:
				var q: Array = o[i % 6]
				var d: Dictionary = H.TYPES[q[3]]
				list.append({"sex": "m" if i < 6 else "f", "outfit": q[0], "hat": q[1], "arms": q[2], "type": q[3], "shoes": q[4], "skin": d.skin, "hair_col": d.hair, "eye": d.eye, "hair": (["short02", "short04", "short01"][i % 3] if i < 6 else ["braid01", "ponytail01", "long01"][i % 3]), "beard": ["full", "full", "full", "", "full", ""][i % 6] if i < 6 else "", "acc": [["necklace"], ["earring"], ["necklace"], ["eyepatch"], [], []][i % 6]})
		_:
			list = [{"sex": "m", "beard": "full", "arms": "admiral"}, {"sex": "f", "hair": "braid01", "arms": "hunter"}]
	var hs: Array = []
	for i in list.size():
		var h: Node3D = H.new()
		w.add_child(h)
		h.build(list[i])
		hs.append(h)
	await process_frame
	match what:
		"types":
			for i in hs.size(): hs[i].position = Vector3((i % 7 - 3) * 0.44, -(i / 7) * 0.62, 0)
			fl.visible = false
			for h in hs:
				for n in ["hose", "wide", "boots_tall", "shoes_low"]: h.parts[n].visible = false
			cam.position = Vector3(0, 1.32, 4.6); cam.look_at(Vector3(0, 1.32, 0)); cam.fov = 21
		"walk", "run", "idle":
			for i in hs.size():
				hs[i].position = Vector3((i % 5 - 2) * 1.15, 0, -(i / 5) * 1.6)
				hs[i].rotation_degrees.y = 65
				hs[i].play(what, 0.0)
				hs[i].anim.seek(hs[i].anim.current_animation_length * (i % 5) / 5.0, true)
				hs[i].anim.pause()
			cam.position = Vector3(0, 1.7, 9.0); cam.look_at(Vector3(0, 0.85, -0.5)); cam.fov = 27
		"wear", "wear_back":
			for i in hs.size():
				hs[i].position = Vector3((i % 6 - 2.5) * 0.92 + (0.0 if i < 6 else 0.0), 0 if i < 6 else -2.05, 0)
				hs[i].rotation_degrees.y = (18 if i % 2 else -14) + (180 if what == "wear_back" else 0)
			fl.visible = false
			cam.position = Vector3(0, 0.0, 11.0); cam.look_at(Vector3(0, -0.08, 0)); cam.fov = 21.5
		"moves", "moves2":
			var ms: Array = H.MOVES.slice(3, 13) if what == "moves" else H.MOVES.slice(13)
			for i in hs.size():
				var g: int = i / 3
				hs[i].position = Vector3((g % 5 - 2) * 2.5 + (i % 3 - 1) * 0.78, -(g / 5) * 2.4, 0)
				if g >= 10: hs[i].position = Vector3((g - 10 - 1.5) * 2.5 + (i % 3 - 1) * 0.78, -4.8, 0)
				hs[i].rotation_degrees.y = 40
				hs[i].play(ms[g], 0.0)
				hs[i].anim.seek(hs[i].anim.current_animation_length * [0.12, 0.45, 0.72][i % 3], true)
				hs[i].anim.pause()
			fl.visible = false
			cam.position = Vector3(0, -0.2 if what == "moves" else -1.4, 13.0); cam.look_at(Vector3(0, -0.25 if what == "moves" else -1.45, 0)); cam.fov = 24 if what == "moves" else 31
		"nations":
			for i in hs.size():
				hs[i].position = Vector3((i % 8 - 3.5) * 0.80, 0 if i < 8 else -2.05, 0)
				hs[i].rotation_degrees.y = 12 if i % 2 else -10
				hs[i].play("walk" if i % 3 == 2 else "idle", 0.0)
			fl.visible = false
			cam.position = Vector3(0, 0.0, 11.0); cam.look_at(Vector3(0, -0.08, 0)); cam.fov = 21.5
		"asia", "asia_back":
			for i in hs.size():
				hs[i].position = Vector3((i % 6 - 2.5) * 0.56, -0.02 if i < 6 else -0.72, 0)
				hs[i].rotation_degrees.y = 24 + (150 if what == "asia_back" else 0)
				for n in ["wide", "shoes_low", "sash"]: hs[i].parts[n].visible = false
			fl.visible = false
			cam.position = Vector3(0, 1.22, 5.4); cam.look_at(Vector3(0, 1.22, 0)); cam.fov = 17.5
		"face":
			for i in 2: hs[i].position.x = i * 0.46 - 0.23; hs[i].rotation_degrees.y = 14 - i * 28
			hs[1].position.y = 0.13
			cam.position = Vector3(0, 1.62, 2.1); cam.look_at(Vector3(0, 1.60, 0)); cam.fov = 21
		_:
			for i in 2: hs[i].position.x = i * 1.1 - 0.55; hs[i].rotation_degrees.y = 18 - i * 36
			cam.position = Vector3(0, 1.1, 5.4); cam.look_at(Vector3(0, 0.88, 0)); cam.fov = 24
	if a.size() > 2:   # 영상: 여러 동작을 이어서
		for n in ["idle", "walk", "run", "jump", "guard", "slash1", "slash2", "slash3", "fish_cast", "chop", "sweep"]:
			for h in hs: h.play(n, 0.25)
			for i in int(minf(2.4, hs[0].anim.get_animation(n).length if n in H.ONCE else 1.9) * 24): await process_frame
		quit()
		return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
