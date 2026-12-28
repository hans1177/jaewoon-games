extends Control
## 강아지와 친해지기(오너 2026-12-27 18:48 "차라리 동물 개 펫 얻기가 어때").
## 간식을 내밀고(꾹 누르고 가만히) → 다가오면 쓰다듬고(문지르기) → 털빛 고르고 이름 짓기. 재촉하면 물러날 뿐 실패는 없다.
## 남는 것은 saga.pet = {name, coat, day} 뿐이다. 능력치·보상은 주지 않는다(보상은 의뢰가 원판 숫자대로).
signal finished(result: Dictionary)
const View = preload("res://scripts/explore_view.gd")
const Scene = preload("res://scripts/explore_scene.gd")
const Land = preload("res://scripts/port_land.gd")
const Beast = preload("res://scripts/beast.gd")
const Dog = preload("res://scripts/dog_companion.gd")
const Work = preload("res://scripts/work_view.gd")
const COATS := ["ffffff", "8a6a52", "e8c48c", "6a6a74", "fffdf5"]   # 기존 색 번호 보존 · 흰빛 추가
const FAR := [5.6, 3.9, 2.5, 1.25]                        # 네 걸음에 걸쳐 다가온다
var small := false
var auto := false
var vp: SubViewport
var ex: Node3D
var cam: Camera3D
var dog: Node3D
var man: Node3D
var treat: MeshInstance3D
var o := Vector3.ZERO
var hud: Control
var step_ := 0             # 0 기다리기 · 1 쓰다듬기 · 2 이름
var near := 0
var trust := 0.0
var held := false
var finger := Vector2.ZERO
var jerk := 0.0
var love := 0.0
var t := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var go := 1.0
var hearts: Array = []
var say := ""
var say_t := 0.0
var coat := 0
var box: Control
var stroke := 0.0
var pet_aim := Vector3.INF
var petting_t := 0.0


static func pet() -> Dictionary: return GameState.saga.get("pet", {})


## 어디서나 같은 내 강아지: 털빛과 몸집
static func make(parent: Node3D, layers: int) -> Node3D:
	var b: Node3D = Beast.new()
	parent.add_child(b)
	b.build("dog", layers)
	apply_coat(b, int(pet().get("coat", 0)))
	return b


static func apply_coat(b: Node3D, index: int) -> void:
	var i := clampi(index, 0, COATS.size() - 1)
	for material in b.fur:
		material.set_shader_parameter("tint", Color(COATS[i]))
		material.set_shader_parameter("white_coat", 1.0 if i == 4 else 0.0)


