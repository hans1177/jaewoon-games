extends Control
## Owned equipment/shop and the existing roster. Cosmetic appearance remains separate.
signal closed
signal captain_look
signal crew_stations(id: String)
var character_mode := false
var start_tab := "gear"
var shop_access: Callable
var shop_mode := false
var header_title: Label
var wallet_label: Label
var tab := "gear"
var result_text := ""
const Equipment = preload("res://scripts/personal_equipment.gd")
const Faces = preload("res://scripts/faces.gd")
const CaptainLook = preload("res://scripts/captain_look.gd")
var body: VBoxContainer
var roster: VBoxContainer
var sm: bool
var picked := ""
var choices := {}
var gear_preview: ColorRect
var char_scale := 1.0
var char_stage: VBoxContainer
var char_slots: VBoxContainer
var char_preview: Control
var char_identity: Label
var char_tabs: HBoxContainer
var char_scroll: ScrollContainer
var char_nav := {}
var char_focus := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sm = UISkin.small()
	shop_mode = start_tab.begins_with("shop_")
	if not shop_mode:
		_build_character()
		return
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.052, 0.075, 0.99)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shell := PanelContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.offset_left = 12 if sm else 30
	shell.offset_right = -shell.offset_left
	shell.offset_top = 10 if sm else 24
	shell.offset_bottom = -shell.offset_top
	shell.add_theme_stylebox_override("panel", UISkin.page() if sm else UISkin.card())
	add_child(shell)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7 if sm else 14)
	shell.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	header_title = _label(L.t("EQ_SHOP" if shop_mode else ("PI_CHAR_TITLE" if character_mode else "PI_TITLE")), 21 if sm else 30)
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(header_title)
	if character_mode and not shop_mode:
		var stations := UISkin.button(L.t("CB_TITLE"), "gold", Vector2(156 if sm else 210, 52 if sm else 54))
		stations.add_theme_font_size_override("font_size", 15 if sm else 18)
		stations.pressed.connect(func():
			var id := picked
			_close()
			crew_stations.emit(id))
		top.add_child(stations)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(96, 52 if sm else 54))
	x.pressed.connect(_close)
	top.add_child(x)
	if character_mode and not shop_mode:
		col.add_child(_label(L.t("CR_HEAD", {"n": GameState.saga.companions.size(), "max": GameState.Saga.slots()}), 15 if sm else 19))
	else:
		wallet_label = _label("", 15 if sm else 19)
		col.add_child(wallet_label)
	col.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12 if sm else 24)
	col.add_child(row)
	if not shop_mode:
		var left := ScrollContainer.new()
		left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left.custom_minimum_size.x = 240 if sm else 320
		left.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		roster = VBoxContainer.new()
		roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(roster)
	var right := ScrollContainer.new()
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7 if sm else 11)
	right.add_child(body)
	if not shop_mode:
		_add_person("", GameState.captain_name(), Faces.hero())
		for id in GameState.saga.companions:
			var c: Dictionary = GameState.Saga.comp(str(id))
			if not c.is_empty(): _add_person(str(id), str(c.name), Faces.crew(str(id)))
	tab = start_tab if start_tab in ["gear", "weapon", "shop_gear", "shop_weapon", "shop_history"] else "gear"
	_select("")

# Character screen shares the original inventory/equipment operations below.
# Only non-shop presentation changes, with one roster, preview, and tab row.
const CHAR_WORDS := {
	"stats": ["능력", "Stats", "能力", "能力"],
	"gear": ["장비", "Gear", "装備", "装备"],
	"weapon": ["무기", "Weapons", "武器", "武器"],
	"appearance": ["외형", "Appearance", "外見", "外观"],
	"equipped": ["착용 중", "Equipped", "装備中", "已装备"],
	"empty": ["빈 슬롯", "Empty slot", "空き枠", "空槽"],
	"rotate": ["드래그하여 회전", "Drag to rotate", "ドラッグで回転", "拖动旋转"],
	"portrait": ["현재 초상", "Current portrait", "現在の肖像", "当前肖像"],
	"captain": ["선장", "Captain", "船長", "船长"],
	"crew_appearance": ["동료 외형은 고유 모습으로 표시됩니다.", "Companions use their own appearance.", "仲間は固有の外見で表示されます。", "伙伴显示其独有外观。"],
}
func _cw(key: String) -> String:
	return CHAR_WORDS[key][maxi(0, ["ko", "en", "ja", "zh_CN"].find(L.lang))]
