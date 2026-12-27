extends Control
## 선장 꾸미기: 가운데 3D 전신(끌어서 돌리기·두 손가락/휠로 확대), 왼쪽 갈래, 오른쪽 조절.
## 고른 모습은 확인을 눌러야 돌려준다. 저장·결제·소유는 여기서 다루지 않는다.
signal done(look: Dictionary)
signal closed
const Human = preload("res://scripts/human.gd")
const PreviewIdle = preload("res://scripts/preview_idle.gd")
const TABS := ["nation", "face", "detail", "hair", "body", "cloth", "extra", "job"]
const GOLD := Color(0.86, 0.68, 0.36)
const GROUPS := {"contour": ["face_wide", "face_long", "forehead", "forehead_round", "cheek", "cheek_full", "jaw", "jaw_line", "chin", "ear"],
	"eye": ["eye_size", "eye_open", "eye_gap", "eye_tilt", "eye_fold", "eye_lid", "eye_deep", "eye_bag", "brow", "brow_angle"],
	"nose": ["nose_wide", "nose_long", "nose_bridge", "nose_root", "nose_tip", "nostril"],
	"mouth": ["mouth_wide", "lips", "mouth_corner"]}
const DETAIL := ["face_wide", "face_long", "forehead", "cheek", "cheek_full", "jaw", "jaw_line", "chin", "eye_size", "eye_gap", "eye_tilt", "eye_lid", "brow", "nose_wide", "nose_long", "nose_bridge", "nose_tip", "nostril", "mouth_wide", "lips"]
const DYES := [Color(0.13, 0.19, 0.30), Color(0.34, 0.05, 0.05), Color(0.09, 0.20, 0.13), Color(0.40, 0.27, 0.09), Color(0.27, 0.14, 0.07), Color(0.05, 0.05, 0.055), Color(0.60, 0.55, 0.45), Color(0.23, 0.10, 0.25)]
const DYE_ON := [["doublet", "pirate_shirt", "gambeson"], ["jerkin", "jerkin_skirt", "coat", "coat_skirt", "caftan", "caftan_skirt"], ["hose", "wide"], ["sash", "hat_beret", "hat_knit", "hat_bandana", "hat_turban"]]
var look := {}
var past: Array = []
var later: Array = []
var tab := "nation"
var man: Node3D
var cam: Camera3D
var vp: SubViewport
var yaw := 0.35
var spin := 0.0
var zoom := 0.0              # 0 = 전신, 1 = 얼굴
var zoom_to := 0.0
var held := false
var touch := {}
var nar := false
var touch_min := 44.0
var category_scroll: ScrollContainer
var right_panel: PanelContainer
var side: VBoxContainer
var list: VBoxContainer
var scroll: ScrollContainer
var drag_from := {}
var swing := 0

func open(start: Dictionary) -> void:
	look = Human.DEFAULT.duplicate(true)
	look.merge(start, true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	nar = get_viewport_rect().size.y < 480.0
	if nar:
		var logical := get_viewport_rect().size
		var pixels := Vector2(get_window().size)
		if pixels.x > 0.0 and pixels.y > 0.0:
			touch_min = ceilf(44.0 * maxf(1.0, maxf(logical.x / pixels.x, logical.y / pixels.y)))
	_stage()
	_frame()
	_refresh()


func _stage() -> void:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if nar else Viewport.MSAA_4X
	c.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.030, 0.026, 0.024)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.66, 0.70, 0.78)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	for q in [[Vector3(-34, 40, 0), Color(1.0, 0.92, 0.80), 1.05], [Vector3(-18, -145, 0), Color(0.55, 0.68, 1.0), 0.55], [Vector3(-5, -60, 0), Color(1.0, 0.75, 0.5), 0.16]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = float(q[2]) > 1.0
		l.directional_shadow_max_distance = 9.0
		vp.add_child(l)
	# 선장실: 널마루와 나무 벽, 창으로 드는 빛
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/env/one_wood.webp")
	wood.normal_enabled = true
	wood.normal_texture = load("res://assets/env/one_wood_n.webp")
	wood.albedo_color = Color(0.40, 0.33, 0.28)
	wood.roughness = 0.75
	wood.uv1_scale = Vector3(4, 4, 1)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	fl.mesh = pm
	fl.material_override = wood
	vp.add_child(fl)
	var wall: StandardMaterial3D = wood.duplicate()
	wall.albedo_color = Color(0.20, 0.155, 0.125)
	wall.uv1_scale = Vector3(7, 2.4, 1)
	var wl := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.size = Vector2(14, 5)
	bm.orientation = PlaneMesh.FACE_Z
	wl.mesh = bm
	wl.position = Vector3(0, 2.5, -2.6)
	wl.material_override = wall
	vp.add_child(wl)
	for i in 7:   # 기둥
		var b := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.16, 5, 0.18)
		b.mesh = bx
		b.position = Vector3(-4.2 + i * 1.4, 2.5, -2.52)
		b.material_override = wall
		vp.add_child(b)
	man = Human.new()
	vp.add_child(man)
	man.build(look)
	_preview_idle()
	cam = Camera3D.new()
	vp.add_child(cam)
	_aim(1.0)


