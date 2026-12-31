extends RefCounted
const Arch = preload("res://scripts/port_arch.gd")
## 절차적 항구 도시(후디니식 '규칙으로 만드는 마을'): 언덕 지형·문화권별 집·상징 건물·나무·정박한 배를 항구마다 다르게 짓는다.
## 그림 파일·외부 자산 없음. 화면용이라 충돌·항해·경제에 영향 없다. 실제 1517년 도시 복원이 아니라 문화권 분위기다.
## 같은 항구는 항상 같은 모습(항구 이름이 씨앗). 집은 종류별로 묶어 그려(MultiMesh) 폰에서도 그리기 횟수가 적다.



const Town = preload("res://scripts/port_town.gd")
const Country = preload("res://scripts/port_country.gd")
const Land = preload("res://scripts/port_land.gd")


static var force := 0   # 촬영용 발전 단계
static func build(root: Node3D, pid: String, country: String, region: String, center: Vector3, low: bool, level := 0) -> void:
	var sp: Dictionary = Land.spec(pid)
	var flat: bool = sp.form in ["flat", "dune"]
	var arch: String = Arch.style_of(pid, country, region)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi() % 100000
	nz.frequency = 0.006
	nz.fractal_octaves = 4
	var peak := rng.randf_range(26.0, 62.0) if not flat else rng.randf_range(5.0, 9.0)
	var rough := 16.0 if not flat else 3.0
	var skew := rng.randf_range(-140.0, 140.0)
	var real := Land.relief(pid)
	var hf := func(x: float, z: float) -> float:   # z: 부두 뒤로 갈수록 +
		if not real.is_empty():   # 실제 지형: 부두 둘레만 고르고, 옆과 뒤는 잰 대로
			var up2 := smoothstep(4.0, 78.0, z)
			var mid := smoothstep(205.0, 150.0, absf(x))
			var e: float = Land.lift(real, x, z)
			var small := nz.get_noise_2d(x * 2.0, z * 2.0) * 2.2 * up2
			var town := 2.2 + maxf(e, 0.0) * lerpf(0.55, 1.0, smoothstep(120.0, 260.0, z)) * smoothstep(4.0, 130.0, z) + small
			var wild := e + 1.6 + small if e > 0.0 else e
			var h2 := lerpf(wild, town, maxf(mid, 0.0) if e < 1.0 else maxf(mid, 1.0 - smoothstep(-20.0, 30.0, z)))
			h2 = lerpf(-7.0, h2, smoothstep(-26.0, 2.0, z + nz.get_noise_2d(x * 3.0, 7.0) * 12.0))
			return h2 if absf(x) < 400.0 else lerpf(h2, minf(h2, 6.0), smoothstep(400.0, 440.0, absf(x)))
		var side := smoothstep(430.0, 150.0, absf(x))
		var up := smoothstep(0.0, 230.0, z)
		var hill := exp(-pow((x - skew) / 210.0, 2.0)) * peak + peak * 0.35
		var h := 2.2 + (hill * up + nz.get_noise_2d(x, z) * rough * smoothstep(20.0, 150.0, z)) * side
		h = lerpf(-7.0, h, smoothstep(440.0, 250.0, absf(x)) * smoothstep(-26.0, 2.0, z + nz.get_noise_2d(x * 3.0, 7.0) * 12.0))
		return maxf(h, Land.headland(sp, x, z, nz) - 3.0 + nz.get_noise_2d(x * 6.0, z * 6.0) * 3.0) if absf(x) > 185.0 else h
	var now := clampi(force if force > 0 else (GameState.harbor_level(pid) if level < 1 else level), 1, 5)
	var lots := plots(pid, now)
	var rec: Dictionary = _plots.get("ports", {}).get(pid, {})
	var out = null   # 강·운하·개울을 새긴 땅
	if not rec.is_empty():
		out = Country.make(rec, _plots.zones, hf, hash(pid), peak > 30.0)
		hf = out.height
	var city := Node3D.new()
	city.name = "ProceduralCity"
	city.position = center + Vector3(0, 0, -58)
	root.add_child(city)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/foliage.gdshader")
	leaves.set_shader_parameter("leaves", load("res://assets/env/leaves.png"))
	var ground := Land.terrain_mat(sp)
	_terrain(city, hf, Land.VEG[sp.veg], nz, low, ground, lots, now + (1 if str(rec.get("t", "")) == "canal" and now in [3, 4] else 0), 5 if str(rec.get("t", "")) == "canal" else 2)
	_houses(city, hf, arch, rng, low, pid, now)
	if out: out.mesh_grid(110 if low else 170, 48 if low else 72); Town.build(city, out.ground, arch, pid, now, lots, _plots.get("fac", []), rec.get("well", []), rng, low, _arch_mat(), leaves)
	Land.plants(city, hf, sp, rng, low, leaves, (func(x: float, z: float) -> bool: return out.wet(x, z, 6.0) or out._road_far(x, z) < 5.0) if out else Callable())
	if out: out.build(city, out.ground, arch, sp.veg, now, lots, facility_plots(now), _plots.zones, rng, low, _arch_mat(), leaves, str(growth(pid).get("road", "")))
	Land.rocks(city, sp, rng, low, ground)
	_icon(city, hf, arch, skew, pid, now, lots)
	_great(city, hf, arch, pid)
	_facilities(city, hf, arch, rng, low, now, lots)
	Land.far_land(city, sp, nz, rng, low, leaves)
	root.set_meta("home_signature", GameState.Homes.exterior_key(pid))
	root.set_meta("ground", out.ground if out else hf)   # 항구 걷기가 딛는 땅
	if out: root.set_meta("land", out)
	_boats(root, center, rng, low)
	Land.life(root, center, rng, low, _arch_mat(), _far_ship())


