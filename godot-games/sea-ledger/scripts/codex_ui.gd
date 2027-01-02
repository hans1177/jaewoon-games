extends Control
## 도감 = 진짜 책. 펼침면(왼쪽·오른쪽)을 그림으로 떠서, 넘길 때 종이가 휘고 뒷면이 비치고 그림자가 지게 그린다.
## 차례: 학문마다 [찾아보기 펼침면들] → [기록한 항목 펼침면들]. 못 찾은 항목은 이름 대신 "?"와 찾을 만한 항구 힌트만.
signal closed
const Explore = preload("res://scripts/explore.gd")
const PER := 9              # 한 쪽에 카드 아홉 장(3×3)
var spreads: Array = []     # {field, kind:"index"|"entry", items|id}
var at := 0
var book: Control
var live: Array = []        # 지금 보이는 두 쪽
var flip: Control
var tabs: Control
var field_button: Button
var foot: Label
var pw := 0.0
var ph := 0.0
var turning := false
var drag_x := 0.0
var _trade_read_id := ""
var _trade_sections: Array = []
var _trade_touch := 1.0


## Only the exact canonical card already linked by this public trade good.
static func trade_card_id(gid: String) -> String:
	var goods: Dictionary = GameState.data.get("Goods", {}).get(gid, {})
	var info: Dictionary = GameState.data.get("GoodsInfo", {}).get(gid, {})
	var id := str(goods.get("knowledgeId", ""))
	if id == "" or id != str(info.get("card", "")): return ""
	if not Explore.data().cards.has(id) and not Voyage.sea_data().get("cards", {}).has(id): return ""
	return id

func open_trade(gid: String, sections: Array = []) -> void:
	_trade_read_id = trade_card_id(gid)
	if _trade_read_id == "": return
	_trade_sections = sections.duplicate()
	open(_trade_read_id)

func open(id := "") -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vs := get_viewport_rect().size
	var trade := _trade_read_id != ""
	_trade_touch = UISkin.menu_touch_ratio()
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.035, 0.025, 0.93)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	ph = vs.y - 32.0 * _trade_touch
	pw = (vs.x - 132.0 * _trade_touch) * 0.5
	_plan()
	book = Control.new()
	book.position = Vector2(vs.x * 0.5 - pw, 8.0 * _trade_touch)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(book)
	var cover := Panel.new()   # 가죽 표지
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0.32, 0.14, 0.09)
	f.border_color = Color(0.80, 0.58, 0.24)
	f.set_border_width_all(3)
	f.set_corner_radius_all(12)
	f.shadow_color = Color(0, 0, 0, 0.6)
	f.shadow_size = 22
	cover.add_theme_stylebox_override("panel", f)
	cover.position = Vector2(-12, -9)
	cover.size = Vector2(pw * 2 + 24, ph + 18)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(cover)
	for i in 5:   # 쌓인 종이 두께
		var e := ColorRect.new()
		e.color = Color(0.90, 0.80, 0.60).darkened(0.06 * i)
		e.position = Vector2(-7 + i * 1.6, 3 + i)
		e.size = Vector2(pw * 2 + 14 - i * 3.2, ph - 4 - i)
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		book.add_child(e)
	if not trade:
		field_button = UISkin.button(str({"ko":"분류", "en":"Index", "ja":"分類", "zh_CN":"分类"}.get(L.lang, "Index")), "paper", Vector2(58, 44) * _trade_touch)
		field_button.name = "CodexFields"
		field_button.add_theme_font_size_override("font_size", ceili(14 * _trade_touch))
		field_button.tooltip_text = L.t("CX_TITLE")
		field_button.position = Vector2(4, 8) * _trade_touch
		field_button.pressed.connect(_select_field)
		add_child(field_button)
	foot = Label.new()
	foot.add_theme_font_size_override("font_size", ceili(13 * _trade_touch))
	foot.add_theme_color_override("font_color", Color(0.95, 0.85, 0.62))
	foot.position = Vector2(0, ph)
	foot.size = Vector2(pw * 2, 20 * _trade_touch)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.visible = true
	book.add_child(foot)
	flip = Control.new()
	flip.set_script(load("res://scripts/page_flip.gd"))
	flip.size = Vector2(pw * 2, ph)
	flip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := UISkin.button(L.t("CLOSE"), "paper", Vector2(58, 44) * _trade_touch)
	side.add_theme_font_size_override("font_size", ceili(14 * _trade_touch))
	side.name = "CodexClose"
	side.position = Vector2(vs.x - side.custom_minimum_size.x - 4 * _trade_touch, 8 * _trade_touch)
	side.pressed.connect(func(): closed.emit(); queue_free())
	add_child(side)
	for dir in [-1, 1]:   # 화면 양옆 가운데 화살표
		var a := UISkin.button("<" if dir < 0 else ">", "paper", Vector2(48, 64) * _trade_touch)
		a.name = "TradeCodexPrevious" if trade and dir < 0 else ("TradeCodexNext" if trade else ("CodexPrevious" if dir < 0 else "CodexNext"))
		a.add_theme_font_size_override("font_size", ceili(19 * _trade_touch))
		a.position = Vector2(6 * _trade_touch if dir < 0 else vs.x - 54 * _trade_touch, vs.y * 0.5 - 32 * _trade_touch)
		a.pressed.connect(func(): _goto(at + dir))
		add_child(a)
	at = 0
	if id != "":
		for i in spreads.size():
			if spreads[i].kind == "entry" and spreads[i].id == id:
				at = i
	_show()


