extends Node3D
## 탐험 지형(눈높이). 장소(data/explore.json)와 항구의 지형·식생(port_land)으로 숲·풀밭·바위·개울·소품을 규칙으로 짓는다.
## 화면만 만든다: 보상·카드·날짜 계산은 여기서 하지 않는다(원본 규칙 이식은 따로).
const Explore = preload("res://scripts/explore.gd")
const Land = preload("res://scripts/port_land.gd")
const Arch = preload("res://scripts/port_arch.gd")
const HALF := 90.0
const STREAM_HALF := 4.2
const STREAM_LEVEL := 6.15
var tidal_flat := false
var tidal_water: MeshInstance3D
var tidal_marker: MeshInstance3D
var hunt_wading := false   # 사냥터만 얕은 자갈 바닥. 탐험·전투 지형은 그대로.
var nz := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var sp: Dictionary
var theme := "bot"
var low := false
var relief := 1.0
var route_seed := 0
var trail := -1   # 사냥터와 갯벌은 기존 길 유지
var grass_mat: ShaderMaterial
var glade := Vector3.INF   # 싸움터: 밟혀 드러난 풀밭(가운데는 비우고 가장자리로 갈수록 우거진다)
var wild: Node3D   # 살아 있는 배경(scripts/wild_life.gd)


func path_x(z: float) -> float:
	match trail:
		0: return sin(z * 0.056 + 0.5) * 8.0
		1: return sin(z * 0.032) * 4.0 - sin(z * 0.1) * 1.6
		2: return -sin(z * 0.061) * 6.5 + cos(z * 0.12) * 1.4
		3: return sin(z * 0.038 - 0.7) * 10.0
	return sin(z * 0.045) * 7.0 + sin(z * 0.11 + 1.0) * 2.2


func stream_x(z: float) -> float:
	if trail == 0 or trail == 2: return path_x(z) - 15.0 + sin(z * 0.09) * 3.0
	return path_x(z) + 15.0 + sin(z * 0.07) * 5.0


func ground(x: float, z: float) -> float:
	var d := absf(x - path_x(z))
	var h := nz.get_noise_2d(x, z) * 5.0 * relief + nz.get_noise_2d(x * 5.0, z * 5.0) * 0.7
	h += smoothstep(14.0, 70.0, d) * (6.0 + 9.0 * relief) * (0.6 + 0.6 * nz.get_noise_2d(x * 0.6 + 90.0, z * 0.6))
	h = lerpf(nz.get_noise_2d(0.0, z) * 3.0 * relief + 3.0, h + 3.4, smoothstep(1.2, 9.0, d))   # 길은 고르게
	# 길과 전투 공간 밖에서만 절벽, 단구, 모래 능선을 만든다.
	if d > 10.0:
		match trail:
			1: h += smoothstep(10.0, 21.0, d) * (10.0 + 4.0 * sin(z * 0.13)) * relief
			2: h += (smoothstep(11.0, 16.0, d) + smoothstep(23.0, 30.0, d)) * 4.0
			3: h += smoothstep(10.0, 25.0, d) * (3.0 + 3.0 * sin(x * 0.21 + z * 0.1))
	if has_stream():
		var s := absf(x - stream_x(z))
		h = minf(h, 1.4 + smoothstep(1.6, 9.0, s) * 5.0) if s < 9.0 else h
		if hunt_wading:
			# 물 안쪽만 최대 38cm 깊이로 완만하게 잇는다. 모형·충돌체 없이 실제 지면을 함께 바꾼다.
			var bed := STREAM_LEVEL - 4.0 - (0.30 + 0.08 * (0.5 + 0.5 * sin(z * 0.1)))
			h = lerpf(h, maxf(h, bed), 1.0 - smoothstep(STREAM_HALF, 7.5, s))
	var y := h + 4.0
	if tidal_flat:
		var shore := path_x(z) - x
		# Only the seaward side of the existing path slopes into mudflat.
		var mud := 6.35 - clampf(shore - 3.0, 0.0, 40.0) * 0.065
		mud += 0.10 * nz.get_noise_2d(x * 1.8, z * 1.8)
		y = lerpf(y, mud, smoothstep(1.8, 4.2, shore))
	return y


func stream_depth(x: float, z: float) -> float:
	if not has_stream() or absf(x - stream_x(z)) > STREAM_HALF: return 0.0
	return maxf(0.0, STREAM_LEVEL - ground(x, z))


func has_stream() -> bool:
	return not tidal_flat and sp.veg not in ["desert"] and sp.form != "dune"


