extends Node3D
## 부두 시장 가판대(오너 2026-12-27 14:31). 꼴 여섯은 GPT 원화 assets/city/src/stall_<꼴>.png 을 보고 직접 지은 모양이고,
## 위에는 그 항구에서 정말 나는 물건이 놓인다. 발전도만큼 칸이 는다. 보이기만 한다(값·재고와 무관).
const Folk = preload("res://scripts/port_folk.gd")
const Ware = preload("res://scripts/stall_goods.gd")
const X := [19.5, -19.5, 25.6, -25.6, 31.7, -31.7]
const Z := -15.5
const WOOD := ["8d6b4c", "7c5d42", "9c7855", "6f543c"]
static var _types := {}

static func type_of(pid: String) -> String:
	if _types.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_growth.json")).ports
		for k in d: _types[k] = str(d[k].type)
	return str(_types.get(pid, "hill"))

func build(pid: String, level: int, low: bool) -> void:
	var h := heart(level, type_of(pid) == "axis")
	h.position = Vector3(0, 0, -11)
	add_child(h)
	var goods: Array = GameState.port(pid).get("produces", [])
	for i in mini(2 + level, 4 if low else X.size()):
		var n := one(type_of(pid), hash(pid) + i * 7, [goods[i % goods.size()], goods[(i + 1) % goods.size()]] if not goods.is_empty() else [], low)
		n.position = Vector3(X[i], 0, Z + sin(i * 2.3) * 0.5)
		n.rotation.y = -signf(X[i]) * 0.10 + sin(i * 5.1) * 0.05
		n.scale = Vector3.ONE * 1.12
		add_child(n)

## 결이 가장 긴 쪽으로 가는 널
static func _slab(s: SurfaceTool, lo: Vector3, hi: Vector3, c: Color) -> void:
	var e := hi - lo
	var g := 0 if e.x >= e.y and e.x >= e.z else (1 if e.y >= e.z else 2)
	var o := Vector2(lo.x * 3.7 + lo.z * 1.3, lo.y * 5.3 + lo.z * 2.1 + lo.x * 1.9)
	for f in [[0, 1, 2], [1, 2, 0], [2, 0, 1]]:
		for k in 2:
			var q: Array = []
			for w in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var v := Vector3.ZERO
				v[f[0]] = hi[f[0]] if k == 1 else lo[f[0]]
				v[f[1]] = lo[f[1]] + e[f[1]] * w[0]
				v[f[2]] = lo[f[2]] + e[f[2]] * w[1]
				q.append(v)
			for t in ([0, 2, 1, 0, 3, 2] if k == 1 else [0, 1, 2, 0, 2, 3]):
				var p: Vector3 = q[t]
				var side: float = p[(g + 1) % 3] + p[(g + 2) % 3]
				s.set_smooth_group(-1)
				s.set_color(c)
				s.set_uv(Vector2(p[g] * 0.30, side * 0.22) + o)
				s.add_vertex(p)

