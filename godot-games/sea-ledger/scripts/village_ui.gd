extends Control
## 「그날 밤」 수첩: 왼쪽 = 모은 단서 여덟 줄, 오른쪽 = 지금 거들 이웃. 거들고 돌아오면 단서에 도장이 찍힌다.
signal closed
const V = preload("res://scripts/village.gd")
const StoryScene = preload("res://scripts/story_scene.gd")
var market: Control
var book: Control
var scene: Control
var auto := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_show()

func _cur() -> Dictionary: return V.steps()[V.at()] if V.at() < V.steps().size() else {}

func _lab(s: String, px: int, c := Color(0.24, 0.14, 0.06), head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	return l

func _show(fresh := "") -> void:
	if book: book.queue_free()
	var cur := _cur()
	if cur.is_empty():
		_story(V.farewell(), func():
			V.leave()
			closed.emit())
		return
	var vs := get_viewport_rect().size
	var nar := UISkin.small()
	var k := minf(vs.x / 1280.0, vs.y / 720.0)
	book = Control.new()
	book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(book)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.02, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(dim)
	var w := minf(vs.x * 0.94, vs.y * 1.62)
	var h := vs.y * (0.94 if nar else 0.88)
	var x0 := (vs.x - w) * 0.5
	var y0 := (vs.y - h) * 0.5
	var cover := Panel.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.20, 0.11, 0.07)
	cs.border_color = Color(0.62, 0.44, 0.20)
	cs.set_border_width_all(2)
	cs.set_corner_radius_all(10)
	cs.shadow_color = Color(0, 0, 0, 0.6)
	cs.shadow_size = 24
	cover.add_theme_stylebox_override("panel", cs)
	cover.position = Vector2(x0 - 9, y0 - 8)
	cover.size = Vector2(w + 18, h + 16)
	book.add_child(cover)
	var pads: Array = []
	for side in 2:
		var pg := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/page_paper.gdshader")
		m.set_shader_parameter("side", float(side))
		pg.material = m
		pg.position = Vector2(x0 + w * 0.5 * side, y0)
		pg.size = Vector2(w * 0.5, h)
		pg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		book.add_child(pg)
		var v := VBoxContainer.new()
		var mg := (14.0 if nar else 38.0 * k + 6)
		v.position = pg.position + Vector2(mg, mg * 0.7)
		v.size = Vector2(w * 0.5 - mg * 2, h - mg * 1.4)
		v.add_theme_constant_override("separation", 2 if nar else int(9 * k))
		book.add_child(v)
		pads.append(v)
	# 왼쪽: 단서
	var a: VBoxContainer = pads[0]
	a.add_child(_lab(V.ui("book"), 21 if nar else int(40 * k), Color(0.40, 0.12, 0.08), true))
	a.add_child(_lab(V.ui("sub"), 11 if nar else int(17 * k), Color(0.45, 0.32, 0.18)))
	for i in V.steps().size():
		var s: Dictionary = V.steps()[i]
		var on: bool = V.got(str(s.id))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8 if nar else 14)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		a.add_child(row)
		var seal := Control.new()
		var d := 20.0 if nar else 40.0 * k
		seal.custom_minimum_size = Vector2(d, d)
		seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seal.draw.connect(func(): _seal(seal, d, on, i))
		row.add_child(seal)
		var l := _lab(V.say(str(s.clue)) if on else ("· · · · ·" if i != V.at() else V.ui("blank")), 12 if nar else int(18 * k), Color(0.22, 0.12, 0.05) if on else Color(0.62, 0.52, 0.38))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		if str(s.id) == fresh:   # 방금 얻은 단서: 도장이 쾅
			seal.pivot_offset = Vector2(d, d) * 0.5
			seal.scale = Vector2.ONE * 3.2
			seal.modulate.a = 0.0
			l.visible_ratio = 0.0
			var tw := create_tween()
			tw.tween_interval(0.25)
			tw.tween_property(seal, "modulate:a", 1.0, 0.10)
			tw.parallel().tween_property(seal, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func(): Sfx.play("stamp"))
			tw.tween_property(l, "visible_ratio", 1.0, 0.8)
	# 오른쪽: 지금 이웃
	var b: VBoxContainer = pads[1]
	b.add_child(_lab("%d / %d   %s" % [V.at() + 1, V.steps().size(), V.say(str(cur.place))], 12 if nar else int(18 * k), Color(0.45, 0.32, 0.18)))
	b.add_child(_lab(V.say(str(cur.title)), 20 if nar else int(34 * k), Color(0.30, 0.15, 0.05), true))
	var fr := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.14, 0.09, 0.05)
	fs.border_color = Color(0.60, 0.42, 0.18)
	fs.set_border_width_all(2 if nar else 4)
	fs.set_corner_radius_all(4)
	fs.shadow_color = Color(0, 0, 0, 0.35)
	fs.shadow_size = 8
	fr.add_theme_stylebox_override("panel", fs)
	fr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fr.custom_minimum_size = Vector2(h * 0.38, h * 0.38)
	b.add_child(fr)
	var im := TextureRect.new()
	im.texture = V.face(str(cur.id))
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fr.add_child(im)
	var nm := _lab(V.say(str(cur.who[0])), 15 if nar else int(24 * k), Color(0.30, 0.15, 0.05), true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(nm)
	var dl := _lab(V.say(str(cur.do)), 12 if nar else int(19 * k))
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(dl)
	var go := UISkin.button(V.ui("go"), "gold", Vector2(0, 52 if nar else 60 * k))
	go.pressed.connect(_go)
	b.add_child(go)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	b.add_child(row2)
	for q in [["skip", func():
		V.learn(str(cur.id), false)
		_show()], ["leave", func():
		V.leave()
		closed.emit()]]:
		var bt := UISkin.button(V.ui(q[0]), "paper", Vector2(0, 52 if nar else 42 * k))
		bt.add_theme_font_size_override("font_size", 11 if nar else int(15 * k))
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if nar: bt.size_flags_stretch_ratio = 1.5 if q[0] == "leave" else 1.0
		bt.clip_text = true
		bt.pressed.connect(q[1])
		row2.add_child(bt)
	book.modulate.a = 0.0
	create_tween().tween_property(book, "modulate:a", 1.0, 0.25)

func _seal(c: Control, d: float, on: bool, i: int) -> void:   # 붉은 밀랍 도장, 아직이면 빈 동그라미
	var m := Vector2(d, d) * 0.5
	if not on:
		c.draw_arc(m, d * 0.40, 0, TAU, 28, Color(0.60, 0.48, 0.32, 0.8 if i == V.at() else 0.4), 1.5, true)
		return
	var p := PackedVector2Array()
	for z in 28:
		var an := TAU * z / 28.0
		p.append(m + Vector2.from_angle(an) * d * (0.47 + 0.035 * sin(z * 2.3 + i * 1.7) + 0.02 * sin(z * 5.1 + i)))
	c.draw_colored_polygon(p, Color(0.56, 0.10, 0.08))
	c.draw_circle(m, d * 0.36, Color(0.68, 0.15, 0.11))
	c.draw_arc(m, d * 0.36, PI * 0.9, PI * 1.7, 16, Color(1.0, 0.55, 0.45, 0.55), 1.6, true)
	var ink := Color(0.38, 0.05, 0.04)
	c.draw_line(m + Vector2(0, -d * 0.20), m + Vector2(0, d * 0.20), ink, d * 0.05, true)
	c.draw_arc(m + Vector2(0, -d * 0.21), d * 0.05, 0, TAU, 12, ink, d * 0.035, true)
	c.draw_line(m + Vector2(-d * 0.10, -d * 0.09), m + Vector2(d * 0.10, -d * 0.09), ink, d * 0.045, true)
	c.draw_arc(m + Vector2(0, d * 0.02), d * 0.18, PI * 0.12, PI * 0.88, 14, ink, d * 0.05, true)

func _story(spec: Dictionary, after: Callable) -> void:
	if book: book.visible = false
	scene = StoryScene.new()
	add_child(scene)
	scene.play(spec)
	scene.closed.connect(func(_i): after.call())

func _go() -> void:
	var s := _cur()
	Sfx.play("paper")
	_story(V.scene(s, false), func(): _work(s))

func _work(s: Dictionary) -> void:
	if book: book.visible = false
	var j: Array = V.job(str(s.id))
	var v: Control = load("res://scripts/%s.gd" % j[0]).new()
	var done := func(ok: bool):
		if not ok:
			_show()
			return
		_story(V.scene(s, true), func():
			V.learn(str(s.id), true)
			_show(str(s.id)))
	if j[0] == "table_duel":
		v.lesson = true
		v.auto = auto
		add_child(v)
		v.closed.connect(func():
			v.queue_free()
			done.call(v.over))
		return
	if "auto" in v: v.auto = auto
	add_child(v)
	v.finished.connect(func(r: Dictionary): done.call(not r.is_empty() and int(r.get("n", 1)) > 0))   # 한 마리도 못 잡고 그만두면 그 수업은 그대로 남는다(건너뛰기는 따로)
	v.open(j[1])
