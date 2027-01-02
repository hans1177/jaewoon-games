extends Control
## 항구 걷기(오너 2026-12-27 21:42 "항구에서 실제 걷기", 21:51): 선장이 부두와 거리를 걸어 다니며 팻말 앞에서 시설에 들르고 주민에게 말을 건다.
## 시설 안의 일은 모두 이미 있는 화면(market_ui)이 맡는다. 여기서는 걷고, 보고, 고를 뿐 돈·물건은 건드리지 않는다.
## 보는 법 셋: 뒤에서 · 어깨너머 · 내 눈. 끌면 둘러본다. 다음 할 일이 있는 곳에는 금빛 기둥이 선다.
signal visit(what: String)
signal sail
const Human = preload("res://scripts/human.gd")
const GaitSync = preload("res://scripts/locomotion_sync.gd")
const Folk = preload("res://scripts/port_folk.gd")
const Pad = preload("res://scripts/play_pad.gd")
const VIEWS := [[5.4, 2.35, 0.0, 52.0], [2.7, 1.95, 0.55, 58.0], [0.0, 1.72, 0.0, 66.0]]   # 거리, 눈높이, 옆으로, 화각
var main: Node
var market: Control
var pid := ""
var node: Node3D             # 부두 가운데가 원점(port_folk 와 같은 자리)
var folk: Node3D
var hero: Node3D
var pad: Control
var hud: Control
var hf := Callable()         # 도시 땅 높이(x, 뒤로 깊이)
var walls: Array = []        # [x, z, 반지름]
var spots: Array = []        # {id, at, icon, name, go}
var guests: Array = []       # 떠도는 항해자 [사람, 자료]
var near := {}
var goal := {}
var pillar: MeshInstance3D
var yaw := 0.0               # 0 = 도시 쪽을 본다
var pitch := -0.12
var mode := 0
var still := 0.0
var speed := 0.0
var t := 0.0
var asleep := false
var say := {}                # {who, text, t}
var saying: Control
var tip_t := 7.0


func open(p: String) -> void:
	pid = p
	main = get_tree().current_scene
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if main.rendered_port_id != pid or not is_instance_valid(main.port_root) or main.port_root.get_meta("home_signature", "") != GameState.Homes.exterior_key(pid): main._build_port(pid)
	folk = main.port_root.get_node("PortFolk")
	folk.stroll(true)
	hf = main.port_root.get_meta("ground", Callable())
	node = Node3D.new()
	main.add_child(node)
	node.global_position = folk.global_position
	_film()
	var q = load("res://scripts/quiet.gd").hush(self, get_tree().root, true)
	q.crowd = true
	_walls()
	_spots()
	hero = Human.new()
	node.add_child(hero)
	var l: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = Human.for_nation(GameState.nation_id)
	l = l.duplicate(true)
	l.arms = ""
	hero.build(l)
	hero.scale *= 1.12
	hero.position = Vector3(-1.5, 0, 11.0)
	hero.rotation.y = PI
	hero.alive(func(x: float, z: float) -> float: return node.global_position.y + ground(x - node.global_position.x, z - node.global_position.z))
	hero.play("idle", 0.0)
	_guests()
	pad = Pad.new()
	pad.keys = [{"id": "go", "label": "PW_GO", "icon": "finger", "at": Vector2(96, 104), "r": 54, "joy": JOY_BUTTON_A, "key": KEY_E},
		{"id": "view", "label": "PW_VIEW", "icon": "swap", "at": Vector2(212, 74), "r": 36, "joy": JOY_BUTTON_Y, "key": KEY_V}]
	pad.down.connect(func(id):
		if id == "view":
			mode = (mode + 1) % VIEWS.size()
			Sfx.play("whoosh", -14.0)
		elif id == "go": _go())
	add_child(pad)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -14
	bar.offset_top = 12
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	for b in [["PW_WHAT", "ink", func(): _todo()], ["PW_MENU", "paper", func(): _to("tab:" + market.tab)], ["PW_SAIL", "gold", func(): sail.emit()]]:
		var bt := UISkin.button(L.t(b[0]), b[1], Vector2(112, 52))
		bt.pressed.connect(b[2])
		bar.add_child(bt)
	task = Button.new()   # 지금 할 일 판: 누르면 저절로 걸어간다
	task.focus_mode = Control.FOCUS_NONE
	task.clip_contents = true
	for st in ["normal", "hover", "pressed", "focus"]:
		var fl := StyleBoxFlat.new()
		fl.bg_color = Color(0.11, 0.065, 0.035, 0.86 if st != "hover" else 0.95)
		fl.border_color = Color(0.95, 0.74, 0.36)
		fl.set_border_width_all(1)
		fl.border_width_left = 5
		fl.set_corner_radius_all(8)
		task.add_theme_stylebox_override(st, fl)
	task.pressed.connect(func():
		auto = not auto and not goal.is_empty()
		Sfx.play("confirm" if auto else "tap", -4.0))
	task.draw.connect(_draw_task)
	add_child(task)
	pillar = _beam()
	_make_trail()
	_aim()