## find = 이번에 마주칠 카드(증거 소품을 여기에 맞춤)
func build(site: Dictionary, port_spec: Dictionary, is_low: bool, find := "") -> void:
	sp = port_spec
	tidal_flat = site.get("tidal_visual", false) == true
	if site.has("land"):   # 사냥터처럼 항구 풍경과 다른 땅
		sp = sp.duplicate()
		sp.merge(site.land, true)
	low = is_low
	rng.seed = route_seed if trail >= 0 else hash(str(site.name))
	nz.seed = rng.randi() % 9999
	nz.frequency = 0.013
	nz.fractal_octaves = 4
	relief = {"flat": 0.35, "dune": 0.8, "hills": 0.9, "ridge": 1.3, "alps": 1.7, "fjord": 1.6, "volcano": 1.3, "karst": 1.2, "mesa": 1.1, "table": 1.1}.get(sp.form, 1.0)
	theme = {"WHY_MIN": "min", "WHY_ZOO": "zoo", "WHY_BOT": "bot", "WHY_SITE": "site", "WHY_RELIC": "relic"}.get(Explore.kind(find if find != "" else str(site.pool[0]))[1], "camp")
	if trail >= 0:
		nz.frequency = [0.011, 0.016, 0.014, 0.009][trail]
		relief *= [0.65, 1.0, 0.85, 0.55][trail]
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/foliage.gdshader")
	leaves.set_shader_parameter("leaves", load("res://assets/env/leaves.png"))
	leaves.set_shader_parameter("alive", 1.0)
	leaves.set_shader_parameter("sway", 0.03)
	grass_mat = leaves.duplicate()
	grass_mat.set_shader_parameter("sway", 0.42)
	var gm := Land.terrain_mat(sp)
	gm.set_shader_parameter("snow", 999.0)
	gm.set_shader_parameter("road_layer", 10.0)
	gm.set_shader_parameter("near_detail", 1.0)
	_ground(gm)
	_forest(leaves)
	_undergrowth(grass_mat)
	_rocks(gm)
	_litter()
	if glade != Vector3.INF: _glade(gm)
	if not tidal_flat: _theme_props()
	_life()
	if tidal_flat: _build_tidal_shore()
	if has_stream():
		_stream()
	wild = load("res://scripts/wild_life.gd").new()
	wild.scene = self
	add_child(wild)


