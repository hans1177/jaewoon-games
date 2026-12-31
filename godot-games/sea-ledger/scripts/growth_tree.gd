extends Control
## 발전 나무(도움말): 아홉 그루. 왼쪽 뿌리 = 학문, 오른쪽으로 1~5단계 기술, 열매 = 교역품. 정본은 data/growth_table.json · nation_tech.json.
## 보여 주기만 한다. 할 수 있는 일은 셋: 우리 나라에 권하기 · 이 항구에서 배워 두기 · 이 항구에 전하기(nation_race.gd, 돈과 무관).
signal closed
const R = preload("res://scripts/nation_race.gd")
const FIELDS := ["agri", "craft", "commerce", "sea", "medicine", "politics", "art", "culture", "learning"]
const FIELD_ICONS := {"agri": "leaf", "craft": "crate", "commerce": "coin", "sea": "ship", "medicine": "flask", "politics": "flag", "art": "mask", "culture": "urn", "learning": "book", "res": "gem", "race": "star"}
const TONE := {"race": Color("e6c26a"), "res": Color("d8c08a"), "agri": Color("9fc45a"), "craft": Color("e8784a"), "commerce": Color("f0b04a"), "sea": Color("5fb4dc"), "medicine": Color("68cfa6"), "politics": Color("b894e0"), "art": Color("f08ab0"), "culture": Color("dcb468"), "learning": Color("86a8f0")}
const DEEP := {"race": Color("141a2a"), "res": Color("1e1a14"), "agri": Color("1c2412"), "craft": Color("2a130c"), "commerce": Color("2a1c0a"), "sea": Color("0c1c28"), "medicine": Color("0d221c"), "politics": Color("1c1428"), "art": Color("281019"), "culture": Color("241a0c"), "learning": Color("101a30")}
const ICON := {"granary": "@rice", "salt": "@salt", "sugar": "@sugar", "watermill": "@maize", "polder": "food", "ledger": "coin", "port_law": "trade", "council": "flag", "academy": "book", "printing": "quest", "star_nav": "compass", "projection": "map", "squadron": "swords", "carvel": "ship", "beacon": "port", "crane": "crate", "masonry": "@marble", "dome": "port", "frame": "@timber", "waterwork": "hull", "hygiene": "hull", "anatomy": "crew", "husbandry": "@wool", "grafting": "@apple", "hunting": "find", "mining": "@iron", "papermaking": "book", "clockwork": "compass", "logging": "@timber", "caravan": "map", "insurance": "coin", "fishing": "@fish", "rigging": "@linen", "cannon": "swords", "diving": "@pearls", "midwifery": "crew", "seahealth": "crew", "herbgarden": "@ginseng", "watch": "port", "fortress": "port", "instrument": "@ebony", "costume": "@silk", "calendar": "compass", "village_pact": "crew", "city_ledger": "coin", "embassy": "quest", "charter": "flag", "song": "crew", "pigment": "@brazilwood", "perspective": "map", "engraving": "quest", "stagecraft": "flag", "rites": "port", "feast": "food", "collection": "book", "exposition": "trade", "letters": "book", "translation": "book", "experiment": "@glass", "society": "book", "sericulture": "@silk", "kiln": "@porcelain"}
static var _table := {}
static var _cell := {}
var field := "agri"
var pick := ""
var nid := ""
var nodes: Array = []      # {id, name, st, pos, known, open, new, tex, line, from, n}
var roots: Array = []
var t := 0.0
var born := 0.0
var bloom: Array = []      # 꽃잎 {p, v, a, r, c}
var motes: Array = []
var canvas: Control
var tree_surface: StyleBoxFlat
var panel: PanelContainer
var info: VBoxContainer
var tabs := {}
var oy := 0.0
var span := 0.0
var drag := false
var moved := 0.0
var nar := false
var grid: ScrollContainer   # 자원 선반
var res := {}
var lit := {}              # 고른 기술과 이어진 것
var header: HBoxContainer
var header_shell: PanelContainer
var header_title: Label
var field_button: Button
var close_button: Button
var field_picker: Control
var picker_panel: PanelContainer
var picker_grid: GridContainer
var picker_title: Label
var picker_close: Button
var detail_header: HBoxContainer
var detail_title: Label
var detail_close: Button
var detail_scroll: ScrollContainer
var touch_ratio := 1.0

static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string("res://data/growth_table.json"))
		for c in _table.cells: _cell["%s%d" % [c.field, int(c.stage)]] = c
	return _table

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	table()
	nar = UISkin.small()
	nid = GameState.nation_id
	tree_surface = UISkin.menu_surface("navy", "normal", 0, 0)
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)
	canvas.gui_input.connect(_touch)
	add_child(canvas)
	touch_ratio = UISkin.menu_touch_ratio() if nar else 1.0
	header_shell = PanelContainer.new()
	header_shell.name = "GrowthHeader"
	header_shell.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 7, 4))
	add_child(header_shell)
	header = HBoxContainer.new()
	header.name = "FixedGrowthHeader"
	header.add_theme_constant_override("separation", 6)
	header_shell.add_child(header)
	header_title = _lab(L.t("GT_TITLE"), ceili((18 if nar else 26) * touch_ratio), UISkin.MENU_IVORY)
	if L.title_font: header_title.add_theme_font_override("font", L.title_font)
	header_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.clip_text = true
	header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(header_title)
	field_button = _field_control("", "book", "gold")
	field_button.name = "DisciplinePickerButton"
	field_button.pressed.connect(_toggle_picker)
	header.add_child(field_button)
	close_button = _field_control(L.t("CLOSE"), "close", "paper")
	close_button.name = "CloseGrowthTree"
	close_button.pressed.connect(func(): closed.emit())
	header.add_child(close_button)
	panel = PanelContainer.new()
	panel.name = "GrowthDetails"
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 8, 6))
	add_child(panel)
	var detail_col := VBoxContainer.new()
	detail_col.add_theme_constant_override("separation", 4)
	panel.add_child(detail_col)
	detail_header = HBoxContainer.new()
	detail_header.add_theme_constant_override("separation", 4)
	detail_col.add_child(detail_header)
	detail_title = _lab("", ceili((17 if nar else 22) * touch_ratio), UISkin.MENU_INK)
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_title.clip_text = true
	detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if L.title_font: detail_title.add_theme_font_override("font", L.title_font)
	detail_header.add_child(detail_title)
	detail_close = _field_control("", "close", "paper")
	detail_close.name = "CloseTechDetails"
	detail_close.tooltip_text = L.t("CLOSE")
	detail_close.custom_minimum_size = Vector2.ONE * 44.0 * touch_ratio
	detail_close.pressed.connect(_clear_selection)
	detail_header.add_child(detail_close)
	var sc := ScrollContainer.new()
	detail_scroll = sc
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_col.add_child(sc)
	info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 5 if nar else 8)
	sc.add_child(info)
	grid = ScrollContainer.new()
	grid.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(grid)
	_build_picker()
	resized.connect(func(): _open(field, true))
	L.changed.connect(func(): _open(field, true))
	_open.call_deferred(field)