func _film() -> void:
	main.cine("walk")
	main.cinema.director = _camera


## 땅 높이(부두 기준). 부두는 평평하고, 뒤로 가면 도시 언덕을 따른다
func ground(x: float, z: float) -> float:
	if z > -60.0 or not hf.is_valid(): return 0.0
	return lerpf(0.0, float(hf.call(x, -58.0 - z)) - 2.5 + 0.12, smoothstep(-60.0, -66.0, z))


func _walls() -> void:
	for q in main.PortCity.plots(pid, clampi(GameState.harbor_level(pid), 1, 5)):
		if absf(float(q[0])) > 130.0 or float(q[1]) > 170.0: continue
		if int(q[1]) < 3 and absf(float(q[0])) < 122.0: continue
		walls.append([float(q[0]), -58.0 - float(q[1]), float(q[2]) * 0.46])
	for g in main.PortCity.great_at(pid): walls.append([g.x, -58.0 - g.y, 13.0])
	for x in [19.5, -19.5, 25.6, -25.6, 31.7, -31.7]: walls.append([x, -15.7, 1.9])
	walls.append([0.0, -11.0, 2.3])
	if pid != "london": walls.append([98.0, -30.0, 14.0])   # London Bridge is on the actual river, outside this walking area.
	for s in Folk.STUFF: walls.append([float(s[1]), float(s[2]), 0.9])


## 팻말 자리. 집에 딸린 곳은 가장 가까운 앞줄 집 문 앞에 세운다
var doors: Array = []
func _door(x: float) -> Vector3:
	var best: Array = []
	for q in main.PortCity.plots(pid, clampi(GameState.harbor_level(pid), 1, 5)):
		if int(q[5]) < -1 or float(q[1]) < 3.0 or float(q[1]) > 44.0 or absf(float(q[0])) > 100.0: continue
		if doors.any(func(o): return Vector2(o.x - float(q[0]), o.y - float(q[1])).length() < 9.0): continue   # 한 집에 팻말 둘은 안 된다
		var d := absf(float(q[0]) - x) + float(q[1]) * 0.8
		if best.is_empty() or d < best[0]: best = [d, Vector3(float(q[0]), 0, -58.0 - float(q[1]) + float(q[2]) * 0.46 + 2.2), Vector2(q[0], q[1])]
	if best.is_empty(): return Vector3(x, 0, -52)
	doors.append(best[2])
	var p: Vector3 = best[1]
	p.y = ground(p.x, p.z)
	return p


func _spots() -> void:
	var F = load("res://scripts/festival.gd")
	var home_lot: Array = main.PortCity.home_plot(pid) if GameState.Homes.owned(pid) else []
	if home_lot.size() == 7: doors.append(Vector2(home_lot[0], home_lot[1]))
	var l: Array = [["trade", Vector3(16.4, 0, -12.6), "trade", "TAB_GOODS", "tab:goods"], ["quest", Vector3(-9.5, 0, -14.5), "quest", "TAB_QUEST", "tab:quest"], ["people", Vector3(-15.0, 0, 0.5), "crew", "TAB_PEOPLE", "tab:people"],
		["yard", Vector3(46, 0, 6.5), "ship", "TAB_YARD", "tab:yard"], ["life", Vector3(-46, 0, 9.5), "food", "TAB_LIFE", "tab:life"], ["explore", Vector3(-78, 0, -44), "find", "TAB_EXPLORE", "tab:explore"],
		["port", _door(6.0), "port", "TAB_PORT", "tab:port"], ["tavern", _door(-34.0), "food", "PW_TAVERN", "room:tavern"], ["sail", Vector3(3.0, 0, 13.2), "map", "PW_SAIL", "sail"]]
	if home_lot.size() == 7:
		var at := Vector3(float(home_lot[0]), 0, -58.0 - float(home_lot[1]) + float(home_lot[2]) * 0.46 + 2.2)
		at.y = ground(at.x, at.z)
		l.append(["home", at, "port", "RM_HOME", "room:home"])
	if not F.today(pid).is_empty(): l.append(["fest", Vector3(0, 0, 4.0), "star", "FS_HEAD", "fest"])
	for q in l:
		var s := {"id": q[0], "at": q[1], "icon": q[2], "name": L.t(q[3]), "go": q[4]}
		if q[0] == "home": s.name = L.t("RM_HOME").get_slice("(", 0)
		spots.append(s)
		_post(s)
		walls.append([s.at.x + 1.1, s.at.z, 0.35])


