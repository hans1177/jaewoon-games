extends Control
const Explore = preload("res://scripts/explore.gd")
const Quests = preload("res://scripts/quests.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const MarineSpecialty = preload("res://scripts/marine_specialty.gd")
## 교역소 창(S2 디자인판). 로블록스판 UI 원화를 그대로 쓴다: 장정 테두리(ui_frame_book), 교역 배너(ui_strip_trade),
## 양피지 줄, 금박(사기)·남색(팔기)·종이(닫기) 버튼, 상품 아이콘. 4개 언어(L.t).
## 터치 우선: 줄 높이 72px, 버튼 최소 58px. 닫기는 오른쪽 위(하단 고정 버튼 없음).

signal closed
signal captain_look
signal harbor_growth(pid: String, before: int, after: int)
var wardrobe_router: Control
var wardrobe_docked: Callable
var quay_offer:Callable
var quay_open:Callable

var port_id := ""
var list: VBoxContainer
var scroll: ScrollContainer
var header: Label
var msg: Label
# 탭 3개(오너 2026-12-26 "버튼 쓸데없이 많이… 직관 버튼"): 교역 · 조선소 · 항구.
# 시설 버튼을 한 줄에 늘어놓지 않고, 탭 안에서 시설마다 카드(제목·지금 상태·할 일 버튼 하나)로 보여 준다.
var tab := "goods"
var tab_btns := {}
var title: Label
var head_box: Control
var chips: HBoxContainer   # fixed one-row status and unique global actions
var item_menu: Button
var settings_menu: Button
var panel_box: PanelContainer
var dim: ColorRect
var banner: TextureRect
var close_btn: Button

const INK := Color(0.20, 0.12, 0.05)
const INK_SOFT := Color(0.38, 0.27, 0.15)

func _ready() -> void:
	if is_instance_valid(wardrobe_router): wardrobe_router.availability_changed.connect(refresh)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	dim = ColorRect.new()
	dim.color = Color(0.05, 0.035, 0.02, 1.0)  # 전체 창: 바탕을 완전히 가린다
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel_box = panel
	panel.anchor_left = 0.1
	panel.anchor_right = 0.9
	panel.anchor_top = 0.05
	panel.anchor_bottom = 0.95
	panel.add_theme_stylebox_override("panel", UISkin.page() if UISkin.small() else UISkin.box("ui_frame_book.png", 90, 34))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var head := Control.new()
	head_box = head
	head.custom_minimum_size = Vector2(0, 92)
	head.clip_contents = true
	col.add_child(head)
	banner = TextureRect.new()
	banner.texture = UISkin.tex("strip_trade.jpg")
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.add_child(banner)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.02, 0.38)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.add_child(shade)
	title = Label.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.offset_left = 18
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	title.add_theme_constant_override("outline_size", 8)
	head.add_child(title)
	close_btn = UISkin.button("", "paper", Vector2(120, 64))
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.anchor_top = 0.5
	close_btn.anchor_bottom = 0.5
	close_btn.offset_left = -136
	close_btn.offset_right = -14
	close_btn.offset_top = -32
	close_btn.offset_bottom = 32
	close_btn.pressed.connect(_shut)
	head.add_child(close_btn)
	header = _label("", 19, INK)
	header.visible = false
	col.add_child(header)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 5)
	col.add_child(chips)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	col.add_child(tabs)
	for spec in [["goods", "TAB_GOODS"], ["quest", "TAB_QUEST"], ["people", "TAB_PEOPLE"], ["explore", "TAB_EXPLORE"], ["life", "TAB_LIFE"], ["yard", "TAB_YARD"], ["port", "TAB_PORT"], ["talk", "TAB_TALK"]]:
		var tb := UISkin.button("", "paper", Vector2(100, 54))
		tb.add_theme_font_size_override("font_size", 16)
		tb.add_theme_constant_override("icon_max_width", 30)
		tb.clip_text = true
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.set_meta("key", spec[1])
		tb.icon = UISkin.icon({"goods": "trade", "quest": "quest", "people": "crew", "explore": "find", "life": "food", "yard": "ship", "port": "port", "talk": "talk"}[spec[0]])
		tb.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.pressed.connect(func():
			tab = spec[0]
			msg.text = ""
			refresh()
			scroll.scroll_vertical = 0)
		tabs.add_child(tb)
		tab_btns[spec[0]] = tb
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	msg = _label("", 18, Color(0.58, 0.12, 0.06))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(msg)
	_frame_up(col, panel)
	L.changed.connect(refresh)

# ---------- 공통 메뉴 틀(PC): 큰 갈래 7 → 작은 탭 → 목록 · 장면 · 설명 (오너 2026-12-27 배치 시안) ----------
var fr: Control
var guide_header: Control    # 교역의 사고팔기 옆 한 줄 길잡이
var sub_view: Control   # 우편함·발전 나무·화첩
var items: Array = []                # 이번 화면의 카드들 [{head, body, buttons, art}]
var picked := {}                     # 탭 → 고른 카드 이름
const CAT_OF := {"goods": "trade", "quest": "story", "people": "story", "explore": "quest", "life": "life", "yard": "ship", "refit": "ship", "fleet": "ship", "ships": "ship", "port": "port", "facilities": "port", "visits": "port", "talk": "port", "book": "book"}
const SUBS := {"trade": [["goods", "SUB_TRADE"]], "story": [["quest", "TAB_QUEST"], ["mail", "SUB_MAIL"], ["people", "TAB_PEOPLE"]], "quest": [["explore", "TAB_EXPLORE"]], "life": [["life", "TAB_LIFE"]], "ship": [["yard", "SUB_YARD_MAINT"], ["refit", "SUB_REFIT"], ["fleet", "SUB_FLEET"], ["ships", "SUB_SHIPS"]], "port": [["port", "TAB_PORT"], ["facilities", "SUB_FACILITIES"], ["visits", "SUB_VISITS"], ["talk", "TAB_TALK"]], "book": [["book", "CAT_BOOK"], ["asset_review", "SUB_ASSET_REVIEW"], ["tree", "SUB_TREE"], ["album", "SUB_ALBUM"]]}