func _cp(n: float) -> float: return n * char_scale
func _cf(n: int) -> int: return ceili(n * char_scale)

func _char_button(text: String, icon_key: String, width: float, cb: Callable, kind := "paper") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = text
	b.icon = UISkin.icon(icon_key)
	b.expand_icon = true
	b.custom_minimum_size = Vector2(_cp(width), _cp(44 if sm else 52))
	b.add_theme_constant_override("icon_max_width", ceili(_cp(22)))
	b.add_theme_font_size_override("font_size", _cf(13 if sm else 18))
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UISkin.menu_button_skin(b, kind, 4, 3)
	b.pressed.connect(cb)
	return b

func _build_character() -> void:
	char_scale = UISkin.menu_touch_ratio() if sm else 1.0
	var shell := PanelContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_cp(6)), ceili(_cp(5))))
	add_child(shell)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", ceili(_cp(4)))
	shell.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", ceili(_cp(5)))
	col.add_child(top)
	header_title = _label(L.t("PI_CHAR_TITLE"), _cf(19 if sm else 28))
	header_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(header_title)
	var seats := _char_button(L.t("CB_TITLE"), "crew", 104 if sm else 160, func():
		var id := picked
		_close()
		crew_stations.emit(id))
	top.add_child(seats)
	top.add_child(_char_button(L.t("CLOSE"), "close", 64 if sm else 100, _close))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", ceili(_cp(5)))
	col.add_child(row)
	var roster_panel := PanelContainer.new()
	roster_panel.custom_minimum_size.x = _cp(100 if sm else 184)
	roster_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 3, 4))
	row.add_child(roster_panel)
	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_panel.add_child(roster_scroll)
	roster = VBoxContainer.new()
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("separation", ceili(_cp(3)))
	roster_scroll.add_child(roster)
	_add_person("", GameState.captain_name(), _current_portrait(""))
	for id in GameState.saga.companions:
		var c: Dictionary = GameState.Saga.comp(str(id))
		if not c.is_empty(): _add_person(str(id), str(c.name), Faces.crew(str(id)))
	var middle := VBoxContainer.new()
	middle.name = "CharacterStage"
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_stretch_ratio = 0.90
	middle.add_theme_constant_override("separation", ceili(_cp(3)))
	row.add_child(middle)
	char_identity = _label("", _cf(17 if sm else 24))
	char_identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	char_identity.autowrap_mode = TextServer.AUTOWRAP_OFF
	char_identity.clip_text = true
	middle.add_child(char_identity)
	var stage_row := HBoxContainer.new()
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", ceili(_cp(3)))
	middle.add_child(stage_row)
	char_stage = VBoxContainer.new()
	char_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_child(char_stage)
	char_slots = VBoxContainer.new()
	char_slots.name = "EquippedSlots"
	char_slots.custom_minimum_size.x = _cp(92 if sm else 142)
	char_slots.add_theme_constant_override("separation", ceili(_cp(3)))
	stage_row.add_child(char_slots)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_constant_override("separation", ceili(_cp(4)))
	row.add_child(right)
	char_tabs = HBoxContainer.new()
	char_tabs.name = "CharacterTabs"
	char_tabs.add_theme_constant_override("separation", ceili(_cp(3)))
	right.add_child(char_tabs)
	for pair in [["gear", _cw("gear"), "gem"], ["weapon", _cw("weapon"), "swords"], ["stats", _cw("stats"), "star"], ["appearance", _cw("appearance"), "personal_items"]]:
		var key := str(pair[0])
		var b := _char_button(str(pair[1]), str(pair[2]), 44, func():
			tab = key
			char_focus = ""
			result_text = ""
			_select(picked))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		char_tabs.add_child(b)
		char_nav[key] = b
	char_scroll = ScrollContainer.new()
	char_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	char_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(char_scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", ceili(_cp(4)))
	char_scroll.add_child(body)
	tab = start_tab if start_tab in ["gear", "weapon", "stats", "appearance"] else "gear"
	_select("")

func _current_portrait(id: String) -> Texture2D:
	if id != "": return Faces.crew(id)
	var tex := Faces.hero()
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		var router: Variant = scene.get("wardrobe_router")
		if is_instance_valid(router) and router.has_method("active_portrait_or"):
			return router.active_portrait_or(tex)
	return tex

func _left_label(state: Dictionary) -> String:
	var item := str(state.get("offhand", ""))
	if not bool(state.get("offhand_configured", false)): return L.t("EQ_OFFHAND_LEGACY")
	if item == "": return _cw("empty")
	return Equipment.weapon_name(item) + (" · " + L.t("EQ_OFFHAND_STOWED") if Equipment.battle_offhand(str(state.primary)) == "" else "")


func _refresh_character(id: String, state: Dictionary) -> void:
	for key in char_nav:
		UISkin.menu_button_skin(char_nav[key], "ink" if key == tab else "paper", 3, 3)
	char_identity.text = GameState.captain_name() if id == "" else str(GameState.Saga.comp(id).name)
	char_identity.tooltip_text = char_identity.text
	var primary := str(state.get("primary", "")) if id == "" else str(state.get("crew", {}).get(id, ""))
	var preview_key := [id, primary, GameState.saga.get("look", {}).duplicate(true), GameState.appearance_hint]
	if not is_instance_valid(char_preview) or char_preview.get_meta("preview_key", []) != preview_key:
		if is_instance_valid(char_preview):
			char_stage.remove_child(char_preview)
			char_preview.queue_free()
		char_preview = load("res://scripts/character_status_preview.gd").new()
		char_preview.set_meta("preview_key", preview_key)
		char_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		char_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		char_stage.add_child(char_preview)
		char_preview.show_character(id, primary, _current_portrait(id), sm)
	for c in char_slots.get_children():
		char_slots.remove_child(c)
		c.queue_free()
	if id == "":
		for slot in ["primary", "reserve"]:
			var w := str(state.get(slot, ""))
			_slot(L.t("EQ_SLOT_PRIMARY" if slot == "primary" else "EQ_SLOT_RESERVE"), Equipment.weapon_name(w) if w != "" else _cw("empty"), "swords", "weapon", null, "slot:" + slot)
		_slot(L.t("EQ_SLOT_OFFHAND"), _left_label(state), "swords", "weapon", null, "slot:offhand")
		for i in Equipment.SLOTS:
			var g := str(state.gear_equipped[i]) if i < state.gear_equipped.size() else ""
			_slot(_cw("gear") + " " + str(i + 1), Equipment.gear_name(g) if g != "" else _cw("empty"), "gem", "gear", _gear_icon(Equipment.gear_def(g)) if g != "" else null, "gear:" + g if g != "" else "")
	else:
		_slot(L.t("EQ_SLOT_CREW"), Equipment.weapon_name(primary) if primary != "" else _cw("empty"), "swords", "weapon", null, "slot:" + id)


func _slot(title: String, value: String, icon: String, to: String, tex: Texture2D = null, focus := "") -> void:
	var b := _char_button(title, icon, 44, func():
		tab = to
		char_focus = focus
		_select(picked), "ink" if focus != "" and char_focus == focus else "paper")
	b.tooltip_text = title + "\n" + value
	b.name = "EquippedSlot"
	if tex != null: b.icon = tex
	char_slots.add_child(b)
	b.text = title + "\n" + value
	b.add_theme_font_size_override("font_size", _cf(11 if sm else 15))

func _attribute_panel(id: String) -> void:
	if id != "":
		var c: Dictionary = GameState.Saga.comp(id)
		body.add_child(_label(str(c.get("summary", "")), _cf(13 if sm else 18)))
		var seat := GameState.Saga.seat_of(id)
		body.add_child(_label(L.t("PI_CHAR_SEAT", {"seat": L.t("ST_" + str(seat).to_upper()) if seat != "" else L.t("PI_CHAR_UNASSIGNED"), "aff": GameState.Saga.affinity(id)}), _cf(13 if sm else 18)))
		return
	var labels := {"trade": ["trade", "CAREER_trade"], "adventure": ["find", "CAREER_adventure"], "battle": ["swords", "CAREER_battle"]}
	for id0 in ["trade", "adventure", "battle"]:
		var progress: Dictionary = GameState.careers.get(id0, {})
		if progress.is_empty(): continue
		var xp := int(progress.get("xp", 0))
		var level := int(progress.get("level", 1))
		var max_xp := Careers.xp_for_next(level) if level < Careers.MAX_LEVEL else 1
		var line := _label(L.t(labels[id0][1]) + "  Lv." + str(level) + ("   " + str(xp) + "/" + str(max_xp) if level < Careers.MAX_LEVEL else ""), _cf(13 if sm else 18))
		body.add_child(line)
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = max_xp
		bar.value = xp if level < Careers.MAX_LEVEL else max_xp
		bar.show_percentage = false
		var track := UISkin.menu_surface("navy", "normal", 0, 0)
		track.shadow_size = 0
		var fill := track.duplicate() as StyleBoxFlat
		fill.bg_color = Color(0.76, 0.58, 0.30)
		bar.add_theme_stylebox_override("background", track)
		bar.add_theme_stylebox_override("fill", fill)
		bar.custom_minimum_size.y = _cp(10 if sm else 14)
		body.add_child(bar)
	body.add_child(_label(L.t("RW_FAME") + " · " + str(GameState.fame), _cf(13 if sm else 18)))
	
func _label(t: String, fs: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color(0.23, 0.14, 0.07))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _add_person(id: String, nm: String, art: Texture2D) -> void:
	var btn := _char_button(nm, "crew", 44, func(): _select(id), "ink" if id == "" else "paper")
	btn.icon = art
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width", ceili(_cp(30 if sm else 42)))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster.add_child(btn)
	choices[id] = btn

func _select(id: String) -> void:
	if id != picked: char_focus = ""
	picked = id
	for key in choices: UISkin.menu_button_skin(choices[key], "ink" if key == id else "paper", 4, 3)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	(body.get_parent() as ScrollContainer).scroll_vertical = 0
	var state := Equipment.st()
	if is_instance_valid(wallet_label):
		wallet_label.text = L.t("CI_COIN") + " · " + str(GameState.coins) + "   ·   " + L.t("EQ_SPENT", {"n":Equipment.spent()})
	if shop_mode:
		_equipment_panel("")
		return
	_refresh_character(id, state)
	match tab:
		"stats": _attribute_panel(id)
		"appearance": _appearance_panel(id)
		_: _equipment_panel(id)
	if char_focus != "": _focus_equipped.call_deferred()

func _focus_equipped() -> void:
	if not is_instance_valid(char_scroll): return
	for card in body.get_children():
		if card.get_meta("char_focus", "") != char_focus: continue
		var skin := UISkin.menu_surface("card", "normal", ceili(_cp(5)), ceili(_cp(4)))
		skin.border_color = UISkin.MENU_BRASS
		skin.set_border_width_all(2)
		card.add_theme_stylebox_override("panel", skin)
		char_scroll.ensure_control_visible(card)
		break

func _appearance_panel(id: String) -> void:
	if id != "":
		body.add_child(_label(_cw("crew_appearance"), _cf(13 if sm else 18)))
		return
	# Owned wardrobe and cosmetic look remain separate from combat equipment.
	var look: Dictionary = CaptainLook.clean(GameState.saga.look)
	if not look.is_empty() and GameState.appearance_hint.is_empty():
		var tiles := GridContainer.new()
		tiles.columns = 2
		tiles.add_theme_constant_override("h_separation", ceili(_cp(4)))
		tiles.add_theme_constant_override("v_separation", ceili(_cp(4)))
		body.add_child(tiles)
		var names := PackedStringArray()
		for id0 in look.acc: names.append(L.t("HR_A_" + str(id0).to_upper()))
		_card(L.t("HR_OUTFIT"), L.t("HR_O_" + str(look.outfit).to_upper()), UISkin.icon("personal_items"), tiles)
		_card(L.t("HR_HAT"), L.t("HR_HAT_" + (str(look.hat).to_upper() if str(look.hat) != "" else "NONE")), UISkin.icon("mask"), tiles)
		_card(L.t("HR_SHOES"), L.t("HR_S_" + str(look.shoes).to_upper()), UISkin.icon("personal_items"), tiles)
		_card(L.t("HR_ACC"), ", ".join(names) if not names.is_empty() else L.t("HR_HAT_NONE"), UISkin.icon("gem"), tiles)
	else:
		body.add_child(_label(L.t("PI_NO_LOOK"), _cf(13 if sm else 19)))
	var edit := _char_button(L.t("HR_TITLE"), "personal_items", 44, func():
		captain_look.emit()
		_close(), "gold")
	body.add_child(edit)

func _section(key: String) -> void:
	body.add_child(HSeparator.new())
	body.add_child(_label(L.t(key), 18 if sm else 23))

func _result(action: Callable) -> void:
	var line: Array = action.call()
	if not line.is_empty(): result_text = L.t(str(line[0]), line[1])
	_select(picked)

func _action(parent: Control, key: String, action: Callable, blocked: Array = [], args := {}, kind := "gold") -> void:
	var b := UISkin.button(L.t(key, args), kind, Vector2(0, 52 if sm else 54))
	if not shop_mode:
		UISkin.menu_button_skin(b, kind, 4, 3)
		b.custom_minimum_size.y = _cp(44 if sm else 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", _cf(13 if sm else 18) if not shop_mode else (15 if sm else 19))
	b.disabled = not blocked.is_empty()
	b.tooltip_text = L.t(str(blocked[0]), blocked[1]) if not blocked.is_empty() else ""
	if not blocked.is_empty():
		parent.add_child(_label(L.t(str(blocked[0]), blocked[1]), 14 if sm else 16))
	b.pressed.connect(func(): _result(action))
	parent.add_child(b)

func _card(nm: String, note: String, art: Texture2D, host: Control = null, model_id := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.88, 0.77, 0.56, 0.85)
	st.border_color = Color(0.50, 0.31, 0.13)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.set_content_margin_all(9.0 if sm else 13.0)
	p.add_theme_stylebox_override("panel", st if shop_mode else UISkin.menu_surface("card", "normal", ceili(_cp(5)), ceili(_cp(4))))
	(host if is_instance_valid(host) else body).add_child(p)
	if not shop_mode and model_id != "": p.set_meta("char_focus", "gear:" + model_id)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5 if sm else 8)
	p.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	if _gear_model(model_id) != "":
		var icon := Button.new()
		icon.flat = true
		icon.icon = art
		icon.expand_icon = true
		icon.custom_minimum_size = Vector2.ONE * (_cp(44 if sm else 56) if not shop_mode else (52 if sm else 56))
		icon.tooltip_text = "3D"
		icon.pressed.connect(func(): _preview_gear(model_id))
		row.add_child(icon)
		var badge := Label.new()
		badge.text = "3D"
		badge.add_theme_font_size_override("font_size", 10 if sm else 12)
		badge.add_theme_color_override("font_color", Color(0.42,0.22,0.08))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		badge.offset_left = -20
		badge.offset_top = -13
		badge.offset_right = 0
		badge.offset_bottom = 0
		icon.add_child(badge)
	else:
		var icon := TextureRect.new()
		icon.texture = art
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * (_cp(32 if sm else 48) if not shop_mode else (42 if sm else 56))
		row.add_child(icon)
	row.add_child(_label(nm, _cf(14 if sm else 20) if not shop_mode else (17 if sm else 23)))
	if note != "": col.add_child(_label(note, _cf(12 if sm else 17) if not shop_mode else (15 if sm else 18)))
	return col

# The existing card image opens the exact canonical item's own model, when present.
# No fallback 3D model pretends to be a different gear item.
func _gear_model(id: String) -> String:
	if id == "" or Equipment.gear_def(id).is_empty(): return ""
	var path := "res://assets/gear/%s.glb" % id
	return path if ResourceLoader.exists(path) else ""

func _preview_gear(id: String) -> void:
	var path := _gear_model(id)
	if path == "" or is_instance_valid(gear_preview): return
	gear_preview = ColorRect.new()
	gear_preview.color = Color(0.025,0.035,0.05,0.90)
	gear_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gear_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(gear_preview)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gear_preview.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UISkin.card(sm))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	var name_ := _label(Equipment.gear_name(id) + " · 3D", 18 if sm else 24)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(name_)
	var mv = load("res://scripts/model_view.gd").new()
	content.add_child(mv)
	var px := clampi(int(size.y) - (118 if sm else 135), 160, 420)
	if not mv.show_model(path, px, true):
		_close_gear_preview()
		return
	mv.yaw = 0.0 # keep the hourglass sand visible between the four upright posts
	mv.cam.fov = 42.0
	mv.cam.v_offset = 0.0
	var close := UISkin.button(L.t("CLOSE"), "paper", Vector2(0,52))
	close.pressed.connect(_close_gear_preview)
	content.add_child(close)