func _post(s: Dictionary) -> void:   # 나무 팻말: 기둥, 가로대, 매달린 판과 그림
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Folk._lathe(st, Vector3.ZERO, [[0.0, 0.10], [0.08, 0.085], [2.85, 0.065], [2.92, 0.09], [3.02, 0.02]], Color("6b4a30"), 8)
	Folk._slab(st, Vector3(-1.25, 2.62, -0.045), Vector3(0.0, 2.72, 0.045), Color("6b4a30"))
	Folk._slab(st, Vector3(-1.18, 1.62, -0.035), Vector3(-0.22, 2.46, 0.035), Color("a8794c"))
	for x: float in [-1.0, -0.4]: Folk._tube(st, [Vector3(x, 2.44, 0), Vector3(x, 2.64, 0)], 0.015, Color("3a3430"), 5)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Folk.wood()
	mi.position = (s.at as Vector3) + Vector3(1.1, 0, 0)
	node.add_child(mi)
	for sd: float in [1.0, -1.0]:
		var sp := Sprite3D.new()
		sp.texture = UISkin.icon(s.icon)
		sp.pixel_size = 0.66 / maxf(1.0, sp.texture.get_width() if sp.texture else 64.0)
		sp.shaded = false
		sp.position = Vector3(-0.70, 2.04, 0.042 * sd)
		sp.rotation.y = 0.0 if sd > 0 else PI
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mi.add_child(sp)


func _beam() -> MeshInstance3D:   # 다음 할 일이 있는 곳의 금빛 기둥
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.85
	c.bottom_radius = 0.85
	c.height = 9.0
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;\nvoid fragment(){ float u = 1.0 - UV.y; ALBEDO = vec3(1.0, 0.74, 0.30); ALPHA = pow(1.0 - u, 0.6) * 0.0 + pow(UV.y, 1.6) * (0.20 + 0.05 * sin(TIME * 2.2)); }"
	mi.material_override = m
	mi.visible = false
	node.add_child(mi)
	return mi


func _guests() -> void:   # 이 항구에 머무는 항해자는 부두에 서 있다
	var W = GameState.World
	var i := 0
	for v in W.here().slice(0, 2):
		var m := Human.new()
		node.add_child(m)
		m.build(Human.for_nation(str(v.power) if Human.NATION.has(str(v.power)) else "england"))
		m.scale *= 1.12
		m.position = Vector3(-11.0 + i * 3.4, 0, -3.5 + i * 1.6)
		m.rotation.y = 0.5
		m.alive(Callable(), true)
		m.play("idle_fold", 0.0)
		guests.append([m, v])
		i += 1


## 길잡이가 말한 일이 있는 팻말을 찾는다. 다른 항구의 일이면 배로
var chosen := ""            # 「뭐 하지?」에서 고른 곳
var auto := false
var task: Button
var trail: MultiMeshInstance3D
var way: PackedVector2Array = []
var way_t := 0.0
var grid: AStarGrid2D
const CELL := 1.4
func _aim() -> void:
	goal = {}
	way_t = 0.0
	if chosen != "":
		for s in spots: if s.id == chosen: goal = s
		if not goal.is_empty():
			goal["text"] = L.t("PW_I_" + chosen.to_upper())
			pillar.visible = true
			pillar.position = (goal.at as Vector3) + Vector3(0, 4.5, 0)
			return
	var g: Dictionary = GameState.Saga.guide()
	if g.is_empty(): return
	var want := "sail" if str(g.get("port", "")) != "" and str(g.port) != pid else str(g.get("tab", ""))
	if want == "goods": want = "trade"
	if want == "map": want = "sail"
	for s in spots: if s.id == want: goal = s
	if not goal.is_empty(): goal["text"] = str(g.text)
	pillar.visible = not goal.is_empty()
	if pillar.visible: pillar.position = (goal.at as Vector3) + Vector3(0, 4.5, 0)