func _frame_up(col: Control, panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	fr = load("res://scripts/menu_frame.gd").new()
	panel.add_child(fr)
	for n in [title, close_btn]:
		n.get_parent().remove_child(n)
		fr.add_child(n)
	# One fixed row: the selected category remains on the left rail.
	chips.get_parent().remove_child(chips)
	chips.name = "HeaderStatus"
	fr.add_child(chips)
	title.hide() # selected category is already identified by the highlighted rail
	item_menu = UISkin.button("", "ink", Vector2(90, 44))
	item_menu.name = "PersonalItemsMenu"
	item_menu.icon = UISkin.icon("personal_items")
	item_menu.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	item_menu.add_theme_font_size_override("font_size", 14)
	item_menu.pressed.connect(func():
		if not is_instance_valid(sub_view) or sub_view.is_queued_for_deletion(): _personal_items())
	chips.add_child(item_menu)
	settings_menu = UISkin.button("", "gold", Vector2(68, 44))
	settings_menu.name = "GlobalSettingsMenu"
	settings_menu.add_theme_font_size_override("font_size", 14)
	settings_menu.pressed.connect(get_tree().current_scene.open_graphics)
	chips.add_child(settings_menu)
	close_btn.get_parent().remove_child(close_btn)
	chips.add_child(close_btn)
	fr.resized.connect(_layout_global_header)
	scroll.get_parent().remove_child(scroll)
	fr.book.get_node("Page").add_child(scroll)
	fr.book.get_node("Page").move_child(scroll, 0)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	fr.turn.connect(_turn)
	fr.popped_off.connect(func():
		if tab == "goods" and fr.product_pop:
			sel_gid = ""
			fr.clear_side()
			msg.show()
			refresh.call_deferred())
	msg.get_parent().remove_child(msg)
	fr.acts.get_parent().add_child(msg)
	fr.acts.get_parent().move_child(msg, 1)
	col.visible = false
	fr.cat.connect(func(id): _go_tab(str(SUBS[id][0][0])))
	fr.sub.connect(_go_tab)

## Direct career guidance opens existing actions, never plays the minigame,
## reports, publishes, or docks on the player's behalf.
func can_open_marine_specialty(action: String) -> bool:
	if not visible or port_id != GameState.port_id or not is_instance_valid(panel_box) or not panel_box.visible: return false
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion(): return false
	if is_instance_valid(room) and not room.is_queued_for_deletion(): return false
	if is_instance_valid(_table_session) and not _table_session.is_queued_for_deletion(): return false
	match action:
		"fish": return not Life.here().is_empty()
		"report": return GameState.has_scholar(port_id)
		"academy": return GameState.Race.live and GameState.has_scholar(port_id) and GameState.Academy.scholars(port_id).any(func(s): return (s.disc as Array).has("zoology"))
		"tree": return true
	return false

func open_marine_specialty(action: String) -> bool:
	if not can_open_marine_specialty(action): return false
	match action:
		"fish":
			life_focus = ""
			page["life"] = 0
			picked["life"] = L.t("LF_FISH") + " · " + str(Life.here().sea)
			_go_tab("life")
			if _narrow() and fr: fr.show_pop.call_deferred(true)
		"report": _focus_facility(L.t("KN_CARD"))
		"academy": _scholar_academy()
		"tree": _open_tree()
	return true

func _go_tab(t: String) -> void:
	if t == "mail":
		open_post()
		return
	if t == "asset_review":
		_open_asset_review()
		return
	if t == "album":
		_open_album()
		return
	if t == "tree":
		_open_tree()
		return
	tab = t
	if t in ["refit", "fleet", "ships", "facilities", "visits"]:
		page[t] = 0
		picked.erase(t)
		page.erase("go")
	msg.text = ""
	refresh()
	scroll.scroll_vertical = 0

func _frame_fill() -> void:   # 고른 카드를 가운데와 오른쪽에 펼친다
	var c: String = CAT_OF.get(tab, "trade")
	fr.unread = GameState.Post.fresh_count() > 0
	fr.set_cat(c, (SUBS[c] as Array).map(func(q): return [q[0], L.t(q[1]), GameState.Post.fresh_count() if q[0] == "mail" else 0]), tab)
	if tab == "goods" and is_instance_valid(guide_header):
		fr.subs.add_child(guide_header)
		fr.subs.set_deferred("size", Vector2(fr.book.size.x, 52 if _narrow() else 36))
	else:
		fr.subs.reset_size.call_deferred()
	title.text = L.t({"trade": "CAT_TRADE", "story": "CAT_STORY", "quest": "CAT_ADVENTURE", "life": "CAT_LIFE", "ship": "CAT_SHIP", "port": "CAT_PORT", "book": "CAT_BOOK"}[c])
	fr.place.text = GameState.nation_name(GameState.nation_id) + " · " + GameState.port_name(port_id)
	_layout_global_header()
	if tab == "goods": return
	msg.show()
	fr.clear_side()
	if items.is_empty(): return
	var it: Dictionary = items[0]
	for q in items: if q.head == picked.get(tab, ""): it = q
	_side_fill(it)

func _layout_global_header() -> void:
	if not is_instance_valid(fr) or not is_instance_valid(chips): return
	var nar := _narrow()
	var touch := UISkin.menu_touch_ratio() if nar else 1.0
	var header_h: float = fr.top.size.y
	var h: float = 44.0 * touch if nar else 52.0
	var y := maxf(0.0, (header_h - h) * 0.5)
	var status_left := 148.0 * touch if nar else 220.0
	fr.place.clip_text = true
	fr.place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fr.place.tooltip_text = fr.place.text
	fr.place.size.x = maxf(1.0, status_left - fr.place.position.x - 6.0)
	chips.position = Vector2(status_left, y)
	chips.add_theme_constant_override("separation", ceili(3.0 * touch))
	chips.size = Vector2(maxf(1.0, fr.size.x - status_left - 6.0 * touch), h)
	for bt in [item_menu, settings_menu, close_btn]:
		UISkin.menu_button_skin(bt, "ink", 4, 3)
		bt.expand_icon = true
		bt.clip_text = true
		bt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bt.add_theme_font_size_override("font_size", ceili((13.0 if nar else 16.0) * touch))
		bt.add_theme_constant_override("icon_max_width", ceili(22.0 * touch))
		bt.custom_minimum_size = Vector2(44.0 * touch, h)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.size_flags_stretch_ratio = 0.65 if nar else 0.82
	item_menu.text = "" if nar else L.t("PI_MENU")
	item_menu.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if nar else HORIZONTAL_ALIGNMENT_LEFT
	item_menu.tooltip_text = L.t("PI_TITLE")
	settings_menu.text = L.t("TITLE_SETTINGS")
	settings_menu.tooltip_text = settings_menu.text
	settings_menu.custom_minimum_size.x = 72.0 * touch if nar else 88.0
	close_btn.text = L.t("RM_HOME") if _home_return else ("" if nar else L.t("CLOSE"))
	close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if nar else HORIZONTAL_ALIGNMENT_LEFT
	close_btn.tooltip_text = L.t("RM_HOME") if _home_return else L.t("CLOSE")
	close_btn.icon = UISkin.icon("close")
	for pc in chips.get_children():
		if not pc.has_meta("status_key"): continue
		var sb := UISkin.menu_surface("navy", "normal", ceili(4.0 * touch), ceili(2.0 * touch))
		if bool(pc.get_meta("warn", false)): sb.bg_color = Color(0.42, 0.11, 0.08)
		pc.add_theme_stylebox_override("panel", sb)
		pc.custom_minimum_size = Vector2(44.0 * touch, h)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: BoxContainer = pc.get_node("Row")
		if str(pc.get_meta("status_key")) == "ship":
			row.add_theme_constant_override("separation", ceili(3.0 * touch))
			pc.custom_minimum_size.x = (138.0 * touch if nar else 224.0)
			pc.size_flags_stretch_ratio = 2.5
			for segment in row.get_children(): _layout_status_segment(segment, nar, touch)
		else:
			_layout_status_segment(row, nar, touch)
			pc.custom_minimum_size.x = (65.0 * touch if nar else 95.0)
			pc.size_flags_stretch_ratio = 1.0
	chips.reset_size()
	chips.size = Vector2(maxf(1.0, fr.size.x - status_left - 6.0 * touch), h)


func _layout_status_segment(row: BoxContainer, nar: bool, touch: float) -> void:
	row.add_theme_constant_override("separation", 0 if nar else 3)
	var icon: TextureRect = row.get_node("Icon")
	icon.custom_minimum_size = Vector2.ONE * (18.0 * touch if nar else 24.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if nar else Control.SIZE_FILL
	var val: Label = row.get_node("V")
	val.clip_text = true
	val.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if nar else HORIZONTAL_ALIGNMENT_LEFT
	val.add_theme_font_size_override("font_size", ceili((13.0 if nar else 16.0) * touch))


func _side_fill(it: Dictionary) -> void:
	var nar := _narrow()
	if not nar: fr.stage(it.art)
	var h := _label(it.head, 17 if nar else 25, INK)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if L.title_font: h.add_theme_font_override("font", L.title_font)
	if nar and it.art:   # 전화기: 그림을 이름 옆에
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 10)
		fr.info.add_child(hr)
		var t: TextureRect = fr._pic(it.art, TextureRect.STRETCH_KEEP_ASPECT_COVERED if str(it.art.resource_path).contains("portraits") else TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		t.custom_minimum_size = Vector2(76, 76)
		t.clip_contents = true
		hr.add_child(t)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(h)
	else: fr.info.add_child(h)
	fr.info.add_child(HSeparator.new())
	if not (it.facts as Array).is_empty(): fr.info.add_child(UISkin.facts(it.facts))
	if it.body != "":
		var long: int = str(it.body).length()
		var b := _label(it.body, (14 if long < 130 else (12 if long < 240 else 11)) if nar else (17 if long < 420 else 15), INK_SOFT)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_constant_override("line_spacing", 1 if nar else 6)
		fr.info.add_child(b)
	for bt in it.buttons:
		if bt.get_parent(): bt.get_parent().remove_child(bt)
		bt.custom_minimum_size = Vector2(0, (52 if tab in ["yard", "refit", "fleet", "ships", "port", "facilities", "visits"] or bt.has_meta("cook_lab_open") else 44) if nar else 58)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.add_theme_font_size_override("font_size", 15 if nar else 19)
		if nar and tab in ["yard", "refit", "fleet", "ships", "port", "facilities", "visits"]:
			bt.clip_text = true
			bt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if nar:   # 전화기: 두 개씩 나란히
			var ln: Node = fr.acts.get_child(fr.acts.get_child_count() - 1) if fr.acts.get_child_count() > 0 else null
			if ln == null or ln.is_queued_for_deletion() or ln.get_child_count() >= 2:
				ln = HBoxContainer.new()
				fr.acts.add_child(ln)
			ln.add_child(bt)
		else: fr.acts.add_child(bt)

## 목록 한 줄: 그림·이름·첫 줄. 누르면 오른쪽에 펼쳐진다
func _entry(it: Dictionary, strip: Color) -> void:
	var on: bool = picked.get(tab, "") == it.head or (not items.any(func(q): return q.head == picked.get(tab, "")) and items[0] == it)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 100)
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("item", it.head)
	for st in ["normal", "hover", "pressed", "focus"]:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(1.0, 0.965, 0.86) if on else (Color(1.0, 0.95, 0.82, 0.9) if st == "hover" else Color(0.985, 0.935, 0.80, 0.75))
		f.border_color = Color(0.80, 0.52, 0.16) if on else Color(0.74, 0.60, 0.38)
		f.set_border_width_all(3 if on else 1)
		f.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, f)
	b.pressed.connect(func():
		if tab == "book":
			it.buttons[0].pressed.emit()
			return
		picked[tab] = it.head
		Sfx.play("paper", -10.0)
		if _narrow(): fr.show_pop.call_deferred(true)
		refresh())
	var nar := _narrow()
	var v := VBoxContainer.new()   # 위 = 큰 그림, 아래 = 이름. 읽지 않아도 무엇인지 보이게
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for m in [[SIDE_LEFT, 5], [SIDE_TOP, 5], [SIDE_RIGHT, -5], [SIDE_BOTTOM, -4]]: v.set_offset(m[0], m[1])
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var im := TextureRect.new()
	im.texture = it.art
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var face: bool = it.art != null and (str(it.art.resource_path).contains("portraits") or str(it.art.resource_path).contains("/cards/"))
	if face and str(it.art.resource_path).contains("portraits"):   # 넓은 칸에서 머리가 잘리지 않게 얼굴 쪽을 쓴다
		var at_ := AtlasTexture.new()
		at_.atlas = it.art
		var tw := float(it.art.get_width())
		at_.region = Rect2(0, 0, tw, minf(it.art.get_height(), tw * 0.72))
		im.texture = at_
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if face else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.size_flags_vertical = Control.SIZE_EXPAND_FILL
	im.clip_contents = true
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if it.art and str(it.art.resource_path).ends_with(".svg"): im.modulate = Color(0.48, 0.30, 0.13)
	v.add_child(im)
	var l := _label(it.head, 12 if nar else 15, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(0, 36 if nar else 46)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if L.title_font: l.add_theme_font_override("font", L.title_font)
	v.add_child(l)
	if (it.buttons as Array).any(func(x): return not x.disabled) or strip.a > 0.0:   # 지금 할 수 있는 일이 있으면 금빛 점
		var can: bool = (it.buttons as Array).any(func(x): return not x.disabled)
		var dot := Control.new()
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.draw.connect(func():
			dot.draw_circle(Vector2(-11, 11), 6.0, Color(0.30, 0.17, 0.05))
			dot.draw_circle(Vector2(-11, 11), 4.6, Color(1.0, 0.72, 0.20) if can else Color(0.66, 0.54, 0.38)))
		b.add_child(dot)
	var hold := Control.new()   # 고르지 않은 카드의 단추는 숨겨 두었다가 함께 지운다
	hold.visible = false
	b.add_child(hold)
	for x in it.buttons: hold.add_child(x)
	list.add_child(b)

func open(pid: String, voyage_arrival := false) -> void:
	var changed_port := port_id != pid
	port_id = pid
	msg.text = ""
	_arrival_walk_pending = voyage_arrival
	if changed_port or voyage_arrival:
		sel_gid = ""
		qty = 1
		tab = "goods"
	if voyage_arrival:
		# A completed voyage is a new visit even on the same day or a return to this port.
		# Hide the old book before it can become visible beneath arrival dialogue.
		picked.clear()
		page.clear()
		_swipe = Vector2.INF
		if fr: fr.show_pop(false)
		dim.visible = false
		panel_box.visible = false
	refresh()
	_story_queue.call_deferred()
	_hail.call_deferred()
	# A new exchange starts at its first goods; same-port refresh/reopen keeps reading position.
	if changed_port or voyage_arrival:
		scroll.scroll_vertical = 0

func _hail() -> void:   # 이야기나 마을 수업이 펼쳐진 때는 말을 걸지 않는다
	if not is_visible_in_tree() or is_instance_valid(scene_node) or load("res://scripts/village.gd").live(): return
	load("res://scripts/greeting.gd").hail(port_id)

func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _goods_for_port() -> Array:
	var GS = GameState
	var port: Dictionary = GS.data.get("Ports", {}).get(port_id, {})
	var out: Array = []
	var seen := {}
	for tag in [["produces", "TAG_PRODUCE"], ["demands", "TAG_DEMAND"]]:
		for gid in port.get(tag[0], []):
			if GS.data.get("Goods", {}).has(gid) and not seen.has(gid):
				seen[gid] = true
				out.append([gid, tag[1]])
	for gid in GS.cargo.keys():
		if not seen.has(gid):
			seen[gid] = true
			out.append([gid, "TAG_HELD"])
	return out

func _icon(gid: String) -> Texture2D:
	return GoodIcon.texture(gid, port_id, (GameState.port(port_id).get("produces", []) as Array).has(gid))

func _service(kind: String) -> void:
	var out: Array = []
	if kind == "repair":
		out = [GameState.repair()]
	else:
		out = GameState.resupply(kind)
	var lines: Array = []
	for m in out:
		lines.append(L.t(m[0], m[1]))
	refresh()
	msg.text = "\n".join(lines)

# 조선소 목록: 1등급(면허 없이 살 수 있는 배)을 값 순으로, 못 사는 배는 이유를 버튼에
func _ship_rows() -> void:
	var GS = GameState
	var ships: Dictionary = GS.data.get("Ships", {})
	var ids: Array = ships.keys().filter(func(k): return int(ships[k].get("class", 1)) <= GS.license + 2)
	ids.sort_custom(func(a, b): return int(ships[a].price) < int(ships[b].price))
	for sid in ids:
		var d: Dictionary = ships[sid]
		var blk: Array = GS.ship_block(sid)
		if not blk.is_empty() and blk[0] in ["SHIP_REGION", "SHIP_NATION", "SHIP_SPECIAL"]:
			continue  # 다른 지역·나라·특수 조선소 전용 배는 목록에서 뺀다(여기서는 절대 못 사니까)
		if fr:
			var bs: Array = [_btn(L.t("SHIPYARD_BUY") if blk.is_empty() else L.t(blk[0], blk[1]), "gold", blk.is_empty(), func(): return GS.buy_ship(sid))]
			var fb2: Array = GS.Fleet.block(sid)
			if fb2.is_empty() or fb2[0] in ["FL_FAME", "FL_COINS"]: bs.append(_btn(L.t("FL_JOIN", {"n": _commas(int(d.price))}) if fb2.is_empty() else L.t(fb2[0], fb2[1]), "ink", fb2.is_empty(), func(): return GS.Fleet.buy(sid)))
			_card(L.name_of("ship", sid, str(d.get("name", sid))) + ("  ■" if sid == GS.ship_id else ""), ShipFeel.line(sid), bs, UISkin.icon("ship"), Color(0, 0, 0, 0),
				[["coin", _commas(GS.ship_net_price(sid)), GS.ship_net_price(sid) > GS.coins], ["crate", str(int(d.cargo))], ["speed", str(d.speed)], ["hull", str(int(d.hull))], ["crew", str(int(d.crew))], ["swords", str(int(d.cannons))]])
			continue
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := _label(L.name_of("ship", sid, str(d.get("name", sid))) + ("  ■" if sid == GS.ship_id else ""), 20, INK)
		info.add_child(nm)
		info.add_child(_label(L.t("SHIPYARD_ROW", {"cargo": d.cargo, "speed": d.speed, "hull": d.hull, "crew": d.crew, "cannons": d.cannons}), 15, Color(0.35, 0.25, 0.15)))
		info.add_child(_label(ShipFeel.line(sid), 14, Color(0.16, 0.34, 0.42)))
		info.add_child(_label(L.t("SHIPYARD_PRICE", {"n": _commas(GS.ship_net_price(sid))}), 15, Color(0.45, 0.30, 0.10)))
		var b := UISkin.button(L.t("SHIPYARD_BUY") if blk.is_empty() else L.t(blk[0], blk[1]), "gold" if blk.is_empty() else "paper", Vector2(200, 56))
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = not blk.is_empty()
		b.pressed.connect(func():
			var r: Array = GS.buy_ship(sid)
			refresh()
			msg.text = L.t(r[0], r[1]))
		# A ship's stats and long availability reason must fit the compact panel.
		# Keep the original horizontal row whenever they do; otherwise stack.
		var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
		var stack := narrow and info.get_combined_minimum_size().x + b.get_combined_minimum_size().x + 10 > _compact_content_width()
		var row: BoxContainer = VBoxContainer.new() if stack else HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 64)
		row.add_theme_constant_override("separation", 10)
		if stack:
			for label in info.get_children():
				(label as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.y = 64
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		row.add_child(b)
		var fb: Array = GS.Fleet.block(sid)   # 선단에 들이기(원판 BuyFleetShip)
		if fb.is_empty() or fb[0] in ["FL_FAME", "FL_COINS"]:
			var j := UISkin.button(L.t("FL_JOIN", {"n": _commas(int(d.price))}) if fb.is_empty() else L.t(fb[0], fb[1]), "paper", Vector2(150, 56))
			j.add_theme_font_size_override("font_size", 14)
			j.disabled = not fb.is_empty()
			j.pressed.connect(func():
				var r2: Array = GS.Fleet.buy(sid)
				refresh()
				msg.text = L.t(r2[0], r2[1]))
			row.add_child(j)
		list.add_child(row)


func _compact_content_width() -> float:
	# 전체 창: 화면 너비에서 장정 테두리 안쪽 여백(양쪽 34)과 스크롤 막대만 뺀다
	if fr: return fr.list_width()
	return maxf(1.0, size.x - (20.0 if _narrow() else 68.0) - 8.0)


# ---------- 카드: 제목 · 지금 상태(한두 줄) · 할 일 버튼 ----------
func _narrow() -> bool:
	return UISkin.small()

func _card(head: String, body: String, buttons: Array, art: Texture2D = null, strip := Color(0, 0, 0, 0), facts := []) -> void:
	if fr:
		if art == null: art = UISkin.icon({"goods": "trade", "quest": "quest", "people": "crew", "explore": "find", "life": "food", "yard": "ship", "refit": "ship", "fleet": "ship", "ships": "ship", "port": "port", "facilities": "port", "visits": "port", "talk": "talk"}.get(tab, "quest"))
		var it := {"head": head, "body": body, "buttons": buttons, "art": art, "facts": facts}
		items.append(it)
		_entry(it, strip)
		return
	var bg := PanelContainer.new()
	var sb := UISkin.card(_narrow())
	bg.add_theme_stylebox_override("panel", sb)
	var nar := _narrow()
	var row: BoxContainer = VBoxContainer.new() if nar else HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bg.add_child(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if strip.a > 0.0:   # 왼쪽 띠 = 상태(금 받을 수 있음 · 남 지금 할 일 · 갈색 나중)
		var st := ColorRect.new()
		st.color = strip
		st.custom_minimum_size = Vector2(6, 0)
		line.add_child(st)
	if art:
		var im := TextureRect.new()
		im.texture = art
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(48, 48) if nar else Vector2(68, 68)
		if art.resource_path.ends_with(".svg"):
			im.modulate = Color(0.48, 0.30, 0.13)
			im.custom_minimum_size *= Vector2(0.72, 0.72)
		line.add_child(im)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var h := _label(head, 21, INK)
	if L.title_font:
		h.add_theme_font_override("font", L.title_font)
	info.add_child(h)
	if body != "":
		var b := _label(body, 16, INK_SOFT)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(b)
	line.add_child(info)
	row.add_child(line)
	if not buttons.is_empty():
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 8)
		br.alignment = BoxContainer.ALIGNMENT_END
		br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for bt in buttons:
			if nar:
				(bt as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
				(bt as Button).custom_minimum_size.y = 52 if tab == "life" else 40
			br.add_child(bt)
		row.add_child(br)
	list.add_child(bg)

func _btn(text: String, style: String, enabled: bool, on_press: Callable, w := 150) -> Button:
	var b := UISkin.button(text, style if enabled else "paper", Vector2(w, 58))
	b.add_theme_font_size_override("font_size", 16)
	b.disabled = not enabled
	b.pressed.connect(func():
		var r: Variant = on_press.call()
		var out: Array = r if r is Array and not r.is_empty() and r[0] is Array else [r]
		refresh()
		msg.text = "\n".join(out.map(func(x): return L.t(x[0], x[1])))
		if out.any(func(x): return x is Array and not x.is_empty() and x[0] == "MARINE_MILESTONE_ADVANCED"):
			Sfx.play("win", -5.0)
			fr.toast(L.t("MARINE_MILESTONE_ADVANCED"))
		elif _narrow() and not fr.pop: fr.toast(msg.text))
	return b

const ShipFeel = preload("res://scripts/ship_feel.gd")

## 대포 교체·선체 보강(원판 조선소)
func _refit_cards() -> void:
	var RF = GameState.Refit
	var on := str(RF.st().cannon)
	for c in RF.guns():
		var id := str(c.id)
		if id == on or id == "basic":
			continue
		var b: Array = RF.gun_block(id)
		_card(L.t("RG_" + id.to_upper()) + "  +%d%%" % roundi(float(c.mult) * 100.0), L.t("RF_GUN_DESC", {"w": roundi(float(c.weight) * 100.0), "now": L.t("RG_" + on.to_upper())}) + "\n" + L.t("RG_" + id.to_upper() + "_FEEL") + ("" if b.is_empty() else "\n" + L.t(b[0], b[1])), [_btn(L.t("RF_FIT", {"n": _commas(maxi(0, RF.gun_net(id)))}) if b.is_empty() else L.t(b[0], b[1]), "gold" if b.is_empty() else "paper", b.is_empty(), func(): return RF.buy_gun(id), 170)], UISkin.icon("swords"), Color(0.46, 0.24, 0.16))
	var pls: Array = Combat.load_data().get("Plating", [])
	var lv := int(RF.st().plating)
	if lv < pls.size():
		var pb: Array = RF.plate_block()
		_card(L.t("RP_%d" % (lv + 1)) + "  " + L.t("RF_HULL", {"n": roundi(float(pls[lv].hull) * 100.0)}), L.t("RF_PLATE_DESC", {"w": roundi(float(pls[lv].weight) * 100.0), "s": "%+d" % roundi(float(pls[lv].speed) * 100.0), "lv": lv}) + ("" if pb.is_empty() else "\n" + L.t(pb[0], pb[1])), [_btn(L.t("RF_FIT", {"n": _commas(int(pls[lv].price))}) if pb.is_empty() else L.t(pb[0], pb[1]), "gold" if pb.is_empty() else "paper", pb.is_empty(), func(): return RF.buy_plate(), 170)], UISkin.icon("ship"), Color(0.30, 0.34, 0.40))


## 선단: 기함 밖 배·호위함·진형
func _fleet_cards(yard: bool) -> void:
	var FL = GameState.Fleet
	var f: Dictionary = FL.st()
	var on: bool = FL.size() > 0 or int(f.escorts) > 0
	var bts: Array = []
	if yard:
		bts.append(_btn(L.t("FL_ESC_BTN", {"n": _commas(FL.ESCORT_PRICE)}), "gold", int(f.escorts) < 3 and GameState.coins >= FL.ESCORT_PRICE and GameState.fame >= 30 + int(f.escorts) * 30, func(): return FL.escort_buy(), 150))
	if int(f.escorts) > 0:
		bts.append(_btn(L.t("FL_ESC_LEAVE"), "paper", true, func(): return FL.escort_leave(), 110))
	if on:
		for k in FL.FORMS:
			bts.append(_btn(L.t("FL_FORM_" + k.to_upper()), "gold" if f.form == k else "paper", f.form != k, func():
				FL.st().form = k
				GameState.save_game()
				return ["FL_FORMED", {"name": L.t("FL_FORM_" + k.to_upper())}], 96))
	_card(L.t("FL_CARD", {"n": FL.size(), "m": FL.MAX, "e": int(f.escorts)}), L.t("FL_SUM", {"g": FL.cannons(), "h": FL.hull(), "c": FL.cargo(), "u": FL.daily()}) + ("\n" + L.t("FL_FORM_" + str(f.form).to_upper() + "_DESC") if on else "\n" + L.t("FL_HOW", {"n": FL.fame_need()})), bts, UISkin.icon("ship"), Color(0.22, 0.40, 0.56))
	for i in f.ships.size():
		var x: Dictionary = f.ships[i]
		var d: Dictionary = FL.ships()[x.id]
		_card("%d · %s" % [i + 1, FL.nm(x.id)], L.t("FL_ROW", {"h": int(x.hull), "m": int(d.hull), "g": int(d.cannons), "s": int(d.speed)}) + "\n" + ShipFeel.line(x.id), [
			_btn(L.t("FL_TO_FLAG"), "gold", true, func(): return FL.flagship(i), 120),
			_btn(L.t("FL_SELL", {"n": _commas(int(floor(int(d.price) * GameState.TRADE_IN_RATE)))}), "paper", true, func(): return FL.sell(i), 120)])


# 조선소 탭: 정비 카드(수리·충원·보급) + 배 목록(조선소 항구)
func _yard_tab() -> void:
	var GS = GameState
	var sd: Dictionary = GS.ship_def()
	var yard := bool(GS.port(port_id).get("shipyard", false))
	_card(L.t("CARD_MAINT"), L.t("SVC_STATUS", {"hull": GS.hull, "maxh": int(sd.get("hull", 100)), "crew": GS.crew, "maxc": int(sd.get("crew", 20)), "sup": GS.supplies, "maxs": GS.MAX_SUPPLIES, "morale": GS.morale}) + ("" if yard else "\n" + L.t("CARD_FIELD_REPAIR")), [
		_btn(L.t("SVC_BTN_REPAIR"), "gold", GS.hull < int(sd.get("hull", 100)) or GS.Fleet.st().ships.any(func(f): return int(f.hull) < int(GS.Fleet.ships()[f.id].hull)), func(): return GS.repair(), 110),
		_btn(L.t("SVC_BTN_CREW"), "gold", GS.crew < int(sd.get("crew", 20)), func(): return GS.resupply("crew"), 110),
		_btn(L.t("SVC_BTN_SUP30", {"cost": mini(30, GS.MAX_SUPPLIES - GS.supplies) * GS.svc_cost(GS.SUPPLY_COST)}), "gold", GS.supplies < GS.MAX_SUPPLIES, func(): return GS.resupply_to(GS.supplies + 30), 150),
		_btn(L.t("SVC_BTN_SUPMAX", {"cost": (GS.MAX_SUPPLIES - GS.supplies) * GS.svc_cost(GS.SUPPLY_COST)}), "paper", GS.supplies < GS.MAX_SUPPLIES and GS.coins >= (GS.MAX_SUPPLIES - GS.supplies) * GS.svc_cost(GS.SUPPLY_COST), func(): return GS.resupply("supplies"), 170)])
	_card(L.t("NB_DRILL"), L.t("NB_DRILL_HELP"), [_btn(L.t("NB_DRILL_GO"), "gold", GS.hull > 0, func():
		_drill_go()
		return ["", {}])], UISkin.icon("swords"), Color(0.70, 0.20, 0.14))
	# 큰 배 탭에서 한 번 더 찾지 않게 직접 이어지는 도크 업무만 분리한다.
	_card(L.t("SUB_REFIT"), L.t("FAC_REFIT_HELP") if yard else L.t("SHIP_NO_YARD"), [_nav_btn("refit", "SUB_REFIT")], UISkin.icon("ship"))
	_card(L.t("SUB_FLEET"), L.t("FAC_FLEET_HELP"), [_nav_btn("fleet", "SUB_FLEET")], UISkin.icon("ship"))
	_card(L.t("SUB_SHIPS"), L.t("SHIPYARD_NOTE") if yard else L.t("SHIP_NO_YARD"), [_nav_btn("ships", "SUB_SHIPS")], UISkin.icon("ship"))


func _nav_btn(to: String, key: String) -> Button:
	var b := UISkin.button(L.t(key), "gold", Vector2(110, 58))
	b.pressed.connect(func(): _go_tab(to))
	return b


func _nearest_facility(ok: Callable) -> String:
	var gs = GameState
	var ports: Dictionary = gs.data.get("Ports", {})
	var best := INF
	var target := ""
	for pid in ports:
		var dest := str(pid)
		if dest == port_id or not ok.call(dest) or not gs.Saga.is_open(dest, gs.year()) or gs.knowledge(dest) not in ["visited", "known"]: continue
		if not SeaRoutes.has_native_route(port_id, dest): continue
		var km := SeaRoutes.length_km(port_id, dest, ports)
		if km > 0.0 and km < best:
			best = km
			target = dest
	return target


func _facility_route(ok: Callable) -> Dictionary:
	var dst := _nearest_facility(ok)
	if dst == "": return {"body": L.t("FAC_NO_KNOWN"), "buttons": []}
	var b := UISkin.button(L.t("FAC_MAP_GO"), "ink", Vector2(110, 58))
	b.pressed.connect(func(): _guide_route.call_deferred(dst))
	return {"body": L.t("FAC_KNOWN_NEAR", {"port": GameState.port_name(dst)}), "buttons": [b]}


func _has_yard(pid: String) -> bool:
	return bool(GameState.port(pid).get("shipyard", false))


func _refit_tab() -> void:
	var RF = GameState.Refit
	var cur: Dictionary = RF.st()
	var body := L.t("FAC_REFIT_NOW", {"gun": L.t("RG_" + str(cur.cannon).to_upper()), "lv": int(cur.plating), "max": Combat.load_data().get("Plating", []).size()})
	var yard := _has_yard(port_id)
	if not yard:
		var next := _facility_route(_has_yard)
		_card(L.t("SUB_REFIT"), body + "\n" + L.t("SHIP_NO_YARD") + "\n" + str(next.body), next.buttons, UISkin.icon("ship"))
		return
	var workshop := UISkin.button("3D " + L.t("SUB_REFIT"), "gold", Vector2(110, 58))
	workshop.pressed.connect(func(): _open_refit_workshop())
	_card(L.t("SUB_REFIT"), body + "\n" + L.t("FAC_REFIT_HELP"), [workshop], UISkin.icon("ship"))
	_refit_cards()
	if int(cur.plating) >= Combat.load_data().get("Plating", []).size():
		_card(L.t("FAC_PLATING"), L.t("RF_MAX"), [], UISkin.icon("ship"))
	# First entry opens the full visual workshop automatically; closing leaves
	# the exact existing refit cards and explicit reopen button available.
	if last_tab != "refit" and port_id == GameState.port_id:
		_open_refit_workshop.call_deferred()


func _open_refit_workshop() -> Control:
	if tab != "refit" or not is_visible_in_tree() or port_id != GameState.port_id or not _has_yard(port_id):
		return null
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion():
		return sub_view if sub_view.name == "ShipRefitWorkshop" else null
	var v: Control = load("res://scripts/ship_refit_panel.gd").new()
	v.name = "ShipRefitWorkshop"
	v.port_id = port_id
	sub_view = v
	add_child(v)
	v.closed.connect(func():
		if sub_view == v: sub_view = null
		v.queue_free()
		refresh.call_deferred())
	return v


func _fleet_tab() -> void:
	_fleet_cards(_has_yard(port_id))
	_card(L.t("SUB_SHIPS"), L.t("FAC_FLEET_BUY"), [_nav_btn("ships", "SUB_SHIPS")], UISkin.icon("ship"))


func _ships_tab() -> void:
	if not _has_yard(port_id):
		var next := _facility_route(_has_yard)
		_card(L.t("SUB_SHIPS"), L.t("SHIP_NO_YARD") + "\n" + str(next.body), next.buttons, UISkin.icon("ship"))
		return
	var h := _label(L.t("SHIPYARD_TITLE", {"port": GameState.port_name(port_id)}) + " · " + L.t("SHIPYARD_NOTE"), 16, INK_SOFT)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(h)
	_ship_rows()
	if items.is_empty(): _card(L.t("SUB_SHIPS"), L.t("FAC_NO_SHIPS"), [], UISkin.icon("ship"))


# 항구 탭: 시설마다 카드 하나(있는 시설만)
# Read the existing authoritative harbor level and current configured start port
# at each list refresh and again on click; no derived economy or save changes.
func _wardrobe_port_state() -> Dictionary:
	return {"known_port": not GameState.port(port_id).is_empty(), "current_port": GameState.port_id,
		"harbor_level": GameState.harbor_level(port_id), "starter_port": GameState.start_port(GameState.nation_id)}

# The normal investment remains the only transaction. Notify the world only
# after the authoritative level has actually crossed a threshold.
func _invest_harbor(amount: int) -> Array:
	var pid := GameState.port_id
	var before := GameState.harbor_level(pid)
	var result := GameState.invest(amount)
	var after := GameState.harbor_level(pid)
	if pid == port_id and after > before:
		harbor_growth.emit(pid, before, after)
	return result

func _port_tab() -> void:
	var GS = GameState
	_card(L.t("SUB_FACILITIES"), L.t("FAC_ADMIN_HELP"), [_nav_btn("facilities", "SUB_FACILITIES")], UISkin.icon("port"))
	_card(L.t("SUB_VISITS"), L.t("FAC_VISIT_HELP"), [_nav_btn("visits", "SUB_VISITS")], UISkin.icon("port"))
	# 투자
	var lv: int = GS.harbor_level(port_id)
	var hi: Dictionary = GS.data.get("HarborInvest", {})
	var nx: int = GS.harbor_next_at(port_id)
	var inv_btns: Array = []
	for amt in hi.get("OPTIONS", []):
		var a := int(amt)
		inv_btns.append(_btn(_commas(a), "gold", GS.coins >= a, func(): return _invest_harbor(a), 96))
	_card(L.t("CARD_INVEST") + " · " + L.t("HARBOR_LV_%d" % lv), L.t("INV_STATUS", {"name": L.t("HARBOR_LV_%d" % lv), "inv": _commas(int(GS.harbor.get(port_id, 0))), "next": L.t("INV_MAXED") if nx < 0 else _commas(nx), "sell": "%.0f" % (float(hi.SELL_BONUS[lv - 1]) * 100.0), "disc": "%.0f" % (float(hi.COST_DISCOUNT[lv - 1]) * 100.0)}), inv_btns)
	# 치안
	var ov: float = GS.order_current(port_id)
	var po: Dictionary = GS.data.get("PortOrder", {})
	_card(L.t("CARD_ORDER") + " · %d %s" % [int(floor(ov + 0.5)), GS.order_label(ov)], L.t("CARD_ORDER_DESC", {"cost": int(po.get("PATROL_COST", 0)), "gain": int(po.get("PATROL_GAIN", 0)), "cd": int(po.get("PATROL_COOLDOWN", 0))}),
		[_btn(L.t("CARD_PATROL"), "gold", ov < 100.0, func(): return GS.order_patrol())])
	if GS.Race.live: _world_cards()


func _visits_tab() -> void:
	var GS = GameState
	# 실제 거리를 걷거나 기존 방을 연다. 왕궁·관청에는 별도 방을 만들지 않는다.
	_card(L.t("SUB_FACILITIES"), L.t("FAC_ADMIN_HELP") + "\n" + L.t("FAC_MENU_ONLY"), [_nav_btn("facilities", "SUB_FACILITIES")], UISkin.icon("port"))
	if is_instance_valid(walk):
		var b := UISkin.button(L.t("FAC_RETURN_STREET"), "gold", Vector2(110, 58))
		b.pressed.connect(_walk_back)
		_card(L.t("PW_HEAD"), L.t("PW_HELP"), [b], UISkin.icon("find"))
	else:
		_card(L.t("PW_HEAD"), L.t("PW_HELP"), [_btn(L.t("PW_START"), "gold", true, func():
			open_walk()
			return ["", {}])], UISkin.icon("find"), Color(0.86, 0.60, 0.16))
	_fest_card()
	if GameState.Homes.owned(port_id):
		_card(L.t("RM_HOME"), L.t("RM_GO_HOME"), [_btn(L.t("RM_ENTER"), "gold", true, func():
			open_room("home")
			return ["", {}])], UISkin.icon("port"))
	_card(L.t("RM_TAVERN", {"port": GameState.port_name(port_id)}), L.t("RM_GO_TAVERN"), [_btn(L.t("RM_ENTER"), "gold", true, func():
		open_room("tavern")
		return ["", {}])], UISkin.icon("food"))
	if quay_offer.is_valid() and quay_open.is_valid() and bool(quay_offer.call()):
		var Pilot=load("res://scripts/lisbon_quay_pilot.gd")
		var walk:=UISkin.button(Pilot.label("visit",L.lang),"gold",Vector2(110,58))
		walk.pressed.connect(func():
			if quay_offer.is_valid() and bool(quay_offer.call()):quay_open.call())
		_card(Pilot.label("title",L.lang),Pilot.label("description",L.lang),[walk])
	if is_instance_valid(wardrobe_router) and wardrobe_docked.is_valid() and wardrobe_docked.call():
		for location: String in ["tailor", "barber", "cobbler"]:
			if not wardrobe_router.available(location, port_id, false, true, true, _wardrobe_port_state()): continue
			var b := UISkin.button(wardrobe_router.label("visit", L.lang), "paper", Vector2(110, 58))
			b.name = "Wardrobe_" + location
			b.set_meta("facility_id", wardrobe_router.facility_id(location))
			b.pressed.connect(func():
				if wardrobe_docked.call():
					wardrobe_router.open_location(location, L.lang, wardrobe_router.active_portrait_or(load("res://scripts/faces.gd").hero()), port_id, false, true, true, _wardrobe_port_state()))
			_card(wardrobe_router.label(location, L.lang), wardrobe_router.label("preview", L.lang), [b])
			b.custom_minimum_size.y = maxf(44.0, b.custom_minimum_size.y)


func _facilities_tab() -> void:
	var GS = GameState
	# 왕궁·항만청은 기존 업무 화면. 실제 내부 장면인 것처럼 표시하지 않는다.
	if GS.has_palace(port_id):
		var nt: Dictionary = GS.next_title()
		var why: Array = GS.audience_block(port_id)
		var nm := L.t("PALACE_" + port_id if GS.data.get("Palace", {}).has(port_id) else "PALACE_GENERIC")
		var body := L.t("AUD_MAX") if nt.is_empty() else L.t("CARD_AUD_DESC", {"name": GS.title_name(GS.title), "fame": int(nt.fame), "coins": _commas(int(nt.coins))})
		if not nt.is_empty() and not why.is_empty(): body += "\n" + L.t(why[0], why[1])
		_card(nm + ("" if GS.title == 0 else " · " + GS.title_name(GS.title - 1)), body + "\n" + L.t("FAC_MENU_ONLY"),
			[] if nt.is_empty() else [_btn(L.t("CARD_AUD_GO"), "gold", why.is_empty(), func(): return GS.audience())], UISkin.icon("flag"))
	else:
		var next := _facility_route(GS.has_palace)
		var stage := "" if port_id in ["busan", "nagasaki"] else "\n" + L.t("FAC_PALACE_LV")
		_card(L.t("FAC_PALACE"), L.t("AUD_NO_PALACE") + stage + "\n" + str(next.body), next.buttons, UISkin.icon("flag"))
	if GS.has_harbormaster(port_id):
		var nl: Dictionary = GS.next_license()
		var why: Array = GS.license_block(port_id)
		var body := L.t("LIC_BTN_MAX") if nl.is_empty() else L.t("CARD_LICENSE_DESC", {"name": GS.license_name(GS.license), "fame": int(nl.fame), "fee": _commas(int(nl.fee)), "cls": GS.license + 2})
		if not nl.is_empty() and not why.is_empty(): body += "\n" + L.t(why[0], why[1])
		_card(L.t("CARD_LICENSE") + ("" if GS.license == 0 else " · " + GS.license_name(GS.license - 1)), body,
			[] if nl.is_empty() else [_btn(L.t("CARD_LICENSE_GET"), "gold", why.is_empty(), func(): return GS.buy_license())], UISkin.icon("port"))
	else:
		var next := _facility_route(GS.has_harbormaster)
		_card(L.t("CARD_LICENSE"), L.t("LIC_NO_OFFICE") + "\n" + str(next.body), next.buttons, UISkin.icon("port"))
	# 서재(지식 보고, 원판 ReportKnowledge port_report)
	if GS.has_scholar(port_id):
		var kr: Array = GS.knowledge_ready()
		_card(L.t("KN_CARD"), L.t("KN_CARD_DESC", {"ready": kr.size(), "done": Knowledge.understood_count(GS.reported), "era": str(Knowledge.data().eras[GS.era - 1].name)}),
			[_btn(L.t("KN_BTN"), "gold", true, _report_knowledge_scene)], UISkin.icon("book"))
		# 학회: 이 항구 학자와 논문 공동 발표(원판 JointPresent)
		if GS.Race.live: _academy_card()
		else: _card(L.t("AC_HEAD"), L.t("FAC_PROLOGUE"), [], UISkin.icon("book"))
	else:
		var next := _facility_route(GS.has_scholar)
		var need: Variant = Knowledge.data().get("scholar", {}).get(port_id)
		var stage := "" if need == null else "\n" + L.t("FAC_SCHOLAR_LV", {"n": int(need)})
		_card(L.t("KN_CARD"), L.t("KN_NO_SCHOLAR") + stage + "\n" + str(next.body), next.buttons, UISkin.icon("book"))
		_card(L.t("AC_HEAD"), L.t("AC_NEED_LIB") if GS.Race.live else L.t("FAC_PROLOGUE"), [], UISkin.icon("book"))
	# 박람회(원판 Expo): 찾은 것들을 내놓고 심사를 받는다
	if GS.Race.live:
		var AX = GS.Academy
		var eb: Array = []
		for fm in AX.FORMS:
			var fk: String = fm
			var qt: Dictionary = AX.expo_quote(port_id, fk)
			eb.append(_btn(L.t("EX2_F_" + fk.to_upper(), {"s": qt.score, "fee": qt.fee}), "gold" if fk == "specimen" else "ink", AX.expo_block(port_id, fk).is_empty(), func(): return AX.expo(fk), 200))
		var why: Array = AX.expo_block(port_id)
		_card(L.t("EX2_HEAD"), L.t("EX2_HELP") + ("\n" + L.t(why[0], why[1]) if not why.is_empty() else ""), eb, UISkin.icon("flag"))
	else: _card(L.t("EX2_HEAD"), L.t("FAC_PROLOGUE"), [], UISkin.icon("flag"))
	# 길드 허가증
	var q: Dictionary = GS.permit_quest(port_id)
	if not q.is_empty():
		if GS.permits.get(port_id, false) == true:
			_card(L.t("PQ_BTN"), L.t("PQ_HAS"), [])
		else:
			var ready: bool = int(GS.permit_q.get(port_id, 0)) >= int(q.amount)
			var g := str(q.goodId)
			_card(L.t("PQ_TITLE", {"port": GS.port_name(port_id)}), L.t("PQ_STORY", {"port": GS.port_name(port_id), "good": GS.good_name(g)}) + "\n" + L.t("PQ_GOAL", {"good": GS.good_name(g), "have": int(GS.permit_q.get(port_id, 0)), "need": int(q.amount), "coins": int(q.rewardCoins), "fame": int(q.rewardFame)}),
				[_btn(L.t("PQ_CLAIM"), "gold", true, func(): return GS.permit_claim())] if ready else [_btn(L.t("PQ_DELIVER"), "gold", int(GS.cargo.get(g, 0)) > 0, func(): return GS.permit_turn_in())])
	else: _card(L.t("PQ_BTN"), L.t("PQ_NONE"), [], UISkin.icon("port"))
	_public_building_cards()
	_civic_directory()


func _focus_facility(head: String) -> void:
	tab = "facilities"
	picked[tab] = head
	refresh()
	if _narrow() and fr: fr.show_pop.call_deferred(true)


func _public_building_cards() -> void:
	var GS = GameState
	var A = GS.Academy
	for q in A.BIG:
		var bid := str(q[0])
		var has: bool = A.built(port_id, bid) if GS.Race.live else (GS.saga.get("academy", {}).get("built", {}).get(port_id, {}) as Dictionary).has(bid)
		var why: Array = A.big_block(port_id, q) if GS.Race.live else (["BG_HAS", {}] if has else ["FAC_PROLOGUE", {}])
		var bts: Array = []
		if not has and GS.Race.live:
			bts.append(_btn(L.t("BG_BUILD", {"n": _commas(int(q[1]))}), "gold", why.is_empty(), func(): return A.build(bid), 170))
		elif has and GS.Race.live and bid == "museum":
			var b := UISkin.button(L.t("EX2_HEAD"), "ink", Vector2(110, 58))
			b.pressed.connect(_focus_facility.bind(L.t("EX2_HEAD")))
			bts.append(b)
		elif has and GS.Race.live and bid == "hall" and GS.has_scholar(port_id):
			var b := UISkin.button(L.t("AC_HEAD"), "ink", Vector2(110, 58))
			b.pressed.connect(_focus_facility.bind(L.t("AC_HEAD")))
			bts.append(b)
		elif has:
			bts.append(_btn(L.t("GT_TITLE"), "ink", true, func():
				_open_tree()
				return ["", {}], 170))
		_card(L.t("BG_" + bid.to_upper()), L.t("BG_T_" + bid.to_upper()) + ("" if why.is_empty() else "\n" + L.t(why[0], why[1])) + "\n" + L.t("FAC_NO_INTERIOR"),
			bts, UISkin.icon("book"), Color(0.62, 0.48, 0.16) if has else Color(0, 0, 0, 0))


func _civic_directory() -> void:
	var GS = GameState
	if not GS.Race.live:
		_card(L.t("FAC_CIVIC"), L.t("FAC_PROLOGUE"), [], UISkin.icon("port"))
		return
	var R = GS.Race
	var d: Dictionary = R.buildings(port_id)
	var lines := PackedStringArray()
	# 일반 공공시설 13종만 이 목록에 표시. 문화권 건물 전체는 기존 발전 나무에서 본다.
	for bid in d.up:
		if str(bid).begins_with("public_"): lines.append(L.t("FAC_CIVIC_" + str(bid)) + " · " + L.t("FAC_CIVIC_READY"))
	for row in d.next:
		var bid := str(row[0])
		if not bid.begins_with("public_"): continue
		var b: Dictionary = R.data().buildings[bid]
		lines.append(L.t("FAC_CIVIC_" + bid) + " · " + L.t("BG_LEVEL", {"n": int(b.min)}) if row[1] == "level" else L.t("FAC_CIVIC_" + bid) + " · " + L.t("FAC_CIVIC_TECH", {"tech": R.tech_name(str(b.tech))}))
	var body := L.t("FAC_CIVIC_EMPTY") if lines.is_empty() else "\n".join(lines)
	_card(L.t("FAC_CIVIC"), body + "\n" + L.t("FAC_NO_INTERIOR"),
		[_btn(L.t("GT_TITLE"), "ink", true, func(): _open_tree(); return ["", {}], 170)], UISkin.icon("port"))


## 원래 보고를 딱 한 번 호출한다. 저장된 새 지식과 정확한 응답을 연출에 넘긴다.
func _report_knowledge_scene() -> Array:
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion(): return [["", {}]]
	var before := GameState.reported.duplicate()
	var marine_before := MarineSpecialty.field_cards().size()
	var outcome: Array = GameState.report_knowledge()
	outcome.append_array(MarineSpecialty.report_milestones(marine_before))
	var fresh: Array = []
	for id in GameState.reported:
		if GameState.reported[id] == true and before.get(id) != true: fresh.append(str(id))
	if fresh.is_empty(): return outcome
	var view: Control = load("res://scripts/scholar_report.gd").new()
	sub_view = view
	add_child(view)
	view.closed.connect(func(): view.queue_free())
	view.research_requested.connect(func(): _open_tree())
	view.quest_requested.connect(_scholar_quest)
	view.academy_requested.connect(_scholar_academy)
	view.open(fresh, outcome, port_id)
	return outcome

## 학자의 안내는 기존 의뢰·학회 화면을 펼칠 뿐, 수락·완수·논문 발표는 플레이어가 원래 단추로 한다.
func _scholar_quest(qid: String) -> void:
	var q := Quests.by_id(qid)
	if q.is_empty() or GameState.port_id != port_id or GameState.quest_visible(q) != "": return
	scholar_jump = qid
	recipe_jump = ""
	q_only = "all"
	tab = "quest"
	page["quest"] = 0
	picked["quest"] = ("★ " if q.get("strand") == "main" else "") + Quests.text(q, "name")
	refresh()
	if _narrow() and fr: fr.show_pop.call_deferred(true)


func _scholar_academy() -> void:
	if GameState.port_id != port_id or not GameState.has_scholar(port_id) or not GameState.Race.live: return
	if has_method("_focus_facility"):
		call("_focus_facility", L.t("AC_HEAD"))
		return
	tab = "facilities" if CAT_OF.has("facilities") else "port"
	page[tab] = 0
	picked[tab] = L.t("AC_HEAD")
	refresh()
	if _narrow() and fr: fr.show_pop.call_deferred(true)


# 의뢰 탭(원판 퀘스트): 받을 보상 → 이 항구 의뢰 → 진행 중 → 다른 항구 의뢰(가까운 12개)
const QKIND := {"focus": [], "all": [], "sea": ["win", "war_clear", "sea_boss", "order_patrol"], "find": ["discover", "discover_card", "field", "understand", "understand_card", "research", "history"],
	"trade": ["deliver", "visit", "stock"], "life": ["catch", "hunt", "harvest", "craft", "cook", "starter_home", "home", "home_facility", "home_decor", "present"], "folk": ["choice", "people", "people_talk", "duel_leader", "chronicle"]}
var q_only := "focus"
var scholar_jump := ""
func _quest_fight(q: Dictionary) -> void:
	var nv = get_tree().current_scene.map_ui.naval
	visible = false
	nv.start_quest(q, func() -> float: return randf())
	nv.finished.connect(func():
		visible = true
		refresh(), CONNECT_ONE_SHOT)

func _quest_tab() -> void:
	var GS = GameState
	var board: Array = GS.quest_board()
	var rank := func(e: Dictionary) -> int:
		if e.ready and (e.here or (str(e.q.kind) != "deliver" and e.q.get("exploreSite") == null)):
			return 0
		if e.here and str(e.q.kind) == "deliver":
			return 1
		if e.active:
			return 2
		return 3
	# 추천 순서는 지급 조건과 분리한다. 고향 밖에서도 첫 집을 찾을 수 있어야 한다.
	var priority := func(e: Dictionary) -> int:
		var id := str(e.q.id)
		if id == "hm_noble_1": return 0
		if id.begins_with("pr_%s_" % GS.nation_id): return 1
		if str(e.q.kind) == "starter_pet" and not GS.Post.prologue_done(): return 2
		if id.begins_with("hm_noble_"): return 3
		if id.begins_with("sc_%s_" % GS.nation_id): return 4
		if e.active: return 5
		if e.q.get("strand") == "main": return 6
		return 7 + int(rank.call(e))
	board.sort_custom(func(a, b):
		var pa: int = priority.call(a)
		var pb: int = priority.call(b)
		if pa != pb: return pa < pb
		return str(a.q.id) < str(b.q.id))
	# 주점에서 요청한 실제 조리법 의뢰를 이 화면의 첫 칸에 올린다.
	if recipe_jump != "":
		var chosen := board.filter(func(e): return str(e.q.id) == recipe_jump)
		if chosen.is_empty(): recipe_jump = ""
		else:
			board.erase(chosen[0])
			board.push_front(chosen[0])
	if scholar_jump != "":
		var chosen := board.filter(func(e): return str(e.q.id) == scholar_jump)
		if chosen.is_empty(): scholar_jump = ""
		else:
			board.erase(chosen[0])
			board.push_front(chosen[0])
	var shown := 0
	var focus := board.filter(func(e): return priority.call(e) <= 4 or e.active or rank.call(e) == 0 or str(e.q.id) in [recipe_jump, scholar_jump]).slice(0, 6)
	if focus.is_empty(): focus = board.slice(0, 6)
	var head := _label(L.t("Q_FOCUS_HEAD" if q_only == "focus" else "Q_HEAD", {"done": GS.quests_done.size(), "open": board.size()}), 16, INK_SOFT)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(head)
	var row := HFlowContainer.new()   # 하는 일로 골라 보기: 해전 의뢰만, 탐험 의뢰만…
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	row.set_meta("pin", true)
	list.add_child(row)
	for f in QKIND:
		var n: int = focus.size() if f == "focus" else board.filter(func(e): return f == "all" or (QKIND[f] as Array).has(str(e.q.kind))).size()
		if n == 0 and f != q_only: continue
		var fb0 := _btn("%s %d" % [L.t("QF_" + f.to_upper()), n], "ink" if f == q_only else "paper", true, func():
			q_only = f
			scholar_jump = ""
			page["quest"] = 0
			picked.erase("quest")
			return ["", {}], 60)
		UISkin.flat_skin(fb0, "ink" if f == q_only else "paper")
		fb0.custom_minimum_size = Vector2(0, 28 if _narrow() else 34)
		fb0.add_theme_font_size_override("font_size", 12 if _narrow() else 14)
		row.add_child(fb0)
	if q_only == "focus": board = focus
	elif q_only != "all": board = board.filter(func(e): return (QKIND[q_only] as Array).has(str(e.q.kind)))
	for e in board:
		var q: Dictionary = e.q
		var r: int = rank.call(e)
		var qid := str(q.id)
		var k := str(q.kind)
		var goal := ""
		match k:
			"deliver":
				goal = L.t("Q_GOAL_DELIVER", {"good": GS.good_name(str(q.goodId)), "port": GS.port_name(str(q.portId)) if q.get("portId") != null else "", "have": e.prog, "need": int(q.amount), "cargo": int(GS.cargo.get(str(q.goodId), 0))})
			"visit":
				goal = L.t("Q_GOAL_VISIT", {"have": e.prog, "need": int(q.amount)})
			"win":
				goal = L.t("Q_GOAL_WIN", {"have": e.prog, "need": int(q.amount)}) if e.active else L.t("Q_GOAL_WIN_START", {"need": int(q.amount)})
			"order_patrol":
				goal = L.t("Q_GOAL_PATROL", {"have": e.prog, "need": int(q.amount)})
			"discover":
				goal = L.t("Q_GOAL_DISCOVER", {"have": e.prog, "need": int(q.amount)})
			_:
				goal = Quests.text(q, "summary")
				if int(q.amount) > 1:
					goal += "  (%d/%d)" % [mini(e.prog, int(q.amount)), int(q.amount)]
		var fa: Array = []
		if int(q.amount) > 1: fa.append(["flag", "%d/%d" % [mini(int(e.prog), int(q.amount)), int(q.amount)]])
		if int(q.rewardCoins) > 0: fa.append(["coin", "+" + _commas(int(q.rewardCoins))])
		if int(q.rewardFame) > 0: fa.append(["star", "+%d" % int(q.rewardFame)])
		if q.get("rewardCareer") != null and int(q.get("rewardXp", 0)) > 0: fa.append([{"trade": "trade", "battle": "swords", "adventure": "compass"}.get(str(q.rewardCareer), "book"), "+%d" % int(q.rewardXp)])
		if q.get("rewardPermit") != null: fa.append(["lock", GS.port_name(str(q.rewardPermit))])
		if k in ["win", "war_clear"]: fa.append(["day", "1"])
		var body := goal
		var home_line := qid.begins_with("hm_noble_")
		var prologue := qid.begins_with("pr_%s_" % GS.nation_id)
		var hometown: String = GS.start_port(GS.nation_id)
		var unpaid: bool = not GS.saga.drama.is_empty() and not GS.saga.drama.get("paid", false)
		if home_line or prologue:
			var step := int(qid.get_slice("_", 2)) if home_line else int(qid.rsplit("_", true, 1)[1])
			var next_id := "hm_noble_%d" % (step + 1) if home_line else ("hm_noble_1" if step == 4 else "pr_%s_%d" % [GS.nation_id, step + 1])
			var following := Quests.by_id(next_id)
			if k == "starter_home":
				goal = load("res://scripts/narrative_context.gd").goal(q)
			elif k == "home_facility" and not e.ready and GS.Homes.here(port_id if GS.Homes.owned(port_id) else hometown).get("type") == "father":
				goal += "\n" + L.t("Q_HOME_UPGRADE")
			elif k == "home" and not e.ready:
				goal += "\n" + L.t("Q_HOME_SECOND")
			body = L.t("Q_HOME_STEP" if home_line else "Q_ROUTE_STEP", {"step": step, "name": Quests.text(q, "name")}) + "\n" + goal
			if not following.is_empty():
				body += "\n" + L.t("Q_NEXT_STEP", {"name": Quests.text(following, "name")})
		elif q.get("strand") == "main":
			var links: Array = Quests.followups.get(qid, [])
			for link in links:
				var follow := Quests.by_id(str(link))
				if follow.is_empty() or follow.get("strand") != "main" or GS.quests_done.has(str(link)) or Quests.unported(follow) != "": continue
				body += "\n" + L.t("Q_NEXT_STEP", {"name": Quests.text(follow, "name")})
				break
		var btns: Array = []
		if q.get("hook") != null:
			btns.append(_btn(L.t("Q_STORY"), "paper", true, func(): _quest_scene(q, "start", []); return ["", {}], 110))
		if k == "starter_pet" and e.prog < 1:
			btns.append(_btn(L.t("PU_GO"), "gold", true, func():
				_puppy()
				return ["", {}]))
		if r == 0:
			btns.append(_btn(L.t("Q_HOME_KEY" if k == "starter_home" else "Q_CLAIM"), "gold", true, func():
				var qres: Array = GS.quest_claim(qid)
				if qres.size() > 0 and qres[0] is Array and qres[0][0] == "Q_DONE_MSG":
					_quest_scene(q, "end", qres)
				return qres))
		elif home_line:
			var dest: String = str(GS.saga.drama.port) if k == "starter_home" and unpaid else hometown
			if k == "home" and not GS.Homes.owned(port_id):
				var block: Array = GS.Homes.buy_block(port_id, "cottage")
				if not block.is_empty(): body += "\n" + L.t(block[0], block[1])
				btns.append(_btn(L.t("Q_HOME_COTTAGE", {"cost": _commas(GS.Homes.cost(port_id, "cottage"))}), "gold", block.is_empty(), func():
					var result: Array = GS.Homes.buy(port_id, "cottage")
					if result[0] == "HM_BOUGHT": _refresh_home_exterior.call_deferred()
					return result))
			elif k == "home":
				btns.append(_btn(L.t("GD_GO"), "gold", true, func():
					if is_instance_valid(walk): _end_walk()
					closed.emit()
					get_tree().current_scene.call_deferred("_open_map")
					return ["", {}]))
			elif k == "starter_home" and unpaid and dest == port_id:
				btns.append(_btn(L.t("DR_PAY"), "gold", true, _repay_debt))
			elif dest != port_id and (k == "starter_home" or not GS.Homes.owned(port_id)):
				btns.append(_btn(L.t("GD_GO"), "gold", true, func():
					_guide_route.call_deferred(dest)
					return ["", {}]))
			elif GS.Homes.owned(port_id):
				btns.append(_btn(L.t("RM_ENTER"), "gold", true, func():
					open_room.call_deferred("home")
					return ["", {}]))
		elif k == "deliver" and e.here:
			btns.append(_btn(L.t("Q_DELIVER"), "gold", int(GS.cargo.get(str(q.goodId), 0)) > 0, func(): return GS.quest_turn_in(qid)))
		elif k == "choice" and e.here:
			btns.append(_btn(L.t("Q_CHOOSE"), "gold", true, func(): _quest_choice(q); return ["", {}]))
		elif q.get("exploreSite") != null and e.here:
			btns.append(_btn(L.t("EX_GO"), "gold", true, func():
				tab = "explore"
				return ["", {}]))
		elif Quests.LIFE.has(k) and e.here:
			btns.append(_btn(L.t("Q_START"), "gold", true, func(): return GS.quest_start(qid)) if not e.active else _btn(L.t("GD_GO"), "gold", true, func():
				tab = "life"
				return ["", {}]))
		elif k == "war_clear":
			for wd in ([str(q.warId)] if q.get("warId") != null else GS.Wars.here().filter(func(x): return x.get("region") == q.get("regionId")).map(func(x): return str(x.id))):
				var wb: Array = GS.Wars.block(wd)
				body += "\n" + _war_line(wd) + ("" if wb.is_empty() else "\n" + L.t(wb[0], wb[1]))
				btns.append(_btn(L.t("WR_GO"), "gold", wb.is_empty(), func():
					_war_go(wd)
					return ["", {}]))
		elif k == "duel_leader" and e.here:
			btns.append(_btn(L.t("WR_DUEL"), "gold", true, func():
				var tv := _open_table("duel")
				tv.won.connect(func(): GS.Wars.duel_won(str(q.leaderId)))
				return ["", {}]))
		elif k == "win":   # 탐험처럼 의뢰에서 바로 나가 싸운다(오너 2026-12-27 22:30)
			var fb: Array = GS.fight_block()
			if not fb.is_empty(): body += "\n" + L.t(fb[0], fb[1])
			btns.append(_btn(L.t("Q_FIGHT"), "gold", fb.is_empty(), func():
				if not GS.quests_active.has(qid): GS.quest_start(qid)
				_quest_fight(q)
				return ["", {}]))
		elif k == "sea_boss" and GS.Legends.here().has(str(q.bossId)):
			btns.append(_btn(L.t("GD_GO"), "gold", true, func():
				tab = "explore"
				return ["", {}]))
		var tag := "★ " if q.get("strand") == "main" else ""
		var art: Texture2D = GoodIcon.texture3d(str(q.goodId), port_id, false) if k == "deliver" else UISkin.icon({"visit": "flag", "win": "swords", "order_patrol": "ship", "choice": "talk", "understand": "book", "understand_card": "book", "field": "book", "people": "crew", "people_talk": "talk", "history": "book"}.get(k, "find"))
		var lore := str(q.get("loreCardId", ""))
		if k != "deliver" and GS.discovered.has(lore) and ResourceLoader.exists("res://assets/cards/%s.webp" % lore): art = load("res://assets/cards/%s.webp" % lore)   # 이미 찾은 지식이면 그 그림
		elif k in ["visit", "choice", "people", "people_talk", "understand", "understand_card", "field", "history", "chronicle"]:   # 부탁한 사람 얼굴
			art = load("res://scripts/faces.gd").npc(str(q.get("speaker", q.get("guide", q.name))), str(q.portId) if q.get("portId") != null else port_id, str(q.name) + " " + str(q.get("summary", "")))
		_card(tag + Quests.text(q, "name"), body, btns, art, [Color(0.86, 0.60, 0.16), Color(0.20, 0.33, 0.52), Color(0.42, 0.52, 0.30), Color(0.66, 0.54, 0.38)][r], fa)
		shown += 1
	if shown == 0:
		list.add_child(_label(L.t("Q_NONE"), 16, INK_SOFT))

## 탐험지 목록: 지금 갈 수 있는 곳 먼저. 무엇이 나올 수 있는지는 분야 아이콘으로만 알려 준다(정체는 가 봐야 안다).
func _explore_tab() -> void:
	var GS = GameState
	var sites: Array = Explore.at(port_id).filter(func(x): return x.get("farm") != true)
	var h := _label(L.t("EX_HEAD", {"port": GS.port_name(port_id), "n": sites.size(), "lv": int(GS.careers.adventure.level)}), 17, INK_SOFT)
	list.add_child(h)
	var rows: Array = []
	for x in sites:
		var why: Array = GS.site_block(x)
		var done: bool = not why.is_empty() and why[0] == "EX_ALL"
		rows.append([0 if why.is_empty() else (2 if done else 1), x, why])
	rows.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and int(a[1].days) < int(b[1].days)))
	for r in rows:
		var x: Dictionary = r[1]
		var left: Array = GS.explore_left(x)
		var ok: bool = r[2].is_empty()
		var fa: Array = [["day", str(int(x.days))], ["food", str(GS.explore_need(x)), GS.supplies < GS.explore_need(x)]]
		if left.size() > 0: fa += [["gem", "×%d" % left.size()], ["find", "%d%%" % int(round(GS.explore_chance(str(left[0])) * 100.0))]]
		if int(x.get("minLevel", 1)) >= 1: fa.append(["swords", "★".repeat(clampi(int(x.get("minLevel", 1)), 1, 5))])
		var body := ""
		if not ok:
			body += ("\n" if body != "" else "") + L.t(r[2][0], r[2][1])
		var pick := str(left[0]) if left.size() > 0 else str(x.pool[0])
		var script_: String = GS.Tongues.read_site(x)   # 글을 읽을 줄 알면 비문이 일러 준다
		if script_ != "": body += "\n" + script_
		_card(Explore.site_label(x), body, [_btn(L.t("EX_GO"), "gold", ok, func(): _explore_go(x); return ["", {}])] if r[0] < 2 else [], UISkin.icon(Explore.kind(pick)[0]),
			[Color(0.86, 0.60, 0.16), Color(0.66, 0.54, 0.38), Color(0.42, 0.52, 0.30)][r[0]], fa)
	if rows.is_empty():
		list.add_child(_label(L.t("EX_NONE"), 16, INK_SOFT))
	_legend_cards()


