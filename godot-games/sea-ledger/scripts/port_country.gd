extends RefCounted
## 항구 바깥과 물: 강·산개울(폭포)·운하·다리·내륙 길·논밭·과수원·목장·숲·광산·내륙 마을·대상 숙소·수도교. 발전도 다섯 단계로 넓어진다.
## 자리는 data/port_plots.json(강·길·운하·들), 필지 수는 data/catalog/시설_단계.txt. 보이기만 하고 생산·값은 건드리지 않는다.
const Arch = preload("res://scripts/port_arch.gd")
const Land = preload("res://scripts/port_land.gd")
const Folk = preload("res://scripts/port_folk.gd")
const CELL := 4.0
const X0 := -420.0
const Z0 := -84.0
const NX := 211
const NZ := 108
const FIELD := {"farm": "논밭", "orchard": "과수원", "pasture": "목장", "forest": "숲", "mine": "광산"}
var flows: Array = []          # {pts: [Vector2(x, 안쪽)], lv: [물 높이], w: 반너비, kind: river|brook|canal}
var _d := PackedFloat32Array()   # 칸마다 가장 가까운 물까지 거리 − 반너비
var _l := PackedFloat32Array()   # 그 물의 높이
var _k := PackedByteArray()      # 1 = 운하(곧은 벽)
var raw: Callable
var roads: Array = []
var data := {}


static func make(p: Dictionary, zones: Array, hf: Callable, seed_: int, steep: bool) -> RefCounted:
	var c = load("res://scripts/port_country.gd").new()
	c.raw = hf
	c.data = p
	c._d.resize(NX * NZ); c._d.fill(99.0)
	c._l.resize(NX * NZ)
	c._k.resize(NX * NZ)
	for q: Array in p.get("canal", []): c._flow((q[1] as Array).map(func(a): return Vector2(a[0], a[1])), float(q[0]) * 0.5, "canal")
	if not (p.get("river", []) as Array).is_empty():
		var l: Array = (p.river as Array).map(func(a): return Vector2(a[0], a[1]))
		var wet := 0
		for a: Vector2 in l: wet += 1 if a.y > 30.0 and float(hf.call(a.x, a.y)) < 0.5 else 0
		if wet < l.size() * 0.35: c._flow(l, 7.5, "river")
	if steep: c._brooks(seed_)
	var r: Array = (p.get("road", []) as Array).map(func(a): return Vector2(a[0], a[1]))
	if r.size() > 2: c.roads.append(r)
	return c


## 물길 하나를 새긴다: 바다에서 안쪽으로 거슬러 오르며 물 높이를 정하고(땅보다 낮게, 뒤로 갈수록 높게), 둘레 칸에 거리와 높이를 적는다
func _flow(pts: Array, w: float, kind: String) -> void:
	var fine: Array = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 6.0))
		for k in n: fine.append(a.lerp(b, float(k) / n))
	fine.append(pts[-1])
	if fine[0].y > fine[-1].y: fine.reverse()
	var lv: Array = []
	var h := 0.10
	for p: Vector2 in fine:
		var g: float = raw.call(p.x, p.y)
		if kind == "canal": h = 1.15 if g < 4.5 else maxf(h, g - 1.6)   # 길보다 한 뼘 아래까지 찬 물
		else: h = maxf(h, minf(g, minf(raw.call(p.x + w, p.y), raw.call(p.x - w, p.y)) + 1.0) - 1.3)
		lv.append(h)
	flows.append({"pts": fine, "lv": lv, "w": w, "kind": kind})
	var r := int(ceil((w + 26.0) / CELL))
	for i in fine.size():
		var p: Vector2 = fine[i]
		var ci := int((p.x - X0) / CELL)
		var cj := int((p.y - Z0) / CELL)
		for j in range(maxi(0, cj - r), mini(NZ, cj + r + 1)):
			for q in range(maxi(0, ci - r), mini(NX, ci + r + 1)):
				var at := j * NX + q
				var c := Vector2(X0 + q * CELL, Z0 + j * CELL)
				var d := c.distance_to(p)
				if i + 1 < fine.size(): d = c.distance_to(Geometry2D.get_closest_point_to_segment(c, p, fine[i + 1]))
				d -= w
				if d < _d[at]:
					_d[at] = d
					_l[at] = lv[i]
					_k[at] = 1 if kind == "canal" else 0


