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
	_market._swipe = Vector2.INF
	_market.panel_box.hide()
	_market.dim.hide()
	var bar := PanelContainer.new()
	bar.anchor_left = 0.03
	bar.anchor_right = 0.97
	bar.offset_top = 8
	bar.offset_bottom = 68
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
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	var caption := Label.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.clip_text = true
	caption.text = "%s   %s → %s" % [GameState.port_name(pid), L.t("HARBOR_LV_%d" % before), L.t("HARBOR_LV_%d" % after)]
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Color(1.0, 0.92, 0.73))
	row.add_child(caption)
	var back := UISkin.button(L.t("CLOSE"), "paper", Vector2(96, 44))
	back.pressed.connect(_finish)
	row.add_child(back)
	back.grab_focus()
	var pan := func(w: float):
		if is_instance_valid(_view):
			_view.global_position = from.lerp(to, w)
			_view.look_at(focus, Vector3.UP)
	create_tween().tween_method(pan, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _input(e: InputEvent) -> void:
	if _active and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

func _process(_d: float) -> void:
	if not _active: return
	if not is_instance_valid(_host) or not is_instance_valid(_market) or not _market.visible or not _host.docked or GameState.port_id != _pid or get_viewport().get_camera_3d() != _view or is_instance_valid(_market.scene_node) or is_instance_valid(_market.walk) or is_instance_valid(_market.village_node):
		_finish()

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
