extends Control
## A level-up reveals the actual rebuilt port in its existing World3D.
## It neither closes the market nor moves the original camera/ship.
var _host: Node3D
var _market: Control
var _prior: Camera3D
var _view: Camera3D
var _pid := ""
var _panel_was := false
var _dim_was := false
var _active := false
var _elapsed := 0.0
var _reduced := false
var _ratio := 1.0
var _marks: Array[Vector3] = []
var _new_houses := 0
const REVEAL_SECONDS := 4.2
const NEW_HOUSES := ["새 집 %d채 완공", "%d new houses built", "新しい家 %d軒", "新建房屋 %d 座"]

func _house_caption() -> String:
	var i := ["ko", "en", "ja", "zh_CN"].find(L.lang)
	return NEW_HOUSES[i if i >= 0 else 1] % _new_houses

func _actual_roofs(before: int, after: int, focus: Vector3) -> void:
	var city: Node3D = _host.port_root.get_node_or_null("ProceduralCity")
	if city == null: return
	var candidates: Array[Vector3] = []
	for q in city.get_meta("growth_house_anchors", []):
		if int(q.stage) <= before or int(q.stage) > after: continue
		_new_houses += 1
		candidates.append(city.to_global(q.roof))
	candidates.sort_custom(func(a, b): return a.distance_squared_to(focus) < b.distance_squared_to(focus))
	for p in candidates:
		if _marks.any(func(v): return Vector2(v.x - p.x, v.z - p.z).length() < 17.0): continue
		_marks.append(p)
		if _marks.size() >= 6: break

