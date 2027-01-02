extends Control
## 들어가는 방: 내 집·주점(오너 2026-12-27 16:58 "구현에 필요한 것만"). 바닥을 누르면 선장이 걸어가고, 둥근 단추를 누르면 그 자리로 가서 일을 연다.
## 새 규칙·돈·보상 없음: 편지·화첩·놀이판·동료·말 배우기는 이미 있는 화면을 연다. 벽·지붕·살림은 고장마다 바뀐다.
signal closed
signal act(what: String)
const Human = preload("res://scripts/human.gd")
const GaitSync = preload("res://scripts/locomotion_sync.gd")
const Folk = preload("res://scripts/port_folk.gd")
const Arch = preload("res://scripts/port_arch.gd")
const Homes = preload("res://scripts/homes.gd")
const Z := 3.1   # 방의 반깊이(m)
## 고장 열두 꼴. floor/wall = [감, 빛, 배율] · seat 걸상|방석 · fire 난로|부뚜막|화로|놋화로|모닥불 · jar 통|독|박 · lamp 쇠등|종이등|놋등|붉은등 · win 유리|살창|격자|트임
const THEME := {
	"iberia": {"floor": ["wood", "9a6e44", 0.42], "wall": ["plaster", "d8c8a8"], "post": "4a2f1e", "seat": "stool", "fire": "hearth", "jar": "cask", "lamp": "iron", "win": "pane", "rug": ["7a3a30", "c9a25a"], "trim": "2f5a86"},
	"italy": {"floor": ["wood", "8f6240", 0.42], "wall": ["plaster", "d9b48c"], "post": "543621", "seat": "stool", "fire": "hearth", "jar": "cask", "lamp": "iron", "win": "pane", "rug": ["6a2c3a", "c9a25a"], "trim": "8a3a26"},
	"north": {"floor": ["wood", "7a5a3e", 0.42], "wall": ["wood", "6b4c34"], "post": "38261a", "seat": "stool", "fire": "hearth", "jar": "cask", "lamp": "iron", "win": "pane", "rug": ["3f4f44", "a89058"], "trim": "38261a"},
	"islam": {"floor": ["stone", "c2a884", 0.5], "wall": ["plaster", "dfcfae"], "post": "6b4a30", "seat": "mat", "fire": "brazier", "jar": "jar", "lamp": "brass", "win": "lattice", "rug": ["7a2a24", "2f4a5e"], "trim": "2f6f74"},
	"swahili": {"floor": ["stone", "cdbd9c", 0.5], "wall": ["plaster", "e9dfc8"], "post": "4a3222", "seat": "mat", "fire": "brazier", "jar": "jar", "lamp": "brass", "win": "lattice", "rug": ["8a5a2a", "c9a25a"], "trim": "4a3222"},
	"india": {"floor": ["stone", "9a5a40", 0.5], "wall": ["plaster", "dcb07a"], "post": "5a3020", "seat": "mat", "fire": "stove", "jar": "jar", "lamp": "brass", "win": "lattice", "rug": ["8a4a1e", "c9862f"], "trim": "8a2f20"},
	"sea_asia": {"floor": ["wood", "9a7a4c", 0.5], "wall": ["wood", "a88a58"], "post": "5e4628", "seat": "mat", "fire": "stove", "jar": "jar", "lamp": "shell", "win": "open", "rug": ["a08a50", "6a5a30"], "trim": "5e4628"},
	"china": {"floor": ["stone", "8a8478", 0.6], "wall": ["plaster", "d6ccb8"], "post": "5a241a", "seat": "stool", "fire": "stove", "jar": "jar", "lamp": "red", "win": "lattice", "rug": ["6a2620", "c9a25a"], "trim": "7a2a1e"},
	"korea": {"floor": ["cloth", "c8a45e", 0.35], "wall": ["plaster", "e6dcc4"], "post": "5b3b26", "seat": "mat", "fire": "stove", "jar": "jar", "lamp": "paper", "win": "paper", "rug": ["b89a5e", "8a6a3a"], "trim": "5b3b26"},
	"japan": {"floor": ["cloth", "b0a468", 0.6], "wall": ["plaster", "cfc0a0"], "post": "3e2a1e", "seat": "mat", "fire": "irori", "jar": "cask", "lamp": "paper", "win": "paper", "rug": ["8a8450", "3a4a5a"], "trim": "3e2a1e"},
	"africa": {"floor": ["stone", "8f6a48", 0.4], "wall": ["plaster", "b0794e"], "post": "5a4028", "seat": "stool", "fire": "pit", "jar": "gourd", "lamp": "shell", "win": "open", "rug": ["2f3f6a", "c9862f"], "trim": "7a4a2a"},
	"america": {"floor": ["stone", "a07a56", 0.4], "wall": ["plaster", "c99a6c"], "post": "5e4630", "seat": "mat", "fire": "pit", "jar": "gourd", "lamp": "shell", "win": "open", "rug": ["a5402a", "2f6f64"], "trim": "8a4a2a"}}
const KIND_OF := {"iberia": "iberia", "italy": "italy", "venice": "italy", "hansa": "north", "timber": "north", "nordic": "north", "stonegable": "north", "ottoman": "islam", "levant": "islam", "maghreb": "islam", "gulf": "islam", "yemen": "islam", "swahili": "swahili", "haveli": "india", "kerala": "india", "siam": "sea_asia", "malay": "sea_asia", "china": "china", "lingnan": "china", "minnan": "china", "annam": "china", "korea": "korea", "japan": "japan", "hut": "africa", "taino": "america", "colonial": "america"}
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
var keeper
var keeper_overlay: ColorRect
var keeper_lines: Array = []
var keeper_line := 0
var keeper_chars := 0.0
var keeper_motion := 0.0
var keeper_mix := 0.0
var keeper_name: Label
var keeper_body: RichTextLabel
var keeper_next: Button
var keeper_options: Array[Button] = []
var t := 0.0
var lv := 1
var sway := 0.0
var calm: Node
static var _mats := {}
static var wear := 0.5        # 낡은 정도: 주점은 늘 낡았고, 집은 새 집일수록 깨끗하다
var X := 4.3                  # 방 반너비(집이 커지면 넓어진다)
var home := {}
var th := {}                  # 고장 꼴(THEME)
var tk := "iberia"


func open(k: String, port: String) -> void:
	kind = k
	pid = port
	lv = GameState.harbor_level(port)
	var c := str(GameState.port(port).get("country", ""))
	region = str(JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json")).get(port, "atlantic_europe"))
	arch = Arch.style_of(port, c, region)
	_setup()
	nar = get_viewport_rect().size.y < 480.0 or UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	calm = load("res://scripts/quiet.gd").hush(self)
	_stage()
	_shell()
	if kind == "home": _home()
	else: _tavern()
	_captain()
	_frame()


func _setup() -> void:
	tk = KIND_OF.get(arch, "iberia")
	th = THEME[tk]
	if kind == "home":
		home = Homes.here(pid)
		var ht := str(home.get("type", "father"))
		wear = {"father": 0.34, "cottage": 0.30, "stone_house": 0.20, "timber_house": 0.10}.get(ht, 0.5)
		X = {"stone_house": 5.3, "timber_house": 6.3}.get(ht, 4.3)
	else: wear = 0.30   # 쓰던 곳이라는 느낌만. 벽은 깨끗하게(오너 17:41 "처음 걸로")


## ---------- 재료 ----------
static func mat(tex: String, col: String, scale_ := 0.5, rough := 0.85, kind_ := -1) -> Material:
	var k: int = kind_ if kind_ >= 0 else {"wood": 2, "cloth": 3, "plaster": 1, "stone": 2}.get(tex, 2)
	var key := "%s|%s|%.2f|%d|%.2f" % [tex, col, scale_, k, wear]
	if _mats.has(key): return _mats[key]
	if tex == "":
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.roughness = rough
		_mats[key] = m
		return m
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/room.gdshader")
	s.set_shader_parameter("tex", load("res://assets/env/one_%s.webp" % tex))
	s.set_shader_parameter("nrm", load("res://assets/env/one_%s_n.webp" % tex))
	s.set_shader_parameter("tint", Color(col))
	s.set_shader_parameter("scl", scale_)
	s.set_shader_parameter("wear", wear)
	s.set_shader_parameter("rough", rough)
	s.set_shader_parameter("kind", k)
	_mats[key] = s
	return s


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
	load("res://scripts/quiet.gd").sharp(c)
	add_child(c)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if nar else Viewport.MSAA_4X
	c.add_child(vp)
	if calm: calm.vp = vp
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
	var far := (X - 4.3) * 1.15   # 큰 집은 한 걸음 물러서 본다
	var normal_pos := Vector3(sway * 1.25, 4.0 + far * 0.35, 7.4 + far)
	var normal_look := Vector3(sway * 0.8, 0.95, -0.9)
	var speaking := is_instance_valid(keeper_overlay)
	keeper_mix = lerpf(keeper_mix, 1.0 if speaking else 0.0, k)
	if not speaking and keeper_mix < 0.005: keeper_mix = 0.0
	if is_instance_valid(keeper) and keeper_mix > 0.0:
		# 카운터 옆에서 두 사람의 얼굴이 함께 보이게. 방의 카메라만 움직이고 모델·발 위치는 유지한다.
		var mid: Vector3 = (man.position + keeper.position) * 0.5
		cam.position = normal_pos.lerp(mid + Vector3(2.55, 2.15, 1.95), keeper_mix)
		cam.look_at(normal_look.lerp(mid + Vector3(0, 1.26, 0), keeper_mix))
	else:
		cam.position = normal_pos
		cam.look_at(normal_look)


## 벽·바닥·들보·창: 고장마다 다르다
func _shell() -> void:
	var beam: Material = mat("wood", th.post, 0.8)
	var X1 := X + 0.25
	var Z1 := Z + 0.25
	var fl: Array = th.floor
	box(mat(fl[0], fl[1], fl[2], 0.85, 0), Vector3(-X1, -0.2, -Z1), Vector3(X1, 0, Z1 + 0.6))
	if tk == "japan":   # 다다미 이음
		for i in int(X1 * 2 / 0.95): box(mat("cloth", "2f3a2a", 1.0), Vector3(-X1 + 0.95 * i, 0, -Z1), Vector3(-X1 + 0.95 * i + 0.035, 0.006, Z1 + 0.6))
		for z in [-1.4, 0.5, 2.4]: box(mat("cloth", "2f3a2a", 1.0), Vector3(-X1, 0, z), Vector3(X1, 0.005, z + 0.03))
	var wall: Material = mat(th.wall[0], th.wall[1], 0.5, 0.9, 1 if th.wall[0] == "plaster" else 2)
	var wins: Array = [0.35, 2.6] if kind == "home" else [X - 1.2]
	if kind == "home" and X > 5.0: wins.append(X - 1.2)
	box(wall, Vector3(-X1, 0, -Z1 - 0.2), Vector3(X1, 3.1, -Z1))
	for s: float in [-1.0, 1.0]: box(wall, Vector3(minf(s * X1, s * (X1 + 0.2)), 0, -Z1), Vector3(maxf(s * X1, s * (X1 + 0.2)), 3.1, Z1))
	match tk:   # 벽 아래: 푸른 타일 띠 · 허리판 · 물감 띠
		"iberia", "islam":
			for i in int(X1 * 2 / 0.36):
				var tx := -X1 + 0.36 * i
				if randf() < wear * 0.16: continue   # 떨어진 타일
				box(mat("", [th.trim, "e8e0cc"][i % 2], 1, 0.35), Vector3(tx + 0.01, 0.10, -Z1), Vector3(tx + 0.35, 0.44, -Z1 + 0.02))
				box(mat("", ["e8e0cc", th.trim][i % 2], 1, 0.35), Vector3(tx + 0.01, 0.45, -Z1), Vector3(tx + 0.35, 0.79, -Z1 + 0.02))
		"india", "africa", "america", "swahili": box(mat("cloth", th.trim, 0.6), Vector3(-X1, 0, -Z1), Vector3(X1, 0.55, -Z1 + 0.012))
		"korea", "japan", "sea_asia": box(beam, Vector3(-X1, 0.62, -Z1), Vector3(X1, 0.72, -Z1 + 0.06))
		_: box(mat("wood", "5e3f28", 0.7), Vector3(-X1, 0, -Z1), Vector3(X1, 0.75, -Z1 + 0.04))
	var posts := int(X1 * 2 / 1.75)
	for i in posts + 1:
		var x := lerpf(-X1 + 0.1, X1 - 0.1, float(i) / posts)
		if wins.any(func(w): return absf(w - x) < 0.72): continue
		if tk in ["sea_asia", "africa", "america"]: rod(beam, Vector3(x, 0, -Z1 + 0.05), 0.075, 0.065, 3.1, 9)
		else: box(beam, Vector3(x - 0.09, 0, -Z1 - 0.02), Vector3(x + 0.09, 3.1, -Z1 + 0.10))
	for z: float in [-2.6, -0.8]:
		if tk in ["sea_asia", "africa", "america", "korea"]:
			var r := rod(beam, Vector3(0, 0, 0), 0.10, 0.08, X1 * 2, 10)
			r.rotation.z = PI / 2 + 0.008
			r.position = Vector3(0, 3.02, z)
		else: box(beam, Vector3(-X1, 2.95, z), Vector3(X1, 3.15, z + 0.18))
	for s: float in [-1.0, 1.0]: box(beam, Vector3(s * X1 - 0.06, 2.95, -Z1), Vector3(s * X1 + 0.06, 3.15, Z1))
	for w in wins: _window(w, -Z1, beam)
	_grime()


func _window(x: float, z: float, beam: Material) -> void:
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var day := kind == "home"
	sky.albedo_color = (Color(0.97, 0.90, 0.74) if day else Color(0.74, 0.56, 0.36)) if th.win == "paper" else (Color(0.78, 0.86, 0.92) if day else Color(0.16, 0.22, 0.36))
	box(sky, Vector3(x - 0.5, 1.15, z + 0.02), Vector3(x + 0.5, 2.35, z + 0.05))
	box(beam, Vector3(x - 0.62, 1.05, z + 0.03), Vector3(x + 0.62, 1.16, z + 0.16))
	box(beam, Vector3(x - 0.6, 2.33, z + 0.03), Vector3(x + 0.6, 2.44, z + 0.12))
	var nv: int = {"pane": 3, "paper": 7, "lattice": 6, "open": 2}[th.win]
	var nh: int = {"pane": 1, "paper": 4, "lattice": 6, "open": 0}[th.win]
	for q in nv: box(beam, Vector3(x - 0.5 + q * (1.0 / maxf(nv - 1, 1)) - 0.018, 1.15, z + 0.04), Vector3(x - 0.5 + q * (1.0 / maxf(nv - 1, 1)) + 0.018, 2.35, z + 0.09))
	for q in nh: box(beam, Vector3(x - 0.5, 1.15 + 1.2 * (q + 1.0) / (nh + 1) - 0.015, z + 0.04), Vector3(x + 0.5, 1.15 + 1.2 * (q + 1.0) / (nh + 1) + 0.015, z + 0.085))
	if th.win == "open":   # 걷어 올린 발
		var r := rod(mat("wood", "a88a50", 1.5), Vector3.ZERO, 0.09, 0.09, 1.1, 10)
		r.rotation.z = PI / 2
		r.position = Vector3(x, 2.30, z + 0.16)
	elif wear > 0.6 and th.win == "paper": box(mat("cloth", "efe0b8", 2.0), Vector3(x + 0.08, 1.42, z + 0.09), Vector3(x + 0.30, 1.66, z + 0.095))   # 덧바른 종이
	elif wear > 0.6 and th.win == "pane": box(mat("wood", "6a4a30", 1.5), Vector3(x + 0.03, 1.2, z + 0.09), Vector3(x + 0.48, 1.36, z + 0.11)).rotation.z = 0.12   # 깨진 데 댄 널


## 손때: 짚 부스러기·거미줄·흘린 자국·깨진 그릇
func _grime() -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(pid + kind)
	if wear < 0.35: return
	for i in int(46 * wear):
		var s := box(mat("", ["b89a58", "9a7a42", "8a6a3a"][i % 3]), Vector3.ZERO, Vector3(rg.randf_range(0.05, 0.16), 0.004, 0.008))
		s.position = Vector3(rg.randf_range(-X, X), 0.004, rg.randf_range(-Z, Z))
		s.rotation.y = rg.randf() * TAU
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sd: float in [-1.0, 1.0]:   # 구석 거미줄
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_LINES)
		var o := Vector3(sd * (X + 0.2), 2.93, -Z - 0.2)
		for k in 6:
			var a := lerpf(0.0, PI / 2, k / 5.0)
			var e := Vector3(-sd * cos(a), -sin(a) * 0.9, 0.18) * 0.72
			st.add_vertex(o); st.add_vertex(o + e)
			if k > 0:
				var pa := lerpf(0.0, PI / 2, (k - 1) / 5.0)
				for q in [0.3, 0.55, 0.8]: st.add_vertex(o + e * q); st.add_vertex(o + Vector3(-sd * cos(pa), -sin(pa) * 0.9, 0.18) * 0.72 * q)
		var w := MeshInstance3D.new()
		w.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.8, 0.78, 0.72, 0.22)
		w.material_override = m
		vp.add_child(w)