## The approved London landmark is a five-arch river bridge with houses above it.
## Its existing X axis spans the crossing; fit it to the actual generated river,
## rather than standing the whole structure on the same dry quay as other landmarks.
static func london_bridge_site(root: Node3D, center: Vector3) -> Dictionary:
	var land = root.get_meta("land", null)
	if land == null: return {}
	var target := Vector2(-206.0, 12.0)
	var best := 30.0
	var site := {}
	for f in land.flows:
		if f.kind != "river": continue
		var pts: Array = f.pts
		for i in range(1, pts.size() - 1):
			var p: Vector2 = pts[i]
			var d := p.distance_to(target)
			if d >= best: continue
			var tangent: Vector2 = (pts[i + 1] - pts[i - 1]).normalized()
			var axis := Vector2(tangent.y, -tangent.x)
			if axis.x < 0.0: axis = -axis
			var size: float = float(f.w) * 3.6
			var half := size * 0.5
			if not land.wet(p.x, p.y, -1.0): continue
			var left := p - axis * half
			var right := p + axis * half
			if land.wet(left.x, left.y, 0.0) or land.wet(right.x, right.y, 0.0): continue
			var base := INF
			# Measure the six existing cutwater piers along the actual rendered bed.
			for pier in [-30.0, -18.0, -6.0, 6.0, 18.0, 30.0]:
				for edge in [-6.05, 0.0, 6.05]:
					for shoulder in [-1.425, 0.0, 1.425]:
						var q: Vector2 = p + axis * ((float(pier) + float(shoulder)) * size / 66.6) + tangent * (float(edge) * size / 66.6)
						base = minf(base, float(land.ground(q.x, q.y)))
			base = maxf(base - 0.16, float(f.lv[i]) - 2.0)
			best = d
			site = {"at": p, "axis": axis, "size": size, "position": center + Vector3(p.x, base, -58.0 - p.y), "yaw": rad_to_deg(atan2(axis.y, axis.x)), "water": float(f.lv[i])}
	return site


