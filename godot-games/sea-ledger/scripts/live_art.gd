extends Control
## 살아난 그림 한 장: 층으로 나눈 원화(assets/live/<id>) + 카드 틀. 손가락·마우스 쪽으로 기울이면 깊이가 보인다.
const DIR := "res://assets/live/%s/%s.webp"
var id := ""
var art: ColorRect
var frame: ColorRect
var t := 0.0
var tilt := Vector2.ZERO
var demo := false            # 촬영: 멈춘 그림 → 살아나는 순간 → 기울이기
var alive := 1.0

static func has(q: String) -> bool: return ResourceLoader.exists(DIR % [q, "bg"])

func setup(q: String, sz: Vector2) -> void:
	id = q
	size = sz
	pivot_offset = sz * 0.5
	mouse_filter = Control.MOUSE_FILTER_PASS
	art = ColorRect.new()
	art.size = sz * 0.972
	art.position = sz * 0.014
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/live_storm.gdshader")
	for k in ["bg", "ship", "land", "m1", "m2"]: m.set_shader_parameter(k, load(DIR % [q, k]))
	m.set_shader_parameter("full", GameState.Explore.art(q))   # 물보라는 원래 카드 그림에서
	art.material = m
	add_child(art)
	frame = ColorRect.new()
	frame.size = sz
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := ShaderMaterial.new()
	f.shader = load("res://shaders/card_face.gdshader")
	for p in [["window", 1.0], ["gold", 1.0], ["has_art", 0.0], ["plate", 0.085], ["tint", Color("4a7f9f")]]: f.set_shader_parameter(p[0], p[1])
	frame.material = f
	add_child(frame)
	var l := Label.new()
	l.text = GameState.card_name(q) + "  ★★★"
	l.add_theme_font_size_override("font_size", int(sz.y * 0.036))
	l.add_theme_color_override("font_color", Color(1.0, 0.93, 0.74))
	if L.title_font: l.add_theme_font_override("font", L.title_font)
	l.size = Vector2(sz.x, sz.y * 0.07)
	l.position = Vector2(0, sz.y * 0.915)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)

func _process(d: float) -> void:
	t += d
	var want := Vector2.ZERO
	if demo:
		alive = smoothstep(2.0, 4.0, t)
		if t > 9.0: want = Vector2(sin((t - 9.0) * 1.25), 0.6 * sin((t - 9.0) * 0.9))
	else: want = ((get_global_mouse_position() - global_position) / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	tilt = tilt.lerp(want, 1.0 - exp(-5.0 * d))

	scale = Vector2(1.0 - absf(tilt.x) * 0.02, 1.0 - absf(tilt.y) * 0.015)
	for p in [["now", t], ["tilt", tilt], ["alive", alive]]: (art.material as ShaderMaterial).set_shader_parameter(p[0], p[1])