## ---------- 불 ----------
func _hearth(x: float) -> void:
	var z := -Z - 0.2
	var pot: Material = mat("", "24221f", 1.0, 0.5)
	match str(th.fire):
		"hearth":   # 벽난로와 솥, 그을음
			var st: Material = mat("stone", "8f867a", 0.7)
			box(st, Vector3(x - 0.95, 0, z), Vector3(x - 0.62, 1.45, z + 0.62))
			box(st, Vector3(x + 0.62, 0, z), Vector3(x + 0.95, 1.45, z + 0.62))
			box(st, Vector3(x - 1.05, 1.4, z), Vector3(x + 1.05, 1.62, z + 0.72))
			box(st, Vector3(x - 0.75, 1.6, z), Vector3(x + 0.75, 3.1, z + 0.45))
			box(st, Vector3(x - 1.0, 0, z), Vector3(x + 1.0, 0.10, z + 0.95))
			box(mat("", "120d0a"), Vector3(x - 0.62, 0.1, z), Vector3(x + 0.62, 1.4, z + 0.06))
			box(mat("", "1d1713"), Vector3(x - 0.45, 1.41, z + 0.73), Vector3(x + 0.40, 1.60, z + 0.733))
			solid.append(Rect2(x - 1.05, z, 2.1, 1.0))
			_logs3(Vector3(x, 0.14, z + 0.32))
			flame(Vector3(x, 0.42, z + 0.40), 1.7)
			rod(pot, Vector3(x, 0.72, z + 0.36), 0.17, 0.21, 0.24)
			rod(pot, Vector3(x, 0.95, z + 0.36), 0.012, 0.012, 0.5, 5)
			for i in 4: _bowl(Vector3(x - 0.75 + i * 0.42, 1.62, z + 0.52), ["b0764a", "9aa0a0", "c9b28a"][i % 3], "", 0.8)
			for i in 3: _bundle(Vector3(x + 1.25 + i * 0.24, 2.55, z + 0.28), i)
		"stove":   # 부뚜막: 솥 둘 걸린 흙 화덕
			var cl: Material = mat("plaster", "b08a62", 0.8, 0.95, 2)
			box(cl, Vector3(x - 1.15, 0, z), Vector3(x + 1.15, 0.72, z + 0.95), true)
			box(mat("", "16100c"), Vector3(x - 0.80, 0.06, z + 0.94), Vector3(x - 0.34, 0.42, z + 0.96))
			box(mat("", "16100c"), Vector3(x + 0.34, 0.06, z + 0.94), Vector3(x + 0.80, 0.42, z + 0.96))
			for q: float in [-0.57, 0.57]:
				rod(pot, Vector3(x + q, 0.66, z + 0.5), 0.30, 0.36, 0.14, 20)
				rod(mat("wood", "8a6238", 1.6), Vector3(x + q, 0.80, z + 0.5), 0.35, 0.30, 0.05, 20)
				rod(mat("wood", "5e3f28", 1.6), Vector3(x + q, 0.85, z + 0.5), 0.05, 0.05, 0.05, 8)
				flame(Vector3(x + q, 0.24, z + 0.98), 1.0)
			for i in 5: _bowl(Vector3(x - 0.95 + (i % 3) * 0.02, 0.72 + i * 0.045, z + 0.2), "d8d2c0", "", 0.7)
			for i in 4: _bundle(Vector3(x - 0.8 + i * 0.5, 2.6, z + 0.4), i)
		"irori":   # 방 가운데 네모 화로 + 매단 주전자
			var c := Vector3(x + 1.7, 0, -1.35) if kind == "tavern" else Vector3(x + 0.6, 0, -1.7)
			box(mat("wood", th.post, 1.0), c + Vector3(-0.72, 0, -0.72), c + Vector3(0.72, 0.10, 0.72), true)
			box(mat("", "6e675e"), c + Vector3(-0.58, 0.05, -0.58), c + Vector3(0.58, 0.108, 0.58))
			_logs3(c + Vector3(0, 0.13, 0))
			flame(c + Vector3(0, 0.33, 0), 1.35)
			rod(mat("wood", "3a2a1e", 1.2), c + Vector3(0, 0.95, 0), 0.02, 0.02, 2.1, 6)
			rod(pot, c + Vector3(0, 0.66, 0), 0.14, 0.16, 0.2)
			for i in 5:   # 재에 꽂은 생선 꼬치
				var a := i * 1.1 + 0.4
				var k := rod(mat("wood", "a88a58", 2.0), Vector3.ZERO, 0.008, 0.008, 0.42, 5)
				k.position = c + Vector3(cos(a) * 0.36, 0.28, sin(a) * 0.36)
				k.rotation = Vector3(sin(a) * -0.35, 0, cos(a) * 0.35)
				var f := rod(mat("", "8a7a62", 1.0, 0.5), Vector3.ZERO, 0.02, 0.045, 0.2, 8)
				f.position = c + Vector3(cos(a) * 0.33, 0.37, sin(a) * 0.33)
				f.rotation = k.rotation
		"brazier":   # 놋화로와 긴 부리 주전자
			var c := Vector3(x + 0.35, 0, -Z + 0.55)
			var br := mat("", "a8783a", 1.0, 0.35)
			for a in 3: rod(br, c + Vector3(cos(a * TAU / 3) * 0.26, 0, sin(a * TAU / 3) * 0.26), 0.03, 0.03, 0.34, 7)
			rod(br, c + Vector3(0, 0.32, 0), 0.24, 0.42, 0.18, 22)
			rod(mat("", "2a1c14"), c + Vector3(0, 0.485, 0), 0.38, 0.38, 0.03, 22)
			flame(c + Vector3(0, 0.62, 0), 1.2)
			rod(br, c + Vector3(0.62, 0, 0.1), 0.13, 0.05, 0.28, 14)
			rod(br, c + Vector3(0.62, 0.28, 0.1), 0.03, 0.05, 0.08, 10)
			solid.append(Rect2(c.x - 0.45, c.z - 0.45, 1.3, 0.9))
		"pit":   # 돌 두른 모닥불
			var c := Vector3(x + 0.8, 0, -1.9)
			for i in 9: _rock(c + Vector3(cos(i * TAU / 9) * 0.55, 0.05, sin(i * TAU / 9) * 0.55), 0.13 + 0.03 * (i % 3))
			_logs3(c + Vector3(0, 0.1, 0))
			flame(c + Vector3(0, 0.40, 0), 1.6)
			solid.append(Rect2(c.x - 0.7, c.z - 0.7, 1.4, 1.4))
			rod(mat("stone", "8a5236", 1.5), c + Vector3(0.85, 0, -0.35), 0.16, 0.24, 0.3, 16)