func _ground(gm: ShaderMaterial) -> void:
	var n := 90 if low else 200
	var veg: Dictionary = Land.VEG[sp.veg]
	var g0 := Color(veg.ground[0])
	var g1 := Color(veg.ground[1])
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			var x := lerpf(-HALF, HALF, float(i) / n)
			var z := lerpf(-150.0, 30.0, float(j) / n)
			var c := g0.lerp(g1, clampf(nz.get_noise_2d(x * 2.0, z * 2.0) + 0.5, 0, 1)).darkened(0.10)
			if tidal_flat:
				var shore := smoothstep(2.0, 6.0, path_x(z) - x)
				c = c.lerp(Color("9a8366").lerp(Color("6c5d4b"), clampf(nz.get_noise_2d(x * 3.0, z * 3.0) + 0.5, 0, 1)), shore)
			c.a = clampf(1.15 - absf(x - path_x(z)) / 2.1 + nz.get_noise_2d(x * 14.0, z * 14.0) * 0.5, 0.0, 1.0)
			s.set_color(c)
			s.add_vertex(Vector3(x, ground(x, z), z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				s.add_index(k)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = gm
	add_child(mi)


func _scatter(n: int, dmin: float, dmax: float, zfar: float, pw := 1.0) -> Array:
	var out: Array = []
	for i in n:
		var z := 22.0 - (22.0 - zfar) * rng.randf()
		var d := dmin + (dmax - dmin) * pow(rng.randf(), pw)
		var x := path_x(z) + d * (1.0 if rng.randf() < 0.5 else -1.0)
		if tidal_flat and x < path_x(z) - 2.0: continue
		if absf(x) > HALF - 2.0 or (has_stream() and absf(x - stream_x(z)) < 2.6):
			continue
		if glade != Vector3.INF:
			var gd := Vector2(x - glade.x, z - glade.z).length()
			if gd < 7.5 and rng.randf() > smoothstep(3.0, 9.5, gd): continue
		out.append(Vector3(x, ground(x, z), z))
	return out


func _put(mesh: Mesh, pts: Array, smin: float, smax: float, mat: Material, shadow := true, tilt := 0.0) -> void:
	var xf: Array = []
	var tint: Array = []
	for p: Vector3 in pts:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		xf.append(Transform3D(b * Basis.from_scale(Vector3(1, rng.randf_range(0.85, 1.2), 1) * rng.randf_range(smin, smax)), p))
		var t := rng.randf_range(0.70, 1.0)
		tint.append(Color(t * rng.randf_range(0.88, 1.0), t, t * rng.randf_range(0.78, 0.95)))
	Land.multi(self, mesh, xf, tint, mat, shadow)


## 실물 스캔 나무(tools/photo_plants.py): 원래 나무 이름 → [판 이름, 키 배율 최소·최대, 가로 배율]
const PHOTO := {"round": [["broad", 1.5, 2.5, 1.0], ["grand", 0.55, 0.85, 1.0]], "birch": [["broad", 1.3, 2.0, 0.72]], "pine": [["fir2", 1.4, 2.3, 1.0]], "spruce": [["fir", 1.2, 2.3, 1.0], ["fir2", 1.1, 2.0, 1.0]],
	"cypress": [["fir2", 1.3, 1.9, 0.42]], "umbrella": [["grand", 0.45, 0.65, 0.95]], "olive": [["island", 0.9, 1.4, 1.0], ["island2", 1.0, 1.5, 1.0]], "acacia": [["thorn", 1.2, 2.0, 1.25]], "gum": [["grand", 0.7, 1.1, 0.8], ["broad", 2.0, 3.0, 0.8]], "jungle": [["grand", 0.8, 1.3, 1.0], ["broad", 2.0, 3.0, 1.0]]}
static var _photo: Dictionary = {}
var photo_mats: Array = []

func _photo_tree(name: String, pts: Array, lo: float, hi: float, wide: float) -> bool:
	if not ResourceLoader.exists("res://assets/wild/tree_%s.webp" % name):
		return false
	pts = pts.filter(func(p): return absf(p.x - path_x(p.z)) >= 5.0 + photo_size(name) * lo * 0.22)   # 길 위로 잎이 덮치지 않게
	photo_put(self, name, pts, lo, hi, wide, rng)
	return true


static func photo_size(name: String) -> float:
	if _photo.is_empty():
		_photo = JSON.parse_string(FileAccess.get_file_as_string("res://assets/wild/trees.json"))
	return float(_photo[name].size)


static func photo_put(on: Node3D, name: String, pts: Array, lo: float, hi: float, wide: float, rg: RandomNumberGenerator) -> void:
	if pts.is_empty():
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/photo_tree.gdshader")
	m.set_shader_parameter("tex", load("res://assets/wild/tree_%s.webp" % name))
	m.set_shader_parameter("nrm", load("res://assets/wild/tree_%s_n.webp" % name))
	m.set_shader_parameter("size", photo_size(name))
	m.set_shader_parameter("alive", 1.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xf: Array = []
	var tint: Array = []
	for p: Vector3 in pts:
		var k := rg.randf_range(lo, hi)
		xf.append(Transform3D(Basis(Vector3.UP, rg.randf() * TAU) * Basis.from_scale(Vector3(k * wide * rg.randf_range(0.9, 1.12), k, k)), p))
		var t := rg.randf_range(0.82, 1.06)
		tint.append(Color(t * rg.randf_range(0.94, 1.05), t, t * rg.randf_range(0.86, 1.0)))
	Land.multi(on, q, xf, tint, m)
	(on.get_child(on.get_child_count() - 1) as GeometryInstance3D).extra_cull_margin = photo_size(name) * hi   # 판이 셰이더에서 커지므로


## 실물 스캔 풀·바위. 모양 여러 가지를 골고루 흩는다
func _wild(name: String, pts: Array, lo: float, hi: float, leafy := true, shadow := false, tilt := 0.06, col := Color.WHITE, sink := 0.0) -> bool:
	var path := "res://assets/wild/%s.glb" % name
	if pts.is_empty() or not ResourceLoader.exists(path):
		return false
	var src: Node = (load(path) as PackedScene).instantiate()
	var ms := src.find_children("*", "MeshInstance3D", true, false)
	for i in ms.size():
		var mesh: Mesh = (ms[i] as MeshInstance3D).mesh
		var sm := mesh.surface_get_material(0) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/photo_leaf.gdshader")
		m.set_shader_parameter("tex", sm.albedo_texture)
		m.set_shader_parameter("nrm", sm.normal_texture)
		m.set_shader_parameter("leaf", 1.0 if leafy else 0.0)
		m.set_shader_parameter("sway", 0.30)
		m.set_shader_parameter("alive", 1.0)
		if leafy:
			photo_mats.append(m)
		var xf: Array = []
		var tint: Array = []
		for j in range(i, pts.size(), ms.size()):
			var t := rng.randf_range(0.82, 1.08)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt)) * Basis.from_scale(Vector3.ONE * rng.randf_range(lo, hi)), pts[j] - Vector3(0, sink, 0)))
			tint.append(Color(col.r * t, col.g * t, col.b * t))
		Land.multi(self, mesh, xf, tint, m, shadow)
	src.free()
	return true


func _forest(leaves: ShaderMaterial) -> void:
	var veg: Dictionary = Land.VEG[sp.veg]
	var dense: float = clampf(float(veg.dense), 0.25, 1.7)
	if trail >= 0: dense *= [1.0, 0.32, 0.58, 0.18][trail]
	var total := 0.0
	for e in veg.trees:
		total += float(e[1])
	for e in veg.trees:
		var kind := "oak" if str(e[0]) == "round" else str(e[0])
		if PHOTO.has(str(e[0])):
			var all_ok := true
			var list: Array = PHOTO[str(e[0])]
			for f in list:
				all_ok = _photo_tree(f[0], _scatter(int((90 if low else 210) * dense * float(e[1]) / total / list.size()), 6.0, 78.0, -148.0, 0.8), f[1], f[2], f[3]) and all_ok
			if all_ok:
				continue
		for v in 1 if low else 2:   # 같은 나무도 두 가지 모양
			var n := int((70 if low else 210) * dense * float(e[1]) / total / (1 if low else 2))
			_put(Land.tree(kind, rng), _scatter(n, 5.5, 75.0, -148.0, 0.8), 0.9, 1.75, leaves, true, 0.04)