## 발밑에서 목적지까지 금빛 화살표(오너 2026-12-27 22:42 "로블처럼"). 집과 우물을 돌아가는 길을 찾는다
func _make_trail() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[Vector3(0, 0, -0.34), Vector3(0.36, 0, 0.10), Vector3(0.36, 0, 0.34)], [Vector3(0, 0, -0.34), Vector3(0.36, 0, 0.34), Vector3(0, 0, -0.08)], [Vector3(0, 0, -0.34), Vector3(-0.36, 0, 0.34), Vector3(-0.36, 0, 0.10)], [Vector3(0, 0, -0.34), Vector3(0, 0, -0.08), Vector3(-0.36, 0, 0.34)]]:
		for v in q: st.add_vertex(v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = 40
	mm.visible_instance_count = 0
	trail = MultiMeshInstance3D.new()
	trail.multimesh = mm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-130, -5, -210), Vector3(260, 40, 240))
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\nvarying float k;\nvoid vertex(){ k = INSTANCE_CUSTOM.x; }\nvoid fragment(){ float w = 0.5 + 0.5 * sin(k * 0.9 - TIME * 5.0); ALBEDO = mix(vec3(0.95, 0.60, 0.16), vec3(1.0, 0.92, 0.60), w); ALPHA = (0.45 + 0.5 * w) * INSTANCE_CUSTOM_FADE; }".replace("INSTANCE_CUSTOM_FADE", "fade").replace("varying float k;", "varying float k;\nvarying float fade;").replace("k = INSTANCE_CUSTOM.x;", "k = INSTANCE_CUSTOM.x; fade = INSTANCE_CUSTOM.y;")
	trail.material_override = m
	node.add_child(trail)
	grid = AStarGrid2D.new()
	grid.region = Rect2i(-80, -80, 160, 91)
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for w in walls:
		var r := float(w[2]) + 0.55
		for x in range(floori((w[0] - r) / CELL), ceili((w[0] + r) / CELL) + 1):
			for z in range(floori((w[1] - r) / CELL), ceili((w[1] + r) / CELL) + 1):
				if grid.region.has_point(Vector2i(x, z)) and Vector2(x * CELL - w[0], z * CELL - w[1]).length() < r: grid.set_point_solid(Vector2i(x, z))

func _open_cell(p: Vector3) -> Vector2i:
	var c := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL)).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
	for r in 5:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == r and grid.region.has_point(q) and not grid.is_point_solid(q): return q
	return c

func _plan(d: float) -> void:
	way_t -= d
	if goal.is_empty():
		trail.multimesh.visible_instance_count = 0
		auto = false
		return
	if way_t <= 0.0:
		way_t = 0.5
		way = grid.get_point_path(_open_cell(hero.position), _open_cell(goal.at))
		if not way.is_empty(): way.append(Vector2(goal.at.x, goal.at.z))
	var n := 0
	var left := 1.6   # 첫 화살표까지
	var a := Vector2(hero.position.x, hero.position.z)
	var pts: Array = [a]
	for i in range(2 if way.size() > 3 else 0, way.size()): pts.append(way[i])
	for i in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var ln := p.distance_to(q)
		while left < ln and n < 40:
			var o := p.lerp(q, left / ln)
			var dir := (q - p) / ln
			trail.multimesh.set_instance_transform(n, Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), Vector3(o.x, ground(o.x, o.y) + 0.07, o.y)))
			trail.multimesh.set_instance_custom_data(n, Color(float(n), clampf(1.0 - n / 40.0, 0.0, 1.0), 0, 0))
			n += 1
			left += 1.5
		left -= ln
	trail.multimesh.visible_instance_count = n if pad.visible else 0


