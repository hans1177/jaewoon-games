extends RefCounted
## 지형·식생(절차적). 항구마다 data/landforms.json 이 지형(form)·해안(coast)·식생(veg)을 정한다. 화면용이라 항해·경제에 영향 없다.

# 땅빛 두 가지, 바위색, 모래색, 눈 시작 높이(0=없음), 층무늬 세기
const ROCK := {"chalk": "d8d2c0", "karst": "8f8d80", "volcano": "4b443e", "mesa": "a5683f", "dune": "b98d5a", "table": "857a6c", "fjord": "6f7072", "alps": "77746f"}
const VEG := {
	"temperate": {"ground": ["6f8a45", "8a9450"], "trees": [["round", 6], ["birch", 2], ["pine", 1]], "low": ["bush", "grass"], "dense": 1.0, "far": 0},
	"med": {"ground": ["97955a", "aa9c66"], "trees": [["cypress", 3], ["umbrella", 3], ["olive", 4]], "low": ["bush", "grass"], "dense": 0.55, "far": 0},
	"boreal": {"ground": ["64794a", "7a8154"], "trees": [["spruce", 7], ["birch", 2], ["pine", 1]], "low": ["bush", "grass"], "dense": 1.5, "far": 4},
	"heath": {"ground": ["7c7f4c", "8d7a58"], "trees": [["birch", 1], ["round", 1]], "low": ["grass", "bush"], "dense": 0.25, "far": 0},
	"eastasia": {"ground": ["6a8646", "84935a"], "trees": [["pine", 6], ["round", 4], ["bamboo", 1]], "low": ["bush", "grass"], "dense": 1.1, "far": 1},
	"bamboo": {"ground": ["5f8a44", "7d9650"], "trees": [["bamboo", 5], ["round", 3], ["pine", 1], ["banana", 1]], "low": ["bush", "fern"], "dense": 1.2, "far": 0},
	"jungle": {"ground": ["4c7a38", "5f8842"], "trees": [["jungle", 5], ["palm", 3], ["banana", 3], ["round", 3]], "low": ["fern", "fern", "bush"], "dense": 2.0, "far": 0},
	"palm": {"ground": ["7f9450", "a89a62"], "trees": [["palm", 7], ["banana", 2], ["round", 1]], "low": ["fern", "grass"], "dense": 0.9, "far": 3},
	"savanna": {"ground": ["a89858", "b9a062"], "trees": [["acacia", 6], ["baobab", 2], ["palm", 1]], "low": ["grass", "grass", "bush"], "dense": 0.4, "far": 0},
	"eucalypt": {"ground": ["93925a", "a48f60"], "trees": [["gum", 6], ["acacia", 1]], "low": ["grass", "bush"], "dense": 0.8, "far": 0},
	"desert": {"ground": ["c4a674", "b8955f"], "trees": [["palm", 5], ["acacia", 1]], "low": ["grass"], "dense": 0.16, "far": -1},
}
static var _forms: Dictionary = {}


## 진짜 언덕(data/port_relief.json, tools/port_relief.py): 항구 둘레의 실제 고도 자료. 없으면 빈 배열 → 예전처럼 만든 언덕
static var _relief: Dictionary = {}
static func relief(pid: String) -> PackedFloat32Array:
	if _relief.is_empty() and FileAccess.file_exists("res://data/port_relief.json"):
		_relief = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_relief.json"))
	var out := PackedFloat32Array()
	if not _relief.get("ports", {}).has(pid): return out
	var raw := Marshalls.base64_to_raw(str(_relief.ports[pid].g))
	for b in raw: out.append(-9.0 if b == 0 else 68.0 * (1.0 - exp(-pow((b - 1) / 4.0, 2.0) / 150.0)))   # 칸 값 = 4√미터 + 1, 0 = 물
	return out

## 도시 자리(x, 부두 뒤로 z)의 높이. 먼 땅을 줄여 담으므로 높은 산은 완만히 눌러 준다. 물이면 음수
static func lift(g: PackedFloat32Array, x: float, z: float) -> float:
	var nx := int(_relief.nx)
	var nz := int(_relief.nz)
	var u := clampf((x / 330.0 * 0.5 + 0.5) * (nx - 1), 0.0, nx - 1.001)
	var v := clampf((0.08 + 0.92 * maxf(z, -28.0) / 330.0) * (nz - 1), 0.0, nz - 1.001)
	var i := int(u)
	var j := int(v)
	var f := u - i
	var k := v - j
	f = f * f * (3.0 - 2.0 * f)
	k = k * k * (3.0 - 2.0 * k)
	var a := j * nx + i
	return lerpf(lerpf(g[a], g[a + 1], f), lerpf(g[a + nx], g[a + nx + 1], f), k)