## Join the two ends of the exact imported cobbled deck to the river banks.
## The existing bridge is a scenic landmark outside the playable port boundary.
static func london_bridge_landings(root: Node3D, model: Node3D, site: Dictionary, center: Vector3) -> void:
	var land = root.get_meta("land", null)
	if land == null: return
	var deck: MeshInstance3D
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if "cobbled" in str(n.name).to_lower() and "deck" in str(n.name).to_lower():
			deck = n
			break
	if deck == null: return
	var box: AABB = deck.global_transform * deck.get_aabb()
	var top := box.end.y - center.y
	var p: Vector2 = site.at
	var axis: Vector2 = site.axis
	var tangent := Vector2(-axis.y, axis.x)
	var half: float = float(site.size) * 0.5
	var width: float = float(site.size) * 11.48 / 66.6 * 0.5
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Arch.M("938879", 5)
	var floor_col := Arch.M("b0a28d", 5)
	# The coarse river terrain can sit well below the water surface. Seat any
	# raised original pier on a matching extension instead of drowning the arch
	# opening or leaving its feet floating above the bed.
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if not "cutwater" in str(n.name).to_lower(): continue
		var pier := n as MeshInstance3D
		var bounds := pier.get_aabb()
		var rim: Array[Vector3] = []
		var bottom := INF
		for xz in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var v := pier.global_transform * Vector3(lerpf(bounds.position.x, bounds.end.x, xz.x), bounds.position.y, lerpf(bounds.position.z, bounds.end.z, xz.y)) - center + Vector3(0, 0.035, 58)
			rim.append(v)
			bottom = minf(bottom, float(land.ground(v.x, -v.z)) - 0.16)
		if bottom >= rim[0].y - 0.04: continue
		for j in 4:
			var a: Vector3 = rim[j]
			var b: Vector3 = rim[(j + 1) % 4]
			var A := Vector3(a.x, bottom, a.z)
			var B := Vector3(b.x, bottom, b.z)
			Arch.quad(s, a, b, B, A, stone)
			Arch.quad(s, b, a, A, B, stone)
	for side in [-1.0, 1.0]:
		# Full-width masonry abutment under the end cantilever, followed by a
		# short fitted approach. Sample both edges so neither end floats.
		var end: Vector2 = p + axis * (float(side) * half)
		var far: Vector2 = end + axis * (float(side) * 5.0)
		var end_y: float = maxf(float(land.ground(far.x - tangent.x * width, far.y - tangent.y * width)), float(land.ground(far.x + tangent.x * width, far.y + tangent.y * width))) + 0.08
		for i in range(4):
			var u := float(i) / 4.0
			var v := float(i + 1) / 4.0
			var a := end.lerp(far, u)
			var b := end.lerp(far, v)
			var ya := lerpf(top, end_y, u)
			var yb := lerpf(top, end_y, v)
			var A := Vector3(a.x - tangent.x * width, ya, -a.y + tangent.y * width)
			var B := Vector3(a.x + tangent.x * width, ya, -a.y - tangent.y * width)
			var C := Vector3(b.x + tangent.x * width, yb, -b.y - tangent.y * width)
			var D := Vector3(b.x - tangent.x * width, yb, -b.y + tangent.y * width)
			if side > 0.0: Arch.quad(s, A, B, C, D, floor_col)
			else: Arch.quad(s, B, A, D, C, floor_col)
			for e in [[A, D], [C, B]]:
				var x: Vector3 = e[0]
				var y: Vector3 = e[1]
				var xb := Vector3(x.x, minf(x.y - 0.05, float(land.ground(x.x, -x.z)) - 0.14), x.z)
				var yb2 := Vector3(y.x, minf(y.y - 0.05, float(land.ground(y.x, -y.z)) - 0.14), y.z)
				Arch.quad(s, x, y, yb2, xb, stone)
				Arch.quad(s, y, x, xb, yb2, stone)
		# Seat the outside edge of the deck on a stone return at each bank.
		var inner: Vector2 = end - axis * float(side) * 0.65
		var lo := minf(float(land.ground(inner.x, inner.y)), float(land.ground(end.x, end.y))) - 0.18
		var a0 := end - tangent * width
		var a1 := end + tangent * width
		var b0 := inner - tangent * width
		var b1 := inner + tangent * width
		var A := Vector3(a0.x, top, -a0.y)
		var B := Vector3(a1.x, top, -a1.y)
		var C := Vector3(b1.x, top, -b1.y)
		var D := Vector3(b0.x, top, -b0.y)
		for e in [[A, B], [B, C], [C, D], [D, A]]:
			var x: Vector3 = e[0]
			var y: Vector3 = e[1]
			Arch.quad(s, x, y, Vector3(y.x, lo, y.z), Vector3(x.x, lo, x.z), stone)
			Arch.quad(s, y, x, Vector3(x.x, lo, x.z), Vector3(y.x, lo, y.z), stone)
	var mi := MeshInstance3D.new()
	mi.name = "LondonBridgeLandings"
	mi.mesh = s.commit()
	mi.material_override = _arch_mat()
	mi.position = center + Vector3(0, 0, -58)
	root.add_child(mi)


## 등고선처럼 휘는 길(앞줄은 부두라 곧다)
static func bend(x: float) -> float:
	return sin(x * 0.021) * 6.0 + sin(x * 0.047 + 1.3) * 3.0


static func _arch_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/arch.gdshader")
	_photo(m)
	return m


static func _photo(m: ShaderMaterial) -> void:
	m.set_shader_parameter("tex", load("res://assets/env/mat_color.webp"))
	m.set_shader_parameter("nrm", load("res://assets/env/mat_normal.webp"))


## 5단계 광장 무늬(shaders/stone_blocks.gdshader motif)와 고장 흙빛
const MOTIF := {"iberia": 0, "hansa": 1, "venice": 1, "timber": 1, "korea": 2, "japan": 2, "china": 2, "lingnan": 2, "minnan": 2, "annam": 2, "ottoman": 3, "levant": 3, "maghreb": 3, "yemen": 3, "gulf": 3, "haveli": 3, "swahili": 4, "malay": 4, "kerala": 4, "siam": 4, "hut": 4, "taino": 4, "colonial": 0}
static func ground_motif(pid: String, country: String, region: String) -> int:
	return int(MOTIF.get(Arch.style_of(pid, country, region), 5))
static func earth_of(country: String, region: String) -> Color:   # 붉은 땅·모래땅·검은 땅
	if region in ["west_africa", "south_asia", "southeast_asia"] or country in ["malabar"]: return Color(0.48, 0.27, 0.17)
	if region in ["red_sea", "east_africa"]: return Color(0.58, 0.47, 0.33)
	if region == "north_sea": return Color(0.30, 0.25, 0.20)
	return Color(0.42, 0.33, 0.24)


