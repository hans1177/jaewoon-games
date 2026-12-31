extends Control
## 조업·사냥 성공 장면(오너 2026-12-27 21:42 "너무 짧고 허접"): 막이 내려오고 → 잡은 것을 한 마리씩 빛 속에 세워 보여 주고 → 얻은 물건을 하나씩 세어 준다.
## 누르면 다음으로 넘어간다. 물건·수는 이미 정해진 결과를 보여 줄 뿐이다.
var title := ""
var lines: Array = []
var out := {}
var done: Callable
var stars: Array = []
var t := 0.0
var at := -1
var hold := 0.0
var nar := false
var stage: SubViewportContainer
var vp: SubViewport
var turn: Node3D
var big: Label
var small: Label
var box: Control
var sparks: Array = []
var flash := 0.0
var finishing := false


static func show_on(host: Control, title_: String, lines_: Array, out_: Dictionary, done_: Callable, stars_: Array = []) -> void:
	var v = load("res://scripts/catch_result.gd").new()
	v.title = title_
	v.lines = lines_
	v.out = out_
	v.done = done_
	v.stars = stars_.slice(0, 4) if int(out_.get("n", 0)) > 0 else []
	host.add_child(v)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	nar = UISkin.small()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)
	for i in 60: sparks.append([randf(), randf(), randf_range(0.3, 1.0), randf() * TAU])
	if not stars.is_empty():
		stage = SubViewportContainer.new()
		stage.stretch = true
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		load("res://scripts/quiet.gd").sharp(stage)
		add_child(stage)
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		stage.add_child(vp)
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.72, 0.74, 0.86)
		e.ambient_light_energy = 0.55
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = e
		vp.add_child(we)
		for q in [[Vector3(-42, 38, 0), Color(1.0, 0.90, 0.72), 1.5], [Vector3(-18, -150, 0), Color(1.0, 0.72, 0.38), 1.3]]:   # 앞빛과 뒤에서 테두리를 따는 빛
			var l := DirectionalLight3D.new()
			l.rotation_degrees = q[0]
			l.light_color = q[1]
			l.light_energy = q[2]
			vp.add_child(l)
		var c := Camera3D.new()
		c.fov = 30.0
		vp.add_child(c)
		c.transform = Transform3D(Basis(), Vector3(0, 0.55, 5.2)).looking_at(Vector3(0, 0.12, 0), Vector3.UP)
	big = _lab(30 if nar else 52, Color(1.0, 0.90, 0.62), true)
	small = _lab(16 if nar else 24, Color(0.98, 0.94, 0.84))
	Sfx.play("drop", -4.0)
	if stars.is_empty(): _sum()
	else: _next()