func _undergrowth(leaves: ShaderMaterial) -> void:
	var veg: Dictionary = Land.VEG[sp.veg]
	var k := 0.35 if low else 1.0
	if low and load("res://scripts/quiet.gd").gfx() == "minimum": k = 0.14
	var dry := 0.25 if sp.veg == "desert" else 1.0
	_put(_grass_mesh(), _scatter(int(9500 * k * dry), 0.95, 16.0, -70.0, 1.4), 0.28, 0.95, leaves, false, 0.15)
	_put(_grass_mesh(), _scatter(int(4500 * k * dry), 8.0, 50.0, -140.0), 0.6, 1.3, leaves, false, 0.15)
	_put(Land.tree("herb", rng), _scatter(int(1500 * k * dry), 1.4, 24.0, -90.0), 0.6, 1.3, leaves, false, 0.12)
	for e: String in veg.low:
		if e == "grass":
			continue
		_put(Land.tree(e, rng), _scatter(int((90 if ResourceLoader.exists("res://assets/wild/bush.glb") else 420) * k * dry), 6.0, 40.0, -120.0), 0.5, 1.2, leaves, false, 0.1)
	if sp.veg in ["jungle", "bamboo", "palm", "temperate", "boreal"]:
		_put(Land.tree("fern", rng), _scatter(int(900 * k), 1.9, 22.0, -110.0), 0.35, 1.0, leaves, false, 0.1)
	# 실물 스캔 식물: 눈에 가까운 길가부터
	if sp.veg != "desert":
		var wet: bool = sp.veg in ["jungle", "bamboo", "palm", "temperate", "boreal", "eastasia"]
		_wild("tuft", _scatter(int(1500 * k), 0.9, 9.0, -46.0, 1.5), 0.9, 1.7)
		_wild("weed", _scatter(int(260 * k), 1.1, 9.0, -44.0, 1.2), 1.0, 1.8)
		_wild("bush", _scatter(int(190 * k), 2.6, 34.0, -110.0), 0.6, 1.25, true, not low)
		_wild("celandine" if wet else "blossom", _scatter(int(260 * k), 1.0, 8.0, -40.0, 1.2), 1.1, 1.9)
		if wet:
			_wild("fern", _scatter(int(420 * k), 1.6, 20.0, -90.0), 0.7, 1.5)
			_wild("nettle", _scatter(int(120 * k), 1.6, 10.0, -50.0), 3.0, 5.0)
	# 들꽃: 무리 지어
	if sp.veg != "desert":
		var cols: Array = {"heath": ["a05a9a", "c98ac0"], "med": ["8a6ac8", "e8c84a", "d8543a"], "boreal": ["e8e4f0", "7a8ad0"], "jungle": ["e8623a", "f0b0d0"], "savanna": ["e8c030", "e88a3a"]}.get(sp.veg, ["f2f0e4", "e8c84a", "9a7ad0"])
		for c: String in cols:
			var pts: Array = []
			for q in _scatter(10 if low else 26, 1.8, 14.0, -80.0):
				for i in 14:
					var p := (q as Vector3) + Vector3(rng.randfn(0, 1.1), 0, rng.randfn(0, 1.1))
					if absf(p.x - path_x(p.z)) > 1.6:
						p.y = ground(p.x, p.z)
						pts.append(p)
			_put(_flower_mesh(Color(c)), pts, 0.95, 1.6, _vc(), false, 0.2)


func _vc(rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _grass_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := PI * i / 3.0 + rng.randf() * 0.4
		Land.card(s, Vector3(0, 0.36, 0), Vector3(cos(a), 0, sin(a)) * 0.55, Vector3(rng.randf_range(-0.1, 0.1), 0.40, rng.randf_range(-0.1, 0.1)), 7, Vector3(0, -2.5, 0), Color(0.92, 1, 0.86), 1.0)
	return s.commit()


func _flower_mesh(col: Color) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	Arch.beam(s, Vector3.ZERO, Vector3(0.03, 0.34, 0.02), 0.012, 0.012, Color("5c7a38"))
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0.25, sin(a)) * 0.055
		var t := Vector3(-sin(a), 0, cos(a)) * 0.026
		var o := Vector3(0.03, 0.34, 0.02)
		Arch.quad(s, o + d + t * 0.6, o + d - t * 0.6, o + d * 0.4 - t, o + d * 0.4 + t, col.darkened(0.06 * (i % 3)))
	Arch.cyl(s, Vector3(0.03, 0.335, 0.02), 0.016, 0.006, 0.018, Color("d8a020"), 6)
	return s.commit()