func _field_control(caption: String, icon_key: String, kind: String) -> Button:
	var btn := Button.new()
	btn.text = caption
	if icon_key != "": btn.icon = UISkin.icon(icon_key)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width", ceili(24.0 * touch_ratio))
	btn.custom_minimum_size.y = 44.0 * touch_ratio
	btn.add_theme_font_size_override("font_size", ceili((14 if nar else 17) * touch_ratio))
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.tooltip_text = caption
	UISkin.menu_button_skin(btn, kind, 6, 3)
	return btn

func _field_name(f: String) -> String:
	return L.t("RACE_F_" + f.to_upper()) if FIELDS.has(f) else L.t("GT_RES" if f == "res" else "GT_RACE")

func _build_picker() -> void:
	field_picker = Control.new()
	field_picker.name = "DisciplinePicker"
	field_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(field_picker)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.05, 0.08, 0.78)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	field_picker.add_child(backdrop)
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed: _toggle_picker(false))
	picker_panel = PanelContainer.new()
	picker_panel.name = "DisciplinePickerCard"
	picker_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 10, 8))
	field_picker.add_child(picker_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	picker_panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	picker_title = _lab(L.t("GT_TITLE"), ceili(19 * touch_ratio), UISkin.MENU_INK)
	picker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_title.clip_text = true
	picker_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(picker_title)
	picker_close = _field_control(L.t("CLOSE"), "close", "paper")
	picker_close.custom_minimum_size.x = 86.0 * touch_ratio
	picker_close.pressed.connect(func(): _toggle_picker(false))
	row.add_child(picker_close)
	picker_grid = GridContainer.new()
	picker_grid.name = "DisciplineTiles"
	picker_grid.columns = 4
	picker_grid.add_theme_constant_override("h_separation", 5)
	picker_grid.add_theme_constant_override("v_separation", 5)
	col.add_child(picker_grid)
	for f in FIELDS + (["res", "race"] if R.live else ["res"]):
		var btn := _field_control(_field_name(f), FIELD_ICONS[f], "paper")
		btn.name = "Field_" + f
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = maxf(44.0 * touch_ratio, 48.0)
		btn.pressed.connect(func(): _toggle_picker(false); _open(f))
		picker_grid.add_child(btn)
		tabs[f] = btn
	field_picker.hide()

func _toggle_picker(on := true) -> void:
	field_picker.visible = on
	if on:
		_header_layout()
		if tabs.has(field): (tabs[field] as Button).grab_focus()
	else: field_button.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(field_picker) and field_picker.visible and event.is_action_pressed("ui_cancel"):
		_toggle_picker(false)
		get_viewport().set_input_as_handled()

func _content_top() -> float:
	return maxf(60.0, 52.0 * touch_ratio + 8.0)

func _header_layout() -> void:
	header_shell.position = Vector2(6, 4)
	header_shell.size = Vector2(maxf(0, size.x - 12), _content_top() - 9.0)
	field_button.custom_minimum_size.x = minf(size.x * 0.40, (235.0 if nar else 310.0) * touch_ratio)
	close_button.custom_minimum_size.x = minf(size.x * 0.16, 94.0 * touch_ratio)
	header_title.text = L.t("GT_TITLE")
	close_button.text = L.t("CLOSE")
	if not is_instance_valid(picker_panel): return
	picker_title.text = L.t("GT_TITLE")
	picker_close.text = L.t("CLOSE")
	picker_grid.columns = 4 if size.x >= 680.0 * touch_ratio else 3
	var w := minf(size.x - 24.0, (720.0 if nar else 820.0) * touch_ratio)
	for btn in picker_grid.get_children():
		btn.custom_minimum_size.x = maxf(0, (w - 24.0 - (picker_grid.columns - 1) * 5.0) / picker_grid.columns)
	var hh := 26.0 + 44.0 * touch_ratio + ceili(float(tabs.size()) / picker_grid.columns) * (maxf(44.0 * touch_ratio, 48.0) + 5.0)
	picker_panel.size = Vector2(w, minf(size.y - 16.0, hh))
	picker_panel.position = (size - picker_panel.size) * 0.5

func _detail_width() -> float:
	return clampf(284.0 * touch_ratio, size.x * 0.32, size.x * 0.40) if nar else clampf(size.x * 0.27, 320.0, 420.0)

func _area() -> Rect2:
	var pw: float = _detail_width() + 8.0 if not nar or pick != "" or not FIELDS.has(field) else 0.0
	var top := _content_top()
	return Rect2(6, top, maxf(1.0, size.x - pw - 12.0), maxf(0.0, size.y - top - 6.0))

func _position_detail() -> void:
	var top := _content_top()
	var pw := _detail_width()
	panel.size = Vector2(pw, maxf(0, size.y - top - 6.0))
	panel.position = Vector2(size.x - pw - 6.0, top)

func _clear_selection() -> void:
	pick = ""
	if FIELDS.has(field): _layout()
	_position_detail()
	_show()

func _open(f: String, keep := false) -> void:
	if not tabs.has(f): return
	field = f
	_header_layout()
	if not keep:
		pick = ""
		oy = 0.0
		born = t
		bloom.clear()
	for k in tabs:
		var on: bool = k == f
		var btn: Button = tabs[k]
		btn.text = _field_name(k) + (" · %d%%" % _done(k) if FIELDS.has(k) else "")
		btn.tooltip_text = btn.text
		UISkin.menu_button_skin(btn, "gold" if on else "paper", 6, 3)
	field_button.text = _field_name(f) + (" · %d%%" % _done(f) if FIELDS.has(f) else "")
	field_button.tooltip_text = field_button.text
	field_button.icon = UISkin.icon(FIELD_ICONS[f])
	grid.visible = not FIELDS.has(f)
	_position_detail()
	detail_header.visible = FIELDS.has(f) and pick != ""
	if f == "res": _shelf()
	elif f == "race": _board()
	else: _layout()
	if f == "res":
		_show_res()
		return
	if f == "race":
		_show_race()
		return
	_show()
	_fresh()

func _done(f: String) -> int:
	var all := 0
	for q in R.data().techs: if q.field == f: all += 1
	return roundi(100.0 * R.count(nid, f) / maxf(1.0, all))

# ---------- 자리 잡기 ----------
func _layout() -> void:
	nodes.clear()
	roots.clear()
	var a := _area()
	var step := (a.size.x - (110.0 if nar else 150.0)) / 5.0
	var gap := 62.0 if nar else 74.0
	var most := 1
	var cols: Array = [[], [], [], [], [], []]
	for s in range(1, 6):
		for q in R.data().techs:
			if q.field == field and int(_table.stage[q.id]) == s: cols[s].append({"id": q.id, "name": R.tech_name(q.id), "st": s, "new": false, "from": (q.after as Array).filter(func(z): return R.tech(z).field == field)})
		for q in _cell["%s%d" % [field, s]].tech:
			if int(q[1]) == 1: cols[s].append({"id": "?%d%s" % [s, q[0]], "name": L.t("GT_LATER"), "st": s, "new": true, "from": []})
	var row := {}
	for s in range(1, 6):
		var c: Array = cols[s]
		for i in c.size():   # 부모 가까이에 세워 가지가 덜 엇갈리게
			var sum := 0.0
			for z in c[i].from: sum += float(row.get(z, 0.5))
			c[i]["key"] = sum / c[i].from.size() if c[i].from.size() > 0 else 0.35 + 0.3 * (i % 2)
		c.sort_custom(func(x, y): return x.key < y.key)
		for i in c.size(): row[c[i].id] = (i + 0.5) / c.size()
		most = maxi(most, c.size())
	var ds := {}
	for q in R.data().techs:
		if q.field == field: for d in q.needs: ds[d] = int(ds.get(d, 0)) + 1
	var dl: Array = ds.keys()
	dl.sort_custom(func(x, y): return ds[x] > ds[y] if ds[x] != ds[y] else x < y)
	dl = dl.slice(0, 8)
	most = maxi(most, ceili(dl.size() * 0.62))
	span = maxf(a.size.y, most * gap + 30.0)
	var x0 := a.position.x + (52.0 if nar else 74.0)
	var y0 := a.position.y
	for i in dl.size(): roots.append({"id": dl[i], "name": L.t("DISC_" + str(dl[i])), "pos": Vector2(x0, y0 + span * (i + 0.5) / dl.size()), "lit": _known_disc(str(dl[i]))})
	for s in range(1, 6):
		var c: Array = cols[s]
		for i in c.size():
			var n: Dictionary = c[i]
			var h: float = minf(span, maxf(c.size() * gap * 1.12, span * 0.55 if c.size() > 1 else 0.0))
			n["pos"] = Vector2(x0 + step * s + (10.0 if i % 2 else -10.0) * (1.0 if c.size() > 4 else 0.0), y0 + span * 0.5 + h * ((i + 0.5) / c.size() - 0.5))
			n["known"] = not n.new and R.knows(nid, n.id)
			n["open"] = not n.new and R.open_for(nid, n.id)
			n["tex"] = null if n.new else _icon(n.id)
			nodes.append(n)
	var spine := func(x: float) -> Vector2: return Vector2(x, y0 + span * 0.5 + sin(x * 0.011) * 16.0)
	for n in nodes:
		n["line"] = []
		if n.from.is_empty(): n.line.append(_curve(spine.call(n.pos.x - step * 0.86), n.pos, 0.55))
		for z in n.from:
			var p := _node(z)
			if not p.is_empty(): n.line.append(_curve(p.pos, n.pos, 0.5) if p.st != n.st else _curve(p.pos, n.pos, 0.15))
	motes.clear()
	var r := RandomNumberGenerator.new()
	r.seed = hash(field)
	for i in (16 if nar else 34): motes.append([r.randf(), r.randf(), r.randf_range(0.4, 1.3), r.randf() * TAU])
	oy = clampf(oy, a.size.y - span, 0.0)

func _curve(a: Vector2, b: Vector2, k: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	var dx := (b.x - a.x) * k
	for i in 21: o.append(a.bezier_interpolate(a + Vector2(dx, 0), b - Vector2(dx, 0), b, i / 20.0))
	return o

func _node(id: String) -> Dictionary:
	for n in nodes: if n.id == id: return n
	return {}

func _known_disc(d: String) -> bool:
	for n in GameState.Knowledge.data().nodes:
		if GameState.discovered.has(str(n.id)) and GameState.Knowledge.belongs(n, d): return true
	return false

func _icon(id: String) -> Texture2D:
	var k: String = ICON.get(id, "")
	if k.begins_with("@"): return GoodIcon.texture3d(k.substr(1), "", false)
	if k != "": return UISkin.icon(k)
	var g: Array = R.tech(id).goods
	return GoodIcon.texture3d("p_" + str(g[0]).substr(2), "", false) if not g.is_empty() else UISkin.icon("find")

# ---------- 그리기 ----------
func _process(d: float) -> void:
	t += d
	for b in bloom:
		b.p += b.v * d
		b.v = (b.v as Vector2) * (1.0 - d * 1.3) + Vector2(sin(t * 2.0 + b.r) * 14.0, 26.0) * d
		b.a -= d * 0.42
	bloom = bloom.filter(func(b): return b.a > 0.0)
	canvas.queue_redraw()

func _grow(n: Dictionary) -> float: return clampf((t - born - 0.25 - (int(n.st) - 1) * 0.26) / 0.55, 0.0, 1.0)

func _paint() -> void:
	var c := canvas
	var tone: Color = TONE[field]
	var a := _area()
	c.draw_rect(Rect2(Vector2.ZERO, size), UISkin.MENU_NAVY)
	c.draw_style_box(tree_surface, a)
	for i in 7: c.draw_circle(Vector2(a.position.x + a.size.x * 0.52, a.position.y + a.size.y * 0.5), a.size.x * (0.62 - i * 0.075), Color(tone, 0.016))
	for m in motes:   # 나무마다 다른 공기: 들바람·불티·물빛·반딧불
		var u: float = fposmod(m[0] + t * 0.012 * m[2] * (1.0 if field != "craft" else 0.3), 1.0)
		var w: float = fposmod(m[1] - (t * 0.05 * m[2] if field == "craft" else 0.0) + sin(t * 0.6 * m[2] + m[3]) * 0.02, 1.0)
		c.draw_circle(a.position + Vector2(u, w) * a.size, 1.2 + m[2], Color(tone.lightened(0.35), 0.10 + 0.22 * (0.5 + 0.5 * sin(t * 1.7 * m[2] + m[3]))))
	if not FIELDS.has(field): return
	c.draw_set_transform(Vector2(0, oy))
	var wood := Color(0.44, 0.36, 0.26)
	var x0: float = roots[0].pos.x if not roots.is_empty() else a.position.x + 70.0
	var step := (a.size.x - (110.0 if nar else 150.0)) / 5.0
	for s in range(1, 6):   # 단계 글씨와 옅은 세로 띠
		var x := x0 + step * s
		c.draw_rect(Rect2(x - step * 0.46, a.position.y - oy, step * 0.92, a.size.y), Color(1, 1, 1, 0.018 if s % 2 else 0.0))
		_word(L.t("GT_ST", {"n": s}), Vector2(x, a.position.y - oy + (13 if nar else 16)), 12 if nar else 15, Color(tone.lightened(0.3), 0.75))
	var g0 := clampf((t - born) / 0.4, 0.0, 1.0)
	var mid := a.position.y + span * 0.5
	var sp := PackedVector2Array()   # 굵은 원줄기
	var sw := PackedFloat32Array()
	var far := x0 + step * 4.2 * clampf((t - born) / 1.3, 0.0, 1.0)
	var xx := x0 + step * 0.36
	while xx <= maxf(far, x0 + step * 0.4):
		sp.append(Vector2(xx, mid + sin(xx * 0.011) * 16.0))
		sw.append(lerpf(26.0 if not nar else 17.0, 5.0, (xx - x0) / (step * 4.2)))
		xx += 14.0
	for lay in [[wood.darkened(0.45), 1.0, 2.5, 0.0], [wood, 1.0, 0.0, 0.0], [wood.lightened(0.16), 0.30, 0.0, -0.22], [wood.lightened(0.34), 0.10, 0.0, -0.30]]:   # 한 덩어리로 칠해야 이음매가 안 보인다
		var up := PackedVector2Array()
		var dn := PackedVector2Array()
		for i in sp.size():
			var o := Vector2(0, sw[i] * float(lay[3]))
			var hw := sw[i] * 0.5 * float(lay[1]) + float(lay[2])
			up.append(sp[i] + o - Vector2(0, hw))
			dn.append(sp[i] + o + Vector2(0, hw))
		dn.reverse()
		up.append_array(dn)
		if sp.size() > 2: c.draw_colored_polygon(up, lay[0])
	for r in roots:   # 뿌리: 학문
		var ln := _curve(Vector2(x0 + step * 0.38, mid + sin((x0 + step * 0.38) * 0.011) * 16.0), r.pos + Vector2(30 if nar else 44, 0), 0.5)
		ln = ln.slice(0, maxi(2, int(ln.size() * g0)))
		c.draw_polyline(ln, wood.darkened(0.25), 6.0, true)
		if r.lit: c.draw_polyline(ln, Color(1.0, 0.80, 0.36, 0.55), 2.0, true)
	for n in nodes:   # 가지
		var g := _grow(n)
		if g <= 0.0: continue
		var on: bool = pick == "" or lit.has(n.id)
		for ln0 in n.line:
			var ln: PackedVector2Array = ln0
			ln = ln.slice(0, maxi(2, int(ceil(ln.size() * g))))
			var w: float = (9.0 if not nar else 6.0) - n.st * 0.9
			c.draw_polyline(ln, Color(wood.darkened(0.3), 1.0 if on else 0.5), w + 3.0, true)
			c.draw_polyline(ln, Color(wood if not n.new else wood.darkened(0.2), 1.0 if on else 0.4), w, true)
			if n.known:   # 수액
				c.draw_polyline(ln, Color(1.0, 0.78, 0.32, 0.75 if on else 0.18), 2.4, true)
				for q in 2:
					var u := fposmod(t * 0.45 + q * 0.5 + n.pos.y * 0.01, 1.0)
					var k := u * (ln.size() - 1)
					var p := ln[int(k)].lerp(ln[mini(int(k) + 1, ln.size() - 1)], fposmod(k, 1.0))
					c.draw_circle(p, 5.0, Color(1.0, 0.82, 0.40, 0.22 if on else 0.05))
					c.draw_circle(p, 2.2, Color(1.0, 0.95, 0.72, 0.95 if on else 0.2))
	for r in roots: _root(r, g0)
	var now := R.target(nid)
	for n in nodes: _dot(n, now)
	for b in bloom:
		c.draw_set_transform(b.p + Vector2(0, oy), b.r + t * 1.5, Vector2(1.0, 0.55 + 0.4 * sin(t * 4.0 + b.r)))
		c.draw_circle(Vector2.ZERO, 5.0, Color(b.c, clampf(b.a, 0.0, 1.0)))
	c.draw_set_transform(Vector2.ZERO)
	if span > a.size.y + 4.0:   # 더 있다는 표시
		var hh := a.size.y * a.size.y / span
		c.draw_rect(Rect2(a.end.x - 4, a.position.y - oy / span * a.size.y, 3, hh), Color(tone, 0.5))

func _root(r: Dictionary, g: float) -> void:
	var w := 66.0 if nar else 96.0
	var h := 24.0 if nar else 30.0
	var on: bool = pick == "" or lit.has("d:" + str(r.id))
	var b := StyleBoxFlat.new()
	b.bg_color = Color(Color(0.95, 0.82, 0.48) if r.lit else Color(0.36, 0.30, 0.24), g * (1.0 if on else 0.35))
	b.border_color = Color(Color(1.0, 0.93, 0.70) if r.lit else Color(0.55, 0.46, 0.34), g * (1.0 if on else 0.35))
	b.set_border_width_all(1)
	b.set_corner_radius_all(15)
	canvas.draw_style_box(b, Rect2(r.pos - Vector2(w, h) * 0.5, Vector2(w, h)))
	_word(r.name, r.pos + Vector2(0, 1), 12 if nar else 15, Color(Color(0.22, 0.12, 0.04) if r.lit else Color(0.86, 0.78, 0.64), g * (1.0 if on else 0.4)), w - 8, false)

func _dot(n: Dictionary, now: String) -> void:
	var g := _grow(n)
	if g < 0.75: return
	var k := (g - 0.75) * 4.0
	k = 1.0 + 0.35 * sin(k * PI) * (1.0 - k) if k < 1.0 else 1.0
	var c := canvas
	var tone: Color = TONE[field]
	var on: bool = pick == "" or lit.has(n.id)
	var al := 1.0 if on else 0.35
	var rad: float = (17.0 if nar else 23.0) * k * (1.12 if n.id == pick else 1.0)
	var p: Vector2 = n.pos
	if n.new:   # 안개 속 가지
		for i in 4: c.draw_circle(p + Vector2(sin(t * 0.7 + i * 1.7) * 7.0, cos(t * 0.5 + i) * 4.0), rad * (0.75 + 0.1 * i), Color(0.75, 0.75, 0.80, 0.055 * al))
		_word("?", p + Vector2(0, 2), 20, Color(0.85, 0.82, 0.76, 0.5 * al))
		return
	if n.known: for i in 3: c.draw_circle(p, rad + 5.0 + i * 5.0, Color(1.0, 0.74, 0.30, (0.10 + 0.03 * sin(t * 2.0 + p.x)) * al))
	c.draw_circle(p + Vector2(0, 3), rad + 2.0, Color(0, 0, 0, 0.45 * al))
	c.draw_circle(p, rad, Color(Color(0.93, 0.72, 0.36) if n.known else (Color(0.62, 0.50, 0.32) if n.open else Color(0.30, 0.26, 0.23)), al))
	c.draw_circle(p + Vector2(-0.8, -1.0), rad - 1.6, Color(Color(1.0, 0.90, 0.62) if n.known else (Color(0.74, 0.62, 0.42) if n.open else Color(0.38, 0.33, 0.29)), al))
	c.draw_circle(p + Vector2(0.5, 0.8), rad - 3.0, Color(Color(0.50, 0.30, 0.10) if n.known else Color(0.20, 0.16, 0.13), al))
	c.draw_circle(p, rad - 4.5, Color(tone.darkened(0.45) if n.known else (tone.darkened(0.72) if n.open else Color(0.11, 0.10, 0.10)), al))
	if n.tex:
		var s := (rad - 5.5) * 1.62
		c.draw_texture_rect(n.tex, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, al) if n.known else (Color(0.82, 0.80, 0.76, 0.85 * al) if n.open else Color(0.30, 0.29, 0.30, 0.8 * al)))
	if n.id == now and R.live:   # 지금 익히는 중
		c.draw_arc(p, rad + 5.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.03, R.progress(nid)), 40, Color(1.0, 0.90, 0.5, al), 4.0, true)
		c.draw_arc(p, rad + 5.0, 0, TAU, 40, Color(1, 1, 1, 0.14 * al), 2.0, true)
	if n.id == pick: c.draw_arc(p, rad + 9.0 + sin(t * 4.0) * 1.5, 0, TAU, 40, Color(1, 1, 1, 0.75), 2.0, true)
	var fr: Array = R.tech(n.id).goods
	if n.known:   # 열매: 이 기술이 맺은 교역품 수만큼
		for i in mini(3, fr.size()):
			var q := p + Vector2(rad * 0.86 + 3.0, -rad * 0.70 + i * 12.0) + Vector2(0, sin(t * 1.6 + i + p.y) * 1.2)
			c.draw_circle(q, 5.5, Color(0.15, 0.08, 0.03, al))
			c.draw_circle(q, 4.4, Color(0.52, 0.76, 0.30, al))
			c.draw_circle(q + Vector2(-1.2, -1.4), 1.3, Color(0.92, 1.0, 0.78, al))
	_word(n.name, p + Vector2(0, rad + (10 if nar else 13)), 12 if nar else 15, Color(Color(1.0, 0.93, 0.76) if n.known else (Color(0.86, 0.78, 0.64) if n.open else Color(0.62, 0.57, 0.50)), al), minf(118.0 if nar else 150.0, maxf(56.0, (_area().size.x - (110.0 if nar else 150.0)) / 5.0 + 4.0)))

