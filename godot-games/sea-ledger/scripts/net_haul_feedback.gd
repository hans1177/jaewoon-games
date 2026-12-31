extends PanelContainer
## Persistent explicit confirmation of an actual completed net haul.
## This is a recovered count, not a claim that cargo has already been credited.

signal continued
signal finish_requested
var _area := Vector2.ZERO
var _ratio := 1.0
var _col: VBoxContainer
var continue_button: Button
var finish_button: Button

const SPECIES := {"청어":"HERRING","정어리":"SARDINE","대구":"COD","고등어":"MACKEREL","연어":"SALMON","참치":"TUNA","가다랑어":"SKIPJACK","만새기":"MAHI","도미":"BREAM","농어":"BASS","조기":"CROAKER"}

static func species(kind: String) -> String:
	return L.t("FV_NET_KIND_" + str(SPECIES[kind])) if SPECIES.has(kind) else kind

func present(status: String, kind: String, count_: int, reason: String, lesson: bool, area: Vector2, harpoon := false, final := false, method := "") -> void:
	name = "NetHaulFeedback"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var ratio := maxf(1.0, UISkin.menu_touch_ratio())
	_ratio = ratio
	_area = area
	var tone := Color("9ad291") if status == "full" else (Color("f0c575") if status == "partial" else Color("f19a89"))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.045, 0.079, 0.10, 0.96)
	st.border_color = tone
	st.set_border_width_all(ceili(2.0 * ratio))
	st.set_corner_radius_all(ceili(9.0 * ratio))
	st.set_content_margin_all(10.0 * ratio)
	add_theme_stylebox_override("panel", st)
	var wide := minf(area.x * 0.78, 520.0 * ratio)
	custom_minimum_size.x = wide
	size = Vector2(wide, 0.0)
	var col := VBoxContainer.new()
	_col = col
	col.custom_minimum_size.x = maxf(1.0, wide - 20.0 * ratio)
	col.size.x = col.custom_minimum_size.x
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", ceili(3.0 * ratio))
	add_child(col)
	var title := L.t(("FV_HARPOON_SUCCESS" if status == "full" else ("FV_NET_PARTIAL" if status == "partial" else "FV_HARPOON_MISS")) if harpoon else ("FV_NET_SUCCESS" if status == "full" else ("FV_NET_PARTIAL" if status == "partial" else "FV_NET_FAIL")))
	var body := L.t("FV_NET_RECOVERED", {"name":species(kind), "n":count_}) if status != "miss" else L.t("FV_HARPOON_EMPTY" if harpoon else "FV_NET_EMPTY")
	var detail := L.t("FV_NET_LESSON" if lesson else "FV_NET_PENDING") if status != "miss" else L.t("FV_HARPOON_AIM_HINT" if harpoon else "FV_NET_AIM_HINT")
	if method == "trap":
		title = L.t("FV_TRAP_SUCCESS" if status == "full" else ("FV_NET_PARTIAL" if status == "partial" else "FV_TRAP_MISS"))
		if status == "miss":
			body = L.t("FV_TRAP_EMPTY")
			detail = L.t("FV_TRAP_HINT")
	if reason != "": detail = L.t(reason) + " · " + detail
	for row in [[title,20,tone],[body,17,Color("fff5d8")],[detail,13,Color("e5dcc5")]]:
		var lab := Label.new()
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.text = row[0]
		lab.add_theme_font_size_override("font_size", ceili(float(row[1])*ratio))
		lab.add_theme_color_override("font_color", row[2])
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Set actual wrap width before adding to the container; avoid a
		# one-column height during the initial layout pass.
		lab.custom_minimum_size.x = col.custom_minimum_size.x
		lab.size.x = col.custom_minimum_size.x
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if row[1] == 20 and L.title_font: lab.add_theme_font_override("font", L.title_font)
		col.add_child(lab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ceili(8.0 * ratio))
	col.add_child(row)
	continue_button = UISkin.button(L.t("FV_NET_RESULT" if final else "FV_NET_CONTINUE"), "gold", Vector2(0, 44.0 * ratio))
	continue_button.name = "NetHaulContinue"
	continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	continue_button.add_theme_font_size_override("font_size", ceili(15.0 * ratio))
	UISkin.menu_button_skin(continue_button, "gold", 8, 4)
	continue_button.pressed.connect(func(): continued.emit())
	row.add_child(continue_button)
	if not final:
		finish_button = UISkin.button(L.t("LF_STOP"), "paper", Vector2(0, 44.0 * ratio))
		finish_button.name = "NetHaulFinish"
		finish_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		finish_button.add_theme_font_size_override("font_size", ceili(15.0 * ratio))
		UISkin.menu_button_skin(finish_button, "paper", 8, 4)
		finish_button.pressed.connect(func(): finish_requested.emit())
		row.add_child(finish_button)
	resized.connect(_place)
	var host := get_parent() as Control
	if is_instance_valid(host): host.resized.connect(_host_resize)
	_place.call_deferred()
	continue_button.grab_focus.call_deferred()

func _host_resize() -> void:
	var host := get_parent() as Control
	if is_instance_valid(host): _resize_for(host.size)

func _resize_for(area: Vector2) -> void:
	_area = area
	var wide := minf(area.x * 0.78, 520.0 * _ratio)
	custom_minimum_size.x = wide
	_col.custom_minimum_size.x = maxf(1.0, wide - 20.0 * _ratio)
	for child in _col.get_children():
		if child is Label: child.custom_minimum_size.x = _col.custom_minimum_size.x
	size.x = wide
	_place.call_deferred()

func _place() -> void:
	position = (_area - size) * 0.5

## Final species receipt is capped by actual cargo, not visible haul totals.
static func settled_species(run: Dictionary, receipt: Array, loaded: int) -> String:
	var kinds: Array = run.get("kinds", [])
	if kinds.is_empty() or loaded <= 0: return ""
	var names := {}
	var remaining := loaded
	for h in receipt:
		var i := int(h.get("i", -1))
		if i < 0 or i >= (run.get("schools", []) as Array).size(): continue
		var got := mini(remaining, maxi(0, int(h.get("count", 0))))
		remaining -= got
		if got <= 0: continue
		var kind := str(kinds[i % kinds.size()])
		names[kind] = int(names.get(kind, 0)) + got
	var lines: Array = []
	for kind in names: lines.append(species(kind) + " ×%d" % int(names[kind]))
	return " · ".join(lines)
