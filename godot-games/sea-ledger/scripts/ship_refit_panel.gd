extends Control
## Full-screen shipyard refit preview. The existing refit domain owns every
## price, purchase, lock, effect and save. This screen only compares candidates.
signal closed
const Feel = preload("res://scripts/ship_feel.gd")
const Paint = preload("res://scripts/ship_paint.gd")
var port_id := ""
var ship_id := ""
var category := "gun"
var selection := ""
var show_after := true
var _closing := false
var touch := 44.0
var ratio := 1.0
var choices: VBoxContainer
var category_row: HBoxContainer
var title_text: Label
var selected_text: Label
var compare_text: Label
var facts: VBoxContainer
var result_text: Label
var buy_button: Button
var model_note: Label
var before_button: Button
var after_button: Button
var preview_root: SubViewportContainer
var vp: SubViewport
var boat: Node3D
var ship_model: Node3D
var camera: Camera3D
var prop_nodes: Array[Node] = []
var model_radius := 1.0
var ship_length := 34.0
var model_exact := false
var model_path := ""
var model_ready := false
var visual_gun := ""
var yaw := 0.65

func _words(ko: String, en: String, ja: String, zh: String) -> String:
	match L.lang:
		"en": return en
		"ja": return ja
		"zh_CN": return zh
		_: return ko

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ship_id = GameState.ship_id
	ratio = UISkin.menu_touch_ratio()
	touch = 44.0 * ratio
	var background := ColorRect.new()
	background.color = UISkin.MENU_NAVY
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		layout.set_offset(side, 7.0 * ratio if side in [SIDE_LEFT, SIDE_TOP] else -7.0 * ratio)
	layout.add_theme_constant_override("separation", roundi(5*ratio))
	add_child(layout)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = touch
	header.add_theme_constant_override("separation", roundi(6*ratio))
	layout.add_child(header)
	title_text = _label("", 19, UISkin.MENU_IVORY)
	title_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_text)
	var close := _button(L.t("CLOSE"), "paper", "close")
	close.name = "CloseRefit"
	close.custom_minimum_size.x = 82 * ratio
	close.pressed.connect(go_back)
	header.add_child(close)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", roundi(5*ratio))
	layout.add_child(columns)
	var left := _panel(columns, "card", 0.28)
	left.custom_minimum_size.x = minf(205*ratio, size.x * 0.28)
	category_row = HBoxContainer.new()
	category_row.add_theme_constant_override("separation", roundi(3*ratio))
	left.add_child(category_row)
	choices = VBoxContainer.new()
	choices.name = "RefitChoices"
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", roundi(3*ratio))
	left.add_child(choices)
	var centre := _panel(columns, "plate", 0.43)
	centre.custom_minimum_size.x = minf(250*ratio, size.x * 0.35)
	var toggle := HBoxContainer.new()
	toggle.add_theme_constant_override("separation", roundi(3*ratio))
	centre.add_child(toggle)
	before_button = _button(_words("현재", "Current", "現在", "当前"), "paper")
	after_button = _button(_words("변경 후", "After", "変更後", "改装后"), "ink")
	for b in [before_button, after_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.add_child(b)
	before_button.pressed.connect(func(): show_after = false; _refresh_compare())
	after_button.pressed.connect(func(): show_after = true; _refresh_compare())
	preview_root = SubViewportContainer.new()
	preview_root.name = "ShipPreview"
	preview_root.stretch = true
	preview_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_root.custom_minimum_size.y = 92 * ratio
	preview_root.mouse_filter = Control.MOUSE_FILTER_STOP
	centre.add_child(preview_root)
	preview_root.gui_input.connect(_preview_input)
	preview_root.resized.connect(_camera_fit)
	model_note = _label("", 13, UISkin.MENU_IVORY)
	model_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(model_note)
	var right := _panel(columns, "card", 0.29)
	right.custom_minimum_size.x = minf(215*ratio, size.x*0.29)
	selected_text = _label("", 16, UISkin.MENU_INK)
	right.add_child(selected_text)
	compare_text = _label("", 13, UISkin.MENU_INK)
	right.add_child(compare_text)
	facts = VBoxContainer.new()
	facts.name = "RefitFacts"
	facts.add_theme_constant_override("separation", roundi(3*ratio))
	right.add_child(facts)
	result_text = _label("", 13, UISkin.MENU_INK)
	result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_text.clip_text = false
	result_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(result_text)
	buy_button = _button("", "gold", "coin")
	buy_button.name = "CommitRefit"
	buy_button.pressed.connect(_commit)
	right.add_child(buy_button)
	_build_preview()
	_refresh_options()

func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(font_size*ratio))
	l.add_theme_color_override("font_color", color)
	if L.body_font: l.add_theme_font_override("font", L.body_font)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, skin: String, icon_key := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = text
	b.custom_minimum_size = Vector2(0, touch)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", roundi(14*ratio))
	if L.body_font: b.add_theme_font_override("font", L.body_font)
	UISkin.menu_button_skin(b, skin, roundi(5*ratio), roundi(3*ratio))
	if not icon_key.is_empty():
		b.icon = UISkin.icon(icon_key)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", roundi(18*ratio))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

