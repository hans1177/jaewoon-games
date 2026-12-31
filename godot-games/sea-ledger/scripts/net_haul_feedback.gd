extends PanelContainer
## One short, mouse-transparent confirmation of an actual completed net haul.
## This is a recovered count, not a claim that cargo has already been credited.

const SPECIES := {"청어":"HERRING","정어리":"SARDINE","대구":"COD","고등어":"MACKEREL","연어":"SALMON","참치":"TUNA","가다랑어":"SKIPJACK","만새기":"MAHI","도미":"BREAM","농어":"BASS","조기":"CROAKER"}

static func species(kind: String) -> String:
	return L.t("FV_NET_KIND_" + str(SPECIES[kind])) if SPECIES.has(kind) else kind

func present(status: String, kind: String, count_: int, reason: String, lesson: bool, area: Vector2, harpoon := false) -> void:
	name = "NetHaulFeedback"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ratio := maxf(1.0, UISkin.menu_touch_ratio())
	var tone := Color("9ad291") if status == "full" else (Color("f0c575") if status == "partial" else Color("f19a89"))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.045, 0.079, 0.10, 0.96)
	st.border_color = tone
	st.set_border_width_all(ceili(2.0 * ratio))
	st.set_corner_radius_all(ceili(9.0 * ratio))
	st.set_content_margin_all(10.0 * ratio)
	add_theme_stylebox_override("panel", st)
	var wide := minf(area.x * 0.66, 400.0 * ratio)
	custom_minimum_size.x = wide
	size = Vector2(wide, 0.0)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = maxf(1.0, wide - 20.0 * ratio)
	col.size.x = col.custom_minimum_size.x
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", ceili(3.0 * ratio))
	add_child(col)
	var title := L.t(("FV_HARPOON_SUCCESS" if status == "full" else ("FV_NET_PARTIAL" if status == "partial" else "FV_HARPOON_MISS")) if harpoon else ("FV_NET_SUCCESS" if status == "full" else ("FV_NET_PARTIAL" if status == "partial" else "FV_NET_FAIL")))
	var body := L.t("FV_NET_RECOVERED", {"name":species(kind), "n":count_}) if status != "miss" else L.t("FV_HARPOON_EMPTY" if harpoon else "FV_NET_EMPTY")
	var detail := L.t("FV_NET_LESSON" if lesson else "FV_NET_PENDING") if status != "miss" else L.t("FV_HARPOON_AIM_HINT" if harpoon else "FV_NET_AIM_HINT")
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
	position = Vector2((area.x - size.x) * 0.5, maxf(area.y * 0.22, 60.0 * ratio))