func _draw_task() -> void:
	if goal.is_empty(): return
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var nar := UISkin.small()
	var ic: Texture2D = UISkin.icon(goal.icon)
	var h := task.size.y
	var x := 12.0
	if ic:
		var k := 34.0 if nar else 44.0
		task.draw_texture_rect(ic, Rect2(12, (h - k) * 0.5, k, k), false)
		x += k + 8.0
	var fs := 13 if nar else 16
	task.draw_string(f, Vector2(x, 17 if nar else 23), L.t("PW_NOW") + " · " + str(goal.name) + "  %dm" % int(Vector2(hero.position.x - goal.at.x, hero.position.z - goal.at.z).length()), HORIZONTAL_ALIGNMENT_LEFT, task.size.x - x - 6, fs, Color(1.0, 0.84, 0.46))
	var y := 17.0 + fs + 3 if nar else 23.0 + fs + 6
	for ln in _wrap(str(goal.text), fs - 1, task.size.x - x - 12).slice(0, 2):
		task.draw_string(ThemeDB.fallback_font, Vector2(x, y), ln, HORIZONTAL_ALIGNMENT_LEFT, task.size.x - x - 6, fs - 1, Color(1.0, 0.96, 0.86))
		y += fs + 3
	task.draw_string(ThemeDB.fallback_font, Vector2(x, h - (6 if nar else 9)), L.t("PW_AUTO_ON" if auto else "PW_AUTO"), HORIZONTAL_ALIGNMENT_LEFT, task.size.x - x - 6, fs - 2, Color(0.66, 0.92, 0.62) if auto else Color(0.86, 0.76, 0.56))


## 「뭐 하지?」: 이 항구에서 할 수 있는 일을 그림으로. 고르면 화살표가 그리로 간다
var board: Control
func _todo() -> void:
	if is_instance_valid(board):
		board.queue_free()
		return
	Sfx.play("chart", -2.0)
	var nar := UISkin.small()
	board = ColorRect.new()
	board.color = Color(0.03, 0.02, 0.01, 0.72)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: board.queue_free())
	add_child(board)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	board.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if nar else 12)
	p.add_child(v)
	var hd := HBoxContainer.new()
	v.add_child(hd)
	var h := Label.new()
	h.text = L.t("PW_WHAT_HEAD", {"port": GameState.port_name(pid)})
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_font_size_override("font_size", 18 if nar else 26)
	h.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	if L.title_font: h.add_theme_font_override("font", L.title_font)
	hd.add_child(h)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(80, 34) if nar else Vector2(104, 46))
	x.pressed.connect(func(): board.queue_free())
	hd.add_child(x)
	var g := GridContainer.new()
	g.columns = 4
	for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 6 if nar else 12)
	v.add_child(g)
	var l: Array = spots.duplicate()
	for s in l:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(176, 78) if nar else Vector2(238, 132)
		for st in ["normal", "hover", "pressed", "focus"]:
			var fl := StyleBoxFlat.new()
			fl.bg_color = Color(1.0, 0.965, 0.86) if st != "hover" else Color(1.0, 0.92, 0.70)
			fl.border_color = Color(0.86, 0.56, 0.18) if s == goal else Color(0.70, 0.56, 0.34)
			fl.set_border_width_all(3 if s == goal else 1)
			fl.set_corner_radius_all(8)
			b.add_theme_stylebox_override(st, fl)
		b.draw.connect(func():
			var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
			var k := 36.0 if nar else 56.0
			var ic: Texture2D = UISkin.icon(s.icon)
			if ic: b.draw_texture_rect(ic, Rect2(8, 7, k, k), false)
			b.draw_string(f, Vector2(k + 16, 7 + k * 0.62), s.name, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - k - 20, 15 if nar else 21, Color(0.28, 0.15, 0.04))
			var y := k + (20.0 if nar else 30.0)
			for ln in _wrap(L.t("PW_I_" + str(s.id).to_upper()), 11 if nar else 15, b.size.x - 18).slice(0, 2):
				b.draw_string(ThemeDB.fallback_font, Vector2(9, y), ln, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 14, 11 if nar else 15, Color(0.36, 0.25, 0.14))
				y += 14.0 if nar else 20.0)
		b.pressed.connect(func():
			chosen = str(s.id)
			board.queue_free()
			_aim()
			auto = true
			Sfx.play("confirm", -2.0))
		g.add_child(b)
	p.reset_size()
	p.position = (size - p.size) * 0.5


# ---------- 들르기 ----------
func _to(what: String) -> void:
	rest(true)
	visit.emit(what)


## 시설 화면이 덮는 동안 뒤 세상을 재운다. 닫히면 그 자리에서 이어 걷는다
func rest(on: bool) -> void:
	asleep = on
	visible = not on
	pad.let_go()
	get_tree().root.disable_3d = on
	if not on:
		_film()
		_aim()
		hero.visible = true


func _go() -> void:
	if near.is_empty() or asleep: return
	if near.has("man"):
		_talk(near)
		return
	if str(near.get("id", "")) == chosen: chosen = ""   # 다녀오면 다시 의뢰 안내로
	Sfx.play("door" if str(near.go).begins_with("room") else "confirm", -2.0)
	if near.go == "sail": sail.emit()
	elif near.go == "fest": _to("fest")
	else: _to(near.go)


