extends VBoxContainer
## Read-only character view. Uses the same saved look/Persona/Human builder
## as gameplay; never commits an appearance or equips an item.
const Human = preload("res://scripts/human.gd")
const Look = preload("res://scripts/captain_look.gd")
const Faces = preload("res://scripts/faces.gd")
const Persona = preload("res://scripts/persona.gd")
var actor: Node3D
var view: SubViewportContainer
var live_3d := false
var _drag := false
var yaw := 0.22

func show_character(id: String, primary: String, portrait: Texture2D, narrow: bool) -> void:
	var scale_ := UISkin.menu_touch_ratio() if narrow else 1.0
	add_theme_constant_override("separation", ceili(3.0 * scale_))
	var profile := _look_for(id, primary)
	# A trusted wardrobe may not use the legacy Human model. Keep the real
	# dynamic portrait in that case rather than show a mismatched body.
	if profile.is_empty() or not _source_available(profile):
		_portrait(portrait, scale_)
		return
	view = SubViewportContainer.new()
	view.name = "LiveCharacter3D"
	view.stretch = true
	view.stretch_shrink = 2 if narrow else 1
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(104.0, 140.0) * scale_
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_rotate)
	add_child(view)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if narrow else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = UISkin.MENU_NAVY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.79, 0.83, 0.91)
	e.ambient_light_energy = 0.60
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	for q in [[Vector3(-34, 40, 0), Color(1.0, 0.92, 0.80), 1.05], [Vector3(-18, -145, 0), Color(0.55, 0.68, 1.0), 0.55]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = q[0]
		light.light_color = q[1]
		light.light_energy = q[2]
		vp.add_child(light)
	actor = Human.new()
	vp.add_child(actor)
	actor.build(profile)
	actor.rotation.y = yaw
	var h: float = float(profile.height) * (1.0 if profile.sex == "m" else 0.918)
	var cam := Camera3D.new()
	cam.fov = 37.0
	vp.add_child(cam)
	cam.position = Vector3(0.0, 1.05 * h, 3.4 * h)
	cam.look_at(Vector3(0.0, 0.88 * h, 0.0))
	live_3d = true
	var note := Label.new()
	note.text = ["드래그하여 회전", "Drag to rotate", "ドラッグで回転", "拖动旋转"][maxi(0, ["ko", "en", "ja", "zh_CN"].find(L.lang))]
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", ceili(11.0 * scale_))
	note.add_theme_color_override("font_color", UISkin.MENU_INK)
	add_child(note)

func _source_available(profile: Dictionary) -> bool:
	if not ResourceLoader.exists("res://assets/people/human_%s.glb" % str(profile.sex)) or not FileAccess.file_exists("res://assets/people/gait.json"): return false
	for i in 3:
		var part: String = Human.ARMS[str(profile.arms)][i]
		if part != "" and not ResourceLoader.exists("res://assets/people/arm_%s.glb" % part): return false
	return true

func _look_for(id: String, primary: String) -> Dictionary:
	var profile: Dictionary = {}
	if id == "":
		if not GameState.appearance_hint.is_empty(): return {}
		profile = Look.clean(GameState.saga.get("look", {}))
		if profile.is_empty():
			var heroes := Faces.heroes(GameState.nation_id)
			if not heroes.is_empty():
				profile = Persona.look(str(heroes[clampi(int(GameState.saga.get("face", 0)), 0, heroes.size() - 1)]))
	else:
		var path := str(Faces.data().get("crew", {}).get(id, ""))
		if path != "": profile = Persona.look(path)
	if profile.is_empty(): return {}
	# Equipment state is authoritative, not the cosmetic arms stored in a look.
	profile.arms = primary if Human.ARMS.has(primary) else ""
	return profile

func _portrait(texture: Texture2D, scale_: float) -> void:
	var pic := TextureRect.new()
	pic.name = "CurrentPortrait"
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.custom_minimum_size = Vector2(104.0, 140.0) * scale_
	add_child(pic)
	var note := Label.new()
	note.text = ["현재 초상", "Current portrait", "現在の肖像", "当前肖像"][maxi(0, ["ko", "en", "ja", "zh_CN"].find(L.lang))]
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", ceili(11.0 * scale_))
	note.add_theme_color_override("font_color", UISkin.MENU_INK)
	add_child(note)

func _rotate(e: InputEvent) -> void:
	if not is_instance_valid(actor): return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _drag = e.pressed
	elif e is InputEventMouseMotion and _drag: yaw += e.relative.x * 0.012
	elif e is InputEventScreenDrag: yaw += e.relative.x * 0.012
	actor.rotation.y = yaw
