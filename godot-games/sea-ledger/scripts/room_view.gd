extends Control
## 들어가는 방: 내 집·주점(오너 2026-12-27 16:58 "구현에 필요한 것만"). 바닥을 누르면 선장이 걸어가고, 둥근 단추를 누르면 그 자리로 가서 일을 연다.
## 새 규칙·돈·보상 없음: 편지·화첩·놀이판·동료·말 배우기는 이미 있는 화면을 연다. 벽·지붕·살림은 고장마다 바뀐다.
signal closed
signal act(what: String)
const Human = preload("res://scripts/human.gd")
const Folk = preload("res://scripts/port_folk.gd")
const Arch = preload("res://scripts/port_arch.gd")
const HALF := Vector2(4.3, 3.1)   # 방의 반너비·반깊이(m)
var kind := "home"
var pid := ""
var arch := "iberia"
var region := "atlantic_europe"
var nar := false
var vp: SubViewport
var cam: Camera3D
var man
var goal := Vector3(0.4, 0, 1.9)
var speed := 0.0
var after := ""
var spots: Array = []      # {k, p: 설 자리, at: 단추 뜰 자리, face, b: Button}
var solid: Array = []      # Rect2: 가구 자리
var fires: Array = []
var folk: Array = []
var t := 0.0
var lv := 1
var sway := 0.0
static var _mats := {}


func open(k: String, port: String) -> void:
	kind = k
	pid = port
	lv = GameState.harbor_level(port)
	var c := str(GameState.port(port).get("country", ""))
	region = str(JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json")).get(port, "atlantic_europe"))
	arch = Arch.style_of(port, c, region)
	nar = get_viewport_rect().size.y < 480.0 or UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().disable_3d = true
	_stage()
	_shell()
	if kind == "home": _home()
	else: _tavern()
	_captain()
	_frame()


func _exit_tree() -> void:
	if get_viewport(): get_viewport().disable_3d = false


## ---------- 재료 ----------
static func mat(tex: String, col: String, scale_ := 0.5, rough := 0.85) -> StandardMaterial3D:
	var key := tex + col + str(scale_)
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	if tex != "":
		m.albedo_texture = load("res://assets/env/one_%s.webp" % tex)
		m.normal_enabled = true
		m.normal_texture = load("res://assets/env/one_%s_n.webp" % tex)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale_
	m.albedo_color = Color(col)
	m.roughness = rough
	_mats[key] = m
	return m


func box(m: Material, lo: Vector3, hi: Vector3, blocks := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = (hi - lo).abs()
	n.mesh = b
	n.position = (lo + hi) * 0.5
	n.material_override = m
	vp.add_child(n)
	if blocks: solid.append(Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z))
	return n


func rod(m: Material, at: Vector3, r0: float, r1: float, h: float, n_ := 16) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = n_
	c.rings = 1
	n.mesh = c
	n.position = at + Vector3(0, h * 0.5, 0)
	n.material_override = m
	vp.add_child(n)
	return n


func thing(k: String, at: Vector3, yaw: float, s := 0.6, r := 0.45) -> void:   # 부두 살림과 같은 물건
	var n := MeshInstance3D.new()
	n.mesh = Folk._thing(k, arch)
	n.material_override = Folk._stuff_mat(k)
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	vp.add_child(n)
	solid.append(Rect2(at.x - r, at.z - r, r * 2, r * 2))


func flame(at: Vector3, big: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.62, 0.28)
	l.light_energy = 1.0 * big
	l.omni_range = 3.2 + 2.6 * big
	l.shadow_enabled = big > 1.5 and not nar
	vp.add_child(l)
	var q := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(0.10, 0.18) * (1.0 if big < 1.0 else 3.4)
	q.mesh = m
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	s.albedo_color = Color(1.0, 0.62, 0.22)
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.75, 1))
	g.set_color(1, Color(1, 0.3, 0.05, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.56)
	gt.fill_to = Vector2(0.5, 0.08)
	gt.width = 32
	gt.height = 64
	s.albedo_texture = gt
	q.material_override = s
	q.position = at
	vp.add_child(q)
	fires.append([l, l.light_energy, randf() * 9.0, q])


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
	e.background_color = Color(0.020, 0.016, 0.013)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.70, 0.72)
	e.ambient_light_energy = 0.34 if kind == "home" else 0.26
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.1
	env.environment = e
	vp.add_child(env)
	var l := DirectionalLight3D.new()   # 창으로 드는 빛
	l.rotation_degrees = Vector3(-38, 58, 0)
	l.light_color = Color(1.0, 0.90, 0.74) if kind == "home" else Color(0.62, 0.70, 0.95)
	l.light_energy = 0.75 if kind == "home" else 0.30
	l.shadow_enabled = true
	l.shadow_opacity = 0.55
	l.shadow_blur = 2.5
	l.directional_shadow_max_distance = 16.0
	vp.add_child(l)
	cam = Camera3D.new()
	cam.fov = 40
	vp.add_child(cam)
	_aim(1.0)