## 높은 곳에서 가파른 쪽으로 흘러내리는 산개울. 벼랑을 만나면 폭포가 된다
func _brooks(seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var top: Array = []
	for i in 60:
		var x := rng.randf_range(215, 390) * (1.0 if rng.randf() < 0.5 else -1.0)
		var z := rng.randf_range(90, 320)
		top.append([float(raw.call(x, z)), Vector2(x, z)])
	top.sort_custom(func(a, b): return a[0] > b[0])
	var made: Array = []
	for t in top:
		if made.size() >= 3 or t[0] < 24.0: break
		if made.any(func(m): return m.distance_to(t[1]) < 90.0): continue
		var p: Vector2 = t[1]
		var line: Array = [p]
		for k in 80:
			var best := p
			var bh: float = raw.call(p.x, p.y)
			if bh < 0.4: break
			for a in 16:
				var q := p + Vector2.from_angle(TAU * a / 16.0) * 8.0
				var h: float = raw.call(q.x, q.y) + (30.0 if absf(q.x) < 200.0 and q.y > -20.0 else 0.0)
				if h < bh: bh = h; best = q
			if best == p: best = p + Vector2(0, -8)   # 웅덩이는 바다 쪽으로 넘친다
			if absf(best.x) > 410.0: break
			p = best
			line.append(p)
		if line.size() > 7:
			made.append(t[1])
			_flow(line, 2.4, "brook")


func _near(x: float, z: float) -> Array:   # [물가까지 거리, 물 높이, 운하인가]
	var fx := clampf((x - X0) / CELL, 0.0, NX - 1.001)
	var fz := clampf((z - Z0) / CELL, 0.0, NZ - 1.001)
	var i := int(fx)
	var j := int(fz)
	var a := j * NX + i
	var u := fx - i
	var v := fz - j
	var d := lerpf(lerpf(_d[a], _d[a + 1], u), lerpf(_d[a + NX], _d[a + NX + 1], u), v)
	if d > 40.0: return [99.0, 0.0, 0]
	var b := a   # 높이는 가장 가까운 칸 값
	for c in [a + 1, a + NX, a + NX + 1]:
		if _d[c] < _d[b]: b = c
	return [d, _l[b], _k[b]]


## 화면에 그려진 땅(성긴 그물) 위의 높이: 길·밭·담이 땅에 묻히거나 뜨지 않게
var nx := 170
var ny := 72
var _g := PackedFloat32Array()
func mesh_grid(a: int, b: int) -> void:
	nx = a
	ny = b
	_g.resize((nx + 1) * (ny + 1))
	for j in ny + 1:
		for i in nx + 1: _g[j * (nx + 1) + i] = height(lerpf(-560, 560, float(i) / nx), lerpf(-80, 330, float(j) / ny))


func ground(x: float, z: float) -> float:
	var fx := (x + 560.0) / 1120.0 * nx
	var fz := (z + 80.0) / 410.0 * ny
	if fx < 0.0 or fz < 0.0 or fx >= nx or fz >= ny: return height(x, z)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := j * (nx + 1) + i
	if u + v <= 1.0: return _g[a] + (_g[a + 1] - _g[a]) * u + (_g[a + nx + 1] - _g[a]) * v
	return _g[a + nx + 2] + (_g[a + nx + 1] - _g[a + nx + 2]) * (1.0 - u) + (_g[a + 1] - _g[a + nx + 2]) * (1.0 - v)


## 물길을 새긴 땅 높이
func height(x: float, z: float) -> float:
	var h: float = raw.call(x, z)
	if flows.is_empty() or absf(x) > 415.0: return h
	var n := _near(x, z)
	if n[0] > 26.0: return h
	if n[2] == 1: return h if n[0] > 2.6 else minf(h, n[1] - 2.0)
	var bank := maxf(h, n[1] + 0.5) if n[0] < 7.0 else h
	return lerpf(minf(h, n[1] - 1.6), bank, smoothstep(-2.0, 7.0, n[0])) if n[0] < 7.0 else lerpf(minf(h, n[1] + 1.0 + n[0] * 0.7), h, smoothstep(5.0, 26.0, n[0]))


func wet(x: float, z: float, pad := 3.0) -> bool: return not flows.is_empty() and _near(x, z)[0] < pad


func _road_far(x: float, z: float) -> float:
	var b := 999.0
	for r: Array in roads:
		for i in range(0, r.size() - 1): b = minf(b, Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), r[i], r[i + 1])))
	return b


func build(city: Node3D, hf: Callable, arch: String, veg: String, lv: int, lots: Array, plots: Dictionary, zones: Array, rng: RandomNumberGenerator, low: bool, mat: Material, leaves: Material, transport: String) -> void:
	_water(city, hf, lv, mat, arch)
	_roads(city, hf, lv)
	_fields(city, hf, arch, veg, lv, lots, plots, zones, rng, low, mat, leaves)
	_hamlet(city, hf, arch, lv, zones, rng, mat)
	if lv >= 4: _aqueduct(city, hf, arch, mat)
	if not roads.is_empty():
		var t = load("res://scripts/port_traffic.gd").new()
		city.add_child(t)
		t.setup(roads[0], hf, lv, transport, low)