## Only the directly reviewed unarmed male Voyager preview. Every other
## combination falls back to the original idle, including wide garments.
func _preview_idle_eligible() -> bool:
	return str(look.sex) == "m" and str(look.outfit) == "voyager" and str(look.arms) == "" \
		and str(look.hat) in ["", "bandana"] and str(look.shoes) == "boots_tall" \
		and str(look.type) == "med" and str(look.shape) == "oval" and look.morph.is_empty() \
		and look.acc.is_empty() and is_equal_approx(float(look.height), 1.0) \
		and is_equal_approx(float(look.get("frame", 1.0)), 1.0) \
		and is_zero_approx(float(look.build)) and is_zero_approx(float(look.strong)) \
		and is_zero_approx(float(look.age))

func _preview_idle() -> void:
	if man == null or man.anim == null: return
	if _preview_idle_eligible():
		var clip := PreviewIdle.make(man.anim)
		if clip != "":
			if man._state != "idle": man.play("idle")
			if man.anim.current_animation != clip: man.anim.play(clip, 0.35)
			return
	man.play("idle")

func _aim(k: float) -> void:
	zoom = lerpf(zoom, zoom_to, k)
	var h: float = float(look.height) * (1.0 if look.sex == "m" else 0.918)
	var z := smoothstep(0.0, 1.0, zoom)
	cam.fov = lerpf(30.0, 20.0, z)
	cam.position = Vector3(0, lerpf(1.12, 1.64 * h, z), lerpf(4.1 if not nar else 4.0, 1.62, z))
	cam.look_at(Vector3(0, lerpf(0.90 * h, 1.60 * h, z), 0))
	cam.h_offset = lerpf(0.12, 0.045, z)
	cam.v_offset = 0.0
	if nar and z < 1.0:
		# Bottom row consumes touch_min + 8 logical px; keep a further 8 px
		# of clear space above it. Perspective framing only, not model scale.
		var view_h := get_viewport_rect().size.y
		if view_h > 0.0:
			var reserve := minf(touch_min + 16.0, view_h * 0.4)
			var safe_ratio := (view_h - reserve) / view_h
			var fit := lerpf(1.0, safe_ratio / maxf(1.0, h), 1.0 - z)
			var half_tan := tan(deg_to_rad(cam.fov * 0.5)) / fit
			cam.fov = rad_to_deg(2.0 * atan(half_tan))
			# Shift the projected center up by half the reserved UI height;
			# the full-body perspective radius is measured at the target plane.
			var target := Vector3(0, lerpf(0.90 * h, 1.60 * h, z), 0)
			cam.v_offset = -cam.position.distance_to(target) * half_tan * reserve / view_h * (1.0 - z)
	man.rotation.y = yaw