## 바다 전설(원판 항해일지): 수기 읽기 → 항적 → 결전
func _legend_cards() -> void:
	var LG = GameState.Legends
	var ids: Array = LG.here().filter(func(x): return load("res://scripts/sea_beast.gd").ready_kind(x))
	if ids.is_empty(): return
	list.add_child(_label(L.t("LG_HEAD"), 18, INK_SOFT))
	for id in ids:
		var st: String = LG.stage(id)
		var why: Array = LG.follow_block(id)
		var btns: Array = []
		var body := ""
		match st:
			"unread":
				body = LG.tx(id, "region")
				btns.append(_btn(L.t("LG_READ"), "gold", LG.can_read(id), func(): return LG.read(id)))
			"clue": body = LG.tx(id, "clue") + "\n" + LG.tx(id, "lead")
			_: 
				body = LG.tx(id, "clue") if st == "tracked" else LG.tx(id, "ending")
				var b: Dictionary = LG.boss(id)
				body += "\n" + L.t("LG_REWARD", {"coins": _commas(int(b.rewardCoins)), "fame": int(b.rewardFame)}) + ("" if why.is_empty() else "  " + L.t(why[0], why[1]))
				btns.append(_btn(L.t("LG_GO"), "gold", why.is_empty(), func():
					_legend_go(id)
					return ["", {}]))
		_card("%s · %s" % [LG.tx(id, "title"), LG.name(id)], body, btns, UISkin.icon("ship"), {"unread": Color(0.66, 0.54, 0.38), "clue": Color(0.20, 0.33, 0.52), "tracked": Color(0.70, 0.20, 0.14), "complete": Color(0.42, 0.52, 0.30)}[st])