## All existing disciplines on one screen, rather than a 22-row scrolling rail.
func _select_field() -> void:
	if is_instance_valid(tabs) or turning: return
	var vs := get_viewport_rect().size
	var t := _trade_touch
	tabs = Panel.new()
	tabs.name = "CodexFieldPicker"
	tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tabs.add_theme_stylebox_override("panel", UISkin.flat(Color(0.12, 0.08, 0.05), Color(0.72, 0.5, 0.23)))
	add_child(tabs)
	var close := UISkin.button(L.t("CLOSE"), "paper", Vector2(58, 44) * t)
	close.position = Vector2(vs.x - 62 * t, 4 * t)
	close.pressed.connect(_close_fields)
	tabs.add_child(close)
	var title := _lab(L.t("CX_TITLE"), ceili(22 * t), Color(0.98, 0.9, 0.68), true)
	title.position = Vector2(12, 8) * t
	title.size = Vector2(vs.x - 90 * t, 44 * t)
	tabs.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.position = Vector2(12, 54) * t
	grid.size = vs - Vector2(24, 66) * t
	grid.add_theme_constant_override("h_separation", ceili(6 * t))
	grid.add_theme_constant_override("v_separation", ceili(3 * t))
	tabs.add_child(grid)
	var h := (grid.size.y - 15 * t) / 6.0
	for fd in _fields():
		var b := UISkin.button(L.t("FIELD_" + fd.to_upper()), "ink" if str(spreads[at].field) == str(fd) else "paper", Vector2(0, h))
		b.name = "Field_" + fd
		b.icon = UISkin.icon(Explore.FIELD[fd][0])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", ceili(20 * t))
		b.add_theme_font_size_override("font_size", ceili(14 * t))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_close_fields()
			_jump(_first_of(fd)))
		grid.add_child(b)

func _close_fields() -> void:
	if is_instance_valid(tabs): tabs.queue_free()
	tabs = null


func _fields() -> Array:
	return Explore.FIELD.keys()