## ---------- 물 ----------
func _water(city: Node3D, hf: Callable, lv: int, mat: Material, arch: String) -> void:
	if flows.is_empty(): return
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := SurfaceTool.new()   # 돌벽·물가길·다리
	w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Arch.M(["7a6a50", "8a7c64", "a09582", "b0a693", "bdb4a2"][lv - 1], 5 if lv > 1 else 8)
	var boats: Array = []
	for f in flows:
		var p: Array = f.pts
		var run := 0.0
		var hw: float = f.w
		for i in p.size() - 1:
			var a: Vector2 = p[i]
			var b: Vector2 = p[i + 1]
			if f.kind == "canal" and a.y > 0.0 and float(raw.call(a.x, a.y)) < 1.2 and float(raw.call(b.x, b.y)) < 1.2: continue   # 바다로 나간 끝은 그냥 바다
			if f.kind != "canal" and minf(f.lv[i] - float(raw.call(a.x, a.y)), 99.0) > 3.0: continue   # 산등성이를 넘은 뒤 허공에 뜨던 강줄기
			var ta := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)] as Vector2).normalized()
			var tb := (p[mini(i + 2, p.size() - 1)] - p[i] as Vector2).normalized()
			var na := Vector2(-ta.y, ta.x)
			var nb := Vector2(-tb.y, tb.x)
			var ln := a.distance_to(b)
			var g := (1.35 if f.kind != "canal" else 1.0) * hw * (1.0 + (0.5 if f.kind == "river" and a.y < 6.0 else 0.0))
			var fall: float = clampf((float(f.lv[i + 1]) - float(f.lv[i])) / maxf(ln, 0.1) * 1.5 - 0.12, 0.0, 1.0)
			var y0: float = f.lv[i]
			var y1: float = f.lv[i + 1]
			var v := [Vector3(a.x + na.x * g, y0, -a.y - na.y * g), Vector3(a.x - na.x * g, y0, -a.y + na.y * g), Vector3(b.x - nb.x * g, y1, -b.y + nb.y * g), Vector3(b.x + nb.x * g, y1, -b.y - nb.y * g)]
			var uv := [Vector2(0, run), Vector2(1, run), Vector2(1, run + ln), Vector2(0, run + ln)]
			for k in [0, 1, 2, 0, 2, 3]:
				s.set_normal(Vector3.UP)
				s.set_color(Color(0.08 if f.kind == "canal" else 0.0, 0, 0, fall))
				s.set_uv(uv[k])
				s.add_vertex(v[k])
			run += ln
			var town := a.y > -3.0 and a.y < 205.0 and absf(a.x) < 215.0
			if town and (f.kind == "canal" or lv >= 2 and f.kind == "river"):   # 물가 돌벽과 산책길
				for sd: float in [-1.0, 1.0]:
					var e := hw * (1.0 if f.kind == "canal" else 1.3)
					var pa := a + na * sd * e
					var pb := b + nb * sd * e
					var oa := a + na * sd * (e + (3.0 if f.kind == "canal" else 4.6))
					var ob := b + nb * sd * (e + (3.0 if f.kind == "canal" else 4.6))
					var ha: float = maxf(raw.call(oa.x, oa.y) if f.kind == "canal" else hf.call(oa.x, oa.y), y0 + 0.9) + 0.18
					var hb: float = maxf(raw.call(ob.x, ob.y) if f.kind == "canal" else hf.call(ob.x, ob.y), y1 + 0.9) + 0.18
					if f.kind == "canal" and _cross(pa, f): continue
					var A := Vector3(pa.x, ha, -pa.y)
					var B := Vector3(pb.x, hb, -pb.y)
					var C := Vector3(ob.x, hb, -ob.y)
					var D := Vector3(oa.x, ha, -oa.y)
					for flip in 2:
						if flip: _q(w, D, C, B, A, stone); _q(w, A, B, B - Vector3(0, hb - y1 + 2.5, 0), A - Vector3(0, ha - y0 + 2.5, 0), stone.darkened(0.25))
						else: _q(w, A, B, C, D, stone); _q(w, B, A, A - Vector3(0, ha - y0 + 2.5, 0), B - Vector3(0, hb - y1 + 2.5, 0), stone.darkened(0.25))
			if f.kind == "canal" and i % 5 == 3 and a.y > 2.0: boats.append([a + na * hw * 0.45, atan2(tb.x, -tb.y), y0])
		_bridges(w, f, hf, lv, stone)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/river.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(mi)
	var wi := MeshInstance3D.new()
	wi.mesh = w.commit()
	wi.material_override = mat
	city.add_child(wi)
	var bx: Array = boats.map(func(b): return Transform3D(Basis(Vector3.UP, b[1]), Vector3(b[0].x, b[2] + 0.1, -b[0].y)))
	Land.multi(city, _gondola(arch == "venice"), bx, bx.map(func(_b): return Color(1, 1, 1)), mat)


func _cross(p: Vector2, me: Dictionary) -> bool:   # 다른 물길이 지나는 자리에는 벽을 세우지 않는다
	for f in flows:
		if f == me or f.kind != "canal": continue
		for q: Vector2 in f.pts:
			if q.distance_to(p) < float(f.w) + 3.0: return true
	return false