func _logs3(at: Vector3) -> void:
	for i in 3:
		var g := rod(mat("wood", "3a2417", 1.2), Vector3.ZERO, 0.06, 0.05, 0.6, 9)
		g.position = at + Vector3(-0.2 + i * 0.2, 0.02 * i, 0)
		g.rotation = Vector3(PI / 2, 0.7 * (i - 1), 0)


func _rock(at: Vector3, r: float) -> void:
	var n := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 1.5
	m.radial_segments = 9
	m.rings = 5
	n.mesh = m
	n.position = at
	n.rotation = Vector3(at.x, at.z, 1.0)
	n.material_override = mat("stone", "857c70", 1.2)
	vp.add_child(n)


func _bundle(at: Vector3, i: int) -> void:   # 매달아 말리는 약초·마늘·생선
	rod(mat("", "8a7a5a"), at + Vector3(0, 0.0, 0), 0.006, 0.006, 0.4, 4)
	var col: String = ["6f7f42", "d8cdb0", "9a5a34", "7a7048"][i % 4]
	for k in 5: rod(mat("", col), at + Vector3(cos(k * 1.3) * 0.045, -0.22 + k * 0.05, sin(k * 1.3) * 0.045), 0.03, 0.012, 0.18, 6)


## ---------- 상·자리·그릇 ----------
func _bowl(at: Vector3, col: String, food := "", s := 1.0) -> void:
	rod(mat("", col, 1.0, 0.55), at, 0.045 * s, 0.10 * s, 0.055 * s, 16)
	if food != "":
		var f := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.085 * s
		m.height = 0.07 * s
		m.is_hemisphere = true
		m.radial_segments = 14
		m.rings = 4
		f.mesh = m
		f.position = at + Vector3(0, 0.045 * s, 0)
		f.material_override = mat("", food, 1.0, 0.75)
		vp.add_child(f)


const WARE := {"iberia": ["a5603a", "c9782f", "5a6a34"], "italy": ["c08a5a", "e0cf9a", "7a9a4a"], "north": ["7a5a3a", "8a9a4a", "a86a3a"], "islam": ["b98a3a", "e6d6a8", "8a5a2a"], "swahili": ["6a4a2e", "ecdcae", "c98a3a"], "india": ["4f7a34", "c9862f", "f0e8cc"], "sea_asia": ["5f7a34", "efe6cc", "a8703a"], "china": ["7f95a0", "efe6d0", "c98a4a"], "korea": ["d2cfc2", "b98a4a", "efe8d2"], "japan": ["3a2620", "e9dcae", "7a4a2a"], "africa": ["7a4a26", "e6d8b0", "6a4a2a"], "america": ["8a4a2a", "e2b84a", "a5301f"]}


func _meal(at: Vector3, r: float, n: int) -> void:
	var w: Array = WARE[tk]
	for i in n:
		var a := i * 2.3 + 0.6
		_bowl(at + Vector3(cos(a) * r, 0, sin(a) * r), w[0], w[1 + i % 2], 1.0 + 0.25 * (i % 2))
	_mug(at + Vector3(cos(4.0) * r * 1.1, 0, sin(4.0) * r * 1.1))


func _mug(at: Vector3) -> void:
	match tk:
		"korea", "japan", "china": _bowl(at, WARE[tk][0], "efe8d8", 0.75)
		"africa", "america", "swahili": _bowl(at, "9a6a34", "d8c08a" if tk != "america" else "5a3420", 0.85)
		"islam", "india": rod(mat("", "b98a3a", 1.0, 0.35), at, 0.028, 0.04, 0.09, 12)
		_:
			rod(mat("wood", "a87a48", 2.0), at, 0.045, 0.04, 0.11, 12)
			rod(mat("", "f2e6c8" if tk == "north" else "4a1018"), at + Vector3(0, 0.105, 0), 0.036, 0.036, 0.012, 12)


func _table(at: Vector3, r: float, games := false) -> void:
	var w: Material = mat("wood", {"korea": "7a4a2c", "japan": "5a3a28", "china": "6a3a24", "islam": "b98a3a"}.get(tk, "8a5c38"), 0.9)
	var low: bool = th.seat == "mat"
	var h := 0.34 if low else 0.74
	if tk == "islam":   # 접는 다리 위 놋쟁반
		for q in 3:
			var l := box(mat("wood", "5e3f28", 1.2), Vector3(-0.22, 0, -0.02), Vector3(0.22, h, 0.02))
			l.position = at + Vector3(0, h * 0.5, 0)
			l.rotation.y = q * PI / 3
		rod(mat("stone", "7a5426", 1.6, 0.5), at + Vector3(0, h, 0), r, r * 1.02, 0.03, 30)
		h += 0.03
	elif low:
		rod(w, at + Vector3(0, h - 0.05, 0), r, r, 0.05, 8 if tk == "korea" else 26)
		for q in 4:
			var a := q * PI / 2 + PI / 4
			rod(w, at + Vector3(cos(a) * r * 0.62, 0, sin(a) * r * 0.62), 0.05, 0.03, h - 0.04, 7)
	elif tk == "china":
		box(w, at + Vector3(-r * 0.9, h - 0.06, -r * 0.9), at + Vector3(r * 0.9, h, r * 0.9))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]: box(w, at + Vector3(sx * r * 0.8 - 0.04, 0, sz * r * 0.8 - 0.04), at + Vector3(sx * r * 0.8 + 0.04, h, sz * r * 0.8 + 0.04))
	else:
		rod(w, at, 0.24, 0.10, 0.10)
		rod(w, at, 0.075, 0.075, h)
		rod(w, at + Vector3(0, h - 0.0, 0), r, r, 0.055, 28)
		h += 0.055
	if wear > 0.7 and not low: box(mat("wood", "5e3f28", 1.5), at + Vector3(0.08, 0, -0.1), at + Vector3(0.24, 0.03, 0.06))   # 기우는 다리를 받친 나뭇조각
	solid.append(Rect2(at.x - r, at.z - r, r * 2, r * 2))
	if th.lamp in ["iron", "red"]:
		rod(mat("", "efe6cf"), at + Vector3(0.05, h, -r * 0.35), 0.024, 0.02, 0.13, 8)
		rod(mat("", "e2d6b4"), at + Vector3(0.05, h, -r * 0.35), 0.05, 0.04, 0.012, 9)   # 흘러내린 촛농
		flame(at + Vector3(0.05, h + 0.20, -r * 0.35), 0.5)
	else:
		rod(mat("", "8a5a34", 1.0, 0.5), at + Vector3(0.05, h, -r * 0.45), 0.05, 0.065, 0.05, 12)
		flame(at + Vector3(0.05, h + 0.10, -r * 0.45), 0.45)
	if games:
		for i in 7:
			var c := box(mat("", ["e9dfc4", "9a3226", "e9dfc4", "2f4f6a"][i % 4]), Vector3(-0.045, 0, -0.065), Vector3(0.045, 0.006, 0.065))
			c.position = at + Vector3(-0.30 + (i % 4) * 0.16, h + 0.006 + 0.002 * i, 0.06 + (i / 4) * 0.17)
			c.rotation.y = (i * 1.7 - 5.0) * 0.12
	else: _meal(at + Vector3(0, h, 0.05), r * 0.5, 3)


func _seat(at: Vector3, i := 0) -> void:
	if th.seat == "mat":
		var m := box(mat("cloth", th.rug[i % 2], 1.3), Vector3(-0.27, 0, -0.27), Vector3(0.27, 0.07, 0.27))
		m.position = at + Vector3(0, 0.035, 0)
		m.rotation.y = at.x * 1.3
		return
	var s := Node3D.new()
	rod(mat("wood", "7a5232", 1.2), at + Vector3(0, 0.42, 0), 0.17, 0.17, 0.05, 16)
	for k in 3: rod(mat("wood", "5e3f28", 1.2), at + Vector3(cos(k * TAU / 3 + i) * 0.11, 0, sin(k * TAU / 3 + i) * 0.11), 0.022, 0.022, 0.43, 7)
	s.free()


func _store(x: float, n: int, rows: int) -> void:   # 술청 뒤: 누인 통 · 술독 · 박
	for i in n:
		for y in rows:
			var c := Vector3(x + i * 0.98, 0.15 + y * 0.86, -Z + 0.05)
			match str(th.jar):
				"cask":
					var k := rod(mat("wood", "8a5c38", 1.0), Vector3.ZERO, 0.40, 0.40, 0.78, 20)
					k.position = c + Vector3(0, 0.40, 0)
					k.rotation.x = PI / 2
					for z: float in [-0.3, 0.26]:
						var hp := rod(mat("", "2c2a28", 1.0, 0.5), Vector3.ZERO, 0.412, 0.412, 0.04, 20)
						hp.rotation.x = PI / 2
						hp.position = c + Vector3(0, 0.40, z)
					var tap := rod(mat("", "b98a3a", 1.0, 0.35), Vector3.ZERO, 0.03, 0.03, 0.12, 8)
					tap.rotation.x = PI / 2
					tap.position = c + Vector3(0, 0.22, 0.44)
				"jar":
					var col: String = {"korea": "4a3226", "china": "5a3a28"}.get(tk, "8a5236")
					rod(mat("plaster", col, 0.9, 0.6, 2), c, 0.22, 0.36, 0.42, 18)
					rod(mat("plaster", col, 0.9, 0.6, 2), c + Vector3(0, 0.42, 0), 0.36, 0.24, 0.24, 18)
					rod(mat("cloth", "a5301f" if tk == "china" else "d8c8a0", 2.0), c + Vector3(0, 0.66, 0), 0.26, 0.22, 0.07, 14)
				"gourd":
					rod(mat("", "a8743a", 1.0, 0.6), c, 0.20, 0.30, 0.26, 14)
					rod(mat("", "a8743a", 1.0, 0.6), c + Vector3(0, 0.26, 0), 0.30, 0.08, 0.26, 14)
					rod(mat("", "8a5a2a", 1.0, 0.6), c + Vector3(0, 0.52, 0), 0.06, 0.05, 0.14, 9)
	if rows > 1 and th.jar != "cask": box(mat("wood", th.post, 1.0), Vector3(x - 0.5, 0.92, -Z - 0.2), Vector3(x + n * 0.98 - 0.4, 0.99, -Z + 0.4))


func _lamp(at: Vector3) -> void:
	rod(mat("", "2a2018"), at + Vector3(0, 0.13, 0), 0.008, 0.008, 0.9, 5)
	match str(th.lamp):
		"paper", "red":
			var p := StandardMaterial3D.new()
			p.albedo_color = Color("f0d9a0") if th.lamp == "paper" else Color("c8341f")
			p.emission_enabled = true
			p.emission = Color(1.0, 0.66, 0.30) if th.lamp == "paper" else Color(0.9, 0.16, 0.05)
			p.emission_energy_multiplier = 0.8
			rod(p, at + Vector3(0, -0.14, 0), 0.10, 0.15, 0.14, 14)
			rod(p, at + Vector3(0, 0.0, 0), 0.15, 0.09, 0.13, 14)
		"brass":
			rod(mat("", "b98a3a", 1.0, 0.35), at + Vector3(0, -0.10, 0), 0.05, 0.15, 0.10, 14)
			rod(mat("", "b98a3a", 1.0, 0.35), at + Vector3(0, 0.0, 0), 0.15, 0.03, 0.14, 14)
		"shell": rod(mat("", "d8c09a", 1.0, 0.5), at + Vector3(0, -0.06, 0), 0.06, 0.16, 0.08, 12)
		_: rod(mat("", "2c2a28", 1.0, 0.5), at + Vector3(0, -0.03, 0), 0.16, 0.05, 0.12, 10)
	flame(at + Vector3(0, -0.06, 0), 0.9)


func _rug(c: Vector3, w: float, d: float) -> void:
	box(mat("cloth", th.rug[0], 0.9), c + Vector3(-w, 0, -d), c + Vector3(w, 0.012, d))
	box(mat("cloth", th.rug[1], 0.9), c + Vector3(-w + 0.18, 0, -d + 0.16), c + Vector3(w - 0.18, 0.016, d - 0.16))
	box(mat("cloth", th.rug[0], 0.9), c + Vector3(-w + 0.28, 0, -d + 0.26), c + Vector3(w - 0.28, 0.020, d - 0.26))
	if wear > 0.5:   # 해진 올
		for i in 16: box(mat("", th.rug[1]), c + Vector3(-w + i * w / 8.0, 0, d), c + Vector3(-w + i * w / 8.0 + 0.012, 0.006, d + 0.04 + 0.05 * ((i * 7) % 3)))