func _aim(k: float) -> void:
	var x: float = man.position.x if man else 0.0
	sway = lerpf(sway, clampf(x * 0.30, -1.1, 1.1), k)
	cam.position = Vector3(sway * 1.25, 4.0, 7.4)
	cam.look_at(Vector3(sway * 0.8, 0.95, -0.9))


## 벽·바닥·들보: 고장마다 다르다
func _shell() -> void:
	var asia := arch in ["korea", "japan", "china", "lingnan", "minnan", "annam"]
	var warm := arch in ["ottoman", "levant", "maghreb", "gulf", "yemen", "swahili", "haveli", "kerala"]
	var floor_m: Material = mat("wood", "9a6e44" if not asia else "b58a52", 0.42) if not warm else mat("stone", "b89a78", 0.4)
	var wall: Material = mat("plaster", "d8c8a8" if kind == "home" else "b09a78", 0.5) if arch not in ["hut", "taino", "malay", "nordic"] else mat("wood", "7a5838", 0.5)
	var beam: Material = mat("wood", "4a2f1e", 0.8)
	var X := HALF.x + 0.25
	var Z := HALF.y + 0.25
	box(floor_m, Vector3(-X, -0.2, -Z), Vector3(X, 0, Z + 0.6))
	box(wall, Vector3(-X, 0, -Z - 0.2), Vector3(X, 3.1, -Z))
	box(wall, Vector3(-X - 0.2, 0, -Z), Vector3(-X, 3.1, Z))
	box(wall, Vector3(X, 0, -Z), Vector3(X + 0.2, 3.1, Z))
	box(mat("wood", "5e3f28", 0.7), Vector3(-X, 0, -Z), Vector3(X, 0.75 if not asia else 0.3, -Z + 0.04))   # 허리판
	for i in 6:
		var x := lerpf(-X + 0.1, X - 0.1, i / 5.0)
		box(beam, Vector3(x - 0.09, 0, -Z - 0.02), Vector3(x + 0.09, 3.1, -Z + 0.10))
	for z in [-2.6, -0.8]: box(beam, Vector3(-X, 2.95, z), Vector3(X, 3.15, z + 0.18))
	for s in [-1.0, 1.0]: box(beam, Vector3(s * X - 0.06, 2.95, -Z), Vector3(s * X + 0.06, 3.15, Z))
	# 창: 하늘빛과 창살
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color(0.78, 0.86, 0.92) if kind == "home" else Color(0.16, 0.22, 0.36)
	for wx in ([-0.9, 1.5] if kind == "home" else [2.9]):
		box(sky, Vector3(wx - 0.5, 1.15, -Z + 0.02), Vector3(wx + 0.5, 2.35, -Z + 0.05))
		box(beam, Vector3(wx - 0.6, 1.05, -Z + 0.03), Vector3(wx + 0.6, 1.16, -Z + 0.16))
		box(beam, Vector3(wx - 0.6, 2.33, -Z + 0.03), Vector3(wx + 0.6, 2.44, -Z + 0.12))
		for q in (5 if asia or warm else 3): box(beam, Vector3(wx - 0.5 + q * (0.25 if asia or warm else 0.5) - 0.025, 1.15, -Z + 0.04), Vector3(wx - 0.5 + q * (0.25 if asia or warm else 0.5) + 0.025, 2.35, -Z + 0.09))
		box(beam, Vector3(wx - 0.5, 1.72, -Z + 0.04), Vector3(wx + 0.5, 1.77, -Z + 0.09))