static func _mat(rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color(0.86, 0.85, 0.83)
	m.roughness = rough
	return m


static func _terrain(city: Node3D, hf: Callable, st: Dictionary, nz: FastNoiseLite, low: bool, tm: ShaderMaterial, lots := [], lv := 3, wide := 2) -> void:
	var pave: float = [0.0, 0.0, 0.22, 0.55, 0.8, 1.0][lv]   # 돌길은 자란 만큼, 집 앞에만
	var near := {}
	for q: Array in lots:
		for a in range(-wide, wide + 1):
			for b in range(1 - wide, wide + 1): near[Vector2i(int(floor(float(q[0]) / 8.0)) + a, int(floor(float(q[1]) / 8.0)) + b)] = true
	var nx := 110 if low else 170
	var ny := 48 if low else 72
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g0 := Color(st.ground[0])
	var g1 := Color(st.ground[1])
	for j in ny + 1:
		for i in nx + 1:
			var x := lerpf(-560, 560, float(i) / nx)
			var z := lerpf(-80, 330, float(j) / ny)
			var h: float = hf.call(x, z)
			var c := g0.lerp(g1, clampf(nz.get_noise_2d(x * 4.0, z * 4.0) + 0.5, 0, 1))
			# 집 줄 사이는 돌길(알파)
			var road := smoothstep(4.5, 7.5, absf(fposmod(z - bend(x) - 4.0, 21.0) - 10.5))
			c.a = clampf((1.0 - road * 0.75) * smoothstep(230.0, 150.0, absf(x) + z * 0.35) * smoothstep(225.0, 190.0, z), 0.0, 1.0)
			if not lots.is_empty(): c.a *= pave if near.has(Vector2i(int(floor(x / 8.0)), int(floor(z / 8.0)))) else 0.0
			s.set_color(c)
			s.add_vertex(Vector3(x, h, -z))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2]:
				s.add_index(k)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = tm
	city.add_child(mi)


## ---- 모양 조각 ----
static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c, a, c, d]:
		s.set_color(col)
		s.set_normal(n)
		s.add_vertex(v)


static func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		s.set_color(col)
		s.set_normal(n)
		s.add_vertex(v)


static func _box(s: SurfaceTool, lo: Vector3, hi: Vector3, col: Color, shade := 0.0) -> void:
	var p := func(x: int, y: int, z: int) -> Vector3: return Vector3(hi.x if x else lo.x, hi.y if y else lo.y, hi.z if z else lo.z)
	_quad(s, p.call(0, 1, 1), p.call(1, 1, 1), p.call(1, 0, 1), p.call(0, 0, 1), col)
	_quad(s, p.call(1, 1, 0), p.call(0, 1, 0), p.call(0, 0, 0), p.call(1, 0, 0), col.darkened(shade))
	_quad(s, p.call(1, 1, 1), p.call(1, 1, 0), p.call(1, 0, 0), p.call(1, 0, 1), col.darkened(shade))
	_quad(s, p.call(0, 1, 0), p.call(0, 1, 1), p.call(0, 0, 1), p.call(0, 0, 0), col.darkened(shade))
	_quad(s, p.call(0, 1, 0), p.call(1, 1, 0), p.call(1, 1, 1), p.call(0, 1, 1), col)


static func _cyl(s: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, col: Color, n := 10) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_quad(s, base + d1 * r1 + Vector3.UP * h, base + d0 * r1 + Vector3.UP * h, base + d0 * r0, base + d1 * r0, col)


static func _multi(parent: Node3D, mesh: Mesh, xf: Array, tint: Array, mat: Material = null) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, tint[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat if mat else _mat()
	parent.add_child(n)


## 항구 필지(data/port_plots.json). 발전 단계까지 선 것만
static var _plots := {}
static func plots(pid: String, level: int) -> Array:
	if _plots.is_empty() and FileAccess.file_exists("res://data/port_plots.json"): _plots = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_plots.json"))
	if not _plots.get("ports", {}).has(pid): return []
	var big := great_at(pid)
	return (_plots.ports[pid].lots as Array).filter(func(q): return int(q[4]) <= level and not big.any(func(b): return absf(float(q[0]) - b.x) < 19.0 and absf(float(q[1]) - b.y) < 17.0))

static func great_at(pid: String) -> Array:   # 선장이 세운 큰 건물 자리에는 집을 비운다
	return Town.GREAT.keys().filter(func(k): return GameState.Academy.built(pid, k)).map(func(k): return Town.GREAT[k])

static func _great(city: Node3D, hf: Callable, arch: String, pid: String) -> void:
	for k in Town.GREAT:
		if not GameState.Academy.built(pid, k): continue
		var g: Vector2 = Town.GREAT[k]
		var y := 2.0
		for c in [Vector2(0, -9), Vector2(-9, 0), Vector2(9, 0), Vector2(0, 6)]: y = maxf(y, hf.call(g.x + c.x, g.y + c.y))
		var mi := MeshInstance3D.new()
		mi.name = "Great_" + str(k)
		mi.mesh = Town.great(k, arch)
		mi.material_override = _arch_mat()
		mi.position = Vector3(g.x, y, -g.y)
		city.add_child(mi)

static var _fac: Dictionary = {}
static func facility_plots(lv: int) -> Dictionary:   # 시설마다 이 단계의 필지 수
	if _fac.is_empty(): _fac = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).facility
	var o := {}
	for f in _fac: o[f] = int(_fac[f][lv - 1].plots)
	return o


static var _grow: Dictionary = {}
static func growth(pid: String) -> Dictionary:
	if _grow.is_empty(): _grow = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_growth.json")).ports
	return _grow.get(pid, {})


