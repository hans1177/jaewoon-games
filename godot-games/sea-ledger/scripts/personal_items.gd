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

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sm = UISkin.small()
	shop_mode = start_tab.begins_with("shop_")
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

func _label(t: String, fs: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color(0.23, 0.14, 0.07))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _add_person(id: String, nm: String, art: Texture2D) -> void:
	var btn := UISkin.button(nm, "ink" if id == "" else "paper", Vector2(0, 56 if sm else 70))
	btn.icon = art
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width", 40 if sm else 52)
	btn.add_theme_font_size_override("font_size", 16 if sm else 20)
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.pressed.connect(func(): _select(id))
	roster.add_child(btn)
	choices[id] = btn

func _select(id: String) -> void:
	picked = id
	for key in choices: UISkin.restyle(choices[key], "ink" if key == id else "paper")
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	(body.get_parent() as ScrollContainer).scroll_vertical = 0
	var state := Equipment.st()
	if is_instance_valid(wallet_label):
		wallet_label.text = L.t("CI_COIN") + " · " + str(GameState.coins) + "   ·   " + L.t("EQ_SPENT", {"n":Equipment.spent()}) if shop_mode else L.t("EQ_OWNED_COUNT", {"n":state.gear_owned.size(),"m":state.weapons.size()})
	if shop_mode:
		_equipment_panel("")
		return
	var name_: String = GameState.captain_name() if id == "" else str(GameState.Saga.comp(id).name)
	if character_mode:
		var pic := TextureRect.new()
		pic.texture = Faces.hero() if id == "" else Faces.crew(id)
		pic.custom_minimum_size = Vector2(86, 86) if sm else Vector2(136, 136)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(pic)
	body.add_child(_label(name_, 23 if sm else 30))
	if character_mode and id != "":
		var seat: String = GameState.Saga.seat_of(id)
		body.add_child(_label(L.t("PI_CHAR_SEAT", {"seat": L.t("ST_" + seat.to_upper()) if seat != "" else L.t("PI_CHAR_UNASSIGNED"), "aff": GameState.Saga.affinity(id)}), 15 if sm else 19))
	_equipment_panel(id)
	if id != "" or tab != "gear": return
	# Saved appearance remains a preview; actual combat equipment is controlled above.
	var look: Dictionary = CaptainLook.clean(GameState.saga.look)
	if not look.is_empty() and GameState.appearance_hint.is_empty():
		body.add_child(_label(L.t("PI_APPEARANCE"), 17 if sm else 21))
		var names := PackedStringArray()
		for a in look.acc: names.append(L.t("HR_A_" + str(a).to_upper()))
		for item in [["HR_OUTFIT", "HR_O_" + str(look.outfit).to_upper()], ["HR_SHOES", "HR_S_" + str(look.shoes).to_upper()], ["HR_HAT", "HR_HAT_" + (str(look.hat).to_upper() if str(look.hat) != "" else "NONE")], ["HR_JOB", "HR_W_" + str(look.arms).to_upper() if str(look.arms) != "" else "HR_HAT_NONE"]]:
			body.add_child(_label(L.t(item[0]) + " · " + L.t(item[1]), 15 if sm else 19))
		body.add_child(_label(L.t("HR_ACC") + " · " + (", ".join(names) if not names.is_empty() else L.t("HR_HAT_NONE")), 15 if sm else 19))
	else:
		body.add_child(_label(L.t("PI_NO_LOOK"), 15 if sm else 19))
	var edit := UISkin.button(L.t("HR_TITLE"), "gold", Vector2(0, 52 if sm else 54))
	edit.pressed.connect(func():
		captain_look.emit()
		_close())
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
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 15 if sm else 19)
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
	p.add_theme_stylebox_override("panel", st)
	(host if is_instance_valid(host) else body).add_child(p)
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
		icon.custom_minimum_size = Vector2(52,52) if sm else Vector2(56,56)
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
		icon.custom_minimum_size = Vector2(42,42) if sm else Vector2(56,56)
		row.add_child(icon)
	row.add_child(_label(nm, 17 if sm else 23))
	if note != "": col.add_child(_label(note, 15 if sm else 18))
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
					if w != "": _action(c, "EQ_UNEQUIP", func(): return Equipment.unequip_weapon(slot), ["EQ_LAST_WEAPON",{}] if slot=="primary" and state.reserve=="" else [], {}, "paper")
			else:
				var w := str(state.crew.get(id, ""))
				var c := _card(L.t("EQ_SLOT_CREW") + " · " + Equipment.weapon_name(w), L.t("EQ_ROLE_KIT"), UISkin.icon("swords"))
				if w != "": _action(c, "EQ_UNEQUIP", func(): return Equipment.unequip_weapon(id), [], {}, "paper")
			for item_id in state.weapons:
				var w := str(item_id)
				var slot := Equipment.assigned(w)
				var c := _card(Equipment.weapon_name(w) + " · " + L.t("EQ_EQUIPPED" if slot != "" else "EQ_OWNED"), "", UISkin.icon("swords"))
				if id == "":
					_action(c, "EQ_EQUIP_MAIN", func(): return Equipment.equip_weapon(w,"primary"), Equipment.weapon_equip_block(w,"primary"))
					_action(c, "EQ_EQUIP_RESERVE", func(): return Equipment.equip_weapon(w,"reserve"), Equipment.weapon_equip_block(w,"reserve"))
				else:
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