## ---------- 내 집 ----------
func _home() -> void:
	var w: Material = mat("wood", "7a4e2e", 0.8)
	var d: Material = mat("wood", th.post, 0.9)
	var low: bool = th.seat == "mat"
	# 잠자리: 침대 또는 요
	var bx := X - 1.8
	if low:
		box(mat("cloth", "d8cba8", 1.0), Vector3(bx + 0.1, 0, -3.05), Vector3(X - 0.1, 0.12, -1.0), true)
		box(mat("cloth", th.rug[0], 1.0), Vector3(bx + 0.06, 0.08, -2.3), Vector3(X - 0.06, 0.20, -0.96))
		var pl := rod(mat("cloth", "efe6cc", 1.4), Vector3.ZERO, 0.11, 0.11, 0.8, 14)
		pl.rotation.z = PI / 2
		pl.position = Vector3(X - 0.9, 0.2, -2.8)
	else:
		box(w, Vector3(bx, 0.12, -3.1), Vector3(X, 0.42, -1.0), true)
		box(d, Vector3(bx - 0.05, 0, -3.2), Vector3(X + 0.05, 1.25, -3.08))
		box(d, Vector3(bx - 0.05, 0, -1.04), Vector3(X + 0.05, 0.62, -0.94))
		box(mat("cloth", "e6dcc4", 1.0), Vector3(bx + 0.06, 0.42, -3.06), Vector3(X - 0.06, 0.60, -1.06))
		box(mat("cloth", "8f3226", 1.2), Vector3(bx + 0.02, 0.50, -2.35), Vector3(X - 0.02, 0.66, -1.02))
		box(mat("cloth", "f0e8d4", 1.2), Vector3(bx + 0.25, 0.60, -3.0), Vector3(X - 0.25, 0.74, -2.55))
	_hearth(-X + 1.4)
	# 글 쓰는 상
	var h := 0.36 if low else 0.76
	var dx := -0.55
	box(w, Vector3(dx, h - 0.05, -3.1), Vector3(dx + 1.75, h, -2.4), true)
	for x: float in [dx + 0.07, dx + 1.6]:
		for z: float in [-3.05, -2.5]: box(d, Vector3(x, 0, z), Vector3(x + 0.07, h, z + 0.07))
	for i in 5:
		var p := box(mat("", ["efe4c6", "e4d3a8", "f2ead2"][i % 3]), Vector3(-0.13, 0, -0.09), Vector3(0.13, 0.004, 0.09))
		p.position = Vector3(dx + 0.4 + i * 0.16, h + 0.005 + i * 0.003, -2.72 + (i % 2) * 0.10)
		p.rotation.y = (i - 2) * 0.35
	rod(mat("", "1b1d28", 1.0, 0.3), Vector3(dx + 1.47, h, -2.62), 0.045, 0.035, 0.08, 12)
	rod(mat("", "b98a3a", 1.0, 0.35), Vector3(dx + 0.13, h, -2.9), 0.06, 0.03, 0.05, 12)
	rod(mat("", "efe6cf"), Vector3(dx + 0.13, h + 0.05, -2.9), 0.022, 0.022, 0.16, 8)
	flame(Vector3(dx + 0.13, h + 0.28, -2.9), 0.6)
	_seat(Vector3(dx + 0.85, 0, -2.05))
	_shelf_books(w, d)
	# 옷장과 거울
	box(w, Vector3(X - 0.3, 0, -0.45), Vector3(X + 0.2, 2.1 if not low else 1.35, 0.85), true)
	box(d, Vector3(X - 0.33, 0.1, 0.19), Vector3(X - 0.3, 2.0 if not low else 1.25, 0.21))
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color("b9c8cc")
	gl.roughness = 0.08
	gl.metallic = 0.85
	box(gl, Vector3(X - 0.34, 0.6 if low else 0.75, 0.30), Vector3(X - 0.31, 1.2 if low else 1.75, 0.72))
	_rug(Vector3(0, 0, 0.3), 1.7, 1.05)
	if not GameState.saga.get("pet", {}).is_empty():   # 친해진 내 강아지
		var b = load("res://scripts/puppy_view.gd").make(vp, 4 if nar else 10)
		b.position = Vector3(-X + 2.6, 0.02, -1.35)
		b.rotation.y = 0.9
		b.play("lie" if b.clips.has("lie") else "idle")
	_home_upgrade_furnishings(bx, low, h, dx)
	_props()
	_facilities()
	_decor()
	spots = [
		{"k": "letters", "p": Vector3(dx + 0.85, 0, -1.45), "at": Vector3(dx + 0.85, h + 0.55, -2.7), "face": PI, "i": "quest"},
		{"k": "album", "p": Vector3(-X + 0.95, 0, -0.65), "at": Vector3(-X + 0.3, 1.9, -0.6), "face": -PI / 2, "i": "book"},
		{"k": "look", "p": Vector3(X - 0.95, 0, 0.4), "at": Vector3(X - 0.35, 1.9, 0.4), "face": PI / 2, "i": "crew"},
		{"k": "home_hub", "p": Vector3(0.0, 0, 1.55), "at": Vector3(0.0, 1.25, 1.5), "face": PI, "i": "book"}]


# Grade furniture stays entirely within the existing bed/desk footprints.
# It changes the rendered room, not the saved layout, facilities or traversal.
func _home_upgrade_furnishings(bx: float, low: bool, h: float, dx: float) -> void:
	var grade := str(home.get("type", ""))
	if grade not in ["stone_house", "timber_house"]: return
	var manor := grade == "timber_house"
	var frame: Material = mat("wood", th.post, 0.9)
	var textile: Material = mat("cloth", th.rug[0], 1.0)
	var trim: Material = mat("cloth", th.rug[1], 1.2)
	if low:
		# Keep the local floor-bedding tradition; upgrade the woven cover and edging.
		var top := 0.22
		for z: float in [-2.26, -1.14]:
			box(trim, Vector3(bx + 0.10, top - 0.025, z), Vector3(X - 0.10, top, z + 0.07))
		if manor:
			for x: float in [bx + 0.10, X - 0.17]:
				box(trim, Vector3(x, top - 0.025, -2.18), Vector3(x + 0.07, top, -1.16))
			box(textile, Vector3(bx + 0.36, 0.15, -2.98), Vector3(X - 0.36, 0.27, -2.70))
	else:
		# The stone house has a rear privacy curtain; the timber house has a canopy.
		# Open sides and foot keep the bed visible from the room camera.
		var top := 2.10 if manor else 1.82
		var zs: Array[float] = [-3.06]
		if manor: zs.append(-1.10)
		for x: float in [bx + 0.08, X - 0.16]:
			for z: float in zs:
				box(frame, Vector3(x, 0.42, z), Vector3(x + 0.08, top, z + 0.08))
		box(frame, Vector3(bx + 0.08, top - 0.08, -3.06), Vector3(X - 0.08, top, -2.98))
		# Small pleats on the back curtain, above the existing headboard.
		for i in 12:
			var x := bx + 0.16 + i * 0.123
			var z := -3.04 + 0.025 * (i % 2)
			box(textile, Vector3(x, 1.27, z), Vector3(x + 0.129, top - 0.08, z + 0.035))
		if manor:
			for x: float in [bx + 0.08, X - 0.16]:
				box(frame, Vector3(x, top - 0.08, -2.98), Vector3(x + 0.08, top, -1.02))
			box(frame, Vector3(bx + 0.08, top - 0.08, -1.10), Vector3(X - 0.08, top, -1.02))
			box(textile, Vector3(bx + 0.08, top - 0.05, -3.06), Vector3(X - 0.08, top + 0.015, -1.02))
			box(textile, Vector3(bx + 0.10, top - 0.25, -1.09), Vector3(X - 0.10, top - 0.05, -1.04))
			box(trim, Vector3(bx + 0.10, top - 0.26, -1.09), Vector3(X - 0.10, top - 0.22, -1.04))
	# An actual folio on the existing writing table, larger in the upper grade.
	var width := 0.62 if manor else 0.42
	var start := dx + 0.56
	box(frame, Vector3(start, h + 0.008, -3.04), Vector3(start + width, h + 0.035, -2.84))
	for side in 2:
		var x := start + 0.02 + side * width * 0.5
		box(mat("", "e5d5ac"), Vector3(x, h + 0.035, -3.02), Vector3(x + width * 0.5 - 0.035, h + 0.046, -2.86))
		for line in 4:
			var z := -2.99 + line * 0.034
			box(mat("", "8b7655"), Vector3(x + 0.03, h + 0.046, z), Vector3(x + width * 0.5 - 0.054, h + 0.048, z + 0.005))


func _shelf_books(w: Material, d: Material) -> void:
	box(d, Vector3(-X - 0.1, 0, -1.55), Vector3(-X + 0.25, 2.15, 0.25), true)
	var cols := ["7a2a20", "2f4a5e", "8a6a2c", "3f5a38", "5a3a5a", "a4804a"]
	var have: int = clampi(1 + GameState.discovered.size() / 12, 1, 4)   # 배운 만큼 책이 찬다
	for s in 4:
		var tilt := 0.03 if wear > 0.6 and s == 2 else 0.0
		box(w, Vector3(-X + 0.18, 0.22 + s * 0.48, -1.5), Vector3(-X + 0.32, 0.26 + s * 0.48, 0.2)).rotation.x = tilt
		var z := -1.42
		var i := 0
		while z < 0.05 and s < have:
			var tk2 := 0.05 + 0.03 * ((i * 7 + s * 3) % 4)
			var h := 0.26 + 0.03 * ((i * 5 + s) % 4)
			box(mat("cloth", cols[(i + s * 2) % 6], 2.0), Vector3(-X + 0.2, 0.26 + s * 0.48, z), Vector3(-X + 0.38, 0.26 + s * 0.48 + h, z + tk2))
			z += tk2 + 0.012
			i += 1


func _props() -> void:   # 고장 소품(원본 Homes.Culture 의 소품을 물건으로)
	var c := Vector3(X - 0.75, 0, 2.55)
	match tk:
		"korea", "china", "japan":   # 병풍과 청화 항아리
			for i in 4:
				var p := box(mat("cloth", ["e6dcc0", "ddd0ae"][i % 2], 0.9), Vector3(-0.24, 0, -0.012), Vector3(0.24, 1.25, 0.012))
				p.position = Vector3(X - 2.35 + i * 0.44, 0.66, -3.05 + 0.09 * (i % 2))
				p.rotation.y = 0.35 * (1 if i % 2 else -1)
			rod(mat("", "dfe4e6", 1.0, 0.25), c, 0.10, 0.20, 0.24, 18); rod(mat("", "4a6a9a", 1.0, 0.25), c + Vector3(0, 0.24, 0), 0.20, 0.20, 0.05, 18); rod(mat("", "dfe4e6", 1.0, 0.25), c + Vector3(0, 0.29, 0), 0.20, 0.08, 0.16, 18)
		"islam", "swahili": for i in 3: _seat(c + Vector3(-0.6 * i, 0.07 * (i % 2), 0.0), i)
		"africa", "america":
			for i in 2: _bowl(c + Vector3(-0.4 * i, 0, 0), "9a6a34", "", 2.4)
			rod(mat("wood", "6a4228", 1.0), c + Vector3(0.1, 0, -0.6), 0.14, 0.2, 0.55, 14); rod(mat("cloth", "d8c49a", 1.5), c + Vector3(0.1, 0.55, -0.6), 0.2, 0.2, 0.03, 14)
		"italy", "iberia":
			rod(mat("", "a86a44", 1.0, 0.7), c, 0.16, 0.24, 0.36, 14)
			for i in 14: _rock2(c + Vector3(cos(i * 2.4) * 0.22 * (1.0 - i / 30.0), 0.62 + (i % 5) * 0.12, sin(i * 2.4) * 0.22), 0.10, "4f7038" if i % 4 else "d8b83a")
			rod(mat("wood", "6a4a30", 2.0), c + Vector3(0, 0.34, 0), 0.03, 0.02, 0.4, 7)
		_: thing("cask", c, 0.4, 0.6)
	thing("jar", Vector3(-X + 0.55, 0, 2.65), 0.2, 0.5)


