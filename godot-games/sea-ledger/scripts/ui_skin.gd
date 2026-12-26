class_name UISkin
## 로블록스판 UI 원화(양피지·장정 테두리·금박/남색/종이 버튼)를 고도 9분할 스타일로 바꾼다.

static func tex(name: String) -> Texture2D:
	return load("res://assets/ui/%s" % name) as Texture2D

static func box(name: String, margin: int, content := 12, ink_margin := -1) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(name)
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	s.texture_margin_top = margin
	s.texture_margin_bottom = margin
	var c: int = content if ink_margin < 0 else ink_margin
	s.content_margin_left = c
	s.content_margin_right = c
	s.content_margin_top = content
	s.content_margin_bottom = content
	return s

static func icon(name: String) -> Texture2D:
	var p := "res://assets/ui/icons/%s.svg" % name
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func small() -> bool:
	return OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000


## 폰·탭용 납작한 판: 금박 장식이 글자를 덮던 문제 → 색·테두리·아래 그림자만으로 입체감(상용 모바일 UI 방식)
static func flat(bg: Color, edge: Color, down := false) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg
	f.border_color = edge
	f.set_border_width_all(2)
	f.border_width_bottom = 2 if down else 5
	f.set_corner_radius_all(9)
	f.anti_aliasing_size = 0.8
	f.content_margin_left = 10
	f.content_margin_right = 10
	f.content_margin_top = 7 if down else 4
	f.content_margin_bottom = 4
	return f


## 폰 전체 창 바탕: 두꺼운 가죽 테두리 대신 얇은 금테 양피지(내용 자리를 넓힘)
static func page() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0.93, 0.83, 0.64)
	f.border_color = Color(0.45, 0.28, 0.13)
	f.set_border_width_all(4)
	f.set_corner_radius_all(6)
	f.set_content_margin_all(10)
	return f


## 색 규칙: gold = 가장 중요한 행동, ink = 고른 탭·보조 행동, paper = 되돌리기·일반
static func flat_skin(b: Button, kind: String) -> void:
	var c: Array = {"gold": [Color(0.78, 0.47, 0.10), Color(0.42, 0.22, 0.05)], "ink": [Color(0.17, 0.27, 0.42), Color(0.86, 0.66, 0.28)]}.get(kind, [Color(0.96, 0.89, 0.74), Color(0.62, 0.45, 0.25)])
	b.add_theme_stylebox_override("normal", flat(c[0], c[1]))
	b.add_theme_stylebox_override("hover", flat((c[0] as Color).lightened(0.10), c[1]))
	b.add_theme_stylebox_override("pressed", flat((c[0] as Color).darkened(0.12), c[1], true))
	b.add_theme_stylebox_override("disabled", flat(Color(0.62, 0.58, 0.52), Color(0.46, 0.42, 0.37)))


## 누르면 살짝 들어갔다 튀어나옴(손맛)
static func juice(b: Button) -> void:
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.95, 0.95), 0.05))
	b.button_up.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func button(text: String, kind := "gold", size := Vector2(110, 58)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 19)
	# 사기=금박, 팔기=같은 금박 장식을 남색으로 물들임(장식 통일), 닫기=종이. 글자가 장식에 덮이지 않게 안쪽 여백을 넉넉히.
	var img: String = "ui_button_paper.png" if kind == "paper" else "ui_button_gold.png"
	var m := 24 if kind == "paper" else 30
	var tint := Color(0.55, 0.68, 1.0) if kind == "ink" else Color(1, 1, 1)
	var normal := box(img, m, 8, 30)
	normal.modulate_color = tint
	var hover := box(img, m, 8, 30)
	hover.modulate_color = tint * Color(1.12, 1.08, 1.0)
	var pressed := box(img, m, 8, 30)
	pressed.modulate_color = tint * Color(0.82, 0.78, 0.72)
	var disabled := box("ui_button_grey.png", 30, 8, 30)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", disabled)
	if small():
		flat_skin(b, kind)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 22 if small() else 26)
	b.add_theme_constant_override("h_separation", 8)
	juice(b)
	var fg := Color(0.20, 0.11, 0.04)
	if kind == "gold" or kind == "ink":
		fg = Color(1.0, 0.94, 0.78)
		b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.03))
		b.add_theme_constant_override("outline_size", 4)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.90, 0.88, 0.84))
	return b


## 이미 만든 버튼의 장식만 바꾼다(탭 선택 표시 등)
static func restyle(b: Button, kind: String) -> void:
	var t := button(b.text, kind, b.custom_minimum_size)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, t.get_theme_stylebox(k))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, t.get_theme_color(k))
	b.add_theme_constant_override("outline_size", t.get_theme_constant("outline_size"))
	t.free()