static func _q(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void: Arch.quad(s, a, b, c, d, col)


## 길이 물을 건너는 곳과 골목마다 다리. 낮은 단계 = 널다리, 3단계부터 무지개 돌다리
func _bridges(w: SurfaceTool, f: Dictionary, hf: Callable, lv: int, stone: Color) -> void:
	var spots: Array = []
	var p: Array = f.pts
	for r: Array in roads:
		for i in p.size() - 1:
			for j in r.size() - 1:
				if absf(p[i].x - r[j].x) > 24.0 or absf(p[i].y - r[j].y) > 24.0: continue
				var x = Geometry2D.segment_intersects_segment(p[i], p[i + 1], r[j], r[j + 1])
				if x != null: spots.append([x, (r[j + 1] - r[j] as Vector2).normalized()])
	var step := 13 if f.kind == "canal" else 16
	for i in range(step / 2, p.size() - 1, step):
		var a: Vector2 = p[i]
		if a.y < 6.0 or a.y > 190.0 or absf(a.x) > 200.0 or f.kind == "brook" or (lv < 3 and i % 2 == 0): continue
		if spots.any(func(q): return (q[0] as Vector2).distance_to(a) < 34.0): continue
		var t := (p[i + 1] - p[i] as Vector2).normalized()
		spots.append([a, Vector2(-t.y, t.x)])
	for q in spots:
		var c: Vector2 = q[0]
		var t: Vector2 = q[1]
		var n := Vector2(-t.y, t.x)
		var half: float = float(f.w) * 1.3 + 4.0
		var lvw := 0.0
		for i in p.size():
			if (p[i] as Vector2).distance_to(c) < 7.0: lvw = f.lv[i]
		var ya: float = maxf(hf.call(c.x - t.x * (half + 2.0), c.y - t.y * (half + 2.0)), lvw + 1.0) + 0.3
		var yb: float = maxf(hf.call(c.x + t.x * (half + 2.0), c.y + t.y * (half + 2.0)), lvw + 1.0) + 0.3
		var rise := (2.6 if lv >= 3 else 0.5) * clampf(half / 9.0, 0.7, 1.3)
		var wide := 2.1 + 0.25 * lv
		var k := 10
		for i in k:
			var u0 := float(i) / k
			var u1 := float(i + 1) / k
			var P := func(u: float, sd: float, dy: float) -> Vector3:
				var g := c + t * lerpf(-half, half, u) + n * sd * wide
				return Vector3(g.x, lerpf(ya, yb, u) + sin(u * PI) * rise + dy, -g.y)
			var un := func(u: float) -> float: return -0.7 - (1.0 - sin(u * PI)) * 2.6 if lv >= 3 else -0.35
			for flip in 2:
				var o := -1.0 if flip else 1.0
				_q(w, P.call(u0, o, 0.0), P.call(u1, o, 0.0), P.call(u1, -o, 0.0), P.call(u0, -o, 0.0), stone if lv >= 3 else Arch.M("8a6a44", 8))
				_q(w, P.call(u0, o, un.call(u0)), P.call(u1, o, un.call(u1)), P.call(u1, o, 0.9), P.call(u0, o, 0.9), stone if lv >= 3 else Arch.M("6f5236", 8))
				_q(w, P.call(u1, o, un.call(u1)), P.call(u0, o, un.call(u0)), P.call(u0, o, 0.9), P.call(u1, o, 0.9), stone if lv >= 3 else Arch.M("6f5236", 8))


static func _gondola(black: bool) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Arch.M("26221f" if black else "7a5030", 2)
	var prev: Array = []
	for i in 11:
		var t := lerpf(-1.0, 1.0, i / 10.0)
		var cur := [t * 5.2, 0.85 * pow(1.0 - pow(absf(t), 2.4), 0.7), 0.55 + pow(absf(t), 3.0) * 1.5]
		if not prev.is_empty():
			for sd: float in [-1.0, 1.0]:
				var a := Vector3(sd * prev[1], prev[2], prev[0])
				var b := Vector3(sd * cur[1], cur[2], cur[0])
				var d := Vector3(sd * prev[1] * 0.5, -0.4 + pow(absf(prev[0] / 5.2), 3.0), prev[0])
				var e := Vector3(sd * cur[1] * 0.5, -0.4 + pow(absf(cur[0] / 5.2), 3.0), cur[0])
				_q(s, a, b, e, d, c); _q(s, b, a, d, e, c)
			_q(s, Vector3(-prev[1], prev[2] - 0.25, prev[0]), Vector3(prev[1], prev[2] - 0.25, prev[0]), Vector3(cur[1], cur[2] - 0.25, cur[0]), Vector3(-cur[1], cur[2] - 0.25, cur[0]), Arch.M("8a6238", 8))
		prev = cur
	if black: Arch.box(s, Vector3(-0.08, 1.4, 4.9), Vector3(0.08, 2.7, 5.3), Arch.M("c9cdd0", 4)); Arch.box(s, Vector3(-0.6, 0.4, -0.9), Vector3(0.6, 0.95, 0.4), Arch.M("a5301f", 3))
	else: for i in 3: Arch.box(s, Vector3(-0.5, 0.3, -2.0 + i * 1.2), Vector3(0.5, 1.0, -1.1 + i * 1.2), Arch.M("b59a68", 8))
	return s.commit()


## ---------- 길 ----------
func _roads(city: Node3D, hf: Callable, lv: int) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Color = [Color("a08058"), Color("a5906c"), Color("aa9a7c"), Color("b0a48c"), Color("b8ad98")][lv - 1]
	col.a = 1.0
	for r: Array in roads:
		var run := 0.0
		var fine: Array = []
		for i in r.size() - 1:
			for k in 3: fine.append((r[i] as Vector2).lerp(r[i + 1], k / 3.0))
		fine.append(r[-1])
		var hw := 1.9 + 0.28 * lv
		for i in fine.size() - 1:
			var a: Vector2 = fine[i]
			var b: Vector2 = fine[i + 1]
			if wet(a.x, a.y, 1.0) or wet(b.x, b.y, 1.0): continue
			var t := (b - a).normalized()
			var t2 := (fine[mini(i + 2, fine.size() - 1)] - b as Vector2).normalized() if i + 2 < fine.size() else t
			var n := Vector2(-t.y, t.x)
			var n2 := Vector2(-t2.y, t2.x)
			for sd in 2:   # 좌우 반쪽씩 땅에 붙인다
				var u0 := sd * 0.5
				var u1 := u0 + 0.5
				var v: Array = []
				for q in [[a, n, u0, 0.0], [a, n, u1, 0.0], [b, n2, u1, 1.0], [b, n2, u0, 1.0]]:
					var g: Vector2 = q[0] + q[1] * lerpf(hw, -hw, q[2])
					v.append([Vector3(g.x, float(hf.call(g.x, g.y)) + 0.32, -g.y), Vector2(q[2], (run + q[3] * a.distance_to(b)) * 0.4)])
				for k in [0, 2, 1, 0, 3, 2]:
					s.set_normal(Vector3.UP); s.set_color(col); s.set_uv(v[k][1]); s.add_vertex(v[k][0])
			run += a.distance_to(b)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = _ground_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(mi)


static var _gm: ShaderMaterial
static func _ground_mat() -> ShaderMaterial:
	if _gm == null: _gm = ShaderMaterial.new(); _gm.shader = load("res://shaders/field.gdshader")
	return _gm


## ---------- 들 ----------
func _fields(city: Node3D, hf: Callable, arch: String, veg: String, lv: int, lots: Array, plots: Dictionary, zones: Array, rng: RandomNumberGenerator, low: bool, mat: Material, leaves: Material) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fence := SurfaceTool.new()
	fence.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used: Array = []
	var wet_rice := veg in ["eastasia", "bamboo", "jungle"]
	var trees: Array = []
	var beasts := {"sheep": [], "cow": [], "goat": [], "horse": []}
	var woods: Array = []
	var any := false
	for f: Array in data.get("field", []):
		var z := str(zones[int(f[4])])
		if not FIELD.has(z) or int(f[5]) > lv: continue
		var want := int(plots.get(FIELD[z], 3))
		var cells: Array = []   # 가운데에서 가까운 칸부터
		for i in range(-4, 5):
			for j in range(-3, 4):
				var c := Vector2(float(f[0]) + i * 27.0 + (13.0 if j % 2 else 0.0), float(f[1]) + j * 21.0 + 4.0)
				cells.append([Vector2(i * 27.0, j * 25.0).length(), c])
		cells.sort_custom(func(a, b): return a[0] < b[0])
		for q in cells:
			if want <= 0: break
			var c: Vector2 = q[1]
			var h: float = hf.call(c.x, c.y)
			if c.y < 40.0 or c.y > 318.0 or absf(c.x) > 400.0 or h < 2.4: continue
			var bump := 0.0
			for e: Vector2 in [Vector2(11, 0), Vector2(-11, 0), Vector2(0, 8), Vector2(0, -8)]: bump = maxf(bump, absf(float(hf.call(c.x + e.x, c.y + e.y)) - h))
			if bump > (9.0 if z in ["forest", "mine"] or wet_rice else 6.5) or _near(c.x, c.y)[0] < 15.0 or _road_far(c.x, c.y) < 14.0: continue
			if used.any(func(u): return absf(u.x - c.x) < 26.0 and absf(u.y - c.y) < 20.0): continue
			if lots.any(func(l): return absf(float(l[0]) - c.x) < 20.0 and absf(float(l[1]) - c.y) < 17.0): continue
			used.append(c)
			want -= 1
			any = true
			var w := rng.randf_range(10.5, 12.5)
			var d := rng.randf_range(7.5, 9.0)
			var turn := rng.randf_range(-0.10, 0.10)
			match z:
				"farm":
					var crop: Color = [Color("9ab84a"), Color("7fae3e"), Color("c8b04a")][rng.randi() % 3] if wet_rice else [Color("d2ac48"), Color("8fae44"), Color("c49a3e"), Color("76994a"), Color("a8713c")][rng.randi() % 5]
					crop.a = 0.33 if wet_rice else 0.0
					_patch(s, hf, c, w, d, turn, crop, wet_rice)
					if lv >= 2: _border(fence, hf, c, w, d, turn, "wall" if lv >= 3 and not wet_rice else "bank")
				"orchard":
					var g := Color("7f9448"); g.a = 0.66
					_patch(s, hf, c, w, d, turn, g, false)
					for ix in 5:
						for iz in 3:
							var o := c + Vector2(-w * 0.8 + ix * w * 0.4, -d * 0.7 + iz * d * 0.7).rotated(turn)
							trees.append(Vector3(o.x, hf.call(o.x, o.y), -o.y))
					if lv >= 4: _border(fence, hf, c, w, d, turn, "wall")
				"pasture":
					var g2 := Color("86a648"); g2.a = 0.66
					_patch(s, hf, c, w, d, turn, g2, false)
					if lv >= 2: _border(fence, hf, c, w, d, turn, "rail")
					var kind := str((["goat", "sheep", "goat"] if arch in Town().FLAT else (["cow", "goat"] if wet_rice else ["sheep", "sheep", "cow", "horse"]))[rng.randi() % (3 if arch in Town().FLAT else (2 if wet_rice else 4))])
					for k in (3 if low else 4 + lv):
						var o := c + Vector2(rng.randf_range(-w, w) * 0.8, rng.randf_range(-d, d) * 0.8).rotated(turn)
						beasts[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.15, 1.4)), Vector3(o.x, float(hf.call(o.x, o.y)) + 0.2, -o.y)))
				"forest":
					for k in (9 if low else 22):
						var o := c + Vector2(rng.randf_range(-13, 13), rng.randf_range(-10, 10))
						woods.append(Vector3(o.x, float(hf.call(o.x, o.y)) - 0.3, -o.y))
					_logs(fence, Vector3(c.x + 12.0, float(hf.call(c.x + 12.0, c.y - 9.0)), -c.y + 9.0), lv)
				"mine": _mine(fence, Vector3(c.x, h, -c.y), lv)
			if z in ["farm", "pasture", "orchard"] and want % 4 == 1: _barn(fence, hf, c + Vector2(w + 3.0, 0), lv, arch)
	if not any: return
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = _ground_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi.mesh.get_surface_count(): city.add_child(mi)
	var fi := MeshInstance3D.new()
	fi.mesh = fence.commit()
	fi.material_override = mat
	if fi.mesh.get_surface_count(): city.add_child(fi)
	var kind_t: String = {"med": "olive", "desert": "palm", "palm": "palm", "jungle": "banana"}.get(veg, "round")
	Land.multi(city, Land.tree(kind_t, rng), trees.map(func(p): return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * (0.62 if kind_t == "olive" else 0.40) * rng.randf_range(0.85, 1.15)), p)), trees.map(func(_p): return Color(0.92, 1.0, 0.85)), leaves)
	var wk := str(Land.VEG[veg].trees[0][0])
	Land.multi(city, Land.tree(wk, rng), woods.map(func(p): return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.1)), p)), woods.map(func(_p): return Color(0.85, 0.95, 0.8) * rng.randf_range(0.75, 1.0)), leaves)
	for k in beasts: Land.multi(city, beast(k), beasts[k], beasts[k].map(func(_b): return Color(1, 1, 1).darkened(rng.randf() * 0.25)), mat, false, true)