func _war_line(id: String) -> String:
	var w: Dictionary = GameState.Wars.data()[id]
	return "%s — %s\n%s" % [str(w.name), " → ".join((w.waves as Array).map(func(x): return str(x.name))), L.t("Q_REWARD", {"coins": _commas(int(w.coins)), "fame": int(w.fame)})]

func _war_go(id: String) -> void:   # 함대전: 파도가 끝날 때까지 바다에 있는다
	var nv = get_tree().current_scene.map_ui.naval
	visible = false
	if not nv.start_war(id, func() -> float: return randf()):
		visible = true
		return
	nv.finished.connect(func():
		visible = true
		refresh(), CONNECT_ONE_SHOT)

func _drill_go() -> void:
	var nv = get_tree().current_scene.map_ui.naval
	visible = false
	nv.start_drill(func() -> float: return randf())
	nv.finished.connect(func():
		visible = true
		refresh(), CONNECT_ONE_SHOT)

func _legend_go(id: String) -> void:
	var game := get_tree().current_scene
	var nv = game.map_ui.naval
	visible = false
	if not nv.start_legend(id, false, func() -> float: return randf()):
		visible = true
		return
	nv.finished.connect(func():
		visible = true
		refresh(), CONNECT_ONE_SHOT)


func _explore_go(site: Dictionary) -> void:
	var run: Dictionary = GameState.explore_begin(site, func(): return randf())
	_show_explore_run(run)

func _show_explore_run(run: Dictionary) -> void:
	if run.is_empty(): return
	var v = load("res://scripts/explore_view.gd").new()
	add_child(v)
	v.open(run)
	v.finished.connect(func(out: Dictionary):
		if out.is_empty():
			return
		var lines: Array = (out.msgs as Array).filter(func(m): return m[0] == "CAREER_UP").map(func(m): return L.t(m[0], m[1]))
		msg.text = " ".join(lines)
		refresh())

var scene_node: Control = null

func _quest_scene(q: Dictionary, mode: String, rewards: Array) -> void:
	if scene_node and is_instance_valid(scene_node):
		scene_node.queue_free()
	scene_node = load("res://scripts/quest_scene.gd").new()
	add_child(scene_node)
	scene_node.play(q, mode, rewards)
	if mode == "start" and str(q.kind) == "starter_pet":
		scene_node.connect("continued", _puppy_after_story.bind(str(q.id)), CONNECT_ONE_SHOT)
	elif mode == "end" and str(q.id) == "pr_%s_4" % GameState.nation_id:
		scene_node.connect("continued", func():
			scene_node = null
			_focus_home_quest.call_deferred()
			refresh.call_deferred()
			_story_queue.call_deferred(), CONNECT_ONE_SHOT)
	elif mode == "end" and str(q.kind) == "starter_home":
		scene_node.connect("continued", _home_after_story, CONNECT_ONE_SHOT)
	if mode == "end" and str(q.get("rewardCardId", "")).begins_with("recipe_tavern_"):
		scene_node.connect("continued", _recipe_after_story.bind(str(q.portId)), CONNECT_ONE_SHOT)

func _home_after_story() -> void:
	if not is_visible_in_tree() or not GameState.quests_done.has("hm_noble_1") or port_id != GameState.start_port(GameState.nation_id): return
	_refresh_home_exterior()
	open_room.call_deferred("home")


func _refresh_home_exterior() -> void:
	if is_instance_valid(walk): return
	var m := get_tree().current_scene
	if not is_instance_valid(m) or not m.has_method("_build_port"): return
	var root: Node3D = m.get("port_root")
	if is_instance_valid(root) and root.get_meta("home_signature", "") != GameState.Homes.exterior_key(port_id):
		m._build_port(port_id)

func _puppy_after_story(qid: String) -> void:
	# 이야기를 끝까지 진행한 경우만 이어진다. 뒤로 닫기나 이미 얻은 개는 다시 열지 않는다.
	if not is_visible_in_tree(): return
	var q := Quests.by_id(qid)
	if q.is_empty() or GameState.quest_visible(q) != "" or GameState.quest_progress(q) >= int(q.amount): return
	_puppy.call_deferred()

## Shared status is informational; maintenance/trade actions live in their existing panels.
func _status_segment(key: String, value: String, nar: bool) -> BoxContainer:
	var holder := UISkin.header_counter(key, value, nar)
	var row: BoxContainer = holder.get_node("Row")
	holder.remove_child(row)
	holder.queue_free()
	if nar:
		var stacked := VBoxContainer.new()
		stacked.name = "Row"
		stacked.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for child in row.get_children():
			row.remove_child(child)
			stacked.add_child(child)
		row.queue_free()
		row = stacked
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func _header_status(key: String, parts: Array, nar: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var warn := false
	var tips: PackedStringArray = []
	for it in parts:
		warn = warn or bool(it[2])
		tips.append(L.t("CI_" + str(it[0]).to_upper()) + " · " + str(it[1]))
	pc.set_meta("status_key", key)
	pc.set_meta("warn", warn)
	if parts.size() == 1:
		pc.add_child(_status_segment(str(parts[0][0]), str(parts[0][1]), nar))
	else:
		var group := HBoxContainer.new()
		group.name = "Row"
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for it in parts: group.add_child(_status_segment(str(it[0]), str(it[1]), nar))
		pc.add_child(group)
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pc.tooltip_text = " · ".join(tips)
	pc.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			pc.accept_event()
			chip_info(key))
	chips.add_child(pc)
	chips.move_child(pc, chips.get_child_count() - 4)
	return pc

func _chips(items: Array) -> void:
	for c in chips.get_children():
		if c in [item_menu, settings_menu, close_btn]: continue
		chips.remove_child(c)
		c.queue_free()
	var nar := _narrow()
	chips.tooltip_text = header.text
	var ship: Array = items.filter(func(it): return str(it[0]) in ["hull", "crew", "food"])
	for it in items:
		var key: String = it[0]
		if key in ["crew", "food"]: continue
		var pc := _header_status("ship" if key == "hull" else key, ship if key == "hull" else [it], nar)
		# Cargo is already visible on the trade page one; retain the shortcut on later pages.
		if key == "crate": pc.visible = tab != "goods" or int(page.get("goods", 0)) > 0
		if key == "coin":
			var vl: Label = pc.get_node("Row/V")
			if was_coins >= 0 and was_coins != GameState.coins: load("res://scripts/coin_fx.gd").change.call_deferred(vl, was_coins, GameState.coins, _commas, self)
			was_coins = GameState.coins
	_layout_global_header()

func _personal_items(character_mode := false, start_tab := "gear") -> Control:
	var v: Control = load("res://scripts/personal_items.gd").new()
	v.character_mode = character_mode
	v.start_tab = start_tab
	v.shop_access = wardrobe_docked
	sub_view = v
	add_child(v)
	v.captain_look.connect(func(): captain_look.emit())
	v.crew_stations.connect(func(id: String):
		_open_character_stations.call_deferred(id))
	v.closed.connect(func():
		if sub_view == v: sub_view = null
		refresh.call_deferred())
	return v

func _open_character_stations(id: String) -> void:
	if not is_visible_in_tree() or is_instance_valid(sub_view): return
	var board := _board()
	if id != "" and GameState.saga.companions.has(id): board.chosen = id

var was_coins := -1
## 위쪽은 내 정보/직접 행동, 왼쪽은 게임 콘텐츠. 각각 다른 일을 한다.
func chip_info(k: String) -> void:
	Sfx.play("confirm", -4.0)
	msg.text = ""
	if k == "crew":
		if not is_instance_valid(sub_view) or sub_view.is_queued_for_deletion(): _board()
		return
	var GS = GameState
	var d: Dictionary = Saga.drama()
	var fa: Array = []
	var body := ""
	var btns: Array = []
	match k:
		"coin":
			fa = [["coin", _commas(GS.coins)]]
			body = L.t("CI_WALLET")
			# 지갑의 장비 상점과 상단 소지품은 별도 진입점이다.
			var personal := UISkin.button(L.t("EQ_SHOP_GEAR"), "gold", Vector2(110, 58))
			personal.icon = UISkin.icon("personal_items")
			personal.pressed.connect(func():
				if not is_instance_valid(sub_view) or sub_view.is_queued_for_deletion(): _personal_items(false, "shop_gear"))
			btns.append(personal)
		"crate":
			# The existing cargo bar lists every carried good and opens its trade detail.
			page["goods"] = 0
			_go_tab("goods")
			fr.show_pop(false)
			return
		"ship", "hull", "food":
			# One route, one repair/resupply implementation, including partial affordability.
			page["yard"] = 0
			picked["yard"] = L.t("CARD_MAINT")
			_go_tab("yard")
			if _narrow(): fr.show_pop(true)
			return
		"day":
			fa = [["day", L.t("DAY_N", {"day": GS.day + 1})]]
			if not d.is_empty() and not d.paid:
				fa += [["coin", L.t("CI_DEBT") + " " + _commas(int(d.debt))], ["day", "D-%d" % maxi(0, int(d.deadline) - GS.day)]]
			var fest = load("res://scripts/festival.gd")
			var nx: Array = fest.next(port_id)
			body = str(fest.title(port_id, nx[1])) + "  D-%d" % int(nx[0]) if not nx.is_empty() else L.t("CI_DAY_NONE")
		_:
			return
	_side({"head": L.t("CI_" + k.to_upper()), "facts": fa, "body": body, "buttons": btns, "art": UISkin.icon(k)})

## 오른쪽 판(전화기는 팝업)에 아무 내용이나 펼친다
func _side(it: Dictionary) -> void:
	fr.clear_side()
	_side_fill(it)
	if _narrow(): fr.show_pop(true)

func open_post(focus := {}) -> void:
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion(): return
	var p: Control = load("res://scripts/post_ui.gd").new()
	p.focus = focus
	sub_view = p
	add_child(p)
	p.closed.connect(func():
		p.queue_free()
		refresh()
		if _arrival_walk_pending: _step_out.call_deferred())
	p.scene.connect(func(sp):
		var read: Dictionary = p.sel
		p.queue_free()
		_play(sp, open_post.bind(read)))
	p.go_route.connect(func(pid):
		p.queue_free()
		_guide_route.call_deferred(pid))
	p.go_quests.connect(func(qid):
		p.queue_free()
		# Explicit mail-to-board choice takes precedence over the optional arrival walk.
		_arrival_walk_pending = false
		dim.visible = true
		panel_box.visible = true
		tab = "quest"
		recipe_jump = qid    # 기존 의뢰판의 정확한 ID 우선 표시
		q_only = "all"
		page["quest"] = 0
		picked["quest"] = Quests.text(Quests.by_id(qid), "name")
		refresh()
		if _narrow() and fr: fr.show_pop.call_deferred(true))

## 기존 도착 이야기의 마지막 단계에서만 열며 실제 편지를 한 번 추적한다.
func _focus_arrival_mail() -> bool:
	var mail: Dictionary = GameState.Post.tracked_mail(port_id)
	if mail.is_empty(): return false
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion(): return false
	GameState.Post.clear_mail_track(port_id)
	open_post(mail)
	return true

func refresh() -> void:
	if port_id == "":
		return
	items = []
	_refresh_body()
	if fr:
		if tab != last_tab: fr.show_pop(false)
		last_tab = tab
		_frame_fill()
		_paginate()
		if fr.pop and tab != "goods" and not items.any(func(q): return q.head == picked.get(tab, "")): fr.show_pop(false)   # 끝난 일은 팝업도 닫는다

## 쪽: 목록을 화면에 들어가는 그림 칸만큼씩 나눈다. 스크롤이 없다
var page := {}
var last_tab := ""
var page_n := 1
var _swipe := Vector2.INF
func _turn(by: int) -> void:
	var to := clampi(int(page.get(tab, 0)) + by, 0, page_n - 1)
	if to == int(page.get(tab, 0)): return
	page[tab] = to
	page["go"] = tab
	Sfx.play("paper", -6.0)
	refresh()