func _talk(n: Dictionary) -> void:
	var m: Node3D = n.man
	m.rotation.y = atan2(hero.position.x - m.position.x, hero.position.z - m.position.z)
	hero.rotation.y = atan2(m.position.x - hero.position.x, m.position.z - hero.position.z)
	hero.play("idle", 0.3)
	m.play("talk", 0.3)
	Sfx.play("ev_note", -8.0)
	if n.has("v"):
		var o: Array = GameState.World.greet(str(n.v.id))
		say = {"who": GameState.World.v_name(n.v), "text": "\n".join(o.map(func(x): return L.t(x[0], x[1])))}
	else:
		n.f.t = 6.0
		n.f.step = 0
		var TG = GameState.Tongues
		var tg: String = TG.of_port(pid)
		var r: Dictionary = TG.talk(pid, folk.rng)
		if r.is_empty():   # 오늘 배울 말은 다 들었다: 이야기만 나눈다
			var tips: Array = TG.tips(pid)
			r = tips[folk.rng.randi() % tips.size()].duplicate()
			r["msgs"] = []
		say = {"who": L.t(r.who), "text": "“" + TG.hear(str(r.text), tg) + "”" + ("" if (r.msgs as Array).is_empty() else "\n" + "  ".join((r.msgs as Array).map(func(x): return L.t(x[0], x[1]))))}
	_bubble()


func _bubble() -> void:
	if is_instance_valid(saying): saying.queue_free()
	var nar := UISkin.small()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.plate(nar))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var a := Label.new()
	a.text = say.who
	a.add_theme_font_size_override("font_size", 16 if nar else 22)
	a.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	v.add_child(a)
	var b := RichTextLabel.new()
	b.bbcode_enabled = true
	b.fit_content = true
	b.scroll_active = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.text = say.text
	b.add_theme_font_size_override("normal_font_size", 16 if nar else 22)
	b.add_theme_font_size_override("italics_font_size", 16 if nar else 22)
	b.add_theme_color_override("default_color", Color(0.98, 0.94, 0.85))
	b.custom_minimum_size.x = size.x * 0.46
	v.add_child(b)
	add_child(p)
	saying = p
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(clampf(2.4 + str(say.text).length() * 0.07, 3.5, 9.0))
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


# ---------- 걷기 ----------
func _process(d: float) -> void:
	if asleep: return
	t += d
	tip_t -= d
	d = minf(d, 0.05)
	if main.cinema and main.cinema.kind != "walk" and not (is_instance_valid(market.scene_node)): _film()   # 이야기가 무대를 쓰고 간 뒤 되찾는다
	pad.visible = not is_instance_valid(market.scene_node)
	hud.visible = pad.visible
	task.visible = pad.visible and not goal.is_empty()
	task.size = Vector2(size.x * 0.40, 74.0 if UISkin.small() else 98.0)
	task.position = Vector2(14, 48 if UISkin.small() else 62)
	task.queue_redraw()
	var lk: Vector2 = pad.take_look() / size.y * 2.6
	yaw -= lk.x
	pitch = clampf(pitch - lk.y, -0.85, 0.55)
	still = 0.0 if lk.length() > 0.0005 else still + d
	var mv: Vector2 = pad.move if pad.visible else Vector2.ZERO
	if is_instance_valid(board): mv = Vector2.ZERO
	_plan(d)
	if mv.length() > 0.12: auto = false
	if auto:
		if near == goal and Vector2(hero.position.x - goal.at.x, hero.position.z - goal.at.z).length() < 1.7:
			auto = false
			hero.rotation.y = lerp_angle(hero.rotation.y, atan2(goal.at.x - hero.position.x, goal.at.z - hero.position.z), 0.6)
		else:
			var to := Vector2(goal.at.x, goal.at.z)
			for i in range(mini(3, way.size() - 1), way.size()):
				if way[i].distance_to(Vector2(hero.position.x, hero.position.z)) > 1.2:
					to = way[i]
					break
			var w2 := to - Vector2(hero.position.x, hero.position.z)
			var want_yaw := atan2(-w2.x, -w2.y)
			if still > 0.6: yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-d * 2.6))
			var loc := w2.normalized().rotated(yaw)
			mv = Vector2(loc.x, -loc.y)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var dir := fwd * mv.y + Vector3(-fwd.z, 0, fwd.x) * mv.x
	var want := clampf(dir.length(), 0.0, 1.0)
	speed = move_toward(speed, (4.3 if want > 0.75 else 1.7 * want / 0.75) if want > 0.08 else 0.0, d * (16.0 if want > 0.08 else 22.0))
	if want > 0.08:
		var a := atan2(dir.x, dir.z)
		hero.rotation.y = lerp_angle(hero.rotation.y, a, 1.0 - exp(-d * 15.0))
		if mode < 2 and still > 0.8 and mv.y > -0.2: yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-d * 1.1 * absf(mv.x)))   # 옆으로 꺾으면 천천히 뒤를 따라온다
	var step := Vector3(sin(hero.rotation.y), 0, cos(hero.rotation.y)) * speed * d
	var p := hero.position + step
	p.x = clampf(p.x, -112.0, 112.0)
	p.z = clampf(p.z, -205.0, 14.6)
	for w in walls: p = _keep(p, w[0], w[1], float(w[2]) + 0.35)
	for f in folk.folk: p = _keep(p, f.m.position.x, f.m.position.z, 0.62)
	for g in guests: p = _keep(p, g[0].position.x, g[0].position.z, 0.62)
	var street: Node3D = folk.get_node_or_null("PortStreetLife")
	if street:
		for animal in street.blockers(): p = _keep(p, animal[0], animal[1], float(animal[2]) + 0.35)
	var from: Vector3 = hero.position
	var y := ground(p.x, p.z)
	if y < hero.position.y + 1.2 and y > -2.6: hero.position = Vector3(p.x, lerpf(hero.position.y, y, 1.0 - exp(-d * 16.0)), p.z)   # 너무 가파르거나 물이면 막힌다
	GaitSync.travel(hero, hero.position - from, d, speed)
	_find()
	hud.queue_redraw()