func open(_j: Dictionary) -> void:
	small = UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = View.world(self)
	ex = Scene.new()
	vp.add_child(ex)
	ex.build({"name": "puppy:" + GameState.port_id, "pool": ["bot_apple"], "land": {"form": "flat"}}, Land.spec(GameState.port_id).duplicate(), small, "bot_apple")
	o = Vector3(ex.path_x(0.0), 0, 0)
	o.y = ex.ground(o.x, 0.0)
	var w: Control = Work.new()
	w.ex = ex
	w.stage = ex
	w.origin = o
	w.small = small
	w._clear(Rect2(o.x - 4.5, -7.5, 9.0, 10.0))
	w._mow(Rect2(o.x - 5.5, -8.0, 11.0, 10.5))
	for q in [["crate", -2.3, -5.2, 0.5], ["cask", -3.1, -4.4, 0.2], ["cask", 2.7, -5.6, 1.1], ["sack", 1.9, -6.1, 0.4], ["crate", 3.3, -4.6, 1.3], ["sack", -1.5, -6.0, 2.0]]:
		var p := Vector3(o.x + q[1], 0, q[2])
		p.y = ex.ground(p.x, p.z)
		w._put(q[0], p, q[3], 1.0)
	w.free()
	dog = Beast.new()
	ex.add_child(dog)
	dog.build("dog", 6 if small else 14)
	dog.scale = Vector3.ONE * 0.72   # 아직 어리다
	dog.body.ground = ex.ground
	dog.position = _spot(0) + Vector3(0.9, 0, 0)
	dog.position.y = ex.ground(dog.position.x, dog.position.z)
	dog.body.mood = "afraid"
	dog.ended.connect(func(clip: String):
		if clip == "sit" and step_ >= 1 and dog.clips.has("sit_loop"): dog.play("sit_loop", 0.35))
	treat = MeshInstance3D.new()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	load("res://scripts/port_folk.gd")._lathe(s, Vector3.ZERO, [[0.0, 0.0], [0.006, 0.030], [0.022, 0.036], [0.034, 0.028], [0.040, 0.0]], Color("b9824a"), 16)
	treat.mesh = s.commit()
	treat.scale = Vector3.ONE * 1.7
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	treat.material_override = m
	ex.add_child(treat)
	cam = Camera3D.new()
	cam.fov = 38.0
	vp.add_child(cam)
	cam.position = o + Vector3(0.55, 1.15, 3.1)
	var l: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = load("res://scripts/human.gd").for_nation(GameState.nation_id)
	l.arms = ""
	man = load("res://scripts/human.gd").new()   # 간식을 내민 나
	ex.add_child(man)
	man.build(l)
	man.position = o + Vector3(-0.92, 0, 0.65)
	man.position.y = ex.ground(man.position.x, man.position.z)
	var facing := _spot(3) - man.position
	man.rotation.y = atan2(facing.x, facing.z)   # 발은 고정하고 눈길만 강아지를 따라간다
	man.alive(ex.ground, true)
	man.play("pet_offer", 0.35)
	man.body.speed = 0.65
	process_priority = 30   # 두 골격이 놓인 뒤 손과 머리 위치를 읽는다
	cam.look_at(o + Vector3(0, 0.30, -1.6))
	for q in vp.find_children("*", "", true, false):
		if q is DirectionalLight3D: q.light_energy *= 1.5
		elif q is WorldEnvironment: q.environment.ambient_light_energy *= 1.7
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var quit := UISkin.button(L.t("LF_STOP"), "paper", Vector2(110, 52 if small else 54))
	quit.anchor_left = 1.0
	quit.anchor_right = 1.0
	quit.offset_left = -126
	quit.offset_right = -14
	quit.offset_top = 12
	quit.pressed.connect(func():
		finished.emit({})
		queue_free())
	add_child(quit)
	from = dog.position
	to = _spot(0)
	go = 0.0
	Sfx.play("rustle", -4.0)


func _spot(i: int) -> Vector3:
	var p := o + Vector3([0.7, -0.45, 0.30, -0.31][i], 0, 0.9 - FAR[i])
	if i == 3: p.z = o.z + 0.215
	p.y = ex.ground(p.x, p.z)
	return p


func _walk(p: Vector3) -> void:
	from = dog.position
	to = p
	go = 0.0


func _word(k: String) -> void:
	say = L.t(k)
	say_t = 2.0


## 실제 관절 위치에서 손바닥과 머리 위쪽을 읽는다(모형 위치를 추측하지 않는다).
func _palm_world() -> Vector3:
	var h: Transform3D = man.skel.get_bone_global_pose(man.skel.find_bone("hand_r"))
	var q: Basis = man.body.hand0.r
	return man.skel.global_transform * (h.origin + h.basis * (q.y * float(man.body.hand0.rlen) * 0.82 + q.z * 0.027))


func _dog_crown() -> Vector3:
	var h: Transform3D = dog.skel.get_bone_global_pose(dog.skel.find_bone("head"))
	return dog.skel.global_transform * (h.origin + Vector3(0, 0.090, 0.015))


func _affection(d: float) -> void:
	stroke = move_toward(stroke, 0.0, d * 1.7)
	var head := _dog_crown()
	man.body.pet_gaze = head
	if step_ == 0:
		man.body.aim = Vector3(-0.08, 0.54, 0.48)
	elif step_ == 1:
		var goal := man.to_local(head + Vector3.UP * 0.025)
		if pet_aim == Vector3.INF: pet_aim = Vector3(-0.08, 0.54, 0.48)
		pet_aim = pet_aim.lerp(goal, 1.0 - exp(-14.0 * d))
		man.body.aim = pet_aim
		man.body.speed = lerpf(0.30, 0.78, stroke)
	else:
		man.body.aim = Vector3(-0.16, 0.49, 0.24)
		man.body.speed = 0.40
	treat.global_position = _palm_world() + Vector3.UP * 0.024
	dog.gaze = _palm_world() if step_ < 2 else man.global_position + Vector3.UP * 0.95