func _input(e: InputEvent) -> void:
	if is_instance_valid(_table_session) or is_instance_valid(_trade_codex) or (is_instance_valid(sub_view) and sub_view.is_visible_in_tree()) or (fr and fr.pop):
		_swipe = Vector2.INF
		return
	if fr == null or not panel_box.is_visible_in_tree() or not fr.book.get_global_rect().has_point(e.position if e is InputEventMouse else Vector2.INF):
		if not (e is InputEventMouseButton and not e.pressed): return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_turn(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _swipe = e.position
		elif _swipe != Vector2.INF:
			var d: Vector2 = e.position - _swipe
			_swipe = Vector2.INF
			if absf(d.x) > 60.0 and absf(d.x) > absf(d.y) * 1.6: _turn(-1 if d.x > 0.0 else 1)

func _paginate() -> void:
	var nar := _narrow()
	var kids: Array = list.get_children().filter(func(c): return not c.is_queued_for_deletion())
	var grid0: GridContainer = null
	for c in kids: if c is GridContainer: grid0 = c   # 교역: 상품 칸은 이미 격자다
	var tiles: Array = grid0.get_children() if grid0 else kids.filter(func(c): return c.has_meta("item"))
	var late: Array = kids.filter(func(c): return c.has_meta("late"))   # 자잘한 단추 묶음은 맨 뒤 한 쪽에 따로
	var pins: Array = kids.filter(func(c): return c != grid0 and not c.has_meta("item") and not c.has_meta("late"))
	var w: float = fr.list_width() + (4.0 if nar else 16.0)
	var h: float = fr.book.size.y - (14.0 if nar else 24.0)
	var bar := 48.0 if nar else 40.0
	var at := int(page.get(tab, 0))
	var first := true
	if nar:   # 전화기: 나란한 단추가 옆으로 넘치지 않게 폭을 나눠 갖는다
		for c in pins:
			if c is HBoxContainer:
				for q in c.get_children():
					if q is Button:
						q.custom_minimum_size = Vector2(0, 44)
						q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						q.clip_text = true
						q.add_theme_font_size_override("font_size", 13)
	for c in pins:   # 글 한 줄 머리말은 줄여서 늘 보이고, 큰 판은 첫 쪽에만
		if c is Label:
			c.autowrap_mode = TextServer.AUTOWRAP_OFF
			c.clip_text = true
			c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			c.add_theme_font_size_override("font_size", 12 if nar else 15)
			c.visible = first
			first = false
		elif at > 0 and not c.has_meta("pin"): c.visible = false
	list.add_theme_constant_override("separation", 4 if nar else 6)
	var used := func(p0: bool) -> float:
		var u := 0.0
		for c in pins:
			if c is Label and not c.visible or not p0 and not (c is Label or c.has_meta("pin")): continue
			var line: float = (c as Control).get_combined_minimum_size().y
			if c is HFlowContainer:   # 줄이 몇 개로 나뉘는지 셈한다
				var x := 0.0
				var rows := 1
				for q in c.get_children():
					var qw: float = q.get_combined_minimum_size().x + 8.0
					if x + qw > w + 8.0:
						rows += 1
						x = 0.0
					x += qw
				line = line * rows + 4.0 * (rows - 1)
			u += line + (4.0 if nar else 6.0)
		return u
	var cw := 126.0 if nar else 132.0
	var ch := (104.0 if grid0 else 112.0) if nar else 142.0
	var cols := maxi(2, int((w + 6.0) / (cw + 6.0)))
	var fit := func(left: float) -> int: return maxi(0, int((left + 6.0) / (ch + 6.0)))
	var r0: int = fit.call(h - used.call(true))
	var r1: int = maxi(1, fit.call(h - used.call(false)))
	if tiles.size() > r0 * cols:   # 다 안 들어가면 넘기는 단추 자리를 뺀다
		r0 = fit.call(h - bar - used.call(true))
		r1 = maxi(1, fit.call(h - bar - used.call(false)))
	if r0 == 0 and pins.filter(func(c): return c.visible and not c is Label).is_empty(): r0 = 1
	var n0 := r0 * cols
	var n1 := r1 * cols
	page_n = 1 + (int(ceil(float(tiles.size() - n0) / n1)) if tiles.size() > n0 else 0)
	var tile_pages := page_n
	if not late.is_empty(): page_n += 1
	at = clampi(at, 0, page_n - 1)
	page[tab] = at
	# A page clamp after purchase/sale may reveal the existing cargo bar again.
	if tab == "goods":
		for pc in chips.get_children():
			if str(pc.get_meta("status_key", "")) == "crate": pc.visible = at > 0
		_layout_global_header()
	var a := 0 if at == 0 else n0 + (at - 1) * n1
	var show_: Array = tiles.slice(a, a + (n0 if at == 0 else n1)) if at < tile_pages else []
	for c in late: c.visible = at == page_n - 1
	fr.pages(at, page_n)
	if grid0:
		page.erase("go")
		grid0.columns = cols
		for c in tiles:
			c.visible = show_.has(c)
			c.custom_minimum_size = Vector2(0, minf(ch * 1.3, (h - bar - used.call(at == 0) - 6.0 * maxi(1, r0 if at == 0 else r1)) / maxi(1, r0 if at == 0 else r1)) if nar else 150.0)
		_trim(show_, maxi(1, r0 if at == 0 else r1))
		return
	var rows_: int = maxi(1, r0 if at == 0 else r1)   # 남는 자리가 없게 칸을 키운다
	ch = minf(ch * 1.5, (h - (bar if page_n > 1 else 0.0) - used.call(at == 0) - 6.0 * rows_) / rows_)
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(g)
	for c in tiles:
		c.get_parent().remove_child(c)
		if show_.has(c):
			c.custom_minimum_size = Vector2(0, ch)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(c)
		else: c.queue_free()
	for i in maxi(0, cols - show_.size()):   # 칸이 적어도 크기가 늘어지지 않게
		var e := Control.new()
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(e)
	if page.get("go", "") == tab and not show_.is_empty():   # 넘기면 그 쪽 첫 칸을 펼친다
		page.erase("go")
		picked[tab] = str(show_[0].get_meta("item"))
		refresh()
		return
	_trim(show_, rows_)

func _trim(l: Array, rows: int) -> void:   # 셈이 어긋나 넘치면 넘친 만큼 칸을 줄여 꼭 맞춘다
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(list) or l.is_empty() or not is_instance_valid(l[0]): return
		var over: float = list.get_combined_minimum_size().y - scroll.size.y
		if over <= 0.5: return
		for c in l: if is_instance_valid(c): c.custom_minimum_size.y = maxf(70.0, c.custom_minimum_size.y - ceilf(over / rows))

func _refresh_body() -> void:
	var GS = GameState
	if L.title_font:
		title.add_theme_font_override("font", L.title_font)
	title.text = L.t("MARKET_TITLE", {"port": GS.port_name(port_id)})
	close_btn.text = L.t("CLOSE")
	var sd: Dictionary = GS.ship_def()
	# 상태 한 줄(돈·화물·선체·선원·보급) — 어느 탭에서나 같은 자리
	header.text = L.t("SVC_STATUS_SHORT", {"coins": _commas(GS.coins), "used": GS.cargo_used(), "cap": GS.cargo_cap(), "hull": GS.hull, "maxh": int(sd.get("hull", 100)), "crew": GS.crew, "sup": GS.supplies}) + " · " + L.t("DAY_N", {"day": GS.day + 1})
	_chips([["coin", _commas(GS.coins), GS.coins <= 0], ["crate", "%d/%d" % [GS.cargo_used(), GS.cargo_cap()], GS.cargo_used() >= GS.cargo_cap()],
		["hull", "%d/%d" % [GS.hull, int(sd.get("hull", 100))], GS.hull * 10 < int(sd.get("hull", 100)) * 4], ["crew", str(GS.crew), GS.crew * 2 < int(sd.get("crew", 20))],
		["food", str(GS.supplies), GS.supplies < 20], ["day", L.t("DAY_N", {"day": GS.day + 1}), false]])
	# 폰: 배너를 낮춰 교역품 줄이 더 많이 보이게(교역품이 화면의 주인공)
	head_box.custom_minimum_size.y = 46 if _narrow() else 92
	# 메뉴 창 = 전체 화면(오너 2026-12-26 "메뉴 창도 전체창 아니야?"): 뒤 3D 가 비치지 않게 화면 끝까지
	panel_box.anchor_top = 0.0
	panel_box.anchor_bottom = 1.0
	panel_box.anchor_left = 0.0
	panel_box.anchor_right = 1.0
	title.add_theme_font_size_override("font_size", 22 if _narrow() else 34)
	close_btn.custom_minimum_size = Vector2(96, 38) if _narrow() else Vector2(120, 64)
	close_btn.icon = UISkin.icon("close") if _narrow() else null
	close_btn.offset_top = -19 if _narrow() else -32
	close_btn.offset_bottom = 19 if _narrow() else 32
	for k in tab_btns:
		var tq: Button = tab_btns[k]
		tq.custom_minimum_size = Vector2(0, 46) if _narrow() else Vector2(150, 56)   # 폰: 일곱 칸이 화면 폭을 나눠 갖는다(예전엔 1098px 라 밖으로 밀렸다)
		tq.clip_text = _narrow()
		tq.add_theme_font_size_override("font_size", 14 if _narrow() else 18)
		tq.add_theme_constant_override("icon_max_width", 20 if _narrow() else 0)
	for k in tab_btns:
		var tb: Button = tab_btns[k]
		tb.text = L.t(str(tb.get_meta("key")))
		UISkin.restyle(tb, "ink" if k == tab else "paper")
		UISkin.flat_skin(tb, "ink" if k == tab else "paper")   # 탭은 늘 납작한 판(아이콘이 장식 줄과 겹치지 않게)
	for c in list.get_children():
		c.queue_free()
	_guide_row()
	if popup and is_instance_valid(popup):
		popup.queue_free()
	popup = null
	if tab == "yard":
		_yard_tab()
		return
	if tab == "refit":
		_refit_tab()
		return
	if tab == "fleet":
		_fleet_tab()
		return
	if tab == "ships":
		_ships_tab()
		return
	if tab == "port":
		_port_tab()
		return
	if tab == "facilities":
		_facilities_tab()
		return
	if tab == "visits":
		_visits_tab()
		return
	if tab == "explore":
		_explore_tab()
		return
	if tab == "quest":
		_quest_tab()
		return
	if tab == "people":
		_people_tab()
		return
	if tab == "life":
		_life_tab()
		return
	if tab == "book":
		_book_tab()
		return
	if tab == "talk":
		_talk_tab()
		return
	_goods_tab()

# ---------- 교역 탭: 상품이 주인공(오너 2026-12-26 "구매행위 정렬보다 제품에 포커스") ----------
# 왼쪽 = 상품 타일 격자(큰 그림·이름·값·특산/수요 표시·보유), 오른쪽 = 고른 상품 하나의 상세(큰 그림·값·원가·이익·수량·사기/팔기).
# 폰은 격자만 보이다가 타일을 누르면 상세가 격자 자리를 덮는다(뒤로 = 격자). 하단 고정 버튼 없음.
var sel_gid := ""
var qty := 1

func _goods_tab() -> void:
	var goods := _goods_for_port()
	if goods.is_empty():
		return
	var ids := goods.map(func(r): return r[0])
	if sel_gid != "" and not ids.has(sel_gid):
		sel_gid = ""
	_cargo_bar()
	var gh := _label(L.t("MARKET_GOODS_HEAD", {"port": GameState.port_name(port_id)}), 17, INK)
	if L.title_font:
		gh.add_theme_font_override("font", L.title_font)
	if not _narrow(): list.add_child(gh)
	else: gh.queue_free()
	var grid := GridContainer.new()
	grid.columns = maxi(3, int((_compact_content_width() + 8.0) / (150.0 if fr == null else 132.0)))
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(grid)
	for row in goods:
		grid.add_child(_tile(str(row[0]), str(row[1])))
	if fr:
		if sel_gid != "": _goods_side(sel_gid, _tag_of(goods, sel_gid))
		else:
			if fr.product_pop and fr.pop: fr.show_pop(false)
			fr.clear_side()
			msg.show()
	elif sel_gid != "":
		_popup(sel_gid, _tag_of(goods, sel_gid))

# 상품 팝업(오너 "팝업창에서 구매, 내 물건 판매도 마찬가지"): 큰 원화 + 값·보유·이익 + 수량 + 사기·팔기·흥정
var popup: Control
var _trade_codex: Control

func _popup(gid: String, tag: String) -> void:
	var nar := _narrow()
	Sfx.play("paper", -4.0)
	popup = Control.new()
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(popup)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			sel_gid = ""
			refresh())
	popup.add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UISkin.box("ui_frame_book.png", 70, 30))
	card.anchor_left = 0.04 if nar else 0.14
	card.anchor_right = 0.96 if nar else 0.86
	card.anchor_top = 0.03 if nar else 0.10
	card.anchor_bottom = 0.97 if nar else 0.90
	popup.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18 if not nar else 10)
	card.add_child(row)
	# 왼쪽: 큰 원화(원판 512px 원화) — 살짝 떠오르는 등장
	var art_box := PanelContainer.new()
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(1.0, 0.96, 0.86, 0.9)
	var info: Dictionary = GameState.data.get("GoodsInfo", {}).get(gid, {})
	var rar := str(info.get("rarity", "Common"))
	asb.border_color = _rarity_color(rar)
	asb.set_border_width_all(5)
	asb.set_corner_radius_all(12)
	asb.set_content_margin_all(8)
	asb.shadow_color = Color(0, 0, 0, 0.35)
	asb.shadow_size = 8
	art_box.add_theme_stylebox_override("panel", asb)
	art_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art_box)
	var art := TextureRect.new()
	art.texture = GoodIcon.texture_hd(gid, port_id, (GameState.port(port_id).get("produces", []) as Array).has(gid))
	art.custom_minimum_size = Vector2(150, 150) if nar else Vector2(330, 330)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var art_col := VBoxContainer.new()
	art_col.add_theme_constant_override("separation", 4)
	art_box.add_child(art_col)
	art_col.add_child(art)
	# 진열대: 3D 상품 하나만 크게(오너 2026-12-26 "원화 안 두 개 보여줄 필요 없어"). 3D 가 없는 상품만 원화를 보여 준다.
	var mv = load("res://scripts/model_view.gd").new()
	var px := int(art.custom_minimum_size.x)
	var model_path: String = GoodIcon.model_path(gid)
	if mv.show_model(model_path, px, model_path.begins_with("res://assets/goods3d_glb/")):
		art.visible = false
		var stage := TextureRect.new()   # 등급 색이 은은히 도는 조명 배경
		var grad := Gradient.new()
		grad.set_color(0, Color(0.93, 0.80, 0.56).lerp(_rarity_color(rar), 0.12))
		grad.set_color(1, Color(0.20, 0.12, 0.07))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.42)
		gt.fill_to = Vector2(0.5, 1.12)
		gt.width = 256
		gt.height = 256
		stage.texture = gt
		stage.custom_minimum_size = Vector2(px, px)
		stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_col.add_child(stage)
		art_col.move_child(stage, 0)
		mv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(mv)
		var hint := Label.new()   # 잠깐 보였다 사라지는 안내
		hint.text = L.t("MODEL_HINT")
		hint.add_theme_font_size_override("font_size", 12 if nar else 15)
		hint.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.anchor_right = 1.0
		hint.offset_top = 4
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(hint)
		var ht := hint.create_tween()
		ht.tween_interval(2.0)
		ht.tween_property(hint, "modulate:a", 0.0, 0.8)
	else:
		mv.free()
	# 품질 등급 띠(원판 도감 카드 희귀도)
	var rib := Label.new()
	rib.text = "★".repeat(_rarity_stars(rar)) + "  " + L.t("RARITY_" + rar.to_upper())
	rib.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rib.add_theme_font_size_override("font_size", 15 if nar else 18)
	rib.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = _rarity_color(rar)
	rsb.set_corner_radius_all(6)
	rsb.set_content_margin_all(4)
	rib.add_theme_stylebox_override("normal", rsb)
	art_col.add_child(rib)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	_detail_into(right, gid, tag, nar)
	art_box.pivot_offset = art.custom_minimum_size * 0.5 + Vector2(0, 16)
	art_box.scale = Vector2(0.8, 0.8)
	art_box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(art_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	tw.tween_property(art_box, "modulate:a", 1.0, 0.18)

func _goods_side(gid: String, tag: String) -> void:
	fr.clear_side()
	# The explicit selection uses the same full-height product surface on
	# phone and desktop; no narrow side-panel or nested pager is needed.
	for c in fr.info.get_children():
		if c.is_queued_for_deletion(): fr.info.remove_child(c)
	_quick(gid, tag)
	fr.show_pop(true)

## Product detail is one screen. The art itself opens the existing exact
## linked encyclopedia; long reading belongs there, not in trade controls.
func _quick(gid: String, tag: String) -> void:
	var GS = GameState
	var touch := UISkin.menu_touch_ratio()
	var have := int(GS.cargo.get(gid, 0))
	var basis := float(GS.basis.get(gid, 0.0))
	var bp: int = GS.buy_price(port_id, gid)
	var sp: int = GS.sell_price(port_id, gid)
	var base := float(GS.data.get("Goods", {}).get(gid, {}).get("basePrice", bp))
	var lock: Array = GS.buy_lock(port_id, gid)
	var max_buy: int = mini(int(GS.coins / bp), GS.cargo_cap() - GS.cargo_used()) if bp > 0 else 0
	var max_n := maxi(1, maxi(max_buy, have))
	qty = clampi(qty, 1, max_n)
	fr.set_product_popup(true)
	msg.hide()
	var box: VBoxContainer = fr.info
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	var row := HBoxContainer.new()
	row.name = "TradeProductDetail"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", ceili(7.0 * touch))
	box.add_child(row)
	var art_box := PanelContainer.new()
	art_box.name = "TradeProductArtCard"
	var material := UISkin.menu_surface("card", "normal", ceili(5.0 * touch), ceili(5.0 * touch))
	material.bg_color = Color(0.98, 0.95, 0.88)
	material.border_color = UISkin.MENU_BRASS
	art_box.add_theme_stylebox_override("panel", material)
	art_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_box.size_flags_stretch_ratio = 0.85
	art_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_box.clip_contents = true
	row.add_child(art_box)
	var art := TextureButton.new()
	art.name = "TradeProductArt"
	var local_special: bool = (GS.port(port_id).get("produces", []) as Array).has(gid)
	art.texture_normal = GoodIcon.texture_hd(gid, port_id, local_special)
	art.ignore_texture_size = true
	art.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.focus_mode = Control.FOCUS_ALL
	art.disabled = load("res://scripts/codex_ui.gd").trade_card_id(gid) == ""
	art.tooltip_text = L.t("EQ_UNKNOWN") if art.disabled else L.t("CX_OPEN")
	art.mouse_default_cursor_shape = Control.CURSOR_ARROW if art.disabled else Control.CURSOR_POINTING_HAND
	art.pressed.connect(func(): _open_trade_codex(gid))
	art.focus_entered.connect(func(): material.border_color = Color("a87524"))
	art.focus_exited.connect(func(): material.border_color = UISkin.MENU_BRASS)
	art_box.add_child(art)
	var right := VBoxContainer.new()
	right.name = "TradeProductActions"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", ceili(3.0 * touch))
	row.add_child(right)
	var heading := HBoxContainer.new()
	heading.custom_minimum_size.y = 44.0 * touch
	right.add_child(heading)
	var nm := _label(GS.good_name(gid), ceili(20.0 * touch), UISkin.MENU_INK)
	nm.name = "TradeProductName"
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if L.title_font: nm.add_theme_font_override("font", L.title_font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.tooltip_text = nm.text
	heading.add_child(nm)
	# Shared close button is above this corner, not over the title.
	var close_space := Control.new()
	close_space.custom_minimum_size.x = 61.0 * touch
	heading.add_child(close_space)
	var trend := "▼" if bp < base * 0.9 else ("▲" if bp > base * 1.1 else "＝")
	var prices := HBoxContainer.new()
	prices.add_theme_constant_override("separation", ceili(4.0 * touch))
	right.add_child(prices)
	prices.add_child(_trade_unit_price(L.t("BUY"), "%s %s" % [_commas(bp), trend], touch))
	prices.add_child(_trade_unit_price(L.t("SELL"), _commas(sp), touch))
	var held_text := L.t("HAVE", {"n": have})
	if tag in ["TAG_PRODUCE", "TAG_DEMAND"]: held_text += " · " + L.t(tag)
	if have > 0 and basis > 0.0:
		var d := sp - int(floor(sp * GS.tariff_rate(port_id))) - int(round(basis))
		held_text += " · " + L.t("DETAIL_BASIS", {"n": int(round(basis))}) + " · " + (("▲%d" % d) if d >= 0 else ("▼%d" % -d))
	var held := _label(held_text, ceili(12.0 * touch), INK_SOFT)
	held.name = "TradeProductHeld"
	held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(held)
	var description := VBoxContainer.new()
	description.name = "TradeProductDescription"
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	description.add_theme_constant_override("separation", ceili(2.0 * touch))
	right.add_child(description)
	if not lock.is_empty():
		var lk := _label(L.t(lock[0], lock[1]), ceili(12.0 * touch), Color(0.55, 0.20, 0.10))
		lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lk.max_lines_visible = 2
		lk.tooltip_text = lk.text
		description.add_child(lk)
	var gi: Dictionary = GS.data.get("GoodsInfo", {}).get(gid, {})
	if not gi.is_empty():
		var dd := _label(_gi_text(str(gi.get("desc", ""))), ceili(14.0 * touch), UISkin.MENU_INK)
		dd.name = "TradeProductSummary"
		dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dd.max_lines_visible = 3
		dd.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dd.tooltip_text = dd.text
		description.add_child(dd)
	var q := HBoxContainer.new()
	q.name = "TradeProductQuantity"
	q.add_theme_constant_override("separation", ceili(2.0 * touch))
	right.add_child(q)
	var put := func(target: HBoxContainer, label: String, kind: String, key: String, on: bool, run: Callable, grow := false) -> Button:
		var button := Button.new()
		button.name = key
		button.text = label
		button.tooltip_text = label
		button.custom_minimum_size = Vector2(44.0, 44.0) * touch
		button.add_theme_font_size_override("font_size", ceili(13.0 * touch))
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UISkin.menu_button_skin(button, kind, ceili(4.0 * touch), ceili(2.0 * touch))
		button.disabled = not on
		if grow: button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(run)
		target.add_child(button)
		return button
	for st in [-10, -1]:
		put.call(q, str(st), "paper", "TradeQuantityMinus" + str(-st), qty > 1, func():
			qty = maxi(1, qty + st)
			refresh())
	var ql := _label(str(qty), ceili(17.0 * touch), UISkin.MENU_INK)
	ql.name = "TradeQuantityValue"
	ql.custom_minimum_size.x = 30.0 * touch
	ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if L.title_font: ql.add_theme_font_override("font", L.title_font)
	q.add_child(ql)
	for st in [1, 10]:
		put.call(q, "+%d" % st, "paper", "TradeQuantityPlus" + str(st), qty < max_n, func():
			qty = mini(max_n, qty + st)
			refresh())
	put.call(q, L.t("QTY_MAX"), "paper", "TradeQuantityMax", true, func():
		qty = max_n
		refresh())
	var actions := HBoxContainer.new()
	actions.name = "TradeProductTransactions"
	actions.add_theme_constant_override("separation", ceili(3.0 * touch))
	right.add_child(actions)
	var hblk: String = GS.haggle_block(gid)
	var dpct: int = GS.haggle_deal_pct(gid)
	var haggle: Button = put.call(actions, L.t("HAG_SHORT") + (" -%d%%" % dpct if dpct > 0 else ""), "ink", "TradeProductHaggle", hblk == "", func(): _open_haggle(gid), true)
	if hblk != "": haggle.tooltip_text = L.t(hblk)
	var buy: Button = put.call(actions, "%s ×%d -%s" % [L.t("BUY"), qty, _commas(bp * qty)], "gold", "TradeProductBuy", lock.is_empty() and max_buy > 0, func(): _act(GS.buy(port_id, gid, qty)), true)
	if not lock.is_empty(): buy.tooltip_text = L.t(lock[0], lock[1])
	var sell: Button = put.call(actions, "%s ×%d +%s" % [L.t("SELL"), mini(qty, maxi(have, 1)), _commas(sp * mini(qty, maxi(have, 1)))], "ink", "TradeProductSell", have > 0, func(): _act(GS.sell(port_id, gid, mini(qty, int(GS.cargo.get(gid, 0))))), true)
	# The two money actions have more width than the short haggle action.
	haggle.size_flags_stretch_ratio = 0.72
	buy.size_flags_stretch_ratio = 1.2
	sell.size_flags_stretch_ratio = 1.2


func _open_trade_codex(gid: String) -> void:
	if is_instance_valid(_trade_codex): return
	var script = load("res://scripts/codex_ui.gd")
	if script.trade_card_id(gid) == "": return
	var gi: Dictionary = GameState.data.get("GoodsInfo", {}).get(gid, {})
	var sections: Array = []
	for field in ["desc", "details", "context", "history"]:
		var original := str(gi.get(field, ""))
		var paragraph := _gi_text(original)
		if field != "desc" and L.lang != "ko" and paragraph == original: continue
		if paragraph != "" and not sections.has(paragraph): sections.append(paragraph)
	var c = script.new()
	_trade_codex = c
	c.closed.connect(func(): _trade_codex = null)
	add_child(c)
	c.open_trade(gid, sections)

func _trade_unit_price(label: String, value: String, touch: float) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("paper", "normal", ceili(5.0 * touch), ceili(2.0 * touch)))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)
	col.add_child(_label(label, ceili(11.0 * touch), INK_SOFT))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", ceili(3.0 * touch))
	col.add_child(line)
	var icon := TextureRect.new()
	icon.texture = UISkin.icon("coin")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * (17.0 * touch)
	line.add_child(icon)
	var number := _label(value, ceili(17.0 * touch), UISkin.MENU_INK)
	if L.title_font: number.add_theme_font_override("font", L.title_font)
	line.add_child(number)
	return panel


# 내 화물 줄(오너 "내 물건 팔 때는? 내 화물 보여?"): 교역 탭 맨 위, 가진 물건마다 그림·수량·이 항구에서 팔면 개당 이익
func _cargo_bar() -> void:
	var GS = GameState
	var nar := _narrow()
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.30, 0.52, 0.12)
	sb.border_color = Color(0.16, 0.30, 0.52, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(4 if nar else 8)
	bar.add_theme_stylebox_override("panel", sb)
	list.add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	bar.add_child(col)
	# 폰: 한 줄 짧은 제목 + 작은 화물 칸(시장 상품이 첫 화면에 보이게, 2026-12-26 800x360 촬영에서 상품이 가려짐)
	var head := _label(L.t("CARGO_HEAD_SHORT" if nar else "CARGO_HEAD", {"used": GS.cargo_used(), "cap": GS.cargo_cap()}), 14 if nar else 17, Color(0.16, 0.30, 0.52))
	if L.title_font:
		head.add_theme_font_override("font", L.title_font)
	if fr:
		head.clip_text = true
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(head)
	var ids: Array = GS.cargo.keys().filter(func(g): return int(GS.cargo[g]) > 0)
	if ids.is_empty():
		col.add_child(_label(L.t("CARGO_EMPTY"), 15, INK_SOFT))
		return
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	col.add_child(row)
	for gid in ids:
		var have := int(GS.cargo[gid])
		var basis := float(GS.basis.get(gid, 0.0))
		var sp: int = GS.sell_price(port_id, gid)
		var d := sp - int(floor(sp * GS.tariff_rate(port_id))) - int(round(basis))
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 46) if nar else Vector2(168, 64)
		b.focus_mode = Control.FOCUS_NONE
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(1.0, 0.97, 0.88, 0.85) if gid != sel_gid else Color(1.0, 0.90, 0.62, 0.95)
		tsb.border_color = Color(0.18, 0.45, 0.18) if d >= 0 else Color(0.62, 0.15, 0.08)
		tsb.set_border_width_all(2)
		tsb.set_corner_radius_all(8)
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, tsb)
		b.pressed.connect(func():
			msg.text = ""
			sel_gid = gid
			qty = int(GameState.cargo.get(gid, 1))
			refresh()
			if _narrow(): fr.show_pop(true))
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 6
		h.offset_right = -6
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 6)
		b.add_child(h)
		var ic := TextureRect.new()
		ic.texture = GoodIcon.texture3d(gid, port_id, false)
		ic.custom_minimum_size = Vector2(36, 36) if nar else Vector2(48, 48)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		var n := _label("%s ×%d" % [GS.good_name(gid), have], 14, INK)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(n)
		var pl := _label(L.t("CARGO_PL", {"pl": ("▲%d" % d) if d >= 0 else ("▼%d" % -d)}) if basis > 0.0 else L.t("CARGO_SELL_AT", {"n": sp}), 13, Color(0.18, 0.45, 0.18) if d >= 0 else Color(0.62, 0.15, 0.08))
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pl)
		row.add_child(b)