func _rock_mesh(v: int, tall: float) -> ArrayMesh:
	var n3 := FastNoiseLite.new()
	n3.seed = v * 7 + nz.seed
	n3.frequency = 0.8
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	for j in 14:
		for i in n + 1:
			var a := TAU * (i % n) / n
			var ph := lerpf(-0.7, PI * 0.5, j / 13.0)
			var d := Vector3(cos(a) * cos(ph), sin(ph), sin(a) * cos(ph))
			var r := 1.0 + n3.get_noise_3dv(d * 1.5) * 0.55 + absf(n3.get_noise_3dv(d * 4.5)) * 0.22
			s.set_color(Color("5d6b38") * Color(1, 1, 1, 0))
			s.add_vertex(Vector3(d.x * r, d.y * r * tall, d.z * r))
	for j in 13:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
				s.add_index(k)
	s.generate_normals()
	return s.commit()


func _rocks(gm: ShaderMaterial) -> void:
	var many := 1.6 if sp.form in ["alps", "fjord", "karst", "mesa", "volcano"] else 0.8
	if trail >= 0: many *= [0.55, 1.0, 0.85, 0.38][trail]
	var wet: bool = sp.veg not in ["desert", "savanna", "med", "eucalypt"]   # 젖은 땅은 이끼 바위, 마른 땅은 민바위
	var big := _scatter(int((16 if low else 42) * many), 3.6, 60.0, -140.0)
	var done := _wild("mossrock", big, 0.55, 1.5, false, true, 0.12, Color.WHITE, 0.45) and _wild("mossrock2", _scatter(int((30 if low else 90) * many), 2.0, 30.0, -100.0), 0.45, 1.2, false, true, 0.12, Color.WHITE, 0.25) if wet else _wild("boulder", big, 0.4, 1.3, false, true, 0.1, Color.WHITE, 0.55) and _wild("mossrock2", _scatter(int((20 if low else 70) * many), 2.0, 30.0, -100.0), 0.4, 1.0, false, true, 0.1, Color(1.12, 1.0, 0.82), 0.25)
	if not done:
		for v in 3:
			_put(_rock_mesh(v, [0.65, 0.9, 1.3][v]), _scatter(int((14 if low else 34) * many), 3.6, 60.0, -140.0), 0.5, [1.4, 2.0, 3.2][v], gm, true, 0.25)
	_put(_rock_mesh(5, 0.6), _scatter(int((90 if low else 420) * many), 1.4, 16.0, -80.0), 0.06, 0.24, gm, false, 0.5)
	if has_stream():
		var pts: Array = []
		for i in 60 if low else 190:
			var z := rng.randf_range(-130, 24)
			var x := stream_x(z) + rng.randf_range(-3.6, 3.6)
			pts.append(Vector3(x, ground(x, z) - 0.05, z))
		_put(_rock_mesh(6, 0.55), pts, 0.15, 0.65, gm, true, 0.3)


## 싸움터 바닥: 밟혀 짧아진 풀이 얼룩지고, 가장자리엔 들꽃·바위·통나무가 둘러 마당처럼 보인다
func _glade(gm: ShaderMaterial) -> void:
	var ring := func(n: int, a: float, b: float, patch := 0.0) -> Array:
		var out: Array = []
		for i in n:
			var an := rng.randf() * TAU
			var r := a + (b - a) * sqrt(rng.randf())
			var x := glade.x + cos(an) * r
			var z := glade.z + sin(an) * r
			if tidal_flat and x < path_x(z) - 2.0: continue
			if patch > 0.0 and nz.get_noise_2d(x * 16.0 + 40.0, z * 16.0) < patch - 0.25: continue
			if has_stream() and absf(x - stream_x(z)) < 3.0: continue
			out.append(Vector3(x, ground(x, z), z))
		return out
	var k := 0.45 if low else 1.0
	if sp.veg != "desert":
		_put(_grass_mesh(), ring.call(int(2600 * k), 0.4, 10.5, 0.26), 0.07, 0.20, grass_mat, false, 0.3)
		_put(_grass_mesh(), ring.call(int(900 * k), 5.5, 12.5, 0.2), 0.18, 0.42, grass_mat, false, 0.2)
		_wild("tuft", ring.call(int(170 * k), 5.0, 11.5, 0.2), 0.45, 1.0)
		_wild("celandine" if not sp.veg in ["savanna", "med"] else "blossom", ring.call(int(120 * k), 4.5, 11.0, 0.3), 0.6, 1.2)
	_put(_rock_mesh(5, 0.6), ring.call(int(260 * k), 0.5, 11.0), 0.025, 0.075, gm, false, 0.5)
	_wild("mossrock2" if sp.veg != "desert" else "boulder", ring.call(9, 8.5, 12.0), 0.45, 1.1, false, not low, 0.15, Color.WHITE, 0.2)
	_wild("log", ring.call(2, 8.8, 11.0), 0.7, 1.0, false, not low)
	_wild("stump", ring.call(2, 8.0, 11.0), 0.6, 0.95, false, not low)