func _word(s: String, at: Vector2, px: int, col: Color, width := 200.0, edge := true) -> void:
	var f: Font = L.title_font if L.title_font else get_theme_default_font()
	while px > 10 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width: px -= 1
	var o := at + Vector2(-width * 0.5, px * 0.36)
	if edge: canvas.draw_string_outline(f, o, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, 5, Color(0.03, 0.02, 0.01, col.a * 0.9))
	canvas.draw_string(f, o, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, col)

# ---------- 만지기 ----------
func _touch(e: InputEvent) -> void:
	if not FIELDS.has(field) or field_picker.visible: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if not _area().has_point(e.position): return
			drag = true
			moved = 0.0
		else:
			if not drag: return
			drag = false
			if moved < 9.0 and _area().has_point(e.position): _tap(e.position - Vector2(0, oy))
	elif e is InputEventMouseMotion and drag:
		moved += (e.relative as Vector2).length()
		_scroll(e.relative.y)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _area().has_point(e.position): _scroll(40.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -40.0)

func _scroll(y: float) -> void: oy = clampf(oy + y, _area().size.y - span, 0.0)

func _tap(p: Vector2) -> void:
	var best := ""
	var bd := 40.0
	for n in nodes:
		var d: float = minf((n.pos as Vector2).distance_to(p), (n.pos + Vector2(0, 32)).distance_to(p))
		if not n.new and d < bd:
			bd = d
			best = n.id
	if best == "" and pick == "": return
	Sfx.play("paper" if best != "" else "click", -10.0)
	var had := pick != ""
	pick = best
	if nar and had != (pick != ""): _layout()
	_position_detail()
	_show()

