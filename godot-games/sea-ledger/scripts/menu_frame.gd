extends Control
## 모든 메뉴가 함께 쓰는 틀(PC·태블릿). 메뉴가 바뀌어도 자리는 그대로:
## 위 = 나라 문장·이름·돈·날짜 / 왼쪽 = 큰 갈래 / 그 안의 작은 탭 / 고르는 목록 / 가운데 큰 장면 / 오른쪽 설명과 할 일.
## 단추·테두리 그림은 assets/ui/frame/ 에 GPT 원화가 들어오면 저절로 바뀐다.
signal cat(id: String)
signal sub(id: String)
const CATS := [["trade", "trade", "CAT_TRADE", "strip_trade.jpg"], ["story", "quest", "CAT_STORY", "choice_harbor.jpg"], ["quest", "find", "CAT_ADVENTURE", "title_ship.jpg"], ["life", "food", "CAT_LIFE", "choice_harbor.jpg"], ["ship", "ship", "CAT_SHIP", "choice_sea.jpg"], ["port", "port", "CAT_PORT", "choice_harbor.jpg"], ["book", "book", "CAT_BOOK", "ency_bg_book.jpg"]]
const GOLD := Color(1.0, 0.87, 0.60)
const EDGE := Color(0.65, 0.48, 0.24)
var bg: TextureRect
var top: Control
var crest: TextureRect
var place: Label
var rail: VBoxContainer
var subs: HBoxContainer
var book: PanelContainer         # 고르는 목록(양피지)
var mid: Control
var right: PanelContainer
var info: VBoxContainer          # 오른쪽 내용
var info_scroll: ScrollContainer
var info_col: VBoxContainer
var acts: VBoxContainer          # 오른쪽 아래 단추
var now_cat := ""
var nar := false                 # 전화기: 같은 배치를 작게(가운데 장면은 오른쪽 판 안으로)
var pager: HBoxContainer         # 쪽 넘기기: ◀ ● ○ ▶
signal turn(by: int)
var pop := false                 # 전화기: 고른 것의 설명 팝업이 떠 있나(오너 2026-12-27 23:01)
var product_pop := false          # only the trade-art modal uses a wider canvas
var shade: ColorRect
var x_btn: Button
signal popped_off
var cat_btn := {}

