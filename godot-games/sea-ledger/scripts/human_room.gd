extends Control
## 선장 꾸미기: 가운데 3D 전신(끌어서 돌리기·두 손가락/휠로 확대), 왼쪽 갈래, 오른쪽 조절.
## 고른 모습은 확인을 눌러야 돌려준다. 저장·결제·소유는 여기서 다루지 않는다.
signal done(look: Dictionary)
signal closed
const Human = preload("res://scripts/human.gd")
const Origin = preload("res://scripts/origin.gd")
const TABS := ["nation", "face", "detail", "hair", "body", "cloth", "extra", "job"]
const GOLD := Color(0.86, 0.68, 0.36)
const GROUPS := {"eye": ["eye_size", "eye_gap", "eye_tilt", "brow"], "nose": ["nose_long", "nose_wide", "nose_tip"], "mouth": ["mouth_wide", "lips", "mouth_corner"]}   # 뼈대를 바꾸는 막대(얼굴 폭·턱·이마)는 뺐다: 겹치면 일그러져서(오너 2026-12-27 17:51)
const DETAIL := ["eye_size", "eye_gap", "eye_tilt", "brow", "nose_wide", "nose_long", "nose_tip", "mouth_wide", "lips"]
const DYES := [Color(0.13, 0.19, 0.30), Color(0.34, 0.05, 0.05), Color(0.09, 0.20, 0.13), Color(0.40, 0.27, 0.09), Color(0.27, 0.14, 0.07), Color(0.05, 0.05, 0.055), Color(0.60, 0.55, 0.45), Color(0.23, 0.10, 0.25)]
# The existing 21 outfits only; grouping is presentation, not inventory or ownership.
const OUTFIT_GROUPS := {
	"sea": ["voyager", "sailor", "merchant", "hunter", "pirate", "soldier"],
	"work": ["cooper", "dockhand", "wife", "fishwife", "farmer"],
	"regional": ["caftan", "lungi", "kurta", "sari"],
	"east": ["joseon", "ming", "edo", "joseon_work", "ming_work", "edo_work"]
}
const NATION_GROUPS := {
	"west_europe": ["portugal", "spain", "england", "netherlands", "france", "venice"],
	"nordic": ["denmark", "sweden"],
	"other": ["ottoman", "swahili", "malabar"],
	"east_asia": ["china", "korea", "japan"],
	"americas": ["new_spain"]
}
const NATION_GROUP_LABELS := {
	"west_europe": ["서·남유럽", "West & South Europe", "西・南ヨーロッパ", "西南欧"],
	"nordic": ["북유럽", "Nordic", "北欧", "北欧"],
	"other": ["중동·아프리카·남아시아", "Middle East, Africa & South Asia", "中東・アフリカ・南アジア", "中东·非洲·南亚"],
	"east_asia": ["동아시아", "East Asia", "東アジア", "东亚"],
	"americas": ["아메리카", "Americas", "アメリカ", "美洲"]
}
const OUTFIT_GROUP_LABELS := {
	"sea": ["항해·모험", "Sea & adventure", "航海・冒険", "航海·冒险"],
	"work": ["생활·일꾼", "Daily & work", "生活・職人", "生活·劳作"],
	"regional": ["지역 복장", "Regional", "地域衣装", "地域服装"],
	"east": ["동아시아", "East Asia", "東アジア", "东亚"]
}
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
var side: BoxContainer
var _view_host: Control
var _part_nav: GridContainer
var _focus_parts: Dictionary = {}
var _scale := 1.0
var _group_override := ""
var _zoom_button: Button
var list: VBoxContainer
var scroll: ScrollContainer
var _outfit_host: VBoxContainer
var _outfit_group := ""
var _nation_group := ""
var _direct_choices := false
var _slider_grid: GridContainer
var _options_pane: PanelContainer
var drag_from := {}
var swing := 0
var preview_origin := ""
var preview_year := 1517