func _trace() -> void:   # 고른 기술의 앞길(필요한 것)과 뒷길(열리는 것)
	lit = {}
	if pick == "": return
	var todo := [pick]
	while not todo.is_empty():
		var x: String = todo.pop_back()
		if lit.has(x): continue
		lit[x] = true
		for z in _node(x).get("from", []): todo.append(z)
	for d in R.tech(pick).needs: lit["d:" + str(d)] = true
	for n in nodes: if (n.from as Array).has(pick): lit[n.id] = true

static var _cat := {}
static func _catalog() -> Dictionary:
	if _cat.is_empty(): _cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	return _cat

func _show() -> void:
	_trace()
	for c in info.get_children(): c.queue_free()
	panel.visible = pick != "" or not nar
	detail_header.visible = pick != ""
	if pick == "":
		_txt(L.t("GT_HELP"), 17, Color(0.36, 0.24, 0.12))
		return
	var q: Dictionary = R.tech(pick)
	var n := _node(pick)
	if n.is_empty(): return
	detail_title.text = R.tech_name(pick)
	detail_title.tooltip_text = detail_title.text
	if L.lang == "ko": _txt(str(q.line), 15 if nar else 17, Color(0.42, 0.29, 0.15))
	var now := R.target(nid)
	var st: String = L.t("GT_KNOWN") if n.known else (L.t("GT_NOW", {"n": R.days_left(nid)}) if now == pick and R.live else (L.t("GT_OPEN") if n.open else L.t("GT_FAR", {"l": ", ".join((q.after as Array).filter(func(z): return not R.knows(nid, z)).map(func(z): return R.tech_name(z)))})))
	_status_card(GameState.nation_name(nid) + " · " + st, "star" if n.known else ("book" if n.open else "lock"), n.known)
	_head("GT_ROOT")
	_chips((q.needs as Array).map(func(d): return [L.t("DISC_" + str(d)), _known_disc(str(d))]))
	if L.lang == "ko":   # 세부 기법(data/catalog.json)
		for x in _catalog().craft:
			if str(x.name) == R.tech_name(pick):
				_head("GT_MORE")
				_chips((x.items as Array).map(func(i): return [i, n.known]))
	var bl: Array = []
	for b in q.buildings: if (R.data().buildings[b].at as Array).has(nid): bl.append([R.b_name(b).get_slice("(", 0) + (" · " + L.t("GT_ST", {"n": int(R.data().buildings[b].min)})), n.known])
	if not bl.is_empty() and L.lang == "ko":
		_head("GT_BUILD")
		_chips(bl)
	var jl: Array = R.data().jobs.keys().filter(func(j): return R.data().jobs[j].tech == pick).map(func(j): return [R.job_name(j), n.known])
	if not jl.is_empty():
		_head("GT_JOB")
		_chips(jl)
	if not (q.goods as Array).is_empty():
		_head("GT_GOOD")
		var h := HFlowContainer.new()
		info.add_child(h)
		for g in q.goods:
			var id := "p_" + str(g).substr(2)
			var v := VBoxContainer.new()
			v.custom_minimum_size.x = 84 if nar else 100
			h.add_child(v)
			var im := TextureRect.new()
			im.texture = GoodIcon.texture3d(id, "", false)
			im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			im.custom_minimum_size = Vector2(48, 48) if nar else Vector2(64, 64)
			im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			im.modulate = Color.WHITE if n.known else Color(0.45, 0.42, 0.40)
			v.add_child(im)
			var l := _lab(GameState.good_name(id), 13 if nar else 14, Color(0.28, 0.16, 0.06))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
	_uses(pick)
	_lab_row(q.needs)
	_head("GT_WHO")
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 5)
	info.add_child(fl)
	for m in R.data().nations:
		if not R.knows(m, pick): continue
		var fp := "res://assets/ui/flags/%s.png" % m
		var im := TextureRect.new()
		im.texture = load(fp) if ResourceLoader.exists(fp) else null
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(36, 24)
		im.tooltip_text = GameState.nation_name(m)
		im.mouse_filter = Control.MOUSE_FILTER_PASS
		fl.add_child(im)
	if fl.get_child_count() == 0: _txt(L.t("GT_NOBODY"), 15, Color(0.42, 0.29, 0.15))
	if not R.live: return
	if not n.known and n.open: _act(L.t("RACE_AIM_ON") if R.st().aim == pick else L.t("RACE_AIM"), "gold", [], func(): R.aim(pick), "aim")
	var here := R.nation_of(GameState.port_id)
	if here != "" and here != nid and R.knows(here, pick) and R.st().book != pick: _act(L.t("RACE_LEARN"), "ink", R.learn_block(pick), func(): return R.learn(pick), "learn")
	if R.st().book != "":
		_txt(L.t("RACE_BOOK", {"tech": R.tech_name(R.st().book)}), 15, Color(0.30, 0.36, 0.50))
		if here != "" and R.give_block().is_empty(): _act(L.t("RACE_GIVE", {"tech": R.tech_name(R.st().book)}), "gold", [], func(): return R.give(), "give")