static func spec(pid: String) -> Dictionary:
	if _forms.is_empty():
		var f := FileAccess.open("res://data/landforms.json", FileAccess.READ)
		if f:
			_forms = JSON.parse_string(f.get_as_text())
	return _forms.get(pid, {"form": "hills", "coast": "beach", "veg": "temperate"})


## 물빛 [깊은 곳, 얕은 곳, 물마루에 비치는 빛]
static func water(sp: Dictionary) -> Array:
	if sp.coast == "marsh":
		return ["34423c", "716a4c", "7f8a62"]        # 강 하구: 흙탕물
	match str(sp.veg):
		"jungle", "palm":
			return ["0f4660", "3faea8", "54c4b4"]
		"med", "desert", "eucalypt":
			return ["173d54", "33858f", "55a5a4"]
		"savanna":
			return ["1a4a56", "4a9088", "62ab98"]
		"eastasia", "bamboo":
			return ["1c4452", "4d877c", "68a590"]
	return ["1f3b46", "4a6d6a", "6b9488"]               # 북해·북대서양: 회녹색


static func terrain_mat(sp: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("tex", load("res://assets/env/mat_color.webp"))
	m.set_shader_parameter("nrm", load("res://assets/env/mat_normal.webp"))
	var form := str(sp.form)
	m.set_shader_parameter("rock", Color(ROCK.get("chalk" if sp.coast == "chalk" else form, "80766a")))
	m.set_shader_parameter("beach", Color("4d4640") if form == "volcano" else (Color("e2cfa4") if sp.veg in ["palm", "jungle"] else Color("cbb488")))
	m.set_shader_parameter("snow", {"alps": 105.0, "fjord": 120.0, "volcano": 150.0}.get(form, 999.0) if sp.get("snow", false) else 999.0)
	m.set_shader_parameter("strata", {"mesa": 1.0, "table": 0.6, "karst": 0.35, "dune": 0.0}.get(form, 0.45 if sp.coast in ["chalk", "cliff"] else 0.2))
	return m


## 도시 양옆 곶(절벽·갯바위)의 높이. ax = |x|
static func headland(sp: Dictionary, x: float, z: float, nz: FastNoiseLite) -> float:
	var ax := absf(x)
	var n := nz.get_noise_2d(x * 3.0, z * 3.0)
	var hh: float = {"cliff": 34.0, "chalk": 38.0, "rocky": 13.0}.get(sp.coast, 0.0)
	if sp.form == "fjord":
		hh = 95.0
	elif sp.form == "alps":
		hh *= 1.3
	if hh <= 0.0:
		return 0.0
	hh *= 0.75 if x > 0 else 1.1
	var inland := z + (ax - 262.0) * 0.55 + n * 34.0
	var side := smoothstep(205.0, 262.0, ax + n * 22.0)
	return hh * side * smoothstep(-6.0, 9.0 if sp.form != "fjord" else 90.0, inland) * (0.72 + 0.5 * absf(nz.get_noise_2d(x * 1.6 + 300.0, z * 1.6)) * 1.6)


## 도시 뒤 먼 지형 높이
static func far_h(sp: Dictionary, x: float, z: float, rn: FastNoiseLite, nz: FastNoiseLite, cx: float) -> float:
	var t := (z - 300.0) / 800.0
	var rise := smoothstep(0.0, 0.5, t)
	var r := rn.get_noise_2d(x, z)
	var f := nz.get_noise_2d(x * 0.35, z * 0.35)
	match str(sp.form):
		"flat":
			return 5.0 + 9.0 * (f + 0.4) * rise
		"hills":
			return 6.0 + rise * (52.0 + 60.0 * f + 12.0 * r) * (0.7 + 0.5 * t)
		"alps":
			return 6.0 + rise * (120.0 + 150.0 * r + 50.0 * f) * (0.55 + 0.95 * t)
		"fjord":
			var wall := smoothstep(110.0, 520.0, absf(x - cx * 0.4))
			return 6.0 + maxf(smoothstep(-0.2, 0.25, t) * wall, smoothstep(0.55, 0.95, t) * 0.8) * (185.0 + 95.0 * r + 40.0 * f)
		"volcano":
			var d := Vector2(x - cx, z - 820.0)
			var q := clampf(1.0 - d.length() / 700.0, 0.0, 1.0)
			var gully := sin(d.angle() * 17.0 + f * 5.0) * 9.0 * q * (1.0 - q) * 4.0
			var cone := 285.0 * pow(q, 1.75) + gully
			if q > 0.93:   # 분화구
				cone -= (q - 0.93) * 700.0
			return 5.0 + rise * (18.0 + 26.0 * f + 14.0 * r) + cone * smoothstep(-0.05, 0.25, t)
		"table":
			var m := smoothstep(-0.10, 0.02, f * 0.5 + 0.22 - absf(x - cx) / 1100.0 + (t - 0.45) * 0.5)
			return 6.0 + rise * (22.0 + 18.0 * f) + m * (165.0 + 5.0 * r) * (0.75 + 0.25 * smoothstep(0.0, 1.0, m)) * smoothstep(0.1, 0.42, t)
		"mesa":
			var v := clampf((f + 0.42) * 1.25 + r * 0.16, 0.0, 1.0) * 5.0
			return 4.0 + rise * 26.0 * (floorf(v) + smoothstep(0.62, 0.95, v - floorf(v)))
		"dune":
			var w := x + 46.0 * sin(z * 0.012) + 80.0 * f
			var s := fposmod(w * 0.0085 + z * 0.0026, 1.0)
			return 5.0 + rise * (30.0 * (s / 0.72 if s < 0.72 else (1.0 - s) / 0.28) * (0.6 + 0.6 * f) + 18.0 * (f + 0.5))
		"karst":
			var h := 6.0 + 10.0 * rise * (f + 0.4)
			var g := Vector2(floorf(x / 120.0), floorf(z / 120.0))
			for i in 3:
				for j in 3:
					var c := g + Vector2(i - 1, j - 1)
					var a := fposmod(sin(c.x * 127.1 + c.y * 311.7) * 43758.5, 1.0)
					var b := fposmod(sin(c.x * 269.5 + c.y * 183.3) * 43758.5, 1.0)
					if a < 0.35:
						continue
					var p := (c + Vector2(0.25 + 0.5 * a, 0.25 + 0.5 * b)) * 120.0
					var q := p.distance_to(Vector2(x, z)) / (38.0 + 26.0 * b) + f * 0.22
					if q < 1.0:
						h = maxf(h, 6.0 + (70.0 + 110.0 * a) * pow(1.0 - pow(q, 3.6), 0.7))
			return h
	return 6.0 + rise * (72.0 + 78.0 * r + 34.0 * f) * (0.65 + 0.8 * t)   # ridge


static func far_land(city: Node3D, sp: Dictionary, nz: FastNoiseLite, rng: RandomNumberGenerator, low: bool, leaves: ShaderMaterial) -> void:
	var rn := FastNoiseLite.new()
	rn.seed = nz.seed + 11
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = 5
	rn.frequency = 0.0017
	var cx := rng.randf_range(-260.0, 260.0)
	var veg: Dictionary = VEG[sp.veg]
	var g0 := Color(veg.ground[0])
	var g1 := Color(veg.ground[1])
	var nx := 110 if low else 260
	var nr := 22 if low else 60
	var hs := PackedFloat32Array()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nr + 1:
		for i in nx + 1:
			var x := lerpf(-1500, 1500, float(i) / nx)
			var z := 296.0 + 804.0 * pow(float(j) / nr, 1.25)
			var h := lerpf(-8.0, far_h(sp, x, z, rn, nz, cx), smoothstep(1500.0, 1150.0, absf(x)))
			hs.append(h)
			var c := g0.lerp(g1, clampf(nz.get_noise_2d(x * 2.0, z * 2.0) + 0.5, 0, 1))
			c.a = 0.0
			s.set_color(c)
			s.add_vertex(Vector3(x, h, -z))
	for j in nr:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2]:
				s.add_index(k)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = terrain_mat(sp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(mi)
	if int(veg.far) < 0:
		return
	# 먼 숲: 나무 한 그루가 카드 두 장
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a: float in [0.3, 1.9]:
		card(t, Vector3(0, 4.6, 0), Vector3(cos(a), 0, sin(a)) * 5.0, Vector3.UP * 5.2, int(veg.far) if int(veg.far) != 3 else 0, Vector3(0, 1, 0), Color(1, 1, 1), 0.95)
	var xf: Array = []
	var tint: Array = []
	for i in int((900 if low else 4200) * clampf(float(veg.dense), 0.2, 1.4)):
		var x := rng.randf_range(-900, 900)
		var z := 300.0 + 480.0 * pow(rng.randf(), 1.4)
		var h := far_h(sp, x, z, rn, nz, cx)
		var slope := absf(far_h(sp, x + 6.0, z, rn, nz, cx) - h) + absf(far_h(sp, x, z + 6.0, rn, nz, cx) - h)
		if h < 5.0 or h > 130.0 or slope > 8.0 or nz.get_noise_2d(x * 1.5, z * 1.5) < rng.randf_range(-0.5, 0.1) - (0.4 if float(veg.dense) > 1.0 else 0.0):
			continue
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1, rng.randf_range(0.8, 1.3), 1) * rng.randf_range(0.8, 1.6)), Vector3(x, h - 0.5, -z)))
		var q := rng.randf_range(0.66, 0.98)
		tint.append(Color(q, q, q * 0.95))
	multi(city, t.commit(), xf, tint, leaves, false)