func _hearth(x: float) -> void:   # 벽난로와 솥
	var st: Material = mat("stone", "8f867a", 0.7)
	var z := -HALF.y - 0.2
	box(st, Vector3(x - 0.95, 0, z), Vector3(x - 0.62, 1.45, z + 0.62))
	box(st, Vector3(x + 0.62, 0, z), Vector3(x + 0.95, 1.45, z + 0.62))
	box(st, Vector3(x - 1.05, 1.4, z), Vector3(x + 1.05, 1.62, z + 0.72))
	box(st, Vector3(x - 0.75, 1.6, z), Vector3(x + 0.75, 3.1, z + 0.45))
	box(st, Vector3(x - 1.0, 0, z), Vector3(x + 1.0, 0.10, z + 0.95))
	box(mat("", "120d0a"), Vector3(x - 0.62, 0.1, z), Vector3(x + 0.62, 1.4, z + 0.06))
	solid.append(Rect2(x - 1.05, z, 2.1, 1.0))
	for i in 3:
		var g := rod(mat("wood", "3a2417", 1.2), Vector3(x - 0.32 + i * 0.3, 0.14, z + 0.32), 0.06, 0.06, 0.6, 9)
		g.rotation = Vector3(PI / 2, 0.35 * (i - 1), 0)
	flame(Vector3(x, 0.42, z + 0.40), 1.7)
	var pot: Material = mat("", "24221f", 1.0, 0.5)
	rod(pot, Vector3(x, 0.72, z + 0.36), 0.17, 0.21, 0.24)
	rod(pot, Vector3(x, 0.95, z + 0.36), 0.012, 0.012, 0.5, 5)


func _table(at: Vector3, r: float, games := false) -> void:
	var w: Material = mat("wood", "8a5c38", 0.9)
	rod(w, at, 0.24, 0.10, 0.10)
	rod(w, at, 0.075, 0.075, 0.74)
	rod(w, at + Vector3(0, 0.74, 0), r, r, 0.055, 28)
	solid.append(Rect2(at.x - r, at.z - r, r * 2, r * 2))
	rod(mat("", "efe6cf"), at + Vector3(0.05, 0.795, -r * 0.35), 0.022, 0.022, 0.13, 8)
	flame(at + Vector3(0.05, 0.99, -r * 0.35), 0.55)
	if games:
		for i in 7:
			var c := box(mat("", ["e9dfc4", "9a3226", "e9dfc4", "2f4f6a"][i % 4]), Vector3(-0.045, 0, -0.065), Vector3(0.045, 0.006, 0.065))
			c.position = at + Vector3(-0.36 + (i % 4) * 0.17, 0.80 + 0.002 * i, 0.08 + (i / 4) * 0.19)
			c.rotation.y = (i * 1.7 - 5.0) * 0.12
	else:
		for i in 3: _mug(at + Vector3(cos(i * 2.2) * r * 0.55, 0.795, sin(i * 2.2) * r * 0.55))


func _mug(at: Vector3) -> void:
	rod(mat("wood", "a87a48", 2.0), at, 0.045, 0.04, 0.11, 12)
	rod(mat("", "f2e6c8"), at + Vector3(0, 0.105, 0), 0.036, 0.036, 0.012, 12)


func _stool(at: Vector3) -> void:
	rod(mat("wood", "7a5232", 1.2), at + Vector3(0, 0.42, 0), 0.17, 0.17, 0.05, 16)
	for i in 3: rod(mat("wood", "5e3f28", 1.2), at + Vector3(cos(i * TAU / 3) * 0.11, 0, sin(i * TAU / 3) * 0.11), 0.022, 0.022, 0.43, 7)