func _act(s: String, kind: String, block: Array, f: Callable, research := "") -> void:
	var b := _field_control(s, "book" if research != "" else "quest", kind if block.is_empty() else "paper")
	b.add_theme_font_size_override("font_size", 14 if nar else 16)
	b.disabled = not block.is_empty()
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	b.pressed.connect(func():
		var was := field
		var prior := {"aim": R.st().get("aim", ""), "book": R.st().get("book", ""), "gave": int(R.st().get("gave", 0))} if research != "" else {}
		var m: Variant = f.call()
		if field != was: return
		_open(field, true)
		if research != "":
			_research_feedback(research, prior, m)
		elif m is Array:
			for q in m: _txt(L.t(q[0], q[1]), 15, Color(0.55, 0.14, 0.06)))
	info.add_child(b)
	if not block.is_empty(): _txt(L.t(block[0], block[1]), 14, Color(0.50, 0.30, 0.16))

# The three actual research actions are not rewards by default. Trust their returned
# messages and the existing book/aim/give state, never infer an unlocked technology.
func _research_feedback(research: String, prior: Dictionary, result: Variant) -> void:
	var msgs := PackedStringArray()
	var ok := false
	if research == "aim":
		var now: String = str(R.st().get("aim", ""))
		ok = now != str(prior.aim)
		if ok: msgs.append(L.t("GT_AIM_CLEAR" if now == "" else "GT_AIM_SET", {"tech": R.tech_name(str(prior.aim) if now == "" else now)}))
	elif result is Array:
		for q in result:
			msgs.append(L.t(q[0], q[1]))
			if research == "learn" and q[0] == "RACE_LEARNED":
				ok = str(R.st().book) != str(prior.book) and str(R.st().book) == pick
			if research == "give" and q[0] == "RACE_GAVE":
				ok = int(R.st().gave) > int(prior.gave) and str(R.st().book) == ""
	if msgs.is_empty(): return
	var receipt := PanelContainer.new()
	receipt.add_theme_stylebox_override("panel", UISkin.card(nar))
	info.add_child(receipt)
	info.move_child(receipt, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	receipt.add_child(row)
	if ok:
		var im := TextureRect.new()
		im.texture = UISkin.icon("book")
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(38, 38)
		row.add_child(im)
	var label := _lab("\n".join(msgs), 14 if nar else 16, Color(0.24, 0.32, 0.16) if ok else Color(0.55, 0.14, 0.06))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	detail_scroll.set_deferred("scroll_vertical", 0)
	Sfx.play(("confirm" if research == "aim" else "stamp") if ok else "deny", -5.0)
	var settings: Dictionary = L._load_settings()
	if not bool(settings.get("reduced_motion", false)) and not bool(settings.get("reduce_motion", false)):
		receipt.modulate.a = 0.0
		receipt.create_tween().tween_property(receipt, "modulate:a", 1.0, 0.25)

func _lab(s: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _txt(s: String, px: int, col: Color, head := false) -> void:
	var l := _lab(s, px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	info.add_child(l)

func _head(k: String) -> void:
	var l := _lab(L.t(k), 14 if nar else 16, Color(0.62, 0.40, 0.12))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if L.title_font: l.add_theme_font_override("font", L.title_font)
	info.add_child(l)

func _status_card(text: String, icon_key: String, ready: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UISkin.menu_surface("gold" if ready else "paper", "normal", 6, 4))
	info.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = UISkin.icon(icon_key)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * (24.0 if nar else 30.0)
	row.add_child(icon)
	var label := _lab(text, 14 if nar else 16, UISkin.MENU_INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)

func _chips(l: Array) -> void:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 4)
	h.add_theme_constant_override("v_separation", 4)
	info.add_child(h)
	for q in l:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UISkin.menu_surface("gold" if q[1] else "paper", "normal", 5, 3))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 3)
		box.add_child(line)
		var icon := TextureRect.new()
		icon.texture = UISkin.icon("star" if q[1] else "lock")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * (16.0 if nar else 18.0)
		line.add_child(icon)
		var label := _lab(str(q[0]), 13 if nar else 15, UISkin.MENU_INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.tooltip_text = label.text
		var font := label.get_theme_default_font()
		label.custom_minimum_size.x = minf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if nar else 15).x + 2.0, maxf(64.0, _detail_width() - 64.0))
		line.add_child(label)
		h.add_child(box)