func _ready() -> void:
	nar = UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg = TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.72, 0.72, 0.70)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var vg := ColorRect.new()
	vg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = Shader.new()
	vm.shader.code = "shader_type canvas_item; void fragment(){ float d = distance(UV, vec2(0.60, 0.5)); COLOR = vec4(0.035, 0.018, 0.008, 0.08 + 0.36 * smoothstep(0.10, 0.68, d)); }"
	vg.material = vm
	add_child(vg)
	rail = VBoxContainer.new()
	rail.add_theme_constant_override("separation", 1 if nar else 2)
	var rb := UISkin.menu_surface("navy", "normal", 0, 0)
	rb.set_corner_radius_all(0)
	rb.shadow_size = 0
	var rp := PanelContainer.new()
	rp.name = "Rail"
	rp.add_theme_stylebox_override("panel", rb)
	add_child(rp)
	rp.add_child(rail)
	for c in CATS: _cat(c)
	top = PanelContainer.new()
	var top_skin := UISkin.menu_surface("navy", "normal", 6, 4)
	top_skin.set_corner_radius_all(0)
	top_skin.shadow_size = 0
	top.add_theme_stylebox_override("panel", top_skin)
	add_child(top)
	# The background underlays the left rail; modal shade still stays above both.
	move_child(top, 2)
	crest = TextureRect.new()
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var cm := ShaderMaterial.new()
	cm.shader = Shader.new()
	cm.shader.code = "shader_type canvas_item; void fragment(){ float d = distance(UV, vec2(0.5)); vec3 c = COLOR.rgb; c = mix(c, vec3(0.86, 0.68, 0.36), smoothstep(0.435, 0.45, d)); COLOR = vec4(c, smoothstep(0.5, 0.485, d)); }"
	crest.material = cm
	add_child(crest)
	place = Label.new()
	place.add_theme_font_size_override("font_size", 14)
	place.add_theme_color_override("font_color", UISkin.MENU_IVORY)
	add_child(place)
	subs = HBoxContainer.new()
	subs.add_theme_constant_override("separation", 6)
	add_child(subs)
	book = PanelContainer.new()
	var bs := UISkin.menu_surface("card", "normal", 7 if nar else 12, 7 if nar else 12)
	book.add_theme_stylebox_override("panel", bs)
	add_child(book)
	var bv := VBoxContainer.new()
	bv.name = "Page"
	bv.add_theme_constant_override("separation", 4)
	book.add_child(bv)
	pager = HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 10)
	bv.add_child(pager)
	mid = Control.new()
	mid.clip_contents = false
	add_child(mid)
	right = PanelContainer.new()
	var rs := bs.duplicate() as StyleBoxFlat
	rs.set_corner_radius_all(8)
	rs.set_content_margin_all(9 if nar else 16)
	right.add_theme_stylebox_override("panel", rs)
	shade = ColorRect.new()
	shade.color = Color(0.03, 0.018, 0.01, 0.74)
	shade.visible = false
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: show_pop(false))
	add_child(shade)
	right.visible = not nar
	add_child(right)
	x_btn = UISkin.button("", "paper", Vector2(56, 44))
	UISkin.menu_button_skin(x_btn, "paper", 7, 4)
	x_btn.icon = UISkin.icon("close")
	x_btn.expand_icon = true
	x_btn.visible = false
	x_btn.pressed.connect(func(): show_pop(false))
	add_child(x_btn)
	var rv := VBoxContainer.new()
	info_col = rv
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	var sc := ScrollContainer.new()
	info_scroll = sc
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sc)
	info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	sc.add_child(info)
	acts = VBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	rv.add_child(acts)
	resized.connect(place_all)
	place_all()

static func _plate(c: Color, e: Color, w: Array) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = c
	f.border_color = e
	f.border_width_left = w[0]
	f.border_width_top = w[1]
	f.border_width_right = w[2]
	f.border_width_bottom = w[3]
	return f

func place_all() -> void:
	if top == null: return
	var W := size.x
	var H := size.y
	if nar:
		var touch := UISkin.menu_touch_ratio()
		var r := UISkin.menu_rail_width()
		top.position = Vector2.ZERO
		var top_h := 48.0 * touch # fixed header; no horizontal scrollbar
		top.size = Vector2(W, top_h)
		crest.position = Vector2(6, 7) * touch
		crest.size = Vector2(30, 30) * touch
		place.visible = true
		place.position = Vector2(40, 10) * touch
		place.add_theme_font_size_override("font_size", ceili(13.0 * touch))
		var rp0: Control = rail.get_parent()
		var rail_top := top_h
		rp0.position = Vector2(0, rail_top)
		rp0.size = Vector2(r, H - rail_top)

		var lw0 := list_w(W)
		var sub_h := (52.0 if now_cat in ["trade", "ship", "port"] else 44.0) * touch
		subs.position = Vector2(r + 8, top_h)
		book.position = Vector2(r + 8, top_h + sub_h)
		book.size = Vector2(lw0, H - (top_h + 6 + sub_h))
		var pw := minf(520.0 * touch, W * 0.78)
		var ph := minf(330.0 * touch, H - 34.0 * touch)
		right.position = Vector2((W - pw) * 0.5, (H - ph) * 0.5)
		right.size = Vector2(pw, ph)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		x_btn.position = right.position + Vector2(pw - 44 * touch, -12 * touch)
		x_btn.size = Vector2(56, 44) * touch
		mid.visible = false
		mid.size = Vector2(120, 120)
		if product_pop: _place_product_popup(W, H)
		return
	var rw := 106.0
	top.position = Vector2.ZERO
	top.size = Vector2(W, 66)
	crest.position = Vector2(20, 10)
	crest.size = Vector2(46, 46)
	place.position = Vector2(76, 22)
	var rp: Control = rail.get_parent()
	rp.position = Vector2(0, 66)
	rp.size = Vector2(rw, H - 66)
	var x := rw + 18
	var lw := W - x - 12.0 if now_cat == "trade" else list_w(W)
	var iw := clampf((W - rw) * 0.30, 362.0, 450.0)
	subs.position = Vector2(x, 78)
	book.position = Vector2(x, 116)
	book.size = Vector2(lw, H - 116 - 16)
	right.position = Vector2(W - iw - 12, 82)
	right.size = Vector2(iw, H - 82 - 16)
	mid.position = Vector2(x + lw + 12, 82)
	mid.size = Vector2(maxf(40.0, right.position.x - mid.position.x - 12), H - 82 - 16)
	mid.visible = now_cat != "trade"
	right.visible = now_cat != "trade" or product_pop
	if product_pop: _place_product_popup(W, H)