func _rock2(at: Vector3, r: float, col: String) -> void:
	var n := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 1.8
	m.radial_segments = 8
	m.rings = 4
	n.mesh = m
	n.position = at
	n.material_override = mat("", col)
	vp.add_child(n)


## 시설 아홉(원본): 놓은 차례대로 자리를 잡고 단계마다 커진다
func _facilities() -> void:
	var at := [Vector3(-X + 0.65, 0, 1.15), Vector3(X - 0.7, 0, 1.55), Vector3(1.95, 0, -2.75), Vector3(-X + 0.65, 0, 2.0), Vector3(3.15, 0, -2.75), Vector3(-2.2, 0, 2.6)]
	var i := 0
	var w: Material = mat("wood", "8a5c38", 1.0)
	for f: String in home.get("facilities", {}):
		var c: Vector3 = at[i % at.size()]
		var n := int(home.facilities[f])
		i += 1
		solid.append(Rect2(c.x - 0.5, c.z - 0.4, 1.0, 0.8))
		var top := func(h: float) -> void:   # 다리 달린 상
			box(w, c + Vector3(-0.5, h - 0.06, -0.34), c + Vector3(0.5, h, 0.34))
			for sx: float in [-0.45, 0.38]:
				for sz: float in [-0.3, 0.23]: box(w, c + Vector3(sx, 0, sz), c + Vector3(sx + 0.07, h, sz + 0.07))
		match f:
			"kitchen":
				box(mat("stone", "a5603f", 1.0), c + Vector3(-0.5, 0, -0.4), c + Vector3(0.5, 0.75 + 0.15 * n, 0.35))
				box(mat("", "160f0b"), c + Vector3(-0.22, 0.3, 0.34), c + Vector3(0.22, 0.62, 0.36))
				flame(c + Vector3(0, 0.42, 0.40), 0.9)
				for k in n * 2: rod(mat("", "b0703a", 1.0, 0.35), c + Vector3(-0.4 + k * 0.16, 0.75 + 0.15 * n, -0.1), 0.05, 0.07, 0.12, 12)
			"workbench":
				top.call(0.8)
				for k in 2 + n: box(mat("", ["6a6e72", "8a6238"][k % 2], 1, 0.4), c + Vector3(-0.4 + k * 0.17, 0.8, -0.1), c + Vector3(-0.34 + k * 0.17, 0.83, 0.18))
				if n >= 2: rod(w, c + Vector3(0.3, 0.8, -0.2), 0.16, 0.16, 0.06, 18)
			"garden":
				for k in n: box(w, c + Vector3(-0.5, 0.0 + k * 0.42, -0.35 + k * 0.05), c + Vector3(0.5, 0.2 + k * 0.42, -0.02 + k * 0.05))
				for k in 7 * n: _rock2(c + Vector3(-0.42 + (k % 7) * 0.14, 0.27 + (k / 7) * 0.42, -0.18 + (k / 7) * 0.05), 0.075, ["6f9a4a", "8aa85a", "5f8a40"][k % 3])
			"beehive": for k in n: rod(mat("cloth", "c9a55a", 2.0), c + Vector3(-0.3 + k * 0.32, 0, 0), 0.17, 0.05, 0.36, 14)
			"mulberry":
				for k in 1 + n: box(mat("wood", "b89a68", 1.5), c + Vector3(-0.5, 0.35 + k * 0.32, -0.3), c + Vector3(0.5, 0.38 + k * 0.32, 0.3))
				for k in 5 * n: rod(mat("", "f0ead2"), c + Vector3(-0.4 + (k % 5) * 0.2, 0.38 + (k / 5) * 0.32, 0.05), 0.025, 0.025, 0.07, 7)
				for sx: float in [-0.5, 0.46]: box(w, c + Vector3(sx, 0, -0.3), c + Vector3(sx + 0.04, 0.4 + (n + 1) * 0.32, -0.26))
			"study_desk":
				top.call(0.78)
				for k in 3 * n: box(mat("cloth", ["7a2a20", "2f4a5e", "3f5a38"][k % 3], 2.0), c + Vector3(-0.42 + (k % 3) * 0.02, 0.78 + k * 0.045, -0.2), c + Vector3(-0.1 + (k % 3) * 0.02, 0.82 + k * 0.045, 0.05))
				flame(c + Vector3(0.36, 1.0, -0.2), 0.4)
			"map_table":
				top.call(0.8)
				box(mat("cloth", "d8bf8a", 0.9), c + Vector3(-0.44, 0.8, -0.28), c + Vector3(0.44, 0.806, 0.28))
				if n >= 2: _rock2(c + Vector3(0.3, 1.0, -0.12), 0.14, "4f7f9a"); rod(mat("", "b98a3a", 1, 0.35), c + Vector3(0.3, 0.8, -0.12), 0.07, 0.03, 0.08, 12)
			"kennel":
				box(w, c + Vector3(-0.42, 0, -0.3), c + Vector3(0.42, 0.5, 0.3)); box(mat("", "1d1511"), c + Vector3(-0.16, 0.02, 0.29), c + Vector3(0.16, 0.36, 0.31))
				if n >= 2: rod(w, c + Vector3(0.0, 0.5, 0), 0.03, 0.03, 0.7, 7); box(w, c + Vector3(-0.25, 1.18, -0.02), c + Vector3(0.25, 1.23, 0.03))
			"display_case":
				for k in 1 + n: box(w, c + Vector3(-0.5, 0.35 + k * 0.4, -0.3), c + Vector3(0.5, 0.39 + k * 0.4, 0.1))
				for sx: float in [-0.52, 0.48]: box(w, c + Vector3(sx, 0, -0.3), c + Vector3(sx + 0.04, 0.45 + (n + 1) * 0.4, 0.1))
				for k in 3 * n: _rock2(c + Vector3(-0.32 + (k % 3) * 0.32, 0.46 + (k / 3) * 0.4, -0.08), 0.07, ["b0382f", "4f7f9a", "c9983c", "6f8f6a"][k % 4])


## 진열품(원본 53): 벽 · 선반 · 탁자 · 천장
func _decor() -> void:
	var walls: Array = []   # [자리, 도는 각]
	for y: float in [2.0, 1.25]:
		var x := -X + 2.75
		while x < X - 0.3:
			if absf(x - 0.35) > 0.95 and absf(x - 2.6) > 0.95 and not (X > 5.0 and absf(x - X + 1.2) < 0.95) and not (y < 1.5 and x > X - 1.9): walls.append([Vector3(x, y, -Z - 0.22), 0.0])
			x += 0.72
		for z: float in [1.25, 1.95, 2.65, -2.3]: walls.append([Vector3(-X - 0.22, y, z), PI / 2])
		for z: float in [1.35, 2.05, 2.75, -1.3, -2.2]: walls.append([Vector3(X + 0.22, y, z), -PI / 2])
	var n := {"wall": 0, "shelf": 0, "table": 0, "ceiling": 0}
	var has := func(s: String) -> bool: return (home.get("decor", []) as Array).any(func(i): return str(Homes.decor(str(i)).get("spot", "")) == s)
	var sh := Vector3(-0.55, 1.62, -Z - 0.05)
	if has.call("shelf"): box(mat("wood", "7a4e2e", 1.0), Vector3(1.05, 1.30, -Z - 0.24), Vector3(1.95, 1.35, -Z + 0.05))
	if has.call("table"): box(mat("wood", "7a4e2e", 1.0), Vector3(1.75, 0.70, 2.6), Vector3(3.95, 0.76, 3.1), true); for sx: float in [1.8, 3.83]: box(mat("wood", th.post, 1.0), Vector3(sx, 0, 2.66), Vector3(sx + 0.07, 0.72, 3.03))
	sh = Vector3(1.18, 1.35, -Z - 0.10)
	for id in home.get("decor", []):
		var d: Dictionary = Homes.decor(str(id))
		if d.is_empty(): continue
		var s := str(d.spot)
		var k: int = n[s]
		n[s] += 1
		match s:
			"wall": if k < walls.size(): _picture(d, walls[k][0], walls[k][1])
			"shelf": _trinket(d, sh + Vector3((k % 5) * 0.17, 0, 0))
			"table": _trinket(d, Vector3(1.95 + (k % 7) * 0.29, 0.76, 2.85), 1.5)
			"ceiling": for i in 4: _bundle(Vector3(-0.6 + i * 0.35 + k * 1.4, 2.55, -0.72), i)


func _picture(d: Dictionary, at: Vector3, yaw: float) -> void:
	var id := str(d.id)
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	vp.add_child(root)
	var put := func(m: Material, lo: Vector3, hi: Vector3) -> MeshInstance3D:
		var o := box(m, lo, hi)
		vp.remove_child(o)
		root.add_child(o)
		return o
	if id == "barbarossa_scimitar":
		for i in 7:
			var b: MeshInstance3D = put.call(mat("", "b8bec2" if i > 1 else "8a5a2a", 1, 0.25), Vector3(-0.045, -0.03, 0.02), Vector3(0.045, 0.03, 0.035))
			b.position = Vector3(-0.27 + i * 0.085, sin(i * 0.42) * 0.10, 0.03)
			b.rotation.z = cos(i * 0.42) * 0.5
		return
	if id == "pirate_flags":
		put.call(mat("cloth", "181614", 1.0), Vector3(-0.32, -0.22, 0.015), Vector3(0.32, 0.22, 0.025))
		for r: float in [0.6, -0.6]: (put.call(mat("", "d8cfb8"), Vector3(-0.17, -0.02, 0.026), Vector3(0.17, 0.02, 0.032)) as MeshInstance3D).rotation.z = r
		return
	if id == "serpent_scale":
		for i in 5: (put.call(mat("", ["3f6a62", "4f7f74"][i % 2], 1, 0.25), Vector3(-0.26 + i * 0.04, -0.28 + i * 0.05, 0.01 + i * 0.008), Vector3(0.26 - i * 0.04, 0.24 - i * 0.02, 0.02 + i * 0.008)))
		return
	var gold := id.begins_with("mp_") or id.begins_with("gp_")
	var fr: Material = mat("", "b98a3a", 1, 0.4) if gold else mat("wood", "5e3f28", 1.4)
	put.call(fr, Vector3(-0.29, -0.31, 0.0), Vector3(0.29, 0.31, 0.03))
	var pic: MeshInstance3D = put.call(mat("cloth", ["cbb98a", "8a5a4a", "5a6a74", "a08a5a"][hash(id) % 4], 1.6), Vector3(-0.24, -0.26, 0.03), Vector3(0.24, 0.26, 0.036))
	var tx := art(d)
	if tx:
		var q := Sprite3D.new()
		q.texture = tx
		q.pixel_size = 0.46 / maxf(tx.get_width(), tx.get_height() * 0.9)
		q.position = Vector3(0, 0, 0.04)
		q.shaded = true
		root.add_child(q)
		pic.visible = true


## 진열품 그림: 지피티 그림 → 그 카드 원화 → 내가 찾은 같은 갈래 카드
static func art(d: Dictionary) -> Texture2D:
	var p := "res://assets/ui/decor/%s.webp" % d.id
	if ResourceLoader.exists(p): return load(p)
	var need: Dictionary = d.get("need", {})
	if need.has("card") and ResourceLoader.exists("res://assets/cards/%s.webp" % need.card): return load("res://assets/cards/%s.webp" % need.card)
	if need.has("field"):
		for id in GameState.discovered:
			if str(GameState.card_def(str(id)).get("field", "")) == str(need.field) and ResourceLoader.exists("res://assets/cards/%s.webp" % id): return load("res://assets/cards/%s.webp" % id)
	return null