func _home() -> void:
	var w: Material = mat("wood", "7a4e2e", 0.8)
	var d: Material = mat("wood", "543621", 0.9)
	# 침대
	box(w, Vector3(2.5, 0.12, -3.1), Vector3(4.3, 0.42, -1.0), true)
	box(d, Vector3(2.45, 0, -3.2), Vector3(4.35, 1.25, -3.08))
	box(d, Vector3(2.45, 0, -1.04), Vector3(4.35, 0.62, -0.94))
	box(mat("cloth", "e6dcc4", 1.0), Vector3(2.56, 0.42, -3.06), Vector3(4.24, 0.60, -1.06))
	box(mat("cloth", "8f3226", 1.2), Vector3(2.52, 0.50, -2.35), Vector3(4.28, 0.66, -1.02))
	box(mat("cloth", "f0e8d4", 1.2), Vector3(2.75, 0.60, -3.0), Vector3(4.05, 0.74, -2.55))
	# 벽난로
	_hearth(-2.9)
	# 책상: 편지·잉크·촛불
	box(w, Vector3(-0.15, 0.74, -3.1), Vector3(1.6, 0.80, -2.4), true)
	for x in [-0.08, 1.45]:
		for z in [-3.05, -2.5]: box(d, Vector3(x, 0, z), Vector3(x + 0.07, 0.75, z + 0.07))
	for i in 5:
		var p := box(mat("", ["efe4c6", "e4d3a8", "f2ead2"][i % 3]), Vector3(-0.13, 0, -0.09), Vector3(0.13, 0.004, 0.09))
		p.position = Vector3(0.25 + i * 0.16, 0.805 + i * 0.003, -2.72 + (i % 2) * 0.10)
		p.rotation.y = (i - 2) * 0.35
	rod(mat("", "1b1d28", 1.0, 0.3), Vector3(1.32, 0.80, -2.62), 0.045, 0.035, 0.08, 12)
	rod(mat("", "b98a3a", 1.0, 0.35), Vector3(-0.02, 0.80, -2.9), 0.06, 0.03, 0.05, 12)
	rod(mat("", "efe6cf"), Vector3(-0.02, 0.85, -2.9), 0.022, 0.022, 0.16, 8)
	flame(Vector3(-0.02, 1.08, -2.9), 0.6)
	_stool(Vector3(0.7, 0, -2.05))
	# 책장
	box(d, Vector3(-4.4, 0, -1.55), Vector3(-4.05, 2.15, 0.25), true)
	var cols := ["7a2a20", "2f4a5e", "8a6a2c", "3f5a38", "5a3a5a", "a4804a"]
	for s in 4:
		box(w, Vector3(-4.12, 0.22 + s * 0.48, -1.5), Vector3(-3.98, 0.26 + s * 0.48, 0.2))
		var z := -1.42
		var i := 0
		while z < 0.05 and (s < 2 or lv >= s):
			var th := 0.05 + 0.03 * ((i * 7 + s * 3) % 4)
			var h := 0.26 + 0.03 * ((i * 5 + s) % 4)
			box(mat("cloth", cols[(i + s * 2) % 6], 2.0), Vector3(-4.1, 0.26 + s * 0.48, z), Vector3(-3.92, 0.26 + s * 0.48 + h, z + th))
			z += th + 0.012
			i += 1
	# 옷장과 거울
	box(w, Vector3(4.0, 0, -0.45), Vector3(4.5, 2.1, 0.85), true)
	box(d, Vector3(3.97, 0.1, 0.19), Vector3(4.0, 2.0, 0.21))
	var gl := mat("", "b9c8cc", 1.0, 0.05)
	gl.metallic = 0.8
	box(gl, Vector3(3.96, 0.75, 0.30), Vector3(3.99, 1.75, 0.72))
	# 궤짝·깔개·바다 지도
	box(mat("cloth", "7a3a30", 0.9), Vector3(-1.7, 0.0, -0.9), Vector3(1.7, 0.012, 1.3))
	box(mat("cloth", "c9a25a", 0.9), Vector3(-1.52, 0.0, -0.74), Vector3(1.52, 0.016, 1.14))
	box(mat("cloth", "6a2c26", 0.9), Vector3(-1.42, 0.0, -0.64), Vector3(1.42, 0.020, 1.04))
	thing("cask", Vector3(3.6, 0, 2.3), 0.4, 0.6)
	thing("jar", Vector3(-3.7, 0, 2.2), 0.2, 0.55)
	box(mat("cloth", "d8bf8a", 0.7), Vector3(2.3, 1.25, -3.33), Vector3(3.5, 2.05, -3.31))   # 벽에 붙인 해도
	var rose := Sprite3D.new()
	rose.texture = load("res://assets/ui/chart/chart_compass.png")
	rose.pixel_size = 0.62 / rose.texture.get_height()
	rose.position = Vector3(2.9, 1.65, -3.295)
	rose.modulate = Color(0.55, 0.38, 0.22)
	rose.shaded = true
	vp.add_child(rose)
	# 난롯가 강아지
	if ResourceLoader.exists("res://assets/beasts/dog.glb"):
		var b = load("res://scripts/beast.gd").new()
		vp.add_child(b)
		b.build("dog", 4 if nar else 10)
		b.position = Vector3(-1.75, 0.02, -1.55)
		b.rotation.y = 0.9
		b.play("lie" if b.clips.has("lie") else "idle")
	spots = [
		{"k": "letters", "p": Vector3(0.7, 0, -1.55), "at": Vector3(0.7, 1.35, -2.7), "face": PI, "i": "quest"},
		{"k": "album", "p": Vector3(-3.35, 0, -0.65), "at": Vector3(-4.0, 1.9, -0.6), "face": -PI / 2, "i": "book"},
		{"k": "look", "p": Vector3(3.35, 0, 0.4), "at": Vector3(3.95, 1.9, 0.4), "face": PI / 2, "i": "crew"},
		{"k": "save", "p": Vector3(2.15, 0, -1.7), "at": Vector3(3.3, 1.35, -2.1), "face": PI / 2, "i": "day"}]