func _tag_of(goods: Array, gid: String) -> String:
	for r in goods:
		if r[0] == gid:
			return str(r[1])
	return "TAG_HELD"

func _tag_color(tag: String) -> Color:
	return Color(0.62, 0.38, 0.10) if tag == "TAG_PRODUCE" else (Color(0.16, 0.34, 0.52) if tag == "TAG_DEMAND" else INK_SOFT)

func _tile(gid: String, tag: String) -> Control:
	var GS = GameState
	var lock: Array = GS.buy_lock(port_id, gid)
	var have := int(GS.cargo.get(gid, 0))
	var b := Button.new()
	b.custom_minimum_size = Vector2(120, 122) if _narrow() else Vector2(142 if fr == null else 118, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	var chosen := gid == sel_gid
	sb.bg_color = Color(1.0, 0.97, 0.88, 0.55) if not chosen else Color(1.0, 0.90, 0.62, 0.85)
	sb.border_color = _tag_color(tag) if not chosen else Color(0.55, 0.32, 0.05)
	sb.set_border_width_all(3 if chosen else 1)
	sb.set_corner_radius_all(8)
	for k in ["normal", "hover", "pressed", "focus"]:
		var st := sb.duplicate() as StyleBoxFlat
		if k == "hover":
			st.bg_color = st.bg_color.lightened(0.15)
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(func():
		msg.text = ""
		sel_gid = gid
		qty = 1
		refresh()
		if _narrow(): fr.show_pop(true))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 4
	v.offset_bottom = -4
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var tg := _label(L.t(tag), 11 if _narrow() else 13, _tag_color(tag))
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tg)
	if have > 0:
		top.add_child(_label("×%d" % have, 14, INK))
	var icon := TextureRect.new()
	icon.texture = GoodIcon.texture3d(gid, port_id, (GameState.port(port_id).get("produces", []) as Array).has(gid))
	# Desktop page fitting can reduce a card below its nominal 150 px.
	# Let the art use the remaining height after tag, name and price, not push them out.
	icon.custom_minimum_size = Vector2(0, 42 if _narrow() else 0)
	if not _narrow(): icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not lock.is_empty():
		icon.modulate = Color(0.55, 0.55, 0.55, 0.8)
	v.add_child(icon)
	var nm := _label(GS.good_name(gid), 13 if _narrow() else 16, INK)
	nm.clip_text = true
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if L.title_font:
		nm.add_theme_font_override("font", L.title_font)
	v.add_child(nm)
	var pr := HBoxContainer.new()   # 값은 두카트 그림 + 숫자, 못 사는 것은 자물쇠
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 3)
	var pi := TextureRect.new()
	pi.texture = UISkin.icon("coin" if lock.is_empty() else "lock")
	pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pi.custom_minimum_size = Vector2.ONE * (15.0 if _narrow() else 20.0)
	pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.add_child(pi)
	if lock.is_empty():
		var pt := _label(str(GS.buy_price(port_id, gid)), 13 if _narrow() else 16, Color(0.45, 0.30, 0.10))
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.add_child(pt)
	v.add_child(pr)
	for c in v.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _detail(gid: String, tag: String, nar: bool) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(box)
	_detail_into(box, gid, tag, nar)

func _detail_into(box: VBoxContainer, gid: String, tag: String, nar: bool) -> void:
	var GS = GameState
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.96, 0.86, 0.0)
	sb.border_color = Color(0.55, 0.40, 0.22, 0.0)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	bg.add_theme_stylebox_override("panel", sb)
	box.add_child(bg)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	bg.add_child(col)
	var headr := HBoxContainer.new()
	headr.add_theme_constant_override("separation", 12)
	col.add_child(headr)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	headr.add_child(hv)
	var nm := _label(GS.good_name(gid), 22 if nar else 26, INK)
	if L.title_font:
		nm.add_theme_font_override("font", L.title_font)
	var nmrow := HBoxContainer.new()
	hv.add_child(nmrow)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nmrow.add_child(nm)
	var xb := UISkin.button(L.t("CLOSE"), "paper", Vector2(104, 54))
	xb.visible = fr == null
	xb.add_theme_font_size_override("font_size", 15)
	xb.pressed.connect(func():
		sel_gid = ""
		refresh())
	nmrow.add_child(xb)
	var gd: Dictionary = GS.data.get("Goods", {}).get(gid, {})
	hv.add_child(_label(L.t(tag) + " · " + L.t("RK_" + str(gd.get("resourceKind", "manufactured"))), 15, _tag_color(tag)))
	var have := int(GS.cargo.get(gid, 0))
	var basis := float(GS.basis.get(gid, 0.0))
	var bp: int = GS.buy_price(port_id, gid)
	var sp: int = GS.sell_price(port_id, gid)
	var base := float(gd.get("basePrice", bp))
	var cheap := bp < base * 0.9
	var dear := bp > base * 1.1
	# 도감 설명(원판 KnowledgeCards: 상품의 지식 카드) — 용도·이야기, 출처, 생산·수요 항구 수
	var gi: Dictionary = GS.data.get("GoodsInfo", {}).get(gid, {})
	if not gi.is_empty():
		var dbox := PanelContainer.new()
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(0.55, 0.40, 0.22, 0.10)
		dsb.set_corner_radius_all(8)
		dsb.set_content_margin_all(8)
		dbox.add_theme_stylebox_override("panel", dsb)
		var dv := VBoxContainer.new()
		dv.add_theme_constant_override("separation", 2)
		dbox.add_child(dv)
		var dt := _label(L.t("INFO_CARD", {"name": _gi_text(str(gi.get("cardName", "")))}), 14 if nar else 15, Color(0.45, 0.30, 0.10))
		dv.add_child(dt)
		var dd := _label(_gi_text(str(gi.get("desc", ""))), 14 if nar else 17, INK)
		dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(dd)
		var np := 0
		var nd := 0
		for p_ in GS.data.get("Ports", {}).values():
			if (p_.get("produces", []) as Array).has(gid):
				np += 1
			if (p_.get("demands", []) as Array).has(gid):
				nd += 1
		dv.add_child(_label(L.t("INFO_SOURCE", {"src": _gi_text(str(gi.get("source", ""))), "np": np, "nd": nd}), 13 if nar else 14, INK_SOFT))
		col.add_child(dbox)
	hv.add_child(_label(L.t("DETAIL_CHEAP") if cheap else (L.t("DETAIL_DEAR") if dear else L.t("DETAIL_FAIR")), 15, Color(0.18, 0.45, 0.18) if cheap else (Color(0.62, 0.15, 0.08) if dear else INK_SOFT)))
	var prices := HBoxContainer.new()
	prices.add_theme_constant_override("separation", 18)
	if nar:
		prices.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		headr.add_child(prices)
	else:
		col.add_child(prices)
	prices.add_child(_price_box(L.t("BUY"), bp, Color(0.55, 0.33, 0.05)))
	prices.add_child(_price_box(L.t("SELL"), sp, Color(0.16, 0.30, 0.52)))
	var info := L.t("HAVE", {"n": have})
	if have > 0 and basis > 0.0:
		var d := sp - int(floor(sp * GS.tariff_rate(port_id))) - int(round(basis))
		info += "  ·  " + L.t("DETAIL_BASIS", {"n": int(round(basis))}) + "  ·  " + (("▲%d" % d) if d >= 0 else ("▼%d" % -d))
	col.add_child(_label(info, 16, INK))
	var lock: Array = GS.buy_lock(port_id, gid)
	if not lock.is_empty():
		var lk := _label(L.t(lock[0], lock[1]), 15, Color(0.55, 0.20, 0.10))
		lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(lk)
	# 수량: - n +  (최대 = 살 수 있는 만큼 / 가진 만큼)
	var max_buy := 0
	if bp > 0:
		max_buy = mini(int(GS.coins / bp), GS.cargo_cap() - GS.cargo_used())
	var max_n := maxi(1, maxi(max_buy, have))
	qty = clampi(qty, 1, max_n)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 8)
	qrow.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(qrow)
	var minus := UISkin.button("-", "paper", Vector2(64 if fr == null else 52, 52))
	minus.pressed.connect(func():
		qty = maxi(1, qty - 1)
		refresh())
	qrow.add_child(minus)
	var ql := _label(L.t("QTY_N", {"n": qty}), 20, INK)
	ql.custom_minimum_size = Vector2(70 if fr == null else 52, 0)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qrow.add_child(ql)
	var plus := UISkin.button("+", "paper", Vector2(64 if fr == null else 52, 52))
	plus.pressed.connect(func():
		qty = mini(max_n, qty + 1)
		refresh())
	qrow.add_child(plus)
	var mx := UISkin.button(L.t("QTY_MAX"), "paper", Vector2(84, 52))
	mx.add_theme_font_size_override("font_size", 15)
	mx.pressed.connect(func():
		qty = max_n
		refresh())
	qrow.add_child(mx)
	# 흥정(원판 Trade.Haggle 미니게임): 물건마다 이 항구에서 한 번, 성공하면 다음 구매 합계 할인
	var dpct: int = GS.haggle_deal_pct(gid)
	var hblk: String = GS.haggle_block(gid)
	if dpct > 0:
		col.add_child(_label(L.t("HAG_DEAL_ON", {"n": dpct}), 16, Color(0.18, 0.45, 0.18)))
	var hb := UISkin.button(L.t("HAG_BTN") if hblk == "" else L.t(hblk), "ink" if hblk == "" else "paper", Vector2(160, 52))
	hb.add_theme_font_size_override("font_size", 15)
	hb.disabled = hblk != ""
	hb.pressed.connect(func(): _open_haggle(gid))
	col.add_child(hb)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 10)
	if nar:  # 폰: 수량과 사기·팔기를 한 줄에
		qrow.add_child(act)
		act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		col.add_child(act)
	var bb := UISkin.button(L.t("BUY_N", {"n": qty, "total": _commas(bp * qty)}), "gold" if lock.is_empty() else "paper", Vector2(160 if fr == null else 120, 60))
	bb.add_theme_font_size_override("font_size", 16)
	bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bb.disabled = not lock.is_empty() or max_buy <= 0
	bb.pressed.connect(func(): _act(GS.buy(port_id, gid, qty)))
	act.add_child(bb)
	var sbtn := UISkin.button(L.t("SELL_N", {"n": mini(qty, maxi(have, 1))}), "ink", Vector2(140 if fr == null else 110, 60))
	sbtn.add_theme_font_size_override("font_size", 16)
	sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sbtn.disabled = have <= 0
	sbtn.pressed.connect(func(): _act(GS.sell(port_id, gid, mini(qty, int(GS.cargo.get(gid, 0))))))
	act.add_child(sbtn)

func _open_haggle(gid: String) -> Control:
	if not GameState.haggle_start(gid):
		return null
	var h = load("res://scripts/haggle_ui.gd").new()
	h.setup(gid, port_id)
	h.finished.connect(func(pct: int):
		GameState.haggle_finish(gid, pct)
		refresh()
		msg.text = L.t("HAG_MSG_WIN", {"good": GameState.good_name(gid), "n": pct}) if pct > 0 else L.t("HAG_RES_LOSE"))
	add_child(h)
	return h

static var _gi_tr := {}

## 도감 문장 번역: 원판 한국어 원문 → data/goods_info_i18n.json(없으면 원문)
func _gi_text(ko: String) -> String:
	if L.lang == "ko" or ko == "":
		return ko
	if _gi_tr.is_empty():
		var f := FileAccess.open("res://data/goods_info_i18n.json", FileAccess.READ)
		_gi_tr = JSON.parse_string(f.get_as_text()) if f else {"_": {}}
	return str(_gi_tr.get(ko, {}).get(L.lang, ko))

func _rarity_color(r: String) -> Color:
	match r:
		"Uncommon": return Color(0.22, 0.52, 0.28)
		"Rare": return Color(0.18, 0.38, 0.70)
		"Epic": return Color(0.48, 0.25, 0.62)
		"Legendary": return Color(0.80, 0.55, 0.10)
	return Color(0.48, 0.38, 0.26)