func _keep(p: Vector3, x: float, z: float, r: float) -> Vector3:
	var v := Vector2(p.x - x, p.z - z)
	var l := v.length()
	if l >= r or l < 0.001: return p
	v = v / l * r
	return Vector3(x + v.x, p.y, z + v.y)


func _find() -> void:
	var was: String = str(near.get("name", ""))
	near = {}
	var best := 3.4
	for s in spots:
		var l := Vector2(hero.position.x - s.at.x, hero.position.z - s.at.z).length()
		if l < best:
			best = l
			near = s
	if near.is_empty():
		best = 2.4
		for g in guests:
			var l: float = hero.position.distance_to(g[0].position)
			if l < best:
				best = l
				near = {"name": GameState.World.v_name(g[1]), "man": g[0], "v": g[1]}
		for f in folk.folk:
			var l: float = hero.position.distance_to(f.m.position)
			if l < best:
				best = l
				near = {"name": L.t("PW_TALK"), "man": f.m, "f": f}
	if str(near.get("name", "")) != was: pad.glow = "go" if not near.is_empty() else ""


func _camera(d: float) -> void:
	var cam: Camera3D = main.cam
	var v: Array = VIEWS[mode]
	hero.visible = mode < 2
	var o := node.global_position + hero.position
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(-back.z, 0, back.x) * -float(v[2])
	var eye := o + Vector3(0, float(v[1]), 0)
	var look := -back * cos(pitch) + Vector3(0, sin(pitch), 0)
	var far := float(v[0])
	for i in 6:   # 집 안으로 파고들지 않게 당긴다
		var q := hero.position - look * far
		var hit := walls.any(func(w): return Vector2(q.x - w[0], q.z - w[1]).length() < float(w[2]) and float(w[2]) > 1.5)
		if not hit: break
		far *= 0.72
	var at := eye + side - look * far
	at.y = maxf(at.y, node.global_position.y + ground(at.x - node.global_position.x, at.z - node.global_position.z) + 0.5)
	if mode == 2: at = eye + Vector3(sin(hero.rotation.y), 0, cos(hero.rotation.y)) * 0.12
	cam.global_position = at if cam.global_position.distance_to(at) > 12.0 or mode == 2 else cam.global_position.lerp(at, 1.0 - exp(-d * 14.0))
	cam.look_at(cam.global_position + look, Vector3.UP)
	cam.fov = lerpf(cam.fov, float(v[3]), 1.0 - exp(-d * 6.0))


