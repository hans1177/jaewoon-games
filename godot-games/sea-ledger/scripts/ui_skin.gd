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
	var fg := Color(0.20, 0.11, 0.04)
	if kind == "gold" or kind == "ink":
		fg = Color(1.0, 0.94, 0.78)
		b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.03))
		b.add_theme_constant_override("outline_size", 4)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.78, 0.76, 0.72))
	return b


## 이미 만든 버튼의 장식만 바꾼다(탭 선택 표시 등)
static func restyle(b: Button, kind: String) -> void:
	var t := button(b.text, kind, b.custom_minimum_size)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, t.get_theme_stylebox(k))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color"]:
		b.add_theme_color_override(k, t.get_theme_color(k))
	b.add_theme_constant_override("outline_size", t.get_theme_constant("outline_size"))
	t.free()
