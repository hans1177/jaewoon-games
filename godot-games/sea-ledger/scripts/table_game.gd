extends Control
## 놀이판 공통(어느 항구나 같다): 판, 지식카드, 상대의 촛불, 승부 연출. 규칙 = *_rules.gd. 걸린 것은 놀이 점수뿐이다.
signal closed
signal won
const ART := "res://assets/tablegame/%s"   # GPT 원화가 들어오면 저절로 쓴다
const Album = preload("res://scripts/album.gd")
const CREAM := Color(1.0, 0.95, 0.83)
var u := 1.0                 # 화면 배율(1280×720 = 1)
var felt: ColorRect
var candle: Control
var say_l: Label
var over := false
var rng := RandomNumberGenerator.new()
var top: Control             # 띠·판이 놓이는 맨 앞
## 상대의 성격 = 촛불 빛. 겁 · 허풍 · 셈 · 종잡을 수 없음. [불빛, 배짱, 실력]
const TEMPER := {"timid": [Color(0.45, 0.72, 1.0), 0.05, 0.70], "bluff": [Color(1.0, 0.42, 0.24), 0.95, 0.72], "cool": [Color(0.96, 0.96, 0.90), 0.35, 0.92], "wild": [Color(0.78, 0.50, 1.0), 0.70, 0.60]}
var temper := "cool"
var lesson := false          # 배우는 판: 기록·밑그림이 남지 않는다
var used := {}               # 이 판에서 내가 쓴 원화 → 이기면 별이 붙는다

func stage(game := true) -> void:
	rng.randomize()
	temper = TEMPER.keys()[rng.randi() % 4]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport_rect().size
	load("res://scripts/quiet.gd").hush(self)   # 화면을 다 덮으니 뒤의 바다는 그리지 않는다
	u = minf(size.x / 1280.0, size.y / 720.0)
	if ResourceLoader.exists(ART % "table.webp"): add_child(_pic(load(ART % "table.webp"), Rect2(Vector2.ZERO, size), TextureRect.STRETCH_KEEP_ASPECT_COVERED))
	else:
		felt = ColorRect.new()
		felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		felt.material = ShaderMaterial.new()
		felt.material.shader = load("res://shaders/table_felt.gdshader")
		felt.material.set_shader_parameter("aspect", size.x / size.y)
		felt.material.set_shader_parameter("oak", load("res://assets/env/one_wood.webp"))
		var cl: Color = Album.CLOTH[Album.back()]
		felt.material.set_shader_parameter("cloth_c", Vector3(cl.r, cl.g, cl.b))
		felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(felt)
	candle = ColorRect.new()
	candle.size = Vector2(184, 184) * u
	candle.position = pt(Vector2(52, -14))
	candle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	candle.material = ShaderMaterial.new()
	(candle.material as ShaderMaterial).shader = load("res://shaders/table_candle.gdshader")
	(candle.material as ShaderMaterial).set_shader_parameter("fire", TEMPER[temper][0])
	add_child(candle)
	candle.visible = game
	say_l = text("", 19, CREAM)
	say_l.add_theme_stylebox_override("normal", plate(Color(0.06, 0.05, 0.05, 0.86)))
	say_l.visible = false
	say_l.z_index = 40
	add_child(say_l)
	top = Control.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.z_index = 50
	add_child(top)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(110, 48) * maxf(u, 0.72))
	x.position = Vector2(size.x - x.custom_minimum_size.x - 12, 10)
	x.pressed.connect(func(): closed.emit())
	top.add_child(x)
	if game and load("res://scripts/table_rules.gd").PAGE.has(game_kind()):
		rule_b = UISkin.button(L.t("TR_TITLE"), "ink", Vector2(134, 48) * maxf(u, 0.72))
		rule_b.add_theme_font_size_override("font_size", int(17 * maxf(u, 0.76)))
		rule_b.position = Vector2(x.position.x - rule_b.custom_minimum_size.x - 8, 10)
		rule_b.pressed.connect(show_rules)
		top.add_child(rule_b)
		if not load("res://scripts/table_rules.gd").seen(game_kind()):   # 처음 하는 놀이: 단추가 반짝인다(저절로 펴지지는 않는다)
			var tw := rule_b.create_tween().set_loops()
			tw.tween_property(rule_b, "modulate", Color(1.7, 1.5, 1.0), 0.5).set_trans(Tween.TRANS_SINE)
			tw.tween_property(rule_b, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)
			rule_b.set_meta("tw", tw)
	var n := streak() if game else 0
	if n >= 2:
		heat(minf(0.8, n * 0.14))
		var s := text(L.t("TB_STREAK", {"n": n}), 20, Color(1.0, 0.84, 0.36), true)
		s.position = pt(Vector2(1010, 20))
		top.add_child(s)