func _place_product_popup(W: float, H: float) -> void:
	var touch := UISkin.menu_touch_ratio()
	var pw := minf(W - 20.0 * touch, maxf(1100.0 * touch, W * 0.88))
	var ph := H - 20.0 * touch
	right.position = Vector2((W - pw) * 0.5, (H - ph) * 0.5)
	right.size = Vector2(pw, ph)
	x_btn.size = Vector2(56, 44) * touch
	x_btn.position = right.position + Vector2(pw - 62.0 * touch, 6.0 * touch)

func set_product_popup(on: bool) -> void:
	if product_pop == on: return
	product_pop = on
	if on:
		# Only product detail is not a scrolling page. Preserve the original
		# shared ScrollContainer and its ordinary generic pager for other tabs.
		for c in info_scroll.get_children(true):
			if c.get_script() == load("res://scripts/flip.gd"):
				c.hide()
				c.goal = -1.0
				if is_instance_valid(c.tail): c.tail.custom_minimum_size.y = 0.0
		info_scroll.scroll_vertical = 0
		info.reparent(info_col, false)
		info_col.move_child(info, 0)
		info_scroll.hide()
		info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		info.reparent(info_scroll, false)
		info_scroll.show()
		info.size_flags_vertical = Control.SIZE_FILL
		for c in info_scroll.get_children(true):
			if c.get_script() == load("res://scripts/flip.gd"): c.seen = Vector2.ZERO
	place_all()