## 지난번에 본 뒤로 새로 익힌 기술: 꽃이 터진다
func _fresh() -> void:
	var s: Dictionary = R.st()
	if not s.has("shown"): s["shown"] = {}
	for n in nodes:
		if not n.known or (R.data().nations[nid].know as Array).has(n.id) or s.shown.has(n.id): continue
		s.shown[n.id] = true
		get_tree().create_timer(0.9 + n.st * 0.26).timeout.connect(func():
			if not is_inside_tree(): return
			Sfx.play("win", -8.0, 1.2)
			for i in 46:
				var a := randf() * TAU
				bloom.append({"p": n.pos, "v": Vector2(cos(a), sin(a)) * randf_range(40, 210), "a": randf_range(0.8, 1.5), "r": randf() * TAU, "c": Color(1.0, randf_range(0.72, 0.92), randf_range(0.70, 0.86))}))

# ---------- 자원 ----------
static var _base := {}
static var _link := {}
static func bases() -> Array:   # 게임에 실제로 있는 것만(새 제안은 숨긴다)
	if _base.is_empty():
		_base = JSON.parse_string(FileAccess.get_file_as_string("res://data/base_resources.json"))
		_link = JSON.parse_string(FileAccess.get_file_as_string("res://data/link_map.json"))
	return (_base.rows as Array).filter(func(r): return not (r.mat as Array).is_empty())

func _res_name(r: Dictionary) -> String: return str(r.name) if L.lang == "ko" else GameState.good_name(r.mat[0])

func _techs_of(r: Dictionary) -> Array:
	var o: Array = []
	for m in r.mat:
		var t := str(_link.good_tech.get(m, ""))
		if t != "" and not o.has(t): o.append(t)
	for q in R.data().techs: for g in r.done: if (q.goods as Array).has("r_" + str(g).substr(2)) and not o.has(q.id): o.append(q.id)
	return o