# ---------- 화면 ----------
func _txt(f: Font, p: Vector2, s: String, fs: int, c := Color(1, 0.95, 0.84), mid := false) -> void:
	if mid: p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	hud.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.06, 0.04, 0.02, 0.9 * c.a))
	hud.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _draw_hud() -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var nar := UISkin.small()
	var cam: Camera3D = main.cam
	var k := size / get_viewport_rect().size
	_txt(f, Vector2(18, 38 if nar else 48), GameState.port_name(pid), 24 if nar else 34)
	for s in spots:
		var w: Vector3 = node.global_position + (s.at as Vector3) + Vector3(0.4, 3.35, 0)
		var l: float = hero.position.distance_to(s.at)
		if cam.is_position_behind(w): continue
		var a := clampf((62.0 - l) / 22.0, 0.0, 1.0) if s != goal else 1.0
		if a <= 0.0: continue
		var c := cam.unproject_position(w) * k
		_txt(f, c, s.name, int(clampf(26.0 - l * 0.22, 13.0, 22.0) * (0.8 if nar else 1.0)), Color(1.0, 0.86, 0.5, a) if s == goal else Color(1, 0.96, 0.88, a), true)
	if not goal.is_empty():   # 화면 밖이면 가장자리 화살표
		var w: Vector3 = node.global_position + (goal.at as Vector3) + Vector3(0, 2.0, 0)
		var c := cam.unproject_position(w) * k
		var rc := Rect2(Vector2(size.x * 0.10, size.y * 0.16), size * Vector2(0.80, 0.60))
		if cam.is_position_behind(w) or not rc.has_point(c):
			var v := (hero.position - (goal.at as Vector3)).rotated(Vector3.UP, -yaw)
			var dir := Vector2(-v.x, -v.z).normalized()
			var m := rc.get_center() + dir * Vector2(rc.size.x * 0.5, rc.size.y * 0.5)
			var n := Vector2(-dir.y, dir.x)
			# 황동 나침반 안에서 바늘만 목적지 쪽으로 돈다.
			var r := 19.0 if nar else 25.0
			m = m.clamp(Vector2(r + 6, r + 48), size - Vector2(r + 6, r + 6))
			hud.draw_circle(m + Vector2(0, 2), r + 2, Color(0.04, 0.02, 0.01, 0.65))
			hud.draw_circle(m, r, Color("ba894a"))
			hud.draw_circle(m, r - 2, Color("142d48"))
			hud.draw_arc(m, r - 3, 0, TAU, 36, Color("f1ce87"), 1.0, true)
			var tip := m + dir * r * 0.79
			var tail := m - dir * r * 0.52
			hud.draw_colored_polygon(PackedVector2Array([tip, tail + n * r * 0.48, m]), Color("fff1bf"))
			hud.draw_colored_polygon(PackedVector2Array([tip, m, tail - n * r * 0.48]), Color("dca451"))
	if not near.is_empty():
		var s: String = near.name if near.has("man") else L.t("PW_ENTER", {"n": near.name})
		_txt(f, Vector2(size.x * 0.5, size.y * (0.70 if not is_instance_valid(saying) else 0.52)), ("[E] " if pad.dev == "mouse" else "") + s, 20 if nar else 28, Color(1.0, 0.90, 0.6), true)
		if near.has("id"): _txt(ThemeDB.fallback_font, Vector2(size.x * 0.5, size.y * 0.70 + (24.0 if nar else 34.0)), L.t("PW_I_" + str(near.id).to_upper()), 14 if nar else 19, Color(1.0, 0.97, 0.88), true)   # 여기서 무엇을 하는지 한 줄
	elif tip_t > 0.0: _txt(f, Vector2(size.x * 0.5, size.y * 0.80), L.t("PW_TIP"), 15 if nar else 20, Color(1, 0.96, 0.86, clampf(tip_t, 0.0, 1.0)), true)


func _wrap(s: String, fs: int, w: float) -> Array:
	var out: Array = []
	var cur := ""
	for a in s.split(" "):
		var nx: String = a if cur == "" else cur + " " + a
		if cur != "" and ThemeDB.fallback_font.get_string_size(nx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out.append(cur)
			cur = a
		else: cur = nx
	out.append(cur)
	return out


func _gui_input(e: InputEvent) -> void:   # PC: 끌어서 둘러보기, 두 번 누르지 않아도 가까운 곳을 누르면 들어간다
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) and pad.dev == "mouse": pad.look += e.relative
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.double_click: _go()
	accept_event()


func _exit_tree() -> void:
	get_tree().root.disable_3d = false
	if is_instance_valid(node): node.queue_free()
	if is_instance_valid(folk): folk.stroll(false)
	if is_instance_valid(main) and main.cinema and main.cinema.kind == "walk": main.cine("")