static func multi(parent: Node3D, mesh: Mesh, xf: Array, tint: Array, mat: Material, shadow := true, extra := false) -> void:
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
	n.material_override = mat
	if extra:
		n.add_to_group("extra_detail")   # 느린 기기에서 먼저 끄는 것
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)


## ---------- 나무 ----------
## 잎 카드 한 장. cell: 0 넓은잎 1 솔잎 2 측백 3 야자 / 4 가문비 5 대나무 6 큰잎·고사리 7 풀
static func card(s: SurfaceTool, o: Vector3, r: Vector3, u: Vector3, cell: int, core: Vector3, tint: Color, occ: float) -> void:
	var uv0 := Vector2((cell % 4) * 0.25, (cell / 4) / 3.0)
	var c := tint
	for k in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]:
		var p: Vector3 = o + r * float(k[0]) + u * float(k[1])
		c.a = clampf(occ * (1.0 if k[1] > 0 else 0.70), 0.0, 1.0)
		s.set_color(c)
		# Keep UV interpolation inside each source atlas cell; shaders pad mip footprints.
		var local_uv := Vector2((k[0] + 1) * 0.5, (1 - k[1]) * 0.5)
		s.set_uv(uv0 + (Vector2(0.009, 0.009) + local_uv * 0.982) * Vector2(0.25, 1.0 / 3.0))
		s.set_normal((p - core).normalized())
		s.add_vertex(p)