## 건물 → 이미 있는 꼴(없으면 "" = 그 고장 집). 새 꼴이 생기면 여기에 잇는다
const KIND := {"industry_43": "shipyard", "industry_44": "shipyard", "public_59": "fort", "food_03": "warehouse", "food_11": "warehouse", "c_27": "warehouse", "c_25": "warehouse", "c_31": "warehouse", "industry_47": "warehouse", "c_16": "icon", "c_17": "icon", "c_18": "icon", "c_19": "icon", "c_20": "icon", "c_21": "icon", "food_01": "windmill", "c_29": "windmill"}
static func spot_kind(b: int) -> String:
	return str(KIND.get(str(_plots.buildings[b]), "")) if b >= 0 else ""


## Level-one ordinary residential lot outside every potential academy site.
## It never follows harbor growth, facility purchases or generic door selection.
static func home_plot(pid: String) -> Array:
	if _plots.is_empty(): plots(pid, 1)
	var candidates: Array = []
	for q in _plots.get("ports", {}).get(pid, {}).get("lots", []):
		if int(q[3]) != 10 or int(q[4]) != 1 or int(q[5]) != -1 or float(q[1]) < 3.0 or float(q[1]) > 80.0 or absf(float(q[0])) > 120.0: continue
		if Town.GREAT.values().any(func(g): return absf(float(q[0]) - g.x) < 19.0 and absf(float(q[1]) - g.y) < 17.0): continue
		candidates.append(q)
	var old: Variant = GameState.Homes.here(pid).get("plot", [])
	if old is Array and candidates.has(old): return old.duplicate()
	candidates.sort_custom(func(a, b): return absf(float(a[0]) - 36.0) + float(a[1]) * 0.8 < absf(float(b[0]) - 36.0) + float(b[1]) * 0.8)
	return candidates[0].duplicate() if not candidates.is_empty() else []


static func _personal_house(city: Node3D, hf: Callable, arch: String, pid: String, q: Array) -> void:
	var style := GameState.Homes.exterior_key(pid)
	if q.size() != 7 or style == "": return
	# Use the game's real regional architecture, not a replacement billboard.
	# Choose a stable height variant for each owned grade at the same lot.
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(pid + ":personal_home")
	var variants: Array[ArrayMesh] = []
	for i in 9: variants.append(Arch.house(arch, rr))
	variants.sort_custom(func(a, b): return a.get_aabb().end.y < b.get_aabb().end.y)
	var stage := ["father", "cottage", "stone_house", "timber_house"].find(style)
	if stage < 0: return
	var mi := MeshInstance3D.new()
	mi.name = "PlayerHome_" + pid
	mi.mesh = variants[[0, 2, 5, 8][stage]]
	mi.material_override = _arch_mat()
	var sc := clampf(float(q[2]) / 14.0, 0.72, 1.35)
	mi.scale = Vector3(sc * [0.83, 0.92, 1.0, 1.0][stage], lerpf(sc, 1.0, 0.4) * [0.78, 0.92, 1.06, 1.20][stage], minf(sc, 1.05))
	mi.rotation.y = deg_to_rad(-float(q[6]))
	mi.position = Vector3(float(q[0]), maxf(1.5, float(hf.call(float(q[0]), float(q[1])))) + 0.2, -float(q[1]) - 5.0)
	mi.set_meta("home_port", pid)
	mi.set_meta("home_type", style)
	mi.set_meta("home_plot", q.duplicate())
	city.add_child(mi)
	# The placard lives beside the actual owned building everywhere; street
	# entrance uses the same lot and is not a separate assigned generic door.
	var sign := Label3D.new()
	sign.name = "PlayerHomeSign"
	sign.text = L.t("RM_HOME")
	sign.font_size = 54
	sign.pixel_size = 0.035
	sign.modulate = Color(1.0, 0.90, 0.62)
	sign.outline_modulate = Color(0.14, 0.09, 0.04)
	sign.outline_size = 12
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = mi.position + Vector3(0, mi.mesh.get_aabb().end.y * mi.scale.y + 1.3, 2.0)
	city.add_child(sign)


