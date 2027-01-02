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

## _draw 안에서 불러 그리는 그림은 이것으로: 붙들지 않으면 바로 지워져 흰 네모로 나온다
static var _kept := {}
static func keep(path: String) -> Texture2D:
	if not _kept.has(path): _kept[path] = load(path)
	return _kept[path]

static func icon(name: String) -> Texture2D:
	var rich := "res://assets/ui/icons3d/%s.png" % name   # 재질 아이콘(tools/icon_kit.py) 먼저, 없으면 선 그림
	if ResourceLoader.exists(rich):
		return keep(rich) as Texture2D
	var p := "res://assets/ui/icons/%s.svg" % name
	return keep(p) as Texture2D if ResourceLoader.exists(p) else null


static func window_pixels() -> Vector2:
	var pixels := Vector2(DisplayServer.window_get_size())
	# Headless layout tests have no physical window; use the actual root window size.
	if pixels.x <= 0 or pixels.y <= 0:
		var tree := Engine.get_main_loop() as SceneTree
		if tree and tree.root: pixels = Vector2(tree.root.size)
	return pixels

static func small() -> bool:
	return OS.has_feature("mobile") or window_pixels().x < 1000

static func menu_touch_ratio() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var physical := window_pixels()
	if tree == null or tree.root == null or physical.x <= 0 or physical.y <= 0: return 1.0
	var logical := tree.root.get_visible_rect().size
	return maxf(1.0, maxf(logical.x / physical.x, logical.y / physical.y))

static func menu_rail_width() -> float:
	return maxf(62.0, 44.0 * menu_touch_ratio())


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

## Clean semi-cartoon menu material. Keep the legacy art kit available for
## world/scene consumers; menu surfaces use simple, readable native styleboxes.
const MENU_NAVY := Color(0.10, 0.18, 0.28)
const MENU_NAVY_LIGHT := Color(0.16, 0.27, 0.39)
const MENU_PARCHMENT := Color(0.96, 0.90, 0.79)
const MENU_INK := Color(0.22, 0.15, 0.09)
const MENU_IVORY := Color(1.0, 0.95, 0.84)
const MENU_BRASS := Color(0.71, 0.51, 0.25)

static func menu_surface(kind: String, state := "normal", cx := 10, cy := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var dark := kind in ["ink", "plate", "navy"]
	var panel := kind in ["plate", "card", "navy"]
	var base := MENU_NAVY if dark else (Color(0.85, 0.67, 0.36) if kind == "gold" else MENU_PARCHMENT)
	if kind == "grey" or state == "disabled":
		base = Color(0.76, 0.72, 0.63)
	elif state == "hover":
		base = base.lightened(0.10)
	elif state == "pressed":
		base = MENU_NAVY_LIGHT if dark else base.darkened(0.10)
	s.bg_color = base if state != "focus" else Color(0, 0, 0, 0)
	s.border_color = MENU_BRASS if dark or kind == "gold" else Color(0.74, 0.63, 0.44)
	if state == "disabled": s.border_color = Color(0.58, 0.54, 0.46)
	if state == "pressed" or state == "focus": s.border_color = Color(0.91, 0.72, 0.37)
	s.set_border_width_all(2 if state in ["pressed", "focus"] else 1)
	s.border_width_bottom = 3 if not panel and state == "normal" else s.border_width_bottom
	s.set_corner_radius_all(9 if panel else 6)
	s.set_content_margin(SIDE_LEFT, cx)
	s.set_content_margin(SIDE_RIGHT, cx)
	s.set_content_margin(SIDE_TOP, cy)
	s.set_content_margin(SIDE_BOTTOM, cy)
	if panel:
		s.shadow_color = Color(0.03, 0.05, 0.08, 0.22)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
	return s

static func menu_button_skin(b: Button, kind := "paper", cx := 10, cy := 5) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, menu_surface(kind, state, cx, cy))
	var fg := MENU_IVORY if kind in ["ink", "navy"] else MENU_INK
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.34, 0.30, 0.23))
	b.add_theme_constant_override("outline_size", 0)

## 상태/행동 공용 윗줄: 같은 금속 테두리·그림 크기·수직 정렬을 사용한다.
const HEADER_HEIGHT := 52.0
static func header_icon_size(nar: bool) -> float: return 26.0 if nar else 30.0

static func header_box(nar: bool, warn := false, state := "normal") -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var bg := Color(0.42, 0.11, 0.08) if warn else Color(0.12, 0.20, 0.31)
	s.bg_color = bg.lightened(0.09) if state == "hover" else (bg.darkened(0.18) if state == "pressed" else bg)
	s.border_color = Color(0.83, 0.64, 0.31)
	s.set_border_width_all(1)
	s.border_width_bottom = 3
	s.set_corner_radius_all(7)
	s.content_margin_left = 7 if nar else 10
	s.content_margin_right = s.content_margin_left
	s.content_margin_top = 4
	s.content_margin_bottom = 6
	return s

static func header_button(b: Button, nar: bool, warn := false) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, header_box(nar, warn, state))
	b.add_theme_font_size_override("font_size", 14 if nar else 17)
	b.add_theme_constant_override("icon_max_width", int(header_icon_size(nar)))
	b.add_theme_constant_override("h_separation", 5)
	b.add_theme_constant_override("outline_size", 0)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color(1.0, 0.95, 0.84))
	b.add_theme_color_override("font_disabled_color", Color(0.64, 0.66, 0.70))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = true
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size.y = HEADER_HEIGHT

static func header_counter(k: String, value: String, nar: bool, warn := false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", header_box(nar, warn))
	pc.custom_minimum_size = Vector2(76 if nar else 94, HEADER_HEIGHT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.name = "Row"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	pc.add_child(h)
	var ic := TextureRect.new()
	ic.name = "Icon"
	ic.texture = icon(k)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2.ONE * header_icon_size(nar)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := Label.new()
	v.name = "V"
	v.text = value
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_theme_font_size_override("font_size", 14 if nar else 17)
	v.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	return pc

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


## 숫자는 글 대신 그림 + 값으로(오너 2026-12-27 22:49). l = [[그림 이름, 값, 모자란가]…]
static func facts(l: Array, dark := false) -> HFlowContainer:
	var nar := small()
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5 if nar else 8)
	f.add_theme_constant_override("v_separation", 4 if nar else 6)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for q in l:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		var bad: bool = q.size() > 2 and bool(q[2])
		sb.bg_color = Color(0.55, 0.15, 0.08, 0.9) if bad else (Color(0.10, 0.06, 0.03, 0.82) if dark else Color(0.27, 0.17, 0.09, 0.92))
		sb.border_color = Color(0.80, 0.60, 0.28)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(13)
		sb.content_margin_left = 5
		sb.content_margin_right = 9
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		pc.add_theme_stylebox_override("panel", sb)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(h)
		var pics: Array = q[0] if q[0] is Array else [q[0]]
		for p in pics:
			var ic := TextureRect.new()
			ic.texture = p if p is Texture2D else icon(str(p))
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2.ONE * (19.0 if nar else 26.0)
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(ic)
		if str(q[1]) != "":
			var t := Label.new()
			t.text = str(q[1])
			t.add_theme_font_size_override("font_size", 13 if nar else 17)
			t.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(t)
		f.add_child(pc)
	return f