static func trunk(s: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, n := 6) -> void:
	for i in n:
		var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		for v in [[b + d1 * r1, d1, 1], [b + d0 * r1, d0, 1], [a + d0 * r0, d0, 0], [b + d1 * r1, d1, 1], [a + d0 * r0, d0, 0], [a + d1 * r0, d1, 0]]:
			s.set_color(col)
			s.set_uv(Vector2(2, v[2]))
			s.set_normal(v[1])
			s.add_vertex(v[0])


## 공·납작공 모양으로 잎 무더기를 두른다
static func crown(s: SurfaceTool, c: Vector3, rad: Vector3, n: int, w: float, cell: int, tint: Color, rng: RandomNumberGenerator) -> void:
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var ra := Vector3(cos(a + 1.2 + rng.randf()), rng.randf_range(-0.25, 0.25), sin(a + 1.2 + rng.randf())).normalized()
		var ua := ra.cross(d).normalized()
		if ua.y < 0.0:
			ua = -ua
		var q := w * rng.randf_range(0.8, 1.2)
		card(s, c + d * rad * rng.randf_range(0.75, 1.0), ra * q, (ua * 0.6 + Vector3.UP * 0.5).normalized() * q, cell, c - Vector3.UP * rad.y * 0.4, tint, 0.72 + 0.28 * y)


static func fronds(s: SurfaceTool, p: Vector3, n: int, ln: float, w: float, cell_y: float, rng: RandomNumberGenerator, droop := 3.6) -> void:
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := dir.cross(Vector3.UP)
		var rise := rng.randf_range(-0.25, 0.75)
		var pts: Array = []
		for k in 5:
			var t := k / 4.0
			pts.append(p + (dir * t + Vector3.UP * (t * rise * 0.87 - t * t * droop / 4.6)) * ln)
		for k in 4:
			for v in [[k, -1], [k + 1, -1], [k + 1, 1], [k, -1], [k + 1, 1], [k, 1]]:
				s.set_color(Color(0.95, 1, 0.85, 0.70 + 0.3 * v[0] / 4.0))
				s.set_uv(Vector2(0.75 + 0.25 * v[0] / 4.0, (cell_y + 0.25 * v[1]) * 2.0 / 3.0))
				s.set_normal((Vector3.UP * 1.2 + dir * 0.5).normalized())
				s.add_vertex((pts[v[0]] as Vector3) + side * w * float(v[1]) - Vector3.UP * 0.35 * w / 1.5)


