extends Control
## Personal overview: saved cosmetic selections are not inventory or ownership.
signal closed
signal captain_look
signal crew_stations(id: String)
var character_mode := false
const Faces = preload("res://scripts/faces.gd")
const CaptainLook = preload("res://scripts/captain_look.gd")
var body: VBoxContainer
var roster: VBoxContainer
var sm: bool
var picked := ""
var choices := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sm = UISkin.small()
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
	var title := _label(L.t("PI_CHAR_TITLE" if character_mode else "PI_TITLE"), 21 if sm else 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if character_mode:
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
	if character_mode:
		col.add_child(_label(L.t("CR_HEAD", {"n": GameState.saga.companions.size(), "max": GameState.Saga.slots()}), 15 if sm else 19))
	else:
		col.add_child(_label(L.t("PI_SUPPLIES", {"n": GameState.supplies, "max": GameState.MAX_SUPPLIES}), 15 if sm else 19))
	col.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12 if sm else 24)
	col.add_child(row)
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
	_add_person("", GameState.captain_name(), Faces.hero())
	for id in GameState.saga.companions:
		var c: Dictionary = GameState.Saga.comp(str(id))
		if not c.is_empty(): _add_person(str(id), str(c.name), Faces.crew(str(id)))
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
	body.add_child(_label(L.t("PI_NO_OWNED"), 17 if sm else 21))
	if id != "":
		body.add_child(_label(L.t("PI_COMPANION_NOTE"), 15 if sm else 19))
		return
	# Saved legacy look is cosmetic only; a newer catalog hint is not proof of ownership.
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

func go_back() -> void:
	_close()

func _close() -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	closed.emit()
