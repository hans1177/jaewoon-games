extends Control
## 그림 설정 창: 네 가지 가운데 고르면 바로 바뀐다. 시작 화면·항구 메뉴에서 연다
const Q = preload("res://scripts/quiet.gd")
var row: HBoxContainer
var style_row: HBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	var sh := ColorRect.new()
	sh.color = Color(0.03, 0.02, 0.01, 0.78)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: queue_free())
	add_child(sh)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8 if nar else 14)
	p.add_child(v)
	var hd := HBoxContainer.new()
	v.add_child(hd)
	var h := _lab(L.t("GF_HEAD"), 19 if nar else 28)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if L.title_font: h.add_theme_font_override("font", L.title_font)
	hd.add_child(h)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(84, 44) if nar else Vector2(110, 50))
	x.pressed.connect(queue_free)
	hd.add_child(x)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if nar else 14)
	v.add_child(row)
	_fill()
	style_row = HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 8 if nar else 14)
	v.add_child(style_row)
	_fill_style()
	v.add_child(_lab(L.t("GF_AUTO"), 12 if nar else 16))
	await get_tree().process_frame
	p.reset_size()
	p.position = (size - p.size) * 0.5

func _lab(s: String, n: int) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", n)
	l.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	return l

func _fill() -> void:
	for c in row.get_children(): c.queue_free()
	var nar := UISkin.small()
	var best := "balance" if nar else "sharp"
	var i := 0
	for k in ["minimum", "smooth", "balance", "sharp"]:
		i += 1
		var on: bool = Q.gfx() == k
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(154, 128) if nar else Vector2(214, 190)
		for st in ["normal", "hover", "pressed", "focus"]:
			var f := StyleBoxFlat.new()
			f.bg_color = Color(1.0, 0.92, 0.70) if on else Color(1.0, 0.97, 0.88)
			f.border_color = Color(0.80, 0.48, 0.12) if on else Color(0.70, 0.56, 0.34)
			f.set_border_width_all(4 if on else 1)
			f.set_corner_radius_all(10)
			b.add_theme_stylebox_override(st, f)
		var lv := i
		b.draw.connect(func():
			var tf: Font = L.title_font if L.title_font else ThemeDB.fallback_font
			var w := b.size.x
			b.draw_string(tf, Vector2(0, 28 if nar else 42), L.t("GF_" + k.to_upper()), HORIZONTAL_ALIGNMENT_CENTER, w, 18 if nar else 26, Color(0.28, 0.15, 0.04))
			for r in 2:   # 부드러움과 선명함을 칸으로 견준다
				var y := (52.0 if nar else 76.0) + r * (22.0 if nar else 34.0)
				b.draw_string(ThemeDB.fallback_font, Vector2(12, y + 4), L.t(["GF_FLOW", "GF_CLEAR"][r]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if nar else 17, Color(0.36, 0.25, 0.14))
				for q in 4: b.draw_rect(Rect2(w - (4 - q) * (16.0 if nar else 25.0) - 6, y - 7, 13.0 if nar else 21.0, 11.0 if nar else 16.0), ([Color(0.30, 0.56, 0.28), Color(0.24, 0.44, 0.70)][r] if q < (5 - lv if r == 0 else lv) else Color(0.70, 0.62, 0.48, 0.5)))
			var pixels := int(Q.GFX[k][0]) if nar else int([480, 720, 900, 1080][lv - 1])
			var caption: String = "%dp" % pixels + (" · 30 FPS" if k == "minimum" else (" · " + L.t("GF_BEST") if k == best else ""))
			b.draw_string(tf, Vector2(0, b.size.y - (12 if nar else 18)), caption, HORIZONTAL_ALIGNMENT_CENTER, w, 14 if nar else 20, Color(0.72, 0.34, 0.06)))
		b.pressed.connect(func():
			Q.set_gfx(k)
			Sfx.play("confirm", -2.0)
			_fill())
		row.add_child(b)

# Reuse the existing graphics panel; keep choice independent of quality.
func _fill_style() -> void:
	for c in style_row.get_children():
		style_row.remove_child(c)
		c.queue_free()
	var nar := UISkin.small()
	var label := _lab(L.t("GF_ART_STYLE"), 15 if nar else 20)
	style_row.add_child(label)
	for k in ["cartoon", "realistic"]:
		var active: bool = Q.art_style() == k
		var b := UISkin.button(L.t("GF_ART_" + k.to_upper()), "gold" if active else "paper", Vector2(128, 38) if nar else Vector2(160, 44))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Q.set_art_style(k)
			Sfx.play("confirm", -2.0)
			_fill_style())
		style_row.add_child(b)