func _panel(parent: HBoxContainer, style: String, portion: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = portion
	p.add_theme_stylebox_override("panel", UISkin.menu_surface(style, "normal", roundi(5*ratio), roundi(5*ratio)))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", roundi(4*ratio))
	p.add_child(v)
	return v

func _clear(n: Node) -> void:
	for child in n.get_children():
		n.remove_child(child)
		child.queue_free()

# The live menu already initializes a valid refit state through ship_def().
# Never normalize or write malformed/absent state during this preview.
func _state() -> Dictionary:
	var r: Variant = GameState.saga.get("refit")
	if not r is Dictionary: return {}
	var gun := str(r.get("cannon", ""))
	var plate := int(r.get("plating", -1))
	if GameState.Refit.gun_def(gun).is_empty() or plate < 0 or plate > Combat.load_data().get("Plating", []).size(): return {}
	return {"gun": gun, "plate": plate}

func _option_ids(cur: Dictionary) -> Array:
	var result := []
	if cur.is_empty(): return result
	if category == "gun":
		for row in GameState.Refit.guns():
			var id := str(row.id)
			# Preserve existing purchase choices: no basic downgrade option.
			if id != "basic" and id != cur.gun: result.append(id)
	elif int(cur.plate) < Combat.load_data().get("Plating", []).size():
		result.append(str(int(cur.plate) + 1))
	return result

func _option_name(id: String) -> String:
	return L.t("RG_"+id.to_upper()) if category == "gun" else L.t("RP_"+id)

func _refresh_options() -> void:
	var cur := _state()
	_clear(category_row)
	for key in ["gun", "plate"]:
		var b := _button(_words("대포", "Guns", "大砲", "火炮") if key == "gun" else L.t("FAC_PLATING"), "ink" if category == key else "paper")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			category = key
			selection = ""
			show_after = true
			_refresh_options())
		category_row.add_child(b)
	_clear(choices)
	var ids := _option_ids(cur)
	if not ids.has(selection): selection = str(ids[0]) if not ids.is_empty() else ""
	for value in ids:
		var id := str(value)
		var b := _button(_option_name(id), "ink" if selection == id else "paper", "swords" if category == "gun" else "hull")
		b.name = "Option_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			selection = id
			show_after = true
			_refresh_options())
		choices.add_child(b)
	if ids.is_empty():
		var no := _label(L.t("RF_MAX") if not cur.is_empty() and category == "plate" else _words("선택할 개조 없음", "No available upgrade", "改装なし", "无改装选项"), 13, UISkin.MENU_INK)
		choices.add_child(no)
	_refresh_compare()

func comparison() -> Dictionary:
	var cur := _state()
	var base: Dictionary = GameState.data.get("Ships", {}).get(ship_id, {})
	if cur.is_empty() or base.is_empty() or ship_id != GameState.ship_id: return {}
	var gun := str(cur.gun)
	var plate := int(cur.plate)
	var next_gun := gun
	var next_plate := plate
	var valid := _option_ids(cur).has(selection)
	if valid:
		if category == "gun": next_gun = selection
		else: next_plate = int(selection)
	var prev: Dictionary = GameState.Refit.fit(base, gun, plate)
	var cand: Dictionary = GameState.Refit.fit(base, next_gun, next_plate)
	var block: Array = []
	var cost := 0
	if valid:
		if category == "gun":
			block = GameState.Refit.gun_block(selection)
			cost = maxi(0, GameState.Refit.gun_net(selection))
		else:
			block = GameState.Refit.plate_block()
			cost = int(Combat.load_data().Plating[next_plate-1].price)
		# The current purchase route also checks cargo overflow at confirmation.
		if block.is_empty() and GameState.Refit._over(next_gun, next_plate):
			block = ["FL_CARGO", {}]
	if port_id != GameState.port_id or not bool(GameState.port(port_id).get("shipyard", false)):
		block = ["FL_YARD", {}]
	return {"before": prev, "after": cand, "current_gun": gun, "candidate_gun": next_gun,
		"current_plate": plate, "candidate_plate": next_plate, "cost": cost,
		"before_bonus": float(GameState.Refit.gun_def(gun).get("mult", 0.0)),
		"after_bonus": float(GameState.Refit.gun_def(next_gun).get("mult", 0.0)),
		"valid": valid, "block": block}