func open(start: Dictionary, initial_origin := "") -> void:
	preview_origin = initial_origin if Origin.valid(initial_origin) else str(GameState.saga.get("origin", ""))
	preview_year = 1517 if Origin.valid(initial_origin) else GameState.year()
	look = Human.DEFAULT.duplicate(true)
	look.merge(start, true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_configure_layout(UISkin.window_pixels(), get_viewport_rect().size)
	_stage()
	_frame()
	_refresh()


# Keep hit targets in physical pixels even when Godot stretches the canvas.
func _configure_layout(pixels:Vector2, logical:Vector2) -> void:
	if pixels.x<=0.0 or pixels.y<=0.0 or (DisplayServer.get_name()=="headless" and pixels.x<100.0):
		pixels=logical
	_scale=maxf(1.0,maxf(logical.x/maxf(1.0,pixels.x),logical.y/maxf(1.0,pixels.y)))
	nar=pixels.y<480.0

func _stage() -> void:
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 0, 0))
	add_child(background)
	_view_host = Control.new()
	_view_host.name = "CharacterPreviewArea"
	_view_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view_host)
	var c := SubViewportContainer.new()
	c.stretch = true
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load("res://scripts/quiet.gd").sharp(c)
	_view_host.add_child(c)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if nar else Viewport.MSAA_4X
	c.add_child(vp)
	load("res://scripts/quiet.gd").hush(self, vp)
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
	if ResourceLoader.exists("res://assets/env/one_wood.webp"): wood.albedo_texture = load("res://assets/env/one_wood.webp")
	wood.normal_enabled = true
	if ResourceLoader.exists("res://assets/env/one_wood_n.webp"): wood.normal_texture = load("res://assets/env/one_wood_n.webp")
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
	cam = Camera3D.new()
	vp.add_child(cam)
	_aim(1.0)