func _process(d: float) -> void:
	if man == null:
		return
	yaw += spin * d
	spin = move_toward(spin, 0.0, d * 9.0) if not held else spin * 0.6
	_aim(1.0 - exp(-d * 7.0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: touch[e.index] = e.position
		else: touch.erase(e.index)
	elif e is InputEventScreenDrag and touch.size() == 2:
		var o: Array = touch.values()
		var was: float = (o[0] as Vector2).distance_to(o[1])
		touch[e.index] = e.position
		o = touch.values()
		zoom_to = clampf(zoom_to + ((o[0] as Vector2).distance_to(o[1]) - was) * 0.005, 0.0, 1.0)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: held = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_to = minf(1.0, zoom_to + 0.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_to = maxf(0.0, zoom_to - 0.12)
	elif e is InputEventMouseMotion and held and touch.size() < 2:
		yaw += e.relative.x * 0.009
		spin = e.relative.x * 0.12


# ---------- 틀 ----------
func _sbox(a: float, edge := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.055, 0.046, 0.040, a)
	s.set_content_margin_all(8 if nar else 14)
	s.set_corner_radius_all(4)
	if edge:
		s.border_color = Color(GOLD, 0.45)
		s.set_border_width_all(1)
	return s

func _lab(t: String, px: int, c := Color(0.90, 0.85, 0.76)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	return l

func _btn(t: String, on: bool, cb: Callable, w := 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(maxf(w, touch_min) if nar else w, touch_min if nar else 46)
	b.add_theme_font_size_override("font_size", 12 if nar else 17)
	b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76) if on else Color(0.78, 0.73, 0.66))
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.82))
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.36, 0.235, 0.10, 0.92) if on else Color(0.12, 0.10, 0.085, 0.80 if st == "normal" else 0.95)
		s.border_color = GOLD if on or st == "hover" else Color(GOLD, 0.22)
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 6 if nar else 10
		s.content_margin_right = s.content_margin_left
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(func():
		Sfx.play("click", -8.0)
		cb.call())
	UISkin.juice(b)
	return b

func _nation_columns() -> int:
	var vs := get_viewport_rect().size
	return 3 if not nar or (vs.x >= 900.0 and vs.y >= 400.0) else 2

func _right_width() -> float:
	if not nar: return 380.0
	# Wide landscape phones have room for all 15 countries while the
	# central full-body preview still clears the panel.
	return 300.0 if tab == "nation" and _nation_columns() == 3 else 262.0

func _nation_tile(n: String, cb: Callable) -> Button:
	var label := L.t("HR_N_" + n.to_upper())
	var b := _btn(label, str(look.get("nation", "")) == n, cb)
	b.set_meta("nation_id", n)
	b.tooltip_text = label
	b.custom_minimum_size = Vector2(touch_min if nar else 80.0, maxf(touch_min, 56.0) if nar else 68.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_FILL
	b.icon = load("res://assets/ui/flags/%s.png" % n)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 12 if nar else 15)
	b.add_theme_constant_override("icon_max_width", 25 if nar else 36)
	b.add_theme_constant_override("h_separation", 2)
	for st in ["normal", "hover", "pressed", "focus"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		s.content_margin_left = 3 if nar else 5
		s.content_margin_right = s.content_margin_left
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		b.add_theme_stylebox_override(st, s)
	return b

func _frame() -> void:
	var m := 8 if nar else 18
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _sbox(0.62, true))
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = m
	left.offset_top = m
	left.offset_right = m + (104 if nar else 190)
	left.offset_bottom = -m - (touch_min + 8.0 if nar else 0.0)
	add_child(left)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 3 if nar else 7)
	if nar:
		var lt := VBoxContainer.new()
		lt.add_theme_constant_override("separation", 4)
		left.add_child(lt)
		lt.add_child(_lab(L.t("HR_TITLE"), 15, GOLD))
		category_scroll = ScrollContainer.new()
		category_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		category_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lt.add_child(category_scroll)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		category_scroll.add_child(side)
		lt.add_child(_btn(L.t("HR_BACK"), false, func(): closed.emit()))
	else:
		left.add_child(side)
	var right := PanelContainer.new()
	right_panel = right
	right.add_theme_stylebox_override("panel", _sbox(0.72, true))
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -m - _right_width()
	right.offset_top = m
	right.offset_right = -m
	right.offset_bottom = -m - (touch_min + 8.0 if nar else 62)
	add_child(right)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5 if nar else 9)
	scroll.add_child(list)
	var foot := HBoxContainer.new()
	var mid := HBoxContainer.new()
	if nar:
		# One physical-touch row prevents overlapping independent bottom controls.
		var bottom := HBoxContainer.new()
		bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
		bottom.offset_left = m
		bottom.offset_right = -m
		bottom.offset_bottom = -m
		bottom.add_theme_constant_override("separation", 8)
		add_child(bottom)
		for row in [mid, foot]:
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", 4)
			bottom.add_child(row)
	else:
		foot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
		foot.offset_right = -m
		foot.offset_bottom = -m
		foot.add_theme_constant_override("separation", 6)
		add_child(foot)
		mid.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		mid.grow_vertical = Control.GROW_DIRECTION_BEGIN
		mid.offset_left = m * 2 + 190
		mid.offset_bottom = -m
		mid.add_theme_constant_override("separation", 6)
		add_child(mid)
	foot.add_child(_btn(L.t("HR_UNDO"), false, undo))
	foot.add_child(_btn(L.t("HR_REDO"), false, redo))
	foot.add_child(_btn(L.t("HR_RANDOM"), false, random))
	foot.add_child(_btn(L.t("HR_OK"), true, func(): done.emit(look.duplicate(true)), 84 if nar else 120))
	for a in ["idle", "walk", "run"]:
		mid.add_child(_btn(L.t("HR_" + a.to_upper()), false, func():
			if a == "idle": _preview_idle()
			else:
				man.play(a)
				zoom_to = 0.0))
	mid.add_child(_btn(L.t("HR_ZOOM"), false, func(): zoom_to = 0.0 if zoom_to > 0.5 else 1.0))
	if nar:
		for row in [mid, foot]:
			for child in row.get_children():
				child.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ---------- 바꾸기 ----------
