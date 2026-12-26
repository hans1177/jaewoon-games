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
	var rich := "res://assets/ui/icons3d/%s.png" % name   # 재질 아이콘(tools/icon_kit.py) 먼저, 없으면 선 그림
	if ResourceLoader.exists(rich):
		return load(rich) as Texture2D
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


## 새 버튼 한 벌(tools/ui_kit.py 가 그림): 장식은 테두리에만, 글자 자리는 비움. 작은 버튼·폰은 얇은 테두리판.
static func kit(name: String, thin: bool, cx := 16, cy := 6) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex("kit/%s%s.png" % [name, "_s" if thin else ""])
	s.set_texture_margin_all(12 if thin else 24)
	s.content_margin_left = cx
	s.content_margin_right = cx
	s.content_margin_top = cy
	s.content_margin_bottom = cy + 4   # 아래 옆면 두께만큼 글자를 올림
	return s


## 얇은 테두리판으로 바꾸기(탭처럼 여러 개가 나란히 놓일 때)
static func flat_skin(b: Button, kind: String) -> void:
	for e in [["normal", kind], ["hover", kind], ["pressed", kind + "_down"], ["disabled", "grey"]]:
		var s := kit(e[1], true, 10, 4)
		if e[0] == "hover":
			s.modulate_color = Color(1.12, 1.10, 1.06)
		b.add_theme_stylebox_override(e[0], s)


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
	# 색 규칙: gold = 가장 중요한 행동, ink = 고른 탭·보조 행동, paper = 되돌리기·일반
	var thin := small() or size.y < 52.0
	var cx := 8 if size.x < 80.0 else (12 if thin else 18)
	b.add_theme_stylebox_override("normal", kit(kind, thin, cx))
	var hover := kit(kind, thin, cx)
	hover.modulate_color = Color(1.12, 1.10, 1.06)
	b.add_theme_stylebox_override("hover", hover)
	var pressed := kit(kind + "_down", thin, cx)
	pressed.content_margin_top += 3
	pressed.content_margin_bottom -= 3
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", kit("grey", thin, cx))
	if L.title_font:
		b.add_theme_font_override("font", L.title_font)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 28 if small() else 36)
	b.add_theme_constant_override("h_separation", 8)
	juice(b)
	var fg := Color(0.20, 0.11, 0.04)
	if kind == "gold" or kind == "ink":
		fg = Color(1.0, 0.94, 0.78)
		b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.03))
		b.add_theme_constant_override("outline_size", 5)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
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


## 짙은 가죽 정보판 / 밝은 종이 카드
static func plate(thin := false) -> StyleBoxTexture:
	return kit("plate", thin, 14, 8)

static func card(thin := false) -> StyleBoxTexture:
	return kit("card", thin, 12, 8)

## 아이콘 + 글자 한 쌍
static func pair(icon_name: String, size: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var ic := TextureRect.new()
	ic.texture = icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(size + 9, size + 9)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	h.add_child(ic)
	var l := Label.new()
	l.name = "V"
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	h.add_child(l)
	return h