static func Town(): return load("res://scripts/port_town.gd")


func _patch(s: SurfaceTool, hf: Callable, c: Vector2, w: float, d: float, turn: float, col: Color, step: bool) -> void:
	var nx := 8
	var nz := 7
	var base: float = hf.call(c.x, c.y)
	var P := func(i: int, j: int) -> Vector3:
		var o := c + Vector2(lerpf(-w, w, float(i) / nx), lerpf(-d, d, float(j) / nz)).rotated(turn)
		var h: float = hf.call(o.x, o.y)
		if step: h = maxf(h, roundf(h / 1.6) * 1.6)   # 다랑논: 계단처럼 평평하게
		return Vector3(o.x, h + 0.35, -o.y)
	for i in nx:
		for j in nz:
			var v := [P.call(i, j), P.call(i + 1, j), P.call(i + 1, j + 1), P.call(i, j + 1)]
			var uv := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			for k in [0, 2, 1, 0, 3, 2]:
				s.set_normal(Vector3.UP); s.set_color(col); s.set_uv(uv[k] * Vector2(w / 4.0, d / 3.5) * 0.9 + Vector2(base, base)); s.add_vertex(v[k])


func _border(s: SurfaceTool, hf: Callable, c: Vector2, w: float, d: float, turn: float, kind: String) -> void:
	var cs := [Vector2(-w, -d), Vector2(w, -d), Vector2(w, d), Vector2(-w, d)]
	for e in 4:
		var a: Vector2 = c + (cs[e] as Vector2).rotated(turn)
		var b: Vector2 = c + (cs[(e + 1) % 4] as Vector2).rotated(turn)
		for k in 5:
			if e == 0 and k == 2 and kind != "bank": continue   # 드나드는 문
			var p := a.lerp(b, k / 5.0)
			var q := a.lerp(b, (k + 1) / 5.0)
			var A := Vector3(p.x, float(hf.call(p.x, p.y)), -p.y)
			var B := Vector3(q.x, float(hf.call(q.x, q.y)), -q.y)
			match kind:
				"wall": Arch.beam(s, A + Vector3.UP * 0.45, B + Vector3.UP * 0.45, 0.7, 1.3, Arch.M("a59a84", 5))
				"bank": Arch.beam(s, A + Vector3.UP * 0.25, B + Vector3.UP * 0.25, 0.8, 0.7, Arch.M("7a6240", 5))
				"rail":
					Arch.cyl(s, A - Vector3.UP * 0.4, 0.14, 0.12, 1.9, Arch.M("7a5636", 8), 5)
					for y: float in [0.7, 1.25]: Arch.beam(s, A + Vector3.UP * y, B + Vector3.UP * y, 0.12, 0.14, Arch.M("8a6a44", 8))