func _trinket(d: Dictionary, at: Vector3, s := 1.0) -> void:
	var id := str(d.id)
	var brass := mat("", "b98a3a", 1, 0.35)
	if id in ["star_globe", "lost_land_globe"]:
		rod(brass, at, 0.05 * s, 0.02 * s, 0.06 * s, 12); _rock2(at + Vector3(0, 0.13 * s, 0), 0.075 * s, "2f4a6e" if id == "star_globe" else "8a7a4a")
	elif id.begins_with("gp_"):
		rod(mat("wood", "3a2618", 2.0), at, 0.05 * s, 0.05 * s, 0.05 * s, 12); rod(brass, at + Vector3(0, 0.05 * s, 0), 0.02 * s, 0.07 * s, 0.13 * s, 14)
	elif id == "glowing_gem": rod(brass, at, 0.05, 0.04, 0.05, 12); _rock2(at + Vector3(0, 0.09, 0), 0.045, "d0281f"); flame(at + Vector3(0, 0.1, 0.05), 0.25)
	elif id == "siren_shell": rod(mat("", "e6c8b0", 1, 0.3), at, 0.07, 0.01, 0.17, 12)
	elif id == "wonder_model": for i in 4: box(mat("stone", "c9b48a", 2.0), at + Vector3(-0.12 + i * 0.03, i * 0.05, -0.12 + i * 0.03), at + Vector3(0.12 - i * 0.03, 0.05 + i * 0.05, 0.12 - i * 0.03))
	elif id == "seed_cabinet": for i in 6: box(mat("wood", ["8a5c38", "7a4e2e"][i % 2], 2.0), at + Vector3(-0.08 + (i % 3) * 0.055, (i / 3) * 0.07, -0.05), at + Vector3(-0.03 + (i % 3) * 0.055, 0.065 + (i / 3) * 0.07, 0.05))
	else: for i in 3: _rock2(at + Vector3(-0.05 + i * 0.05, 0.03, 0.02 * (i % 2)), 0.035 * s, ["4f7f9a", "8a5a9a", "c9983c"][i])


## ---------- 주점 ----------
func _tavern() -> void:
	var w: Material = mat("wood", "7a4e2e", 0.8)
	var d: Material = mat("wood", th.post, 0.9)
	var low: bool = th.seat == "mat"
	var ch := 0.62 if low else 1.02
	box(w, Vector3(-0.6, 0, -2.15), Vector3(2.9, ch, -1.75), true)
	box(mat("wood", "9a6a40", 0.8), Vector3(-0.72, ch, -2.25), Vector3(3.02, ch + 0.07, -1.62))
	solid.append(Rect2(-0.8, -3.2, 3.8, 1.4))
	for i in 5: _mug(Vector3(-0.3 + i * 0.26 + (0.4 if i > 2 else 0.0), ch + 0.07, -1.95 + (i % 2) * 0.12))
	_meal(Vector3(2.35, ch + 0.07, -1.95), 0.17, 3)
	if wear > 0.6: box(mat("cloth", "b8a888", 1.8), Vector3(1.55, ch - 0.22, -1.74), Vector3(1.95, ch + 0.075, -1.60)).rotation.z = 0.05   # 걸쳐 둔 행주
	_store(-0.2, 3, 2 if not low or th.jar != "cask" else 1)
	_hearth(-X + 1.4)
	_table(Vector3(-1.55, 0, 0.55), 0.68, true)
	for a: float in [0.4, 2.5, 4.6]: _seat(Vector3(-1.55 + cos(a) * 1.02, 0, 0.55 + sin(a) * 1.02), int(a))
	_table(Vector3(2.75, 0, 0.75), 0.56)
	for a: float in [1.2, 3.6]: _seat(Vector3(2.75 + cos(a) * 0.9, 0, 0.75 + sin(a) * 0.9), int(a))
	if lv >= 3 and th.fire != "irori":
		_table(Vector3(0.55, 0, -0.45), 0.46)
		_seat(Vector3(0.0, 0, -0.95), 1)
	if wear > 0.6:   # 넘어진 걸상·깨진 그릇·쏟은 자국
		if not low:
			var k := rod(mat("wood", "7a5232", 1.2), Vector3.ZERO, 0.17, 0.17, 0.05, 16)
			k.position = Vector3(0.9, 0.17, 2.3)
			k.rotation = Vector3(PI / 2 - 0.1, 0.5, 0)
			for q in 3:
				var g := rod(mat("wood", "5e3f28", 1.2), Vector3.ZERO, 0.022, 0.022, 0.43, 7)
				g.position = Vector3(1.0, 0.17, 2.1) + Vector3(cos(q * TAU / 3) * 0.10, sin(q * TAU / 3) * 0.10, 0)
				g.rotation = k.rotation
		for i in 5: box(mat("", WARE[tk][0]), Vector3(-0.35 + i * 0.07, 0, 2.05 + 0.05 * (i % 3)), Vector3(-0.31 + i * 0.07, 0.012, 2.09 + 0.05 * (i % 2)))
	thing({"cask": "cask", "jar": "jar", "gourd": "sack"}[th.jar], Vector3(3.7, 0, 2.4), 2.2, 0.6)
	thing("sack", Vector3(-3.8, 0, 2.3), 0.4, 0.6)
	box(d, Vector3(-X - 0.12, 0.95, -0.9), Vector3(-X - 0.04, 2.1, 0.7))   # 소식 널
	for i in 6: box(mat("cloth", ["d9c79a", "c9b484", "e0d2aa"][i % 3], 2.5), Vector3(-X - 0.04, 1.1 + (i / 3) * 0.48, -0.78 + (i % 3) * 0.5), Vector3(-X - 0.025, 1.45 + (i / 3) * 0.48, -0.44 + (i % 3) * 0.5)).rotation.x = 0.06 * ((i * 3) % 5 - 2)
	box(mat("wood", "2c2018", 1.0), Vector3(X + 0.03, 1.15, 1.15), Vector3(X + 0.10, 2.05, 2.25))   # 상차림 널
	for i in 5: box(mat("", "d8cfb4"), Vector3(X + 0.02, 1.88 - i * 0.15, 1.3), Vector3(X + 0.03, 1.91 - i * 0.15, 1.3 + [0.7, 0.55, 0.8, 0.45, 0.6][i]))
	for x: float in [-1.0, 2.2]: _lamp(Vector3(x, 2.22, -0.7))
	if ResourceLoader.exists("res://assets/beasts/cat.glb") and not nar:   # 난로 옆 고양이
		var b = load("res://scripts/beast.gd").new()
		vp.add_child(b)
		b.build("cat", 6)
		b.position = Vector3(-X + 0.75, 0.02, -1.45)
		b.rotation.y = 1.2
		b.play("lie" if b.clips.has("lie") else "idle")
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
		if q[0] == "sell": keeper = m
		if q[0] != "sell": solid.append(Rect2(q[1].x - 0.3, q[1].z - 0.3, 0.6, 0.6))
	who.free()
	spots = [
		{"k": "cards", "p": Vector3(-0.35, 0, 1.0), "at": Vector3(-1.55, 1.35, 0.5), "face": -1.9, "i": "gem"},
		{"k": "keeper", "p": Vector3(1.1, 0, -1.25), "at": Vector3(1.1, 2.1, -2.5), "face": PI, "i": "talk"},
		{"k": "crew", "p": Vector3(1.8, 0, 1.62), "at": Vector3(3.35, 2.05, 0.1), "face": 2.2, "i": "crew"},
		{"k": "menu", "p": Vector3(3.35, 0, 1.75), "at": Vector3(X, 1.55, 1.9), "face": PI / 2, "i": "food"},
		{"k": "board", "p": Vector3(-3.6, 0, -0.5), "at": Vector3(-4.2, 2.3, -0.2), "face": -PI / 2, "i": "quest"}]


## 상차림: 그 고장 음식 셋과 마실 것 하나. 맛보면 맛 수첩에 적힌다(돈·효과 없음)
static var _menus := {}
static func menus() -> Dictionary:
	if _menus.is_empty(): _menus = JSON.parse_string(FileAccess.get_file_as_string("res://data/tavern_menu.json")).kinds
	return _menus


func _menu() -> void:
	var t: Dictionary = menus()[tk]
	if not GameState.saga.get("tastes") is Dictionary: GameState.saga["tastes"] = {}
	var got: Dictionary = GameState.saga.tastes
	var shade := _shade()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	shade.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if nar else 12)
	p.add_child(v)
	var all := 0
	for k in menus(): all += (menus()[k].menu as Array).size()
	v.add_child(_text(str(t.name.get(L.lang, t.name.en)) + "   ·   " + L.t("RM_TASTES", {"n": got.size(), "all": all}), 20 if nar else 24, true))
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 8 if nar else 14)
	v.add_child(g)
	for m: Dictionary in t.menu:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(170 if nar else 250, 0)
		c.add_theme_constant_override("separation", 4 if nar else 8)
		g.add_child(c)
		var pic := TextureRect.new()
		var ap := "res://assets/ui/dish/%s.webp" % m.id
		pic.texture = load(ap) if ResourceLoader.exists(ap) else UISkin.icon("food" if m.k == "food" else "flask")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(0, 62 if nar else 130)
		c.add_child(pic)
		c.add_child(_text(str(m.name.get(L.lang, m.name.en)), 17 if nar else 21, true))
		var ln := _text(str(m.line.get(L.lang, m.line.en)), 14 if nar else 16, false)
		ln.custom_minimum_size = Vector2(170 if nar else 250, 58 if nar else 74)
		c.add_child(ln)
		var b := UISkin.button(L.t("RM_TASTED") if got.has(m.id) else L.t("RM_TASTE"), "paper" if got.has(m.id) else "gold", Vector2(150, 52))
		b.pressed.connect(func():
			var fresh: bool = not got.has(m.id)
			got[m.id] = GameState.day
			if fresh: GameState.save_game()
			shade.queue_free()
			man.play("drink" if m.k == "drink" else "pickup", 0.3)
			_say(str(m.line.get(L.lang, m.line.en))))
		c.add_child(b)
	# 맛 수첩은 그대로. 이 주점의 실제 조리법 의뢰와 생활 화면으로 이어 준다.
	var qid := "q_tavern_%s_recipe" % pid
	var q: Dictionary = GameState.Quests.by_id(qid)
	var actions := HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	v.add_child(actions)
	if not q.is_empty() and str(q.get("portId", "")) == pid and GameState.quest_visible(q) == "":
		var lesson := UISkin.button(L.t("RM_RECIPE_LESSON"), "gold", Vector2(170, 52))
		lesson.pressed.connect(func(): shade.queue_free(); act.emit("recipe:" + qid))
		actions.add_child(lesson)
	elif q.is_empty():
		v.add_child(_text(L.t("RM_RECIPE_UNAVAILABLE"), 14 if nar else 16, false))
	for pair in [["RM_COOK", "cook"], ["RM_WORKSHOP", "workshop"]]:
		var go := UISkin.button(L.t(pair[0]), "gold", Vector2(150, 52))
		var action: String = pair[1]
		go.pressed.connect(func(): shade.queue_free(); act.emit(action))
		actions.add_child(go)
	var close_menu := UISkin.button(L.t("CLOSE"), "paper", Vector2(110, 52))
	close_menu.pressed.connect(shade.queue_free)
	actions.add_child(close_menu)
	_center(p)


func _text(s: String, px: int, head: bool) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06) if head else Color(0.36, 0.25, 0.14))
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	return l


func _shade() -> ColorRect:
	var s := ColorRect.new()
	s.color = Color(0, 0, 0, 0.55)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: s.queue_free())
	add_child(s)
	return s