func open(host: Node3D, prior: Camera3D, market: Control, center: Vector3, pid: String, before: int, after: int) -> void:
	_host = host
	_market = market
	_prior = prior
	_pid = pid
	_panel_was = market.panel_box.visible
	_dim_was = market.dim.visible
	if not _panel_was or before >= after:
		queue_free()
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Build a single temporary camera in the same scene, not another viewport
	# or a fabricated image. Retain the navigation camera and all menu state.
	_view = Camera3D.new()
	_view.name = "HarborGrowthCamera"
	host.add_child(_view)
	_view.fov = 52.0
	_view.near = prior.near
	_view.far = prior.far
	_view.cull_mask = prior.cull_mask
	_view.environment = prior.environment
	_view.attributes = prior.attributes
	var from := center + Vector3(-95, 78, 100)
	var to := center + Vector3(-72, 62, 76)
	var focus := center + Vector3(6, 10, -76)
	_view.global_position = from
	_view.look_at(focus, Vector3.UP)
	_view.make_current()
	_active = true
	var settings := L._load_settings()
	_reduced = bool(settings.get("reduced_motion", false)) or bool(settings.get("reduce_motion", false))
	_ratio = UISkin.menu_touch_ratio()
	_actual_roofs(before, after, focus)
	_market._swipe = Vector2.INF
	_market.panel_box.hide()
	_market.dim.hide()
	var bar := PanelContainer.new()
	bar.anchor_left = 0.03
	bar.anchor_right = 0.97
	bar.offset_top = 8 * _ratio
	bar.offset_bottom = 78 * _ratio
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.13, 0.20, 0.94)
	bg.border_color = Color(0.72, 0.52, 0.26)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(9)
	bg.content_margin_left = 12
	bg.content_margin_right = 10
	bg.content_margin_top = 6
	bg.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", bg)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ceili(12 * _ratio))
	bar.add_child(row)
	var badge := PanelContainer.new()
	badge.custom_minimum_size.x = 64 * _ratio
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color("bf8f45")
	badge_style.border_color = Color("f3d490")
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(8)
	badge.add_theme_stylebox_override("panel", badge_style)
	row.add_child(badge)
	var level_text := Label.new()
	level_text.name = "GrowthBadge"
	level_text.text = "%d" % after
	level_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_text.add_theme_font_size_override("font_size", ceili(28 * _ratio))
	level_text.add_theme_color_override("font_color", Color("fff3d2"))
	badge.add_child(level_text)
	var captions := VBoxContainer.new()
	captions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.add_theme_constant_override("separation", 1)
	row.add_child(captions)
	var caption := Label.new()
	caption.clip_text = true
	caption.text = "%s   %s → %s" % [GameState.port_name(pid), L.t("HARBOR_LV_%d" % before), L.t("HARBOR_LV_%d" % after)]
	caption.add_theme_font_size_override("font_size", ceili(20 * _ratio))
	caption.add_theme_color_override("font_color", Color(1.0, 0.92, 0.73))
	captions.add_child(caption)
	if _new_houses > 0:
		var detail := Label.new()
		detail.name = "GrowthActualHouses"
		detail.clip_text = true
		detail.text = _house_caption()
		detail.add_theme_font_size_override("font_size", ceili(15 * _ratio))
		detail.add_theme_color_override("font_color", Color("f1d394"))
		captions.add_child(detail)
	var back := UISkin.button(L.t("CLOSE"), "paper", Vector2(96, 44) * _ratio)
	back.name = "GrowthClose"
	back.add_theme_font_size_override("font_size", ceili(18 * _ratio))
	back.pressed.connect(_finish)
	row.add_child(back)
	back.grab_focus()
	var pan := func(w: float):
		if is_instance_valid(_view):
			_view.global_position = from.lerp(to, w)
			_view.look_at(focus, Vector3.UP)
	if _reduced:
		pan.call(1.0)
	else:
		create_tween().tween_method(pan, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	queue_redraw()

func _draw() -> void:
	if not _active or not is_instance_valid(_view) or _marks.is_empty(): return
	var fade := clampf((REVEAL_SECONDS - _elapsed) / 0.6, 0.0, 1.0)
	if fade <= 0.01: return
	var inverse := get_global_transform_with_canvas().affine_inverse()
	for i in _marks.size():
		var world := _marks[i]
		if _view.is_position_behind(world): continue
		var p := inverse * _view.unproject_position(world)
		if p.x < 26 * _ratio or p.x > size.x - 26 * _ratio or p.y < 96 * _ratio or p.y > size.y - 26 * _ratio: continue
		var pulse := 0.5 if _reduced else (0.5 + 0.5 * sin(_elapsed * 5.0 - i * 0.55))
		var radius := (12.0 + 6.0 * pulse) * _ratio
		draw_circle(p, radius, Color(1.0, 0.79, 0.38, 0.12 * fade))
		draw_arc(p, radius, 0.0, TAU, 28, Color(1.0, 0.84, 0.46, 0.90 * fade), 2.0 * _ratio, true)
		if not _reduced:
			var star := p + Vector2(radius * 0.82, -radius * (1.05 + pulse * 0.35))
			var half := (2.0 + pulse * 2.0) * _ratio
			draw_line(star - Vector2(half, 0), star + Vector2(half, 0), Color(1.0, 0.93, 0.68, fade), 2.0 * _ratio, true)
			draw_line(star - Vector2(0, half), star + Vector2(0, half), Color(1.0, 0.93, 0.68, fade), 2.0 * _ratio, true)

func _input(e: InputEvent) -> void:
	if _active and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

func _process(d: float) -> void:
	if not _active: return
	if not is_instance_valid(_host) or not is_instance_valid(_market) or not _market.visible or not _host.docked or GameState.port_id != _pid or get_viewport().get_camera_3d() != _view or is_instance_valid(_market.scene_node) or is_instance_valid(_market.walk) or is_instance_valid(_market.village_node):
		_finish()
		return
	_elapsed += maxf(0.0, d)
	if _elapsed >= REVEAL_SECONDS:
		_finish()
		return
	queue_redraw()

func _finish() -> void:
	_release()
	queue_free()

func _exit_tree() -> void:
	_release()

func _release() -> void:
	if not _active: return
	_active = false
	# If another legitimate scene took the camera, don't steal it back.
	if is_instance_valid(_view):
		if _view.is_current() and is_instance_valid(_prior): _prior.make_current()
		_view.queue_free()
	_view = null
	if is_instance_valid(_market) and not is_instance_valid(_market.scene_node) and not is_instance_valid(_market.walk) and not is_instance_valid(_market.village_node):
		_market.panel_box.visible = _panel_was
		_market.dim.visible = _dim_was