static func streak() -> int: return int(GameState.saga.get("table", {}).get("streak", 0))
static func stars(id: String) -> int:   # 이긴 판에 쓴 횟수 1 · 3 · 6 → 별 하나 · 둘 · 셋
	var n := int(GameState.saga.get("table", {}).get("stars", {}).get(id, 0))
	return 3 if n >= 6 else (2 if n >= 3 else (1 if n >= 1 else 0))

## No new relationship/reward state; this is the existing candle rival and local table.
func light_motion() -> bool:
	return bool(L._load_settings().get("reduce_motion", false))

func hello(s: String, p: Vector2) -> void:
	var intro := L.t("TB_STORY_" + game_kind().to_upper(), {"port": GameState.port_name(GameState.port_id)})
	say(intro + "\n" + L.t("TB_T_" + temper.to_upper()) + "\n" + s, p, true)

func story_end(w: int) -> String:
	return L.t("TB_STORY_WIN" if w > 0 else ("TB_STORY_LOSE" if w < 0 else "TB_STORY_DRAW"))

## 숨죽이는 순간: 둘레가 어두워지고 심장이 두 번 뛴다
func hush(secs := 1.1) -> void:
	var d := ColorRect.new()
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hush.gdshader")
	d.material = m
	add_child(d)
	move_child(top, -1)
	var tw := create_tween()
	tw.tween_method(func(q: float): m.set_shader_parameter("k", q), 0.0, 1.0, 0.3)
	tw.tween_interval(secs)
	tw.tween_method(func(q: float): m.set_shader_parameter("k", q), 1.0, 0.0, 0.5)
	tw.tween_callback(d.queue_free)
	var n := get_node_or_null("/root/Sfx")
	for i in 2:
		if n: n.play("flop", 2.0, 0.42)
		await pause(0.17)
		if n: n.play("flop", -3.0, 0.34)
		await pause(maxf(0.1, secs * 0.5 - 0.17))

## 크게 튀어 오르는 한마디: 연속! 싹쓸이!
func shout(s: String, p: Vector2, c := Color(1.0, 0.84, 0.34)) -> void:
	var l := text(s, 46, c, true)
	l.add_theme_constant_override("outline_size", 12)
	top.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size * 0.5
	l.position = pt(p) - l.size * 0.5
	l.rotation = -0.06
	l.scale = Vector2.ONE * 0.2
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 1.12, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.55)
	tw.tween_property(l, "position:y", l.position.y - 46 * u, 0.3)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

func heat(v: float) -> void:   # 더 갈수록 판 가장자리가 달아오른다
	if felt: create_tween().tween_method(func(q: float): felt.material.set_shader_parameter("heat", q), float(felt.material.get_shader_parameter("heat") if felt.material.get_shader_parameter("heat") != null else 0.0), v, 0.5)

# ---------- 상대의 촛불: 얼굴 대신 속마음이 비친다 ----------
var mind := "calm"
var ct := 0.0
var flick := 0.0
func mood(m: String) -> void:   # calm 고요 · smile 활활 · tense 파르르
	mind = m

func _process(d: float) -> void:
	ct += d
	flick = lerpf(flick, {"calm": 0.0, "smile": 1.0, "tense": -1.0}[mind], 1.0 - exp(-3.0 * d))
	if candle:
		(candle.material as ShaderMaterial).set_shader_parameter("up", maxf(0.0, flick))
		(candle.material as ShaderMaterial).set_shader_parameter("lo", maxf(0.0, -flick))

