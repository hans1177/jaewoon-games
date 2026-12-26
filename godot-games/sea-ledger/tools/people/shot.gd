extends SceneTree
## 사람 검수 사진: godot --path . -s tools/people/shot.gd -- 이름 (face|body|walk|types)
const FIGHT := [
	[["rapier", "blade_guard", 0.2], ["rapier", "blade_1", 0.15], ["rapier", "blade_1", 0.35], ["rapier", "blade_2", 0.2], ["rapier", "blade_3", 0.3], ["rapier", "blade_stab", 0.3], ["katana", "katana_guard", 0.2], ["katana", "katana_1", 0.2], ["katana", "katana_1", 0.4], ["katana", "katana_2", 0.25], ["katana", "katana_3", 0.3], ["katana", "katana_3", 0.5]],
	[["doubleaxe", "heavy_guard", 0.2], ["doubleaxe", "heavy_1", 0.25], ["doubleaxe", "heavy_1", 0.5], ["doubleaxe", "heavy_2", 0.3], ["doubleaxe", "heavy_3", 0.3], ["doubleaxe", "heavy_3", 0.55], ["axe", "shield_guard", 0.2], ["axe", "shield_1", 0.2], ["axe", "shield_1", 0.4], ["axe", "shield_2", 0.3], ["axe", "shield_3", 0.3], ["axe", "block", 0.3]],
	[["spear", "pole_guard", 0.2], ["spear", "pole_1", 0.2], ["spear", "pole_1", 0.4], ["spear", "pole_2", 0.3], ["spear", "pole_3", 0.3], ["spear", "pole_3", 0.5], ["dagger", "dagger_guard", 0.2], ["dagger", "dagger_1", 0.2], ["dagger", "dagger_2", 0.25], ["dagger", "dagger_3", 0.3], ["dagger", "parry", 0.25], ["dagger", "riposte", 0.3]],
	[["rapier", "dodge", 0.2], ["rapier", "hit", 0.2], ["rapier", "stagger", 0.4], ["rapier", "guard_break", 0.4], ["rapier", "kneel", 0.8], ["rapier", "get_up", 0.7], ["rapier", "dg_roll", 0.3], ["rapier", "dg_slide", 0.3], ["rapier", "run_blade", 0.2], ["rapier", "walk_blade", 0.4], ["crossbow", "idle_bow", 0.5], ["matchlock_musket", "fire", 0.4]]]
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
	if what.begins_with("seq-"):   # 한 동작을 24장으로 펼쳐 보기: seq-무기-동작-처음-끝
		var sq := what.split("-")
		for i in 24: list.append({"arms": sq[1], "outfit": "pirate", "beard": "full", "sex": "m", "hair": "short02"})
	if what.begins_with("east"):   # 동아시아 옷: 앞(윗줄) · 뒤(아랫줄). east1 = 걷는 중
		for i in 14:
			var q: Array = [["m", "joseon", "sangtu", "", "shoes_low"], ["f", "joseon", "jjok", "", "shoes_low"], ["m", "ming", "ming", "", "shoes_low"], ["f", "ming", "ssang", "", "shoes_low"], ["m", "edo", "chonmage", "", "geta"], ["f", "edo", "suihatsu", "", "geta"], ["m", "joseon_work", "sangtu", "", "straw"]][i % 7]
			list.append({"sex": q[0], "outfit": q[1], "hair": q[2], "hat": q[3], "shoes": q[4], "type": "east_asia", "arms": "", "beard": "wisp" if q[0] == "m" and i % 2 == 0 else ""})
	if what.begins_with("leg-"):   # 하체 크게: leg-동작 (옷 여섯 벌, 비스듬히 · 옆)
		for i in 12: list.append({"outfit": ["pirate", "sailor", "voyager", "farmer", "merchant", "hunter"][i / 2], "shoes": "boots_tall", "type": "med"})
	if what.begins_with("nf-"):   # 나라 얼굴: nf-m-korea+japan+china (나라마다 한 줄 여섯)
		for nn2 in what.get_slice("-", 2).split("+"):
			for i in 6:
				var nb: Dictionary = H.DEFAULT.duplicate(true)
				nb.sex = what.get_slice("-", 1)
				var nl: Dictionary = H.nation_look(nn2, nb)
				H.nation_face(nl, nn2, i)
				if not nn2 in ["korea", "japan", "china"]: nl.hair = H.HAIRS[nl.sex][[1, 0, 4, 2, 3, 0][i] if nl.sex == "m" else [0, 1, 2, 0, 1, 2][i]]
				nl.hat = ""
				nl.age = [0.0, 0.25, 0.1, 0.4, 0.15, 0.6][i]
				list.append(nl)
	if what.begins_with("fit-"):   # 옷 크게: fit-옷_동작 (남 앞·옆·뒤, 여 앞·옆·뒤)
		for i in 6: list.append({"sex": "m" if i < 3 else "f", "outfit": what.get_slice("-", 1), "type": "east_asia", "skin": 1, "hair_col": "black", "hair": {"joseon": ["sangtu", "jjok"], "ming": ["ming", "ssang"], "edo": ["chonmage", "suihatsu"]}.get(what.get_slice("-", 1), ["short02", "braid01"])[int(i > 2)], "shoes": "geta" if what.contains("edo") else "shoes_low"})
	if what.begins_with("mug-"):   # 얼굴 크게: mug-나라 (첫 칸은 주인공)
		var pf2 = load("res://scripts/port_folk.gd").new()
		pf2.kin = what.trim_prefix("mug-")
		pf2.rng.seed = 11
		pf2.hero = H.nation_look("portugal", H.DEFAULT.duplicate(true))
		list.append(pf2.hero)
		for i in 17: list.append(pf2.look(i, ["sweep", "hammer", "carry", "talk", "rope", "fish", "guard"][i % 7]))
	if what.begins_with("hat-"):   # 모자·머리 쓴 모습 크게(앞줄 비스듬히, 뒷줄 옆)
		var hs0: Array = what.trim_prefix("hat-").split("_")
		for sd in 2:
			for k in hs0:
				var q2: PackedStringArray = str(k).split("+")
				list.append({"sex": "f" if q2.size() > 2 else "m", "hat": q2[0], "hair": q2[1] if q2.size() > 1 else "short02", "type": "east_asia" if q2.size() > 1 else "med", "skin": 1 if q2.size() > 1 else 2, "hair_col": "black" if q2.size() > 1 else "dark", "outfit": "joseon" if q2.size() > 1 else "sailor", "acc": ["manggeon"] if q2.size() > 1 and q2[1] == "sangtu" else []})
	if what.begins_with("folk-"):   # 항구 주민 차림: folk-나라
		var pf = load("res://scripts/port_folk.gd").new()
		pf.kin = what.trim_prefix("folk-")
		pf.rng.seed = 11
		for i in 14: list.append(pf.look(i, ["sweep", "hammer", "carry", "talk", "rope", "fish", "guard"][i % 7]))
	match what:
		"types":
			for sx in ["m", "f"]:
				for t in H.TYPES:
					var d: Dictionary = H.TYPES[t]
					list.append({"sex": sx, "type": t, "skin": d.skin, "hair_col": d.hair, "eye": d.eye, "hair": H.HAIRS[sx][list.size() % 3], "beard": ("full" if list.size() % 3 == 0 else "") if sx == "m" else ""})
		"walk", "run", "idle":
			for i in 5: list.append({"sex": "m"})
			for i in 5: list.append({"sex": "f", "hair": "braid01"})
		"act1", "act2", "act3":
			for q in ({"act1": [["rapier", "f"], ["katana", "m"]], "act2": [["doubleaxe", "m"], ["axe", "f"]], "act3": [["spear", "f"], ["dagger", "m"]]}[what]):
				for i in 24: list.append({"arms": q[0], "sex": q[1], "outfit": "voyager" if q[1] == "m" else "hunter", "hair": "short04" if q[1] == "m" else "ponytail01", "beard": "full" if q[1] == "m" else ""})
		"loco":
			for i in 24: list.append({"sex": "m" if i < 12 else "f", "hair": "short04" if i < 12 else "ponytail01", "outfit": "hunter"})
		"moves", "moves2":
			for n in (H.MOVES.slice(3, 13) if what == "moves" else H.MOVES.slice(13)):
				for j in 3: list.append({"sex": "m" if list.size() / 3 % 2 == 0 else "f", "arms": "rapier" if n in ["guard", "slash1", "slash2", "slash3", "thrust"] else ("crossbow" if n == "aim" else ""), "outfit": ["voyager", "sailor", "hunter"][list.size() / 3 % 3], "hair": "short02"})
		"hold", "hold_back", "grip", "hold_walk", "arms1", "arms2", "arms_fire":
			for a2 in (["", "rapier", "axe", "crossbow", "staff", "astrolabe", "cutlass", "spear"] if not what.begins_with("arms") else (["katana", "hwando", "dao", "shamshir", "talwar", "mace", "warhammer", "doubleaxe"] if what == "arms1" else (["english_longbow", "japanese_yumi", "korean_gakgung", "ottoman_composite", "matchlock_musket", "wheellock_pistol", "tanegashima", "ottoman_kubur"] if what == "arms2" else ["matchlock_musket", "wheellock_pistol", "crossbow", "korean_gakgung", "matchlock_musket", "wheellock_pistol", "crossbow", "korean_gakgung"]))):
				list.append({"sex": "m" if list.size() % 2 == 0 else "f", "arms": a2, "outfit": ["voyager", "voyager", "hunter", "hunter"][list.size() % 4], "beard": "full" if list.size() % 4 == 0 else "", "hair": "short02" if list.size() % 2 == 0 else "ponytail01"})
		"zhat", "zhair", "zshoe":
			for i in 8:
				var hat: String = ["beret", "knit", "wide", "bandana", "turban", "gat", "square", "beret"][i] if what == "zhat" else ""
				var hr: String = ["short02", "short04", "short01", "ponytail01", "braid01", "long01", "daenggi", "chonmage"][i] if what == "zhair" else ("short02" if i % 2 == 0 else "braid01")
				list.append({"sex": "f" if hr in ["braid01", "daenggi"] else "m", "hat": hat, "hair": hr, "hair_col": ["dark", "blond", "brown", "chestnut", "red", "black", "black", "black"][i], "beard": "full" if i in [0, 2] and what != "zshoe" else "", "shoes": ["boots_fold", "shoes_low", "boots_tall", "boots_fold"][i % 4]})
		"zjoint":   # 관절 확인: 크게 굽히고 비트는 순간
			for q in [["rapier", "blade_chain", 0.9], ["katana", "katana_2", 0.35], ["doubleaxe", "heavy_1", 0.3], ["spear", "pole_3", 0.5], ["rapier", "kneel", 0.8]]: list.append({"arms": q[0], "outfit": "sailor", "beard": "full"})
		"zfight0", "zfight1", "zfight2", "zfight3":   # 전투 자세 점검: 무기마다 자세·휘두름 여러 순간
			for q in FIGHT[int(what.substr(6))]: list.append({"arms": q[0], "outfit": ["pirate", "sailor", "soldier", "pirate"][list.size() % 4], "beard": "full", "sex": "m" if list.size() % 3 != 2 else "f", "hair": "short02" if list.size() % 3 != 2 else "braid01"})
		"znew":
			for q in [["pirate", "m", "bandana", "cutlass"], ["pirate", "f", "knit", "dagger"], ["soldier", "m", "wide", "spear"], ["sailor", "m", "knit", ""], ["sailor", "f", "", ""]]: list.append({"outfit": q[0], "sex": q[1], "hat": q[2], "arms": q[3], "beard": "full" if q[1] == "m" else ""})
		"zgrip", "zgrip2":
			for a2 in (["rapier", "axe", "spear", "crossbow"] if what == "zgrip" else ["matchlock_musket", "wheellock_pistol", "korean_gakgung", "katana"]): list.append({"arms": a2, "outfit": "hunter"})
		"nations":
			for n in H.NATION:
				list.append(H.nation_look(n, H.DEFAULT.merged({"sex": "m" if list.size() % 2 == 0 else "f", "beard": "full" if list.size() % 4 == 0 else ""}, true)))
		"asia", "asia_back":
			for q in [["m", "sangtu", "gat", ["manggeon"], ""], ["m", "sangtu", "", ["manggeon"], "full"], ["m", "ming", "", [], "full"], ["m", "ming", "square", [], ""], ["m", "chonmage", "", [], ""], ["m", "sohatsu", "", [], ""], ["f", "daenggi", "", [], ""], ["f", "jjok", "", [], ""], ["f", "ssang", "", [], ""], ["f", "suihatsu", "", [], ""], ["f", "sohatsu", "", [], ""], ["f", "braid01", "gat", [], ""]]:
				list.append({"sex": q[0], "hair": q[1], "hat": q[2], "acc": q[3], "beard": q[4], "type": "east_asia", "skin": 1, "hair_col": "black", "outfit": "joseon", "shoes": "shoes_low"})
		"wear", "wear_back":
			var o := [["voyager", "beret", "rapier", "med", "boots_tall"], ["sailor", "bandana", "cutlass", "north", "shoes_low"], ["merchant", "beret", "staff", "med", "shoes_low"], ["hunter", "wide", "crossbow", "west_africa", "boots_tall"], ["caftan", "turban", "astrolabe", "west_asia", "shoes_low"], ["joseon", "", "spear", "east_asia", "shoes_low"]]
			for i in 12:
				var q: Array = o[i % 6]
				var d: Dictionary = H.TYPES[q[3]]
				list.append({"sex": "m" if i < 6 else "f", "outfit": q[0], "hat": q[1], "arms": q[2], "type": q[3], "shoes": q[4], "skin": d.skin, "hair_col": d.hair, "eye": d.eye, "hair": (["short02", "short04", "short01"][i % 3] if i < 6 else ["braid01", "ponytail01", "long01"][i % 3]), "beard": ["full", "full", "full", "", "full", ""][i % 6] if i < 6 else "", "acc": [["necklace"], ["earring"], ["necklace"], ["eyepatch"], [], []][i % 6]})
		_ when list.is_empty():
			list = [{"sex": "m", "beard": "full", "arms": "rapier"}, {"sex": "f", "hair": "braid01", "arms": "axe"}]
	var hs: Array = []
	for i in list.size():
		var h: Node3D = H.new()
		w.add_child(h)
		h.build(list[i])
		hs.append(h)
	await process_frame
	if what.begins_with("folk-") or what.begins_with("east"):
		fl.visible = false
		for i in hs.size():
			hs[i].position = Vector3((i % 7 - 3) * 0.92, -(i / 7) * 2.08, 0)
			hs[i].rotation_degrees.y = [18, -22, 30, -12, 24, -28, 10][i % 7]
			hs[i].play("walk" if what == "east1" else "idle", 0.0)
			if what.begins_with("east"): hs[i].rotation_degrees.y = (0 if i < 7 else 180) + (25 if i % 2 else -15)
		cam.position = Vector3(0, -0.12, 11.0)
		cam.fov = 21.5
		cam.look_at(Vector3(0, -0.12, 0))
	if what.begins_with("hat-"):
		fl.visible = false
		var nn := hs.size() / 2
		for i in hs.size():
			hs[i].position = Vector3((i % nn - (nn - 1) * 0.5) * 0.46, -(i / nn) * 0.62, 0)
			hs[i].rotation_degrees.y = 20 if i < nn else 82
			hs[i].play("idle", 0.0)
			for pn in hs[i].parts:
				if not str(pn) in ["body", "eyes", "lashes", "neck_edge"] and not str(pn).begins_with("hair") and not str(pn).begins_with("tie") and not str(pn).begins_with("brow") and not str(pn).begins_with("hat") and not str(pn).begins_with("mang"): hs[i].parts[pn].layers = 2
		cam.cull_mask = 1
		cam.position = Vector3(0, 1.30, 9.0)
		cam.fov = 8.4
		cam.look_at(Vector3(0, 1.30, 0))
	if what.begins_with("nf-"):
		fl.visible = false
		var rows2 := hs.size() / 6
		for i in hs.size():
			hs[i].position = Vector3((i % 6 - 2.5) * 0.44, -(i / 6) * 4.0, 0)
			hs[i].rotation_degrees.y = 22
			hs[i].play("idle", 0.0)
		cam.queue_free()
		for r2 in rows2:   # 줄마다 화면을 나눠 머리만 크게
			var sv := SubViewport.new()
			sv.size = Vector2i(1280, 720 / rows2)
			sv.world_3d = w.get_world_3d()
			sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(sv)
			var c3 := Camera3D.new()
			sv.add_child(c3)
			c3.projection = Camera3D.PROJECTION_ORTHOGONAL
			c3.size = 2.72 * (720.0 / rows2) / 1280.0
			c3.position = Vector3(0, (1.60 if what.contains("-m-") else 1.47) - r2 * 4.0, 5)
			var tr3 := TextureRect.new()
			tr3.texture = sv.get_texture()
			tr3.position = Vector2(0, r2 * 720 / rows2)
			root.add_child(tr3)
	if what.begins_with("leg-"):
		fl.visible = false
		for i in hs.size():
			hs[i].position = Vector3((i - 5.5) * 0.62, 0, 0)
			hs[i].rotation_degrees.y = 20 if i % 2 == 0 else 78
			hs[i].play(what.get_slice("-", 1), 0.0)
		cam.position = Vector3(0, 0.62, 14.0)
		cam.fov = 7.6
		cam.look_at(Vector3(0, 0.62, 0))
	if what.begins_with("fit-"):
		fl.visible = false
		for i in hs.size():
			hs[i].position = Vector3((i - 2.5) * 0.98, 0, 0)
			hs[i].rotation_degrees.y = [12, 80, 180][i % 3]
			hs[i].play(what.get_slice("-", 2), 0.0)
		cam.position = Vector3(0, 0.92, 12.0)
		cam.fov = 16.0
		cam.look_at(Vector3(0, 0.92, 0))
	if what.begins_with("mug-"):
		fl.visible = false
		for i in hs.size():
			hs[i].position = Vector3((i % 6 - 2.5) * 0.52, -(i / 6) * 0.56, 0)
			hs[i].rotation_degrees.y = 16
			hs[i].play("idle", 0.0)
			for pn in hs[i].parts:
				if not (str(pn) in ["body", "eyes", "lashes", "neck_edge", "git_s", "git_x"] or str(pn).begins_with("hair") or str(pn).begins_with("brow") or str(pn).begins_with("beard")) and not H.HATS.get(hs[i].look.hat, {}).has(pn): hs[i].parts[pn].layers = 2
		cam.cull_mask = 1
		cam.position = Vector3(0, 1.02, 9.0)
		cam.fov = 11.0
		cam.look_at(Vector3(0, 1.02, 0))
	if what.begins_with("seq-"):
		var sq := what.split("-")
		fl.visible = false
		for i in hs.size():
			hs[i].position = Vector3((i % 8 - 3.5) * 1.75, -(i / 8) * 2.35, 0)
			hs[i].rotation_degrees.y = 55
			hs[i].play("idle", 0.0)
			hs[i].anim.play(sq[2], 0.0)
			hs[i].anim.seek(lerpf(float(sq[3]), float(sq[4]), i / 23.0), true)
			hs[i].anim.pause()
		cam.position = Vector3(0, -1.35, 16)
		cam.fov = 29.0
		cam.look_at(Vector3(0, -1.35, 0))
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
		"zfight0", "zfight1", "zfight2", "zfight3":
			var fq: Array = FIGHT[int(what.substr(6))]
			for i in hs.size():
				hs[i].play("idle", 0.0)
				hs[i].anim.play(fq[i][1], 0.0)
				hs[i].anim.seek(fq[i][2], true)
				hs[i].anim.pause()
				hs[i].position = Vector3((i % 6 - 2.5) * 1.75, -(i / 6) * 2.35, 0)
				hs[i].rotation_degrees.y = 38
			cam.position = Vector3(0, -0.15, 12.5)
			cam.fov = 21
			cam.look_at(Vector3(0, -0.15, 0))
		"zjoint":
			var zq := [["blade_chain", 0.9], ["katana_2", 0.35], ["heavy_1", 0.3], ["pole_3", 0.5], ["kneel", 0.8]]
			for i in hs.size():
				hs[i].position = Vector3((i - 2) * 1.05, 0, 0)
				hs[i].rotation_degrees.y = [35, -30, 20, 40, -35][i]
				hs[i].play(zq[i][0], 0.0)
				hs[i].anim.seek(zq[i][1], true)
				hs[i].anim.pause()
				hs[i].set_process(false)
			cam.position = Vector3(0, 1.1, 6.0); cam.look_at(Vector3(0, 0.95, 0)); cam.fov = 24
		"znew":
			for i in hs.size():
				hs[i].position = Vector3((i - 2) * 0.95, 0, 0)
				hs[i].rotation_degrees.y = [-25, 20, -10, 30, -30][i]
				hs[i].guard()
			cam.position = Vector3(0, 1.1, 6.0); cam.look_at(Vector3(0, 0.9, 0)); cam.fov = 21
		"wear", "wear_back":
			for i in hs.size():
				hs[i].position = Vector3((i % 6 - 2.5) * 0.92 + (0.0 if i < 6 else 0.0), 0 if i < 6 else -2.05, 0)
				hs[i].rotation_degrees.y = (18 if i % 2 else -14) + (180 if what == "wear_back" else 0)
			fl.visible = false
			cam.position = Vector3(0, 0.0, 11.0); cam.look_at(Vector3(0, -0.08, 0)); cam.fov = 21.5
		"act1", "act2", "act3":
			for i in hs.size():
				hs[i].position = Vector3((i % 8 - 3.5) * 1.75, -(i / 8) * 2.3, 0)
				hs[i].rotation_degrees.y = 38
				var cn: String = "%s_%d" % [H.FAMILY[hs[i].look.arms], i % 24 / 8 + 1]
				hs[i].play(cn, 0.0)
				var ln: float = hs[i].anim.current_animation_length
				for s2 in 5:   # 궤적까지 보이게 직전 몇 장을 흘려보낸다
					hs[i].anim.seek(maxf(0, ln * (i % 8) / 8.6 - 0.10 + s2 * 0.025), true)
					hs[i].skel.force_update_all_bone_transforms()
					hs[i]._trail(0.025)
				hs[i].anim.pause()
				hs[i].set_process(false)
			fl.visible = false
			cam.position = Vector3(0, -4.7, 26); cam.look_at(Vector3(0, -4.8, 0)); cam.fov = 31
		"loco":   # 옆에서 본 걷기 6장·달리기 6장, 첫 칸은 서기 앞·옆
			for i in hs.size():
				var k: int = i % 12
				hs[i].position = Vector3((k % 12 - 5.5) * 1.02, -(i / 12) * 2.05, 0)
				hs[i].rotation_degrees.y = 90
				if k < 2:
					hs[i].rotation_degrees.y = 0 if k == 0 else 90
					continue
				var c2: String = "walk" if k < 7 else "run"
				hs[i].play(c2, 0.0)
				hs[i].anim.seek(hs[i].anim.current_animation_length * ((k - 2) % 5) / 5.0, true)
				hs[i].anim.pause()
			fl.visible = false
			cam.position = Vector3(0, -0.12, 22); cam.look_at(Vector3(0, -0.12, 0)); cam.fov = 11.5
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
		"hold", "hold_back", "hold_walk", "grip", "arms1", "arms2", "arms_fire":
			for i in hs.size():
				hs[i].position = Vector3((i % 4 - 1.5) * 1.5, -(i / 4) * 2.05, 0) if what != "grip" else Vector3((i % 4 - 1.5) * 1.5, -(i / 4) * 0.86, 0)
				hs[i].rotation_degrees.y = {"hold": 22, "hold_back": 205, "hold_walk": 50, "grip": 28}.get(what, 24)
				if what == "arms_fire":
					hs[i].rotation_degrees.y = 62
					hs[i].attack()
					var cn: String = hs[i].anim.current_animation
					hs[i].anim.stop()
					hs[i].anim.play(cn, 0.0)
					hs[i].anim.seek(hs[i].anim.current_animation_length * (0.45 if i < 4 else 0.54), true)
					hs[i].anim.pause()
				if what == "hold_walk":
					hs[i].play("walk", 0.0)
					hs[i].anim.seek(0.3 + i * 0.1, true)
			fl.visible = false
			cam.position = Vector3(0, -0.12 if what != "grip" else 0.62, 11.0); cam.look_at(Vector3(0, -0.12 if what != "grip" else 0.62, 0)); cam.fov = 21.5 if what != "grip" else 9.0
		"zhat", "zhair", "zshoe":
			for i in hs.size():
				hs[i].position = Vector3((i % 4 - 1.5) * 0.52, -(i / 4) * 0.52 + (0.12 if hs[i].look.sex == "f" and what != "zshoe" else 0.0), 0.7 * (i / 4))
				hs[i].rotation_degrees.y = 32 if what != "zshoe" else [30, 75][i / 4]
				if what == "zshoe":
					hs[i].position = Vector3((i % 4 - 1.5) * 0.9, 0, 0) if i < 4 else Vector3(0, -50, 0)
				else:
					for n in hs[i].parts:
						if not (n in ["body", "eyes", "lashes", "brow", "doublet"] or n.begins_with("ha") or n.begins_with("tie") or n.begins_with("beard") or n.begins_with("gat")): hs[i].parts[n].visible = false
			fl.visible = what == "zshoe"
			cam.position = Vector3(0, 1.42, 6) if what != "zshoe" else Vector3(0, 0.7, 5)
			cam.look_at(Vector3(0, 1.42, 0) if what != "zshoe" else Vector3(0, 0.22, 0)); cam.fov = 10.5 if what != "zshoe" else 20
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
		_ when not what.begins_with("seq-") and not what.begins_with("folk-") and not what.begins_with("mug-") and not what.begins_with("hat-") and not what.begins_with("fit-") and not what.begins_with("nf-") and not what.begins_with("leg-") and not what.begins_with("east"):
			for i in 2: hs[i].position.x = i * 1.1 - 0.55; hs[i].rotation_degrees.y = 18 - i * 36
			cam.position = Vector3(0, 1.1, 5.4); cam.look_at(Vector3(0, 0.88, 0)); cam.fov = 24
	if a.size() > 2 and a[2].begins_with("show"):   # 영상: show_combo · show_dodge · show_ult · show_die
		cam.fov = 34
		var shake := [0.0]
		var plan: Array = []
		match a[2]:
			"show_combo": plan = [["rapier", "combo"], ["katana", "combo"], ["doubleaxe", "combo"], ["axe", "combo"], ["spear", "combo"], ["dagger", "combo"]]
			"show_dodge": plan = [["rapier", "dg_roll"], ["rapier", "dg_tumble"], ["rapier", "dg_aerial"], ["rapier", "dg_slide"], ["rapier", "dg_cart"], ["rapier", "dg_high"], ["rapier", "dg_fwd"], ["rapier", "parry"], ["rapier", "riposte"], ["rapier", "behind"]]
			"show_ult": plan = [["rapier", "ult"], ["katana", "ult"], ["doubleaxe", "ult"], ["axe", "ult"], ["spear", "ult"], ["dagger", "ult"]]
			"show_die": plan = [["rapier", "stagger"], ["rapier", "guard_break"], ["rapier", "stun"], ["rapier", "knock_down"], ["rapier", "kneel"], ["rapier", "freeze"], ["rapier", "victory"], ["rapier", "die_back"], ["rapier", "die_front"], ["rapier", "die_spin"], ["rapier", "die_launch"]]
		hs[1].visible = false
		var h = hs[0]
		h.look.outfit = "merchant" if a[2] == "show_ult" else "voyager"
		h.look.arms = "rapier"
		h.apply()
		h.struck.connect(func(_n, last): shake[0] = 0.10 if last else 0.035)
		h.slammed.connect(func(): shake[0] = 0.22)
		var ang := 0.5
		var run := func(n: int) -> void:
			for f in n:
				ang += 0.004
				shake[0] = maxf(0.0, shake[0] - 0.008)
				var tgt: Vector3 = h.position + Vector3(0, 1.0, 0)
				var want: Vector3 = tgt + Vector3(sin(ang) * 4.4, 0.75, cos(ang) * 4.4)
				cam.position = cam.position.lerp(want, 0.10) + Vector3(randf() - 0.5, randf() - 0.5, 0) * shake[0]
				cam.look_at(cam.position + (tgt - cam.position), Vector3.UP)
				await process_frame
		cam.position = Vector3(2.1, 1.75, 3.8)
		for q in plan:
			h.look.arms = q[0]
			h.apply()
			h.position = Vector3.ZERO
			h.rotation = Vector3.ZERO
			h.self_move = true
			h.guard()
			await run.call(14)
			if q[1] == "combo":
				h.combo(10)
				await run.call(int(h.anim.current_animation_length * 30) + 18)
			elif q[1] == "ult":
				h.ultimate()
				await run.call(int(h.anim.current_animation_length * 30) + 8)
			elif str(q[1]).begins_with("dg_"):
				for side in (["", "_r"] if not q[1] in ["dg_fwd", "dg_tumble"] else [""]):
					h.job = "navigator"
					h.play(q[1] + side, 0.06)
					for i in 3: create_timer(0.08 + i * 0.09).timeout.connect(func(): h._ghost(Color(0.4, 0.9, 0.85), 0.3 - i * 0.06))
					var mv := Vector3(2.0 if side == "" else -2.0, 0, 0)
					if q[1] == "dg_fwd": mv = Vector3(0, 0, 2.4)
					if q[1] == "dg_tumble": mv = Vector3(0, 0, -2.2)
					create_tween().tween_property(h, "position", h.position + mv, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
					await run.call(26)
			elif q[1] == "parry":
				h.parry_ok()
				await run.call(12)
			elif q[1] in ["stun", "freeze"]:
				h.status(q[1], 1.9)
				await run.call(66)
			elif q[1] == "knock_down":
				h.play(q[1], 0.05)
				await run.call(int((1.05 + 1.3) * 30) + 8)
			else:
				h.play(q[1], 0.05)
				await run.call(int(h.anim.current_animation_length * 30) + 6)
				if str(q[1]).begins_with("die_"):
					h.fade(["dust", "light", "ash", "foam"][plan.find(q) % 4])
					await run.call(52)
					h.visible = true
					h.apply()
		quit()
		return
	if a.size() > 2 and a[2] == "ranks":   # 영상: 숙련 1·3·5·7·10단
		cam.position = Vector3(0, 1.3, 5.4); cam.look_at(Vector3(0, 0.95, 0)); cam.fov = 32
		for r in [1, 3, 5, 7, 10]:
			for i in 2:
				hs[i].look.arms = ["katana", "rapier"][i]
				hs[i].apply()
				hs[i].position.x = i * 2.3 - 1.15
				hs[i].rotation_degrees.y = 25
				hs[i].combo(r)
			for f in int(26 + r * 11.5): await process_frame
		quit()
		return
	if a.size() > 2 and a[2] == "combo":   # 영상: 무기를 바꿔 가며 연속기
		cam.position = Vector3(0, 1.25, 5.6); cam.look_at(Vector3(0, 0.92, 0)); cam.fov = 30
		var sets := [["rapier", "katana"], ["doubleaxe", "axe"], ["spear", "dagger"], ["matchlock_musket", "wheellock_pistol"]]
		for q in sets:
			for i in 2:
				hs[i].look.arms = q[i]
				hs[i].apply()
				hs[i].position.x = i * 2.1 - 1.05
				hs[i].rotation_degrees.y = 28 - i * 10
				hs[i].guard()
			for f in 14: await process_frame
			var left := [0.0, 0.0]
			var n := [0, 0]
			for i in 2: hs[i].combo(10)
			for f in (150 if q[0] != "matchlock_musket" else 60): await process_frame
		quit()
		return
	if a.size() > 2:   # 영상: 여러 동작(맨손)
		for h in hs:
			h.look.arms = ""
			h.apply()
		# 여러 동작을 이어서
		for n in ["idle", "walk", "run", "jump", "dodge", "fish_cast", "fish_reel", "chop", "row", "sweep", "hammer", "pickup"]:
			for h in hs:
				h.play(n, 0.3)
				h.rotation_degrees.y = 55.0 if n in ["walk", "run"] else h.rotation_degrees.y
			for i in int(minf(2.4, hs[0].anim.get_animation(n).length if n in H.ONCE else 1.9) * 24): await process_frame
		quit()
		return
	if what.begins_with("zgrip"):   # 손을 네 방향에서 크게
		root.get_texture()
		var im := Image.create(1600, 1600, false, Image.FORMAT_RGB8)
		root.size = Vector2i(400, 400)
		fl.visible = false
		for i in 4:
			for h in hs: h.visible = false
			hs[i].visible = true
			for f in 3: await process_frame
			var arch: bool = H.ARMS[hs[i].look.arms][3] == "arch"
			var bn: int = hs[i].skel.find_bone("middle_01_" + ("l" if arch else "r"))
			var c: Vector3 = hs[i].skel.global_transform * hs[i].skel.get_bone_global_pose(bn).origin
			for v in 4:
				var o: Vector3 = [Vector3(-1, 0.15, 0.25), Vector3(0.15, 0.1, 1), Vector3(1, 0.1, 0.25), Vector3(-0.3, -0.7, 0.7)][v]
				if arch: o.x = -o.x
				if H.ARMS[hs[i].look.arms][3] == "bow" and v == 2:   # 받치는 왼손
					c = hs[i].skel.global_transform * hs[i].skel.get_bone_global_pose(hs[i].skel.find_bone("middle_01_l")).origin
					o = Vector3(0.7, -0.35, 1)
				cam.position = c + o.normalized() * 1.0
				cam.look_at(c); cam.fov = 13.5
				for f in 3: await process_frame
				await RenderingServer.frame_post_draw
				var g := root.get_texture().get_image()
				g.convert(Image.FORMAT_RGB8)
				g.resize(400, 400)
				im.blit_rect(g, Rect2i(0, 0, 400, 400), Vector2i(v * 400, i * 400))
		im.save_png(a[1])
		quit()
		return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
