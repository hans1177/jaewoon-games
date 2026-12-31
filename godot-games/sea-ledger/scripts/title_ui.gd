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
var menu_center: Control
var _layout_stamp := 0
var menu_actions: GridContainer
var rule: Control
var menu_gap: Control
var settings_shell: VBoxContainer
var settings_body: VBoxContainer
var audio_sliders := {}
var lang_grid: GridContainer
var quality_grid: GridContainer
var btn_set_close: Button
var save_modal: Control
var save_panel: PanelContainer
var save_heading: Label
var save_message: Label
var save_body: VBoxContainer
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
var menu_panel: PanelContainer
var wardrobe_preview: HBoxContainer
var title_material: ShaderMaterial
var reduce_motion := false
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
	title_material = am
	var options: Dictionary = L._load_settings()
	reduce_motion = bool(options.get("reduce_motion", false)) or bool(options.get("reduced_motion", false))
	am.set_shader_parameter("calm", 0.0 if reduce_motion else 1.0)
	add_to_group("mare_toon_material_controller")
	set_cartoon(load("res://scripts/quiet.gd").art_style() == "cartoon")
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
	float l = (1.0 - smoothstep(0.0, 0.57, UV.x)) * 0.28;
	float v = smoothstep(0.57, 1.0, distance(UV, vec2(0.5)) * 1.25) * 0.36;
	COLOR = vec4(0.04, 0.08, 0.14, clamp(l + v, 0.0, 0.72));
}"""
	shade.material = sm
	add_child(shade)

	# Fixed safe-area title card. No ScrollContainer: main's global Flip
	# pagination must never cover any of these start or settings actions.
	menu_center = Control.new()
	menu_center.name = "TitleFixedMenu"
	add_child(menu_center)
	menu_panel = PanelContainer.new()
	menu_panel.name = "TitleMaterialCard"
	menu_center.add_child(menu_panel)
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	menu_panel.add_child(col)
	tag = _label(16, Color(0.91, 0.75, 0.43), 0)
	col.add_child(tag)
	title = _label(76, UISkin.MENU_IVORY, 2)
	title.add_theme_color_override("font_outline_color", UISkin.MENU_NAVY)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)
	rule = _Ornament.new()
	rule.custom_minimum_size = Vector2(0, 18)
	col.add_child(rule)
	sub = _label(19, UISkin.MENU_IVORY, 0)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	menu_gap = Control.new()
	menu_gap.custom_minimum_size = Vector2(0, 6)
	col.add_child(menu_gap)
	menu_actions = GridContainer.new()
	menu_actions.name = "TitleActions"
	menu_actions.columns = 1
	col.add_child(menu_actions)
	btn_new = Button.new()
	btn_cont = Button.new()
	btn_set = Button.new()
	for q in [[btn_new, "gold", "ship"], [btn_cont, "ink", "compass"], [btn_set, "paper", ""]]:
		var button := q[0] as Button
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_title_button(button, q[1], q[2])
		menu_actions.add_child(button)
	wardrobe_btn = Button.new()
	wardrobe_btn.name = "OptionalWardrobe"
	wardrobe_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_button(wardrobe_btn, "paper", "mask")
	menu_actions.add_child(wardrobe_btn)
	wardrobe_btn.hide()
	wardrobe_btn.pressed.connect(_open_optional_wardrobe)
	wardrobe_preview = HBoxContainer.new()
	wardrobe_preview.add_theme_constant_override("separation", 8)
	col.add_child(wardrobe_preview)
	wardrobe_preview.hide()
	wardrobe_portrait=TextureRect.new()
	wardrobe_portrait.name="VerifiedNewCaptainPortrait"
	wardrobe_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	wardrobe_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wardrobe_portrait.custom_minimum_size=Vector2(68,68)
	wardrobe_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wardrobe_preview.add_child(wardrobe_portrait)
	wardrobe_portrait_label=_label(16,UISkin.MENU_IVORY,0)
	wardrobe_portrait_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	wardrobe_portrait_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wardrobe_preview.add_child(wardrobe_portrait_label)
	note_cont = _label(14, Color(0.76, 0.65, 0.45), 0)
	note_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_cont.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_cont.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	col.add_child(note_cont)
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
	var margin := 10.0 if UISkin.small() or UISkin.window_pixels().y < 500 or size.y < 500.0 else 32.0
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


# Convert physical tap-size to the actual logical viewport. In particular,
# phone content_scale_factor=1.7 may make logical height much smaller than
# the physical display; a fixed 64 logical pixels causes needless pages.
func _physical_ratio() -> float:
	var px := UISkin.window_pixels()
	if px.x <= 0.0 or px.y <= 0.0: return 1.0
	return maxf(0.25, maxf(size.x / px.x, size.y / px.y))

func _compact_title() -> bool:
	return UISkin.small() or UISkin.window_pixels().y < 500 or size.y < 520.0

func _layout() -> void:
	if menu_center == null or settings == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var safe := _safe_rect()
	var compact := _compact_title()
	var ratio := _physical_ratio()
	var touch := maxf(26.0, 44.0 * ratio) if compact else maxf(48.0, 44.0 * ratio)
	var small_font := maxi(11, roundi(15.0 * ratio)) if compact else 16
	var action_font := maxi(12, roundi(19.0 * ratio)) if compact else 21
	menu_center.visible = not settings.visible
	var menu_left := maxf(safe.position.x, 16.0 if compact else 42.0)
	var menu_width := minf(safe.end.x - menu_left, maxf(300.0, safe.size.x * 0.62) if compact else 438.0)
	menu_width = minf(menu_width, 570.0 if compact else 438.0)
	menu_center.position = Vector2(menu_left, safe.position.y)
	menu_center.size = Vector2(menu_width, safe.size.y)
	menu_panel.size.x = menu_width
	var inset := 8 if compact else 16
	var mat := UISkin.menu_surface("navy", "normal", inset, 7 if compact else 12)
	mat.bg_color = Color(0.10, 0.18, 0.28, 0.94)
	menu_panel.add_theme_stylebox_override("panel", mat)
	col.custom_minimum_size.x = maxf(1.0, menu_width - 2.0 * inset - 6.0)
	col.add_theme_constant_override("separation", 3 if compact else 7)
	tag.visible = true
	tag.add_theme_font_size_override("font_size", small_font)
	var title_font_size := maxi(22, roundi(37.0 * ratio)) if compact else 48
	var tf := title.get_theme_font("font")
	while title_font_size > 18 and tf.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_font_size).x + 4.0 > col.custom_minimum_size.x:
		title_font_size -= 1
	title.add_theme_font_size_override("font_size", title_font_size)
	var sub_size := small_font if compact else 18
	sub.add_theme_font_size_override("font_size", sub_size)
	sub.text = _tagline_for_width(col.custom_minimum_size.x, sub_size)
	rule.custom_minimum_size.y = 4.0 if compact else 10.0
	menu_gap.custom_minimum_size.y = 0.0 if compact else 4.0
	menu_actions.columns = 2 if compact else 1
	menu_actions.add_theme_constant_override("h_separation", 5)
	menu_actions.add_theme_constant_override("v_separation", 4 if compact else 7)
	for b in [btn_new, btn_cont, btn_set, wardrobe_btn]:
		b.custom_minimum_size = Vector2(0, touch)
		b.add_theme_font_size_override("font_size", action_font)
		b.add_theme_constant_override("icon_max_width", maxi(12, roundi(touch * 0.32)))
		b.add_theme_constant_override("h_separation", 5)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var box := b.get_theme_stylebox(state) as StyleBoxFlat
			if box:
				box.content_margin_left = 8 if compact else 14
				box.content_margin_right = box.content_margin_left
				box.content_margin_top = 3
				box.content_margin_bottom = 3
	wardrobe_portrait.custom_minimum_size = Vector2.ONE * minf(touch, 44.0)
	wardrobe_portrait_label.add_theme_font_size_override("font_size", small_font)
	note_cont.add_theme_font_size_override("font_size", small_font)
	_layout_continue_note()
	_layout_settings(safe, compact, touch, small_font, action_font)
	if save_modal != null:
		_layout_save_dialog(safe)
	# Wrapped text reports its true minimum only after its width has been
	# assigned. Reflow once and explicitly shrink/center fixed panels; a
	# transient initial one-pixel wrap must not expand the final menu.
	_layout_stamp += 1
	_settle_fixed_layout.call_deferred(_layout_stamp, action_font)

func _settle_fixed_layout(stamp: int, action_font: int) -> void:
	await get_tree().process_frame
	if stamp != _layout_stamp or not is_inside_tree(): return
	_fit_title_buttons(action_font)
	await get_tree().process_frame
	if stamp != _layout_stamp or not is_inside_tree(): return
	var safe := _safe_rect()
	# Reapply final min after wrapping and button text sizing, not the huge
	# first-frame provisional minimum height from a narrow unlaid label.
	menu_panel.size = Vector2(menu_center.size.x, menu_panel.get_combined_minimum_size().y)
	menu_panel.position = Vector2(0.0, maxf(0.0, (safe.size.y - menu_panel.size.y) * 0.5))
	if settings.visible:
		settings.size = Vector2(settings.size.x, settings.get_combined_minimum_size().y)
		settings.position = safe.get_center() - settings.size * 0.5
	if save_modal.visible:
		save_panel.size = Vector2(save_panel.size.x, maxf(save_panel.get_combined_minimum_size().y, minf(260.0, safe.size.y)))
		save_panel.position = safe.get_center() - save_panel.size * 0.5

func _fit_title_buttons(font_size: int) -> void:
	for b in [btn_new, btn_cont, btn_set, wardrobe_btn]:
		if is_instance_valid(b) and b.visible:
			_fit_button(b, font_size)

func _fit_button(b: Button, preferred: int) -> void:
	var f := b.get_theme_font("font")
	var reserve := 2.0 * b.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT) + 4.0
	if b.icon != null: reserve += b.get_theme_constant("icon_max_width") + b.get_theme_constant("h_separation")
	var n := preferred
	while n > 10 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x + reserve > b.size.x:
		n -= 1
	b.add_theme_font_size_override("font_size", n)
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING

func _layout_settings(safe: Rect2, compact: bool, touch: float, small_font: int, action_font: int) -> void:
	var panel_width := minf(safe.size.x, maxf(420.0, safe.size.x * 0.90) if compact else 650.0)
	var panel_height := minf(safe.size.y, maxf(180.0, 5.0 * touch + 45.0) if compact else 390.0)
	settings.position = safe.get_center() - Vector2(panel_width, panel_height) * 0.5
	settings.size = Vector2(panel_width, panel_height)
	settings.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 9 if compact else 16, 7 if compact else 14))
	settings_shell.add_theme_constant_override("separation", 4 if compact else 8)
	settings_body.add_theme_constant_override("separation", 3 if compact else 7)
	lang_grid.columns = 4
	quality_grid.columns = 3
	set_title.add_theme_font_size_override("font_size", action_font + 3)
	for l in [lang_lbl, q_lbl, vol_lbls.vol_music, vol_lbls.vol_sfx]:
		l.add_theme_font_size_override("font_size", small_font)
	btn_set_close.custom_minimum_size = Vector2(maxf(75.0, touch * 1.4), touch)
	for b in lang_btns.values() + q_btns.values() + [gf_btn, btn_set_close]:
		b.custom_minimum_size.y = touch
		b.add_theme_font_size_override("font_size", action_font)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_fit_button.call_deferred(b, action_font)
	for sl in audio_sliders.values():
		sl.custom_minimum_size.y = touch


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


func _layout_continue_note() -> void:
	if note_cont == null or not is_inside_tree(): return
	note_cont.text = _last_note()
	note_cont.visible = not note_cont.text.is_empty()


func set_cartoon(enabled: bool) -> void:
	if title_material:
		title_material.set_shader_parameter("cartoon", 1.0 if enabled else 0.0)


func _toggle_settings() -> void:
	settings.visible = not settings.visible
	_layout()
	if settings.visible:
		btn_set_close.grab_focus()


## Shared modern menu materials: gold primary, navy secondary, cream utility.
func _title_button(button: Button, kind: String, icon_name: String) -> void:
	UISkin.menu_button_skin(button, kind, 16, 5)
	if L.title_font: button.add_theme_font_override("font", L.title_font)
	if not icon_name.is_empty(): button.icon = UISkin.icon(icon_name)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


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
	if reduce_motion or not is_visible_in_tree(): return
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
	save_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 20, 14))
	save_modal.add_child(save_panel)
	save_body = VBoxContainer.new()
	var v := save_body
	v.add_theme_constant_override("separation", 8)
	save_panel.add_child(v)
	save_heading = _label(26, Color(0.3, 0.15, 0.05), 0)
	save_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(save_heading)
	save_message = _label(20, Color(0.25, 0.14, 0.06), 0)
	save_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	save_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(save_message)
	save_actions = GridContainer.new()
	v.add_child(save_actions)
	save_cancel = UISkin.button("", "paper", Vector2(0, 64))
	UISkin.menu_button_skin(save_cancel, "paper")
	save_confirm = UISkin.button("", "gold", Vector2(0, 64))
	UISkin.menu_button_skin(save_confirm, "gold")
	for b in [save_cancel, save_confirm]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_actions.add_child(b)
	save_cancel.pressed.connect(_dismiss_save_dialog)
	save_confirm.pressed.connect(_confirm_new)


func _layout_save_dialog(safe: Rect2) -> void:
	var compact := _compact_title()
	var ratio := _physical_ratio()
	var touch := maxf(26.0, 44.0 * ratio) if compact else maxf(48.0, 44.0 * ratio)
	var width := minf(530.0, safe.size.x)
	var height := minf(260.0, safe.size.y)
	save_actions.columns = 2 if save_confirm.visible else 1
	save_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 9 if compact else 16, 7 if compact else 14))
	save_body.add_theme_constant_override("separation", 5 if compact else 9)
	save_heading.add_theme_font_size_override("font_size", maxi(18, roundi(24.0 * ratio)) if compact else 24)
	save_message.add_theme_font_size_override("font_size", maxi(12, roundi(18.0 * ratio)) if compact else 18)
	for b in [save_cancel, save_confirm]:
		b.custom_minimum_size.y = touch
		b.clip_text = true
		_fit_button.call_deferred(b, maxi(12, roundi(19.0 * ratio)) if compact else 20)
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
	wardrobe_preview.visible=texture!=null
	_layout()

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
	settings.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 16, 14))
	settings.visible = false
	add_child(settings)
	settings_shell = VBoxContainer.new()
	var shell := settings_shell
	shell.add_theme_constant_override("separation", 8)
	settings.add_child(shell)
	var header := HBoxContainer.new()
	shell.add_child(header)
	set_title = _label(26, Color(0.3, 0.15, 0.05), 0)
	set_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(set_title)
	btn_set_close = UISkin.button("", "paper", Vector2(120, 64))
	UISkin.menu_button_skin(btn_set_close, "paper")
	btn_set_close.pressed.connect(func():
		settings.hide()
		_layout()
		btn_set.grab_focus())
	header.add_child(btn_set_close)
	# All settings are visible at once; no global Flip/pagination wrapper.
	settings_body = VBoxContainer.new()
	var v := settings_body
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	shell.add_child(v)
	lang_lbl = _label(18, Color(0.25, 0.14, 0.06), 0)
	v.add_child(lang_lbl)
	lang_grid = GridContainer.new()
	lang_grid.columns = 2
	v.add_child(lang_grid)
	var names := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文"}
	for code in ["ko", "en", "ja", "zh_CN"]:
		var b := UISkin.button(names[code], "paper", Vector2(0, 64))
		UISkin.menu_button_skin(b, "paper")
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
		UISkin.menu_button_skin(b, "paper")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			L._save_settings({"quality": q})
			_refresh_settings())
		quality_grid.add_child(b)
		q_btns[q] = b
	gf_btn = UISkin.button("", "gold", Vector2(0, 60))
	UISkin.menu_button_skin(gf_btn, "gold")
	gf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gf_btn.pressed.connect(func(): add_child(load("res://scripts/gfx_panel.gd").new()))
	quality_grid.add_child(gf_btn)
	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 8)
	v.add_child(audio_row)
	for k in ["vol_music", "vol_sfx"]:   # 음악·효과음 크기
		var lane := VBoxContainer.new()
		lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lane.add_theme_constant_override("separation", 2)
		audio_row.add_child(lane)
		var l := _label(18, Color(0.25, 0.14, 0.06), 0)
		lane.add_child(l)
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
		lane.add_child(sl)
		audio_sliders[k] = sl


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
