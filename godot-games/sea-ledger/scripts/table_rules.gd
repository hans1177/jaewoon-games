extends Control
## 놀이 방법 한 장(오너 2026-12-27 18:33 "규칙설명 필요"). 놀이판의 "놀이 방법" 단추로 언제든 펴고 닫는다(18:45). 네 칸 그림 + 한 줄씩.
const PAGE := {"duel": 4, "pairs": 4, "lineup": 4}
const Duel = preload("res://scripts/duel_rules.gd")
var kind := ""
var compact_scale := 1.0


static func seen(k: String) -> bool: return bool(L._load_settings().get("rule_" + k, false))


func open(k: String) -> void:
	kind = k
	L._save_settings({"rule_" + k: true})
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	var sm := UISkin.small()
	var vs := get_viewport_rect().size
	# Canvas-items expand keeps a larger logical canvas on a phone. Size controls for actual pixels.
	compact_scale = maxf(1.0, vs.y / maxf(1.0, float(get_window().size.y))) if sm else 1.0
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.01, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var w := minf(vs.x * 0.94, 1080.0 * compact_scale)
	var h := minf(vs.y * 0.94, 600.0 * compact_scale)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UISkin.card(sm))
	p.size = Vector2(w, h)
	p.position = (vs - p.size) * 0.5
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	var th := 34.0 * compact_scale if sm else 60.0
	_label(p, L.t("TR_TITLE") + " · " + L.t("TB_" + k.to_upper()), Rect2(0, 8 * compact_scale if sm else 18, w, th), int(19 * compact_scale) if sm else 30, Color(0.45, 0.22, 0.06), true)
	var bh := 46.0 * compact_scale if sm else 60.0
	var n: int = PAGE[k]
	var gap := 10.0 * compact_scale if sm else 18.0
	var cw := (w - gap * (n + 1) - 16 * compact_scale) / n
	var top_: float = th + (12 * compact_scale if sm else 24)
	var ch: float = h - top_ - bh - (18 * compact_scale if sm else 34)
	for i in n:
		var c := Control.new()
		c.position = Vector2(8 * compact_scale + gap + i * (cw + gap), top_)
		c.size = Vector2(cw, ch)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(c)
		c.draw.connect(_pic.bind(c, i, Rect2(0, 0, cw, ch * 0.50)))
		_label(c, L.t("TR_%s_%d" % [k.to_upper(), i + 1]), Rect2(0, ch * 0.52, cw, ch * 0.48), int(14 * compact_scale) if sm else 18, Color(0.20, 0.12, 0.05), false)
	var b := UISkin.button(L.t("TR_OK"), "gold", Vector2(190 * compact_scale if sm else 240, bh))
	if sm: b.add_theme_font_size_override("font_size", int(19 * compact_scale))
	b.position = Vector2((w - b.custom_minimum_size.x) * 0.5, h - bh - (10 * compact_scale if sm else 18))
	b.pressed.connect(queue_free)
	p.add_child(b)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _gui_input(e: InputEvent) -> void:   # 아무 데나 누르면 닫힌다
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		queue_free()


func _label(to: Control, s: String, r: Rect2, fs: int, c: Color, head: bool) -> void:
	var l := Label.new()
	l.size = r.size
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if head else TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if head else VERTICAL_ALIGNMENT_TOP
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	to.add_child(l)
	l.position = r.position
	l.set_deferred("size", r.size)


const TINT := [Color("3f6f8f"), Color("6f8fa0"), Color("b0702c"), Color("5f8f4f"), Color("a0503c"), Color("8a6fa8"), Color("4f8f6a"), Color("33508f"), Color("a8863a"), Color("7a5a44")]
func _card(c: Control, at: Vector2, h: float, n: String, tint: Color, rot := 0.0, glow := false) -> void:
	var s := Vector2(h * 0.68, h)
	c.draw_set_transform(at, rot, Vector2.ONE)
	if glow: c.draw_rect(Rect2(-s * 0.5, s).grow(4), Color(1.0, 0.80, 0.25))
	c.draw_rect(Rect2(-s * 0.5 + Vector2(2, 3), s), Color(0, 0, 0, 0.25))
	c.draw_rect(Rect2(-s * 0.5, s), Color(0.98, 0.94, 0.84))
	c.draw_rect(Rect2(-s * 0.5, s).grow(-3), tint)
	c.draw_rect(Rect2(-s * 0.5, s), Color(0.55, 0.38, 0.14), false, 1.5)
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var fs := int(h * 0.42)
	var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, Vector2(-w * 0.5, fs * 0.36), n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.97, 0.88))
	c.draw_set_transform(Vector2.ZERO)