func _logs(s: SurfaceTool, at: Vector3, lv: int) -> void:
	for i in 4 + lv * 2:
		var y := (i / 4) * 0.75 + 0.35
		Arch.beam(s, at + Vector3(-3.5, y, (i % 4) * 0.85 + (i / 4) * 0.4), at + Vector3(3.5, y, (i % 4) * 0.85 + (i / 4) * 0.4), 0.72, 0.72, Arch.M(["8a6238", "7a5430", "946c42"][i % 3], 8))
	for i in 5: Arch.cyl(s, at + Vector3(-6.0 - i * 1.7, -0.3, 2.0 + sin(i * 2.0) * 3.0), 0.6, 0.5, 0.9, Arch.M("b08a5a", 8), 8)
	if lv >= 2:   # 도끼꾼 움막

		for sd: float in [-1.0, 1.0]:
			var a := at + Vector3(8.5, 3.4, 0)
			_q(s, a + Vector3(0, 0, 2.4), a + Vector3(0, 0, -2.4), a + Vector3(sd * 2.4, -3.6, -2.4), a + Vector3(sd * 2.4, -3.6, 2.4), Arch.M("7a6a44", 6)); _q(s, a + Vector3(0, 0, -2.4), a + Vector3(0, 0, 2.4), a + Vector3(sd * 2.4, -3.6, 2.4), a + Vector3(sd * 2.4, -3.6, -2.4), Arch.M("7a6a44", 6))