## 광장 한가운데: 1 두레박 우물 → 2 지붕 우물 → 3 돌기둥비 → 4 돌 분수 → 5 이 층 분수. 둘레에 앉은 돌
static func heart(level: int, asia := false) -> Node3D:
	var W := SurfaceTool.new()
	var P := SurfaceTool.new()
	for s in [W, P]: s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var st := Color("8d8474")
	var water := 0.0
	if level <= 2:
		for i in 14:   # 막돌 우물
			for y in 4:
				var a := TAU * (i + 0.5 * (y % 2)) / 14.0
				var c := Vector3(cos(a) * 0.95, y * 0.23, sin(a) * 0.95)
				Folk._lathe(P, c, [[0.0, 0.16], [0.05, 0.215], [0.17, 0.215], [0.225, 0.15], [0.225, 0.0]], st.darkened(r.randf() * 0.3), 7, 0.12, i + y)
		water = 0.45
		for g in [-1.0, 1.0]: _post(W, g * 1.12, 0.0, 2.3, r, 0.07)
		Folk._tube(W, [Vector3(-1.3, 2.05, 0), Vector3(1.3, 2.05, 0)], 0.08, _w(r), 8)
		Folk._coil(W, Vector3(-0.12, 2.05, 0), 0.1, 1.0, 0.0, 0.02, Color("a5946c"))
		Folk._tube(W, [Vector3(0, 2.0, 0), Vector3(0, 1.1, 0)], 0.014, Color("a5946c"), 5)
		Folk._cask(W, Vector3(0, 0.80, 0), 0.32, 0.16, Color("7c5d42"))
		if level == 2:
			for g in [-1.0, 1.0]:
				for i in 7: _face(W, [Vector3(-1.5 + i * 0.43, 2.9, 0), Vector3(-1.5 + i * 0.43 + 0.42, 2.9, 0), Vector3(-1.5 + i * 0.43 + 0.42, 2.25, g * 0.95), Vector3(-1.5 + i * 0.43, 2.25, g * 0.95)], _w(r, 0.15), i * 0.2, 0.1)
	elif asia:   # 동아시아: 돌단 위 석등
		for i in 3: Folk._lathe(P, Vector3(0, i * 0.2, 0), [[0.0, 0.0], [0.0, 2.3 - i * 0.5], [0.2, 2.26 - i * 0.5], [0.2, 0.0]], st.darkened(0.08 * i), 4 if i < 2 else 8)
		var k := 1.0 + 0.18 * (level - 3)
		for q in [[0.0, [[0.0, 0.62], [0.12, 0.62], [0.24, 0.40], [0.32, 0.26]], 8], [0.32, [[0.0, 0.20], [0.9, 0.17], [1.0, 0.22]], 8], [1.32, [[0.0, 0.24], [0.14, 0.50], [0.26, 0.52], [0.26, 0.0]], 8], [1.58, [[0.0, 0.0], [0.0, 0.34], [0.62, 0.34], [0.62, 0.0]], 8], [2.20, [[0.0, 0.0], [0.0, 0.72], [0.08, 0.76], [0.20, 0.50], [0.34, 0.22], [0.40, 0.14], [0.52, 0.17], [0.66, 0.0]], 8]]:
			Folk._lathe(P, Vector3(0, 0.6 + float(q[0]) * k, 0), (q[1] as Array).map(func(v): return [v[0] * k, v[1] * k]), st.lightened(0.04), q[2])
		for g in 4: Folk._slab(W, Vector3(-0.11, 0.6 + 1.68 * k, 0.32 * k), Vector3(0.11, 0.6 + 2.08 * k, 0.35 * k), Color("241a12"))
	else:
		for i in 3 if level == 3 else 2: Folk._lathe(P, Vector3(0, i * 0.18, 0), [[0.0, 0.0], [0.0, 2.6 - i * 0.45], [0.18, 2.56 - i * 0.45], [0.18, 0.0]], st.darkened(0.08 * i), 8 if level == 3 else 28)
		if level == 3:
			Folk._lathe(P, Vector3(0, 0.54, 0), [[0.0, 0.42], [0.5, 0.40], [0.55, 0.30], [0.7, 0.24], [3.4, 0.19], [3.5, 0.30], [3.62, 0.34], [3.72, 0.34], [3.75, 0.0]], st, 18)
			Folk._lathe(P, Vector3(0, 4.28, 0), [[0.0, 0.10], [0.15, 0.24], [0.3, 0.27], [0.45, 0.22], [0.56, 0.0]], st.lightened(0.05), 14)
		else:
			Folk._lathe(P, Vector3(0, 0.36, 0), [[0.0, 2.0], [0.10, 2.12], [0.55, 2.18], [0.62, 2.25], [0.70, 2.22], [0.70, 1.95], [0.2, 1.9]], st, 32)
			water = 0.92
			Folk._lathe(P, Vector3(0, 0.36, 0), [[0.0, 0.5], [0.5, 0.40], [0.8, 0.22], [1.5, 0.20], [1.62, 0.5], [1.78, 1.02], [1.86, 1.05], [1.86, 0.95], [1.70, 0.5], [1.68, 0.0]], st.lightened(0.04), 26)
			if level >= 5: Folk._lathe(P, Vector3(0, 2.0, 0), [[0.0, 0.24], [0.4, 0.16], [0.9, 0.15], [1.0, 0.35], [1.12, 0.60], [1.18, 0.60], [1.08, 0.25], [1.3, 0.12], [1.5, 0.18], [1.66, 0.12], [1.75, 0.0]], st.lightened(0.06), 22)
	for i in 6:   # 앉은 돌
		var a := TAU * (i + 0.5) / 6.0
		var c := Vector3(cos(a), 0, sin(a)) * (3.9 if level >= 3 else 3.0)
		if level >= 3: Folk._lathe(P, c, [[0.0, 0.0], [0.0, 0.30], [0.36, 0.28], [0.40, 0.36], [0.47, 0.36], [0.49, 0.0]], st.darkened(0.1), 10)
		elif i % 2 == 0: Folk._tube(W, [c + Vector3(-0.7, 0.2, 0), c + Vector3(0.7, 0.2, 0)], 0.18, _w(r), 9)
	var root := Node3D.new()
	for q in [[W, "cask"], [P, "jar"]]:
		(q[0] as SurfaceTool).generate_normals()
		var me: ArrayMesh = q[0].commit()
		if me.get_surface_count() == 0: continue
		var mi := MeshInstance3D.new()
		mi.mesh = me
		var m: StandardMaterial3D = Folk._stuff_mat(q[1])
		m.roughness = 0.95
		m.normal_enabled = false
		mi.material_override = m
		root.add_child(mi)
	if water > 0.0:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.9 if level <= 2 else 1.98
		cm.bottom_radius = cm.top_radius
		cm.height = 0.02
		w.mesh = cm
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.07, 0.13, 0.14)
		wm.roughness = 0.05
		w.material_override = wm
		w.position.y = water
		root.add_child(w)
	return root