func _litter() -> void:
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/arch.gdshader")
	am.set_shader_parameter("tex", load("res://assets/env/mat_color.webp"))
	am.set_shader_parameter("nrm", load("res://assets/env/mat_normal.webp"))
	if sp.veg != "desert":
		var s := SurfaceTool.new()   # 쓰러진 통나무 + 그루터기 가지
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bark := Arch.M("6a5540", 8)
		for i in 10:
			var a0 := TAU * i / 10.0
			var a1 := TAU * (i + 1) / 10.0
			var r0 := 0.36
			var r1 := 0.24
			var p := func(a: float, r: float, x: float) -> Vector3: return Vector3(x, 0.28 + sin(a) * r, cos(a) * r)
			Arch.quad(s, p.call(a1, r0, -2.6), p.call(a1, r1, 2.6), p.call(a0, r1, 2.6), p.call(a0, r0, -2.6), bark)
			Arch.tri(s, Vector3(-2.6, 0.28, 0), p.call(a1, r0, -2.6), p.call(a0, r0, -2.6), Arch.M("b59468", 4))
			Arch.tri(s, Vector3(2.6, 0.28, 0), p.call(a0, r1, 2.6), p.call(a1, r1, 2.6), Arch.M("b59468", 4))
		for q in [[Vector3(0.4, 0.5, 0.1), Vector3(0.9, 1.3, 0.5)], [Vector3(1.5, 0.45, -0.1), Vector3(2.1, 0.9, -0.8)]]:
			Arch.beam(s, q[0], q[1], 0.12, 0.12, bark)
		if not (_wild("log", _scatter(4 if low else 9, 3.4, 26.0, -90.0), 0.7, 1.2, false, true) and _wild("stump", _scatter(3 if low else 8, 3.0, 24.0, -80.0), 0.6, 1.1, false, true)):
			_put(s.commit(), _scatter(5 if low else 11, 3.0, 26.0, -90.0), 0.8, 1.4, am)
		var m := SurfaceTool.new()   # 버섯 무리
		m.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in [[Vector3.ZERO, 1.0], [Vector3(0.09, 0, 0.05), 0.7], [Vector3(-0.07, 0, 0.08), 0.55]]:
			var o: Vector3 = q[0]
			var k: float = q[1]
			Arch.cyl(m, o, 0.016 * k, 0.013 * k, 0.09 * k, Color("e8dcc4"), 7)
			Arch.cyl(m, o + Vector3.UP * 0.085 * k, 0.062 * k, 0.045 * k, 0.022 * k, Color("a8552f"), 10)
			Arch.cyl(m, o + Vector3.UP * 0.107 * k, 0.045 * k, 0.0, 0.02 * k, Color("b8643a"), 10)
		if sp.veg not in ["savanna", "palm"]:
			_put(m.commit(), _scatter(30 if low else 130, 1.5, 9.0, -50.0), 0.8, 1.8, _vc(0.6), false, 0.2)
	# 떨어진 잎·잔가지
	var l := SurfaceTool.new()
	l.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var o := Vector3(rng.randf_range(-0.5, 0.5), 0.02, rng.randf_range(-0.5, 0.5))
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), rng.randf_range(-0.1, 0.3), sin(a)) * 0.07
		var t := Vector3(-sin(a), 0, cos(a)) * 0.03
		Arch.quad(l, o + d, o + t, o - d, o - t, Color(["8a6a35", "a5762f", "6f5a30", "94512a"][i % 4]))
	for i in 3:
		var a := rng.randf() * TAU
		Arch.beam(l, Vector3(cos(a) * 0.4, 0.02, sin(a) * 0.4), Vector3(-cos(a) * 0.2, 0.05, sin(a) * 0.5), 0.015, 0.015, Color("5b4632"))
	if sp.veg != "desert":
		_put(l.commit(), _scatter(250 if low else 1300, 0.3, 14.0, -70.0), 0.45, 0.95, _vc(), false)