func show_pop(on: bool) -> void:
	if not nar and not product_pop and not pop: return
	if on == pop and shade.visible == on: return
	pop = on
	shade.visible = on
	right.visible = on if nar or now_cat == "trade" else true
	x_btn.visible = on
	if on:
		for c in [shade, right, x_btn]: move_child(c, -1)
	if on:
		right.pivot_offset = right.size * 0.5
		right.scale = Vector2.ONE * 0.90
		create_tween().tween_property(right, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else: popped_off.emit()

func toast(s: String) -> void:   # 팝업이 닫힌 뒤의 짧은 알림
	if s.strip_edges() == "": return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.menu_surface("plate", "normal", 12, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	p.add_child(l)
	add_child(p)
	p.reset_size()
	p.position = Vector2((size.x - p.size.x) * 0.5, 10.0 if pop else size.y - p.size.y - 46)
	var tw := p.create_tween()
	tw.tween_interval(1.0 + s.length() * 0.05)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func list_width() -> float: return (book.size.x if not nar and now_cat == "trade" else list_w(size.x)) - (22.0 if nar else 40.0)
static func list_w(W: float) -> float: return W - UISkin.menu_rail_width() - 16.0 if UISkin.small() else clampf((W - 106.0) * 0.385, 420.0, 640.0)

func _cat(c: Array) -> void:   # 둥근 황동 단추 + 이름
	var b := Button.new()
	b.custom_minimum_size = Vector2(60, 44) if nar else Vector2(104, 84)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var ic := UISkin.icon(c[1])
	b.draw.connect(func():
		var on: bool = now_cat == c[0]
		var hot: bool = on or b.is_hovered()
		var tile := Rect2(Vector2(3, 2), b.size - Vector2(6, 4))
		b.draw_rect(tile, UISkin.MENU_NAVY_LIGHT if hot else UISkin.MENU_NAVY)
		if hot:
			b.draw_rect(tile, UISkin.MENU_BRASS, false, 1.0)
		if on: b.draw_rect(Rect2(4, 5, 3, maxf(0.0, b.size.y - 10.0)), Color(0.92, 0.73, 0.39))
		var touch := UISkin.menu_touch_ratio() if nar else 1.0
		var r := 14.0 * touch if nar else 24.0
		var o := Vector2(b.size.x * 0.5, b.size.y * 0.5 - (8.0 * touch if nar else 11.0))
		if ic: b.draw_texture_rect(ic, Rect2(o - Vector2.ONE * r, Vector2.ONE * r * 2.0), false)
		var f: Font = L.title_font if L.title_font else b.get_theme_font("font")
		b.draw_string(f, Vector2(0, b.size.y * 0.5 + (15.0 * touch if nar else 31.0)), L.t(c[2]), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, ceili(11 * touch) if nar else 15, UISkin.MENU_IVORY))

	if c[0] == "story":
		b.draw.connect(func():
			if unread:
				var dot := Vector2(b.size.x - 10, 9)
				b.draw_circle(dot, 6, GOLD)
				b.draw_circle(dot, 4.5, Color(0.85, 0.18, 0.08)))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.pressed.connect(func(): cat.emit(c[0]))
	rail.add_child(b)
	cat_btn[c[0]] = b

var unread := false

func set_cat(id: String, tabs: Array, on: String) -> void:   # tabs = [[이름표, 글, 새 소식 수]…]
	var resize_sub := nar and ((now_cat in ["trade", "ship", "port"]) != (id in ["trade", "ship", "port"]))
	var resize_trade := not nar and ((now_cat == "trade") != (id == "trade"))
	now_cat = id
	if resize_sub or resize_trade: place_all()
	for b in cat_btn.values(): b.queue_redraw()
	for c in CATS:
		if c[0] == id: bg.texture = UISkin.tex(c[3])
	crest.texture = load("res://assets/ui/flags/%s.png" % GameState.nation_id) if ResourceLoader.exists("res://assets/ui/flags/%s.png" % GameState.nation_id) else null
	for c in subs.get_children():
		subs.remove_child(c)
		c.queue_free()
	for q in tabs:
		var b := Button.new()
		var touch := UISkin.menu_touch_ratio() if nar else 1.0
		if nar: b.custom_minimum_size = Vector2(44, 52 if id in ["trade", "ship", "port"] else 44) * touch
		var hot: bool = q[0] == on
		b.text = q[1] + ("  %d" % int(q[2]) if int(q[2]) > 0 else "")
		b.focus_mode = Control.FOCUS_NONE
		if L.title_font: b.add_theme_font_override("font", L.title_font)
		b.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 17)
		UISkin.menu_button_skin(b, "paper" if hot else "ink", 10 if nar else 16, 3 if nar else 6)
		b.pressed.connect(func(): sub.emit(q[0]))
		subs.add_child(b)

func clear_side() -> void:
	# Detach the full-height product layout before returning to a smaller
	# generic popup; its queued minimum size must not enlarge other panels.
	if product_pop:
		for c in info.get_children():
			info.remove_child(c)
			c.queue_free()
		set_product_popup(false)
	info.size_flags_vertical = Control.SIZE_FILL
	info.add_theme_constant_override("separation", 8)
	for c in info.get_children(): c.queue_free()
	for c in acts.get_children(): c.queue_free()
	for c in mid.get_children(): c.queue_free()

## 가운데 큰 장면: 인물·카드 원화는 액자에 꽉 채우고, 물건·아이콘은 조명 아래 띄운다
func stage(art: Texture2D) -> void:
	if art == null: return
	var p := art.resource_path
	var face: bool = p.contains("/portraits/") or p.contains("/cards/") or p.contains("/village/")
	var r := Rect2(Vector2.ZERO, mid.size)
	if face:
		var fr := PanelContainer.new()
		var f := UISkin.menu_surface("plate", "normal", 3, 3)
		f.set_corner_radius_all(8)
		f.set_content_margin_all(3)
		f.shadow_color = Color(0, 0, 0, 0.6)
		f.shadow_size = 4
		fr.add_theme_stylebox_override("panel", f)
		fr.position = r.position
		fr.size = r.size
		fr.clip_contents = true
		mid.add_child(fr)
		var t := _pic(art, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		fr.add_child(t)
	else:
		_glow(r)
		var t := _pic(art, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		var k := minf(r.size.x * 0.86, 300.0 if art.get_width() > 200 else 190.0)
		t.position = Vector2((r.size.x - k) * 0.5, r.size.y * 0.42 - k * 0.5)
		t.size = Vector2(k, k)
		mid.add_child(t)
	mid.modulate.a = 0.0
	create_tween().tween_property(mid, "modulate:a", 1.0, 0.22)

func _pic(art: Texture2D, how: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = art
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = how
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _glow(r: Rect2) -> void:   # 물건 뒤 은은한 불빛과 바닥 그림자
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.76, 0.42, 0.42))
	g.set_color(1, Color(1.0, 0.60, 0.26, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var a := _pic(gt, TextureRect.STRETCH_SCALE)
	var k := r.size.x * 1.25
	a.size = Vector2(k, k)
	a.position = Vector2(r.size.x * 0.5 - k * 0.5, r.size.y * 0.42 - k * 0.5)
	mid.add_child(a)


## 쪽 넘기기(오너 2026-12-27 22:33 "스크롤 내리기 귀찮아"): 누르거나, 옆으로 밀거나, 바퀴를 굴린다
func pages(at: int, all: int) -> void:
	for c in pager.get_children(): c.queue_free()
	pager.visible = all > 1
	if all <= 1: return
	pager.add_child(_arrow(-1, at > 0))
	var d := Control.new()
	d.custom_minimum_size = Vector2(minf(all, 9) * (14.0 if nar else 18.0) if all <= 9 else 70.0, 26 if nar else 34)
	d.draw.connect(func():
		var m := d.size * 0.5
		if all > 9:
			d.draw_string(d.get_theme_default_font(), Vector2(0, m.y + 6), "%d / %d" % [at + 1, all], HORIZONTAL_ALIGNMENT_CENTER, d.size.x, 14 if nar else 17, Color(0.38, 0.22, 0.08))
			return
		var g := 14.0 if nar else 18.0
		for i in all:
			var p := Vector2(m.x + (i - (all - 1) * 0.5) * g, m.y)
			d.draw_circle(p, 5.0 if i == at else 3.5, Color(0.72, 0.42, 0.10) if i == at else Color(0.62, 0.50, 0.34)))
	pager.add_child(d)
	pager.add_child(_arrow(1, at < all - 1))

func _arrow(by: int, on: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(74, 44) if nar else Vector2(96, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not on
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var f := _plate(Color(0.20, 0.12, 0.065) if on else Color(0.20, 0.12, 0.065, 0.18), Color(0.80, 0.60, 0.30) if on else Color(0.6, 0.5, 0.3, 0.2), [1, 1, 1, 1])
		f.set_corner_radius_all(14)
		b.add_theme_stylebox_override(st, f)
	b.draw.connect(func():
		var m := b.size * 0.5
		var k := 7.0 if nar else 9.0
		b.draw_colored_polygon(PackedVector2Array([m + Vector2(k * by, 0), m + Vector2(-k * 0.7 * by, -k), m + Vector2(-k * 0.7 * by, k)]), Color(1.0, 0.86, 0.56, 1.0 if on else 0.35)))
	b.pressed.connect(func(): turn.emit(by))
	return b