func _center(p: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(p): return
	p.reset_size()
	p.position = (size - p.size) * 0.5


## ---------- 꾸미기 ----------
var strip: Control
var part := "wall"
func _edit() -> void:
	if is_instance_valid(strip): strip.queue_free()
	for s in spots: s.b.visible = false
	strip = PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UISkin.card(true))
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_left = 8
	strip.offset_right = -8
	strip.offset_top = -(150 if nar else 200)
	strip.offset_bottom = -6
	add_child(strip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	strip.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for k in ["house", "facility", "wall", "shelf", "table"]:
		var b := UISkin.button(L.t("HM_T_" + k.to_upper()), "gold" if k == part else "paper", Vector2(96 if nar else 124, 44 if nar else 50))
		b.pressed.connect(func():
			part = k
			_edit())
		row.add_child(b)
	var used := (home.get("decor", []) as Array).size()
	var info := _text(L.t("HM_COUNT", {"n": used, "all": Homes.decor_slots(home), "f": (home.facilities as Dictionary).size(), "fs": int(Homes.type(str(home.type)).slots)}) + "  ·  " + _commas(GameState.coins), 15 if nar else 18, false)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(info)
	var done := UISkin.button(L.t("HM_DONE"), "gold", Vector2(100, 44 if nar else 50))
	done.pressed.connect(func():
		strip.queue_free()
		strip = null
		for s in spots: s.b.visible = true)
	row.add_child(done)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	sc.add_child(g)
	match part:
		"house":
			for t in Homes.data().types:
				var why := Homes.buy_block(pid, str(t.id))
				_chip(g, Homes.label(str(t.id), region), str(t.summary) if why.is_empty() else L.t(why[0], why[1]), _commas(Homes.cost(pid, str(t.id))), why.is_empty(), str(home.type) == str(t.id), null, func(): return Homes.buy(pid, str(t.id)))
		"facility":
			for f in Homes.data().facilities:
				var lv2 := int(home.facilities.get(f.id, 0))
				var why := Homes.install_block(pid, str(f.id))
				_chip(g, str(f.name) + (" " + "★".repeat(lv2) if lv2 > 0 else ""), (str(f.tiers[lv2]) + " · " + str(f.summary)) if why.is_empty() else L.t(why[0], why[1]), _commas(int(f.price) * (lv2 + 1)) if lv2 < 3 else "", why.is_empty(), lv2 > 0, null, func(): return Homes.install(pid, str(f.id)))
		_:
			var l: Array = Homes.data().decor.filter(func(d): return str(d.spot) == part or (part == "shelf" and str(d.spot) == "ceiling"))
			l.sort_custom(func(a, b): return int(Homes.unlocked(a)) > int(Homes.unlocked(b)))
			for d in l:
				var ok := Homes.unlocked(d)
				var on: bool = (home.decor as Array).has(str(d.id))
				_chip(g, str(d.name), str(d.summary) if ok else _need(d), "", ok, on, art(d) if ok else null, func(): return Homes.toggle(pid, str(d.id)))


func _need(d: Dictionary) -> String:   # 어떻게 얻는지 한 줄
	var n: Dictionary = d.get("need", {})
	if n.has("field"): return L.t("HM_N_FIELD", {"f": L.t("FIELD_" + str(n.field).to_upper()), "n": int(n.count), "have": Homes.field_count(str(n.field))})
	if n.has("boss"): return L.t("HM_N_BOSS")
	if n.has("quest"): return L.t("HM_N_QUEST")
	return L.t("HM_N_CARD")


func _chip(g: Control, head: String, body: String, price: String, ok: bool, on: bool, tx: Texture2D, f: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(196 if nar else 250, 78 if nar else 118)
	for q in [["normal", false], ["hover", false], ["pressed", true], ["disabled", false], ["focus", false]]: b.add_theme_stylebox_override(q[0], UISkin.flat(Color(0.96, 0.89, 0.72) if on else (Color(0.90, 0.80, 0.60) if ok else Color(0.70, 0.63, 0.52)), Color(0.72, 0.50, 0.18) if on else Color(0.45, 0.30, 0.16), q[1]))
	g.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if tx:
		var r := TextureRect.new()
		r.texture = tx
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.custom_minimum_size = Vector2(48 if nar else 72, 0)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t1 := _text(("★ " if on else "") + head + ("  " + price if price != "" else ""), 15 if nar else 18, true)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t1.autowrap_mode = TextServer.AUTOWRAP_OFF
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t1)
	var t2 := _text(body, 13 if nar else 15, false)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t2.clip_text = true
	v.add_child(t2)
	b.pressed.connect(func():
		var r: Array = f.call()
		_say(L.t(r[0], r[1]))
		Sfx.play("paper")
		_rebuild())


func _commas(n: int) -> String:
	var s := str(n)
	var o := ""
	for i in s.length(): o += s[i] + ("," if (s.length() - i - 1) % 3 == 0 and i < s.length() - 1 else "")
	return o


func _rebuild() -> void:   # 방을 새 모습으로 다시 짓는다. 선장은 서 있던 자리 그대로
	var at: Vector3 = man.position
	var ed := is_instance_valid(strip)
	var say: Array = get_children().filter(func(c): return c.has_meta("say"))
	for c in get_children():
		if not say.has(c) and c is Control: c.queue_free()
	solid = []; fires = []; folk = []; spots = []
	man = null
	_setup()
	_stage()
	_shell()
	_home()
	_captain()
	man.position = _clear(at)
	goal = man.position
	_frame()
	for c in say: move_child(c, -1)
	if ed: _edit()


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
	if is_instance_valid(pad): pad.queue_free()
	pad = load("res://scripts/play_pad.gd").new()
	pad.look_drag = false
	add_child(pad)
	var ttl := PanelContainer.new()
	ttl.add_theme_stylebox_override("panel", UISkin.plate(true))
	ttl.position = Vector2(14, 12)
	add_child(ttl)
	var lb := Label.new()
	lb.text = (Homes.label(str(home.get("type", "father")), region) + ("" if Homes.full_sets(home).is_empty() else " · " + str(Homes.full_sets(home)[-1]))) if kind == "home" else GameState.port_name(pid) + " " + str(menus()[tk].name.get(L.lang, menus()[tk].name.en))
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
	if kind == "home":
		var ed := UISkin.button(L.t("HM_EDIT"), "gold", Vector2(130, 54))
		ed.anchor_left = 1.0
		ed.anchor_right = 1.0
		ed.offset_left = -274
		ed.offset_right = -144
		ed.offset_top = 12
		ed.offset_bottom = 66
		ed.pressed.connect(_edit)
		add_child(ed)
	for s in spots:
		var b := UISkin.button(L.t("CAT_LIFE" if s.k == "home_hub" else "RM_" + str(s.k).to_upper()), "gold", Vector2(132, maxf(54.0, 44.0 * UISkin.menu_touch_ratio()) if s.k == "home_hub" else 54.0))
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
	if k == "home_hub" and kind == "home":
		_home_activity()
		return
	if k == "menu":
		_menu()
		return
	if k == "keeper" and kind == "tavern" and is_instance_valid(keeper):
		_keeper_open()
		return
	act.emit(k)


## Existing home facilities, not a new reward/inventory system.
var home_activity_overlay: ColorRect
func _home_activity() -> void:
	if kind != "home" or not Homes.owned(pid) or is_instance_valid(home_activity_overlay): return
	speed = 0.0
	walking = false
	waypoints.clear()
	goal = man.position
	var shade := ColorRect.new()
	home_activity_overlay = shade
	shade.color = Color(0.025, 0.035, 0.055, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	shade.add_child(p)
	var touch := UISkin.menu_touch_ratio() if nar else 1.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", ceili(6.0 * touch))
	p.add_child(col)
	var title := _text(L.t("CAT_LIFE"), ceili((20.0 if nar else 26.0) * touch), true)
	col.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", ceili(8.0 * touch))
	grid.add_theme_constant_override("v_separation", ceili(6.0 * touch))
	col.add_child(grid)
	# Installed cooking and workshop facilities lead to existing eligible recipes.
	# The desk, journal, companion and item routes use the real existing records.
	var items := [
		["research", "KN_CARD", "book", true],
		["crew", "RM_CREW", "crew", true],
		["cook", "RM_COOK", "food", int(home.get("facilities", {}).get("kitchen", 0)) > 0],
		["workshop", "LF_SHOP", "crate", int(home.get("facilities", {}).get("workbench", 0)) > 0],
		["inventory", "PI_TITLE", "personal_items", true],
		["decorate", "HM_EDIT", "port", true],
		["save", "RM_SAVE", "day", true],
		["close", "HM_DONE", "close", true]]
	for row in items:
		var enabled := bool(row[3])
		var button := UISkin.button(L.t(str(row[1])), "gold" if enabled else "paper", Vector2((210.0 if nar else 270.0) * touch, (44.0 if nar else 52.0) * touch))
		button.add_theme_font_size_override("font_size", ceili((16.0 if nar else 19.0) * touch))
		button.icon = UISkin.icon(str(row[2]))
		button.expand_icon = false
		button.add_theme_constant_override("icon_max_width", ceili(24.0 * touch))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.clip_text = true
		button.disabled = not enabled
		button.tooltip_text = L.t(str(row[1])) if enabled else L.t("HM_T_FACILITY") + " · " + L.t("HM_NONE")
		button.set_meta("home_activity", str(row[0]))
		button.pressed.connect(_home_activity_choose.bind(str(row[0])))
		grid.add_child(button)
	_center(p)

func _close_home_activity() -> bool:
	if not is_instance_valid(home_activity_overlay): return false
	home_activity_overlay.queue_free()
	home_activity_overlay = null
	return true

func _home_activity_choose(key: String) -> void:
	if kind != "home" or not Homes.owned(pid): return
	if key == "cook" and int(home.get("facilities", {}).get("kitchen", 0)) <= 0: return
	if key == "workshop" and int(home.get("facilities", {}).get("workbench", 0)) <= 0: return
	_close_home_activity()
	match key:
		"close": return
		"save":
			GameState.save_game()
			_say(L.t("RM_SAVED"))
		"decorate": _edit()
		"research", "crew", "cook", "workshop", "inventory": act.emit("home:" + key)

## Mirror save updates only the avatar; the actual house, furniture and position stay.
func refresh_captain_look() -> void:
	if kind != "home" or not is_instance_valid(man): return
	var at: Vector3 = man.position
	var yaw: float = man.rotation.y
	man.queue_free()
	_captain()
	man.position = at
	man.rotation.y = yaw
	goal = at
	after = ""
	waypoints.clear()
	walking = false
	speed = 0.0

## 실제 주점 주인장에게 걸어가면 방 안에서 말한다. 기존 말 배우기/상차림만 연결한다.
func _keeper_open() -> void:
	if is_instance_valid(keeper_overlay): return
	speed = 0.0
	walking = false
	waypoints.clear()
	goal = man.position
	pad.visible = false
	for s in spots: s.b.visible = false
	var p: Dictionary = GameState.port(pid)
	# 소문에는 실제 교역표의 보통 물품만. 후대 공방/브랜드 상품은 지역 소문에 섞지 않는다.
	var goods: Dictionary = GameState.data.get("Goods", {})
	var usual := func(g): return goods.has(str(g)) and str(goods[str(g)].get("resourceKind", "")) != "manufactured" and not str(g).begins_with("b_") and not str(g).begins_with("p_")
	var demands: Array = (p.get("demands", []) as Array).filter(usual)
	var products: Array = (p.get("produces", []) as Array).filter(usual)
	var info := L.t("RMK_NEWS_NONE")
	if not demands.is_empty():
		info = L.t("RMK_NEWS_WANT", {"good": GameState.good_name(str(demands[GameState.day % demands.size()]))})
	elif not products.is_empty():
		info = L.t("RMK_NEWS_MAKE", {"good": GameState.good_name(str(products[GameState.day % products.size()]))})
	keeper_lines = [
		["keeper", L.t("RMK_HELLO", {"port": GameState.port_name(pid)})],
		["hero", L.t("RMK_ASK")],
		["keeper", info],
		["keeper", L.t("RMK_SCHOLAR" if GameState.has_scholar(pid) else "RMK_NO_SCHOLAR")]
	]
	keeper_line = 0
	keeper_overlay = ColorRect.new()
	keeper_overlay.color = Color(0, 0, 0, 0.04)
	keeper_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	keeper_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(keeper_overlay)
	if bool(L._load_settings().get("reduced_motion", false)) or bool(L._load_settings().get("reduce_motion", false)): keeper_mix = 1.0
	var pbox := PanelContainer.new()
	pbox.anchor_left = 0.025 if nar else 0.09
	pbox.anchor_right = 0.975 if nar else 0.91
	pbox.anchor_top = 0.50 if nar else 0.62
	pbox.anchor_bottom = 0.975
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.17, 0.96)
	style.border_color = Color(0.77, 0.56, 0.28)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8 if nar else 15)
	pbox.add_theme_stylebox_override("panel", style)
	keeper_overlay.add_child(pbox)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4 if nar else 8)
	pbox.add_child(v)
	keeper_name = Label.new()
	keeper_name.add_theme_font_size_override("font_size", 22 if nar else 26)
	keeper_name.add_theme_color_override("font_color", Color(0.96, 0.77, 0.43))
	if L.title_font: keeper_name.add_theme_font_override("font", L.title_font)
	v.add_child(keeper_name)
	keeper_body = RichTextLabel.new()
	keeper_body.bbcode_enabled = false
	keeper_body.fit_content = false
	keeper_body.scroll_active = true
	keeper_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	keeper_body.add_theme_color_override("default_color", Color(0.98, 0.95, 0.86))
	keeper_body.add_theme_font_size_override("normal_font_size", 21 if nar else 24)
	keeper_body.mouse_filter = Control.MOUSE_FILTER_STOP
	v.add_child(keeper_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	keeper_next = _keeper_button(row, "QS_GO", "gold", _keeper_advance)
	keeper_options = [
		_keeper_button(row, "RMK_LOCAL_TALK", "gold", func():
			close_conversation()
			act.emit("keeper")),
		_keeper_button(row, "RM_MENU", "ink", func():
			close_conversation()
			_menu())
	]
	_keeper_button(row, "CLOSE", "paper", func(): close_conversation())
	_keeper_pose()
	_keeper_show()
	Sfx.play("paper", -10.0)


func _keeper_button(row: HBoxContainer, key: String, style: String, task: Callable) -> Button:
	var sz := get_viewport_rect().size
	var px := Vector2(DisplayServer.window_get_size())
	var ratio := minf(px.x / maxf(sz.x, 1.0), px.y / maxf(sz.y, 1.0))
	var h := maxf(54.0, ceilf(44.0 / maxf(ratio, 0.4))) if nar else 56.0
	var b := UISkin.button(L.t(key), style, Vector2(0, h))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 19 if nar else 20)
	b.pressed.connect(task)
	row.add_child(b)
	return b