func _tavern() -> void:
	var w: Material = mat("wood", "7a4e2e", 0.8)
	var d: Material = mat("wood", "4a2f1e", 0.9)
	# 술청: 긴 상 + 뒤에 누인 통
	box(w, Vector3(-0.6, 0, -2.15), Vector3(2.9, 1.02, -1.75), true)
	box(mat("wood", "9a6a40", 0.8), Vector3(-0.72, 1.02, -2.25), Vector3(3.02, 1.09, -1.62))
	solid.append(Rect2(-0.8, -3.2, 3.8, 1.4))
	for i in 5: _mug(Vector3(-0.3 + i * 0.26 + (0.4 if i > 2 else 0.0), 1.09, -1.95 + (i % 2) * 0.12))
	for i in 3:
		for y in 2:
			var c := rod(mat("wood", "8a5c38", 1.0), Vector3(-0.2 + i * 0.98, 0.55 + y * 0.86 - 0.4, -3.05), 0.40, 0.40, 0.78, 20)
			c.rotation.x = PI / 2
			for z in [-3.3, -2.8]:
				var h := rod(mat("", "2c2a28", 1.0, 0.5), Vector3(-0.2 + i * 0.98, 0.53 + y * 0.86, z - 0.02), 0.412, 0.412, 0.04, 20)
				h.rotation.x = PI / 2
				h.position = Vector3(-0.2 + i * 0.98, 0.55 + y * 0.86, z)
			var tap := rod(mat("", "b98a3a", 1.0, 0.35), Vector3(-0.2 + i * 0.98, 0.40 + y * 0.86, -2.62), 0.03, 0.03, 0.12, 8)
			tap.rotation.x = PI / 2
	_hearth(-2.9)
	# 놀이 탁자(앞)와 술 탁자
	_table(Vector3(-1.55, 0, 0.55), 0.68, true)
	for a in [0.4, 2.5, 4.6]: _stool(Vector3(-1.55 + cos(a) * 1.02, 0, 0.55 + sin(a) * 1.02))
	_table(Vector3(2.75, 0, 0.75), 0.56)
	for a in [1.2, 3.6]: _stool(Vector3(2.75 + cos(a) * 0.9, 0, 0.75 + sin(a) * 0.9))
	if lv >= 3:
		_table(Vector3(0.55, 0, -0.45), 0.46)
		_stool(Vector3(0.0, 0, -0.95))
	thing("cask", Vector3(3.7, 0, 2.4), 2.2, 0.6)
	thing("sack", Vector3(-3.8, 0, 2.3), 0.4, 0.6)
	# 소식 널
	box(d, Vector3(-4.42, 0.95, -0.9), Vector3(-4.34, 2.1, 0.7))
	for i in 6: box(mat("", ["efe4c6", "e4d3a8", "f2ead2"][i % 3]), Vector3(-4.34, 1.1 + (i / 3) * 0.48, -0.78 + (i % 3) * 0.5), Vector3(-4.325, 1.45 + (i / 3) * 0.48, -0.44 + (i % 3) * 0.5))
	for x in [-1.0, 2.2]:   # 매단 등
		rod(d, Vector3(x, 2.35, -0.7), 0.01, 0.01, 0.6, 5)
		rod(mat("", "b98a3a", 1.0, 0.4), Vector3(x, 2.22, -0.7), 0.16, 0.05, 0.12, 10)
		flame(Vector3(x, 2.16, -0.7), 0.95)
	# 사람들: 주인장·놀이꾼·떠돌이 선원
	var who := Folk.new()
	who.pid = pid
	who.low = nar
	var co := str(GameState.port(pid).get("country", ""))
	who.kin = co if Human.NATION.has(co) else str(Folk.KIN.get(co, Folk.ZONE.get(region, "portugal")))
	who.rng.seed = hash(pid + "tavern")
	for q in [["sell", Vector3(1.1, 0, -2.55), 0.0, "talk"], ["talk", Vector3(-2.35, 0, -0.35), 0.75, "talk"], ["talk", Vector3(3.45, 0, 0.0), -0.75, "drink"], ["guard", Vector3(-3.55, 0, 1.0), 1.2, "idle_fold"]].slice(0, 3 if nar else 4):
		var m = Human.new()
		vp.add_child(m)
		m.build(who.look(folk.size(), q[0]) if q[0] != "guard" else who.look(folk.size(), "rope"))
		m.position = q[1]
		m.rotation.y = q[2]
		m.play(q[3], 0.0)
		m.alive(Callable(), true)
		folk.append([m, q[3], randf() * 4.0])
		if q[0] != "sell": solid.append(Rect2(q[1].x - 0.3, q[1].z - 0.3, 0.6, 0.6))
	who.free()
	spots = [
		{"k": "cards", "p": Vector3(-0.35, 0, 1.0), "at": Vector3(-1.55, 1.35, 0.5), "face": -1.9, "i": "gem"},
		{"k": "keeper", "p": Vector3(1.1, 0, -1.25), "at": Vector3(1.1, 2.1, -2.5), "face": PI, "i": "talk"},
		{"k": "crew", "p": Vector3(1.8, 0, 1.62), "at": Vector3(3.35, 2.05, 0.1), "face": 2.2, "i": "crew"},
		{"k": "board", "p": Vector3(-3.6, 0, -0.5), "at": Vector3(-4.2, 2.3, -0.2), "face": -PI / 2, "i": "quest"}]