static func _houses(city: Node3D, hf: Callable, arch: String, rng: RandomNumberGenerator, low: bool, pid := "", level := 3) -> void:
	var kinds := 5 if low else 9
	var meshes: Array = []
	var xf: Array = []
	var tint: Array = []
	var growth_anchors: Array = []
	for k in kinds:
		meshes.append(Arch.house(arch, rng))
		xf.append([])
		tint.append([])
	if level < 4 and pid != "":   # 어촌에는 낮은 집부터: 단계가 오르며 층이 높아진다
		meshes.sort_custom(func(a, b): return a.get_aabb().end.y < b.get_aabb().end.y)
	var tall: int = [kinds, 2, 4, 7 if not low else 4, kinds, kinds][level]
	var lots := plots(pid, level)
	var house_lot := home_plot(pid) if GameState.Homes.owned(pid) else []
	for q: Array in lots:   # 필지 설계(tools/port_plots.py): [x, 깊이, 너비, 구역, 단계, 건물, 돌림]
		if spot_kind(int(q[5])) != "" or (int(q[1]) < 3 and absf(float(q[0])) < 122.0): continue   # 창고·조선소·사원은 _facilities·_icon 이 세운다
		if int(q[5]) < -1 and Town.no_house(str(_plots.fac[-2 - int(q[5])]), level): continue
		var px := float(q[0])
		var pz := float(q[1])
		var py: float = hf.call(px, pz)
		if int(q[1]) < 3: py = 1.7   # 물가 마을은 축대 위
		if py < 1.5 and q != house_lot: continue
		var kk := rng.randi() % mini(tall, kinds)
		var sc := clampf(float(q[2]) / 14.0, 0.72, 1.35) * (1.12 if int(q[5]) >= 0 else 1.0)
		xf[kk].append(Transform3D(Basis(Vector3.UP, deg_to_rad(-float(q[6]) + rng.randf_range(-2, 2))) * Basis.from_scale(Vector3(sc, lerpf(sc, 1.0, 0.4) * [1.0, 0.78, 0.9, 1.0, 1.0, 1.0][level], minf(sc, 1.05))), Vector3(px, py + 0.2, -pz - 5.0)))
		var tt := rng.randf_range(0.86, 1.0)
		tint[kk].append(Color(tt, tt * rng.randf_range(0.97, 1.0), tt * rng.randf_range(0.93, 1.0)))
		if q == house_lot:
			# Keep original procedural RNG calls, replace only this one instance.
			xf[kk].pop_back()
			tint[kk].pop_back()
			_personal_house(city, hf, arch, pid, q)
		elif int(q[4]) > 1:
			# Presentation evidence only: this is an actual retained house
			# instance, not a planned plot that may have been skipped.
			var model_bounds: AABB = meshes[kk].get_aabb()
			var actual: Transform3D = xf[kk].back()
			var roof := model_bounds.get_center()
			roof.y = model_bounds.end.y
			growth_anchors.append({"stage": int(q[4]), "plot": Vector2(px, pz), "roof": actual * roof})
	city.set_meta("growth_house_anchors", growth_anchors)
	if lots.is_empty():
		for r in 10:
			var z0 := 4.0 + r * 21.0
			var z := z0
			var x := -190.0 + rng.randf() * 12.0 + r * 4.0
			while x < 190.0 - r * 6.0:
				x += rng.randf_range(14.5, 18.5) + (9.0 if rng.randf() < 0.16 else 0.0)   # 가끔 골목
				z = z0 + bend(x)
				var h: float = hf.call(x, z)
				var keep := 0.96 - absf(x) / 330.0 - r * 0.045
				if h < 2.0 or rng.randf() > keep or (r < 2 and x > 72.0 and x < 124.0):   # 상징 건물 자리는 비움
					continue
				var k := rng.randi() % kinds
				var b := Basis(Vector3.UP, deg_to_rad(rng.randf_range(-7, 7)) - atan(cos(x * 0.021) * 0.126 + cos(x * 0.047 + 1.3) * 0.141) * -1.0) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.85, 1.12))
				xf[k].append(Transform3D(b, Vector3(x, h + 0.2, -z)))
				var t := rng.randf_range(0.86, 1.0)
				tint[k].append(Color(t, t * rng.randf_range(0.97, 1.0), t * rng.randf_range(0.93, 1.0)))
	for k in kinds:
		_multi(city, meshes[k], xf[k], tint[k], _arch_mat())
	# 집 앞 생활 소품(골목에 사는 흔적)
	var cx: Array = [[], [], [], [], [], []]
	var ct: Array = [[], [], [], [], [], []]
	for k in kinds:
		for t: Transform3D in xf[k]:
			if rng.randf() > (0.3 if low else 0.85):
				continue
			var c := rng.randi() % 6
			var p: Vector3 = t * Vector3(rng.randf_range(-5.5, 5.5), 0, rng.randf_range(8.5, 10.0))
			p.y = maxf(float(hf.call(p.x, -p.z)), 2.3)
			cx[c].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)), p))
			var q := rng.randf_range(0.8, 1.0)
			ct[c].append(Color(q, q, q))
	for c in 6:
		Land.multi(city, Arch.clutter(c, arch), cx[c], ct[c], _arch_mat(), false, true)