func _close_gear_preview() -> void:
	if is_instance_valid(gear_preview): gear_preview.queue_free()
	gear_preview = null

func _percent(x: float) -> String:
	return str(snappedf(x * 100.0, 0.1)).trim_suffix(".0")

func _effects(g: Dictionary) -> String:
	var p: Dictionary = g.get("perk", {})
	var list := PackedStringArray()
	for pair in [["speedMult","EQ_SPEED"],["cannonMult","EQ_CANNON"],["sellBonus","EQ_SELL"],["healMult","EQ_HEAL"]]:
		if p.has(pair[0]): list.append(L.t(pair[1], {"p":_percent(float(p[pair[0]]))}))
	if p.has("discoverBonus"):
		var names := PackedStringArray()
		for f in p.get("discoverFields", []): names.append(L.t("FIELD_" + str(f).to_upper()))
		list.append(L.t("EQ_DISCOVER", {"fields":", ".join(names), "p":_percent(float(p.discoverBonus))}))
	return " · ".join(list)

func _gear_icon(g: Dictionary) -> Texture2D:
	var icon := UISkin.icon(str(g.id))
	if icon: return icon
	# Category illustrations, not a false unique model preview.
	var p: Dictionary = g.get("perk", {})
	return UISkin.icon("compass" if p.has("speedMult") else ("flask" if p.has("healMult") else ("book" if p.has("sellBonus") else ("find" if p.has("discoverBonus") else "swords"))))

