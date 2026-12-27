extends Control
## 놀이판 공통(어느 항구나 같다): 판, 지식카드, 상대의 촛불, 승부 연출. 규칙 = *_rules.gd. 걸린 것은 놀이 점수뿐이다.
signal closed
signal won
const ART := "res://assets/tablegame/%s"   # GPT 원화가 들어오면 저절로 쓴다
const CREAM := Color(1.0, 0.95, 0.83)
var u := 1.0                 # 화면 배율(1280×720 = 1)
var felt: ColorRect
var candle: Control
var say_l: Label
var over := false
var rng := RandomNumberGenerator.new()
var top: Control             # 띠·판이 놓이는 맨 앞

func stage() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport_rect().size
	get_viewport().disable_3d = true   # 화면을 다 덮으니 뒤의 바다는 그리지 않는다
	u = minf(size.x / 1280.0, size.y / 720.0)
	if ResourceLoader.exists(ART % "table.webp"): add_child(_pic(load(ART % "table.webp"), Rect2(Vector2.ZERO, size), TextureRect.STRETCH_KEEP_ASPECT_COVERED))
	else:
		felt = ColorRect.new()
		felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		felt.material = ShaderMaterial.new()
		felt.material.shader = load("res://shaders/table_felt.gdshader")
		felt.material.set_shader_parameter("aspect", size.x / size.y)
		felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(felt)
	candle = Control.new()
	candle.size = Vector2(90, 120) * u
	candle.position = pt(Vector2(100, 34)) if size.x / size.y < 2.0 else Vector2(size.x * 0.10, 6)
	candle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	candle.draw.connect(_draw_candle)
	add_child(candle)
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
	if candle: candle.queue_redraw()

func _draw_candle() -> void:
	var c := candle.size
	var up := maxf(0.0, flick)
	var lo := maxf(0.0, -flick)
	var base := Vector2(c.x * 0.5, c.y * 0.62)
	if ResourceLoader.exists(ART % "candle.png"): candle.draw_texture_rect(load(ART % "candle.png"), Rect2(Vector2.ZERO, c), false)
	else:
		candle.draw_circle(Vector2(c.x * 0.5, c.y * 0.94), c.x * 0.34, Color(0.44, 0.31, 0.12))
		candle.draw_circle(Vector2(c.x * 0.5, c.y * 0.925), c.x * 0.29, Color(0.66, 0.49, 0.20))
		candle.draw_rect(Rect2(c.x * 0.41, c.y * 0.62, c.x * 0.18, c.y * 0.30), Color(0.93, 0.88, 0.74))
		candle.draw_rect(Rect2(c.x * 0.41, c.y * 0.62, c.x * 0.06, c.y * 0.30), Color(1.0, 0.97, 0.88))
	var hi := c.y * (0.34 + 0.20 * up - 0.14 * lo) * (1.0 + 0.05 * sin(ct * 11.0) + 0.16 * lo * sin(ct * 31.0))
	var sway := c.x * (0.03 * sin(ct * 2.3) + 0.11 * lo * sin(ct * 23.0) + 0.05 * up * sin(ct * 13.0))
	for k in 4: candle.draw_circle(base - Vector2(-sway * 0.4, hi * 0.45), hi * (0.55 + 0.34 * k), Color(1.0, 0.62, 0.22, 0.10 + 0.04 * up - 0.03 * lo))
	for q in [[1.0, Color(1.0, 0.50, 0.12, 0.92)], [0.72, Color(1.0, 0.78, 0.30)], [0.42, Color(1.0, 0.97, 0.80)]]:
		var p := PackedVector2Array()
		for i in 15:
			var v := i / 14.0 * 2.0 - 1.0
			var y := absf(v)
			p.append(base + Vector2(signf(v) * c.x * 0.13 * float(q[0]) * sin(minf(1.0, (1.0 - y) * 1.35) * PI * 0.5) * (1.0 if y < 1.0 else 0.0) + sway * y * y, -hi * float(q[0]) * y))
		candle.draw_colored_polygon(p, q[1])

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
	var mine: bool = GameState.discovered.has(id)
	var sh := _panel(t.size, Color(0, 0, 0, 0.0), Color.TRANSPARENT, 0)
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.5)
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = int(7 * u) + 2
	(sh.get_theme_stylebox("panel") as StyleBoxFlat).shadow_offset = Vector2(2, 4) * u
	t.add_child(sh)
	var back := _panel(t.size, Color("16243c"), Color("c9a04a"), 2)
	back.name = "Back"
	t.add_child(back)
	if ResourceLoader.exists(ART % "card_back.png"): back.add_child(_pic(load(ART % "card_back.png"), Rect2(Vector2.ZERO, t.size), TextureRect.STRETCH_SCALE))
	else: back.draw.connect(func(): _draw_back(back))
	var face := _panel(t.size, Color("f4e9cf"), Color("e8b83c") if mine else tint.darkened(0.1), 3 if mine else 2)   # 내가 찾은 카드는 금테
	face.name = "Face"
	t.add_child(face)
	var m := 5.0 * u + 1.0
	var foot := 24.0 * maxf(u, 0.62) if str(opt.get("name", "")) != "" else 0.0
	var clip := Control.new()
	clip.clip_contents = false   # 기울어져도 테두리가 매끈하게
	clip.position = Vector2(m, m)
	clip.size = t.size - Vector2(m * 2, m * 2 + foot)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(clip)
	if id != "": clip.add_child(_pic(GameState.Explore.art(id), Rect2(Vector2.ZERO, clip.size), TextureRect.STRETCH_KEEP_ASPECT_COVERED))
	var fr := ART % ("card_frame_gold.png" if mine else "card_frame.png")
	if ResourceLoader.exists(fr): face.add_child(_pic(load(fr), Rect2(Vector2.ZERO, t.size), TextureRect.STRETCH_SCALE))
	if foot > 0.0:
		var nm := text(str(opt.name), 14, Color(0.20, 0.11, 0.04), true)
		nm.add_theme_constant_override("outline_size", 0)
		nm.position = Vector2(m, t.size.y - foot - 1)
		nm.size = Vector2(t.size.x - m * 2, foot)
		nm.clip_text = true
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		face.add_child(nm)
	if str(opt.get("corner", "")) != "":
		var c := text(str(opt.corner), int(opt.get("corner_px", 15)), Color.WHITE, true)
		c.name = "Corner"
		var sb := plate(Color(tint, 0.96), Color(1, 0.92, 0.72))
		sb.content_margin_left = 6 * u + 2
		sb.content_margin_right = 6 * u + 2
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		c.add_theme_stylebox_override("normal", sb)
		c.position = Vector2(-3, -3) * u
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
		await pause(0.38)
		if is_instance_valid(t) and t.button_pressed:
			t.set_meta("held", true)
			_zoom(id))
	t.button_up.connect(_unzoom)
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