func _captain() -> void:
	man = Human.new()
	vp.add_child(man)
	var CL = load("res://scripts/captain_look.gd")
	var l: Dictionary = CL.clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = Human.for_nation(GameState.nation_id)
	l.arms = ""
	man.build(l)
	man.position = Vector3(0.4, 0, 2.6)
	man.rotation.y = PI
	man.alive(Callable(), true)
	man.play("idle", 0.0)


## ---------- 단추 ----------
func _frame() -> void:
	var ttl := PanelContainer.new()
	ttl.add_theme_stylebox_override("panel", UISkin.plate(true))
	ttl.position = Vector2(14, 12)
	add_child(ttl)
	var lb := Label.new()
	lb.text = L.t("RM_" + kind.to_upper(), {"port": GameState.port_name(pid)})
	lb.add_theme_font_size_override("font_size", 22 if nar else 26)
	lb.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	if L.title_font: lb.add_theme_font_override("font", L.title_font)
	ttl.add_child(lb)
	var out := UISkin.button(L.t("RM_OUT"), "paper", Vector2(120, 54))
	out.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	out.position = Vector2(-134, 12)
	out.anchor_left = 1.0
	out.anchor_right = 1.0
	out.offset_left = -134
	out.offset_right = -14
	out.offset_top = 12
	out.offset_bottom = 66
	out.pressed.connect(func(): closed.emit())
	add_child(out)
	for s in spots:
		var b := UISkin.button(L.t("RM_" + str(s.k).to_upper()), "gold", Vector2(132, 54))
		b.icon = UISkin.icon(s.i)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 28)
		b.pressed.connect(_to_spot.bind(s))
		add_child(b)
		s.b = b