func change(k: String, v: Variant, sub := "") -> void:
	past.append(look.duplicate(true))
	if past.size() > 60: past.pop_front()
	later.clear()
	_put(k, v, sub)
	_show()

func _put(k: String, v: Variant, sub: String) -> void:
	if sub != "": look[k][sub] = v
	else: look[k] = v
	if k == "sex":
		look.beard = ""
		look.hair = Human.HAIRS[v][0]
	elif k == "type":   # 추천값일 뿐, 뒤에 무엇이든 바꿀 수 있다
		var t: Dictionary = Human.TYPES[v]
		look.skin = t.skin
		look.hair_col = t.hair
		look.eye = t.eye
		look.nation = ""
	elif k == "outfit":
		look.dye = {}

func _show() -> void:
	var rebuilt: bool = man.parts.is_empty() or str(man.look.sex) != str(look.sex)
	var was_idle: bool = man._state == "idle"
	if rebuilt: man.build(look)
	else:
		man.look = look.duplicate(true)
		man.apply()
	if rebuilt or was_idle: _preview_idle()
	_refresh()

func undo() -> void:
	if past.is_empty(): return
	later.append(look.duplicate(true))
	look = past.pop_back()
	_show()

func redo() -> void:
	if later.is_empty(): return
	past.append(look.duplicate(true))
	look = later.pop_back()
	_show()

func random() -> void:
	past.append(look.duplicate(true))
	later.clear()
	var sx: String = look.sex
	_put("type", Human.TYPES.keys().pick_random(), "")
	var rn := RandomNumberGenerator.new()
	rn.randomize()
	Human.face_look(look, rn.randi(), rn)
	look.hair = Human.HAIRS[sx].pick_random()
	look.beard = Human.BEARDS.pick_random() if sx == "m" else ""
	look.age = snappedf(maxf(0.0, randf_range(-0.4, 0.8)), 0.05)
	look.build = snappedf(randf_range(-0.6, 0.6), 0.05)
	look.strong = snappedf(randf_range(0.0, 0.7), 0.05)
	look.outfit = Human.CLOTH.keys().pick_random()
	look.hat = Human.HATS.keys().pick_random()
	look.dye = {}
	_show()