static func _w(r: RandomNumberGenerator, dark := 0.0) -> Color:
	return Color(WOOD[r.randi() % 4]).darkened(dark + r.randf() * 0.12)

## 판자 여러 장을 이은 판. 끝이 들쭉날쭉하다
static func _planks(s: SurfaceTool, lo: Vector3, hi: Vector3, n: int, r: RandomNumberGenerator, dark := 0.0) -> void:
	for i in n:
		var a := lerpf(lo.z, hi.z, float(i) / n) + 0.006
		var b := lerpf(lo.z, hi.z, float(i + 1) / n) - 0.006
		var y := r.randf_range(-0.006, 0.006)
		_slab(s, Vector3(lo.x - r.randf() * 0.04, lo.y + y, a), Vector3(hi.x + r.randf() * 0.04, hi.y + y, b), _w(r, dark))

static func _post(s: SurfaceTool, x: float, z: float, h: float, r: RandomNumberGenerator, rr := 0.045) -> void:
	var p: Array = []
	for i in 6: p.append(Vector3(x + sin(i * 1.9 + x) * 0.012, h * i / 5.0, z + cos(i * 1.3 + z) * 0.012))
	Folk._tube(s, p, rr, _w(r), 8)

## 처진 천. a,b = 뒤쪽 두 귀, c,d = 앞쪽 두 귀(b 쪽, a 쪽)
static func _cloth(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, sag: float, cols: Array, stripes: int, drop: float, r: RandomNumberGenerator, arch := 0.0) -> void:
	var nx := 24
	var nz := 9
	var q := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx
		var v := float(j) / nz
		var p := a.lerp(b, u).lerp(d.lerp(c, u), v)
		p.y -= sag * sin(PI * u) * (0.35 + 0.65 * sin(PI * v)) + sin(u * 23.0 + v * 4.0) * 0.012
		p.y += arch * sin(PI * v)
		return p
	for i in nx:
		var col: Color = cols[int(float(i) * stripes / nx) % cols.size()]
		for j in nz:
			var k := col.darkened(0.10 * absf(sin(i * 0.7 + j * 1.7)) + 0.16 * absf(float(j) / nz - 0.5) * 2.0)
			_face(s, [q.call(i, j), q.call(i + 1, j), q.call(i + 1, j + 1), q.call(i, j + 1)], k, float(i) / nx, float(j) / nz)
		if drop > 0.0:   # 해진 앞자락
			var e := drop * r.randf_range(0.55, 1.0)
			var f: Vector3 = q.call(i, nz)
			var g: Vector3 = q.call(i + 1, nz)
			_face(s, [f, g, g + Vector3(0, -drop * r.randf_range(0.6, 1.0), 0.03), f + Vector3(0, -e, 0.03)], col.darkened(0.22), float(i) / nx, 0.9)

static func _face(s: SurfaceTool, v: Array, c: Color, u: float, w: float) -> void:
	for t in [0, 1, 2, 0, 2, 3]:
		s.set_smooth_group(0)
		s.set_color(c)
		s.set_uv(Vector2(u * 1.6 + (0.066 if t in [1, 2] else 0.0), w * 1.1 + (0.12 if t in [2, 3] else 0.0)))
		s.add_vertex(v[t])