func _shop_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2 if sm else 3
	grid.add_theme_constant_override("h_separation", 8 if sm else 12)
	grid.add_theme_constant_override("v_separation", 8 if sm else 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	return grid

func _dock() -> bool:
	return shop_access.is_valid() and bool(shop_access.call())

func _equipment_panel(id: String) -> void:
	var state := Equipment.st()
	if shop_mode:
		var nav := HFlowContainer.new()
		nav.add_theme_constant_override("h_separation", 6)
		nav.add_theme_constant_override("v_separation", 4)
		body.add_child(nav)
		var tabs := [["shop_gear","EQ_SHOP_GEAR"],["shop_weapon","EQ_SHOP_WEAPON"],["shop_history","EQ_HISTORY"]] if shop_mode else [["gear","EQ_GEAR"],["weapon","EQ_WEAPONS"]]
		for pair in tabs:
			var b := UISkin.button(L.t(pair[1]), "ink" if tab == pair[0] else "paper", Vector2(110, 52 if sm else 54))
			b.add_theme_font_size_override("font_size", 15 if sm else 18)
			b.pressed.connect(func():
				tab = str(pair[0])
				result_text = ""
				_select(picked))
			nav.add_child(b)
	if not result_text.is_empty():
		var msg := _label(result_text, 15 if sm else 19)
		msg.add_theme_color_override("font_color", Color(0.43, 0.19, 0.07))
		body.add_child(msg)
	match tab:
		"gear":
			if id != "":
				body.add_child(_label(L.t("EQ_COMPANION_GEAR"), 15 if sm else 19))
				return
			body.add_child(_label(L.t("EQ_GEAR_SLOTS", {"n":state.gear_equipped.size(),"max":Equipment.SLOTS}), 16 if sm else 20))
			if state.gear_owned.is_empty(): body.add_child(_label(L.t("EQ_NO_GEAR"), 17 if sm else 20))
			for gear_id in state.gear_owned:
				var gid := str(gear_id)
				var g := Equipment.gear_def(gid)
				var on: bool = state.gear_equipped.has(gid)
				var c := _card(Equipment.gear_name(gid) + " · " + L.t("EQ_EQUIPPED" if on else "EQ_OWNED"), _effects(g), _gear_icon(g), null, gid)
				_action(c, "EQ_UNEQUIP" if on else "EQ_EQUIP", func(): return Equipment.toggle_gear(gid), ["EQ_SLOTS",{"n":Equipment.SLOTS}] if not on and state.gear_equipped.size() >= Equipment.SLOTS else [], {}, "paper" if on else "gold")
		"weapon":
			body.add_child(_label(L.t("EQ_ARM_NOTE"), 14 if sm else 17))
			if id == "":
				for slot in ["primary", "reserve"]:
					var w := str(state[slot])
					var c := _card(L.t("EQ_SLOT_PRIMARY" if slot=="primary" else "EQ_SLOT_RESERVE") + " · " + Equipment.weapon_name(w), "", UISkin.icon("swords"))
					c.get_parent().set_meta("char_focus", "slot:" + slot)
					if w != "": _action(c, "EQ_UNEQUIP", func(): return Equipment.unequip_weapon(slot), ["EQ_LAST_WEAPON",{}] if slot=="primary" and state.reserve=="" else [], {}, "paper")
				var left := _card(L.t("EQ_SLOT_OFFHAND") + " · " + _left_label(state), L.t("EQ_OFFHAND_NOTE"), UISkin.icon("swords"))
				left.get_parent().set_meta("char_focus", "slot:offhand")
				if str(state.get("offhand", "")) != "" or not bool(state.get("offhand_configured", false)):
					_action(left, "EQ_OFFHAND_EMPTY", func(): return Equipment.unequip_weapon("offhand"), [], {}, "paper")
			else:
				var w := str(state.crew.get(id, ""))
				var c := _card(L.t("EQ_SLOT_CREW") + " · " + Equipment.weapon_name(w), L.t("EQ_ROLE_KIT"), UISkin.icon("swords"))
				c.get_parent().set_meta("char_focus", "slot:" + id)
				if w != "": _action(c, "EQ_UNEQUIP", func(): return Equipment.unequip_weapon(id), [], {}, "paper")
			for item_id in state.weapons:
				var w := str(item_id)
				var slot := Equipment.assigned(w)
				var c := _card(Equipment.weapon_name(w) + " · " + L.t("EQ_EQUIPPED" if slot != "" else "EQ_OWNED"), "", UISkin.icon("swords"))
				if id == "":
					if w != "shield":
						_action(c, "EQ_EQUIP_MAIN", func(): return Equipment.equip_weapon(w,"primary"), Equipment.weapon_equip_block(w,"primary"))
						_action(c, "EQ_EQUIP_RESERVE", func(): return Equipment.equip_weapon(w,"reserve"), Equipment.weapon_equip_block(w,"reserve"))
					if Equipment.offhand_item(w):
						_action(c, "EQ_EQUIP_OFFHAND", func(): return Equipment.equip_weapon(w,"offhand"), Equipment.weapon_equip_block(w,"offhand"))
				elif w != "shield":
					_action(c, "EQ_EQUIP", func(): return Equipment.equip_weapon(w,id), Equipment.weapon_equip_block(w,id))
		"shop_gear":
			if not _dock(): body.add_child(_label(L.t("EQ_DOCK"), 16 if sm else 20))
			body.add_child(_label(L.t("EQ_SHOP_RELICS", {"n":Equipment.catalog().get("storyAwards",{}).size()}), 14 if sm else 17))
			var grid := _shop_grid()
			var rows: Array = Equipment.catalog().get("items", []).filter(func(g):return not bool(g.rewardOnly))
			rows.sort_custom(func(a,b):
				var ax: bool = GameState.year() < int(a.get("sinceYear",0))
				var bx: bool = GameState.year() < int(b.get("sinceYear",0))
				if ax != bx: return not ax
				if int(a.minFame) != int(b.minFame): return int(a.minFame) < int(b.minFame)
				if int(a.price) != int(b.price): return int(a.price) < int(b.price)
				return str(a.id)<str(b.id))
			for row in rows:
				var gid := str(row.id)
				var c := _card(Equipment.gear_name(gid), L.t("EQ_PRICE_INFO", {"n":int(row.price),"f":int(row.minFame)}) + "\n" + _effects(row), _gear_icon(row), grid, gid)
				_action(c, "EQ_BUY", func(): return Equipment.buy_gear(gid,_dock()), Equipment.gear_purchase_block(gid,_dock()), {"n":int(row.price)})
		"shop_weapon":
			if not _dock(): body.add_child(_label(L.t("EQ_DOCK"), 16 if sm else 20))
			body.add_child(_label(L.t("EQ_WEAPON_SHOP_NOTE"), 14 if sm else 17))
			var grid := _shop_grid()
			for item_id in Equipment.WEAPON_PRICES:
				var w := str(item_id)
				if not Equipment.weapon_valid(w,GameState.year()): continue
				var price := int(Equipment.WEAPON_PRICES[w])
				var c := _card(Equipment.weapon_name(w), L.t("EQ_PRICE_WEAPON", {"n":price}), UISkin.icon("swords"), grid)
				_action(c, "EQ_BUY", func(): return Equipment.buy_weapon(w,_dock()), Equipment.weapon_purchase_block(w,_dock()), {"n":price})

		"shop_history":
			_section("EQ_HISTORY")
			body.add_child(_label(L.t("EQ_HISTORY_NOTE"), 15 if sm else 18))
			if state.receipts.is_empty():
				body.add_child(_label(L.t("EQ_HISTORY_EMPTY"), 17 if sm else 20))
			var receipts: Array = state.receipts.duplicate()
			receipts.reverse()
			for r in receipts:
				var nm := Equipment.gear_name(str(r.id)) if r.kind=="gear" else Equipment.weapon_name(str(r.id))
				_card(nm, L.t("EQ_RECEIPT", {"day":int(r.day)+1,"coins":int(r.coins)}), UISkin.icon("coin"))

func go_back() -> void:
	if is_instance_valid(gear_preview):
		_close_gear_preview()
		return
	_close()

func _close() -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	closed.emit()