# ---------- 갈래별 내용 ----------
func _refresh() -> void:
	if right_panel: right_panel.offset_left = -(8.0 if nar else 18.0) - _right_width()
	for c in side.get_children(): c.queue_free()
	for c in list.get_children(): c.queue_free()
	var prior_category_scroll := category_scroll.scroll_vertical if nar else 0
	if not nar: side.add_child(_lab(L.t("HR_TITLE"), 24, GOLD))
	for t in TABS:
		var b := _btn(L.t("HR_T_" + t.to_upper()), t == tab, func():
			tab = t
			zoom_to = 1.0 if t in ["face", "detail", "hair"] else 0.0
			scroll.scroll_vertical = 0
			_refresh())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_vertical = Control.SIZE_FILL
		side.add_child(b)
	if nar:
		category_scroll.set_deferred("scroll_vertical", prior_category_scroll)
	else:
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(sp)
		side.add_child(_btn(L.t("HR_BACK"), false, func(): closed.emit()))
	match tab:
		"nation":
			list.add_child(_lab(L.t("HR_NATION"), 12 if nar else 16, GOLD))
			var grid := GridContainer.new()
			grid.columns = _nation_columns()
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override("h_separation", 4 if nar else 7)
			grid.add_theme_constant_override("v_separation", 3 if nar else 7)
			list.add_child(grid)
			for n in Human.NATION:
				var b := _nation_tile(str(n), func():
					past.append(look.duplicate(true))
					later.clear()
					look = Human.nation_look(n, look)
					look["nation"] = n
					_show())
				grid.add_child(b)
			var tip := _lab(L.t("HR_NATION_TIP"), 11 if nar else 15, Color(0.70, 0.65, 0.57))
			tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(tip)
			_chips("HR_SEX", "sex", ["m", "f"], "HR_SEX_")
			if str(look.nation) != "":   # 나라 사람 여섯 얼굴을 바로 고른다
				var nf := _flow("HR_FACES")
				for i in 6:
					nf.add_child(_btn("%d" % (i + 1), int(look.face) == i, func():
						past.append(look.duplicate(true))
						later.clear()
						Human.nation_face(look, str(look.nation), i)
						_show(), 44 if nar else 58))
		"face":
			_chips("HR_SEX", "sex", ["m", "f"], "HR_SEX_")
			_chips("HR_TYPE", "type", Human.TYPES.keys(), "HR_TY_")
			var fc := _flow("HR_FACES")   # 문화별 얼굴본: 고른 뒤 막대로 더 다듬는다
			for i in (6 if str(look.nation) != "" else Human.FACES[look.type].size()):
				fc.add_child(_btn("%d" % (i + 1), int(look.get("face", 0)) == i and not look.morph.is_empty(), func():
					past.append(look.duplicate(true))
					later.clear()
					Human.nation_face(look, str(look.nation), i)
					_show(), 44 if nar else 58))
			_chips("HR_SHAPE", "shape", Human.SHAPES.keys(), "HR_SH_")
			var sk: Array = []
			for q in Human.SKINS:
				var a := Color(0.87, 0.65, 0.52).lerp(Color(0.33, 0.21, 0.145), q[0])
				sk.append(Color(a.r * q[1].r * 2.0, a.g * q[1].g * 2.0, a.b * q[1].b * 2.0))
			_swatch("HR_SKIN", sk, int(look.skin), func(i): change("skin", i))
			var ey := ["brown", "brownlight", "green", "blue", "grey"]
			_swatch("HR_EYE", [Color(0.20, 0.09, 0.04), Color(0.43, 0.25, 0.10), Color(0.25, 0.34, 0.16), Color(0.18, 0.34, 0.52), Color(0.42, 0.46, 0.48)], ey.find(look.eye), func(i): change("eye", ey[i]))
			_slide("HR_AGE", "age", "", 0.0, 1.0, float(look.age))
		"detail":
			_chips("HR_BROWS", "brows", [0, 1, 2, 3], "HR_BR_")
			for g in GROUPS:
				_flow("HR_G_" + str(g).to_upper())
				for k in GROUPS[g]: _slide("HR_D_" + k.to_upper(), "morph", k, -1.0, 1.0, float(look.morph.get(k, 0.0)))
		"hair":
			_chips("HR_HAIR", "hair", Human.HAIRS[look.sex], "HR_H_")
			if look.sex == "m": _chips("HR_BEARD", "beard", Human.BEARDS, "HR_B_")
			var hk: Array = Human.HAIR.keys()
			_swatch("HR_HAIRCOL", Human.HAIR.values().map(func(c): return Color(sqrt(c.r), sqrt(c.g), sqrt(c.b)) * 0.9), hk.find(look.hair_col), func(i): change("hair_col", hk[i]))
		"body":
			_slide("HR_HEIGHT", "height", "", 0.88, 1.14, float(look.height))
			_slide("HR_FRAME", "frame", "", 0.88, 1.14, float(look.get("frame", 1.0)))
			_slide("HR_BUILD", "build", "", -1.0, 1.0, float(look.build))
			_slide("HR_STRONG", "strong", "", 0.0, 1.0, float(look.strong))
		"cloth":
			_chips("HR_OUTFIT", "outfit", Human.CLOTH.keys(), "HR_O_")
			_chips("HR_SHOES", "shoes", ["boots_tall", "boots_fold", "shoes_low", "sandal", "straw", "clogs", "geta"], "HR_S_")
			for i in DYE_ON.size():
				var hit: Array = DYE_ON[i].filter(func(n): return Human.CLOTH[look.outfit].has(n) or Human.HATS[look.hat].has(n))
				if hit.is_empty(): continue
				_swatch("HR_DYE%d" % i, DYES.map(func(c): return Color(sqrt(c.r), sqrt(c.g), sqrt(c.b)) * 0.85), DYES.find(look.dye.get(hit[0], Color(9, 9, 9))), func(j):
					past.append(look.duplicate(true))
					later.clear()
					for n in hit: look.dye[n] = DYES[j]
					_show())
		"extra":
			_chips("HR_HAT", "hat", Human.HATS.keys(), "HR_HAT_")
			var f := _flow("HR_ACC")
			for k in Human.ACC:
				f.add_child(_btn(L.t("HR_A_" + str(k).to_upper()), k in look.acc, func():
					var a: Array = look.acc.duplicate()
					if k in a: a.erase(k)
					else: a.append(k)
					change("acc", a)))
		"job":
			var jf := _flow("HR_JOB")
			for j in Human.JOBS:
				var id: String = Human.job_arms(j, str(look.get("nation", GameState.nation_id)))
				jf.add_child(_btn(L.t("HR_J_" + str(j).to_upper()), str(look.arms) == id, func(): change("arms", id)))
			jf.add_child(_btn(L.t("HR_J_NONE"), str(look.arms) == "", func(): change("arms", "")))
			for g in Human.ARM_GROUPS:
				var ids: Array = Human.ARM_GROUPS[g].filter(func(w): return int(Human.ARMS[w][4]) <= GameState.year())
				_chips("HR_G_" + str(g).to_upper(), "arms", ids, "HR_W_")
			list.add_child(_btn(L.t("HR_ATTACK"), true, func():
				zoom_to = 0.0
				swing += 1
				man.attack(swing)))
			var mv := _flow("HR_MOVES")
			for a in Human.MOVES:
				mv.add_child(_btn(L.t("HR_M_" + str(a).to_upper()), false, func():
					zoom_to = 0.0
					man.play(a)))