func _shelf() -> void:
	for c in grid.get_children(): c.queue_free()
	var a := _area()
	grid.position = a.position + Vector2(8, 0)
	grid.size = Vector2(maxf(1.0, a.size.x - 16.0), a.size.y)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)
	var by := {}
	for r in bases():
		if not by.has(r.group): by[r.group] = []
		by[r.group].append(r)
	var w := 84.0 if nar else 104.0
	var i := 0
	for g in by:
		i += 1
		var h := _lab(L.t("GT_G%d" % i), 15 if nar else 19, Color(1.0, 0.86, 0.58))
		if L.title_font: h.add_theme_font_override("font", L.title_font)
		v.add_child(h)
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 6)
		f.add_theme_constant_override("v_separation", 6)
		v.add_child(f)
		for r in by[g]:
			var known: bool = _techs_of(r).any(func(t): return R.knows(nid, t))
			var b := Button.new()
			b.custom_minimum_size = Vector2(w, w * 1.02)
			b.focus_mode = Control.FOCUS_NONE
			var selected: bool = res.get("name", "") == r.name
			UISkin.menu_button_skin(b, "gold" if selected else ("paper" if known else "grey"), 3, 3)
			var im := TextureRect.new()
			im.texture = GoodIcon.texture3d(r.mat[0], "", false)
			im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			im.position = Vector2(w * 0.17, 5)
			im.size = Vector2(w * 0.66, w * 0.66)
			im.mouse_filter = Control.MOUSE_FILTER_IGNORE
			im.modulate = Color.WHITE if known else Color(0.55, 0.52, 0.50)
			b.add_child(im)
			var l := _lab(_res_name(r), 13 if nar else 14, UISkin.MENU_INK)
			l.position = Vector2(2, w * 0.73)
			l.size = Vector2(w - 4, w * 0.26)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
			b.pressed.connect(func():
				res = r
				var keep := grid.scroll_vertical
				_shelf()
				grid.set_deferred("scroll_vertical", keep)
				_show_res())
			f.add_child(b)

func _show_res() -> void:
	for c in info.get_children(): c.queue_free()
	panel.visible = true
	detail_header.hide()
	if res.is_empty():
		_txt(L.t("GT_RES_HELP"), 17, Color(0.36, 0.24, 0.12))
		_here()
		return
	_txt(_res_name(res), 21 if nar else 27, Color(0.24, 0.12, 0.04), true)
	if L.lang == "ko": _txt("%s  (%s)" % [res.how, res.season], 15 if nar else 17, Color(0.42, 0.29, 0.15))
	var ps: Array = GameState.data.Ports.keys().filter(func(p): return (res.mat as Array).any(func(m): return R.base_goods(p).has(m)))
	if not ps.is_empty():
		_head("GT_FROM")
		_txt(", ".join(ps.slice(0, 7).map(func(p): return GameState.port_name(p))) + (" +%d" % (ps.size() - 7) if ps.size() > 7 else ""), 15, Color(0.30, 0.20, 0.10))
	var ts := _techs_of(res)
	var ds: Array = []
	for t in ts: for d in R.tech(t).needs: if not ds.has(d): ds.append(d)
	_head("GT_ROOT")
	_chips(ds.map(func(d): return [L.t("DISC_" + str(d)), _known_disc(str(d))]))
	_lab_row(ds)
	_head("GT_TECH")
	for t in ts:
		var tid: String = t
		_act("%s · %s" % [R.tech_name(tid), L.t("GT_KNOWN") if R.knows(nid, tid) else L.t("GT_GO")], "gold" if R.knows(nid, tid) else "ink", [], func():
			field = R.tech(tid).field
			_open(field)
			pick = tid
			if nar: _layout()
			_position_detail()
			_show())
	var bl: Array = []
	var jl: Array = []
	for t in ts:
		for b in R.tech(t).buildings:
			if (R.data().buildings[b].at as Array).has(nid): bl.append([R.b_name(b).get_slice("(", 0) + " · " + L.t("GT_ST", {"n": int(R.data().buildings[b].min)}), R.knows(nid, t)])
		for j in R.data().jobs: if R.data().jobs[j].tech == t: jl.append([R.job_name(j), R.knows(nid, t)])
	if not bl.is_empty() and L.lang == "ko":
		_head("GT_BUILD")
		_chips(bl.slice(0, 6))
	if not jl.is_empty():
		_head("GT_JOB")
		_chips(jl)
	for q in [["GT_GOOD", res.mat + res.done], ["GT_BRAND", res.brand]]:
		if (q[1] as Array).is_empty(): continue
		_head(q[0])
		_goods_row(q[1])

func _goods_row(l: Array) -> void:
	var h := HFlowContainer.new()
	info.add_child(h)
	for id in l:
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 84 if nar else 100
		h.add_child(v)
		var im := TextureRect.new()
		im.texture = GoodIcon.texture3d(id, "", false)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(48, 48) if nar else Vector2(60, 60)
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		v.add_child(im)
		var t2 := _lab(GameState.good_name(id), 13 if nar else 14, Color(0.28, 0.16, 0.06))
		t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t2)

func _uses(tid: String) -> void:   # 이 기술이 다루는 자원
	bases()
	var l: Array = _link.good_tech.keys().filter(func(g): return _link.good_tech[g] == tid and not str(g).begins_with("p_") and not str(g).begins_with("b_"))
	if l.is_empty(): return
	_head("GT_USES")
	_goods_row(l.slice(0, 8))

## 연구: 이 항구 학자가 그 학문을 다루면 함께 발표한다(academy.gd, 원본 숫자)
func _lab_row(needs: Array) -> void:
	if not R.live: return
	var A = GameState.Academy
	_head("GT_LAB")
	var ds: Array = []
	for s in A.scholars(GameState.port_id):
		for d in s.disc: if not ds.has(d) and needs.any(func(n): return A.under(str(d), str(n))): ds.append(d)
	if ds.is_empty():
		_txt(L.t("GT_LAB_NO"), 14, Color(0.50, 0.36, 0.22))
		return
	for d in ds: _act(L.t("AC_JOINT", {"d": A.disc_name(d)}), "ink", A.block(GameState.port_id, d), func(): return A.present(d))

func _here() -> void:   # 지금 이 항구가 새로 만들 수 있는 것
	if not R.live: return
	var l := R.crafts(GameState.port_id)
	if l.is_empty(): return
	_head("GT_MAKE")
	for c in l:
		var why: String = L.t("GT_MAKE_ON") if c[3] else (L.t("GT_MAKE_LV", {"n": c[1]}) if GameState.harbor_level(GameState.port_id) < int(c[1]) else L.t("GT_MAKE_T", {"t": R.tech_name(c[2])}))
		_txt("%s — %s" % [GameState.good_name(c[0]), why], 15, Color(0.55, 0.32, 0.04) if c[3] else Color(0.36, 0.28, 0.20))

# ---------- 나라 겨루기 ----------
const SCOL := {"politics": Color("b894e0"), "economy": Color("f0b04a"), "army": Color("e0604a"), "culture": Color("5fb4dc"), "art": Color("ee8fb4"), "tech": Color("9fc45a")}
var foe := ""
var sort_by := ""