func _fact(icon_key: String, label: String, before: String, after: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(3*ratio))
	facts.add_child(row)
	var ic := TextureRect.new()
	ic.texture = UISkin.icon(icon_key)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2.ONE * (17*ratio)
	row.add_child(ic)
	var caption := _label(label, 13, UISkin.MENU_INK)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var val := _label(before + "  →  " + after, 14, UISkin.MENU_INK)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)

func _refresh_compare() -> void:
	UISkin.menu_button_skin(before_button, "paper" if show_after else "ink", roundi(5*ratio), roundi(3*ratio))
	UISkin.menu_button_skin(after_button, "ink" if show_after else "paper", roundi(5*ratio), roundi(3*ratio))
	var d := comparison()
	_clear(facts)
	var vessel_name := L.name_of("ship", ship_id, str(GameState.data.get("Ships", {}).get(ship_id, {}).get("name", ship_id)))
	title_text.text = L.t("SUB_REFIT") + "  ·  " + vessel_name
	title_text.tooltip_text = title_text.text
	selected_text.text = _option_name(selection) if not selection.is_empty() else L.t("SUB_REFIT")
	selected_text.tooltip_text = selected_text.text
	compare_text.text = _words("현재 → 변경 후", "Current → After", "現在 → 変更後", "当前 → 改装后")
	if d.is_empty():
		result_text.text = _words("배 개조 정보를 불러올 수 없음", "Refit unavailable", "改装情報なし", "改装信息不可用")
		buy_button.disabled = true
		buy_button.text = L.t("SUB_REFIT")
		return
	_fact("crate", _words("기함 화물", "Ship cargo", "旗艦船倉", "旗舰货舱"), str(int(d.before.cargo)), str(int(d.after.cargo)))
	_fact("hull", _words("선체 한도", "Max hull", "船体上限", "船体上限"), str(int(d.before.hull)), str(int(d.after.hull)))
	_fact("speed", _words("기함 속도", "Ship speed", "旗艦速度", "旗舰速度"), "%.2f" % float(d.before.speed), "%.2f" % float(d.after.speed))
	_fact("swords", _words("게임 보너스", "Game bonus", "ゲーム補正", "游戏加成"), "%+d%%" % roundi(float(d.before_bonus)*100.0), "%+d%%" % roundi(float(d.after_bonus)*100.0))
	compare_text.tooltip_text = (L.t("RG_"+str(d.current_gun).to_upper()) + " → " + L.t("RG_"+str(d.candidate_gun).to_upper())) if category == "gun" else ("%d → %d" % [d.current_plate, d.candidate_plate])
	result_text.text = L.t(d.block[0], d.block[1]) if not d.block.is_empty() else (_words("미리보기만 · 장착 전", "Preview only", "プレビューのみ", "仅预览") if d.valid else L.t("RF_MAX"))
	buy_button.text = L.t("RF_FIT", {"n": d.cost}) if d.valid else L.t("RF_MAX")
	buy_button.tooltip_text = buy_button.text
	buy_button.disabled = not d.valid or not d.block.is_empty()
	if model_ready:
		var wanted := str(d.candidate_gun) if show_after else str(d.current_gun)
		var supported := wanted in ["basic", "culverin", "demi", "carronade", "steam_gun"]
		_set_visual_gun(wanted if supported else str(d.current_gun))
		var note := _words("끌어서 회전", "Drag to rotate", "ドラッグで回転", "拖动旋转")
		if (category == "plate" and show_after and d.valid) or not supported:
			note = _words("외형 미지원 · 수치 비교", "Stats only · visual pending", "外見未対応・数値比較", "仅比较数值·外观待实现")
		if not model_exact:
			note += " · " + _words("대체 모델", "Stand-in", "代替", "替代")
		model_note.text = note
	else:
		model_note.text = _words("3D 배 자산 없음", "Ship 3D unavailable", "3D船モデルなし", "无3D船模")
	model_note.tooltip_text = model_note.text