func _mine(s: SurfaceTool, at: Vector3, lv: int) -> void:
	var dark := Arch.M("4a3424", 8)
	Arch.dome(s, at + Vector3(0, -3, -7), 9.5, 9.0, Arch.M("7d7364", 5))
	Arch.box(s, at + Vector3(-1.7, -1, 1.2), at + Vector3(1.7, 3.2, 2.0), Arch.M("171310", 4))
	for x: float in [-2.1, 1.7]: Arch.box(s, at + Vector3(x, -1, 1.9), at + Vector3(x + 0.4, 3.6, 2.5), dark)
	Arch.box(s, at + Vector3(-2.5, 3.4, 1.8), at + Vector3(2.5, 3.9, 2.6), dark)
	if lv >= 3:
		for x: float in [-0.7, 0.6]: Arch.box(s, at + Vector3(x, 0.1, 2.0), at + Vector3(x + 0.12, 0.25, 10.0), dark)
		Arch.box(s, at + Vector3(-0.9, 0.6, 5.0), at + Vector3(0.9, 1.7, 7.2), Arch.M("6b4a30", 8))
	Arch.cyl(s, at + Vector3(6.0, -0.5, 6.0), 3.6, 0.3, 2.6 + lv * 0.3, Arch.M("8a7e6c", 5), 9)


func _barn(s: SurfaceTool, hf: Callable, c: Vector2, lv: int, arch: String) -> void:
	var at := Vector3(c.x, float(hf.call(c.x, c.y)), -c.y)
	var tile := Arch.M(str((Arch.WALLS.get(arch, ["", 0, "9a7a4a"]) as Array)[2]), 1) if lv >= 3 else Arch.M("a08a50", 6)
	Arch.box(s, at + Vector3(-2.6, -3, -3.4), at + Vector3(2.6, 3.0, 3.4), Arch.M("8a6844", 8))
	for sd: float in [-1.0, 1.0]:
		var a := at + Vector3(0, 5.4, 0)
		_q(s, a + Vector3(0, 0, 3.9), a + Vector3(0, 0, -3.9), a + Vector3(sd * 3.2, -2.7, -3.9), a + Vector3(sd * 3.2, -2.7, 3.9), tile); _q(s, a + Vector3(0, 0, -3.9), a + Vector3(0, 0, 3.9), a + Vector3(sd * 3.2, -2.7, 3.9), a + Vector3(sd * 3.2, -2.7, -3.9), tile)
	for z: float in [-3.4, 3.4]: Arch.tri(s, at + Vector3(0, 5.4, z), at + Vector3(2.6, 3, z), at + Vector3(-2.6, 3, z), Arch.M("8a6844", 8)); Arch.tri(s, at + Vector3(0, 5.4, z), at + Vector3(-2.6, 3, z), at + Vector3(2.6, 3, z), Arch.M("8a6844", 8))
	Arch.box(s, at + Vector3(-1.1, 0, 3.4), at + Vector3(1.1, 2.4, 3.5), Arch.M("3a2a1e", 8))
	Arch.dome(s, at + Vector3(5.2, -0.2, 1.0), 1.5, 2.4, Arch.M("c9ac58", 6))   # 짚가리


## 멀리서 보는 짐승: 몸통·머리·다리
static func beast(k: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q: Array = {"sheep": [1.0, 0.62, 0.42, "e6dcc6", "3a322c"], "goat": [0.95, 0.60, 0.32, "b9a184", "5a4634"], "cow": [1.7, 0.95, 0.52, "8f5a38", "6f4428"], "horse": [1.6, 1.15, 0.42, "6b4630", "3a281c"], "mule": [1.5, 1.05, 0.40, "7a6654", "4a3c30"], "camel": [1.9, 1.5, 0.48, "b9905c", "9a7446"]}.get(k, [1.0, 0.6, 0.4, "e6dcc6", "3a322c"])
	var ln: float = q[0]
	var leg: float = q[1]
	var r: float = q[2]
	var c := Arch.M(q[3], 6 if k == "sheep" else 4)
	var d := Arch.M(q[4], 4)
	var rings: Array = []
	for i in 7:
		var t := lerpf(-1.0, 1.0, i / 6.0)
		rings.append([t * ln * 0.5, r * pow(1.0 - pow(absf(t), 2.6), 0.5) + 0.02])
	for i in 6:
		for a in 10:
			var u := TAU * a / 10.0
			var v := TAU * (a + 1) / 10.0
			var P := func(n: int, g: float) -> Vector3: return Vector3(cos(g) * rings[n][1] * 0.85, leg + r + sin(g) * rings[n][1], rings[n][0])
			_q(s, P.call(i, v), P.call(i, u), P.call(i + 1, u), P.call(i + 1, v), c)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: Arch.cyl(s, Vector3(x * r * 0.5, 0, z * ln * 0.33), 0.06 + r * 0.06, 0.09 + r * 0.1, leg + r * 0.6, d if k == "sheep" else c, 5)
	var neck := Vector3(0, leg + r * 1.2, ln * 0.42)
	var head := neck + Vector3(0, {"horse": 0.75, "mule": 0.65, "camel": 0.8, "cow": 0.1}.get(k, 0.22), {"horse": 0.5, "mule": 0.45, "camel": 0.65}.get(k, 0.32))
	Arch.beam(s, neck, head, r * 0.55, r * 0.7, c)
	Arch.beam(s, head + Vector3(0, 0.02, -0.08), head + Vector3(0, -0.18, 0.42 * (0.7 + r)), r * 0.42, r * 0.5, d if k == "sheep" else c)
	for x: float in [-1.0, 1.0]: Arch.beam(s, head + Vector3(x * r * 0.2, 0.08, 0), head + Vector3(x * r * 0.5, 0.22 if k in ["horse", "mule"] else 0.12, -0.02), 0.06, 0.1, d)
	if k == "camel": Arch.dome(s, Vector3(0, leg + r * 1.7, -0.1), 0.38, 0.62, c)
	if k in ["mule", "camel"]:   # 등짐
		for x: float in [-1.0, 1.0]: Arch.box(s, Vector3(x * (r + 0.22) - 0.24, leg + r * 0.4, -0.42), Vector3(x * (r + 0.22) + 0.24, leg + r * 1.9, 0.38), Arch.M("b59a68", 3))
	return s.commit()


## ---------- 내륙 마을·대상 숙소·수도교 ----------
func _hamlet(city: Node3D, hf: Callable, arch: String, lv: int, zones: Array, rng: RandomNumberGenerator, mat: Material) -> void:
	if roads.is_empty() or lv < 2: return
	var r: Array = roads[0]
	var xf: Array = [[], [], []]
	var n := [0, 0, 3, 6, 9, 13][lv] as int
	for i in n * 3:
		if n <= 0: break
		var a: Vector2 = r[clampi(r.size() - 2 - (i / 2) % 8, 1, r.size() - 1)]
		var sd := 1.0 if i % 2 else -1.0
		var p := a + Vector2(sd * (15.0 + (i / 16) * 15.0) + rng.randf_range(-2, 2), rng.randf_range(-3, 3))
		if float(hf.call(p.x, p.y)) < 2.4 or wet(p.x, p.y, 10.0) or absf(float(hf.call(p.x, p.y + 6.0)) - float(hf.call(p.x, p.y - 6.0))) > 6.0: continue
		if xf.any(func(l): return l.any(func(t): return Vector2(t.origin.x, -t.origin.z).distance_to(p) < 13.0)): continue
		xf[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(0.78, 0.72, 0.78)), Vector3(p.x, minf(hf.call(p.x, p.y), hf.call(p.x, p.y - 4.0)) + 0.2, -p.y)))
		n -= 1
	for k in 3: Land.multi(city, Arch.house(arch, rng), xf[k], xf[k].map(func(_t): return Color(0.95, 0.93, 0.9)), mat)
	if lv < 3: return
	var s := SurfaceTool.new()   # 대상 숙소 천막·이정표
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in lv:
		var a: Vector2 = r[mini(20, r.size() - 1)] + Vector2(17.0 + i * 5.5, 4.0 + (i % 2) * 6.0)
		if not wet(a.x, a.y, 6.0) and float(hf.call(a.x, a.y)) > 2.4: Town()._tent(s, Vector3(a.x, hf.call(a.x, a.y), -a.y), ["c9b48a", "9a5a3a", "6f7f8a"][i % 3], 1.5)
	for i in range(3, r.size(), 5):
		var a: Vector2 = r[i] + Vector2(4.2, 0)
		if not wet(a.x, a.y, 2.0): Arch.cyl(s, Vector3(a.x, float(hf.call(a.x, a.y)) - 0.3, -a.y), 0.35, 0.28, 1.9, Arch.M("b8ae9a", 5), 8)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = mat
	city.add_child(mi)