func _rarity_stars(r: String) -> int:
	return {"Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5}.get(r, 1)

func _price_box(label: String, n: int, color: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.add_child(_label(label, 14, INK_SOFT))
	var p := _label(L.t("TILE_PRICE", {"n": n}), 28, color)
	if L.title_font:
		p.add_theme_font_override("font", L.title_font)
	v.add_child(p)
	return v

func _act(err: String) -> void:
	var map := {"돈이 모자라요": "ERR_COINS", "화물칸이 가득 찼어요": "ERR_CARGO", "팔 물건이 없어요": "ERR_NONE"}
	msg.text = L.t(map[err]) if map.has(err) else err
	Sfx.play("coin" if err == "" else "deny")
	if err == "" and GameState.last_haggle_saved > 0:
		msg.text = L.t("HAG_SAVED", {"n": GameState.last_haggle_saved})
	if err == "" and GameState.last_tariff > 0:
		msg.text = L.t("TARIFF_PAID", {"n": GameState.last_tariff})
	if err == "" and GameState.last_rep_up:
		msg.text += ("\n" if msg.text != "" else "") + L.t("REP_UP")
	for lu in GameState.last_level_up:
		msg.text += ("\n" if msg.text != "" else "") + L.t("CAREER_UP", {"name": L.t("CAREER_" + str(lu[0])), "lv": int(lu[1])})
	if err != "" and GameState.last_done > 0:
		msg.text += "  " + L.t("PARTIAL", {"n": GameState.last_done})
	for m in GameState.Saga.settle():
		msg.text += ("\n" if msg.text != "" else "") + L.t(m[0], m[1])
	if fr and (fr.product_pop or (_narrow() and err == "")) and msg.text != "":
		fr.toast(msg.text)
		msg.text = ""
	refresh()

func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ---------- 이야기: 길잡이 줄 · 사람들 탭 · 도착하면 찾아오는 일 ----------
const Saga = preload("res://scripts/saga.gd")
const StoryScene = preload("res://scripts/story_scene.gd")
const Faces = preload("res://scripts/faces.gd")

## 지금 이야기에서 할 일 한 줄 + 바로 가기
func _guide_row() -> void:
	if is_instance_valid(guide_header) and guide_header.get_parent() == null: guide_header.queue_free()
	guide_header = null
	var g: Dictionary = Saga.guide()
	if g.is_empty():
		return
	var btns: Array = []
	var to := str(g.tab)
	var action := str(g.get("action", ""))
	if action == "route":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			_guide_route.call_deferred(str(g.port))
			return ["", {}], 110))
	elif action == "creditor":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			tab = "people"
			page["people"] = 0
			var d: Dictionary = Saga.drama()
			picked["people"] = L.t("DR_CARD", {"who": str(Saga.nation().creditor), "n": _commas(int(d.debt))})
			if _narrow() and fr: fr.show_pop.call_deferred(true)
			return ["", {}], 110))
	elif action == "home_quest":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			_focus_home_quest(str(g.quest))
			return ["", {}], 110))
	elif action == "growth_crew":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			tab = "people"
			page[tab] = 0
			picked[tab] = str(g.crew_name)
			if _narrow() and fr: fr.show_pop.call_deferred(true)
			return ["", {}], 110))
	elif action == "growth_board":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			_board().chosen = str(g.crew_id)
			return ["", {}], 110))
	elif action == "growth_refit":
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			tab = "refit"
			page[tab] = 0
			if bool(g.get("plate", false)):
				var plates: Array = Combat.load_data().get("Plating", [])
				if not plates.is_empty(): picked[tab] = L.t("RP_1") + "  " + L.t("RF_HULL", {"n": roundi(float(plates[0].hull) * 100.0)})
			else: picked[tab] = L.t("SUB_REFIT")
			if _narrow() and fr: fr.show_pop.call_deferred(true)
			return ["", {}], 110))
	elif action in ["growth_good", "growth_goods"]:
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			tab = "goods"
			page[tab] = 0
			sel_gid = str(g.get("good", ""))
			qty = 1
			if _narrow() and fr and sel_gid != "": fr.show_pop.call_deferred(true)
			return ["", {}], 110))
	elif to != tab and tab_btns.has(to) and (str(g.port) == "" or str(g.port) == port_id):
		btns.append(_btn(L.t("GD_GO"), "gold", true, func():
			tab = to
			if g.has("good"):
				sel_gid = str(g.good)
			return ["", {}], 110))
	# 모든 탭에서 같은 한 줄 길잡이. 상품/의뢰 카드를 차지하지 않으며 긴 조건은 눌러 전체를 읽는다.
	var nar := _narrow()
	var in_header := fr != null and tab == "goods"
	var strip_height := 52 if nar else (36 if in_header else 44)
	var box := PanelContainer.new()
	box.set_meta("pin", true)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin := UISkin.card(true)
	skin.content_margin_left = 4
	skin.content_margin_right = 4
	skin.content_margin_top = 0
	skin.content_margin_bottom = 0
	box.add_theme_stylebox_override("panel", skin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var detail := Button.new()
	detail.flat = true
	detail.text = "%s · %s" % [L.t("GD_TITLE"), str(g.text)]
	detail.icon = UISkin.icon("compass")
	detail.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail.alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail.expand_icon = true
	detail.add_theme_constant_override("icon_max_width", 24 if nar else 28)
	detail.add_theme_font_size_override("font_size", 15 if nar else 17)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: detail.add_theme_color_override(state, INK)
	detail.custom_minimum_size = Vector2(0, strip_height)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.clip_text = true
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.tooltip_text = str(g.text)
	detail.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail.pressed.connect(func():
		if fr:
			msg.text = ""
			_side({"head": L.t("GD_TITLE") + (" · " + str(g.who) if str(g.who) != "" else ""), "body": str(g.text), "facts": [], "buttons": [], "art": UISkin.icon("compass")}))
	row.add_child(detail)
	for b0 in btns:
		b0.custom_minimum_size = Vector2(110 if nar else 120, strip_height)
		b0.add_theme_font_size_override("font_size", 15 if nar else 17)
		b0.clip_text = true
		b0.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(b0)
	if in_header:
		guide_header = box
	else:
		list.add_child(box)


## 항로 선택까지만. 출항은 기존 해도의 단추에서 선장이 직접 결정한다.
func _guide_route(pid: String) -> void:
	var m := get_tree().current_scene
	if m == null or not m.has_method("_open_map"): return
	var chart: Variant = m.get("map_ui")
	if not is_instance_valid(chart) or not chart.has_method("select_guide_port"): return
	if is_instance_valid(walk): _end_walk()
	closed.emit()
	m._open_map.call_deferred()
	chart.call_deferred("select_guide_port", pid)


func _focus_home_quest(qid: String = "hm_noble_1") -> void:
	if not qid.begins_with("hm_noble_"): return
	var q := Quests.by_id(qid)
	if q.is_empty() or GameState.quest_visible(q) != "": return
	_arrival_walk_pending = false
	panel_box.visible = true
	dim.visible = true
	recipe_jump = ""
	scholar_jump = ""
	tab = "quest"
	q_only = "focus"
	page["quest"] = 0
	picked["quest"] = Quests.text(q, "name")
	if _narrow() and fr: fr.show_pop.call_deferred(true)


func _after_debt_receipt() -> void:
	# 아직 서막 중이면 기존 길잡이가 그 차례를 먼저 안내한다.
	_focus_home_quest()
	refresh()


func _play(spec: Dictionary, after := Callable()) -> void:
	if scene_node and is_instance_valid(scene_node):
		scene_node.queue_free()
	var sc := StoryScene.new()
	scene_node = sc
	add_child(sc)
	var stage: bool = str(spec.get("cine", "port")) != ""   # 3D 무대가 보이게 창을 잠시 치운다
	dim.visible = not stage and not _arrival_walk_pending
	panel_box.visible = not stage and not _arrival_walk_pending
	sc.play(spec)
	sc.closed.connect(func(_i):
		scene_node = null
		dim.visible = not _arrival_walk_pending
		panel_box.visible = not _arrival_walk_pending
		var add: Array = Saga.settle().map(func(m): return L.t(m[0], m[1]))
		refresh()
		if not add.is_empty():
			msg.text = "\n".join(add)
		if after.is_valid():
			after.call())


## 도착하면: 빚 기간 사건(밀린 것 차례로) → 역사 사건이나 찾아온 인물 중 하나(원판: 한 방문에 하나)
func _story_queue() -> void:
	if not visible or (scene_node and is_instance_valid(scene_node)) or GameState.no_save and not OS.get_cmdline_user_args().has("--shot-story"):
		return
	if load("res://scripts/village.gd").live():   # 서막 첫머리: 마을 한 바퀴를 마치고(또는 접고) 나서 장사가 열린다
		open_village()
		return
	for m in Saga.settle():
		msg.text += ("\n" if msg.text != "" else "") + L.t(m[0], m[1])
	var d: Dictionary = Saga.drama()
	if not d.is_empty() and not (d.pending as Array).is_empty():
		var id := str(d.pending.pop_front())
		GameState.save_game()
		_play(StoryScene.of_debt(id), _story_queue)
		return
	if GameState.Post.prologue_done() and str(GameState.saga.family) == "":   # 서막이 끝나면: 어린 시절 한 장면에서 집안을 고르고 본편이 열린다
		_play(load("res://scripts/opening_ui.gd").family_spec(), func():
			_focus_home_quest()
			refresh()
			if _arrival_walk_pending: _step_out())
		return
	var Lead = load("res://scripts/lead.gd")   # 동료가 다음 할 일을 말로 이끈다
	var ld: String = Lead.due()
	if ld != "":
		var back := is_instance_valid(walk) and not panel_box.visible
		_play(Lead.spec(ld), func():
			if back:
				dim.visible = false
				panel_box.visible = false
				if is_instance_valid(walk): walk._aim()
			_story_queue())
		return
	if str(GameState.saga.auto_port) == port_id:
		_step_out()
		return
	var h := Saga.hist_tick()
	if h != "":
		_play(StoryScene.of_history(Saga.hist_event(h)), _story_queue)
		return
	var a := Saga.auto_story()
	GameState.saga.auto_port = port_id
	if a != "":
		_play(StoryScene.of_story(Saga.event(a)), _story_queue)
		return
	_step_out()

## 정상 항해를 마치면 반드시 실제 부두에 내린다. 일반 정박은 기존 걷기 설정을 따른다.
var _stepped := ""
var _arrival_walk_pending := false
func _step_out() -> void:
	if not _arrival_walk_pending and (_stepped == "%s|%d" % [port_id, GameState.day] or not bool(L._load_settings().get("walk", true))): return
	if is_instance_valid(walk):
		_arrival_walk_pending = false
		return
	var m := get_tree().current_scene
	if m == null or str(m.get("shot_path")) != "" or GameState.no_save: return
	if _arrival_walk_pending and _focus_arrival_mail(): return
	_stepped = "%s|%d" % [port_id, GameState.day]
	open_walk()
	if is_instance_valid(walk): _arrival_walk_pending = false


func _quest_choice(q: Dictionary) -> void:
	var f: Texture2D = Faces.npc(str(q.speaker), port_id) if q.get("speaker") != null else null
	var pages: Array = []
	for part in Quests.text(q, "hook").split("\n관련 백과")[0].split("\n\n"):
		pages.append({"who": str(q.get("speaker", "")) if q.get("speaker") != null else "", "role": str(q.get("speakerRole", "")) if q.get("speakerRole") != null else "", "face": f, "text": part})
	_play({"title": Quests.text(q, "name"), "chapter": GameState.port_name(port_id), "mood": "warm", "cine": "port", "pages": pages, "choices": (q.choices as Array).map(func(c): return {"label": str(c.label)}),
		"choose": func(i):
			var r: Array = GameState.quest_choose(str(q.id), i)
			return {"ok": r[0] == "Q_CHOSEN", "result": str(r[1].get("text", "")), "msgs": [], "why": r}})


## 기존 채무 결제는 한 번만 호출. 성공한 경우에만 장부 확인 이야기를 보여 준다.
func _repay_debt() -> Array:
	var result: Array = Saga.pay()
	if not result.is_empty() and str(result[0]) in ["DR_PAID", "DR_LATE"]:
		var n: Dictionary = Saga.nation()
		var d: Dictionary = Saga.drama()
		var late: bool = str(result[0]) == "DR_LATE"
		var scene := {"title": L.t("DR_RECEIPT"), "chapter": GameState.port_name(GameState.port_id), "mood": "warm", "cine": "port",
			"pages": [
				{"who": str(n.creditor), "role": str(n.creditorTitle), "face": Faces.cast("creditor"), "mood": "warm", "sfx": "paper", "text": L.t("DR_RECEIPT_LATE" if late else "DR_RECEIPT_OK", {"n": _commas(int(d.debt))})},
				{"who": "", "face": null, "mood": "dawn", "text": L.t(str(result[0]), result[1])}],
			"choices": [], "last": L.t("CLOSE")}
		_play.call_deferred(scene, _after_debt_receipt)
	return result


func _people_tab() -> void:
	var GS = GameState
	var d: Dictionary = Saga.drama()
	if not d.is_empty() and not d.paid:
		var why: Array = Saga.pay_block()
		var n: Dictionary = Saga.nation()
		_card(L.t("DR_CARD", {"who": str(n.creditor), "n": _commas(int(d.debt))}), L.t("DR_LEFT", {"days": maxi(0, int(d.deadline) - GS.day)}) if why.is_empty() else L.t(why[0], why[1]) + "  " + L.t("DR_LEFT", {"days": maxi(0, int(d.deadline) - GS.day)}),
			[_btn(L.t("DR_PAY"), "gold", why.is_empty(), _repay_debt)], Faces.cast("creditor"), Color(0.70, 0.20, 0.14))
	var h := str(GS.saga.history.pending)
	if h != "":
		var he: Dictionary = Saga.hist_event(h)
		_card("%d · %s" % [int(he.year), str(he.title)], str(he.text), [_btn(L.t("ST_MEET"), "gold", true, func(): _play(StoryScene.of_history(he)); return ["", {}])], UISkin.icon("book"), Color(0.20, 0.33, 0.52))
	for e in Saga.stories_here():
		_card(str(e.title), str(e.npc) + (" · " + str(e.chapter) if e.get("chapter") != null else ""), [_btn(L.t("ST_MEET"), "gold", true, func(): _play(StoryScene.of_story(e)); return ["", {}])], Faces.npc(str(e.npc), port_id, " ".join(e.lines)), Color(0.86, 0.60, 0.16))
	_voyager_cards()
	# 동료
	list.add_child(_label(L.t("CR_HEAD", {"n": GS.saga.companions.size(), "max": Saga.slots()}), 18, INK_SOFT))
	_card(L.t("CB_TITLE"), L.t("CB_DESC"), [_btn(L.t("CB_OPEN"), "gold", true, func():
		_board()
		return ["", {}])], UISkin.icon("crew"), Color(0.20, 0.33, 0.52))
	for id in GS.saga.companions:
		var c: Dictionary = Saga.comp(str(id))
		var st := Saga.seat_of(str(id))
		var good := st == str(Saga.data().seat.get(str(id), ""))
		_card(str(c.name), L.t("CR_LINE", {"seat": Saga.station_name(st), "fit": L.t("CR_FIT" if good else "CR_UNFIT"), "aff": Saga.affinity(str(id))}) + "\n" + str(c.summary),
			[_btn(L.t("CR_TALK"), "gold", true, func(): _talk(str(id)); return ["", {}], 110), _btn(L.t("CR_SEAT"), "paper", true, func():
				_board().chosen = str(id)
				return ["", {}], 110)], Faces.crew(str(id)))
	# 영입: 지금 되는 사람 먼저, 조건이 남은 사람은 까닭과 함께
	var rows: Array = []
	for c in Saga.data().companions:
		if str(c.get("scholarId", "")) != "" or (c.get("nation") != null and str(c.nation) != GS.nation_id) or GS.saga.companions.has(str(c.id)):
			continue
		var why: Array = Saga.recruit_block(c)
		rows.append([0 if why.is_empty() else 1, c, why])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for r in rows:
		var c: Dictionary = r[1]
		_card(str(c.name), str(c.summary) + ("\n" + L.t(r[2][0], r[2][1]) if not r[2].is_empty() else ""), [_btn(L.t("CR_JOIN_BTN", {"n": int(c.fee)}), "gold", r[2].is_empty(), func(): return Saga.recruit(str(c.id)))], Faces.crew(str(c.id)))
	# 이 항구에서 알게 된 역사 인물
	var known: Array = Saga.people_known()
	list.add_child(_label(L.t("PP_HEAD", {"n": known.size(), "max": Saga.data().people.size()}), 18, INK_SOFT))
	for p in known:
		if p.get("via") is Dictionary and str(p.via.get("port", "")) == port_id:
			var fresh: bool = not GS.saga.people_talked.has(str(p.id))
			_card("%s (%d~%d)" % [str(p.name), int(p.born), int(p.died)], str(p.bio) + "\n" + str(p.legacy) + ("" if fresh or p.get("line") == null else "\n\"" + str(p.line) + "\""), [_btn(L.t("CR_TALK"), "gold", true, func():
				var r: Array = Saga.people_talk(str(p.id))
				return r if not r.is_empty() else ["", {}], 110)] if fresh else [], UISkin.icon("book"))
	var n := known.size()
	for t in Saga.data().peopleTiers:
		if n >= int(t.need) and not GS.saga.people_claimed.has(str(int(t.need))):
			_card(L.t("PP_READY", {"n": int(t.need)}), "", [_btn(L.t("Q_CLAIM"), "gold", true, func(): return Saga.people_claim())], UISkin.icon("star"))
			break


# ---------- 광장: 그 나라 말을 배우는 자리(scripts/tongues.gd) ----------
var _said := {}            # 방금 들은 말
var _quiz: Array = []      # [[소리, 번호], …]
var _quiz_at := 0
var _quiz_right := 0

func _book_tab() -> void:
	_card(L.t("SUB_ASSET_REVIEW"), L.t("ASSET_REVIEW_HELP"), [_btn(L.t("SUB_ASSET_REVIEW"), "gold", true, func():
		_open_asset_review()
		return ["", {}])], UISkin.icon("book"))
	var AB = load("res://scripts/album.gd")
	var an := [0, 0]
	for l in AB.LANDS:
		var q: Array = AB.count(l)
		an = [an[0] + q[0], an[1] + q[1]]
	_card(L.t("GT_TITLE"), L.t("GT_HELP"), [_btn(L.t("AL_OPEN"), "gold", true, func():
		_open_tree()
		return ["", {}])], UISkin.icon("find"))
	_card(L.t("AL_TITLE"), L.t("AL_SUM", {"n": an[0], "all": an[1]}) + "\n" + L.t("AL_HELP"), [_btn(L.t("AL_OPEN"), "gold", true, func():
		_open_album()
		return ["", {}])], load("res://assets/tablegame/back_%s.webp" % AB.land_of(port_id)))

func _talk_tab() -> void:
	var TG = GameState.Tongues
	var t: String = TG.of_port(port_id)
	var lv: int = TG.level(t)
	var x: int = TG.xp(t)
	var mine: bool = t == TG.native()
	var next: int = TG.NEED[mini(lv + 1, 5)]
	list.add_child(_label("%s · %s" % [TG.label(t), L.t("TG_LV_%d" % lv)], 22, INK))
	if not mine and lv < 5:
		var bar := ProgressBar.new()
		bar.min_value = TG.NEED[lv]
		bar.max_value = next
		bar.value = x
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		list.add_child(bar)
	if not _quiz.is_empty(): _quiz_card(t)
	# 방금 들은 말: 모르는 낱말은 그 나라 소리로 들린다
	if not _said.is_empty() and str(_said.port) == port_id:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UISkin.card(_narrow()))
		var v := VBoxContainer.new()
		pc.add_child(v)
		v.add_child(_label(L.t(_said.who), 16, Color(0.52, 0.27, 0.08)))
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.add_theme_font_size_override("normal_font_size", 20)
		rt.add_theme_font_size_override("italics_font_size", 20)
		rt.add_theme_color_override("default_color", INK)
		rt.text = "“" + TG.hear(str(_said.text), t) + "”"
		v.add_child(rt)
		list.add_child(pc)
	# 넓은 광장 탭은 말 배우기·놀이 중심. 실제 방과 거리는 방문 책갈피에 있다.
	_card(L.t("SUB_VISITS"), L.t("FAC_VISIT_HELP"), [_nav_btn("visits", "SUB_VISITS")], UISkin.icon("port"))
	_card(L.t("GF_HEAD"), L.t("GF_AUTO"), [_btn(L.t("GF_OPEN"), "gold", true, func():
		get_tree().current_scene.open_graphics()
		return ["", {}])], UISkin.icon("star"))
	var left: int = TG.talks_left(port_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	list.add_child(row)
	row.add_child(_btn(L.t("TG_TALK", {"n": left}), "gold", left > 0, func():
		var r: Dictionary = TG.talk(port_id, _rng_talk())
		if r.is_empty(): return ["", {}]
		_said = {"port": port_id, "who": r.who, "text": r.text}
		Sfx.play("paper")
		return r.msgs if not r.msgs.is_empty() else ["TG_HEARD_ONE", {}], 230))
	row.add_child(_btn(L.t("TG_QUIZ"), "gold", TG.quiz_ready(port_id) and _quiz.is_empty(), func():
		_quiz = TG.quiz(port_id, _rng_talk())
		_quiz_at = 0
		_quiz_right = 0
		return ["", {}], 230))
	_book_tab()
	# 아는 말 한눈에
	var perks := PackedStringArray()
	for i in range(1, 6): perks.append(("★ " if lv >= i else "· ") + L.t("TG_PERK_%d" % i))
	var pk := _label("\n".join(perks), 15, INK_SOFT)
	pk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(pk)
	var known := PackedStringArray()
	for k in TG.data().tongues:
		if TG.level(k) > 0: known.append("%s %s" % [TG.label(k), "★".repeat(TG.level(k)) + "·".repeat(5 - TG.level(k))])
	var kl := _label(L.t("TG_KNOWN") + "\n" + "\n".join(known), 15, INK_SOFT)
	list.add_child(kl)

func _board() -> Control:
	var b: Control = load("res://scripts/crew_board.gd").new()
	sub_view = b
	add_child(b)
	b.closed.connect(func():
		if sub_view == b: sub_view = null
		refresh.call_deferred())
	return b

func _puppy() -> Control:
	var v: Control = load("res://scripts/puppy_view.gd").new()
	_open_view(v)
	v.finished.connect(func(r: Dictionary):
		if not r.is_empty(): msg.text = L.t("PU_JOIN", r))
	v.open({})
	return v

## 항구 걷기: 부두를 걷다가 팻말에서 이 화면이 열리고, 닫으면 그 자리로 돌아간다
var walk: Control
func open_walk() -> void:
	if is_instance_valid(walk) or not visible or port_id != GameState.port_id: return
	dim.visible = false
	panel_box.visible = false
	walk = load("res://scripts/port_walk.gd").new()
	walk.market = self
	add_child(walk)
	walk.open(port_id)
	if not visibility_changed.is_connected(_walk_hidden): visibility_changed.connect(_walk_hidden)
	walk.visit.connect(_walk_visit)
	walk.sail.connect(func():
		_end_walk()
		closed.emit()
		var m := get_tree().current_scene
		if m and m.has_method("_open_map"): m._open_map.call_deferred())

func _walk_hidden() -> void:   # 배로 돌아가는 어떤 길이든 걷던 사람은 거둔다
	if not visible and is_instance_valid(walk): _end_walk()

func _end_walk() -> void:
	if is_instance_valid(walk): walk.queue_free()
	walk = null
	dim.visible = true
	panel_box.visible = true

## 안드로이드 뒤로 가기: 방 → 거리, 시설 → 거리, 메뉴 → 배
func go_back() -> bool:
	var table := _active_table()
	if is_instance_valid(table):
		table.emit_signal("closed")
		return true
	if is_instance_valid(room) and room.has_method("close_conversation") and room.close_conversation(): return true
	if is_instance_valid(sub_view) and sub_view.is_visible_in_tree():
		if not sub_view.is_queued_for_deletion():
			if sub_view.has_method("go_back"): sub_view.call("go_back")
			else: sub_view.emit_signal("closed")
		return true
	if fr and fr.pop:
		fr.show_pop(false)
		return true
	if is_instance_valid(room): _leave_room("")
	elif panel_box.visible: _shut()
	else: return false
	return true

func _walk_visit(what: String) -> void:
	if what.begins_with("room:"):
		open_room(what.substr(5))
		return
	if what == "fest":
		var v: Control = load("res://scripts/festival_view.gd").new()
		get_tree().root.disable_3d = false
		_open_view(v)
		v.open(port_id)
		v.finished.connect(func(_o): _walk_back.call_deferred())
		return
	dim.visible = true
	panel_box.visible = true
	tab = what.substr(4)
	refresh()

func _walk_back() -> void:
	var m := get_tree().current_scene
	var root: Node3D = m.get("port_root") if is_instance_valid(m) and m.has_method("_build_port") else null
	if is_instance_valid(walk) and is_instance_valid(root) and root.get_meta("home_signature", "") != GameState.Homes.exterior_key(port_id):
		var old_pos: Vector3 = walk.hero.position
		var old_yaw: float = walk.yaw
		_end_walk()
		await get_tree().process_frame
		open_walk()
		if is_instance_valid(walk):
			walk.hero.position = old_pos
			walk.yaw = old_yaw
	dim.visible = false
	panel_box.visible = false
	walk.rest(false)
	_story_queue.call_deferred()

func _shut() -> void:   # 닫기: 걷던 중이면 거리로, 아니면 배로
	if _return_to_home(): return
	if is_instance_valid(walk): _walk_back()
	else: closed.emit()

func open_village() -> Control:
	if village_node and is_instance_valid(village_node): return village_node
	village_node = load("res://scripts/village_ui.gd").new()
	dim.visible = false
	panel_box.visible = false
	add_child(village_node)
	village_node.closed.connect(func():
		village_node.queue_free()
		village_node = null
		dim.visible = not _arrival_walk_pending
		panel_box.visible = not _arrival_walk_pending
		refresh()
		_story_queue.call_deferred())
	return village_node

var village_node: Control
## 들어가는 방(내 집·주점). 방 안의 일은 이미 있는 화면을 열고, 닫으면 방으로 돌아온다
var room: Control
var _home_return := false
func open_room(kind: String) -> Control:
	if is_instance_valid(room): return room
	if port_id != GameState.port_id or kind not in ["home", "tavern"]: return null
	_home_return = false
	if kind == "home" and not GameState.Homes.owned(port_id): return null
	room = load("res://scripts/room_view.gd").new()
	dim.visible = false
	panel_box.visible = false
	var lay := CanvasLayer.new()   # 지도·장부 단추보다 위
	lay.layer = 20
	add_child(lay)
	lay.add_child(room)
	room.open(kind, port_id)
	room.closed.connect(_leave_room.bind(""))
	room.act.connect(_room_act)
	return room

func _leave_room(to: String) -> void:
	if is_instance_valid(room): room.get_parent().queue_free()
	room = null
	if to == "" and is_instance_valid(walk):
		_walk_back()
		return
	dim.visible = true
	panel_box.visible = true
	if to != "": tab = to
	_refresh_home_exterior()
	refresh()

func _return_to_home() -> bool:
	if not _home_return: return false
	_home_return = false
	if GameState.port_id != port_id or not GameState.Homes.owned(port_id): return false
	return is_instance_valid(open_room("home"))

func refresh_home_look() -> void:
	if is_instance_valid(room) and room.kind == "home": room.refresh_captain_look()

func _room_act(what: String) -> void:
	if what.begins_with("home:"):
		if not is_instance_valid(room) or room.kind != "home" or not GameState.Homes.owned(port_id) or GameState.port_id != port_id: return
		var activity := what.trim_prefix("home:")
		var facilities: Dictionary = GameState.Homes.here(port_id).get("facilities", {})
		if activity == "cook" and int(facilities.get("kitchen", 0)) <= 0: return
		if activity == "workshop" and int(facilities.get("workbench", 0)) <= 0: return
		if not activity in ["cook", "workshop", "research", "crew", "inventory"]: return
		_home_return = true
		match activity:
			"cook", "workshop":
				life_focus = activity
				page["life"] = 0
				picked.erase("life")
				if activity == "cook": _select_local_recipe(port_id)
				_leave_room("life")
			"research":
				picked["facilities"] = L.t("KN_CARD")
				_leave_room("facilities")
			"crew":
				_leave_room("people")
			"inventory":
				_leave_room("people")
				_personal_items.call_deferred()
		return
	if what.begins_with("recipe:"):
		var qid := what.trim_prefix("recipe:")
		var q := Quests.by_id(qid)
		if q.is_empty() or qid != "q_tavern_%s_recipe" % port_id or str(q.get("portId", "")) != port_id or GameState.quest_visible(q) != "": return
		recipe_jump = qid
		scholar_jump = ""
		q_only = "focus"
		page["quest"] = 0
		picked["quest"] = Quests.text(q, "name")
		_leave_room("quest")
		if _narrow() and fr: fr.show_pop.call_deferred(true)
		return
	if what in ["cook", "workshop"]:
		life_focus = what
		page["life"] = 0
		picked.erase("life")
		if what == "cook": _select_local_recipe(port_id)
		_leave_room("life")
		return
	match what:
		"letters":
			_leave_room("")
			open_post()
		"album": _open_album()
		"look": captain_look.emit()
		"cards": room.pick(["TB_PAIRS", "TB_DUEL", "TB_LINEUP"], func(i): _open_table(["pairs", "duel", "lineup"][i]))
		"keeper": _leave_room("talk")
		"crew": _leave_room("people")
		"board": _leave_room("quest")

func _open_asset_review() -> Control:
	if is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion():
		return sub_view if sub_view.name == "AssetReview" else null
	var v: Control = load("res://scripts/asset_review.gd").new()
	v.name = "AssetReview"
	sub_view = v
	add_child(v)
	load("res://scripts/quiet.gd").hush(v)
	var vp_size := get_viewport_rect().size
	v.setup(minf(vp_size.x / 1280.0, vp_size.y / 720.0))
	v.tree_exiting.connect(func():
		if sub_view == v: sub_view = null)
	return v

func _open_album() -> Control:
	var v: Control = load("res://scripts/album_ui.gd").new()
	sub_view = v
	(room if is_instance_valid(room) else self).add_child(v)
	v.closed.connect(func():
		v.queue_free()
		refresh())
	return v

func _open_tree() -> Control:
	var v: Control = load("res://scripts/growth_tree.gd").new()
	sub_view = v
	add_child(v)
	v.closed.connect(func():
		v.queue_free()
		refresh())
	return v

var _table_session: Control
func _open_table(game: String) -> Control:
	if not game in ["pairs", "duel", "lineup"]: return null
	if is_instance_valid(_table_session) and not _table_session.is_queued_for_deletion():
		return _active_table()
	# A session stays alive across TableGame.again(), which creates a fresh
	# round under its parent and copies the existing closed/won connections.
	var holder := Control.new()
	holder.name = "TableSession"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	(room if is_instance_valid(room) else self).add_child(holder)
	_table_session = holder
	var v: Control = load("res://scripts/table_%s.gd" % game).new()
	holder.add_child(v)
	v.closed.connect(func():
		if is_instance_valid(holder): holder.queue_free()
		if _table_session == holder: _table_session = null
		refresh())
	holder.tree_exiting.connect(func():
		if _table_session == holder: _table_session = null)
	return v

func _active_table() -> Control:
	if not is_instance_valid(_table_session): return null
	for i in range(_table_session.get_child_count() - 1, -1, -1):
		var v := _table_session.get_child(i) as Control
		if is_instance_valid(v) and not v.is_queued_for_deletion() and v.has_signal("closed"): return v
	return null

func _rng_talk() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r

func _quiz_card(t: String) -> void:   # 낱말 맞추기: 소리를 듣고 뜻 고르기 다섯 번
	var TG = GameState.Tongues
	var q: Array = _quiz[_quiz_at]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UISkin.card(_narrow()))
	list.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	v.add_child(_label("%d/5" % (_quiz_at + 1), 14, INK_SOFT))
	var w := _label(str(q[0]), 34, Color(0.45, 0.20, 0.06))
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(w)
	var g := HBoxContainer.new()
	g.alignment = BoxContainer.ALIGNMENT_CENTER
	g.add_theme_constant_override("separation", 10)
	v.add_child(g)
	var opts: Array = [int(q[1])]
	var h := absi(hash(str(q[0])))
	while opts.size() < 3:
		h = (h * 31 + 7) % 1000003
		if not opts.has(h % 12): opts.append(h % 12)
	opts.sort_custom(func(a, b): return hash(str(a) + str(q[0])) < hash(str(b) + str(q[0])))
	for o in opts:
		g.add_child(_btn(TG.mean(o), "paper", true, func():
			var ok: bool = o == int(q[1])
			Sfx.play("coin" if ok else "deny")
			if ok: _quiz_right += 1
			_quiz_at += 1
			var said: Array = ["TG_QUIZ_OK" if ok else "TG_QUIZ_NO", {"w": str(q[0]), "m": TG.mean(int(q[1]))}]
			if _quiz_at < _quiz.size(): return said
			_quiz = []
			return [said] + TG.quiz_done(port_id, _quiz_right), 170))