## 짚·야자 잎 지붕: 겹겹이 드리운 단
static func _thatch(s: SurfaceTool, w: float, y0: float, z0: float, y1: float, z1: float, r: RandomNumberGenerator) -> void:
	for k in 6:
		var v0 := float(k) / 6.0
		var v1 := (k + 1.7) / 6.0
		var n := 46
		for i in n:
			var x := -w + 2.0 * w * i / n
			var e := r.randf_range(0.9, 1.12)
			var c := Color("8c7a50").darkened(r.randf() * 0.35)
			var a := Vector3(x, lerpf(y1, y0, v0) + 0.05, lerpf(z1, z0, v0))
			var b := Vector3(x + r.randf_range(-0.05, 0.05), lerpf(y1, y0, v1 * e) - 0.02, lerpf(z1, z0, v1 * e))
			_face(s, [a, a + Vector3(2.4 * w / n, 0, 0), b + Vector3(1.5 * w / n, 0, 0), b], c, i * 0.13, v0)

static func _wheel(s: SurfaceTool, at: Vector3, rad: float) -> void:
	for w in [[1.0, 0.045, "75573b"], [1.07, 0.02, "2b2a29"]]:
		var p: Array = []
		for i in 29: p.append(at + Vector3(0, cos(TAU * i / 28.0), sin(TAU * i / 28.0)) * rad * w[0])
		Folk._tube(s, p, w[1], Color(w[2]))
	for i in 8: Folk._tube(s, [at, at + Vector3(0, cos(TAU * i / 8.0), sin(TAU * i / 8.0)) * rad], 0.024, Color("86654a"))
	Folk._tube(s, [at - Vector3(0.1, 0, 0), at + Vector3(0.1, 0, 0)], 0.085, Color("5f4630"), 12)