static func tree(kind: String, rng: RandomNumberGenerator) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color("6a5038")
	var W := Color(1, 1, 1)
	match kind:
		"palm":
			var p := Vector3.ZERO
			for k in 6:
				var q := Vector3(k * k * 0.055, (k + 1) * 1.8, 0)
				trunk(s, p, q, 0.36 - k * 0.03, 0.30 - k * 0.03, Color("8a745a").darkened(0.12 * (k % 2)))
				p = q
			fronds(s, p, 15, 4.6, 1.5, 0.25, rng)
		"banana":
			for q: Vector3 in [Vector3(0, 0, 0), Vector3(1.2, 0, 0.7), Vector3(-0.9, 0, 0.9)]:
				trunk(s, q, q + Vector3.UP * 2.2, 0.22, 0.16, Color("7f8a4c"), 5)
				for i in 4:
					var a := TAU * i / 4.0 + q.x
					card(s, q + Vector3(0, 3.4, 0), Vector3(cos(a), 0, sin(a)) * 2.1, Vector3.UP * 1.9, 6, q + Vector3.UP, W, 0.95)
		"cypress":
			trunk(s, Vector3.ZERO, Vector3(0, 2, 0), 0.25, 0.2, bark)
			for k in 7:
				var y := 1.6 + k * 1.35
				for i in 3:
					var a := PI * i / 3.0 + k * 0.7
					card(s, Vector3(0, y, 0), Vector3(cos(a), 0, sin(a)) * [0.95, 1.25, 1.3, 1.2, 1.0, 0.75, 0.45][k], Vector3.UP * 1.35, 2, Vector3(0, y - 0.6, 0), Color(0.85, 0.95, 0.85), 0.62 + k * 0.05)
		"spruce":
			trunk(s, Vector3.ZERO, Vector3(0, 9, 0), 0.30, 0.08, Color("5a4434"))
			for k in 8:
				var y := 1.7 + k * 1.25
				var w := 3.1 * (1.0 - k / 8.6)
				for i in 4:
					var a := PI * i / 4.0 + k * 0.6
					card(s, Vector3(0, y, 0), Vector3(cos(a), 0, sin(a)) * w, Vector3.UP * maxf(1.35, w * 0.62), 4, Vector3(0, y - 1.4, 0), W, 0.66 + k * 0.045)
		"pine":
			var p := Vector3.ZERO
			for k in 5:
				var q := Vector3(sin(k * 1.3) * 0.7, (k + 1) * 1.7, cos(k * 1.7) * 0.4)
				trunk(s, p, q, 0.36 - k * 0.05, 0.31 - k * 0.05, Color("7a4f38"))
				p = q
				if k >= 1:
					for i in 4:
						var a := TAU * i / 4.0 + k * 1.1
						var d := Vector3(cos(a), 0, sin(a))
						var o := q + d * (2.0 - k * 0.3) + Vector3.UP * rng.randf_range(-0.2, 0.4)
						var w := 2.1 - k * 0.22
						card(s, o, d.cross(Vector3.UP) * w, Vector3.UP * w * 0.55, 1, q - Vector3.UP, W, 0.62 + k * 0.08)
						card(s, o, d.cross(Vector3.UP) * w, d * w * 0.9 + Vector3.UP * 0.25, 1, q - Vector3.UP * 2.0, W, 0.72 + k * 0.06)
		"umbrella":   # 우산소나무
			trunk(s, Vector3.ZERO, Vector3(0.4, 6.4, 0), 0.38, 0.22, Color("7d5a44"))
			for i in 5:
				var d := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0))
				trunk(s, Vector3(0.4, 6.0, 0), Vector3(0.4, 7.6, 0) + d * 2.0, 0.14, 0.07, Color("7d5a44"), 4)
			crown(s, Vector3(0.4, 8.0, 0), Vector3(3.2, 0.9, 3.2), 20, 1.7, 1, Color(0.95, 1, 0.9), rng)
		"olive":
			trunk(s, Vector3.ZERO, Vector3(0.3, 1.8, 0), 0.42, 0.25, Color("8a7c68"))
			crown(s, Vector3(0.2, 3.0, 0), Vector3(1.7, 1.2, 1.7), 13, 1.05, 0, Color(0.92, 0.95, 1.0), rng)
		"birch":
			trunk(s, Vector3.ZERO, Vector3(0.2, 6.5, 0), 0.20, 0.09, Color("d8d4c8"))
			crown(s, Vector3(0.1, 6.0, 0), Vector3(1.6, 3.0, 1.6), 18, 1.15, 0, Color(1.0, 1.0, 0.75), rng)
		"gum":        # 유칼립투스: 흰 줄기·듬성한 잎
			trunk(s, Vector3.ZERO, Vector3(0.5, 5.5, 0), 0.36, 0.24, Color("cfc2ae"))
			for q: Vector3 in [Vector3(2.0, 8.2, 0.6), Vector3(-1.4, 7.6, -0.8), Vector3(0.6, 9.6, -0.4)]:
				trunk(s, Vector3(0.5, 5.2, 0), q, 0.2, 0.08, Color("cfc2ae"), 5)
				crown(s, q, Vector3(1.5, 0.9, 1.5), 9, 1.2, 0, Color(0.85, 0.92, 0.88), rng)
		"jungle":     # 큰키나무: 곧은 줄기 + 버팀뿌리 + 넓은 수관 + 덩굴
			trunk(s, Vector3.ZERO, Vector3(0, 9.5, 0), 0.55, 0.32, Color("7c6a54"))
			for i in 4:
				var d := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
				trunk(s, d * 1.3, Vector3(0, 2.2, 0), 0.22, 0.1, Color("7c6a54"), 4)
			crown(s, Vector3(0, 11.0, 0), Vector3(3.8, 1.9, 3.8), 24, 2.1, 0, Color(0.72, 0.92, 0.70), rng)
			for i in 4:
				var d := Vector3(cos(i * 1.7), 0, sin(i * 1.7))
				card(s, d * 2.6 + Vector3(0, 8.0, 0), d.cross(Vector3.UP) * 0.9, Vector3.UP * 2.0, 5, Vector3(0, 8, 0), Color(0.7, 0.85, 0.65), 0.7)
		"bamboo":
			for i in 9:
				var o := Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3))
				var e := o * 1.9 + Vector3.UP * rng.randf_range(6.5, 9.5)
				trunk(s, o, e, 0.09, 0.05, Color("9aa65a"), 4)
				for k in 2:
					var a := rng.randf() * TAU
					card(s, o.lerp(e, 0.72 + 0.25 * k), Vector3(cos(a), 0, sin(a)) * 1.3, Vector3.UP * 1.4, 5, Vector3(0, 5, 0), W, 0.8 + 0.15 * k)
		"acacia":
			trunk(s, Vector3.ZERO, Vector3(0.2, 2.6, 0), 0.30, 0.22, Color("6f5640"))
			for i in 5:
				var d := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0))
				trunk(s, Vector3(0.2, 2.4, 0), Vector3(0.2, 5.2, 0) + d * 2.4, 0.15, 0.06, Color("6f5640"), 4)
			crown(s, Vector3(0.2, 5.6, 0), Vector3(3.8, 0.55, 3.8), 20, 1.7, 0, Color(0.95, 0.95, 0.72), rng)
		"baobab":
			trunk(s, Vector3.ZERO, Vector3(0, 5.5, 0), 1.5, 1.15, Color("93806c"), 10)
			for i in 7:
				var d := Vector3(cos(TAU * i / 7.0), 0, sin(TAU * i / 7.0))
				var e := Vector3(0, 7.8 + (i % 3) * 0.7, 0) + d * 2.6
				trunk(s, Vector3(0, 5.2, 0) + d * 0.5, e, 0.42, 0.10, Color("93806c"), 5)
				crown(s, e, Vector3(0.7, 0.4, 0.7), 3, 0.95, 0, Color(0.9, 0.95, 0.75), rng)
		"mangrove":   # 물에 선 받침뿌리
			for i in 8:
				var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
				trunk(s, d * 1.7 - Vector3.UP * 1.5, Vector3(0, 1.8, 0) + d * 0.2, 0.09, 0.07, Color("5e4a3a"), 4)
			crown(s, Vector3(0, 3.4, 0), Vector3(2.4, 1.3, 2.4), 15, 1.4, 0, Color(0.72, 0.9, 0.66), rng)
		"reed", "grass":
			for i in 3:
				var a := PI * i / 3.0
				card(s, Vector3(0, 0.75 if kind == "grass" else 1.4, 0), Vector3(cos(a), 0, sin(a)) * (0.9 if kind == "grass" else 1.5), Vector3.UP * (0.8 if kind == "grass" else 1.5), 7, Vector3(0, -2, 0), W, 1.0)
		"fern":
			for i in 3:
				var a := PI * i / 3.0
				card(s, Vector3(0, 0.72, 0), Vector3(cos(a), 0, sin(a)) * 1.15, Vector3.UP * 0.80, 8, Vector3(0, -1.5, 0), W, 0.95)
		"herb":
			for i in 2:
				var a := PI * i / 2.0 + 0.3
				card(s, Vector3(0, 0.45, 0), Vector3(cos(a), 0, sin(a)) * 0.6, Vector3.UP * 0.5, 9, Vector3(0, -2, 0), W, 1.0)
		"oak":        # 가까이서 보는 활엽수: 갈라진 큰 가지 + 크기가 다른 잎 뭉치 여럿
			trunk(s, Vector3.ZERO, Vector3(0.1, 0.7, 0), 0.62, 0.42, bark, 10)
			trunk(s, Vector3(0.1, 0.7, 0), Vector3(0.25, 3.0, 0.1), 0.42, 0.34, bark, 10)
			for i in 7:
				var a := i * 2.39996
				var up := 4.2 + (i % 4) * 0.95
				var e := Vector3(cos(a) * (2.4 - (i % 4) * 0.35), up, sin(a) * (2.4 - (i % 4) * 0.35))
				var mid := Vector3(0.25, 2.8, 0.1).lerp(e, 0.5) + Vector3.UP * 0.25
				trunk(s, Vector3(0.25, 2.8, 0.1), mid, 0.20, 0.13, bark, 6)
				trunk(s, mid, e, 0.13, 0.05, bark, 5)
				var r := rng.randf_range(0.95, 1.45)
				crown(s, e + Vector3.UP * 0.2, Vector3(r, r * 0.62, r), 11, rng.randf_range(0.75, 1.0), 0, Color(rng.randf_range(0.86, 1.0), 1.0, rng.randf_range(0.75, 0.95)), rng)
			crown(s, Vector3(0.2, 7.3, 0), Vector3(1.3, 0.8, 1.3), 10, 0.9, 0, W, rng)
		"bush":
			crown(s, Vector3(0, 0.7, 0), Vector3(0.9, 0.5, 0.9), 7, 0.85, 0, Color(0.85, 0.92, 0.8), rng)
		_:
			trunk(s, Vector3.ZERO, Vector3(0.1, 3.4, 0), 0.42, 0.28, bark)
			crown(s, Vector3(0, 4.8, 0), Vector3(2.2, 1.7, 2.2), 24, 1.5, 0, W, rng)
	return s.commit()