func _aim(k: float) -> void:
	zoom = lerpf(zoom, zoom_to, k)
	var h: float = float(look.height) * (1.0 if look.sex == "m" else 0.918)
	var z := smoothstep(0.0, 1.0, zoom)
	cam.fov = lerpf(30.0, 20.0, z)
	cam.position = Vector3(0, lerpf(1.12, 1.64 * h, z), lerpf(4.1 if not nar else 4.0, 1.62, z))
	cam.look_at(Vector3(0, lerpf(0.90 * h, 1.60 * h, z), 0))
	cam.h_offset = 0.0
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
	elif e is InputEventScreenDrag and touch.has(e.index):
		touch[e.index] = e.position
		yaw += e.relative.x * 0.009
		spin = e.relative.x * 0.12
		accept_event()
	elif e is InputEventMouseButton and touch.is_empty():
		if e.button_index == MOUSE_BUTTON_LEFT: held = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_to = minf(1.0, zoom_to + 0.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_to = maxf(0.0, zoom_to - 0.12)
	elif e is InputEventMouseMotion and held and touch.is_empty():
		yaw += e.relative.x * 0.009
		spin = e.relative.x * 0.12


# ---------- 틀 ----------
func _px(n: float) -> float: return n * _scale

func _sbox(_a: float, _edge := false) -> StyleBoxFlat:
	return UISkin.menu_surface("navy", "normal", ceili(_px(6)), ceili(_px(5)))

func _lab(t: String, px: int, c := UISkin.MENU_IVORY) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", ceili(_px(px)))
	l.add_theme_color_override("font_color", c)
	return l

func _btn(t: String, on: bool, cb: Callable, w := 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = t
	b.custom_minimum_size = Vector2(_px(maxf(44.0,w)), _px(44))
	b.add_theme_font_size_override("font_size", ceili(_px(13 if nar else 16)))
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UISkin.menu_button_skin(b, "gold" if on else "ink", ceili(_px(6)), ceili(_px(3)))
	b.pressed.connect(func():
		Sfx.play("click", -8.0)
		cb.call())
	UISkin.juice(b)
	return b

func _frame() -> void:
	var m := _px(5 if nar else 12)
	var top := _px(54) if nar else m
	var bottom := _px(54)
	var right_width := _px(320 if nar else 370)
	var left_width := _px(0 if nar else 188)
	var left := PanelContainer.new()
	left.name = "AppearanceCategoryRail"
	left.add_theme_stylebox_override("panel", _sbox(0.62, true))
	if nar:
		left.set_anchors_preset(Control.PRESET_TOP_WIDE)
		left.offset_left = m; left.offset_right = -m
		left.offset_top = m; left.offset_bottom = top
	else:
		left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		left.offset_left = m; left.offset_right = m + left_width
		left.offset_top = m; left.offset_bottom = -bottom
	add_child(left)
	side = BoxContainer.new()
	side.vertical = not nar
	side.add_theme_constant_override("separation", ceili(_px(3)))
	left.add_child(side)
	var right := PanelContainer.new()
	_options_pane = right
	right.name = "AppearanceOptionsPane"
	right.add_theme_stylebox_override("panel", _sbox(0.72, true))
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -right_width - m
	right.offset_right = -m
	right.offset_top = top + m if nar else top
	right.offset_bottom = -bottom
	add_child(right)
	var option_stack := VBoxContainer.new()
	option_stack.add_theme_constant_override("separation", ceili(_px(4)))
	right.add_child(option_stack)
	_part_nav = GridContainer.new()
	_part_nav.name = "AppearanceSubcategoryGrid"
	_part_nav.columns = 4
	_part_nav.add_theme_constant_override("h_separation", ceili(_px(3)))
	_part_nav.add_theme_constant_override("v_separation", ceili(_px(3)))
	option_stack.add_child(_part_nav)
	scroll = ScrollContainer.new()
	scroll.name = "AppearanceChoiceScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	option_stack.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", ceili(_px(5)))
	scroll.add_child(list)
	# Outfit selection never shares the ScrollContainer or global pager.
	_outfit_host = VBoxContainer.new()
	_outfit_host.name = "OutfitGroupedChoices"
	_outfit_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outfit_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outfit_host.add_theme_constant_override("separation", ceili(_px(4)))
	_outfit_host.hide()
	option_stack.add_child(_outfit_host)
	_view_host.offset_left = m if nar else left_width + m * 2
	_view_host.offset_top = top + m if nar else top
	_view_host.offset_right = -right_width - m * 2
	_view_host.offset_bottom = -bottom
	# One action strip instead of overlapping motion and confirm rows.
	var foot := HBoxContainer.new()
	foot.name = "AppearanceActions"
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_left = m; foot.offset_right = -m
	foot.offset_top = -bottom + m; foot.offset_bottom = -m
	foot.add_theme_constant_override("separation", ceili(_px(3)))
	add_child(foot)
	for a in ["idle", "walk", "run"]:
		foot.add_child(_btn(L.t("HR_" + a.to_upper()), false, func():
			man.play(a)
			if a != "idle": zoom_to = 0.0))
	_zoom_button = _btn(_short_menu("HR_ZOOM") if nar else L.t("HR_ZOOM"), false, func(): zoom_to = 0.0 if zoom_to > 0.5 else 1.0)
	_zoom_button.icon = UISkin.icon("find")
	_zoom_button.expand_icon = true
	_zoom_button.add_theme_constant_override("icon_max_width", ceili(_px(18)))
	foot.add_child(_zoom_button)
	foot.add_child(_btn(L.t("HR_UNDO"), false, undo))
	foot.add_child(_btn(L.t("HR_REDO"), false, redo))
	foot.add_child(_btn(_short_menu("HR_RANDOM") if nar else L.t("HR_RANDOM"), false, random))
	foot.add_child(_btn(L.t("HR_BACK"), false, func(): closed.emit()))
	foot.add_child(_btn(L.t("HR_OK"), true, func(): done.emit(look.duplicate(true))))
	for b: Button in foot.get_children(): b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _clear_controls(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _part_ids() -> Array:
	match tab:
		"nation": return ["HR_NATION", "HR_SEX"] + (["HR_FACES"] if str(look.nation) != "" else [])
		"face": return ["HR_SEX", "HR_TYPE", "HR_FACES", "HR_SHAPE", "HR_SKIN", "HR_EYE", "HR_AGE"]
		"detail": return ["HR_BROWS", "HR_G_EYE", "HR_G_NOSE", "HR_G_MOUTH"]
		"hair": return ["HR_HAIR"] + (["HR_BEARD"] if look.sex == "m" else []) + ["HR_HAIRCOL"]
		"body": return []
		"cloth":
			var ids: Array = ["HR_OUTFIT", "HR_SHOES"]
			for i in DYE_ON.size():
				if DYE_ON[i].any(func(n): return Human.CLOTH[look.outfit].has(n) or Human.HATS[look.hat].has(n)): ids.append("HR_DYE%d" % i)
			return ids
		"extra": return ["HR_HAT", "HR_ACC"]
		"job":
			var ids: Array = ["FO_TITLE", "HR_JOB"]
			for g in Human.ARM_GROUPS:
				if Human.ARM_GROUPS[g].any(func(w): return int(Human.ARMS[w][4]) <= preview_year): ids.append("HR_G_" + str(g).to_upper())
			ids.append("HR_MOVES")
			return ids
	return []

func _part_active(key: String) -> bool:
	var focus := String(_focus_parts.get(tab, ""))
	return focus == "" or focus == key

# Compact labels retain their full localized names as tooltips and headings.
func _short_menu(key:String) -> String:
	var short := {
		"HR_T_NATION":["나라","Nation","国","国家"],"HR_T_DETAIL":["세부","Detail","細部","细节"],
		"HR_T_HAIR":["머리","Hair","髪","头发"],"HR_T_CLOTH":["복장","Clothes","衣装","服装"],
		"HR_T_EXTRA":["장식","Extras","装飾","配饰"],"HR_T_JOB":["직업","Trade","職業","职业"],
		"HR_NATION":["나라","Nation","国","国家"],"HR_TYPE":["유형","Type","タイプ","类型"],
		"HR_SHAPE":["형태","Shape","輪郭","脸型"],"HR_FACES":["얼굴본","Preset","見本","范本"],
		"HR_HAIR":["머리","Style","髪型","发型"],"HR_HAIRCOL":["머리색","Colour","髪色","发色"],
		"HR_SHOES":["신발","Shoes","靴","鞋"],"HR_DYE0":["윗옷색","Shirt","上着色","上衣色"],
		"HR_DYE1":["겉옷색","Outer","外衣色","外衣色"],"HR_DYE2":["바지색","Pants","ズボン色","裤色"],
		"HR_DYE3":["장식색","Trim","装飾色","配饰色"],"HR_ACC":["장신구","Extras","装飾","配饰"],
		"FO_TITLE":["집안","Family","出身","家族"],"HR_JOB":["직업","Trade","職業","职业"],
		"HR_G_HEAVY":["중장비","Heavy","重装備","重装备"],"HR_MOVES":["동작","Moves","動作","动作"],
		"HR_ZOOM":["확대","Zoom","拡大","远近"],"HR_RANDOM":["랜덤","Random","ランダム","随机"]
	}
	return String(short[key][maxi(0,["ko","en","ja","zh_CN"].find(L.lang))]) if short.has(key) else L.t(key)

func _refresh_parts() -> void:
	_clear_controls(_part_nav)
	var ids := _part_ids()
	if ids.is_empty():
		_focus_parts.erase(tab)
		_part_nav.hide()
		return
	_part_nav.show()
	_part_nav.columns = mini(4 if nar else 3, ids.size())
	if not _focus_parts.get(tab, "") in ids: _focus_parts[tab] = ids[0]
	for id: String in ids:
		var b := _btn(_short_menu(id), id == _focus_parts[tab], func():
			_focus_parts[tab] = id
			scroll.scroll_vertical = 0
			_refresh())
		b.tooltip_text = L.t(id)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# A compact label keeps the real localized full title in its tooltip.
		_part_nav.add_child(b)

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
	if man.parts.is_empty() or str(man.look.sex) != str(look.sex): man.build(look)
	else:
		man.look = look.duplicate(true)
		man.apply()
	_refresh()

func undo() -> void:
	if past.is_empty(): return
	_outfit_group = ""
	_nation_group = ""
	later.append(look.duplicate(true))
	look = past.pop_back()
	_show()

func redo() -> void:
	if later.is_empty(): return
	_outfit_group = ""
	_nation_group = ""
	past.append(look.duplicate(true))
	look = later.pop_back()
	_show()

func random() -> void:
	_outfit_group = ""
	_nation_group = ""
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
	_clear_controls(side)
	_clear_controls(list)
	_clear_controls(_outfit_host)
	_refresh_parts()
	var grouped := tab == "cloth" and _part_active("HR_OUTFIT") and _outfit_groups_complete()
	var nation_grouped := tab == "nation" and _part_active("HR_NATION") and _nation_groups_complete()
	# These bounded subcategories fit as real controls in one viewport;
	# keep the ordinary scroll route for other sections not yet redesigned.
	var slider_section := tab == "body" or (tab == "detail" and not _part_active("HR_BROWS"))
	var cloth_detail := tab == "cloth" and (_part_active("HR_SHOES") or String(_focus_parts.get(tab,"")).begins_with("HR_DYE"))
	_direct_choices = slider_section or tab == "detail" or cloth_detail or (tab == "extra" and _part_active("HR_HAT"))
	var direct := grouped or nation_grouped or _direct_choices
	scroll.visible = not direct
	_outfit_host.visible = direct
	# Keep prior preview width on every unrelated subcategory.
	var margin := _px(5 if nar else 12)
	var width := _px((352 if nar else 500) if direct else (320 if nar else 370))
	_options_pane.offset_left = -width - margin
	_view_host.offset_right = -width - margin * 2
	_slider_grid = null
	if slider_section:
		_slider_grid = GridContainer.new()
		_slider_grid.name = "ShapeSliderGrid"
		_slider_grid.columns = 2
		_slider_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slider_grid.add_theme_constant_override("h_separation", ceili(_px(8)))
		_slider_grid.add_theme_constant_override("v_separation", ceili(_px(8)))
		_outfit_host.add_child(_slider_grid)
	if not nar: side.add_child(_lab(L.t("HR_TITLE"), 20, GOLD))
	for t in TABS:
		var tag: String = "HR_T_" + str(t).to_upper()
		var b := _btn(_short_menu(tag) if nar else L.t(tag), t == tab, func():
			tab = t
			_outfit_group = ""
			_nation_group = ""
			zoom_to = 1.0 if t in ["face", "detail", "hair"] else 0.0
			scroll.scroll_vertical = 0
			_refresh())
		b.tooltip_text = L.t(tag)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER if nar else HORIZONTAL_ALIGNMENT_LEFT
		var icon_name: String = {"nation":"flag","face":"mask","detail":"find","body":"crew","cloth":"personal_items","extra":"gem","job":"star"}.get(t,"")
		if not icon_name.is_empty(): b.icon = UISkin.icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", ceili(_px(18 if nar else 24)))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_child(b)
	match tab:
		"nation":
			if _part_active("HR_NATION"):
				if nation_grouped: _nation_choices()
				else:
					var f := _flow("HR_NATION")
					for n: String in Human.NATION:
						f.add_child(_nation_button(n, 118 if nar else 168))
					list.add_child(_nation_tip())
			_chips("HR_SEX", "sex", ["m", "f"], "HR_SEX_")
			if str(look.nation) != "" and _part_active("HR_FACES"):   # 나라 사람 여섯 얼굴을 바로 고른다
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
			if _part_active("HR_FACES"):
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
				_group_override = "HR_G_" + str(g).to_upper()
				if _part_active(_group_override):
					for k in GROUPS[g]: _slide("HR_D_" + k.to_upper(), "morph", k, -1.0, 1.0, float(look.morph.get(k, 0.0)))
				_group_override = ""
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
			if grouped: _outfit_choices()
			else: _chips("HR_OUTFIT", "outfit", Human.CLOTH.keys(), "HR_O_")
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
			if _part_active("HR_ACC"):
				var f := _flow("HR_ACC")
				for k in Human.ACC:
					f.add_child(_btn(L.t("HR_A_" + str(k).to_upper()), k in look.acc, func():
						var a: Array = look.acc.duplicate()
						if k in a: a.erase(k)
						else: a.append(k)
						change("acc", a)))
		"job":
			if _part_active("FO_TITLE"): _origin_preview()
			var jf := _flow("HR_JOB")
			for j in Human.JOBS:
				var id: String = Human.job_arms(j, str(look.get("nation", GameState.nation_id)))
				jf.add_child(_btn(L.t("HR_J_" + str(j).to_upper()), str(look.arms) == id, func(): change("arms", id)))
			jf.add_child(_btn(L.t("HR_J_NONE"), str(look.arms) == "", func(): change("arms", "")))
			for g in Human.ARM_GROUPS:
				var ids: Array = Human.ARM_GROUPS[g].filter(func(w): return int(Human.ARMS[w][4]) <= preview_year)
				_chips("HR_G_" + str(g).to_upper(), "arms", ids, "HR_W_")
			if _part_active("HR_MOVES"):
				list.add_child(_btn(L.t("HR_ATTACK"), true, func():
					zoom_to = 0.0
					swing += 1
					man.attack(swing)))
			var mv := _flow("HR_MOVES")
			for a in Human.MOVES:
				mv.add_child(_btn(L.t("HR_M_" + str(a).to_upper()), false, func():
					zoom_to = 0.0
					man.play(a)))

## 기존 3D 옷꾸미기의 직업 탭: 출신의 원판 장비를 시각적으로 확인한다.
func _origin_preview() -> void:
	var head := _lab(L.t("FO_TITLE") + " · " + Origin.name_of(preview_origin), 14 if nar else 20, GOLD)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(head)
	if Origin.valid(preview_origin):
		var perk := _lab(Origin.benefit(preview_origin), 13 if nar else 17)
		perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(perk)
		var gear := Origin.gear(preview_origin, preview_year)
		var nid := str(look.get("nation", ""))
		if nid == "": nid = GameState.nation_id
		for i in gear.size():
			var raw := str(gear[i])
			var arm := Origin.visual(raw, nid, preview_year)
			var label := L.t("FO_PREVIEW_PRIMARY" if i == 0 else "FO_PREVIEW_SECONDARY", {"name": Origin.gear_name(raw)})
			var b := _btn(label, str(look.arms) == arm, func(): change("arms", arm))
			b.custom_minimum_size.y = _px(52 if nar else 48)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(b)
	if preview_origin == "clergy":
		var bare_tip := _lab(L.t("FO_BARE_FALLBACK"), 12 if nar else 15)
		bare_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(bare_tip)
	var tip := _lab(L.t("FO_VISUAL_INFO" if Origin.valid(preview_origin) else "FO_OLD_SAVE"), 12 if nar else 15, Color(0.77, 0.70, 0.60))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(tip)
	list.add_child(HSeparator.new())

# Flag selection keeps the original look replacement and undo path intact.
# The grouping is customization presentation only; starting-region eligibility
# and every existing country preset remain unchanged.
func _nation_groups_complete() -> bool:
	var seen := {}
	for group: String in NATION_GROUPS:
		for id: String in NATION_GROUPS[group]:
			if seen.has(id) or not Human.NATION.has(id): return false
			seen[id] = true
	return seen.size() == Human.NATION.size()

func _nation_group_label(group: String) -> String:
	return String(NATION_GROUP_LABELS[group][maxi(0, ["ko","en","ja","zh_CN"].find(L.lang))])

func _nation_button(n: String, width := 0.0) -> Button:
	var b := _btn(L.t("HR_N_" + n.to_upper()), str(look.get("nation", "")) == n, func():
		past.append(look.duplicate(true))
		later.clear()
		look = Human.nation_look(n, look)
		look["nation"] = n
		_show(), width)
	b.name = "Nation_" + n
	var flag_path := "res://assets/ui/flags/%s.png" % n
	if ResourceLoader.exists(flag_path): b.icon = load(flag_path)
	b.expand_icon = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", ceili(_px(24 if nar else 36)))
	return b

func _nation_tip() -> Label:
	var tip := _lab(L.t("HR_NATION_TIP"), 11 if nar else 15, Color(0.70, 0.65, 0.57))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return tip

func _nation_grid(parent: Container, group: String, columns: int) -> void:
	var grid := GridContainer.new()
	grid.name = "NationGroup_" + group
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", ceili(_px(4)))
	grid.add_theme_constant_override("v_separation", ceili(_px(3)))
	parent.add_child(grid)
	for n: String in NATION_GROUPS[group]:
		var b := _nation_button(n)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)

func _nation_choices() -> void:
	if nar:
		if not NATION_GROUPS.has(_nation_group):
			for group: String in NATION_GROUPS:
				if String(look.get("nation","")) in NATION_GROUPS[group]: _nation_group = group
			if _nation_group.is_empty(): _nation_group = "west_europe"
		var regions := HBoxContainer.new()
		regions.name = "NationRegionTabs"
		regions.add_theme_constant_override("separation", ceili(_px(3)))
		_outfit_host.add_child(regions)
		var short := {"west_europe":["서유럽","West","西欧","西欧"],"nordic":["북유럽","Nordic","北欧","北欧"],
			"other":["기타","Other","他地域","其他"],"east_asia":["동아시아","E. Asia","東アジア","东亚"],"americas":["신대륙","America","米州","美洲"]}
		for group: String in NATION_GROUPS:
			var label := String(short[group][maxi(0, ["ko","en","ja","zh_CN"].find(L.lang))])
			var b := _btn(label, group == _nation_group, func():
				_nation_group = group
				_refresh())
			b.name = "NationTab_" + group
			b.tooltip_text = _nation_group_label(group)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			regions.add_child(b)
		_nation_grid(_outfit_host, _nation_group, 3)
	else:
		var board := GridContainer.new()
		board.name = "AllNationRegions"
		board.columns = 2
		board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board.add_theme_constant_override("h_separation", ceili(_px(12)))
		board.add_theme_constant_override("v_separation", ceili(_px(8)))
		_outfit_host.add_child(board)
		for group: String in NATION_GROUPS:
			var box := VBoxContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_theme_constant_override("separation", ceili(_px(3)))
			board.add_child(box)
			var title := _lab(_nation_group_label(group), 16, GOLD)
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(title)
			_nation_grid(box, group, 2)
	_outfit_host.add_child(_nation_tip())

# Compact screens show meaningful group tabs, not numbered scroll pages.
# Larger screens show all four groups simultaneously. Every button calls the
# existing change() path, preserving dyes/reset, history and final save signal.
func _outfit_groups_complete() -> bool:
	var seen := {}
	for group: String in OUTFIT_GROUPS:
		for id: String in OUTFIT_GROUPS[group]:
			if seen.has(id) or not Human.CLOTH.has(id): return false
			seen[id] = true
	return seen.size() == Human.CLOTH.size()

func _outfit_group_label(group: String) -> String:
	return String(OUTFIT_GROUP_LABELS[group][maxi(0, ["ko","en","ja","zh_CN"].find(L.lang))])

func _outfit_grid(parent: Container, group: String, columns: int) -> void:
	var grid := GridContainer.new()
	grid.name = "OutfitGroup_" + group
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", ceili(_px(4)))
	grid.add_theme_constant_override("v_separation", ceili(_px(3)))
	parent.add_child(grid)
	for id: String in OUTFIT_GROUPS[group]:
		var label := L.t("HR_O_" + id.to_upper())
		var b := _btn(label, String(look.outfit) == id, func(): change("outfit", id))
		b.name = "Outfit_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)

func _outfit_choices() -> void:
	if nar:
		if not OUTFIT_GROUPS.has(_outfit_group):
			for group: String in OUTFIT_GROUPS:
				if String(look.outfit) in OUTFIT_GROUPS[group]: _outfit_group = group
			if _outfit_group.is_empty(): _outfit_group = "sea"
		var groups := HBoxContainer.new()
		groups.name = "OutfitGroupTabs"
		groups.add_theme_constant_override("separation", ceili(_px(3)))
		_outfit_host.add_child(groups)
		for group: String in OUTFIT_GROUPS:
			var short := {"sea":["항해","Sea","航海","航海"],"work":["생활","Work","生活","生活"],
				"regional":["지역","Regional","地域","地域"],"east":["동아시아","East Asia","東アジア","东亚"]}
			var label := String(short[group][maxi(0, ["ko","en","ja","zh_CN"].find(L.lang))])
			var b := _btn(label, group == _outfit_group, func():
				_outfit_group = group
				_refresh())
			b.name = "OutfitTab_" + group
			b.tooltip_text = _outfit_group_label(group)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			groups.add_child(b)
		_outfit_grid(_outfit_host, _outfit_group, 3)
	else:
		var board := GridContainer.new()
		board.name = "AllOutfitGroups"
		board.columns = 2
		board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board.add_theme_constant_override("h_separation", ceili(_px(12)))
		board.add_theme_constant_override("v_separation", ceili(_px(8)))
		_outfit_host.add_child(board)
		for group: String in OUTFIT_GROUPS:
			var box := VBoxContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_theme_constant_override("separation", ceili(_px(3)))
			board.add_child(box)
			box.add_child(_lab(_outfit_group_label(group), 16, GOLD))
			_outfit_grid(box, group, 2)

func _flow(title: String) -> HFlowContainer:
	var title_label := _lab(L.t(title), 13 if nar else 16, GOLD)
	title_label.visible = _part_active(title)
	list.add_child(title_label)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", ceili(_px(4)))
	f.add_theme_constant_override("v_separation", ceili(_px(4)))
	f.visible = _part_active(title)
	list.add_child(f)
	return f

func _direct_grid(columns: int, name_hint: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = name_hint
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", ceili(_px(4)))
	grid.add_theme_constant_override("v_separation", ceili(_px(3)))
	_outfit_host.add_child(grid)
	return grid

func _chips(title: String, key: String, ids: Array, pre: String) -> void:
	if not _part_active(title): return
	var f: Container = _direct_grid(4, "DirectChoices_" + key) if _direct_choices else _flow(title)
	for id in ids:
		var label := L.t(pre + (str(id).to_upper() if str(id) != "" else "NONE"))
		var font: Font = get_theme_default_font()
		var w := clampf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ceili(_px(13 if nar else 16))).x / _scale + 16.0, 72.0, 148.0)
		var b := _btn(label, str(look[key]) == str(id), func(): change(key, id), 0.0 if _direct_choices else w)
		if _direct_choices:
			b.name = "Choice_" + key + "_" + (str(id) if str(id) != "" else "none")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.add_child(b)