## 창고·조선소·기중기·포대·풍차. 문화권에 맞는 벽·지붕을 쓴다.
static func _facilities(city: Node3D, hf: Callable, arch: String, rng: RandomNumberGenerator, low: bool, lv := 3, lots := []) -> void:
	var put := func(kind: String, spots: Array) -> void:
		var xf: Array = []
		var tint: Array = []
		for p in spots:
			xf.append(Transform3D(Basis(Vector3.UP, p[1]) * Basis.from_scale(Vector3.ONE * float(p[2] if p.size() > 2 else 1.0)), p[0]))
			tint.append(Color(1, 1, 1).darkened(rng.randf() * 0.12))
		_multi(city, Arch.facility(kind, arch), xf, tint, _arch_mat())
	var by := {}
	for q: Array in lots:   # 이름 있는 건물도 제 필지에 선다(오너 2026-12-27 "부족한 거 체크": 예전에는 늘 같은 자리에 1단계부터 서 있었다)
		var k := spot_kind(int(q[5]))
		if k in ["", "icon"]: continue
		var x := float(q[0])
		var d := float(q[1])
		if d < 3.0 and k in ["shipyard", "fort"]: x = signf(x) * maxf(absf(x), 146.0 if k == "shipyard" else 158.0)   # 하역장 밖 물가
		var y: float = maxf(hf.call(x, d), 1.6) if d >= 3.0 else (2.4 if absf(x) < 118.0 else {"shipyard": 0.2, "fort": 0.0}.get(k, 1.7))
		by.get_or_add(k, []).append([Vector3(x, y, -d - (4.0 if d > 3.0 else 0.0)), deg_to_rad(-float(q[6])), {"shipyard": 0.62 + 0.09 * lv, "fort": 0.55 + 0.1 * lv, "windmill": 0.8}.get(k, clampf(float(q[2]) / 19.0, 0.55, 1.0))])
	for k in by: put.call(k, by[k])
	if lv >= 2: put.call("crane", [[Vector3(-84, 2.5, 62), 0.0], [Vector3(66, 2.5, 62), 0.2]].slice(0, 1 if lv < 4 else 2))
	if low:
		return
	var q := QuadMesh.new()   # 굴뚝 연기
	q.size = Vector2(3.2, 3.2)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.5))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	m.albedo_texture = gt
	q.material = m
	for i in 5:
		var x := rng.randf_range(-150, 150)
		var z := rng.randf_range(20, 130)
		var e := CPUParticles3D.new()
		e.mesh = q
		e.amount = 16
		e.lifetime = 7.0
		e.preprocess = 7.0
		e.direction = Vector3(0.35, 1, 0)
		e.spread = 9.0
		e.gravity = Vector3(0.25, 0.05, 0)
		e.initial_velocity_min = 1.4
		e.initial_velocity_max = 2.2
		e.scale_amount_min = 0.7
		e.scale_amount_max = 1.5
		e.color = Color(0.72, 0.72, 0.72, 0.42)
		e.position = Vector3(x, float(hf.call(x, z)) + 9.0, -z)
		city.add_child(e)


static func _icon(city: Node3D, hf: Callable, arch: String, skew: float, pid := "", lv := 5, lots := []) -> void:
	var shape := str(Town.faith(pid).get("shape", arch))
	if arch in ["japan", "venice"] : shape = arch
	var x := clampf(skew * 0.6, -80, 60)
	var d := 142.0
	for q: Array in lots:
		if str(_plots.zones[int(q[3])]) == "holy" and int(q[5]) >= 0: x = float(q[0]); d = float(q[1]) + 6.0   # 그 단계까지 선 가장 큰 사원
	var mi := MeshInstance3D.new()
	mi.mesh = Town.holy(shape)
	mi.material_override = _arch_mat()
	mi.scale = Vector3.ONE * [0.4, 0.4, 0.55, 0.7, 0.84, 0.95][lv]
	mi.position = Vector3(x, maxf(hf.call(x, d - 6.0), hf.call(x, d)) + 0.4, -d)
	city.add_child(mi)


