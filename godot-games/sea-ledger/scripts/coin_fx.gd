extends RefCounted
## 돈이 오르내리는 모습(오너 2026-12-28 01:15): 숫자가 굴러가고, 번 돈은 금빛으로 솟고 쓴 돈은 붉게 떨어진다
static func change(label: Label, from: int, to: int, say: Callable, on: Control, pic: Variant = "coin") -> void:
	if from == to or not label.is_inside_tree(): return
	var up := to > from
	var tw := label.create_tween()
	tw.tween_method(func(v: float): label.text = str(say.call(int(round(v)))), float(from), float(to), clampf(0.35 + absf(to - from) * 0.002, 0.4, 1.1)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var base: Color = label.get_theme_color("font_color")
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36) if up else Color(1.0, 0.45, 0.36))
	tw.tween_callback(func(): label.add_theme_color_override("font_color", base))
	var tr := label.get_tree()   # 줄이 자리를 잡은 뒤에 그 자리에서 솟는다
	await tr.process_frame
	await tr.process_frame
	if is_instance_valid(label) and is_instance_valid(on): fly(label, to - from, on, pic)

static func fly(label: Label, d: int, on: Control, pic: Variant) -> void:
	if not is_instance_valid(label) or not is_instance_valid(on) or not label.is_inside_tree(): return
	var up := d > 0
	var nar := UISkin.small()
	var at := label.get_global_rect().get_center()
	var host := Control.new()
	host.top_level = true
	host.z_index = 60
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(host)
	host.global_position = at
	var l := Label.new()
	l.text = ("+%d" if up else "%d") % d
	l.add_theme_font_size_override("font_size", 22 if nar else 34)
	l.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30) if up else Color(1.0, 0.42, 0.34))
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 8)
	if L.title_font: l.add_theme_font_override("font", L.title_font)
	host.add_child(l)
	l.reset_size()
	var room: float = label.get_viewport_rect().size.y
	var y0 := 20.0 if at.y < room * 0.5 else -56.0   # 위쪽 막대면 아래로, 아래쪽이면 위로
	l.position = Vector2(-l.size.x * 0.5, y0 + (30.0 if up else 0.0))
	var tw := host.create_tween().set_parallel()
	tw.tween_property(l, "position:y", y0 + (0.0 if up else 34.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.9)
	var tex: Texture2D = pic if pic is Texture2D else UISkin.icon(str(pic))
	for i in clampi(3 + absi(d) / 40, 3, 10):   # 동전이 모여들거나 흩어진다
		var c := TextureRect.new()
		c.texture = tex
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.size = Vector2.ONE * (16.0 if nar else 24.0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(c)
		var far := Vector2.from_angle(randf_range(0.15, PI - 0.15) * (1.0 if at.y < room * 0.5 else -1.0)) * randf_range(60, 130)
		var a := far if up else Vector2.ZERO
		var b := Vector2.ZERO if up else far + Vector2(0, 30)
		c.position = a - c.size * 0.5
		tw.tween_property(c, "position", b - c.size * 0.5, 0.45 + 0.05 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if up else Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 0.0, 0.15).set_delay(0.42 + 0.05 * i)
	tw.chain().tween_callback(host.queue_free)
	Sfx.play("coins" if up else "drop", 0.0)