func _board() -> void:
	for c in grid.get_children(): c.queue_free()
	var a := _area()
	grid.position = a.position + Vector2(8, 0)
	grid.size = Vector2(maxf(1.0, a.size.x - 16.0), a.size.y)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	grid.add_child(v)
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 4)
	v.add_child(hd)
	for k in [""] + R.SCORES:
		var key: String = k
		var b := _field_control(L.t("RACE_S_TOTAL" if key == "" else "RACE_S_" + key.to_upper()), "", "gold" if sort_by == key else "ink")
		b.custom_minimum_size.x = 0.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 12 if nar else 16)
		b.pressed.connect(func():
			sort_by = key
			_board())
		hd.add_child(b)
	var l: Array = R.ranking(sort_by)
	for i in l.size():
		var n: String = l[i][0]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 44.0 * touch_ratio if nar else 46.0)
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			var skin := UISkin.menu_surface("navy", st, 3, 3)
			if n == nid or n == foe:
				skin.bg_color = UISkin.MENU_NAVY_LIGHT
				skin.set_border_width_all(2)
			b.add_theme_stylebox_override(st, skin)
		var rank := i + 1
		b.draw.connect(func(): _race_row(b, n, rank))
		b.pressed.connect(func():
			foe = n
			_board()
			_show_race())
		v.add_child(b)

func _race_row(b: Button, n: String, rank: int) -> void:
	var f: Font = L.title_font if L.title_font else b.get_theme_default_font()
	var h := b.size.y
	var px := 13 if nar else 17
	b.draw_string(f, Vector2(8, h * 0.5 + px * 0.36), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 24, px, Color(1.0, 0.84, 0.42) if rank <= 3 else Color(0.75, 0.72, 0.66))
	var fp := "res://assets/ui/flags/%s.png" % n
	if ResourceLoader.exists(fp): b.draw_texture_rect(UISkin.keep(fp), Rect2(38, h * 0.5 - 11, 33, 22), false)
	var nw := 92.0 if nar else 150.0
	b.draw_string(f, Vector2(80, h * 0.5 + px * 0.36), GameState.nation_name(n), HORIZONTAL_ALIGNMENT_LEFT, nw, px, Color(1.0, 0.94, 0.80))
	var x := 84.0 + nw
	var w := (b.size.x - x - (50.0 if nar else 62.0)) / 6.0
	for k in R.SCORES:
		var s := R.score(n, k)
		b.draw_rect(Rect2(x, h * 0.5 - 6, w - 7, 12), Color(1, 1, 1, 0.07))
		b.draw_rect(Rect2(x, h * 0.5 - 6, (w - 7) * s / 100.0, 12), SCOL[k] if sort_by in ["", k] else (SCOL[k] as Color).darkened(0.55))
		if not nar: b.draw_string(f, Vector2(x, h * 0.5 + 5), str(s), HORIZONTAL_ALIGNMENT_CENTER, w - 7, 13, Color(1, 1, 1, 0.95))
		x += w
	b.draw_string(f, Vector2(b.size.x - (46.0 if nar else 58.0), h * 0.5 + px * 0.4), str(R.total(n) if sort_by == "" else R.score(n, sort_by)), HORIZONTAL_ALIGNMENT_CENTER, 44, px + 3, Color(1.0, 0.86, 0.46))

func _show_race() -> void:
	for c in info.get_children(): c.queue_free()
	panel.visible = true
	detail_header.hide()
	var n := foe if foe != "" else nid
	var r: Dictionary = R.ruler(n)
	_txt(GameState.nation_name(n), 21 if nar else 27, Color(0.24, 0.12, 0.04), true)
	_txt(r.name + " · " + L.t("RACE_LEAN", {"f": L.t("RACE_F_" + str(r.lean).to_upper())}), 15 if nar else 17, Color(0.42, 0.29, 0.15))
	var t2 := R.target(n)
	_txt(L.t("RACE_NOW", {"tech": R.tech_name(t2), "n": R.days_left(n)}) if t2 != "" else L.t("RACE_DONE"), 15, Color(0.30, 0.36, 0.50))
	var rv := R.rival(n)
	if rv != "": _txt(L.t("GT_RIVAL", {"n": GameState.nation_name(rv), "a": R.total(n), "b": R.total(rv)}), 15, Color(0.60, 0.20, 0.10))
	for q in [["ally", "GT_ALLIES", Color(0.16, 0.42, 0.20)], ["pact", "GT_PACTS", Color(0.45, 0.32, 0.06)], ["war", "GT_WARS", Color(0.66, 0.12, 0.06)]]:
		var w: Array = GameState.Ties.with_(n, q[0])
		if not w.is_empty(): _txt(L.t(q[1], {"l": ", ".join(w.map(func(x): return GameState.nation_name(x)))}), 15, q[2])
	if n != nid:
		var D = GameState.Diplo
		_txt(L.t("GT_US", {"s": L.t("DP_" + str(D.status(D.power_nation(n))).to_upper()), "n": D.rep_of(n)}), 15, Color(0.30, 0.36, 0.50))
		if R.nation_of(GameState.port_id) == n:
			_act(L.t("DP_GIFT", {"n": D.GIFT}), "ink", D.gift_block(), func(): return D.gift())
	_act(L.t("DP_PASS", {"n": GameState.Diplo.PASS, "d": GameState.Diplo.PASS_DAYS}), "paper", GameState.Diplo.pass_block(), func(): return GameState.Diplo.buy_pass())
	_txt(L.t("RACE_N", {"n": R.count(n)}) + " · " + L.t("RACE_FIRSTS", {"n": R.firsts(n)}), 15, Color(0.36, 0.24, 0.12))
	_txt(L.t("RACE_POWER_TIP"), 13 if nar else 14, Color(0.50, 0.38, 0.24))
	_head("RACE_NEWS")
	var shown := 0
	for q in R.st().get("news", []):
		if shown >= 8: break
		var s := _news(q)
		if s == "": continue
		shown += 1
		var ago: int = GameState.day - int(q[0])
		_txt((L.t("RACE_TODAY") if ago <= 0 else L.t("RACE_DAY", {"n": ago})) + " — " + s, 14, Color(0.34, 0.24, 0.14))
	if shown == 0: _txt("—", 14, Color(0.5, 0.4, 0.3))

func _news(q: Array) -> String:
	var k := str(q[2])
	if k.begins_with("="): return L.t(k.substr(1).get_slice(":", 0), {"a": GameState.nation_name(q[1]), "b": GameState.nation_name(k.get_slice(":", 1))})
	if k == "*": return L.t("RACE_REIGN", {"nation": GameState.nation_name(q[1]), "name": R.ruler(q[1]).name, "f": L.t("RACE_F_" + str(R.ruler(q[1]).lean).to_upper())})
	if k.begins_with("!"):
		for e in R.events(): if e.id == k.substr(1): return str(e.title[0 if L.lang == "ko" else 1])
		return ""
	if k.begins_with("?"):
		var e: Dictionary = GameState.World.event(k.substr(1).get_slice(":", 0))
		return GameState.World.title(e, k.get_slice(":", 1)) if not e.is_empty() else ""
	return L.t("RACE_FIRST" if q[3] else "RACE_GOT", {"nation": GameState.nation_name(q[1]), "tech": R.tech_name(k)})