static func plants(city: Node3D, hf: Callable, sp: Dictionary, rng: RandomNumberGenerator, low: bool, mat: ShaderMaterial, shun := Callable()) -> void:
	var veg: Dictionary = VEG[sp.veg]
	var bag: Array = []
	for e in veg.trees:
		for i in int(e[1]):
			bag.append(e[0])
	var X := {}
	var T := {}
	var add := func(k: String, p: Vector3, sc: float) -> void:
		if not X.has(k):
			X[k] = []
			T[k] = []
		if shun.is_valid() and shun.call(p.x, -p.z): return   # 물길과 길 위에는 안 난다
		X[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1, rng.randf_range(0.85, 1.2), 1) * sc), p))
		var t := rng.randf_range(0.72, 1.0)
		T[k].append(Color(t * rng.randf_range(0.88, 1.0), t, t * rng.randf_range(0.8, 0.95)))
	var grove := FastNoiseLite.new()
	grove.seed = rng.randi() % 9999
	grove.frequency = 0.012
	var dense: float = veg.dense
	for i in int((340 if low else 1700) * dense):
		var x := rng.randf_range(-540, 540)
		var z := rng.randf_range(-60, 325)
		var h: float = hf.call(x, z)
		var town := absf(x) < 195.0 and z < 205.0
		if h < 3.4 or (town and (z < 6.0 or rng.randf() < 0.80)):
			continue
		var slope := absf(float(hf.call(x + 3.0, z)) - h) + absf(float(hf.call(x, z + 3.0)) - h)
		if slope > 4.6 or (not town and dense < 1.4 and grove.get_noise_2d(x, z) < rng.randf_range(-0.3, 0.25)):
			continue
		add.call(bag[rng.randi() % bag.size()], Vector3(x, h - 0.3, -z), rng.randf_range(0.65, 1.25))
	for i in 120 if low else 700:   # 덤불·풀(항구에서는 멀어서 조금만)
		var x := rng.randf_range(-330, 330)
		var z := rng.randf_range(-40, 230)
		var h: float = hf.call(x, z)
		if h > 2.9 and not (absf(x) < 130.0 and z < 4.0):
			add.call(veg.low[rng.randi() % veg.low.size()], Vector3(x, h - 0.15, -z), rng.randf_range(0.7, 1.6))
	if sp.coast == "marsh":
		var k := "mangrove" if sp.veg in ["jungle", "palm"] else "reed"
		for i in 60 if low else 260:
			var x := rng.randf_range(128, 330) * (1.0 if rng.randf() < 0.5 else -1.0)
			var z := rng.randf_range(-14, 14)
			add.call(k, Vector3(x, maxf(float(hf.call(x, z)), -0.6), -z), rng.randf_range(0.8, 1.4))
	for k in X:   # 앞쪽 나무만 그림자를 드리운다(먼 나무 그림자는 안 보이는데 값이 비쌌음)
		var tiny: bool = k in ["grass", "fern", "bush", "reed"]
		var near := [[], []]
		var away := [[], []]
		for i in X[k].size():
			var g: Array = near if not tiny and -(X[k][i] as Transform3D).origin.z < 95.0 else away
			g[0].append(X[k][i])
			g[1].append(T[k][i])
		var m := tree(k, rng)
		multi(city, m, near[0], near[1], mat, true)
		multi(city, m, away[0], away[1], mat, false, tiny)