static func one(type: String, sd: int, goods: Array, low := false) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var root := Node3D.new()
	var W := SurfaceTool.new()   # 나무
	var C := SurfaceTool.new()   # 천·짚·바구니
	var P := SurfaceTool.new()   # 흙벽
	for s in [W, C, P]: s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 1.55   # 반너비
	var top := 0.86
	# 앞 상과 뒤 층 선반
	_planks(W, Vector3(-w, top - 0.05, 0.10), Vector3(w, top, 0.92), 5, r)
	if type in ["axis", "plaza"]:   # 가새 다리 상
		for x in [-w + 0.30, w - 0.30]:
			for g in [-1.0, 1.0]: Folk._tube(W, [Vector3(x + g * 0.03, 0.0, 0.51 + g * 0.40), Vector3(x, top - 0.05, 0.51 + g * 0.06)], 0.035, _w(r))
			Folk._tube(W, [Vector3(x, 0.36, 0.26), Vector3(x, 0.36, 0.76)], 0.024, _w(r))
	else:   # 널로 막은 앞면
		for i in 11: _slab(W, Vector3(-w + 0.06 + i * 0.277, 0.10 + r.randf() * 0.03, 0.80), Vector3(-w + 0.06 + (i + 1) * 0.277 - 0.012, top - 0.05, 0.835), _w(r, 0.10))
		for x in [-w + 0.06, w - 0.12]: _slab(W, Vector3(x, 0, 0.14), Vector3(x + 0.07, top - 0.05, 0.21), _w(r))
	for k in 2:
		_planks(W, Vector3(-w + 0.18, 0.92 + k * 0.36, -0.86 - k * 0.20), Vector3(w - 0.18, 0.955 + k * 0.36, -0.60 - k * 0.20), 2, r, 0.08)
		for x in [-w + 0.24, w - 0.30]: _slab(W, Vector3(x, 0, -0.82 - k * 0.20), Vector3(x + 0.06, 0.92 + k * 0.36, -0.76 - k * 0.20), _w(r, 0.1))
	var dye: Array = [["6f3a34", "a3977c"], ["37495a", "978d76"], ["57563a", "a09473"], ["775636", "a39777"]][absi(sd) % 4].map(func(h): return Color(h))
	match type:
		"hill":   # 줄무늬 천을 씌운 바퀴 수레
			for x in [-w + 0.05, w - 0.05]:
				_post(W, x, -0.95, 2.0, r)
				_post(W, x, 0.86, 1.92, r)
				var p: Array = []
				for i in 9: p.append(Vector3(x, 1.94 + 0.36 * sin(PI * i / 8.0), lerpf(-1.0, 1.02, i / 8.0)))
				Folk._tube(W, p, 0.03, _w(r))
			_cloth(C, Vector3(-w - 0.1, 1.97, -1.05), Vector3(w + 0.1, 1.97, -1.05), Vector3(w + 0.1, 1.95, 1.10), Vector3(-w - 0.1, 1.95, 1.10), 0.05, dye, 8, 0.24, r, 0.38)
			_wheel(W, Vector3(w + 0.13, 0.52, 0.28), 0.52)
			_wheel(W, Vector3(-w - 0.13, 0.52, 0.28), 0.52)
		"canal":   # 짙은 널집: 외쪽 지붕과 걷어 올린 거적
			for i in 11: _slab(W, Vector3(-w + i * 0.282, 0.05, -1.24), Vector3(-w + (i + 1) * 0.282 - 0.01, 2.2, -1.20), _w(r, 0.30))
			for g in [-1.0, 1.0]:
				for i in 6: _slab(W, Vector3(g * w - 0.02, 0.05, -1.22 + i * 0.30), Vector3(g * w + 0.02, 2.24 + i * 0.065, -0.93 + i * 0.30), _w(r, 0.26))
				_post(W, g * w, 0.86, 2.52, r, 0.06)
			for i in 11: Folk._tube(W, [Vector3(-w - 0.16 + i * 0.316, 2.18, -1.42), Vector3(-w - 0.16 + i * 0.316, 2.66, 1.16)], 0.02, _w(r, 0.35), 4)
			for i in 12:
				var x := -w - 0.18 + i * 0.29
				_face(W, [Vector3(x, 2.18 + (i % 2) * 0.012, -1.42), Vector3(x + 0.285, 2.18 + (i % 2) * 0.012, -1.42), Vector3(x + 0.285, 2.68 + (i % 2) * 0.012, 1.18), Vector3(x, 2.68 + (i % 2) * 0.012, 1.18)], _w(r, 0.28), i * 0.3, 0.0)
			Folk._tube(C, [Vector3(-w + 0.05, 2.40, 0.95), Vector3(0, 2.36, 0.97), Vector3(w - 0.05, 2.40, 0.95)], 0.075, Color("8f7a48"), 10)
		"bazaar":   # 흙벽 아치 가게에 양탄자
			var wall := Color("a08a6c")
			for g in [-1.0, 1.0]:
				_slab(P, Vector3(minf(g * w, g * (w + 0.26)), 0, -1.25), Vector3(maxf(g * w, g * (w + 0.26)), 2.25, 0.62), wall)
				_slab(P, Vector3(minf(g * w, g * (w + 0.30)), 0, -1.28), Vector3(maxf(g * w, g * (w + 0.30)), 0.5, 0.70), Color("786c5a"))
			_slab(P, Vector3(-w, 0, -1.28), Vector3(w, 2.25, -1.18), wall.darkened(0.25))
			for i in 16:   # 뾰족 아치
				var u0 := -1.0 + i / 8.0
				var u1 := -1.0 + (i + 1) / 8.0
				var h0 := 1.25 + 0.95 * pow(1.0 - pow(absf(u0), 1.7), 0.62)
				var h1 := 1.25 + 0.95 * pow(1.0 - pow(absf(u1), 1.7), 0.62)
				for z in [0.62, 0.42]: _face(P, [Vector3(u0 * w, h0, z), Vector3(u1 * w, h1, z), Vector3(u1 * w, 2.42, z), Vector3(u0 * w, 2.42, z)], wall, i * 0.1, 0.2)
				_face(P, [Vector3(u0 * w, h0, 0.42), Vector3(u1 * w, h1, 0.42), Vector3(u1 * w, h1, 0.62), Vector3(u0 * w, h0, 0.62)], wall.darkened(0.2), i * 0.1, 0.4)
			_slab(P, Vector3(-w - 0.32, 2.42, -1.32), Vector3(w + 0.32, 2.54, 0.72), wall.darkened(0.08))
			_cloth(C, Vector3(-w - 0.05, 2.62, -0.7), Vector3(w * 0.6, 2.62, -0.7), Vector3(w * 0.6, 2.56, 0.86), Vector3(-w - 0.05, 2.56, 0.86), 0.02, [Color("5f2a24"), Color("80633a"), Color("2b3d4c"), Color("5f2a24")], 14, 0.34, r)
			_cloth(C, Vector3(-w + 0.2, 2.0, -1.12), Vector3(w - 0.2, 2.0, -1.12), Vector3(w - 0.2, 0.9, -1.14), Vector3(-w + 0.2, 0.9, -1.14), 0.02, [Color("6f231d"), Color("20384c"), Color("9c6f34")], 9, 0.0, r)
		"coral":   # 야자 잎 지붕
			for x in [-w - 0.05, w + 0.05]:
				_post(W, x, -1.0, 2.35, r, 0.055)
				_post(W, x, 0.95, 1.95, r, 0.055)
				Folk._tube(W, [Vector3(x, 2.42, -1.15), Vector3(x, 1.96, 1.05)], 0.04, _w(r))
				Folk._lathe(P, Vector3(x, 0, 0.95), [[0.0, 0.19], [0.24, 0.17], [0.25, 0.0]], Color("b9ad95"), 7, 0.08, x)
			for z in [[-1.0, 2.38], [0.95, 2.0]]: Folk._tube(W, [Vector3(-w - 0.2, z[1], z[0]), Vector3(w + 0.2, z[1], z[0])], 0.04, _w(r))
			_thatch(C, w + 0.32, 1.88, 1.28, 2.62, -1.25, r)
		"plaza":   # 대나무 발 지붕과 깔개
			for x in [-w - 0.1, w + 0.1]:
				_post(W, x, -1.15, 2.3, r)
				_post(W, x, 1.02, 2.08, r)
			for i in 40:
				var z := lerpf(-1.35, 1.25, i / 39.0)
				Folk._tube(C, [Vector3(-w - 0.28, lerpf(2.38, 2.10, i / 39.0), z), Vector3(w + 0.28, lerpf(2.38, 2.10, i / 39.0), z)], 0.036, Color("8f7c55").darkened(r.randf() * 0.25), 5)
			_cloth(C, Vector3(-w - 0.2, 0.03, -1.3), Vector3(w + 0.2, 0.03, -1.3), Vector3(w + 0.2, 0.03, 1.3), Vector3(-w - 0.2, 0.03, 1.3), 0.0, [Color("8f7a52"), Color("9d885e"), Color("7a3a2a"), Color("9d885e")], 13, 0.0, r)
		_:   # axis: 장대에 맨 물 빠진 쪽빛 천
			for x in [-w - 0.12, w + 0.12]:
				_post(W, x, -1.05, 2.15, r, 0.032)
				_post(W, x, 0.98, 2.5, r, 0.032)
				Folk._coil(C, Vector3(x, 2.34, 0.98), 0.045, 4.0, 0.02, 0.014, Color("b9a87c"))
			_cloth(C, Vector3(-w - 0.12, 2.1, -1.05), Vector3(w + 0.12, 2.1, -1.05), Vector3(w + 0.12, 2.42, 0.98), Vector3(-w - 0.12, 2.42, 0.98), 0.16, [Color("33475a"), Color("3a5064"), Color("304354")], 7, 0.20, r)
			_cloth(C, Vector3(-w - 0.15, 0.025, -1.2), Vector3(w + 0.15, 0.025, -1.2), Vector3(w + 0.15, 0.025, 1.25), Vector3(-w - 0.15, 0.025, 1.25), 0.0, [Color("a08a5c"), Color("ab9566")], 12, 0.0, r)
	var M := SurfaceTool.new()   # 쇠
	var G := SurfaceTool.new()   # 유리
	for x in [M, G]: x.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seeds: Array = []
	for k in mini(2, goods.size()): Ware.lay({"W": W, "C": C, "P": P, "M": M, "G": G}, seeds, str(goods[k]), -1.0 if k == 0 else 1.0, top, r, low)
	if not seeds.is_empty(): root.add_child(Ware.grains(seeds))
	var sm := Ware.materials()
	for x in [[M, "M"], [G, "G"]]:
		(x[0] as SurfaceTool).generate_normals()
		var me: ArrayMesh = x[0].commit()
		if me.get_surface_count() == 0: continue
		var mn := MeshInstance3D.new()
		mn.mesh = me
		mn.material_override = sm[x[1]]
		root.add_child(mn)
	for q in [[W, "cask"], [C, "sack"], [P, "jar"]]:
		(q[0] as SurfaceTool).generate_normals()
		(q[0] as SurfaceTool).generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = q[0].commit()
		if (mi.mesh as ArrayMesh).get_surface_count() == 0: continue
		var mat: StandardMaterial3D = Folk._stuff_mat(q[1])
		if q[1] == "jar": mat.roughness = 0.95
		mi.material_override = mat
		root.add_child(mi)
	return root
