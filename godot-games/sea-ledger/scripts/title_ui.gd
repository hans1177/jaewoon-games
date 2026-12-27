extends Control
## 시작 화면 (오너 2026-12-25 "겜시작화면도 새롭게...고급스럽거나 중세풍").
## 로블록스판 기존 원화 event_title_ship(노을 바다의 갤리온)을 그대로 쓰고, 금박 명조 제목 + 장정 버튼으로 꾸민다.
## 버튼은 화면 왼쪽 가운데. 하단 고정 버튼 없음(오너 규칙).

signal started

var bg: TextureRect
var title: Label
var sub: Label
var tag: Label
var btn_new: Button
var btn_cont: Button
var btn_set: Button
var settings: PanelContainer
var gf_btn: Button
var vol_lbls := {}
var col: VBoxContainer
var menu_scroll: ScrollContainer
var menu_center: CenterContainer
var rule: Control
var menu_gap: Control
var settings_scroll: ScrollContainer
var lang_grid: GridContainer
var quality_grid: GridContainer
var btn_set_close: Button
var save_modal: Control
var save_panel: PanelContainer
var save_heading: Label
var save_message: Label
var save_scroll: ScrollContainer
var save_actions: GridContainer
var save_cancel: Button
var save_confirm: Button
var _save_dialog_kind := ""
var wardrobe_router: Control
var wardrobe_btn: Button
var wardrobe_portrait: TextureRect
var wardrobe_portrait_label: Label
var _starting := false
var t0 := 0.0
var gulls: Control
var page: Control            # 장부 한 쪽(메뉴가 적힌 종이)
var note_cont: Label        # 이어 하기 옆의 지난 기록


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.texture = load("res://assets/ui/title_ship.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var am := ShaderMaterial.new()   # 파도·돛·깃발·구름이 움직이고 실제 시각에 따라 빛이 바뀐다
	am.shader = load("res://shaders/title_alive.gdshader")
	am.set_shader_parameter("mask", load("res://assets/ui/title/mask.png"))
	var clock := Time.get_time_dict_from_system()
	var hr := float(clock.hour) + float(clock.minute) / 60.0
	if OS.has_environment("HOUR"): hr = float(OS.get_environment("HOUR"))
	am.set_shader_parameter("hour", hr)
	bg.material = am
	add_child(bg)
	gulls = Control.new()
	gulls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gulls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gulls.draw.connect(_draw_gulls)
	gulls.visible = hr > 5.0 and hr < 20.5
	add_child(gulls)
	# 왼쪽을 어둡게(글자 가독성), 아래 가장자리 살짝 어둡게
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
void fragment(){
	float l = (1.0 - smoothstep(0.0, 0.50, UV.x)) * 0.52;
	float v = smoothstep(0.55, 1.0, distance(UV, vec2(0.5)) * 1.25) * 0.55;
	COLOR = vec4(0.03, 0.02, 0.015, clamp(l + v, 0.0, 0.9));
}"""
	shade.material = sm
	add_child(shade)

	# Safe-area menu: center the actual content, not a fixed 460px rectangle.
	# In extremely short windows the whole menu can scroll; no clipped action.
	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	menu_scroll.follow_focus = true
	add_child(menu_scroll)
	menu_center = CenterContainer.new()
	menu_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(menu_center)
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	menu_center.add_child(col)
	tag = _label(16, Color(0.93, 0.78, 0.45), 2)
	col.add_child(tag)
	title = _label(76, Color(1.0, 0.86, 0.5), 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)
	rule = _Ornament.new()
	rule.custom_minimum_size = Vector2(0, 18)
	col.add_child(rule)
	sub = _label(19, Color(0.95, 0.9, 0.8), 4)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	menu_gap = Control.new()
	menu_gap.custom_minimum_size = Vector2(0, 6)
	col.add_child(menu_gap)
	btn_new = UISkin.button("", "gold", Vector2(300, 64))
	btn_cont = UISkin.button("", "ink", Vector2(300, 64))
	btn_set = UISkin.button("", "paper", Vector2(300, 64))
	page = ColorRect.new()   # 펼친 장부의 한 쪽: 메뉴는 손으로 적은 항목처럼 보인다
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/title_page.gdshader")
	page.material = pm
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.show_behind_parent = true
	btn_new.add_child(page)
	for b in [btn_new, btn_cont, btn_set]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_size_override("font_size", 22)
		col.add_child(b)
	wardrobe_btn = UISkin.button("", "paper", Vector2(300, 64))
	wardrobe_btn.name = "OptionalWardrobe"
	wardrobe_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(wardrobe_btn)
	col.move_child(wardrobe_btn, btn_new.get_index() + 1)
	wardrobe_btn.hide()
	wardrobe_btn.pressed.connect(_open_optional_wardrobe)
	wardrobe_portrait=TextureRect.new()
	wardrobe_portrait.name="VerifiedNewCaptainPortrait"
	wardrobe_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	wardrobe_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wardrobe_portrait.custom_minimum_size=Vector2(84,84)
	wardrobe_portrait.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	wardrobe_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wardrobe_portrait.hide()
	col.add_child(wardrobe_portrait)
	col.move_child(wardrobe_portrait,wardrobe_btn.get_index()+1)
	wardrobe_portrait_label=_label(16,Color(0.95,0.9,0.8),2)
	wardrobe_portrait_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	wardrobe_portrait_label.hide()
	col.add_child(wardrobe_portrait_label)
	col.move_child(wardrobe_portrait_label,wardrobe_portrait.get_index()+1)
	for q in [[btn_new, true], [btn_cont, false], [btn_set, false], [wardrobe_btn, false]]: _entry(q[0], q[1])
	note_cont = _label(14, Color(0.42, 0.28, 0.14), 0)
	note_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_cont.add_child(note_cont)
	btn_new.pressed.connect(_on_new)
	btn_cont.pressed.connect(_on_continue)
	btn_set.pressed.connect(_toggle_settings)
	_build_settings()
	_build_save_dialog()
	L.changed.connect(_relabel)
	if is_instance_valid(wardrobe_router):
		wardrobe_router.availability_changed.connect(_relabel)
		wardrobe_router.pending_portrait_changed.connect(_set_pending_portrait)
	resized.connect(_layout)
	_relabel()


func _label(size: int, c: Color, outline: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	l.add_theme_constant_override("outline_size", outline)
	return l


func _relabel() -> void:
	tag.text = "SEA LEDGER · 1517"
	title.text = L.t("GAME_TITLE")
	if L.title_font:
		title.add_theme_font_override("font", L.title_font)
	sub.text = L.t("TITLE_TAGLINE")
	btn_new.text = L.t("TITLE_NEW")
	btn_cont.text = L.t("TITLE_CONTINUE")
	btn_set.text = L.t("TITLE_SETTINGS")
	if is_instance_valid(wardrobe_router):
		wardrobe_btn.text = wardrobe_router.label("start", L.lang)
		wardrobe_portrait_label.text = wardrobe_router.label("new_only", L.lang)
		wardrobe_btn.visible = wardrobe_router.available("start", "", true)
	_refresh_start_buttons()
	_relabel_save_dialog()
	_refresh_settings()
	_layout()


# The root already scales phone UI to 1.7. Work in that logical viewport,
# retain the project’s 64px-at-1280 touch targets, and reduce only decoration.
func _safe_rect() -> Rect2:
	var margin := 10.0 if OS.has_feature("mobile") or DisplayServer.window_get_size().y < 500 or size.y < 500.0 else 40.0
	var safe := Rect2(Vector2(margin, margin), (size - Vector2.ONE * margin * 2.0).max(Vector2.ZERO))
	if OS.has_feature("mobile"):
		var window_size := Vector2(DisplayServer.window_get_size())
		var display_safe := DisplayServer.get_display_safe_area()
		if window_size.x > 0.0 and window_size.y > 0.0 and display_safe.has_area():
			var ratio := size / window_size
			var mobile_safe := Rect2(Vector2(display_safe.position) * ratio, Vector2(display_safe.size) * ratio)
			var inset := Rect2(mobile_safe.position + Vector2.ONE * margin, mobile_safe.size - Vector2.ONE * margin * 2.0)
			var clipped := safe.intersection(inset)
			if clipped.has_area():
				safe = clipped
	return safe


func _layout() -> void:
	if menu_scroll == null or settings == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var safe := _safe_rect()
	var compact := OS.has_feature("mobile") or DisplayServer.window_get_size().y < 500 or size.y < 500.0
	menu_scroll.visible = not (compact and settings.visible)
	var menu_left := maxf(safe.position.x, 20.0 if compact else 56.0)
	var menu_width := maxf(1.0, minf(508.0 if compact else 472.0, safe.end.x - menu_left))
	menu_scroll.position = Vector2(menu_left, safe.position.y)
	menu_scroll.size = Vector2(menu_width, safe.size.y)
	col.custom_minimum_size.x = maxf(1.0, menu_width - 16.0)
	col.add_theme_constant_override("separation", 4 if compact else 10)
	tag.visible = not compact
	title.add_theme_font_size_override("font_size", 54 if compact else 76)
	var sub_size := 17 if compact else 19
	sub.add_theme_font_size_override("font_size", sub_size)
	sub.text = _tagline_for_width(col.custom_minimum_size.x, sub_size)
	rule.custom_minimum_size.y = 18.0
	menu_gap.custom_minimum_size.y = 12.0 if compact else 26.0
	for b in [btn_new, btn_cont, btn_set, wardrobe_btn]:
		b.custom_minimum_size = Vector2(minf(270.0 if compact else 300.0, col.custom_minimum_size.x), 64.0)
		b.add_theme_font_size_override("font_size", 20 if compact else 22)

	_page_fit.call_deferred(compact)
	var panel_width := minf(530.0, safe.size.x)
	var panel_height := minf(440.0, safe.size.y)
	var panel_left := safe.get_center().x - panel_width * 0.5 if compact else size.x * 0.5 - 60.0
	panel_left = clampf(panel_left, safe.position.x, safe.end.x - panel_width)
	settings.position = Vector2(panel_left, safe.get_center().y - panel_height * 0.5)
	settings.size = Vector2(panel_width, panel_height)
	lang_grid.columns = 1 if panel_width < 420.0 else 2
	quality_grid.columns = lang_grid.columns
	if save_modal != null:
		_layout_save_dialog(safe)


# Korean UI copy uses spaces between words. The default CJK line breaker may
# split an eojeol (e.g. 세/계의); wrap that copy at its measured spaces instead.
# Do not change the translation table, other languages, font, or menu width.
func _tagline_for_width(width: float, font_size: int) -> String:
	var translated := L.t("TITLE_TAGLINE")
	if L.lang != "ko":
		return translated
	var font := sub.get_theme_font("font")
	if font == null:
		return translated
	var available := maxf(1.0, width - 2.0 * sub.get_theme_constant("outline_size"))
	if font.get_string_size(translated, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available:
		return translated
	# Keep the final short clause together instead of leaving only the verb
	# ("건다.") on a second line when the preferred break fits both lines.
	var clause_at := translated.find(" 세계의 바다를 건다.")
	if clause_at > 0:
		var lead := translated.left(clause_at)
		var tail := translated.substr(clause_at + 1)
		if font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available and font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available:
			return lead + "\n" + tail
	var lines := PackedStringArray()
	var line := ""
	for word in translated.split(" ", false):
		var next_line := word if line.is_empty() else line + " " + word
		if not line.is_empty() and font.get_string_size(next_line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
			lines.append(line)
			line = word
		else:
			line = next_line
	if not line.is_empty():
		lines.append(line)
	return "\n".join(lines)


func _page_fit(compact: bool) -> void:   # 종이는 메뉴 항목 전체를 감싼다
	if page == null or not is_inside_tree(): return
	var last: Control = btn_set
	var m := Vector2(18, 14) if compact else Vector2(30, 24)
	page.position = -m
	page.size = Vector2(btn_new.size.x, last.global_position.y + last.size.y - btn_new.global_position.y) + m * 2.0
	(page.material as ShaderMaterial).set_shader_parameter("px", page.size)
	note_cont.text = _last_note()
	note_cont.position = Vector2(44, btn_cont.size.y - 21)

func _toggle_settings() -> void:
	settings.visible = not settings.visible
	_layout()
	if settings.visible:
		settings_scroll.scroll_vertical = 0
		btn_set_close.grab_focus()


## 장부에 적힌 항목: 줄친 종이 위 손글씨, 올리면 붉은 갈피가 나오고 글이 진해진다
func _entry(b: Button, first: bool) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(0.62, 0.36, 0.10, {"hover": 0.16, "pressed": 0.28, "focus": 0.10}.get(st, 0.0))
		f.border_color = Color(0.45, 0.28, 0.12, 0.45)
		f.border_width_bottom = 1
		f.content_margin_left = 44
		f.content_margin_right = 12
		b.add_theme_stylebox_override(st, f)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if L.title_font: b.add_theme_font_override("font", L.title_font)
	for q in [["font_color", Color(0.24, 0.12, 0.04)], ["font_hover_color", Color(0.52, 0.10, 0.06)], ["font_pressed_color", Color(0.40, 0.06, 0.04)], ["font_focus_color", Color(0.24, 0.12, 0.04)], ["font_disabled_color", Color(0.36, 0.26, 0.16, 0.55)]]: b.add_theme_color_override(q[0], q[1])
	b.add_theme_constant_override("outline_size", 0)
	var mark := Control.new()
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func():   # 붉은 갈피(고른 항목) 또는 금빛 점
		var y := b.size.y * 0.5
		if (b.is_hovered() or b.has_focus() or first) and not b.disabled:
			var w := 30.0 if b.is_hovered() else 24.0
			mark.draw_colored_polygon(PackedVector2Array([Vector2(-6, y - 11), Vector2(w, y - 11), Vector2(w - 8, y), Vector2(w, y + 11), Vector2(-6, y + 11)]), Color(0.58, 0.10, 0.07))
			mark.draw_line(Vector2(-6, y - 7), Vector2(w - 6, y - 7), Color(0.92, 0.70, 0.34, 0.8), 1.0)
			mark.draw_line(Vector2(-6, y + 7), Vector2(w - 6, y + 7), Color(0.92, 0.70, 0.34, 0.8), 1.0)
		else: mark.draw_circle(Vector2(18, y), 3.2, Color(0.55, 0.36, 0.14, 0.7)))
	b.add_child(mark)
	for sg in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]: sg.connect(mark.queue_redraw)

## 이어 하기에 적을 지난 기록(나라 · 항구 · 날수). 저장을 읽기만 한다
func _last_note() -> String:
	if not FileAccess.file_exists(GameState.SAVE_PATH): return ""
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
	if not d is Dictionary or not d.has("port") or not d.has("day"): return ""
	if not (GameState.data.Ports as Dictionary).has(str(d.port)): return ""
	return L.t("TITLE_LAST", {"port": GameState.port_name(str(d.port)), "n": int(d.day)})

func _draw_gulls() -> void:   # 먼 갈매기 몇 마리
	for i in 5:
		var sp := 0.010 + 0.004 * i
		var x := fposmod(0.13 * i * 1.7 + t0 * sp, 1.2) - 0.1
		var y := 0.20 + 0.07 * i + 0.018 * sin(t0 * 0.6 + i * 2.0)
		var p := Vector2(x, y) * size
		var w := (7.0 + 3.0 * (i % 3)) * size.y / 720.0
		var fl := sin(t0 * (5.0 + i * 0.6) + i) * 0.7 * (0.35 + 0.65 * maxf(0.0, sin(t0 * 0.5 + i)))
		var c := Color(0.16, 0.12, 0.13, 0.62)
		gulls.draw_polyline(PackedVector2Array([p + Vector2(-w, -w * fl), p + Vector2(-w * 0.45, -w * (0.32 + fl * 0.4)), p, p + Vector2(w * 0.45, -w * (0.32 + fl * 0.4)), p + Vector2(w, -w * fl)]), c, maxf(1.0, w * 0.14), true)

func _process(d: float) -> void:
	# 아주 느린 밀어 넣기(켄 번스) — 정지 화면이 살아 보이게
	t0 += d
	var s := 1.0 + 0.04 * (0.5 - 0.5 * cos(t0 * 0.08))
	if gulls and gulls.visible: gulls.queue_redraw()
	bg.pivot_offset = bg.size * Vector2(0.7, 0.5)
	bg.scale = Vector2(s, s)


# Existing saves can only be replaced by an explicit second action.
# A failed load remains on the title without deleting or replacing the file.
func _refresh_start_buttons() -> void:
	var blocked := _starting or not _save_dialog_kind.is_empty()
	btn_new.disabled = blocked
	btn_cont.disabled = blocked or not FileAccess.file_exists(GameState.SAVE_PATH)
	btn_set.disabled = blocked
	wardrobe_btn.disabled = blocked


func _build_save_dialog() -> void:
	save_modal = Control.new()
	save_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	save_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	save_modal.hide()
	add_child(save_modal)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.03, 0.02, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	save_modal.add_child(shade)
	save_panel = PanelContainer.new()
	save_panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 34))
	save_modal.add_child(save_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	save_panel.add_child(v)
	save_heading = _label(26, Color(0.3, 0.15, 0.05), 0)
	save_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(save_heading)
	save_scroll = ScrollContainer.new()
	save_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	save_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	save_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(save_scroll)
	save_message = _label(20, Color(0.25, 0.14, 0.06), 0)
	save_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_scroll.add_child(save_message)
	save_actions = GridContainer.new()
	v.add_child(save_actions)
	save_cancel = UISkin.button("", "paper", Vector2(0, 64))
	save_confirm = UISkin.button("", "gold", Vector2(0, 64))
	for b in [save_cancel, save_confirm]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_actions.add_child(b)
	save_cancel.pressed.connect(_dismiss_save_dialog)
	save_confirm.pressed.connect(_confirm_new)


func _layout_save_dialog(safe: Rect2) -> void:
	var width := minf(530.0, safe.size.x)
	var compact := width < 430.0
	save_actions.columns = 1 if compact else 2
	if not save_confirm.visible:
		save_actions.columns = 1
	var height := minf(360.0 if compact else 300.0, safe.size.y)
	save_panel.position = safe.get_center() - Vector2(width, height) * 0.5
	save_panel.size = Vector2(width, height)


func _relabel_save_dialog() -> void:
	if save_modal == null:
		return
	var restart := _save_dialog_kind == "restart"
	save_heading.text = L.t("TITLE_NEW" if restart else "TITLE_CONTINUE")
	save_message.text = L.t("TITLE_RESTART_WARNING" if restart else "TITLE_RESUME_ERROR")
	save_cancel.text = L.t("TITLE_RESTART_CANCEL" if restart else "CLOSE")
	save_confirm.text = L.t("TITLE_RESTART_CONFIRM")
	save_confirm.visible = restart


func _show_save_dialog(kind: String) -> void:
	_save_dialog_kind = kind
	settings.hide()
	save_modal.show()
	_relabel_save_dialog()
	_refresh_start_buttons()
	_layout()
	save_scroll.scroll_vertical = 0
	# Enter starts on the safe, non-destructive action.
	save_cancel.grab_focus()


func _dismiss_save_dialog() -> void:
	var was_restart := _save_dialog_kind == "restart"
	_save_dialog_kind = ""
	save_modal.hide()
	_refresh_start_buttons()
	if not _starting:
		if was_restart or btn_cont.disabled:
			btn_new.grab_focus()
		else:
			btn_cont.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _save_dialog_kind.is_empty() and event.is_action_pressed("ui_cancel"):
		_dismiss_save_dialog()
		get_viewport().set_input_as_handled()


func _set_pending_portrait(texture:Texture2D)->void:
	wardrobe_portrait.texture=texture
	wardrobe_portrait.visible=texture!=null
	wardrobe_portrait_label.visible=texture!=null

func _open_optional_wardrobe() -> void:
	if _starting or not _save_dialog_kind.is_empty() or not is_instance_valid(wardrobe_router): return
	wardrobe_router.open_location("start", L.lang, wardrobe_router.pending_portrait_or(null), "", true)


func _on_new() -> void:
	if _starting or not _save_dialog_kind.is_empty():
		return
	if FileAccess.file_exists(GameState.SAVE_PATH):
		_show_save_dialog("restart")
		return
	_begin_new()


func _confirm_new() -> void:
	if _save_dialog_kind != "restart" or _starting:
		return
	_save_dialog_kind = ""
	save_modal.hide()
	_begin_new()


func _begin_new() -> void:
	if _starting:
		return
	_starting = true
	_refresh_start_buttons()
	var op: Control = load("res://scripts/opening_ui.gd").new()
	op.wardrobe_router=wardrobe_router
	add_child(op)
	op.staged.connect(func():   # 나라를 고르면 시작 그림을 치우고 3D 무대를 보여 준다
		# opening_ui has just called GameState.new_game(pick). Keep the
		# actual chosen nation/story, activate only a verified pending look.
		if is_instance_valid(wardrobe_router):
			wardrobe_router.begin_new_appearance_session()
			GameState.appearance_hint=wardrobe_router.active_appearance_hint()
		for c in get_children():
			if c != op:
				(c as CanvasItem).visible = false)
	op.finished.connect(func():
		GameState.save_game()
		_close())


func _on_continue() -> void:
	if _starting or not _save_dialog_kind.is_empty():
		return
	if not GameState.load_game():
		_show_save_dialog("error")
		return
	if is_instance_valid(wardrobe_router):
		wardrobe_router.clear_appearance_session()
		wardrobe_router.call_deferred("restore_saved_appearance",GameState.appearance_hint.duplicate(true))
	_starting = true
	_refresh_start_buttons()
	_close()


func _close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		visible = false
		modulate.a = 1.0
		started.emit())


# ---------- 설정: 언어 4개 · 그래픽 품질 ----------
var lang_btns: Dictionary = {}
var q_btns: Dictionary = {}
var set_title: Label
var lang_lbl: Label
var q_lbl: Label


func _build_settings() -> void:
	settings = PanelContainer.new()
	settings.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 34))
	settings.visible = false
	add_child(settings)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	settings.add_child(shell)
	var header := HBoxContainer.new()
	shell.add_child(header)
	set_title = _label(26, Color(0.3, 0.15, 0.05), 0)
	set_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(set_title)
	btn_set_close = UISkin.button("", "paper", Vector2(120, 64))
	btn_set_close.pressed.connect(func():
		settings.hide()
		_layout()
		btn_set.grab_focus())
	header.add_child(btn_set_close)
	# Keep the close button separately reachable even when settings content scrolls.
	settings_scroll = ScrollContainer.new()
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	settings_scroll.follow_focus = true
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(settings_scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	settings_scroll.add_child(v)
	lang_lbl = _label(18, Color(0.25, 0.14, 0.06), 0)
	v.add_child(lang_lbl)
	lang_grid = GridContainer.new()
	lang_grid.columns = 2
	v.add_child(lang_grid)
	var names := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文"}
	for code in ["ko", "en", "ja", "zh_CN"]:
		var b := UISkin.button(names[code], "paper", Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): L.set_lang(code))
		lang_grid.add_child(b)
		lang_btns[code] = b
	q_lbl = _label(18, Color(0.25, 0.14, 0.06), 0)
	q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(q_lbl)
	quality_grid = GridContainer.new()
	quality_grid.columns = 2
	v.add_child(quality_grid)
	for q in ["high", "low"]:
		var b := UISkin.button("", "paper", Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			L._save_settings({"quality": q})
			_refresh_settings())
		quality_grid.add_child(b)
		q_btns[q] = b
	gf_btn = UISkin.button("", "gold", Vector2(0, 60))
	gf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gf_btn.pressed.connect(func(): add_child(load("res://scripts/gfx_panel.gd").new()))
	v.add_child(gf_btn)
	for k in ["vol_music", "vol_sfx"]:   # 음악·효과음 크기
		var l := _label(18, Color(0.25, 0.14, 0.06), 0)
		v.add_child(l)
		vol_lbls[k] = l
		var sl := HSlider.new()
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = Sfx.vol_music if k == "vol_music" else Sfx.vol_sfx
		sl.custom_minimum_size = Vector2(0, 48)
		sl.value_changed.connect(func(x: float):
			Sfx.set(k, x)
			L._save_settings({k: x})
			if k == "vol_sfx": Sfx.play("coin"))
		v.add_child(sl)


func _refresh_settings() -> void:
	if set_title == null:
		return
	set_title.text = L.t("TITLE_SETTINGS")
	btn_set_close.text = L.t("CLOSE")
	lang_lbl.text = L.t("SET_LANGUAGE")
	q_lbl.text = L.t("SET_QUALITY")
	vol_lbls.vol_music.text = L.t("SET_MUSIC")
	vol_lbls.vol_sfx.text = L.t("SET_SFX")
	gf_btn.text = L.t("GF_HEAD")
	q_btns["high"].text = L.t("SET_Q_HIGH")
	q_btns["low"].text = L.t("SET_Q_LOW")
	var cur_q: String = L._load_settings().get("quality", "high")
	for code in lang_btns:
		(lang_btns[code] as Button).modulate = Color(1, 1, 1) if code == L.lang else Color(0.75, 0.72, 0.68)
	for q in q_btns:
		(q_btns[q] as Button).modulate = Color(1, 1, 1) if q == cur_q else Color(0.75, 0.72, 0.68)


class _Ornament extends Control:
	# 금박 장식 줄: 가운데 마름모 + 양쪽 가는 선
	func _draw() -> void:
		var y := size.y * 0.5
		var gold := Color(0.92, 0.74, 0.38)
		draw_line(Vector2(0, y), Vector2(size.x * 0.44, y), gold, 1.5, true)
		draw_line(Vector2(size.x * 0.56, y), Vector2(size.x, y), gold, 1.5, true)
		var c := Vector2(size.x * 0.5, y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(9, 0), c + Vector2(0, 7), c + Vector2(-9, 0)]), gold)
		draw_circle(c + Vector2(-size.x * 0.06 - 4, 0), 2.5, gold)
		draw_circle(c + Vector2(size.x * 0.06 + 4, 0), 2.5, gold)