func _process(d: float) -> void:
	if dog == null: return
	d = minf(d, 0.05)
	t += d
	say_t -= d
	jerk = maxf(0.0, jerk - d * 1.6)
	treat.visible = step_ == 0
	_affection(d)
	treat.rotation.y = man.rotation.y
	if go < 1.0:   # 걸어서 자리 옮기기
		var far := from.distance_to(to)
		var old_go := go
		var rate := 1.45 if dog.body.mood == "afraid" else 0.82
		go = minf(1.0, go + d * rate / maxf(0.2, far))
		var eased := smoothstep(0.0, 1.0, go)
		var p := from.lerp(to, eased)
		p.y = ex.ground(p.x, p.z)
		var dir := to - from
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-9.0 * d))
		dog.position = p
		dog.move(maxf(0.18, far * (eased - smoothstep(0.0, 1.0, old_go)) / maxf(d, 0.001)))
		if go >= 1.0:
			dog.play("idle", 0.3)
			dog.body.mood = "calm" if near < 3 else "happy"
			if near in [1, 2]: dog.play("sniff", 0.3)
	else:
		var me := man.position - dog.position
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(me.x, me.z), 1.0 - exp(-4.0 * d))
	cam.look_at(o + Vector3(0, 0.30, -1.6).lerp(Vector3(-0.38, 0.42, 0.1), smoothstep(0.0, 3.0, near)))
	cam.fov = lerpf(cam.fov, [38.0, 35.0, 33.0, 34.0][near], 1.0 - exp(-1.5 * d))
	match step_:
		0:
			if near == 3 and go >= 1.0:
				step_ = 1
				held = false
				_word("PU_ATE")
				dog.body.mood = "happy"
				Dog.affection(dog)
				man.play("pet_stroke", 0.35)
			if auto: held = true
			if step_ == 0 and held and go >= 1.0:
				trust += d * 0.42
				if trust >= 1.0:
					trust = 0.0
					near += 1
					_walk(_spot(near))
					Sfx.play("ui_ok" if Sfx.streams.has("ui_ok") else "catch", -8.0, 1.0 + near * 0.12)
					if near == 1: _word("PU_LOOK")
					elif near == 2: _word("PU_SNIFF")
			elif not held: trust = maxf(0.0, trust - d * 0.15)
		1:
			petting_t += d
			if auto: _rub(d * 900.0)
			if love >= 1.0 and petting_t >= 1.4 and box == null:
				step_ = 2
				dog.body.mood = "happy"
				if dog.clips.has("sit"): dog.play("sit", 0.4)
				man.play("pet_rest", 0.35)
				_naming()
	for h in hearts:
		h[1] += d
	hearts = hearts.filter(func(h): return h[1] < 1.3)
	hud.queue_redraw()


func _spook() -> void:   # 갑자기 움직이면 한 걸음 물러난다
	jerk = 0.0
	trust = 0.0
	held = false
	_word("PU_SPOOK")
	Sfx.play("rustle", -3.0, 1.2)
	near = maxi(0, near - 1)
	dog.body.mood = "afraid"
	_walk(_spot(near))


func _rub(px: float) -> void:
	stroke = 1.0
	love = minf(1.0, love + px / size.x * 0.22)
	if hearts.size() < 9 and randf() < 0.18:
		hearts.append([_head() + Vector2(randf_range(-60, 60), randf_range(-20, 20)), 0.0])
		if randf() < 0.4: Sfx.play("wear", -14.0, 1.3)


func _head() -> Vector2:
	return cam.unproject_position(_dog_crown()) * size / Vector2(vp.size)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = e.pressed
		finger = e.position
		if held and step_ == 0 and trust == 0.0: Sfx.play("rustle", -14.0)
	elif e is InputEventMouseMotion and held:
		if step_ == 0 and go >= 1.0:
			jerk += e.relative.length() / size.y * 2.2
			if jerk > 0.55: _spook()
		elif step_ == 1: _rub(e.relative.length())


func _unhandled_key_input(e: InputEvent) -> void:
	if e.keycode == KEY_SPACE and box == null:
		get_viewport().set_input_as_handled()
		held = e.pressed
		if step_ == 1 and e.pressed: _rub(size.x * 0.25)