func _to_spot(s: Dictionary) -> void:
	_walk_to(s.p, str(s.k))


func _arrive() -> void:
	var k := after
	after = ""
	if k == "": return
	for s in spots:
		if s.k == k: man.rotation.y = s.face
	if k == "save":
		GameState.save_game()
		_say(L.t("RM_SAVED"))
		return
	act.emit(k)


func pick(keys: Array, f: Callable) -> void:   # 여러 놀이 가운데 하나 고르기
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: shade.queue_free())
	add_child(shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	shade.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var h := Label.new()
	h.text = L.t("RM_WHICH")
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	v.add_child(h)
	for i in keys.size():
		var b := UISkin.button(L.t(keys[i]), "gold", Vector2(280, 56))
		b.pressed.connect(func():
			shade.queue_free()
			f.call(i))
		v.add_child(b)
	p.reset_size()
	p.position = (size - p.size) * 0.5


func _say(s: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.plate(true))
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", 20)
	p.add_child(l)
	add_child(p)
	p.reset_size()
	p.position = Vector2((size.x - p.size.x) * 0.5, size.y - p.size.y - 24)
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	var k := Vector2(vp.size) / size
	var o := cam.project_ray_origin(e.position * k)
	var n := cam.project_ray_normal(e.position * k)
	if n.y > -0.05: return
	var p := o + n * (-o.y / n.y)
	_walk_to(_clear(Vector3(clampf(p.x, -HALF.x + 0.3, HALF.x - 0.3), 0, clampf(p.z, -HALF.y + 0.3, HALF.y - 0.2))), "")


func _clear(p: Vector3) -> Vector3:   # 가구에 겹치면 가장 가까운 바깥으로
	for i in 3:
		for r: Rect2 in solid:
			var g := r.grow(0.26)
			if not g.has_point(Vector2(p.x, p.z)): continue
			var d := [p.x - g.position.x, g.end.x - p.x, p.z - g.position.y, g.end.y - p.z]
			match d.find(d.min()):
				0: p.x = g.position.x - 0.01
				1: p.x = g.end.x + 0.01
				2: p.z = g.position.y - 0.01
				3: p.z = g.end.y + 0.01
	return p


const ROUTE_CELL := 0.14
const ROUTE_ORIGIN := Vector2(-4.0, -2.8)
const ROUTE_REGION := Rect2i(0, 0, 58, 41)
var waypoints: Array[Vector3] = []

func _walk_point_clear(p: Vector3, margin := 0.26) -> bool:
	if absf(p.x) > HALF.x - 0.3 or p.z < -HALF.y + 0.3 or p.z > HALF.y - 0.2:
		return false
	for r: Rect2 in solid:
		if r.grow(margin).has_point(Vector2(p.x, p.z)): return false
	return true

func _walk_segment_clear(a: Vector3, b: Vector3, margin := 0.28) -> bool:
	if not _walk_point_clear(a) or not _walk_point_clear(b): return false
	var p := Vector2(a.x, a.z)
	var d := Vector2(b.x, b.z) - p
	for r: Rect2 in solid:
		var g := r.grow(margin)
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			if absf(d[axis]) < 0.000001:
				if p[axis] < g.position[axis] or p[axis] > g.end[axis]:
					enter = 2.0
					break
			else:
				var t0 := (g.position[axis] - p[axis]) / d[axis]
				var t1 := (g.end[axis] - p[axis]) / d[axis]
				enter = maxf(enter, minf(t0, t1))
				leave = minf(leave, maxf(t0, t1))
		if enter <= leave: return false
	return true

func _walk_grid_point(id: Vector2i) -> Vector3:
	var p := ROUTE_ORIGIN + Vector2(id) * ROUTE_CELL
	return Vector3(p.x, 0, p.y)

func _walk_grid_nearest(grid: AStarGrid2D, p: Vector3) -> Vector2i:
	var best := Vector2i(-1, -1)
	var distance := 1e9
	var local := (Vector2(p.x, p.z) - ROUTE_ORIGIN) / ROUTE_CELL
	var center := Vector2i(roundi(local.x), roundi(local.y))
	for y in range(center.y - 5, center.y + 6):
		for x in range(center.x - 5, center.x + 6):
			var id := Vector2i(x, y)
			if not ROUTE_REGION.has_point(id) or grid.is_point_solid(id): continue
			var q := _walk_grid_point(id)
			var d := p.distance_squared_to(q)
			if d < distance and _walk_segment_clear(p, q):
				distance = d
				best = id
	return best

func _walk_route(from: Vector3, target: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if not _walk_point_clear(from) or not _walk_point_clear(target): return result
	if _walk_segment_clear(from, target):
		result.append(target)
		return result
	var grid := AStarGrid2D.new()
	grid.region = ROUTE_REGION
	grid.cell_size = Vector2.ONE * ROUTE_CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in ROUTE_REGION.size.y:
		for x in ROUTE_REGION.size.x:
			var id := Vector2i(x, y)
			if not _walk_point_clear(_walk_grid_point(id), 0.30): grid.set_point_solid(id, true)
	var start := _walk_grid_nearest(grid, from)
	var end := _walk_grid_nearest(grid, target)
	if start.x < 0 or end.x < 0: return result
	var ids := grid.get_id_path(start, end)
	if ids.is_empty(): return result
	var raw: Array[Vector3] = [from]
	for id: Vector2i in ids: raw.append(_walk_grid_point(id))
	raw.append(target)
	# Simplify only through geometrically clear segments; never jump.
	var i := 0
	while i < raw.size() - 1:
		var j := raw.size() - 1
		while j > i and not _walk_segment_clear(raw[i], raw[j]): j -= 1
		if j == i: return []
		result.append(raw[j])
		i = j
	return result

func _walk_to(target: Vector3, action: String) -> void:
	waypoints = _walk_route(man.position, target)
	after = action if not waypoints.is_empty() else ""
	goal = waypoints.pop_front() if not waypoints.is_empty() else man.position

func _process(d: float) -> void:
	if man == null: return
	t += d
	for f in fires:
		var k := 0.86 + 0.10 * sin(t * 9.0 + f[2]) + 0.06 * sin(t * 23.0 + f[2] * 3.0)
		f[0].light_energy = f[1] * k
		f[3].scale = Vector3(1.0, 0.9 + 0.2 * k, 1.0)
	for f in folk:
		f[2] -= d
		if f[2] <= 0.0:
			f[0].play([f[1], "idle", "idle_b", f[1]][randi() % 4], 0.7)
			f[2] = randf_range(4.0, 9.0)
	var to: Vector3 = goal - man.position
	to.y = 0
	var dist := to.length()
	if dist > 0.001:
		var yaw := atan2(to.x, to.z)
		man.rotation.y = lerp_angle(man.rotation.y, yaw, 1.0 - exp(-d * 9.0))
		speed = move_toward(speed, minf(1.5, 0.45 + dist * 1.4), d * 4.0)
		var next: Vector3 = man.position + to.normalized() * minf(speed * d, dist)
		if _walk_segment_clear(man.position, next, 0.26):
			man.position = next
			man.move(speed)
		else:
			# Unexpected blockage is not a successful arrival.
			waypoints.clear()
			after = ""
			goal = man.position
			speed = 0.0
			man.play("idle", 0.3)
			man.anim.speed_scale = 1.0
	elif not waypoints.is_empty():
		goal = waypoints.pop_front()
	elif speed > 0.0 or after != "":
		speed = 0.0
		man.play("idle", 0.3)
		man.anim.speed_scale = 1.0
		_arrive()
	_aim(1.0 - exp(-d * 2.5))
	var k2 := size / Vector2(vp.size)
	for s in spots:
		var p := cam.unproject_position(s.at) * k2
		var b: Button = s.b
		b.position = Vector2(clampf(p.x - b.size.x * 0.5, 8, size.x - b.size.x - 8), clampf(p.y - b.size.y * 0.5, 76, size.y - b.size.y - 10))