func _keeper_pose() -> void:
	# 같은 방의 실제 캐릭터 두 명. 기존 Human 몸짓·눈길 층을 써서 서로를 본다.
	var d: Vector3 = keeper.position - man.position
	man.rotation.y = atan2(d.x, d.z)
	keeper.rotation.y = atan2(-d.x, -d.z)
	if man.body:
		man.body.friend = keeper
		man.body.gaze = keeper.global_transform * Vector3(0, 1.55, 0)
		man.body.glance = man.body.clock + 30.0
	if keeper.body:
		keeper.body.friend = man
		keeper.body.gaze = man.global_transform * Vector3(0, 1.55, 0)
		keeper.body.glance = keeper.body.clock + 30.0


func _keeper_show() -> void:
	var speaker := str(keeper_lines[keeper_line][0])
	keeper_name.text = L.t("RM_KEEPER" if speaker == "keeper" else "RMK_CAPTAIN")
	keeper_body.text = str(keeper_lines[keeper_line][1])
	keeper_body.scroll_to_line(0)
	keeper_chars = 0.0
	keeper_motion = 2.5
	keeper_body.visible_characters = 0
	keeper_next.visible = true
	for b in keeper_options: b.visible = false
	man.play("talk" if speaker == "hero" else "idle", 0.32)
	keeper.play("talk" if speaker == "keeper" else "idle", 0.32)
	if bool(L._load_settings().get("reduced_motion", false)) or bool(L._load_settings().get("reduce_motion", false)):
		_keeper_fill()


func _keeper_fill() -> void:
	keeper_chars = float(keeper_body.get_total_character_count())
	keeper_body.visible_characters = -1
	keeper_next.visible = keeper_line < keeper_lines.size() - 1
	for b in keeper_options: b.visible = not keeper_next.visible


func _keeper_advance() -> void:
	if not is_instance_valid(keeper_overlay): return
	if keeper_body.visible_characters != -1:
		_keeper_fill()
		return
	if keeper_line + 1 < keeper_lines.size():
		keeper_line += 1
		_keeper_show()


func _keeper_tick(d: float) -> void:
	_keeper_pose()
	if keeper_motion > 0.0:
		keeper_motion -= d
		if keeper_motion <= 0.0:
			man.play("idle", 0.4)
			keeper.play("idle", 0.4)
	if keeper_body.visible_characters != -1:
		keeper_chars += d * 42.0
		if keeper_chars >= keeper_body.get_total_character_count(): _keeper_fill()
		else: keeper_body.visible_characters = int(keeper_chars)


func close_conversation() -> bool:
	if _close_home_activity(): return true
	if not is_instance_valid(keeper_overlay): return false
	keeper_overlay.queue_free()
	keeper_overlay = null
	if bool(L._load_settings().get("reduced_motion", false)) or bool(L._load_settings().get("reduce_motion", false)): keeper_mix = 0.0
	keeper_options.clear()
	if is_instance_valid(keeper):
		for h in [man, keeper]:
			if h.body:
				h.body.friend = null
				h.body.gaze = Vector3.INF
				h.body.glance = 0.0
			h.play("idle", 0.35)
		for f in folk:
			if f[0] == keeper: f[2] = 2.0
	for s in spots: s.b.visible = true
	return true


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
	p.set_meta("say", true)
	p.position = Vector2((size.x - p.size.x) * 0.5, 84)
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


var _tap := Vector2.ZERO
var _tap_t := 0.0
func _gui_input(e: InputEvent) -> void:
	if is_instance_valid(keeper_overlay): return
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT): return
	if e.pressed:
		_tap = e.position
		_tap_t = t
		return
	if t - _tap_t > 0.35 or _tap.distance_to(e.position) > 16.0: return   # 스틱을 미는 손은 걸을 곳을 누른 것이 아니다
	var k := Vector2(vp.size) / size
	var o := cam.project_ray_origin(e.position * k)
	var n := cam.project_ray_normal(e.position * k)
	if n.y > -0.05: return
	var p := o + n * (-o.y / n.y)
	_walk_to(_clear(Vector3(clampf(p.x, -X + 0.3, X - 0.3), 0, clampf(p.z, -Z + 0.3, Z - 0.2))), "")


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
	if absf(p.x) > X - 0.3 or p.z < -Z + 0.3 or p.z > Z - 0.2:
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

## 스틱·글쇠로 걷기(오너 2026-12-27 22:36). 벽과 가구는 미끄러지듯 비켜 간다
var pad: Control
func _covered() -> bool:   # 고르기 창이 덮었나
	if is_instance_valid(strip) or not is_visible_in_tree() or vp.render_target_update_mode == SubViewport.UPDATE_DISABLED: return true
	return get_children().any(func(c): return c is ColorRect and c.visible)

func _stroll(mv: Vector2, d: float) -> void:
	waypoints.clear()
	after = ""
	var f := -cam.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var dir := (f * mv.y + Vector3(-f.z, 0, f.x) * mv.x)
	var yaw := atan2(dir.x, dir.z)
	man.rotation.y = lerp_angle(man.rotation.y, yaw, 1.0 - exp(-d * 14.0))
	speed = move_toward(speed, lerpf(0.9, 2.1, mv.length()), d * 11.0)
	var step := dir.normalized() * speed * d
	var from: Vector3 = man.position
	for q in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		if _walk_point_clear(man.position + q):
			man.position += q
			break
	goal = man.position
	var real: float = from.distance_to(man.position) / maxf(d, 0.001)
	if real > 0.25: GaitSync.travel(man, man.position - from, d, speed)
	elif man._state != "idle": man.play("idle", 0.3)
	walking = true

var walking := false
## 누른 곳까지 걷기: 모퉁이마다 멈칫하던 것을 없앴다. 남은 길 전체를 보고 속도를 정하고, 다음 모퉁이가 보이면 미리 돈다
func _follow(d: float) -> void:
	while not waypoints.is_empty() and (man.position.distance_to(goal) < 0.5 and _walk_segment_clear(man.position, waypoints[0], 0.26)): goal = waypoints.pop_front()
	var to: Vector3 = goal - man.position
	to.y = 0
	var dist := to.length()
	var rest := dist
	var at := goal
	for w in waypoints:
		rest += at.distance_to(w)
		at = w
	if dist > 0.03:
		var off := absf(wrapf(atan2(to.x, to.z) - man.rotation.y, -PI, PI))
		man.rotation.y = lerp_angle(man.rotation.y, atan2(to.x, to.z), 1.0 - exp(-d * 11.0))
		var want := minf(1.9, 0.55 + sqrt(rest) * 1.3) * clampf(1.25 - off * 0.7, 0.15, 1.0)   # 크게 돌 때는 먼저 몸을 돌리고 걷는다
		speed = move_toward(speed, want, d * 8.0)
		var next: Vector3 = man.position + to.normalized() * minf(speed * d, dist)
		if _walk_segment_clear(man.position, next, 0.26):
			var from: Vector3 = man.position
			man.position = next
			GaitSync.travel(man, man.position - from, d, speed)
			walking = true
			return
		waypoints.clear()   # 뜻밖에 막히면 도착한 것으로 치지 않는다
		after = ""
		goal = man.position
	elif not waypoints.is_empty():
		goal = waypoints.pop_front()
		return
	if walking or after != "":
		walking = false
		speed = 0.0
		man.play("idle", 0.45)
		man.anim.speed_scale = 1.0
		if dist <= 0.03: _arrive()


func _process(d: float) -> void:
	if man == null: return
	t += d
	for f in fires:
		var k := 0.86 + 0.10 * sin(t * 9.0 + f[2]) + 0.06 * sin(t * 23.0 + f[2] * 3.0)
		f[0].light_energy = f[1] * k
		f[3].scale = Vector3(1.0, 0.9 + 0.2 * k, 1.0)
	for f in folk:
		if is_instance_valid(keeper_overlay) and f[0] == keeper: continue
		f[2] -= d
		if f[2] <= 0.0:
			f[0].play([f[1], "idle", "idle_b", f[1]][randi() % 4], 0.7)
			f[2] = randf_range(4.0, 9.0)
	d = minf(d, 0.05)
	pad.visible = not _covered()
	var mv: Vector2 = pad.move if pad.visible else Vector2.ZERO
	if is_instance_valid(keeper_overlay): _keeper_tick(d)
	elif mv.length() > 0.05: _stroll(mv, d)
	else: _follow(d)
	_aim(1.0 - exp(-d * 2.5))
	var k2 := size / Vector2(vp.size)
	for s in spots:
		var p := cam.unproject_position(s.at) * k2
		var b: Button = s.b
		b.position = Vector2(clampf(p.x - b.size.x * 0.5, 8, size.x - b.size.x - 8), clampf(p.y - b.size.y * 0.5, 76, size.y - b.size.y - 10))
	# On landscape phones the wider localized diary button can cover the
	# mirror's projected target. Keep both targets full-size and stack only
	# this conflicting pair; unrelated spots and desktop positions stay.
	if size.y < 480.0 and kind == "home":
		var mirror: Button
		var diary: Button
		for s in spots:
			if s.k == "look": mirror = s.b
			elif s.k == "home_hub": diary = s.b
		if is_instance_valid(mirror) and is_instance_valid(diary):
			var mrect := Rect2(mirror.position, mirror.size)
			var drect := Rect2(diary.position, diary.size)
			if mrect.grow(8.0).intersects(drect):
				var below := mrect.end.y + 8.0
				if below + diary.size.y <= size.y - 10.0:
					diary.position.y = below
				elif mrect.position.y - diary.size.y - 8.0 >= 76.0:
					diary.position.y = mrect.position.y - diary.size.y - 8.0