## 갯바위·바위섬: 울퉁불퉁한 돌덩이
static func rocks(city: Node3D, sp: Dictionary, rng: RandomNumberGenerator, low: bool, mat: ShaderMaterial) -> void:
	if sp.coast in ["beach", "marsh"] and sp.form != "karst":
		return
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi() % 999
	nz.frequency = 0.55
	for v in 3:
		var tall := 2.6 if sp.form == "karst" or (v == 0 and sp.coast in ["cliff", "chalk"]) else 0.75
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 14
		for j in 9:
			for i in n + 1:
				var a := TAU * (i % n) / n
				var ph := lerpf(-0.5, PI * 0.5, j / 8.0)
				var d := Vector3(cos(a) * cos(ph), sin(ph), sin(a) * cos(ph))
				var r := 1.0 + nz.get_noise_3dv(d * 2.2 + Vector3(v * 9, 0, 0)) * 0.75
				s.set_color(Color(0.35, 0.42, 0.22, 0))
				s.add_vertex(Vector3(d.x * r, d.y * r * tall, d.z * r) * 5.0)
		for j in 8:
			for i in n:
				var a := j * (n + 1) + i
				for k in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
					s.add_index(k)
		s.generate_normals()
		var xf: Array = []
		var tint: Array = []
		for i in 5 if low else 13:
			var sd := 1.0 if rng.randf() < 0.5 else -1.0
			var x := sd * rng.randf_range(150, 420)
			var z := rng.randf_range(4, 22) + (absf(x) - 150.0) * 0.16
			var sc := rng.randf_range(0.35, 1.1) * (1.6 if tall > 1.0 and i < 2 else 0.8)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * sc), Vector3(x, -1.0, z)))
			tint.append(Color(1, 1, 1))
		multi(city, s.commit(), xf, tint, mat)


