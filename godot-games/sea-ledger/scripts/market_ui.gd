extends Control
## 교역소 창(S2). 터치 우선: 줄 높이 64px, 버튼 최소 64px. 닫기는 오른쪽 위(하단 고정 버튼 없음).
## 가격·재고 규칙은 TradeMath(로블록스판과 동일), 상태·저장은 GameState.

signal closed

var port_id := ""
var list: VBoxContainer
var header: Label
var msg: Label
var title: Label

const INK := Color(0.16, 0.10, 0.05)
const PAPER := Color(0.93, 0.86, 0.72)
const BRASS := Color(0.78, 0.60, 0.30)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.12
	panel.anchor_right = 0.88
	panel.anchor_top = 0.08
	panel.anchor_bottom = 0.92
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color(0.42, 0.28, 0.14)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	title = _label("", 28, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := _button("닫기 ✕", Color(0.36, 0.24, 0.14), Color(1, 0.95, 0.85))
	close.pressed.connect(func(): closed.emit())
	top.add_child(close)
	header = _label("", 18, INK)
	col.add_child(header)
	var rule := ColorRect.new()
	rule.color = BRASS
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	msg = _label("", 18, Color(0.55, 0.12, 0.08))
	col.add_child(msg)

func open(pid: String) -> void:
	port_id = pid
	msg.text = ""
	refresh()

func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _button(t: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(84, 56)
	b.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = bg.lightened(0.12) if state == "hover" else (bg.darkened(0.2) if state == "pressed" else (bg.lerp(Color(0.6, 0.6, 0.6), 0.6) if state == "disabled" else bg))
		s.set_corner_radius_all(8)
		s.content_margin_left = 10
		s.content_margin_right = 10
		b.add_theme_stylebox_override(state, s)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	return b

func _goods_for_port() -> Array:
	var GS = GameState
	var port: Dictionary = GS.data.get("Ports", {}).get(port_id, {})
	var out: Array = []
	var seen := {}
	for tag in [["produces", "특산"], ["demands", "수요"]]:
		for gid in port.get(tag[0], []):
			if GS.data.get("Goods", {}).has(gid) and not seen.has(gid):
				seen[gid] = true
				out.append([gid, tag[1]])
	for gid in GS.cargo.keys():
		if not seen.has(gid):
			seen[gid] = true
			out.append([gid, "보유"])
	return out

func refresh() -> void:
	var GS = GameState
	title.text = "%s 교역소" % GS.port_name(port_id)
	header.text = "자금 %s 두카트 · 화물 %d/%d · %d일째" % [_commas(GS.coins), GS.cargo_used(), GS.cargo_cap(), GS.day + 1]
	for c in list.get_children():
		c.queue_free()
	# 좁은 화면(폰): 분류 칸·×5·전부 버튼을 숨기고 이름과 가격을 두 줄로 보여 준다.
	var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000 or get_viewport_rect().size.x < 1000.0
	for row in _goods_for_port():
		var gid: String = row[0]
		var line := HBoxContainer.new()
		line.custom_minimum_size = Vector2(0, 64)
		line.add_theme_constant_override("separation", 8)
		var tag := _label(row[1], 15, Color(0.45, 0.30, 0.12) if row[1] == "특산" else (Color(0.20, 0.35, 0.50) if row[1] == "수요" else INK))
		tag.custom_minimum_size = Vector2(46, 0)
		if not narrow:
			line.add_child(tag)
		var name := _label(GS.good_name(gid), 20, INK)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		line.add_child(name)
		var have := int(GS.cargo.get(gid, 0))
		var basis := float(GS.basis.get(gid, 0.0))
		var sp: int = GS.sell_price(port_id, gid)
		var profit := ""
		if have > 0 and basis > 0.0:
			var d := sp - int(round(basis))
			profit = ("  +%d" % d) if d >= 0 else ("  %d" % d)
		var price_text := "살 때 %d · 팔 때 %d%s" % [GS.buy_price(port_id, gid), sp, profit]
		if narrow:
			name.text = "%s  (보유 %d)\n%s" % [GS.good_name(gid), have, price_text]
			name.add_theme_font_size_override("font_size", 16)
		else:
			var prices := _label(price_text, 17, INK)
			prices.custom_minimum_size = Vector2(230, 0)
			line.add_child(prices)
			var owned := _label("보유 %d" % have, 17, INK)
			owned.custom_minimum_size = Vector2(70, 0)
			line.add_child(owned)
		var b1 := _button("사기", Color(0.78, 0.60, 0.30), INK)
		b1.pressed.connect(func(): _act(GS.buy(port_id, gid, 1)))
		line.add_child(b1)
		var b5 := _button("×5", Color(0.78, 0.60, 0.30), INK)
		b5.custom_minimum_size = Vector2(64, 56)
		b5.pressed.connect(func(): _act(GS.buy(port_id, gid, 5)))
		if not narrow:
			line.add_child(b5)
		var s1 := _button("팔기", Color(0.30, 0.42, 0.50), Color(1, 0.97, 0.9))
		s1.disabled = have <= 0
		s1.pressed.connect(func(): _act(GS.sell(port_id, gid, 1)))
		line.add_child(s1)
		var sa := _button("전부", Color(0.30, 0.42, 0.50), Color(1, 0.97, 0.9))
		sa.custom_minimum_size = Vector2(64, 56)
		sa.disabled = have <= 0
		sa.pressed.connect(func(): _act(GS.sell(port_id, gid, int(GS.cargo.get(gid, 0)))))
		if not narrow:
			line.add_child(sa)
		list.add_child(line)

func _act(err: String) -> void:
	msg.text = err
	refresh()

func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