func _flow(title: String) -> HFlowContainer:
	list.add_child(_lab(L.t(title), 12 if nar else 16, GOLD))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5 if nar else 7)
	f.add_theme_constant_override("v_separation", 5 if nar else 7)
	list.add_child(f)
	return f

func _chips(title: String, key: String, ids: Array, pre: String) -> void:
	var f := _flow(title)
	for id in ids:
		f.add_child(_btn(L.t(pre + (str(id).to_upper() if str(id) != "" else "NONE")), str(look[key]) == str(id), func(): change(key, id)))

func _swatch(title: String, cols: Array, at: int, cb: Callable) -> void:
	var f := _flow(title)
	for i in cols.size():
		var b := Button.new()
		var z := touch_min if nar else 40.0
		b.custom_minimum_size = Vector2(z, z)
		for st in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(cols[i], 1.0)
			s.set_corner_radius_all(int(z / 2))
			s.border_color = Color(1.0, 0.86, 0.5) if i == at else Color(0, 0, 0, 0.5)
			s.set_border_width_all(3 if i == at else 1)
			b.add_theme_stylebox_override(st, s)
		b.pressed.connect(func():
			Sfx.play("click", -8.0)
			cb.call(i))
		UISkin.juice(b)
		f.add_child(b)

func _slide(title: String, key: String, sub: String, lo: float, hi: float, v: float) -> void:
	var h := HBoxContainer.new()
	var l := _lab(L.t(title), 12 if nar else 16)
	l.custom_minimum_size.x = 74 if nar else 112
	l.clip_text = true
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = touch_min if nar else 36
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(0.25, 0.20, 0.15)
	bar.content_margin_top = 3
	bar.content_margin_bottom = 3
	bar.set_corner_radius_all(3)
	s.add_theme_stylebox_override("slider", bar)
	var fill := bar.duplicate()
	fill.bg_color = GOLD.darkened(0.25)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.drag_started.connect(func(): drag_from = look.duplicate(true))
	s.value_changed.connect(func(x: float):   # 끄는 동안 바로 보이고, 되돌리기는 한 번으로 묶는다
		if sub != "": look[key][sub] = x
		else: look[key] = x
		man.look = look.duplicate(true)
		man.apply_shape()
		if man.anim.current_animation == "preview/relaxed_idle" and not _preview_idle_eligible():
			man.play("idle"))
	s.drag_ended.connect(func(ch: bool):
		if ch:
			past.append(drag_from)
			later.clear())
	h.add_child(s)
	list.add_child(h)