## 부두에 묶인 작은 배들(돛은 걷어 둠)과 잔교
static func _boats(root: Node3D, center: Vector3, rng: RandomNumberGenerator, low: bool) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Arch.M("7a5030", 2)
	var ring: Array = []
	for i in 9:   # 뱃머리·고물이 올라간 선체 단면
		var t := lerpf(-1.0, 1.0, i / 8.0)
		var hw := 2.3 * pow(1.0 - pow(absf(t), 2.6), 0.6)
		ring.append([t * 7.5, hw, 1.5 + t * t * 1.3])
	for i in 8:
		var a: Array = ring[i]
		var b: Array = ring[i + 1]
		for sd in [-1.0, 1.0]:
			var p := [Vector3(sd * a[1], a[2], a[0]), Vector3(sd * b[1], b[2], b[0]), Vector3(sd * b[1] * 0.45, -0.7, b[0] * 0.9), Vector3(sd * a[1] * 0.45, -0.7, a[0] * 0.9)]
			if sd > 0:
				_quad(s, p[1], p[0], p[3], p[2], wood)
				_quad(s, p[0], p[1], p[2], p[3], wood.darkened(0.35))
			else:
				_quad(s, p[0], p[1], p[2], p[3], wood)
				_quad(s, p[1], p[0], p[3], p[2], wood.darkened(0.35))
		_quad(s, Vector3(-a[1] * 0.9, 0.9, a[0]), Vector3(-b[1] * 0.9, 0.9, b[0]), Vector3(b[1] * 0.9, 0.9, b[0]), Vector3(a[1] * 0.9, 0.9, a[0]), Arch.M("a98256", 8))
	_cyl(s, Vector3(0, 0.8, 0.6), 0.2, 0.12, 12, Arch.M("8a6238", 8), 6)
	_box(s, Vector3(-3.6, 9.4, 0.4), Vector3(3.6, 9.65, 0.8), Arch.M("7a5430", 8))
	_box(s, Vector3(-3.3, 8.75, 0.3), Vector3(3.3, 9.45, 0.95), Arch.M("e6dcc2", 4))
	for q in [Vector3(-0.6, 0.9, -3), Vector3(0.7, 0.9, -2.2), Vector3(0, 0.9, 3.6)]:
		_box(s, q + Vector3(-0.6, 0, -0.6), q + Vector3(0.6, 1.1, 0.6), Arch.M("9b7040", 8))
	var xf: Array = []
	var tint: Array = []
	for i in 5 if low else 9:
		var x := -108.0 + i * 25.0 + rng.randf_range(-5, 5)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3) + (PI if rng.randf() < 0.5 else 0.0)), center + Vector3(x, -0.1, 27 + rng.randf_range(0, 5))))
		tint.append(Color(1, 1, 1).darkened(rng.randf() * 0.2))
	_multi(root, s.commit(), xf, tint, _arch_mat())
	var j := SurfaceTool.new()   # 나무 잔교
	j.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 14:
		_box(j, Vector3(-2.4, 0, k * 1.6), Vector3(2.4, 0.3, k * 1.6 + 1.45), Arch.M("8a6a44", 8).darkened(0.08 * (k % 3)))
	for k in 4:
		for sd in [-2.3, 2.3]:
			_cyl(j, Vector3(sd, -8, 1.0 + k * 6.5), 0.32, 0.30, 9.4, Arch.M("5a4028", 8), 6)
	var jx: Array = []
	var jt: Array = []
	for x in [-96.0, -46.0, 46.0, 92.0]:
		jx.append(Transform3D(Basis(), center + Vector3(x, 1.9, 15.5)))
		jt.append(Color(1, 1, 1))
	_multi(root, j.commit(), jx, jt, _arch_mat())


## 먼바다를 지나는 돛배: 불룩한 가로돛 두 폭과 뒤쪽 세모돛
static func _far_ship() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Arch.M("5f3d26", 2)
	var cloth := Arch.M("e9dfc4", 10)
	var prev: Array = []
	for i in 9:
		var t := lerpf(-1.0, 1.0, i / 8.0)
		var cur := [t * 8.0, 2.2 * pow(1.0 - pow(absf(t), 2.8), 0.6), 2.2 + t * t * 1.5 + (1.2 if t > 0.5 else 0.0)]
		if not prev.is_empty():
			for sd: float in [-1.0, 1.0]:
				var a := Vector3(sd * prev[1], prev[2], prev[0])
				var b := Vector3(sd * cur[1], cur[2], cur[0])
				var c := Vector3(sd * cur[1] * 0.5, -1, cur[0] * 0.9)
				var d := Vector3(sd * prev[1] * 0.5, -1, prev[0] * 0.9)
				Arch.quad(s, b, a, d, c, wood)
				Arch.quad(s, a, b, c, d, wood)
			Arch.quad(s, Vector3(-prev[1], prev[2] - 0.5, prev[0]), Vector3(prev[1], prev[2] - 0.5, prev[0]), Vector3(cur[1], cur[2] - 0.5, cur[0]), Vector3(-cur[1], cur[2] - 0.5, cur[0]), Arch.M("8a6238", 8))
		prev = cur
	for m in [[-3.6, 13.0, 3.4], [0.8, 15.5, 4.2]]:
		Arch.cyl(s, Vector3(0, 1, m[0]), 0.22, 0.12, m[1], Arch.M("6a4a30", 4), 6)
		for f in 2:   # 돛 두 단
			var y0: float = 4.2 + f * (m[1] - 5.0) * 0.52
			var y1: float = y0 + (m[1] - 5.0) * 0.47
			var w: float = m[2] * (1.0 - f * 0.22)
			for k in 5:
				var u0 := k / 5.0
				var u1 := (k + 1) / 5.0
				var p0 := Vector3(0, lerpf(y0, y1, u0), m[0] - 0.3 - sin(u0 * PI) * 1.2)
				var p1 := Vector3(0, lerpf(y0, y1, u1), m[0] - 0.3 - sin(u1 * PI) * 1.2)
				var w0 := Vector3(w * (1.0 - u0 * 0.12), 0, 0)
				var w1 := Vector3(w * (1.0 - u1 * 0.12), 0, 0)
				Arch.quad(s, p1 - w1, p1 + w1, p0 + w0, p0 - w0, cloth)
				Arch.quad(s, p1 + w1, p1 - w1, p0 - w0, p0 + w0, cloth)
	Arch.cyl(s, Vector3(0, 2, 5.2), 0.15, 0.08, 9, Arch.M("6a4a30", 4), 5)
	for sd in 2:
		var tri := [Vector3(0, 10.6, 6.0), Vector3(0.4, 3.6, 8.6), Vector3(0, 3.8, 2.6)]
		if sd: Arch.tri(s, tri[0], tri[1], tri[2], cloth)
		else: Arch.tri(s, tri[0], tri[2], tri[1], cloth)
	return s.commit()