func _plan() -> void:
	if _trade_read_id != "":
		var fd := str(GameState.card_def(_trade_read_id).get("field", ""))
		spreads = [{"field": fd, "kind": "entry", "id": _trade_read_id}]
		var pg := _wiki_pages(_trade_read_id)
		for k in range(0, pg.size(), 2): spreads.append({"field": fd, "kind": "wiki", "id": _trade_read_id, "pages": pg.slice(k, k + 2)})
		return
	var by := {}
	var all := {}
	for src in [Explore.data().cards, Voyage.sea_data().get("cards", {})]:
		for id in src:
			all[id] = src[id]
	for id in all:
		var fd := str(all[id].field)
		if not by.has(fd):
			by[fd] = []
		by[fd].append(id)
	spreads = []
	for fd in _fields():
		var ids: Array = by.get(fd, [])
		ids.sort_custom(func(a, b): return str(all[a].name) < str(all[b].name))
		var i := 0
		while i < ids.size():
			spreads.append({"field": fd, "kind": "index", "items": ids.slice(i, i + PER * 2), "ids": ids, "first": i == 0})
			i += PER * 2
		for id in ids:
			if GameState.discovered.has(id) or id == _trade_read_id:
				spreads.append({"field": fd, "kind": "entry", "id": id})
				var pg := _wiki_pages(str(id))
				for k in range(0, pg.size(), 2): spreads.append({"field": fd, "kind": "wiki", "id": id, "pages": pg.slice(k, k + 2)})


## 백과 해설(원판 로블록스 백과: tools/export_wiki.luau → data/wiki.json). 종이에 들어가는 만큼씩 쪽을 나눈다
static var _wiki := {}
static func wiki(id: String) -> Dictionary:
	if L.lang != "ko": return {}   # 원판 글이 한국어뿐이다
	if _wiki.is_empty(): _wiki = JSON.parse_string(FileAccess.get_file_as_string("res://data/wiki.json"))
	return _wiki.get(id, {})

func _wiki_pages(id: String) -> Array:   # [[[머리말, 글]…]…]
	var w := wiki(id)
	var trade := id == _trade_read_id

	var mg := 14.0 * _trade_touch
	var f := get_theme_default_font()
	var fs := ceili(17 * _trade_touch)
	var wide := pw - mg * 2
	var room := ph - mg * 1.6 - 50.0 * _trade_touch
	var out: Array = [[]]
	var used := 0.0
	var l: Array = (w.get("p", []) as Array).duplicate()
	var summary := str(w.get("s", ""))
	if summary != "" and summary != "<null>" and summary != GameState.card_desc(id) and not l.any(func(q): return str(q[1]) == summary): l.push_front(["", summary])
	if trade:
		for body in _trade_sections:
			if not l.any(func(q): return str(q[1]) == str(body)): l.append(["", str(body)])
	if not trade:
		var origin: Dictionary = GameState.card_origins.get(id, {})
		var why := Explore.why(id, origin)
		if why != "": l.push_front([L.t("RW_WHY"), why])
		if not origin.is_empty():
			l.append(["", L.t("CX_DATE", {"year": 1517 + int(floor(float(origin.get("day", 0)) / 365.0)), "port": GameState.port_name(str(origin.get("portId", "")))})])
		var credit := _credit(id)
		if credit != "": l.append(["", credit])
	if w.has("facts"): l.append(["한눈에", "\n".join((w.facts as Array).map(func(q): return "· " + " — ".join(q)))])
	if w.has("src"): l.append(["", "출처: " + str(w.src)])
	for q in l:
		var left := str(q[1])
		var head := str(q[0])
		while left != "":
			var hh := (30.0 * _trade_touch) if head != "" else 0.0
			var tall := func(t: String) -> float: return f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, wide, fs).y * 1.12 + hh + (10.0 * _trade_touch)
			if used + tall.call(left) <= room:
				out[-1].append([head, left])
				used += tall.call(left)
				break
			var got := ""   # 문장 단위로 자른다
			for bit in left.split(". "):
				var nx := got + bit + (". " if not left.ends_with(got + bit) else "")
				if used + tall.call(nx) > room: break
				got = nx
			if got != "" and got.length() < left.length():
				out[-1].append([head, got])
				left = left.substr(got.length())
				head = ""
			elif used == 0.0:
				# Exact article mode never clips an oversized unbroken sentence.
				var lo := 1
				var hi := left.length()
				while lo < hi:
					var mid := int(ceil(float(lo + hi) * 0.5))
					if tall.call(left.substr(0, mid)) <= room: lo = mid
					else: hi = mid - 1
				out[-1].append([head, left.substr(0, lo)])
				left = left.substr(lo)
				head = ""
			out.append([])
			used = 0.0
	return out.filter(func(x): return not x.is_empty())