func _draw_hud() -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var fs := 17 if small else 25
	var mid := func(s: String, y: float, z: int, c: Color):
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		hud.draw_string_outline(f, Vector2((size.x - w) * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 7, Color(0.05, 0.03, 0.02, 0.8 * c.a))
		hud.draw_string(f, Vector2((size.x - w) * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
	if box: return
	if step_ < 2: mid.call(L.t("PU_HOLD" if step_ == 0 else "PU_RUB"), size.y - (18.0 if small else 34.0), fs, Color(0.98, 0.94, 0.85))
	if say_t > 0.0: mid.call(say, size.y * 0.20, fs + 7, Color(1.0, 0.88, 0.50, minf(1.0, say_t * 2.0)))
	var c := _head() - Vector2(0, 66 if small else 110)
	var r := 17.0 if small else 26.0
	var u := trust if step_ == 0 else love
	if u > 0.0 or held:   # 마음: 하트가 차오른다
		_heart(c, r * 1.15, Color(0.05, 0.03, 0.02, 0.6), 1.0)
		_heart(c, r, Color(1, 1, 1, 0.25), 1.0)
		_heart(c, r, Color(0.92, 0.36, 0.32), u)
	for h in hearts: _heart(h[0] - Vector2(0, h[1] * 60.0), (6.0 if small else 10.0) * (1.0 + 0.3 * h[1]), Color(0.95, 0.45, 0.42, 1.0 - h[1] / 1.3), 1.0)


func _heart(c: Vector2, r: float, col: Color, fill: float) -> void:
	var p := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var q := Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) / 16.0
		q.y = maxf(q.y, 1.0 - 2.0 * fill)
		p.append(c + q * r)
	if fill > 0.04 and Geometry2D.triangulate_polygon(p).size() > 0: hud.draw_colored_polygon(p, col)


func _naming() -> void:
	box = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UISkin.card(small))
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5 if small else 10)
	box.add_child(v)
	var lab := func(s: String, z: int):
		var l := Label.new()
		l.text = s
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", z)
		l.add_theme_color_override("font_color", Color(0.40, 0.20, 0.06))
		v.add_child(l)
	lab.call(L.t("PU_NAME"), 18 if small else 26)
	var line := LineEdit.new()
	line.max_length = 10
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.custom_minimum_size = Vector2(270 if small else 380, 52 if small else 54)
	line.add_theme_font_size_override("font_size", 18 if small else 24)
	var names: PackedStringArray = L.t("PU_NAMES").split("/")
	line.text = names[randi() % names.size()]
	v.add_child(line)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for n in names:
		var b := UISkin.button(n, "paper", Vector2(62 if small else 88, 52 if small else 50))
		b.pressed.connect(func(): line.text = n)
		h.add_child(b)
	lab.call(L.t("PU_COAT"), 14 if small else 18)
	var h2 := HBoxContainer.new()
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h2)
	for i in COATS.size():
		var b := UISkin.button(L.t("PU_COAT_%d" % i), "ink", Vector2(62 if small else 88, 52 if small else 50))
		b.pressed.connect(func():
			coat = i
			_recoat())
		h2.add_child(b)
	var breeds := Dog.options(GameState.port_id)
	var choice := OptionButton.new()
	if breeds.size() > 1:
		lab.call(L.t("DOG_BREED"), 14 if small else 18)
		for id in breeds: choice.add_item(Dog.label(id))
		choice.select(0)
		choice.custom_minimum_size.y = 52
		v.add_child(choice)
	else: choice.free()
	var ok := UISkin.button(L.t("PU_OK"), "gold", Vector2(200, 52 if small else 58))
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		var nm := line.text.strip_edges()
		if nm == "": nm = names[0]
		GameState.saga["pet"] = {"name": nm, "coat": coat, "day": GameState.day}
		if is_instance_valid(choice) and choice.selected > 0 and choice.selected < breeds.size():
			var breed: String = breeds[choice.selected]
			if Dog.options(GameState.port_id).has(breed): GameState.saga.pet["breed"] = breed
		GameState.save_game()
		Sfx.play("win")
		finished.emit({"name": nm})
		queue_free())
	v.add_child(ok)
	box.reset_size()
	box.position = Vector2(size.x - box.size.x - (16 if small else 60), (size.y - box.size.y) * 0.5 + (14 if small else 0))


func _recoat() -> void:
	# 같은 골격에 털 셰이더만 바꾼다. 접지·동작·눈길을 잃지 않는다.
	apply_coat(dog, coat)