func _swatch(title: String, cols: Array, at: int, cb: Callable) -> void:
	if not _part_active(title): return
	var f: Container = _direct_grid(4, "DirectSwatches_" + title) if _direct_choices else _flow(title)
	for i in cols.size():
		var b := Button.new()
		var z := _px(44.0)
		b.tooltip_text = "%d · #%s" % [i+1, Color(cols[i],1.0).to_html(false)]
		b.custom_minimum_size = Vector2(z, z)
		if _direct_choices:
			b.name = "Swatch_" + str(i)
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	if not _part_active(_group_override if _group_override != "" else title): return
	var direct_slider := is_instance_valid(_slider_grid)
	var h: Container = VBoxContainer.new() if direct_slider else HBoxContainer.new()
	var heading: HBoxContainer
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", ceili(_px(3)))
	var l := _lab(L.t(title), 12 if nar else 16)
	l.tooltip_text = L.t(title)
	l.custom_minimum_size.x = 0.0 if direct_slider else _px(84 if nar else 112)
	l.clip_text = true
	if direct_slider:
		heading = HBoxContainer.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(l)
		h.add_child(heading)
	else: h.add_child(l)
	var s := HSlider.new()
	s.name = "Slider_" + (sub if sub != "" else key)
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = _px(44)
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
	var value_label := _lab("%.2f" % v, 12 if nar else 15, GOLD)
	value_label.custom_minimum_size.x = _px(42)
	s.drag_started.connect(func(): drag_from = look.duplicate(true))
	s.value_changed.connect(func(x: float):   # 끄는 동안 바로 보이고, 되돌리기는 한 번으로 묶는다
		value_label.text = "%.2f" % x
		if sub != "": look[key][sub] = x
		else: look[key] = x
		man.look = look.duplicate(true)
		man.apply_shape())
	s.drag_ended.connect(func(ch: bool):
		if ch:
			past.append(drag_from)
			later.clear())
	h.add_child(s)
	if direct_slider:
		heading.add_child(value_label)
		_slider_grid.add_child(h)
	else:
		h.add_child(value_label)
		list.add_child(h)