func _lab(n: int, c: Color, head := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", n)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.09, 0.05, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _next() -> void:   # 다음 한 마리
	at += 1
	if at >= stars.size():
		_sum()
		return
	hold = 2.6
	flash = 1.0
	if turn: turn.queue_free()
	var q: Dictionary = stars[at]
	turn = Node3D.new()
	vp.add_child(turn)
	var n: Node3D = (q.node as Callable).call()
	turn.add_child(n)
	var bb: AABB = load("res://scripts/hunt_view.gd")._bounds_of(n)
	var k := 1.75 / maxf(0.01, maxf(bb.size.y * 1.25, maxf(bb.size.x, bb.size.z)))
	n.scale *= k
	n.position = -bb.get_center() * k
	for a in n.find_children("*", "AnimationPlayer", true, false):
		var ls: PackedStringArray = a.get_animation_list()
		for w in ["Idle", "idle", "Graze", "stand"]:
			if ls.has(w):
				a.play(w)
				break
	turn.rotation.y = 0.15 if bb.size.z > bb.size.x else -0.9   # 앞모습에서 옆으로 돈다
	turn.scale = Vector3.ONE * 0.6
	create_tween().tween_property(turn, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	big.text = str(q.name) + ("  ×%d" % int(q.n) if int(q.n) > 1 else "")
	small.text = str(q.sub)
	_place()
	big.scale = Vector2.ONE * 1.7
	big.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(big, "scale", Vector2.ONE, 0.35).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(big, "modulate:a", 1.0, 0.2).set_delay(0.25)
	Sfx.play("reward", 0.0)
	get_tree().create_timer(0.25).timeout.connect(func(): Sfx.play("stamp", -2.0))


func _place() -> void:
	for q in [[big, size.y * 0.74], [small, size.y * 0.74 + (38.0 if nar else 66.0)]]:
		var l: Label = q[0]
		l.reset_size()
		l.size.x = size.x
		l.position = Vector2(0, q[1])
		l.pivot_offset = Vector2(size.x * 0.5, l.size.y * 0.5)


func _sum() -> void:   # 얻은 것 세기
	at = stars.size() + 1
	big.visible = false
	small.visible = false
	if stage:
		var tw0 := create_tween()
		tw0.tween_property(stage, "modulate:a", 0.0, 0.3)
	var goods: Array = (out.goods as Dictionary).keys().filter(func(g): return int(out.goods[g]) > 0)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8 if nar else 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var add := func(s: String, n: int, c: Color, head := false) -> Label:
		var l := _lab(n, c, head)
		l.reparent(box)
		l.text = s
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l
	box.custom_minimum_size.x = size.x * 0.84
	add.call(title, 26 if nar else 46, Color(1.0, 0.90, 0.62), true)
	if not lines.is_empty(): add.call(" · ".join(lines), 14 if nar else 20, Color(0.94, 0.88, 0.76))
	var tw := create_tween()
	tw.tween_interval(0.35)
	if not goods.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14 if nar else 30)
		box.add_child(row)
		for g in goods.slice(0, 6):
			var v := VBoxContainer.new()
			row.add_child(v)
			var im := TextureRect.new()
			im.texture = GoodIcon.texture3d(str(g), GameState.port_id, false)
			im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			im.custom_minimum_size = Vector2.ONE * (96.0 if nar else 176.0)
			im.pivot_offset = im.custom_minimum_size * 0.5
			im.scale = Vector2.ZERO
			v.add_child(im)
			var l := _lab(17 if nar else 26, Color(1.0, 0.95, 0.82))
			l.reparent(v)
			var nm := GameState.good_name(str(g))
			l.text = nm
			tw.tween_property(im, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_callback(func():
				flash = 0.6
				Sfx.play("drop", -2.0))
			for i in mini(int(out.goods[g]), 12):
				var n2: int = int(ceil(int(out.goods[g]) * (i + 1) / float(mini(int(out.goods[g]), 12))))
				tw.tween_callback(func():
					l.text = "%s  +%d" % [nm, n2]
					Sfx.play("flop", -8.0, 0.95 + 0.05 * i))
				tw.tween_interval(0.07)
			tw.tween_interval(0.25)
	if int(out.get("food", 0)) > 0: add.call(L.t("HV_FOOD", {"n": int(out.food)}), 15 if nar else 22, Color(0.74, 0.92, 0.62))
	if int(out.get("lost", 0)) > 0: add.call(L.t("LF_LOST", {"n": int(out.lost)}), 14 if nar else 19, Color(1.0, 0.62, 0.50))
	var study: Dictionary = out.get("fish_study", {})
	var guide := {}
	var pending: Array = study.get("pending", [])
	if not pending.is_empty():
		var fresh: Array = study.get("fresh", [])
		var names: Array = (fresh if not fresh.is_empty() else pending).map(func(id): return GameState.card_name(str(id)))
		var found_key := ("FO_FOUND" if not fresh.is_empty() else "FO_PENDING") if study.get("observed", false) else ("FS_FOUND" if not fresh.is_empty() else "FS_PENDING")
		add.call(L.t(found_key, {"name": ", ".join(names)}), 14 if nar else 20, Color(0.81, 0.96, 0.80))
		guide = load("res://scripts/fish_knowledge.gd").guide(pending, bool(study.get("observed", false)))
		if not guide.is_empty(): add.call(str(guide.hint), 13 if nar else 18, Color(0.94, 0.88, 0.76))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)
	var b := UISkin.button(L.t("EX_DONE"), "gold", Vector2(220 if guide.is_empty() else 170, 52 if nar else 62))
	b.pressed.connect(_complete)
	buttons.add_child(b)
	b.modulate.a = 0.0
	var next: Button
	if not guide.is_empty():
		var action := str(guide.action)
		next = UISkin.button(L.t("KN_CARD") if action == "report" else L.t("GT_TITLE"), "paper", Vector2(170, 52 if nar else 62))
		next.pressed.connect(_complete.bind(action))
		buttons.add_child(next)
		next.modulate.a = 0.0
	tw.tween_callback(func(): Sfx.play("win" if out.get("display_success", int(out.n) > 0) else "lose", -3.0))
	tw.tween_property(b, "modulate:a", 1.0, 0.3)
	if is_instance_valid(next): tw.parallel().tween_property(next, "modulate:a", 1.0, 0.3)

func _complete(action := "") -> void:
	if finishing: return
	finishing = true
	if action != "": out["fish_study_action"] = action
	done.call()


func _process(d: float) -> void:
	t += d
	if box:   # 줄바꿈 글은 처음에 높이를 크게 잡는다. 실제 높이로 줄여 가운데에(화면 밖으로 밀려 안 보이던 것)
		box.size = Vector2(size.x * 0.84, box.get_combined_minimum_size().y)
		box.position = (size - box.size) * 0.5
	flash = maxf(0.0, flash - d * 1.6)
	if turn: turn.rotation.y += d * 0.55
	if at < stars.size():
		hold -= d
		if hold <= 0.0: _next()
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if at < stars.size() and hold < 2.1: _next()


func _draw() -> void:   # 어두운 막, 도는 빛줄기, 떠오르는 금빛
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.035, 0.03, 0.90))
	var c := size * Vector2(0.5, 0.42)
	var won := bool(out.get("display_success", int(out.get("n", 0)) > 0))
	if won:
		var r := size.length() * 0.62
		for i in 18:
			var a := TAU * i / 18.0 + t * 0.10
			var w := 0.085 + 0.03 * sin(i * 2.4 + t)
			var k := (0.13 + 0.05 * sin(i * 1.7 + t * 1.3)) * (1.0 + flash)
			for e2 in [-1.0, 1.0]:   # 가장자리로 갈수록 옅어지는 빛줄기
				draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a + w * e2 * 1.5) * r]), PackedColorArray([Color(1.0, 0.80, 0.42, k), Color(1.0, 0.72, 0.32, k * 0.25), Color(1.0, 0.70, 0.30, 0.0)]))
				draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * r * 0.55, c + Vector2.from_angle(a + w * e2 * 0.6) * r * 0.5]), PackedColorArray([Color(1.0, 0.86, 0.55, k * 0.8), Color(1.0, 0.72, 0.32, 0.0), Color(1.0, 0.70, 0.30, 0.0)]))
		for i in 7: draw_circle(c, size.y * (0.10 + 0.055 * i), Color(1.0, 0.80, 0.45, 0.030 * (1.0 + flash)))
		for q in sparks:
			var u := fposmod(q[1] + t * 0.10 * (0.4 + q[2]), 1.0)
			draw_circle(Vector2((q[0] + 0.02 * sin(t + q[3])) * size.x, (1.05 - u) * size.y), (1.0 + 2.0 * q[2]) * (1.0 if nar else 1.6), Color(1.0, 0.84, 0.48, (1.0 - u) * 0.7 * (0.6 + 0.4 * sin(t * 5.0 + q[3]))))
	if at < stars.size() and hold < 1.6:
		var f := ThemeDB.fallback_font if L.title_font == null else L.title_font
		var s := L.t("CR_TAP")
		var fs := 13 if nar else 17
		draw_string(f, Vector2(size.x - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - 22, size.y - 18), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85, 0.6))