func _word(c: Control, s: String, at: Vector2, fs: int, col := Color(0.40, 0.22, 0.06)) -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, at + Vector2(-w * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _arrow(c: Control, a: Vector2, b: Vector2) -> void:
	var d := (b - a).normalized()
	c.draw_line(a, b, Color(0.62, 0.36, 0.08), 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([b + d * 9, b + d.orthogonal() * 6, b - d.orthogonal() * 6]), Color(0.62, 0.36, 0.08))


func _pic(c: Control, i: int, r: Rect2) -> void:
	var m := r.get_center()
	var h := minf(r.size.y * 0.66, r.size.x * 0.52)
	var x := h * 0.40
	match "%s%d" % [kind, i]:
		"duel0":
			_card(c, m - Vector2(x, 0), h, "5", TINT[4], -0.08)
			_card(c, m + Vector2(x, 0), h, "5", TINT[4], 0.08, true)
		"duel1":   # 센 순서 네 줄
			var rows := [["3", "8", "TB_K_LEGEND"], ["7", "7", "TR_PAIR"], ["1", "2", "TB_K_MATCH"], ["4", "3", "TR_END"]]
			var rh := r.size.y / 4.0
			for k in 4:
				var y := rh * (k + 0.5)
				_card(c, Vector2(r.size.x * 0.12, y), rh * 0.84, rows[k][0], TINT[int(rows[k][0]) - 1])
				_card(c, Vector2(r.size.x * 0.12 + rh * 0.70, y), rh * 0.84, rows[k][1], TINT[int(rows[k][1]) - 1])
				var name_: String = L.t(rows[k][2])
				var fs := int(12 * compact_scale) if UISkin.small() else 17
				var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
				# The two example cards and their shadow keep their existing positions.
				# Fit the translated rank in the remaining column, without touching the cards.
				var left := r.size.x * 0.12 + rh * 0.70 + rh * 0.84 * 0.68 * 0.5 + 2.0 + 4.0 * compact_scale
				var right := r.size.x - 4.0 * compact_scale
				while fs > 10 and f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > right - left:
					fs -= 1
				_word(c, name_, Vector2((left + right) * 0.5, y), fs)
		"duel2":
			for k in 5:
				var p := m + Vector2((k - 2) * h * 0.34, absf(k - 2) * 5.0)
				c.draw_circle(p + Vector2(1, 3), h * 0.17, Color(0, 0, 0, 0.3))
				c.draw_circle(p, h * 0.17, Color("b87a3e"))
				c.draw_arc(p, h * 0.12, 0, TAU, 24, Color("6e4218"), 1.5, true)
		"duel3":
			for k in 3:
				var p := m + Vector2((k - 1) * h * 0.62, h * 0.18)
				c.draw_rect(Rect2(p - Vector2(5, 0), Vector2(10, h * 0.36)), Color(0.78, 0.70, 0.52))
				var fl: float = h * [0.17, 0.12, 0.08][k]
				c.draw_circle(p - Vector2(0, fl), fl, [Color(1.0, 0.72, 0.20), Color(1.0, 0.82, 0.50), Color(0.45, 0.60, 0.95)][k])
				c.draw_circle(p - Vector2(0, fl * 0.8), fl * 0.5, Color(1, 0.97, 0.82))
		"pairs0":
			_card(c, m + Vector2(-x * 1.3, h * 0.10), h * 0.9, "", TINT[6])
			_card(c, m + Vector2(x * 1.3, -h * 0.10), h * 0.9, "", TINT[6], 0.05, true)
			_arrow(c, m + Vector2(-x * 0.42, 0), m + Vector2(x * 0.30, -h * 0.05))
		"pairs1":
			for k in 4: _card(c, m + Vector2((k - 1.5) * h * 0.44, 0), h * 0.62, "", TINT[4] if k < 2 else TINT[3])
			_word(c, L.t("TB_PTS", {"n": 3}), m + Vector2(0, h * 0.58), int(14 * compact_scale) if UISkin.small() else 20)
		"pairs2":
			_word(c, L.t("TB_STOP"), m - Vector2(h * 0.55, 0), int(15 * compact_scale) if UISkin.small() else 22)
			_word(c, L.t("TB_GO") + " ×2", m + Vector2(h * 0.55, 0), int(15 * compact_scale) if UISkin.small() else 22, Color(0.62, 0.12, 0.06))
			c.draw_line(m - Vector2(0, h * 0.4), m + Vector2(0, h * 0.4), Color(0.55, 0.38, 0.14, 0.6), 2)
		"pairs3":
			_card(c, m, h, "?", TINT[7], 0.0, true)
		"lineup0":
			c.draw_line(Vector2(r.size.x * 0.06, m.y + h * 0.48), Vector2(r.size.x * 0.90, m.y + h * 0.48), Color(0.62, 0.36, 0.08), 4)
			_arrow(c, Vector2(r.size.x * 0.80, m.y + h * 0.48), Vector2(r.size.x * 0.93, m.y + h * 0.48))
			for k in 3: _card(c, m + Vector2((k - 1) * h * 0.62, 0), h * (0.42 + 0.20 * k), str([1, 5, 9][k]), TINT[k * 3])
		"lineup1":
			_card(c, m + Vector2(-h * 0.60, h * 0.12), h * 0.70, "1", TINT[0])
			_card(c, m + Vector2(h * 0.60, h * 0.12), h * 0.70, "9", TINT[6])
			_card(c, m + Vector2(0, -h * 0.20), h * 0.70, "5", TINT[3], 0.0, true)
			_arrow(c, m + Vector2(0, h * 0.20), m + Vector2(0, h * 0.42))
		"lineup2":
			for k in 2:
				var p := m + Vector2((k * 2 - 1) * h * 0.50, 0)
				_card(c, p, h * 0.70, "", TINT[3] if k == 0 else TINT[4], 0.0 if k == 0 else 0.25)
				if k == 0: c.draw_polyline(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(-2, 9), p + Vector2(12, -10)]), Color(1, 1, 1), 5, true)
				else:
					c.draw_line(p - Vector2(9, 9), p + Vector2(9, 9), Color(1, 1, 1), 5, true)
					c.draw_line(p - Vector2(9, -9), p + Vector2(9, -9), Color(1, 1, 1), 5, true)
		"lineup3":
			for k in 3: _card(c, m + Vector2((k - 1) * h * 0.30, -h * 0.05), h * 0.62, "", Color(0.70, 0.62, 0.48, 0.35), (k - 1) * 0.14)
			_word(c, L.t("TB_WIN"), m + Vector2(0, h * 0.50), int(15 * compact_scale) if UISkin.small() else 22)