## 발견물 종류에 맞는 볼거리(카드 이름표의 앞글자): site·relic 유적 / min 광맥 / bot 약초밭 / zoo 짐승 흔적 / 그 밖 야영지
func _theme_props() -> void:
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/arch.gdshader")
	am.set_shader_parameter("tex", load("res://assets/env/mat_color.webp"))
	am.set_shader_parameter("nrm", load("res://assets/env/mat_normal.webp"))
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := -26.0
	var c := Vector3(path_x(z0) - 8.0, 0, z0)
	var st := Arch.M("b3a88f", 5)
	match theme:
		"site", "relic":
			for i in 7:   # 무너진 돌기둥 회랑
				var h := [5.2, 3.1, 5.2, 1.4, 4.4, 5.2, 0.8][i] as float
				var o := Vector3(-7.5 + i * 2.5, -0.4, -3.0 + sin(i * 0.5) * 0.6)
				Arch.box(s, o + Vector3(-0.75, 0, -0.75), o + Vector3(0.75, 0.6, 0.75), st)
				Arch.cyl(s, o + Vector3.UP * 0.6, 0.52, 0.45, h, st, 14)
				if h > 5.0:
					Arch.box(s, o + Vector3(-0.7, h + 0.6, -0.7), o + Vector3(0.7, h + 1.0, 0.7), st)
			Arch.box(s, Vector3(-8.2, 6.2, -3.5), Vector3(-1.8, 6.9, -2.3), st)
			for i in 9:
				var o := Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-1.5, 4.0))
				Arch.box(s, o + Vector3(-0.6, -0.5, -0.4), o + Vector3(0.6, rng.randf_range(0.1, 0.6), 0.4), st.darkened(rng.randf() * 0.2))
			for i in 3: Arch.box(s, Vector3(-9 + i * 0.6, -0.8 + i * 0.35, -5 + i * 0.6), Vector3(9 - i * 0.6, -0.45 + i * 0.35, 1.6 - i * 0.6), st.darkened(0.1))
		"min":
			for sd: float in [-1.5, 1.5]: Arch.box(s, Vector3(sd - 0.2, -0.5, 0), Vector3(sd + 0.2, 3.0, 0.4), Arch.M("6b4a30", 8))   # 갱도 입구
			Arch.box(s, Vector3(-2.0, 3.0, -0.05), Vector3(2.0, 3.4, 0.45), Arch.M("6b4a30", 8))
			Arch.box(s, Vector3(-1.35, -0.5, -0.4), Vector3(1.35, 3.0, 0.1), Arch.M("141210", 4))
			for i in 16: Arch.box(s, Vector3(-0.7, -0.05, 0.6 + i * 0.7), Vector3(0.7, 0.05, 0.85 + i * 0.7), Arch.M("5b4030", 8))
			for sd: float in [-0.45, 0.45]: Arch.box(s, Vector3(sd - 0.04, 0.05, 0.4), Vector3(sd + 0.04, 0.13, 11.8), Arch.M("4a4640", 4))
			Arch.box(s, Vector3(-0.6, 0.35, 4.0), Vector3(0.6, 1.1, 5.6), Arch.M("6b4a30", 8))   # 광차
			for i in 7: Arch.box(s, Vector3(-0.5 + (i % 3) * 0.32, 1.05, 4.2 + (i / 3) * 0.42), Vector3(-0.2 + (i % 3) * 0.32, 1.32, 4.55 + (i / 3) * 0.42), Arch.M(["8a6a3a", "c9a24a", "6f6a62"][i % 3], 5))
		"zoo":
			for i in 6: Arch.box(s, Vector3(-3 + i * 1.2, -0.4, 0), Vector3(-2.88 + i * 1.2, 1.25, 0.12), Arch.M("7a5a3a", 8))   # 관찰용 엄폐막
			for y in [0.4, 0.85, 1.2]: Arch.box(s, Vector3(-3.1, y, -0.05), Vector3(3.2, y + 0.09, 0.03), Arch.M("7a5a3a", 8))
		"camp":   # 이야기·기록·관측: 모닥불 둘레의 자리와 탁자 위 기록
			for i in 9:
				var a := TAU * i / 9.0
				Arch.box(s, Vector3(cos(a) * 0.9 - 0.18, -0.1, sin(a) * 0.9 - 0.18), Vector3(cos(a) * 0.9 + 0.18, 0.22, sin(a) * 0.9 + 0.18), Arch.M("8b8b88", 5))
			for i in 5: Arch.beam(s, Vector3(cos(i * 1.3) * 0.6, 0.05, sin(i * 1.3) * 0.6), Vector3(-cos(i * 1.3) * 0.1, 0.75, 0), 0.14, 0.14, Arch.M("3a2a1e", 8))
			for i in 3: Arch.box(s, Vector3(-3.0 + i * 2.6, -0.2, 1.9), Vector3(-1.4 + i * 2.6, 0.45, 2.4), Arch.M("7a5a3a", 8))
			Arch.box(s, Vector3(2.4, 0.85, -1.6), Vector3(4.6, 0.95, -0.4), Arch.M("8a6238", 8))
			for q in [Vector3(2.5, 0, -1.5), Vector3(4.4, 0, -1.5), Vector3(2.5, 0, -0.55), Vector3(4.4, 0, -0.55)]: Arch.box(s, q + Vector3(0, -0.3, 0), q + Vector3(0.1, 0.86, 0.1), Arch.M("6b4a30", 8))
			Arch.box(s, Vector3(2.8, 0.95, -1.35), Vector3(3.5, 1.02, -0.85), Arch.M("efe2c0", 10))
			Arch.box(s, Vector3(3.75, 0.95, -1.25), Vector3(4.15, 1.08, -0.95), Arch.M("7a3026", 4))
		_:
			for i in 5:   # 약초밭 이랑 + 나무 팻말
				Arch.box(s, Vector3(-4.0, -0.5, -4.0 + i * 1.7), Vector3(4.0, 0.22, -3.1 + i * 1.7), Arch.M("5b452f", 6))
				Arch.box(s, Vector3(4.2, -0.3, -3.6 + i * 1.7), Vector3(4.28, 0.7, -3.52 + i * 1.7), Arch.M("8a6a48", 8))
				Arch.box(s, Vector3(3.95, 0.5, -3.52 + i * 1.7), Vector3(4.55, 0.82, -3.47 + i * 1.7), Arch.M("b99a6a", 8))
	# 탐험대 짐: 천막·궤짝·등불
	var t := Vector3(9.0, 0, 5.0)
	for sd: float in [-1.0, 1.0]:
		var a := t + Vector3(0, 2.3, -1.8)
		var b := t + Vector3(0, 2.3, 1.8)
		var c0 := t + Vector3(sd * 1.9, -0.1, 1.8)
		var d0 := t + Vector3(sd * 1.9, -0.1, -1.8)
		if sd > 0: Arch.quad(s, a, b, c0, d0, Arch.M("d8caa4", 10))
		else: Arch.quad(s, b, a, d0, c0, Arch.M("cdbd94", 10))
		if sd < 0: Arch.quad(s, a, b, c0, d0, Arch.M("a89870", 10))
		else: Arch.quad(s, b, a, d0, c0, Arch.M("a89870", 10))
	for k: float in [-1.9, 1.9]: Arch.box(s, t + Vector3(-0.05, -0.3, k - 0.05), t + Vector3(0.05, 2.45, k + 0.05), Arch.M("6b4a30", 8))
	Arch.box(s, t + Vector3(-3.4, -0.1, 0.4), t + Vector3(-2.3, 0.7, 1.2), Arch.M("8a6238", 8))
	Arch.box(s, t + Vector3(-3.45, 0.5, 0.35), t + Vector3(-2.25, 0.62, 1.25), Arch.M("3a3028", 4))
	c.y = ground(c.x, c.z) + 0.2
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = am
	mi.position = c
	add_child(mi)