func _talk(id: String) -> void:
	var c: Dictionary = Saga.comp(id)
	var r: Dictionary = Saga.talk(id, func(): return randf())
	var f: Texture2D = Faces.crew(id)
	var pages: Array = [{"who": str(c.name), "role": Saga.station_name(Saga.seat_of(id)), "face": f, "text": str(r.line) + "\n\n" + "  ·  ".join((r.msgs as Array).map(func(m): return L.t(m[0], m[1])))}]
	var spec := {"title": "", "mood": "dusk" if r.deep else "calm", "cine": "", "pages": pages, "choices": []}
	if not (r.ask as Dictionary).is_empty():
		pages.append({"who": str(c.name), "role": "", "face": f, "text": str(r.ask.q)})
		spec.choices = (r.ask.opts as Array).map(func(o): return {"label": str(o.text)})
		spec["choose"] = func(i):
			var a: Dictionary = Saga.talk_choice(id, i)
			return {"ok": not a.is_empty(), "result": str(a.get("line", "")), "msgs": a.get("msgs", []), "why": ["Q_CANT", {}]}
	_play(spec)


# ---------- 생활 탭: 조업 · 사냥 · 농사 · 공방 · 요리 개발(규칙은 scripts/life.gd) ----------
const Life = preload("res://scripts/life.gd")
var cook := {"base": "", "op": "add", "slot": 0}
var life_focus := ""
var recipe_jump := ""

## 고장 조리법이 실제로 열려 있을 때만 자동 선택한다.
func _select_local_recipe(pid: String) -> void:
	for b in Life.bases():
		if str(b.key) == "base:" + pid:
			cook.base = str(b.key)
			cook.op = "add"
			cook.slot = 0
			return

func _recipe_after_story(pid: String) -> void:
	if not is_visible_in_tree() or port_id != pid or not GameState.discovered.has("recipe_tavern_" + pid): return
	life_focus = "cook"
	_select_local_recipe(pid)
	page["life"] = 0
	picked.erase("life")
	tab = "life"
	refresh()


func _rank_text(kind: String) -> String:
	var r: Dictionary = Life.rank(kind)
	return L.t("LF_RANK", {"rank": L.t("LF_RANK_%d" % r.i), "n": r.n}) + (L.t("LF_RANK_NEXT", {"n": r.next}) if r.next > 0 else "")

func _open_view(v: Control) -> void:
	dim.visible = false
	panel_box.visible = false
	add_child(v)
	v.finished.connect(func(_out):
		dim.visible = true
		panel_box.visible = true
		var add: Array = Saga.settle().map(func(m): return L.t(m[0], m[1]))
		refresh()
		msg.text = "\n".join(add)
		if _out.has("dive_summary"): msg.text = str(_out.dive_summary) + "\n" + msg.text
		# Optional result shortcut, never reports or advances research for the player.
		if GameState.port_id == port_id and _out.get("fish_study_action", "") == "report" and GameState.has_scholar(port_id):
			_focus_facility.call_deferred(L.t("KN_CARD"))
		elif _out.get("fish_study_action", "") == "tree":
			_open_tree.call_deferred())

func _life_tab() -> void:
	var GS = GameState
	var filter_row := HFlowContainer.new()
	filter_row.set_meta("pin", true)
	filter_row.add_theme_constant_override("h_separation", 6)
	list.add_child(filter_row)
	for f in [["", "QF_ALL"], ["cook", "RM_COOK"], ["workshop", "LF_SHOP"], ["cards", "RM_CARDS"]]:
		var focus: String = f[0]
		var b := _btn(L.t(f[1]), "ink" if life_focus == focus else "paper", true, func():
			life_focus = focus
			page["life"] = 0
			picked.erase("life")
			return ["", {}], 115)
		b.custom_minimum_size.y = 52 if _narrow() else 46
		UISkin.flat_skin(b, "ink" if life_focus == focus else "paper")
		filter_row.add_child(b)
	if life_focus == "cook":
		_life_cooking()
		return
	if life_focus == "cards":
		_life_card_games()
		return
	if life_focus != "workshop":
		var h: Dictionary = Life.here()
		var LD = load("res://scripts/life_detail.gd")
		list.add_child(_label(LD.flavor("harvest", GS.day), 15, INK_SOFT))
		for o in LD.orders():   # 이웃 주문서: 돈은 받지 않고 단골 관계만 쌓인다
			_card(L.t("LD_ORDER", {"npc": o.npc, "bond": LD.bond(o.bond)}), L.t("LD_DONE") if o.done else L.t("LD_WANT", {"good": GS.good_name(str(o.good)), "n": o.qty, "have": int(GS.cargo.get(o.good, 0))}),
				[] if o.done else [_btn(L.t("LD_GIVE"), "gold", int(GS.cargo.get(o.good, 0)) >= int(o.qty), func(): return LD.deliver(o))], GoodIcon.texture3d(str(o.good), port_id, false), Color(0.62, 0.36, 0.22))
		if LD.market_day() and not LD.market().is_empty():
			_card(L.t("LD_MARKET"), "\n".join(LD.market().map(func(e): return "%s ×%d — %s" % [GS.good_name(str(e.good)), int(e.n), str(e.say)])), [], UISkin.icon("trade"), Color(0.86, 0.60, 0.16))
		# 두 방식은 같은 조업 횟수와 정산을 공유한다.
		var fishing_buttons: Array = []
		for method in ["FT_NET", "FT_SPEAR"]:
			fishing_buttons.append(_btn(L.t(method), "gold" if method == "FT_SPEAR" else "paper", Life.left_today("catch") > 0, func():
				var run: Dictionary = Life.fish_start(randi() % 1000000 + GS.day * 7919)
				if not run.is_empty():
					var v: Control = load("res://scripts/fishing_view.gd").new()
					_open_view(v)
					v.open(run, method == "FT_SPEAR")
				return ["", {}]))
		_card(L.t("LF_FISH") + " · " + str(h.sea), ", ".join(h.kinds) + " · " + L.t("LF_LEFT", {"n": Life.left_today("catch")}) + "\n" + _rank_text("catch"),
			fishing_buttons, GoodIcon.texture3d("fish", port_id, false), Color(0.20, 0.33, 0.52))
		var tidal_site: Dictionary = Life.tidal_site()
		if not tidal_site.is_empty():
			var known: bool = GS.discovered.has(Life.TIDAL_CARD)
			var why: Array = GS.site_block(tidal_site)
			var tidal_body := Life.tidal_word("done") if known else Life.tidal_word("intro") + " · " + L.t("LF_LEFT", {"n": Life.left_today("catch")})
			if not known and not why.is_empty(): tidal_body += "\n" + L.t(why[0], why[1])
			_card(Life.tidal_word("title"), tidal_body, [_btn(Life.tidal_word("done" if known else "title"), "gold", Life.tidal_available(), func():
				var run: Dictionary = Life.tidal_start()
				_show_explore_run(run)
				return ["", {}])], Explore.art(Life.TIDAL_CARD), Color(0.35, 0.45, 0.38))
		var Trap = preload("res://scripts/trap_fishing_view.gd")
		_card(Trap.word("title"), Trap.word("shared"), [_btn(Trap.word("title"), "gold", Life.left_today("catch") > 0, func():
			var run: Dictionary = Life.fish_start(randi() % 1000000 + GS.day * 7919)
			if not run.is_empty():
				var v: Control = Trap.new()
				_open_view(v)
				v.open(run)
			return ["", {}])], GoodIcon.texture3d("fish", port_id, false), Color(0.26,0.43,0.48))
		if GS.port_id == "muscat":
			var Dive = preload("res://scripts/dive_view.gd")
			_card(Dive.word("title"), Dive.word("locked"), [_btn(Dive.word("title"), "gold", Dive.available(), func():
				var v: Control = Dive.new()
				_open_view(v)
				v.open()
				return ["", {}])], GoodIcon.texture3d("pearls",port_id,false), Color(0.2,0.57,0.64))
		var beasts: Array = (h.common + h.rare).filter(Life.has_beast).map(func(id): return str(Life.data().species[id].name))
		_card(L.t("LF_HUNT") + " · " + str(h.ground), ", ".join(beasts) + ((" · " + L.t("LF_LEFT", {"n": Life.left_today("hunt")}) + "\n" + _rank_text("hunt")) if Life.hunt_open() else "\n" + L.t("LF_HUNT_SHUT")),
			[] if not Life.hunt_open() else [_btn(L.t("LF_HUNT_GO"), "gold", Life.left_today("hunt") > 0, func():
				var run: Dictionary = Life.hunt_start(randi() % 1000000 + GS.day * 7919)
				if not run.is_empty():
					var v: Control = load("res://scripts/hunt_view.gd").new()
					_open_view(v)
					v.open(run)
				return ["", {}])], UISkin.icon("paw"), Color(0.42, 0.52, 0.30))
		# 농사
		for f in Life.farm_sites():
			var st: Dictionary = Life.farm_state(f)
			var step := str(st.step)
			_card(L.t("LF_FARM", {"good": GS.good_name(str(f.good))}), (L.t("FM_%s_DESC" % step.to_upper(), {"good": GS.good_name(str(f.good)), "n": int(f.qty)}) if step != "" else L.t(st.why, st.args)) + "\n" + _rank_text("harvest"),
				[_btn(L.t("FM_%s" % step.to_upper()), "gold", true, func():
					if not step in ["plant", "tend", "harvest"]: return Life.farm_do(f)
					return _work({"kind": "orchard" if step == "harvest" and f.good == "apple" else step, "good": str(f.good), "title": L.t("FM_%s" % step.to_upper()) + " · " + GS.good_name(str(f.good)), "life": "harvest", "done": func(): return Life.farm_do(f)}))] if step != "" else [], GoodIcon.texture3d(str(f.good), port_id, false), Color(0.86, 0.60, 0.16) if step != "" else Color(0.66, 0.54, 0.38))
	# 공방
	var ws: Dictionary = Life.shop_step()
	if not ws.is_empty():
		var args: Dictionary = ws.get("args", {"port": GS.port_name(str(ws.port))})
		var blurb := L.t(str(ws.key) + "_DESC", args)
		if str(ws.get("note", "")) != "": blurb += "\n" + str(ws.note)
		var actions: Array = []
		if GS.port_id == str(ws.port):
			actions.append(_btn(L.t(str(ws.key)), "gold", ws.ok, func():
				if str(ws.key) == "WS_WEAVE":
					return _work({"kind": "craft", "good": "p_cloth_wool", "from": "wool", "title": L.t("WS_WEAVE"), "life": "craft", "lesson": 7, "done": func(): return Life.shop_go()})
				if bool(ws.get("trial", false)):
					var p: Dictionary = ws.plan
					return _work({"kind": "craft", "good": str(p.output), "from": str(p.raw), "title": L.t("WS_LOCAL_MAKE"), "life": "craft", "lesson": 7, "done": func(): return Life.shop_go()})
				return Life.shop_go()))
		_card(L.t("LF_SHOP"), blurb, actions, UISkin.icon("crate"))
		if str(ws.key) != "WS_LOCAL_SAVE_BLOCK" and not Life._shop_legacy() and str(Life.shop().get("stage", "")) == "":
			for p in Life.shop_local_options():
				var txt := L.t("WS_LOCAL_MATERIALS", Life.shop_local_args(p)) + "\n" + Life.shop_local_note(p)
				if str(p.extra) != "": txt += "\n" + L.t("WS_LOCAL_EXTRA", Life.shop_local_args(p))
				var btns: Array = []
				if bool(p.ok) and GS.port_id == str(p.home) and GS.has_scholar(str(p.home)) and str(p.recipe) != str(ws.get("plan", {}).get("recipe", "")):
					btns.append(_btn(L.t("WS_LOCAL_STUDY"), "gold", true, func(): return Life.shop_go(str(p.recipe))))
				_card(GS.good_name(str(p.output)), txt, btns, GoodIcon.texture3d(str(p.output), port_id, false))
	else:
		_card(L.t("LF_SHOP") + " · " + L.t("WS_SLOTS", {"n": (Life.shop().ports as Array).size(), "max": Life.shop_slots()}), _rank_text("craft"),
			[_btn(L.t("WS_OPEN"), "gold", true, func(): return Life.shop_open())] if not Life.shop_here() and (Life.shop().studies as Dictionary).has(port_id) else [], UISkin.icon("crate"))
		for w in Life.shop_list():
			var ins := " / ".join((w.inputs as Array).map(func(g): return GS.good_name(str(g)))) + " ×%d" % int(w.units)
			if w.get("extra") is Array:
				ins += " + " + " / ".join((w.extra as Array).map(func(g): return GS.good_name(str(g))))
			var btns: Array = []
			var note := ""
			if not Life.shop_knows(str(w.id)):
				var why: Array = Life.shop_study_block(w)
				note = L.t(why[0], why[1]) if not why.is_empty() else ""
				btns.append(_btn(L.t("WS_LEARN"), "gold", why.is_empty(), func(): return Life.shop_study(str(w.id))))
			elif Life.shop_here():
				var pk: Array = Life.shop_pick(w)
				btns.append(_btn(L.t("WS_MAKE", {"n": 1}), "gold", not pk.is_empty(), func(): return _craft(w, 1), 120))
				if not pk.is_empty() and int(pk[2]) > 1:
					btns.append(_btn(L.t("WS_MAKE", {"n": int(pk[2])}), "ink", true, func(): return _craft(w, int(pk[2])), 120))
			_card(str(w.name), L.t("WS_LINE", {"in": ins, "fee": int(w.fee)}) + ("\n" + note if note != "" else ""), btns, GoodIcon.texture3d(str(w.output), port_id, false))
	if life_focus != "workshop": _life_cooking()


## Existing tavern games are social/leisure life content; points and records unchanged.
func _life_card_games() -> void:
	# 주점의 놀이판: 걸린 것은 놀이 점수뿐(돈·물건과 바꿀 수 없다)
	var tb: Dictionary = GameState.saga.get("table", {})
	var games: Array = [["pairs", "TB_PAIRS"], ["duel", "TB_DUEL"], ["lineup", "TB_LINEUP"]]
	for g in games:
		var r: Dictionary = tb.get(g[0], {})
		_card(L.t("TB_PLACE") + " · " + L.t(g[1]), L.t("TB_LOG", {"w": int(r.get("w", 0)), "l": int(r.get("l", 0)), "b": int(r.get("best", 0))}) + "\n" + L.t("TB_NOTE"),
			[_btn(L.t("TB_PLAY"), "gold", true, func():
				_open_table(g[0])
				return ["", {}])], GameState.Explore.art({"pairs": "zoo_peacock", "duel": "relic_astrolabe", "lineup": "site_stonehenge"}[g[0]]))

func _life_cooking() -> void:
	var GS = GameState
	var bases: Array = Life.bases()
	var base: Dictionary = {}
	for r in bases:
		if str(r.key) == cook.base: base = r
	if base.is_empty():
		for r in bases:
			if str(r.key) == "base:" + port_id: base = r
	if base.is_empty() and not bases.is_empty(): base = bases[0]
	var body := _rank_text("cook")
	if not base.is_empty(): body += "\n" + str(base.name) + ": " + " + ".join((base.ings as Array).map(func(i): return Life.ing_name(str(i))))
	body += "\n" + L.t("CKX_RULE")
	var open := _btn(L.t("CKX_OPEN"), "gold", not bases.is_empty(), func():
		_open_cook_lab()
		return ["", {}])
	open.set_meta("cook_lab_open", true)
	_card(L.t("LF_COOK") + " · " + L.t("CK_BOOK", {"n": GS.saga.recipes.size()}), body, [open], UISkin.icon("food"))


func _open_cook_lab() -> void:
	if port_id != GameState.port_id or is_instance_valid(sub_view) and not sub_view.is_queued_for_deletion(): return
	var v: Control = load("res://scripts/cook_lab.gd").new()
	v.initial = cook.duplicate()
	sub_view = v
	add_child(v)
	v.closed.connect(func():
		v.queue_free()
		refresh())
	v.start.connect(func(state: Dictionary, what: String):
		v.queue_free()
		cook = state
		_cook(what))
	v.tavern.connect(func():
		v.queue_free()
		open_room("tavern"))
	v.trade.connect(func(gid: String):
		v.queue_free()
		if port_id != GameState.port_id or not _goods_for_port().any(func(r): return str(r[0]) == gid): return
		tab = "goods"
		sel_gid = gid
		qty = 1
		page["goods"] = 0
		refresh()
		if _narrow() and fr: fr.show_pop.call_deferred(true))


## 직접 하는 활동 화면. 끝까지 해야 done 이 불려 재료·값이 움직인다(그만두면 그대로)
func _work(job: Dictionary) -> Array:
	var v: Control = load("res://scripts/work_view.gd").new()
	_open_view(v)
	v.open(job)
	return ["", {}]

func _craft(w: Dictionary, n: int) -> Array:
	var pk: Array = Life.shop_pick(w)
	return _work({"kind": "craft", "good": str(w.output), "from": str(pk[0]) if not pk.is_empty() else "timber", "title": str(w.name), "life": "craft", "done": func(): return Life.shop_make(str(w.id), n)})

func _cook(what: String) -> Array:
	var ings: Array = []
	for b in Life.bases():
		if str(b.key) == cook.base: ings = (b.ings as Array).duplicate()
	if cook.op == "add": ings.append(what)
	elif cook.op == "swap" and int(cook.slot) < ings.size(): ings[int(cook.slot)] = what
	return _work({"kind": "cook", "good": "", "ings": ings, "title": L.t("LF_COOK"), "life": "cook", "done": _cook_done.bind(what)})

func _cook_done(what: String) -> Array:
	var r: Dictionary = Life.develop(cook.base, cook.op, int(cook.slot), what)
	if not r.ok:
		Sfx.play("deny")
		return [str(r.why), {}]
	Sfx.play("win")
	return ["CK_DONE", {"name": str(r.name), "stars": "★".repeat(int(r.stars)), "local": L.t("CK_LOCAL") if r.local else "", "legend": L.t("CK_LEGEND") if r.legend else ""}]


## 작은 단추 여러 개를 줄 바꿈으로: [글, 고름, 할 일]
func _flow(items: Array) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	f.set_meta("late", true)
	list.add_child(f)
	for it in items:
		var b := _btn(str(it[0]), "ink" if it[1] else "paper", true, it[2], 90)
		b.custom_minimum_size.y = (52 if tab == "life" else 40) if _narrow() else 46
		UISkin.flat_skin(b, "ink" if it[1] else "paper")
		f.add_child(b)

## 재해 구호와 큰 건물(박물관·천문대·연구소·미술관·학술원)
func _world_cards() -> void:
	var W = GameState.World
	for a in W.active():
		if W.region() != str(a.reg): continue
		var e: Dictionary = W.event(str(a.id))
		var id := int(a.wid)
		var body := (str(e.text).replace("{r}", W.reg_name(str(a.reg))) + "\n" if L.lang == "ko" else "") + L.t("WL_LEFT", {"n": int(a.end) - GameState.day}) + " · " + L.t("WL_GOODS_UP" if float(e.mult) > 1.0 else "WL_GOODS_DOWN", {"l": ", ".join((e.goods as Array).map(func(g): return GameState.good_name(str(g))))})
		_card(W.title(e, str(a.reg)), body, [_btn(L.t("WL_AID", {"n": W.AID}), "gold", GameState.coins >= W.AID, func(): return W.aid(id), 170)] if W.can_aid(a) else [], UISkin.icon("flag"), Color(0.70, 0.20, 0.14) if a.bad else Color(0.62, 0.48, 0.16))


## 고장 축제: 열리는 날이면 함께 춤추고, 아니면 다음 축제 날을 알려 준다
func _fest_card() -> void:
	var F = load("res://scripts/festival.gd")
	var f: Dictionary = F.today(port_id)
	var flag := "res://assets/ui/flags/%s.png" % F.kin(port_id)
	if f.is_empty():
		var nx: Array = F.next(port_id)
		if not nx.is_empty(): _card(L.t("FS_HEAD"), L.t("FS_NEXT", {"n": nx[0], "name": F.title(port_id, nx[1])}) + " · " + L.t("FS_COUNT", {"n": F.stamps().size()}), [], load(flag))
		return
	_card(F.title(port_id, f), L.t("FS_TODAY"), [_btn(L.t("FS_GO"), "gold", true, func():
		var v: Control = load("res://scripts/festival_view.gd").new()
		_open_view(v)
		v.open(port_id)
		return ["", {}], 170)], load(flag), Color(0.86, 0.52, 0.16))

## 이 항구에 머무는 항해자들
func _voyager_cards() -> void:
	var W = GameState.World
	for v in W.here():
		var id := str(v.id)
		var flag := "res://assets/ui/flags/%s.png" % str(v.power)
		_card(W.v_name(v) + " · " + W.role(v), L.t("WL_KNOWN" if W.met(v) else "WL_STRANGER"), [_btn(L.t("WL_GREET"), "gold", true, func(): return W.greet(id), 130)], load(flag) if ResourceLoader.exists(flag) else UISkin.icon("crew"), Color(0.70, 0.20, 0.14) if v.get("rival", false) else Color(0.20, 0.33, 0.52))

func _academy_card() -> void:
	var AC = GameState.Academy
	var ab: Array = []
	var who: Array = AC.scholars(port_id)
	var locks := PackedStringArray()
	var offered: Array = []
	for sc in who:
		for dc in sc.disc:
			if not offered.has(str(dc)): offered.append(str(dc))
	# 이미 아는 학문을 먼저 두어 기존 발표 가능한 선택지를 숨기지 않는다.
	var order: Array = offered.filter(func(dc): return AC.understood(str(dc)) > 0)
	order.append_array(offered.filter(func(dc): return AC.understood(str(dc)) <= 0))
	for dc in order.slice(0, 3):
		var dsc := str(dc)
		var why: Array = AC.block(port_id, dsc)
		if not why.is_empty(): locks.append(AC.disc_name(dsc) + " · " + L.t(why[0], why[1]))
		ab.append(_btn(L.t("AC_JOINT", {"d": AC.disc_name(dsc)}), "ink", why.is_empty(), func(): return AC.present(dsc), 200))
	_card(L.t("AC_HEAD"), "\n".join(who.map(func(q9): return L.t("AC_SCHOLAR", {"name": q9.name, "d": ", ".join((q9.disc as Array).map(func(d9): return AC.disc_name(d9)))}) + ("\n“%s”" % q9.line if L.lang == "ko" and str(q9.line) != "" else ""))) + "\n" + L.t("AC_HELP") + ("" if locks.is_empty() else "\n" + "\n".join(locks)) + "\n" + L.t("AC_PAPERS", {"n": (AC.st().papers as Array).size()}), ab, UISkin.icon("book"))