func _draw_back(p: Control) -> void:   # 뒷면: 금빛 나침반
	var c := p.size * 0.5
	var r := minf(c.x, c.y) * 0.62
	var g := Color("c9a04a")
	p.draw_rect(Rect2(Vector2.ONE * 6 * u, p.size - Vector2.ONE * 12 * u), Color(g, 0.7), false, 1.0)
	p.draw_arc(c, r, 0, TAU, 40, g, 1.4, true)
	p.draw_arc(c, r * 0.82, 0, TAU, 40, Color(g, 0.6), 1.0, true)
	for i in 8:
		var a := TAU * i / 8.0
		var l := r * (1.18 if i % 2 == 0 else 0.7)
		var d := Vector2.from_angle(a)
		var n := d.orthogonal() * r * 0.13
		p.draw_colored_polygon(PackedVector2Array([c + d * l, c + n + d * r * 0.16, c]), g)
		p.draw_colored_polygon(PackedVector2Array([c + d * l, c - n + d * r * 0.16, c]), g.darkened(0.35))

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
	get_viewport().disable_3d = false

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

func say(s: String, p: Vector2) -> void:   # 상대의 한마디
	say_l.text = s
	say_l.visible = s != ""
	say_l.reset_size()
	say_l.position = pt(p) - Vector2(0, say_l.size.y * 0.5)
	say_l.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(say_l, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6 + s.length() * 0.05)
	tw.tween_property(say_l, "modulate:a", 0.0, 0.4)

func pause(s: float) -> void:
	await get_tree().create_timer(s).timeout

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
		var t := card(str(ids[i]), Vector2(150, 208) if n <= 4 else Vector2(118, 164), {"name": GameState.card_name(str(ids[i]))})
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

static func record(game: String, won: int, pts: int) -> void:   # won: 1 이김 · 0 비김 · -1 짐
	var s: Dictionary = GameState.saga.get("table", {})
	var r: Dictionary = s.get(game, {}) if s.get(game) is Dictionary else {}
	var k: String = "w" if won > 0 else ("l" if won < 0 else "d")
	r[k] = int(r.get(k, 0)) + 1
	if won > 0:
		r["pts"] = int(r.get("pts", 0)) + pts
		r["best"] = maxi(int(r.get("best", 0)), pts)
	s[game] = r
	if int(s.get("day", -1)) != GameState.day:   # 하루 한 판은 말동무가 된다
		s["day"] = GameState.day
		GameState.Tongues.gain(GameState.Tongues.of_port(GameState.port_id), 2)
	GameState.saga["table"] = s
	GameState.save_game()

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
	return (mine + rest).slice(0, n)