func _first_of(fd: String) -> int:
	for i in spreads.size():
		if spreads[i].field == fd:
			return i
	return 0


func _lab(s: String, px: int, c := Color(0.20, 0.12, 0.05), title := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title and L.title_font:
		l.add_theme_font_override("font", L.title_font)
	return l


## 한 쪽을 만든다(side 0 왼쪽·1 오른쪽)
func _page(n: int, side: int) -> Control:
	var nar := ph < 420.0
	var trade := _trade_read_id != ""
	var p := Control.new()
	p.size = Vector2(pw, ph)
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/page_paper.gdshader")
	m.set_shader_parameter("side", float(side))
	bg.material = m
	p.add_child(bg)
	var mg := 14.0 * _trade_touch
	var v := VBoxContainer.new()
	v.position = Vector2(mg, mg * 0.8)
	v.size = Vector2(pw - mg * 2, ph - mg * 1.6)
	v.add_theme_constant_override("separation", ceili(4 * _trade_touch))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	if n < 0 or n >= spreads.size():
		return p
	var s: Dictionary = spreads[n]
	var brown := Color(0.50, 0.28, 0.10)
	if s.kind == "index":
		var items: Array = (s.items as Array).slice(side * PER, side * PER + PER)
		if side == 0:
			var h := UISkin.pair(Explore.FIELD[s.field][0], 24 if nar else 40)
			var hl: Label = h.get_node("V")
			hl.text = L.t("FIELD_" + str(s.field).to_upper())
			hl.add_theme_color_override("font_color", brown)
			hl.add_theme_font_size_override("font_size", 19 if nar else 34)
			if L.title_font:
				hl.add_theme_font_override("font", L.title_font)
			v.add_child(h)
			var got := (s.ids as Array).filter(func(x): return GameState.discovered.has(x)).size()
			v.add_child(_lab(L.t("CX_COUNT", {"n": got, "all": s.ids.size()}), 12 if nar else 17, brown))
		var gr := GridContainer.new()   # 글 목록 대신 카드 그림(오너 2026-12-27 22:53 "카드 목록도 시각화")
		gr.columns = 3
		for q in ["h_separation", "v_separation"]: gr.add_theme_constant_override(q, 5 if nar else 12)
		gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(gr)
		var gapx := 5.0 if nar else 12.0
		var tw := (pw - mg * 2 - gapx * 2) / 3.0
		var th := (ph - mg * 1.6 - (52.0 if nar else 92.0) - gapx * 2) / 3.0
		for id in items: gr.add_child(_thumb(str(id), Vector2(tw, th), nar))
	elif s.kind == "wiki":
		var id := str(s.id)
		var hd := HBoxContainer.new()
		v.add_child(hd)
		hd.add_child(_lab(GameState.card_name(id) if side == 0 else L.t("CX_WIKI"), ceili(20 * _trade_touch), brown, true))
		hd.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if side < (s.pages as Array).size():
			for q in s.pages[side]:
				if q[0] != "": v.add_child(_lab(str(q[0]), ceili(20 * _trade_touch), Color(0.30, 0.15, 0.04), true))
				v.add_child(_lab(str(q[1]), ceili(17 * _trade_touch), Color(0.20, 0.12, 0.05) if not str(q[1]).begins_with("출처") else Color(0.50, 0.40, 0.28)))
	else:
		var id := str(s.id)
		var c: Dictionary = GameState.card_def(id)
		if side == 0:   # 그림 쪽
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			var ic := TextureRect.new()
			ic.texture = Explore.art(id)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			ic.name = "TradeCodexArt" if trade else "CardArt"
			ic.custom_minimum_size = Vector2(0, ph * (0.72 if trade or (ic.texture != null and ic.texture.resource_path.contains("/cards/")) else 0.42))
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(ic)
			var nm := _lab(GameState.card_name(id), ceili(24 * _trade_touch), Color(0.24, 0.12, 0.04), true)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(nm)
			var rk := ["Common", "Uncommon", "Rare", "Epic", "Legendary"].find(str(c.rarity))
			var rl := _lab("★".repeat(rk + 1) + "  " + GameState.rarity_name(str(c.rarity)), ceili(15 * _trade_touch), [Color(0.48, 0.40, 0.28), Color(0.20, 0.45, 0.20), Color(0.14, 0.34, 0.66), Color(0.46, 0.18, 0.60), Color(0.72, 0.42, 0.04)][maxi(rk, 0)], true)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(rl)
		else:
			v.add_child(_lab(L.t("FIELD_" + str(s.field).to_upper()), ceili(18 * _trade_touch), brown, true))
			var description := _lab(GameState.card_desc(id), ceili(19 * _trade_touch))
			description.name = "TradeCodexDescription" if trade else "CardDescription"
			v.add_child(description)
			if id == _trade_read_id and not GameState.discovered.has(id):
				v.add_child(_lab(L.t("KRP_FIND", {"name": GameState.card_name(id)}), ceili(13 * _trade_touch) if trade else (12 if nar else 16), brown))
			var wk := wiki(id)
			if wk.has("latin"): v.add_child(_lab(str(wk.latin), 12 if nar else 18, brown))
			if trade:
				var o: Dictionary = GameState.card_origins.get(id, {})
				var why := Explore.why(id, o)
				if why != "":
					v.add_child(HSeparator.new())
					v.add_child(_lab(L.t("RW_WHY"), 12 if nar else 17, brown, true))
					v.add_child(_lab(why, 13 if nar else 20))
				if not o.is_empty():
					v.add_child(_lab(L.t("CX_DATE", {"year": 1517 + int(floor(float(o.get("day", 0)) / 365.0)), "port": GameState.port_name(str(o.get("portId", "")))}), 12 if nar else 16, brown))
				var cr := _credit(id)
				if cr != "":
					v.add_child(_lab(cr, 10 if nar else 13, Color(0.50, 0.40, 0.28)))
	return p


func _show() -> void:
	for p in live:
		p.queue_free()
	live = []
	for side in 2:
		var p := _page(at, side)
		p.position = Vector2(pw * side, 0)
		book.add_child(p)
		live.append(p)
	foot.text = L.t("CX_TITLE") + "   ·   " + L.t("CX_PAGE", {"a": at * 2 + 1, "b": spreads.size() * 2})


## 쪽을 그림으로 뜬다(넘기는 종이의 앞뒤)
func _snap(p: Control) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(int(pw), int(ph))
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	vp.add_child(p)
	p.position = Vector2.ZERO
	await RenderingServer.frame_post_draw
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
	return tex


## Direct index navigation: keep the page-turn animation for adjacent pages,
## but jump directly when a player chooses an exact card or discipline.
func _jump(n: int) -> void:
	if turning: return
	at = clampi(n, 0, maxi(0, spreads.size() - 1))
	_show()


func _goto(n: int) -> void:
	n = clampi(n, 0, spreads.size() - 1)
	if n == at or turning:
		return
	turning = true
	var fwd := n > at
	var old := at
	var front: Texture2D = await _snap(_page(old, 1 if fwd else 0))    # 들리는 쪽
	var behind: Texture2D = await _snap(_page(n, 0 if fwd else 1))     # 그 뒷면 = 새 펼침면의 반대쪽
	at = n
	# 넘어가는 동안: 한쪽은 이미 새 쪽(종이 밑에서 드러남), 반대쪽은 아직 옛 쪽
	var keep: Control = live[0 if fwd else 1]
	live[1 if fwd else 0].queue_free()
	var under := _page(n, 1 if fwd else 0)
	under.position = Vector2(pw if fwd else 0.0, 0)
	book.add_child(under)
	live = [keep, under] if fwd else [under, keep]
	if flip.get_parent():
		flip.get_parent().remove_child(flip)
	book.add_child(flip)
	var many := clampi(int(absf(n - old) / 6.0), 0, 4)   # 멀리 가면 여러 장이 촤르륵
	var sfx := get_node_or_null("/root/Sfx")
	for i in many + 1:
		if sfx:
			sfx.play("paper", -4.0, randf_range(0.9, 1.2))
		flip.start(front if i == 0 else behind, behind, fwd, pw)
		var tw := create_tween()
		tw.tween_property(flip, "turn", 1.0, 0.62 if many == 0 else (0.16 if i < many else 0.5)).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
	flip.stop()
	_show()
	turning = false


func _gui_input(e: InputEvent) -> void:   # 옆으로 밀어서 넘기기
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag_x = e.position.x
		elif absf(e.position.x - drag_x) > 60.0:
			_goto(at + (1 if e.position.x < drag_x else -1))


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if is_instance_valid(tabs):
			_close_fields()
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
		return
	if is_instance_valid(tabs): return
	if e.is_pressed():
		if e.is_action("ui_right"):
			_goto(at + 1)
		elif e.is_action("ui_left"):
			_goto(at - 1)


## 공개 허가 그림의 작가·허가 표기(CC BY 는 표기가 조건)
static var _cr: Dictionary = {}
static func _credit(id: String) -> String:
	if _cr.is_empty():
		var f := FileAccess.open("res://data/card_credits.json", FileAccess.READ)
		_cr = JSON.parse_string(f.get_as_text()) if f else {"-": {}}
	var c: Dictionary = _cr.get(id, {})
	return "%s (%s)" % [str(c.by), str(c.license)] if not c.is_empty() else ""


## 카드 한 장(작게): 찾은 것은 원화와 이름·별, 못 찾은 것은 뒷면과 물음표
func _thumb(id: String, sz: Vector2, nar: bool) -> Control:
	var known: bool = GameState.discovered.has(id)
	var b := Button.new()
	b.custom_minimum_size = sz
	b.clip_contents = true
	b.focus_mode = Control.FOCUS_NONE
	var rk := maxi(0, ["Common", "Uncommon", "Rare", "Epic", "Legendary"].find(str(GameState.card_def(id).get("rarity", "Common"))))
	var edge: Color = [Color(0.55, 0.42, 0.26), Color(0.30, 0.55, 0.28), Color(0.22, 0.42, 0.74), Color(0.55, 0.28, 0.72), Color(0.92, 0.66, 0.18)][rk]
	for st in ["normal", "hover", "pressed", "focus"]:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(0.98, 0.94, 0.82) if known else Color(0.42, 0.32, 0.22, 0.55)
		f.border_color = edge if known else Color(0.45, 0.34, 0.22, 0.7)
		f.set_border_width_all((2 if nar else 3) if known else 1)
		f.set_corner_radius_all(5 if nar else 8)
		b.add_theme_stylebox_override(st, f)
	var nh := 17.0 if nar else 46.0
	var im := TextureRect.new()
	im.texture = Explore.art(id) if known else load("res://assets/tablegame/back_%s.webp" % load("res://scripts/album.gd").back())
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if not known or im.texture.resource_path.contains("/cards/") else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.position = Vector2(3, 3)
	im.size = Vector2(sz.x - 6, sz.y - 6 - (nh + 3.0 if known else 0.0))
	im.clip_contents = true
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not known: im.modulate = Color(0.55, 0.50, 0.46, 0.55)
	b.add_child(im)
	var t := _lab(GameState.card_name(id) + ("" if nar else "\n" + "★".repeat(rk + 1)) if known else "?", (9 if nar else 14) if known else (20 if nar else 38), Color(0.24, 0.12, 0.04) if known else Color(1.0, 0.92, 0.74, 0.85), true)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.clip_text = true
	t.add_theme_constant_override("line_spacing", -3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.position = Vector2(2, sz.y - nh - (6 if nar else 3)) if known else Vector2.ZERO
	t.size = Vector2(sz.x - 4, nh) if known else sz
	b.add_child(t)
	if known: b.pressed.connect(func():
		for i in spreads.size():
			if spreads[i].kind == "entry" and spreads[i].id == id: _jump(i))
	else:
		var w := Explore.where(id)
		var hint := L.t("CX_HINT", {"port": GameState.port_name(str(w.port))}) if not w.is_empty() else L.t("CX_HINT_SEA")
		b.pressed.connect(func():
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.add_theme_font_size_override("font_size", 10 if nar else 16)
			t.text = hint)
	return b
