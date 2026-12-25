extends Control
## 시작 화면 (오너 2026-12-25 "겜시작화면도 새롭게...고급스럽거나 중세풍").
## 로블록스판 기존 원화 event_title_ship(노을 바다의 갤리온)을 그대로 쓰고, 금박 명조 제목 + 장정 버튼으로 꾸민다.
## 버튼은 화면 왼쪽 가운데. 하단 고정 버튼 없음(오너 규칙).

signal started

var bg: TextureRect
var title: Label
var sub: Label
var tag: Label
var btn_new: Button
var btn_cont: Button
var btn_set: Button
var settings: PanelContainer
var col: VBoxContainer
var t0 := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.texture = load("res://assets/ui/title_ship.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# 왼쪽을 어둡게(글자 가독성), 아래 가장자리 살짝 어둡게
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
void fragment(){
	float l = smoothstep(0.62, 0.0, UV.x) * 0.78;
	float v = smoothstep(0.55, 1.0, distance(UV, vec2(0.5)) * 1.25) * 0.55;
	COLOR = vec4(0.03, 0.02, 0.015, clamp(l + v, 0.0, 0.9));
}"""
	shade.material = sm
	add_child(shade)

	col = VBoxContainer.new()
	col.anchor_left = 0.0
	col.anchor_right = 0.0
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = 64
	col.offset_right = 520
	col.offset_top = -230
	col.offset_bottom = 230
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	tag = _label(16, Color(0.93, 0.78, 0.45), 2)
	col.add_child(tag)
	title = _label(76, Color(1.0, 0.86, 0.5), 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)
	var rule := _Ornament.new()
	rule.custom_minimum_size = Vector2(380, 18)
	col.add_child(rule)
	sub = _label(19, Color(0.95, 0.9, 0.8), 4)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	col.add_child(gap)
	btn_new = UISkin.button("", "gold", Vector2(300, 64))
	btn_cont = UISkin.button("", "ink", Vector2(300, 64))
	btn_set = UISkin.button("", "paper", Vector2(300, 58))
	for b in [btn_new, btn_cont, btn_set]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_size_override("font_size", 22)
		col.add_child(b)
	btn_new.pressed.connect(_on_new)
	btn_cont.pressed.connect(_on_continue)
	btn_set.pressed.connect(func(): settings.visible = not settings.visible)
	_build_settings()
	L.changed.connect(_relabel)
	_relabel()
	_fit()
	get_viewport().size_changed.connect(_fit)


# 폰(논리 높이가 낮은 화면): 한 화면에 제목·버튼 3개가 다 들어오게 줄인다.
func _fit() -> void:
	# 논리 화면은 늘 1280×720(늘이기 모드)이고 폰은 UI 배율 1.7 이라, 실제 창 높이로 판단한다.
	var small := OS.has_feature("mobile") or DisplayServer.window_get_size().y < 500
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_top = 10 if small else 40
	col.offset_bottom = -10 if small else -40
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.offset_left = 28 if small else 64
	col.add_theme_constant_override("separation", 4 if small else 10)
	title.add_theme_font_size_override("font_size", 54 if small else 76)
	tag.visible = not small
	sub.add_theme_font_size_override("font_size", 17 if small else 19)
	for b in [btn_new, btn_cont, btn_set]:
		b.custom_minimum_size = Vector2(270, 56) if small else Vector2(300, 64)
		b.add_theme_font_size_override("font_size", 20 if small else 22)


func _label(size: int, c: Color, outline: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	l.add_theme_constant_override("outline_size", outline)
	return l


func _relabel() -> void:
	tag.text = "SEA LEDGER · 1517"
	title.text = L.t("GAME_TITLE")
	if L.title_font:
		title.add_theme_font_override("font", L.title_font)
	sub.text = L.t("TITLE_TAGLINE")
	btn_new.text = L.t("TITLE_NEW")
	btn_cont.text = L.t("TITLE_CONTINUE")
	btn_set.text = L.t("TITLE_SETTINGS")
	btn_cont.disabled = not FileAccess.file_exists(GameState.SAVE_PATH)
	_refresh_settings()


func _process(d: float) -> void:
	# 아주 느린 밀어 넣기(켄 번스) — 정지 화면이 살아 보이게
	t0 += d
	var s := 1.0 + 0.04 * (0.5 - 0.5 * cos(t0 * 0.08))
	bg.pivot_offset = bg.size * Vector2(0.7, 0.5)
	bg.scale = Vector2(s, s)


func _on_new() -> void:
	GameState.new_game("portugal")
	GameState.save_game()
	_close()


func _on_continue() -> void:
	GameState.load_game()
	_close()


func _close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		visible = false
		modulate.a = 1.0
		started.emit())


# ---------- 설정: 언어 4개 · 그래픽 품질 ----------
var lang_btns: Dictionary = {}
var q_btns: Dictionary = {}
var set_title: Label
var lang_lbl: Label
var q_lbl: Label


func _build_settings() -> void:
	settings = PanelContainer.new()
	settings.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 34))
	settings.anchor_left = 0.5
	settings.anchor_right = 0.5
	settings.anchor_top = 0.5
	settings.anchor_bottom = 0.5
	settings.offset_left = -60
	settings.offset_right = 470
	settings.offset_top = -170
	settings.offset_bottom = 170
	settings.visible = false
	add_child(settings)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	settings.add_child(v)
	set_title = _label(26, Color(0.3, 0.15, 0.05), 0)
	v.add_child(set_title)
	lang_lbl = _label(18, Color(0.25, 0.14, 0.06), 0)
	v.add_child(lang_lbl)
	var g := GridContainer.new()
	g.columns = 2
	v.add_child(g)
	var names := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文"}
	for code in ["ko", "en", "ja", "zh_CN"]:
		var b := UISkin.button(names[code], "paper", Vector2(200, 52))
		b.pressed.connect(func(): L.set_lang(code))
		g.add_child(b)
		lang_btns[code] = b
	q_lbl = _label(18, Color(0.25, 0.14, 0.06), 0)
	v.add_child(q_lbl)
	var h := HBoxContainer.new()
	v.add_child(h)
	for q in ["high", "low"]:
		var b := UISkin.button("", "paper", Vector2(200, 52))
		b.pressed.connect(func():
			L._save_settings({"quality": q})
			_refresh_settings())
		h.add_child(b)
		q_btns[q] = b


func _refresh_settings() -> void:
	if set_title == null:
		return
	set_title.text = L.t("TITLE_SETTINGS")
	lang_lbl.text = L.t("SET_LANGUAGE")
	q_lbl.text = L.t("SET_QUALITY")
	q_btns["high"].text = L.t("SET_Q_HIGH")
	q_btns["low"].text = L.t("SET_Q_LOW")
	var cur_q: String = L._load_settings().get("quality", "high")
	for code in lang_btns:
		(lang_btns[code] as Button).modulate = Color(1, 1, 1) if code == L.lang else Color(0.75, 0.72, 0.68)
	for q in q_btns:
		(q_btns[q] as Button).modulate = Color(1, 1, 1) if q == cur_q else Color(0.75, 0.72, 0.68)


class _Ornament extends Control:
	# 금박 장식 줄: 가운데 마름모 + 양쪽 가는 선
	func _draw() -> void:
		var y := size.y * 0.5
		var gold := Color(0.92, 0.74, 0.38)
		draw_line(Vector2(0, y), Vector2(size.x * 0.44, y), gold, 1.5, true)
		draw_line(Vector2(size.x * 0.56, y), Vector2(size.x, y), gold, 1.5, true)
		var c := Vector2(size.x * 0.5, y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(9, 0), c + Vector2(0, 7), c + Vector2(-9, 0)]), gold)
		draw_circle(c + Vector2(-size.x * 0.06 - 4, 0), 2.5, gold)
		draw_circle(c + Vector2(size.x * 0.06 + 4, 0), 2.5, gold)