# ---------- 카드: 지식카드 원화 그대로 ----------
## opt = {corner 글, tint 색, name 이름, foot 아래 글}
func card(id: String, sz: Vector2, opt := {}) -> Control:
	var t := Button.new()
	t.flat = true
	t.focus_mode = Control.FOCUS_NONE
	t.set_meta("sfx_off", true)
	for q in ["normal", "hover", "pressed", "disabled", "focus"]: t.add_theme_stylebox_override(q, StyleBoxEmpty.new())
	t.size = sz * u
	t.custom_minimum_size = t.size
	t.pivot_offset = t.size * 0.5
	var tint: Color = opt.get("tint", Color("6d5a3a"))
	var mine: bool = Album.known(id) if not opt.has("gold") else bool(opt.gold)   # 금테 = 이해한 카드
	var sh := _panel(t.size, Color(0, 0, 0, 0.0), Color.TRANSPARENT, 0)
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = int(7 * u) + 2
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_offset = Vector2(2, 4) * u
	t.add_child(sh)
	var back := _pic(load(ART % ("back_%s.webp" % Album.back())), Rect2(Vector2.ZERO, t.size), TextureRect.STRETCH_SCALE)
	back.name = "Back"
	back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.add_child(back)
	# 앞면: 카드·원화·뒷면이 모두 0.7 비율이라 잘리거나 남는 곳이 없다
	var tx: Texture2D = GameState.Explore.art(id) if id != "" else null
	var face := ColorRect.new()
	face.name = "Face"
	face.size = t.size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/card_face.gdshader")
	fm.set_shader_parameter("has_art", 1.0 if tx else 0.0)
	if tx:
		fm.set_shader_parameter("art", tx)
		fm.set_shader_parameter("art_ratio", float(tx.get_width()) / tx.get_height())
	fm.set_shader_parameter("tint", tint)
	fm.set_shader_parameter("grow", float(opt.get("grow", 2.0)))
	fm.set_shader_parameter("gold", 1.0 if mine else 0.0)
	fm.set_shader_parameter("seed", randf())
	var foot := t.size.y * 0.125 if str(opt.get("name", "")) != "" else 0.0
	fm.set_shader_parameter("plate", 0.125 if foot > 0.0 else 0.0)
	face.material = fm
	t.add_child(face)
	var m := t.size.x * 0.05
	if foot > 0.0:
		var nm := text(str(opt.name), 16, Color(1.0, 0.94, 0.80), true)
		nm.add_theme_constant_override("outline_size", 3)
		var fs := nm.get_theme_font_size("font_size")   # 긴 이름은 글씨를 줄여 띠 안에 맞춘다
		var fw := nm.get_theme_font("font").get_string_size(str(opt.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if fw > t.size.x * 0.80: nm.add_theme_font_size_override("font_size", maxi(9, int(fs * t.size.x * 0.80 / fw)))
		nm.position = Vector2(m, t.size.y - foot - t.size.x * 0.008)
		nm.size = Vector2(t.size.x - m * 2, foot - t.size.x * 0.03)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.name = "Name"
		face.add_child(nm)
	if stars(id) > 0:
		var st_ := text("★".repeat(stars(id)), 15, Color(1.0, 0.82, 0.26), true)
		st_.name = "Stars"
		st_.position = Vector2(m + 4, t.size.y - foot - 24 * maxf(u, 0.66))
		face.add_child(st_)
	if str(opt.get("corner", "")) != "":
		var c := text(str(opt.corner), int(opt.get("corner_px", 15)), Color.WHITE, true)
		c.name = "Corner"
		var sb := plate(Color(tint, 0.96), Color(1, 0.92, 0.72))
		sb.content_margin_left = 6 * u + 2
		sb.content_margin_right = 6 * u + 2
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		c.add_theme_stylebox_override("normal", sb)
		c.position = Vector2(-5, -5) * u
		face.add_child(c)
	var g := _panel(t.size, Color(1, 0.85, 0.4, 0.0), Color(1.0, 0.86, 0.42), 4)   # 고를 수 있을 때 둘레가 빛난다
	g.name = "Glow"
	(g.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false   # 원화는 가리지 않는다
	(g.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(1.0, 0.80, 0.30, 0.55)
	(g.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = int(12 * u)
	g.modulate.a = 0.0
	t.add_child(g)
	show_face(t, true)
	t.set_meta("id", id)
	t.button_down.connect(func():   # 길게 누르면 원화를 크게
		t.set_meta("held", false)
		if id == "" or not t.get_meta("up"): return
		await pause(0.65)
		if is_instance_valid(t) and t.button_pressed:
			t.set_meta("held", true)
			_zoom(id))
	t.button_up.connect(_unzoom)
	t.keep_pressed_outside = true   # 손가락이 조금 미끄러져도 눌린 것으로
	return t

var zoomed: Control
func _zoom(id: String) -> void:
	_unzoom()
	zoomed = ColorRect.new()
	(zoomed as ColorRect).color = Color(0.02, 0.02, 0.04, 0.82)
	zoomed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	zoomed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(zoomed)
	var im := _pic(GameState.Explore.art(id), at(Rect2(240, 30, 800, 580)), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	im.pivot_offset = im.size * 0.5
	im.scale = Vector2.ONE * 0.8
	zoomed.add_child(im)
	create_tween().tween_property(im, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var l := text(GameState.card_name(id) + "  ·  " + L.t("FIELD_" + str(GameState.Explore.data().cards[id].field).to_upper()), 26, Color(1.0, 0.92, 0.66), true)
	l.position = Vector2(0, pt(Vector2(0, 630)).y)
	l.size = Vector2(size.x, 40 * u)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zoomed.add_child(l)
	sfx("paper", -8.0)

func _unzoom() -> void:
	if zoomed and is_instance_valid(zoomed): zoomed.queue_free()
	zoomed = null

func _panel(sz: Vector2, bg: Color, edge: Color, w: int) -> Panel:
	var p := Panel.new()
	p.size = sz
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_corner_radius_all(int(9 * u) + 1)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func show_face(t: Control, up: bool) -> void:
	(t.get_node("Face") as Control).visible = up
	(t.get_node("Back") as Control).visible = not up
	t.set_meta("up", up)

func flip(t: Control, up: bool, slow := 1.0) -> void:
	var k := t.scale.x
	var tw := create_tween()
	tw.tween_property(t, "scale:x", 0.03, 0.11 * slow).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): show_face(t, up))
	tw.tween_property(t, "scale:x", k, 0.16 * slow).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sfx("paper", -5.0)
	await tw.finished

func glow(t: Control, on: bool) -> void:
	var g: Control = t.get_node("Glow")
	if t.has_meta("gt") and is_instance_valid(t.get_meta("gt")): (t.get_meta("gt") as Tween).kill()
	if not on:
		g.modulate.a = 0.0
		return
	var tw := create_tween().set_loops()
	tw.tween_property(g, "modulate:a", 0.95, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(g, "modulate:a", 0.35, 0.5).set_trans(Tween.TRANS_SINE)
	t.set_meta("gt", tw)

func go(t: Control, p: Vector2, secs := 0.32, k := 1.0, turn_ := 0.0) -> void:   # 카드가 미끄러져 간다(p = 가운데)
	var tw := create_tween().set_parallel()
	tw.tween_property(t, "position", p - t.size * 0.5, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "rotation", turn_, secs)
	tw.tween_property(t, "scale", Vector2.ONE * k, secs)

func burst(p: Vector2, n := 16, c := Color(1.0, 0.86, 0.45)) -> void:   # 짝이 맞는 순간의 빛
	var r := Control.new()
	r.position = p
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(r)
	var v := [0.0]
	var dirs: Array = range(n).map(func(i): return Vector2.from_angle(TAU * i / n + randf() * 0.3) * randf_range(0.7, 1.25))
	r.draw.connect(func():
		var k: float = v[0]
		r.draw_circle(Vector2.ZERO, 70 * u * k, Color(c, 0.30 * (1.0 - k)))
		r.draw_arc(Vector2.ZERO, 92 * u * k, 0, TAU, 40, Color(c, 1.0 - k), 3.0 * u + 1.0, true)
		for d in dirs: r.draw_line(d * 96 * u * k, d * (96 * k + 22 * (1.0 - k)) * u, Color(c.lightened(0.3), 1.0 - k), 2.4 * u + 0.6, true))
	var tw := create_tween()
	tw.tween_method(func(q: float):
		v[0] = q
		r.queue_redraw(), 0.0, 1.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(r.queue_free)

func _exit_tree() -> void:
	pass

## 1280×720 으로 적은 자리 → 실제 화면(가운데 맞춤)
func at(r: Rect2) -> Rect2:
	return Rect2(pt(r.position), r.size * u)

func pt(p: Vector2) -> Vector2:
	return size * 0.5 + (p - Vector2(640, 360)) * u

func _pic(tx: Texture2D, r: Rect2, mode: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tx
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = mode as TextureRect.StretchMode
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func text(s: String, px: int, c: Color, head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", maxi(12, int(px * maxf(u, 0.66))))
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	return l

func plate(c: Color, edge := Color(0.80, 0.60, 0.28)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(int(10 * u) + 2)
	s.content_margin_left = 14 * u + 4
	s.content_margin_right = 14 * u + 4
	s.content_margin_top = 6 * u + 2
	s.content_margin_bottom = 6 * u + 2
	return s

func sfx(n: String, db := 0.0) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s: s.play(n, db)

var say_tw: Tween
func say(s: String, p: Vector2, wrap := false) -> void:   # 상대의 한마디
	if say_tw and say_tw.is_valid(): say_tw.kill()
	say_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	say_l.custom_minimum_size.x = minf(560 * u, size.x - 24) if wrap else 0.0
	say_l.text = s
	say_l.visible = s != ""
	say_l.reset_size()
	var pos := pt(p) - Vector2(0, say_l.size.y * 0.5)
	say_l.position = Vector2(clampf(pos.x, 8, maxf(8.0, size.x - say_l.size.x - 8)), clampf(pos.y, 8, maxf(8.0, size.y - say_l.size.y - 8)))
	say_l.modulate.a = 1.0 if light_motion() else 0.0
	say_tw = create_tween()
	say_tw.tween_property(say_l, "modulate:a", 1.0, 0.01 if light_motion() else 0.18)
	say_tw.tween_interval(minf(4.8, 2.1 + s.length() * 0.028) if wrap else 2.6 + s.length() * 0.05)
	say_tw.tween_property(say_l, "modulate:a", 0.0, 0.01 if light_motion() else 0.3)

func pause(s: float) -> void:
	while is_instance_valid(rules): await get_tree().process_frame   # 놀이 방법을 읽는 동안 기다린다
	await get_tree().create_timer(s).timeout

## 놀이 방법 한 장
var rules: Control
var rule_b: Button
func show_rules() -> void:
	if is_instance_valid(rules):
		rules.queue_free()
		return
	if rule_b and rule_b.has_meta("tw"):
		(rule_b.get_meta("tw") as Tween).kill()
		rule_b.remove_meta("tw")
		rule_b.modulate = Color.WHITE
	rules = load("res://scripts/table_rules.gd").new()
	top.add_child(rules)
	rules.open(game_kind())
	top.move_child(rule_b, -1)   # 단추를 다시 눌러 닫을 수 있게 위에 둔다
	rule_b.z_index = 61

func game_kind() -> String:
	return str(get_script().resource_path.get_file().get_basename()).trim_prefix("table_")

## 묶음·승부의 순간: 그 카드들이 가운데로 날아와 부채꼴로 펼쳐지고 빛줄기가 돈다
func banner(ids: Array, title: String, sub := "", c := Color(1.0, 0.80, 0.34), plate_ := "") -> void:
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(box)
	var mid := size * Vector2(0.5, 0.47)
	if plate_ != "" and ResourceLoader.exists(ART % (plate_ + ".webp")):
		var bg := _pic(load(ART % (plate_ + ".webp")), Rect2(Vector2.ZERO, size), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		bg.show_behind_parent = true
		bg.modulate.a = 0.0
		box.add_child(bg)
		create_tween().tween_property(bg, "modulate:a", 1.0, 0.25)
	var v := [0.0]
	box.draw.connect(func():
		var k: float = v[0]
		box.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.58 * k))
		for i in 18:
			var a := TAU * i / 18.0 + ct * 0.35
			var w := 0.055 + 0.03 * sin(i * 2.7)
			box.draw_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a - w) * size.x * 0.62, mid + Vector2.from_angle(a + w) * size.x * 0.62]), PackedColorArray([Color(c, 0.42 * k), Color(c, 0), Color(c, 0)])))
	var spin := create_tween().set_loops()
	spin.tween_callback(box.queue_redraw).set_delay(0.02)
	create_tween().tween_method(func(q: float): v[0] = q, 0.0, 1.0, 0.25)
	var n := ids.size()
	var cards: Array = []
	for i in n:
		var t := card(str(ids[i]), Vector2(154, 220) if n <= 4 else Vector2(118, 168.6), {"name": GameState.card_name(str(ids[i]))})
		box.add_child(t)
		t.position = mid + Vector2(0, size.y * 0.6)
		t.scale = Vector2.ONE * 0.4
		var o := i - (n - 1) * 0.5
		var tw := create_tween().set_parallel()
		tw.tween_property(t, "position", mid - t.size * 0.5 + Vector2(o * (t.size.x * 0.82), absf(o) * absf(o) * 7 * u), 0.42).set_delay(0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "rotation", o * 0.085, 0.42).set_delay(0.05 * i)
		tw.tween_property(t, "scale", Vector2.ONE, 0.42).set_delay(0.05 * i)
		cards.append(t)
	var l := text(title, 50, Color(1.0, 0.92, 0.66), true)
	l.add_theme_constant_override("outline_size", 14)
	l.position = Vector2(0, mid.y + 108 * u)
	l.size = Vector2(size.x, 70 * u)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.8
	l.modulate.a = 0.0
	box.add_child(l)
	var tl := create_tween().set_parallel()
	tl.tween_property(l, "scale", Vector2.ONE, 0.26).set_delay(0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tl.tween_property(l, "modulate:a", 1.0, 0.16).set_delay(0.30)
	tl.tween_callback(func(): sfx("stamp")).set_delay(0.42)
	if sub != "":
		var q := text(sub, 22, CREAM)
		q.position = Vector2(0, mid.y + 178 * u)
		q.size = Vector2(size.x, 34 * u)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(q)
	sfx("bell")
	await pause(1.75)
	var out := create_tween()
	out.tween_property(box, "modulate:a", 0.0, 0.25)
	await out.finished
	spin.kill()
	box.queue_free()

## 가운데 판에서 고르기 → 고른 번호
func ask(title: String, body: String, labels: Array, pic: Texture2D = null) -> int:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.add_child(shade)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, int(24 + 22 * u), 44))
	p.custom_minimum_size.x = 520 * u + 40
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(8 * u) + 3)
	p.add_child(v)
	for q in [[title, 28, Color(0.36, 0.17, 0.05), true], [body, 18, Color(0.22, 0.13, 0.06), false]]:
		if q[0] == "": continue
		var l := text(q[0], q[1], q[2], q[3])
		l.add_theme_constant_override("outline_size", 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	if pic:
		var im := _pic(pic, Rect2(0, 0, 100, 100), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		im.custom_minimum_size = Vector2(0, 230 * u)
		v.add_child(im)
	var got := [-1]
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", int(12 * u))
	v.add_child(h)
	for i in labels.size():
		var b := UISkin.button(str(labels[i]), "gold" if i == 0 else "ink", Vector2(150, 56) * maxf(u, 0.76))
		b.add_theme_font_size_override("font_size", int(18 * maxf(u, 0.72)))
		b.pressed.connect(func(): got[0] = i)
		h.add_child(b)
	while got[0] < 0:
		if auto: got[0] = 0
		await get_tree().process_frame
	shade.queue_free()
	return got[0]

var auto := false            # 촬영·시험: 스스로 둔다

static func record(game: String, won: int, pts: int, cards: Array = []) -> void:   # won: 1 이김 · 0 비김 · -1 짐
	var s: Dictionary = GameState.saga.get("table", {})
	var r: Dictionary = s.get(game, {}) if s.get(game) is Dictionary else {}
	var k: String = "w" if won > 0 else ("l" if won < 0 else "d")
	r[k] = int(r.get(k, 0)) + 1
	if won > 0:
		r["pts"] = int(r.get("pts", 0)) + pts
		r["best"] = maxi(int(r.get("best", 0)), pts)
	s[game] = r
	s["streak"] = int(s.get("streak", 0)) + 1 if won > 0 else (0 if won < 0 else int(s.get("streak", 0)))
	if won > 0:
		var st: Dictionary = s.get("stars", {})
		for id in cards:
			if str(id) != "": st[str(id)] = mini(6, int(st.get(str(id), 0)) + 1)
		s["stars"] = st
	if int(s.get("day", -1)) != GameState.day:   # 하루 한 판은 말동무가 된다
		s["day"] = GameState.day
		GameState.Tongues.gain(GameState.Tongues.of_port(GameState.port_id), 2)
	GameState.saga["table"] = s
	GameState.save_game()

## 이기면 이 대륙에서 아직 모르는 카드의 밑그림 한 장과 있는 곳의 귀띔
func gift() -> void:
	var id: String = Album.sketch(GameState.port_id, rng)
	if id == "": return
	GameState.save_game()
	var sh := ColorRect.new()
	sh.color = Color(0.02, 0.02, 0.04, 0.72)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.add_child(sh)
	var c := card(id, Vector2(280, 400), {"name": GameState.card_name(id), "grow": 0.0, "gold": false})
	c.position = pt(Vector2(640, 300)) - c.size * 0.5
	sh.add_child(c)
	var l := text(L.t("AL_SKETCH"), 28, Color(1.0, 0.88, 0.52), true)
	var h := text(Album.hint(id), 21, CREAM)
	for q in [[l, 536.0], [h, 582.0]]:
		sh.add_child(q[0])
		q[0].position = Vector2(0, pt(Vector2(0, q[1])).y)
		q[0].size = Vector2(size.x, 40 * u)
		q[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.modulate.a = 0.0
	var tw := create_tween()   # 그림자에서 연필 선이 돋아난다
	tw.tween_interval(0.5)
	tw.tween_callback(func(): sfx("paper"))
	tw.tween_method(func(v: float): c.get_node("Face").material.set_shader_parameter("grow", v), 0.0, 1.0, 1.4)
	tw.tween_callback(func():
		sfx("bell")
		burst(c.position + c.size * 0.5, 20))
	tw.tween_property(h, "modulate:a", 1.0, 0.3)
	await tw.finished
	var b := UISkin.button(L.t("OK"), "gold", Vector2(170, 54) * maxf(u, 0.76))
	b.position = Vector2((size.x - b.custom_minimum_size.x) * 0.5, pt(Vector2(0, 636)).y)
	sh.add_child(b)
	var done := [auto]
	b.pressed.connect(func(): done[0] = true)
	while not done[0]: await get_tree().process_frame
	if auto: await pause(1.2)
	sh.queue_free()

func again(file: String) -> void:   # 한 판 더
	var fresh: Control = load("res://scripts/%s.gd" % file).new()
	for x in closed.get_connections(): fresh.closed.connect(x.callable)
	for x in won.get_connections(): fresh.won.connect(x.callable)
	get_parent().add_child(fresh)
	queue_free()

const SKY := ["geo_typhoon", "geo_monsoon", "geo_sea_fog", "geo_waterspout", "geo_mistral", "geo_harmattan", "geo_green_flash"]   # 도감에서는 지리지만 놀이판에서는 날씨로 센다(날씨 원화가 두 장뿐이라)
## 판에 쓸 지식카드 그림: 그 분류에서 내가 찾은 것 먼저, 모자라면 다른 그림
static func art_for(field: String, n: int, rng_: RandomNumberGenerator) -> Array:
	var mine: Array = []
	var rest: Array = []
	for id in GameState.Explore.data().cards:
		if ("Weather" if SKY.has(id) else str(GameState.Explore.data().cards[id].field)) != field or not ResourceLoader.exists("res://assets/cards/%s.webp" % id): continue
		(mine if GameState.discovered.has(id) else rest).append(str(id))
	for l in [mine, rest]:
		for i in range(l.size() - 1, 0, -1):
			var j := rng_.randi_range(0, i)
			var x: String = l[i]
			l[i] = l[j]
			l[j] = x
	# 내가 찾은 것이 자주 나오되, 늘 같은 그림만 나오지 않게 섞는다(오너 22:53 "랜덤 아닌 것 같아")
	var out: Array = []
	while out.size() < n and not (mine.is_empty() and rest.is_empty()):
		out.append(mine.pop_back() if not mine.is_empty() and (rest.is_empty() or rng_.randf() < 0.35) else rest.pop_back())
	return out