## 산에서 마을 위까지 물을 끌어오는 줄기둥 다리(동아시아·섬은 대나무 홈통)
func _aqueduct(city: Node3D, hf: Callable, arch: String, mat: Material) -> void:
	if roads.is_empty(): return
	var x := (roads[0][0] as Vector2).x - float(data.get("fl", 1)) * 34.0
	var hi: float = hf.call(x, 318.0)
	if hi < 14.0: return
	var bamboo: bool = arch in Town().ASIA or arch in ["malay", "siam", "hut", "taino"]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := Arch.M("b3a68c", 5) if not bamboo else Arch.M("9a8a4a", 8)
	var end := 168.0
	var top0 := hi + 3.0
	var top1: float = maxf(float(hf.call(x, end)) + 9.0, minf(top0 - 2.0, 16.0))
	var z := 318.0
	while z > end:
		var y: float = lerpf(top1, top0, (z - end) / (318.0 - end))
		var g: float = hf.call(x, z)
		var y2: float = lerpf(top1, top0, (z - 10.0 - end) / (318.0 - end))
		if y > g + 0.5: Arch.box(s, Vector3(x - (1.1 if not bamboo else 0.2), g - 3.0, -z - (1.1 if not bamboo else 0.2)), Vector3(x + (1.1 if not bamboo else 0.2), y, -z + (1.1 if not bamboo else 0.2)), st)
		Arch.beam(s, Vector3(x, y + 0.5, -z), Vector3(x, y2 + 0.5, -z + 10.0), 1.9 if not bamboo else 0.6, 1.3 if not bamboo else 0.45, st)
		if not bamboo and y - g > 3.5:   # 무지개 아치: 기둥 사이를 둥글게 비운 벽
			for k in 8:
				var A := func(u: float, sx: float, up: bool) -> Vector3:
					var top := lerpf(y, y2, u) + 0.1
					return Vector3(x + sx * 0.95, top if up else top - 0.6 - 4.4 * (1.0 - sqrt(maxf(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)))), -z + u * 10.0)
				var u0 := k / 8.0
				var u1 := (k + 1) / 8.0
				_q(s, A.call(u0, -1.0, true), A.call(u1, -1.0, true), A.call(u1, -1.0, false), A.call(u0, -1.0, false), st)
				_q(s, A.call(u1, 1.0, true), A.call(u0, 1.0, true), A.call(u0, 1.0, false), A.call(u1, 1.0, false), st)
				_q(s, A.call(u0, -1.0, false), A.call(u1, -1.0, false), A.call(u1, 1.0, false), A.call(u0, 1.0, false), st.darkened(0.3))
		z -= 10.0
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = mat
	city.add_child(mi)
