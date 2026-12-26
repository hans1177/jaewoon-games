extends RefCounted
## 조업·사냥 뒤 결과판(작동용, 꾸밈은 GPT 담당): 한 줄씩 나타나고, 얻은 물건 수가 차오른다.
static func show_on(host: Control, title: String, lines: Array, out: Dictionary, done: Callable) -> void:
	var nar := UISkin.small()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	host.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4 if nar else 8)
	v.custom_minimum_size.x = 300 if nar else 430
	p.add_child(v)
	var add := func(s: String, size_px: int, c: Color, head := false) -> Label:
		var l := Label.new()
		l.text = s
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", size_px)
		l.add_theme_color_override("font_color", c)
		if head and L.title_font: l.add_theme_font_override("font", L.title_font)
		v.add_child(l)
		return l
	add.call(title, 20 if nar else 32, Color(0.45, 0.22, 0.06), true)
	if not lines.is_empty():
		add.call(" · ".join(lines), 14 if nar else 18, Color(0.35, 0.24, 0.13))
	var tw := host.create_tween()
	p.scale = Vector2(0.85, 0.85)
	tw.tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for g in out.goods:
		if int(out.goods[g]) <= 0:
			continue
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		var im := TextureRect.new()
		im.texture = GoodIcon.texture3d(str(g), GameState.port_id, false)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(44, 44) if nar else Vector2(72, 72)
		row.add_child(im)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 17 if nar else 24)
		l.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
		row.add_child(l)
		var nm := GameState.good_name(str(g))
		l.text = nm + "  0"
		for i in int(out.goods[g]):
			tw.tween_callback(func():
				l.text = "%s  +%d" % [nm, i + 1]
				Sfx.play("flop", -4.0, 0.9 + 0.06 * i))
			tw.tween_interval(0.09)
	if int(out.get("food", 0)) > 0:
		add.call(L.t("HV_FOOD", {"n": int(out.food)}), 15 if nar else 19, Color(0.20, 0.36, 0.18))
	if int(out.lost) > 0:
		add.call(L.t("LF_LOST", {"n": int(out.lost)}), 14 if nar else 17, Color(0.62, 0.20, 0.12))
	tw.tween_callback(func(): Sfx.play("win" if int(out.n) > 0 else "lose"))
	var b := UISkin.button(L.t("EX_DONE"), "gold", Vector2(200, 44 if nar else 58))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(done)
	v.add_child(b)