## Actual rising/ebbing water on the existing generated landscape. Pure visual;
## the original walking path/war collision stays on the dry corridor.
func _build_tidal_shore() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 80:
		var z0 := 30.0 - i * 2.25
		var z1 := z0 - 2.25
		for q in [[z0,0], [z1,0], [z1,1], [z0,0], [z1,1], [z0,1]]:
			var x := lerpf(-90.0, path_x(float(q[0])) - 1.8, float(q[1]))
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(x*0.1, float(q[0])*0.1))
			surface.add_vertex(Vector3(x, 0, float(q[0])))
	surface.generate_tangents()
	tidal_water = MeshInstance3D.new()
	tidal_water.name = "TidalWater"
	tidal_water.mesh = surface.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stream.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var ripple := NoiseTexture2D.new()
	ripple.noise = noise
	ripple.seamless = true
	ripple.as_normal_map = true
	ripple.bump_strength = 6.0
	m.set_shader_parameter("ripple", ripple)
	m.set_shader_parameter("tint", Color("41777c"))
	tidal_water.material_override = m
	tidal_water.position.y = 4.7
	add_child(tidal_water)
	# Existing registered review-only oyster mesh is not activated here.
	# The golden observation marker identifies the actual exposed specimen location.
	tidal_marker = MeshInstance3D.new()
	tidal_marker.name = "TidalObservationMarker"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.26
	ring.outer_radius = 0.34
	ring.rings = 20
	ring.ring_segments = 8
	tidal_marker.mesh = ring
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("e6c575")
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tidal_marker.material_override = gold
	add_child(tidal_marker)
	move_tidal_marker(8.0 - 4.6 - 1.0)
	set_tidal(0.0, false)

func move_tidal_marker(z: float) -> void:
	if not is_instance_valid(tidal_marker): return
	var x := path_x(z) - 5.2
	tidal_marker.position = Vector3(x, ground(x, z) + 0.06, z)

func set_tidal(level: float, reachable: bool) -> void:
	if not is_instance_valid(tidal_water): return
	tidal_water.position.y = lerpf(4.7, 6.48, clampf(level, 0.0, 1.0))
	if is_instance_valid(tidal_marker):
		tidal_marker.visible = reachable and tidal_marker.position.y > tidal_water.position.y


func _stream() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(0)
	for i in 80:
		var z0 := 30.0 - i * 2.25
		var z1 := z0 - 2.25
		for q in [[z0, -1], [z1, -1], [z1, 1], [z0, -1], [z1, 1], [z0, 1]]:
			s.set_uv(Vector2(q[1], q[0] * 0.1))
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(stream_x(q[0]) + STREAM_HALF * float(q[1]), STREAM_LEVEL, q[0]))
	s.generate_tangents()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stream.gdshader")
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	m.set_shader_parameter("ripple", t)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	add_child(mi)


## 나비·새·떠다니는 꽃가루
func _life() -> void:
	var e := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 0.96, 0.78, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.95, 0.5)
	m.albedo_texture = gt
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	e.mesh = q
	e.amount = 60 if low else 220
	e.lifetime = 9.0
	e.preprocess = 9.0
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = Vector3(14, 2.2, 18)
	e.gravity = Vector3(0.05, 0.02, 0)
	e.initial_velocity_max = 0.25
	e.position = Vector3(path_x(-6.0), ground(path_x(-6.0), -6.0) + 2.2, -6)
	add_child(e)