## 갈매기 떼(날개짓은 셰이더)와 먼바다 돛배
static func life(root: Node3D, center: Vector3, rng: RandomNumberGenerator, low: bool, wood_mat: Material, far_ship: Mesh, bird_limit := -1, sail_limit := -1) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd: float in [-1.0, 1.0]:
		for q in [[Vector3(0, 0, -0.30), Vector3(sd * 0.75, 0.10, -0.22), Vector3(0, 0, 0.22), "f2f2ee"], [Vector3(sd * 0.75, 0.10, -0.22), Vector3(sd * 0.70, 0.08, 0.10), Vector3(0, 0, 0.22), "dfe2e2"], [Vector3(sd * 0.75, 0.10, -0.22), Vector3(sd * 1.55, 0.02, 0.08), Vector3(sd * 0.70, 0.08, 0.10), "6d7376"]]:
			for v in [q[0], q[1], q[2]]:
				s.set_color(Color(q[3]))
				s.set_normal(Vector3.UP)
				s.add_vertex(v)
	for v in [Vector3(-0.09, 0, 0.1), Vector3(0.09, 0, 0.1), Vector3(0, 0, -0.62), Vector3(-0.09, 0, 0.1), Vector3(0.09, 0, 0.1), Vector3(0, 0, 0.62)]:
		s.set_color(Color("f7f7f2"))
		s.set_normal(Vector3.UP)
		s.add_vertex(v)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/gull.gdshader")
	var xf: Array = []
	var tint: Array = []
	for i in (bird_limit if bird_limit >= 0 else (10 if low else 26)):
		xf.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(1.0, 1.5)), center + Vector3(rng.randf_range(-90, 90), rng.randf_range(16, 40), rng.randf_range(10, 190))))
		tint.append(Color(rng.randf(), rng.randf(), rng.randf()))
	multi(root, s.commit(), xf, tint, bm, false)
	xf = []
	tint = []
	for i in (sail_limit if sail_limit >= 0 else 3):
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.9, 2.2)) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.7, 2.4)), center + Vector3((-1.0 if i % 2 else 1.0) * rng.randf_range(210, 420), 0, rng.randf_range(20, 130))))
		tint.append(Color(1, 1, 1))
	if not xf.is_empty(): multi(root, far_ship, xf, tint, wood_mat)