func _commit() -> void:
	var d := comparison()
	if d.is_empty() or not d.valid or not d.block.is_empty(): return
	# Explicit button press is the only path to existing purchase/save methods.
	var r: Array = GameState.Refit.buy_gun(selection) if category == "gun" else GameState.Refit.buy_plate()
	selection = ""
	show_after = false
	_refresh_options()
	result_text.text = L.t(r[0], r[1])

func go_back() -> void:
	if _closing: return
	_closing = true
	closed.emit()

func _bounds() -> AABB:
	var first := true
	var bounds := AABB()
	var meshes: Array[Node] = ship_model.find_children("*", "MeshInstance3D", true, false)
	if ship_model is MeshInstance3D: meshes.push_front(ship_model)
	var inv := boat.global_transform.affine_inverse()
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var box := inv * mi.global_transform * mi.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds

func _build_preview() -> void:
	var path := Feel.model(ship_id)
	model_path = path
	model_exact = path == "res://assets/ships/%s.glb" % ship_id
	if not ResourceLoader.exists(path, "PackedScene"): return
	var packed := load(path) as PackedScene
	if packed == null: return
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.size = Vector2i(512, 384)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.msaa_3d = Viewport.MSAA_2X
	preview_root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.21, 0.31)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.93, 0.87, 0.79)
	e.ambient_light_energy = 0.75
	env.environment = e
	vp.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -32, 0)
	light.light_energy = 1.0
	vp.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.4
	vp.add_child(fill)
	boat = Node3D.new()
	boat.name = "PreviewShipOnly"
	vp.add_child(boat)
	var node := packed.instantiate()
	if not node is Node3D:
		node.free()
		return
	ship_model = node as Node3D
	boat.add_child(ship_model)
	var box := _bounds()
	var ln := maxf(box.size.x, box.size.z)
	if ln <= 0.01: return
	ship_model.scale = Vector3.ONE * (34.0 / ln)
	box = _bounds()
	if box.size.x > box.size.z:
		ship_model.rotation_degrees.y = 90.0
		box = _bounds()
	ship_length = maxf(box.size.x, box.size.z)
	ship_model.position -= Vector3(box.get_center().x, box.position.y + minf(box.size.y * 0.10, ship_length * 0.040), box.get_center().z)
	# Existing ship visual material, isolated to the preview's instances.
	Paint.skin(boat)
	box = _bounds()
	model_radius = maxf(box.size.length() * 0.52, 1.0)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = model_radius * 20.0
	vp.add_child(camera)
	camera.look_at_from_position(Vector3(0, model_radius*0.65, model_radius*3.2)+box.get_center(), box.get_center())
	boat.rotation.y = yaw
	model_ready = true
	_camera_fit()

func _set_visual_gun(id: String) -> void:
	if visual_gun == id: return
	for n in prop_nodes:
		if is_instance_valid(n):
			boat.remove_child(n)
			n.queue_free()
	prop_nodes.clear()
	# Reuse the existing game's visual-only attachments, as in sea_battle_view.
	# No gameplay objects, targeting, combat simulation, or new mesh recipe.
	var base: Dictionary = GameState.data.get("Ships", {}).get(ship_id, {})
	for row in Paint.guns(boat, ship_id, ship_length, int(base.get("cannons", 4)), id):
		prop_nodes.append(row.n)
	visual_gun = id

func _camera_fit() -> void:
	if not is_instance_valid(camera): return
	var aspect := preview_root.size.x / maxf(1.0, preview_root.size.y)
	camera.size = model_radius * 2.15 / minf(1.0, maxf(0.15, aspect))

func _preview_input(event: InputEvent) -> void:
	if not model_ready: return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		yaw += event.relative.x * 0.012 / ratio
	elif event is InputEventScreenDrag:
		yaw += event.relative.x * 0.012 / ratio
	else: return
	boat.rotation.y = yaw
