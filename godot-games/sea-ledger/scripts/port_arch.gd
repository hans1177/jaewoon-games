extends RefCounted
## 나라·문화권별 건축 양식(절차적). 집은 정면이 +z(바다), 바닥 y=0. 재질은 shaders/arch.gdshader(색의 알파 = 재질 번호).
## 1517년 고증 복원이 아니라 '그 나라 집으로 알아볼 수 있는 특징'을 규칙으로 옮긴 것. 도시 하나하나의 실제 모습은 아니다.

const COUNTRY := {
	"korea": "korea", "japan": "japan", "vietnam": "annam", "netherlands": "hansa", "germany": "hansa", "poland": "hansa", "prussia": "hansa", "livonia": "hansa", "estonia": "hansa", "gotland": "hansa", "new_netherland": "taino",
	"england": "timber", "ireland": "timber", "scotland": "stonegable", "denmark": "timber", "norway": "nordic", "sweden": "nordic", "finland": "nordic", "russia": "nordic", "russian_america": "nordic",
	"portugal": "iberia", "spain": "iberia", "azores": "iberia", "madeira": "iberia", "canary": "iberia", "gibraltar": "iberia", "mallorca": "iberia", "cape_verde": "iberia", "austria": "italy",
	"venice": "venice", "dalmatia": "venice", "ragusa": "venice", "crete": "venice", "ottoman": "ottoman", "greece": "ottoman", "levant": "levant", "cyprus": "levant", "rhodes": "levant",
	"egypt": "levant", "algeria": "maghreb", "morocco": "maghreb", "tripoli": "maghreb", "tunisia": "maghreb", "malta": "maghreb", "hejaz": "yemen", "yemen": "yemen",
	"mesopotamia": "gulf", "oman": "gulf", "persia": "gulf", "malabar": "kerala", "ceylon": "kerala", "portuguese_india": "kerala", "gujarat": "haveli", "bengal": "haveli", "coromandel": "haveli", "mauritius": "malay",
	"siam": "siam", "burma": "siam", "swahili": "swahili", "somalia": "swahili", "mozambique": "swahili", "cape": "hut",
	"cuba": "colonial", "hispaniola": "colonial", "puerto_rico": "colonial", "panama": "colonial", "new_spain": "colonial", "new_granada": "colonial", "jamaica": "colonial", "peru": "colonial"}
const REGION := {"atlantic_europe": "stonegable", "mediterranean": "italy", "north_sea": "hansa", "red_sea": "levant", "east_asia": "china", "southeast_asia": "malay", "south_asia": "haveli", "west_africa": "hut", "east_africa": "swahili", "americas": "taino"}


static func style_of(pid: String, country: String, region: String) -> String:
	if pid in ["amoy", "tainan"]:
		return "minnan"       # 민남: 붉은 벽돌 + 제비꼬리 용마루
	if pid in ["canton", "macau"]:
		return "lingnan"      # 영남: 푸른 벽돌 + 솥귀(鑊耳) 박공
	return COUNTRY.get(country, REGION.get(region, "italy"))


## ---------- 조각 ----------
static func M(hex: String, mat: int) -> Color:
	var c := Color(hex)
	c.a = mat / 10.0
	return c


static func quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c, a, c, d]:
		s.set_color(col)
		s.set_normal(n)
		s.add_vertex(v)


static func tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		s.set_color(col)
		s.set_normal(n)
		s.add_vertex(v)


static func box(s: SurfaceTool, lo: Vector3, hi: Vector3, col: Color) -> void:
	var a := Vector3(lo.x, hi.y, hi.z)
	var b := hi
	var c := Vector3(hi.x, lo.y, hi.z)
	var d := Vector3(lo.x, lo.y, hi.z)
	var e := Vector3(lo.x, hi.y, lo.z)
	var f := Vector3(hi.x, hi.y, lo.z)
	var g := Vector3(hi.x, lo.y, lo.z)
	quad(s, a, b, c, d, col)
	quad(s, f, e, lo, g, col)
	quad(s, b, f, g, c, col)
	quad(s, e, a, d, lo, col)
	quad(s, e, f, b, a, col)


static func cyl(s: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, col: Color, n := 10) -> void:
	for i in n:
		var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		quad(s, base + d1 * r1 + Vector3.UP * h, base + d0 * r1 + Vector3.UP * h, base + d0 * r0, base + d1 * r0, col)


static func dome(s: SurfaceTool, base: Vector3, r: float, h: float, col: Color, onion := 0.0) -> void:
	for k in 7:
		var a0 := PI * 0.5 * k / 7.0
		var a1 := PI * 0.5 * (k + 1) / 7.0
		cyl(s, base + Vector3.UP * sin(a0) * h, (cos(a0) + onion * sin(a0 * 2.0)) * r, maxf((cos(a1) + onion * sin(a1 * 2.0)) * r, 0.03), (sin(a1) - sin(a0)) * h, col, 16)


static func beam(s: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := (b - a).normalized()
	var r := d.cross(Vector3.UP).normalized() * w * 0.5
	var u := Vector3.UP * h
	quad(s, a - r + u, b - r + u, b - r, a - r, col)
	quad(s, b + r + u, a + r + u, a + r, b + r, col)
	quad(s, a + r + u, b + r + u, b - r + u, a - r + u, col)


## 뾰족아치·둥근아치 구멍(검은 면 + 테두리)
static func arch(s: SurfaceTool, u: float, y: float, w: float, h: float, z: float, col: Color, rim: Color, pointed := false) -> void:
	for pass_i in 2:
		var gw := w if pass_i else w + 0.36
		var gz := z + (0.10 if pass_i else 0.05)
		var c := col if pass_i else rim
		var sh := h - w * 0.5
		quad(s, Vector3(u - gw / 2, y + sh, gz), Vector3(u + gw / 2, y + sh, gz), Vector3(u + gw / 2, y, gz), Vector3(u - gw / 2, y, gz), c)
		var prev := Vector3(u - gw / 2, y + sh, gz)
		for k in range(1, 9):
			var t := PI * k / 8.0
			var yy := sin(t) * gw * 0.5 * (1.0 if not pointed else 1.0 + 0.5 * pow(sin(t), 6.0))
			var p := Vector3(u - cos(t) * gw / 2, y + sh + yy, gz)
			tri(s, prev, p, Vector3(u, y + sh, gz), c)
			prev = p


static func win(s: SurfaceTool, u: float, y: float, w: float, h: float, z: float, frame: Color, glass := Color(0.12, 0.17, 0.2, 0.4)) -> void:
	box(s, Vector3(u - w / 2 - 0.15, y - 0.15, z - 0.1), Vector3(u + w / 2 + 0.15, y + h + 0.15, z + 0.07), frame)
	box(s, Vector3(u - w / 2, y, z - 0.1), Vector3(u + w / 2, y + h, z + 0.10), glass)


## 동아시아 기와지붕. lift = 처마 끝 들림, curve = 비탈의 오목함, hip = 0 맞배 / 0.35~0.5 팔작 / 1 우진각
static func asia_roof(s: SurfaceTool, x: float, z: float, h: float, rh: float, over: float, lift: float, curve: float, hip: float, tile: Color, ridge: Color, rw := 0.4) -> void:
	var X := x + over
	var Z := z + over
	var ns := 6
	var nu := 10
	var hw := func(t: float) -> float:
		if hip <= 0.0: return X
		return X - minf(t, hip) * Z * (0.95 if hip < 1.0 else minf(X / Z * 0.82, 0.95))
	var P := func(u: float, t: float, sd: float) -> Vector3:   # 앞뒤 비탈
		var px: float = hw.call(t) * u
		var up := lift * pow(absf(u), 3.0) * pow(1.0 - t, 2.0)
		return Vector3(px, h + rh * pow(t, curve) + up, sd * Z * (1.0 - t))
	for sd in [1.0, -1.0]:
		for j in ns:
			var t0 := float(j) / ns
			var t1 := float(j + 1) / ns
			for i in nu:
				var u0 := lerpf(-1, 1, float(i) / nu)
				var u1 := lerpf(-1, 1, float(i + 1) / nu)
				if sd > 0:
					quad(s, P.call(u0, t1, sd), P.call(u1, t1, sd), P.call(u1, t0, sd), P.call(u0, t0, sd), tile)
				else:
					quad(s, P.call(u1, t1, sd), P.call(u0, t1, sd), P.call(u0, t0, sd), P.call(u1, t0, sd), tile)
		# 처마 두께와 그늘
		for i in nu:
			var a: Vector3 = P.call(lerpf(-1, 1, float(i) / nu), 0.0, sd)
			var b: Vector3 = P.call(lerpf(-1, 1, float(i + 1) / nu), 0.0, sd)
			var dn := Vector3(0, -0.32, 0)
			var inn := Vector3(0, -0.45, -sd * over)
			if sd > 0:
				quad(s, a, b, b + dn, a + dn, ridge.darkened(0.25))
				quad(s, a + dn, b + dn, b + inn, a + inn, M("5b3a24", 8))
			else:
				quad(s, b, a, a + dn, b + dn, ridge.darkened(0.25))
	for sd in [1.0, -1.0]:
		if hip > 0.0:   # 옆 비탈
			for j in ns:
				var t0 := minf(float(j) / ns, hip)
				var t1 := minf(float(j + 1) / ns, hip)
				if t1 <= t0:
					continue
				for i in 6:
					var v0 := lerpf(-1, 1, i / 6.0)
					var v1 := lerpf(-1, 1, (i + 1) / 6.0)
					var q := func(v: float, t: float) -> Vector3:
						return Vector3(sd * float(hw.call(t)), h + rh * pow(t, curve) + lift * pow(absf(v), 3.0) * pow(1.0 - t, 2.0), v * Z * (1.0 - t))
					if sd > 0:
						quad(s, q.call(v1, t1), q.call(v0, t1), q.call(v0, t0), q.call(v1, t0), tile)
					else:
						quad(s, q.call(v0, t1), q.call(v1, t1), q.call(v1, t0), q.call(v0, t0), tile)
			for j in ns:   # 추녀마루
				var t0 := minf(float(j) / ns, hip)
				var t1 := minf(float(j + 1) / ns, hip)
				if t1 > t0:
					for f in [1.0, -1.0]:
						beam(s, P.call(sd, t0, f), P.call(sd, t1, f), rw * 0.8, rw * 0.8, ridge)
		if hip < 1.0:   # 합각(박공)
			var gx: float = hw.call(hip) - (0.5 if hip > 0.0 else over * 0.8)
			var gy := h + rh * pow(hip, curve)
			var gz := Z * (1.0 - hip)
			var col := M("e9e0cc", 10) if hip > 0.0 else M("d9cdb4", 10)
			if sd > 0:
				tri(s, Vector3(gx, h + rh - 0.1, 0), Vector3(gx, gy, -gz), Vector3(gx, gy, gz), col)
			else:
				tri(s, Vector3(-gx, h + rh - 0.1, 0), Vector3(-gx, gy, gz), Vector3(-gx, gy, -gz), col)
			for f in [1.0, -1.0]:   # 내림마루
				for j in ns:
					var t0 := maxf(float(j) / ns, hip)
					var t1 := maxf(float(j + 1) / ns, hip)
					if t1 > t0:
						beam(s, P.call(sd * 0.97, t0, f), P.call(sd * 0.97, t1, f), rw * 0.8, rw * 0.8, ridge)
	var tx: float = hw.call(1.0)
	for i in 6:   # 용마루: 양 끝이 살짝 들림
		var a := lerpf(-1, 1, i / 6.0)
		var b := lerpf(-1, 1, (i + 1) / 6.0)
		beam(s, Vector3(a * tx, h + rh + lift * 0.45 * a * a - 0.1, 0), Vector3(b * tx, h + rh + lift * 0.45 * b * b - 0.1, 0), rw, rw * 1.5, ridge)


## 서양 박공지붕(용마루가 길과 나란히) / face=true 면 박공이 정면
static func gable(s: SurfaceTool, x: float, z: float, h: float, rh: float, o: float, tile: Color, wall: Color, face := false) -> void:
	var a := x if not face else z
	var b := z if not face else x
	var v := func(p: float, y: float, q: float) -> Vector3: return Vector3(p, y, q) if not face else Vector3(q, y, -p)
	quad(s, v.call(-a - o, h + rh, 0), v.call(a + o, h + rh, 0), v.call(a + o, h - 0.3, b + o), v.call(-a - o, h - 0.3, b + o), tile)
	quad(s, v.call(a + o, h + rh, 0), v.call(-a - o, h + rh, 0), v.call(-a - o, h - 0.3, -b - o), v.call(a + o, h - 0.3, -b - o), tile)
	tri(s, v.call(a, h + rh - 0.2, 0), v.call(a, h - 0.1, -b), v.call(a, h - 0.1, b), wall)
	tri(s, v.call(-a, h + rh - 0.2, 0), v.call(-a, h - 0.1, b), v.call(-a, h - 0.1, -b), wall)
	quad(s, v.call(-a - o, h - 0.3, b + o), v.call(a + o, h - 0.3, b + o), v.call(a + o, h - 0.45, b), v.call(-a - o, h - 0.45, b), M("4a3626", 8))
	beam(s, v.call(-a - o, h + rh - 0.1, 0), v.call(a + o, h + rh - 0.1, 0), 0.4, 0.35, tile.darkened(0.2))


static func hipped(s: SurfaceTool, x: float, z: float, h: float, rh: float, o: float, tile: Color, rx := 0.45) -> void:
	var A := Vector3(-x - o, h, z + o)
	var B := Vector3(x + o, h, z + o)
	var C := Vector3(x + o, h, -z - o)
	var D := Vector3(-x - o, h, -z - o)
	var P := Vector3(-x * rx, h + rh, 0)
	var Q := Vector3(x * rx, h + rh, 0)
	quad(s, P, Q, B, A, tile)
	quad(s, Q, P, D, C, tile)
	tri(s, Q, C, B, tile)
	tri(s, P, A, D, tile)
	quad(s, A, B, C, D, M("4a3626", 8))


static func base(s: SurfaceTool, x: float, z: float, top := 0.6, grow := 0.2, col := Color(0.55, 0.51, 0.45, 0.5)) -> void:
	box(s, Vector3(-x - grow, -9, -z - grow), Vector3(x + grow, top, z + grow), col)


## ---------- 집 ----------
static func house(style: String, rng: RandomNumberGenerator) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pick := func(a: Array) -> Variant: return a[rng.randi() % a.size()]
	var dark := M("1f262b", 4)
	match style:
		"korea":
			var tiled := rng.randf() < 0.6
			var x := rng.randf_range(6.0, 7.6)
			var z := rng.randf_range(3.6, 4.4)
			var wood := M("6b4326", 4)
			base(s, x, z, 0.9, 0.9, M("9a9284", 5))                                    # 기단
			var wall := M("efe7d4", 10) if tiled else M("c9a878", 10)
			box(s, Vector3(-x, 0.9, -z), Vector3(x, 4.5, z), wall)
			var bays := 5
			for i in bays + 1:                                                         # 기둥
				var u := lerpf(-x, x, float(i) / bays)
				box(s, Vector3(u - 0.17, 0.9, z - 0.05), Vector3(u + 0.17, 4.5, z + 0.2), wood)
				if i < bays:
					var c := u + x / bays
					if i in [1, 2]:                                                    # 대청: 깊은 그늘 + 마루
						box(s, Vector3(c - x / bays + 0.2, 1.5, z - 0.02), Vector3(c + x / bays - 0.2, 4.1, z + 0.05), M("2b2019", 4))
					else:                                                              # 띠살 창호
						box(s, Vector3(c - 0.95, 1.7, z - 0.02), Vector3(c + 0.95, 3.8, z + 0.09), M("f3ead2", 3))
			box(s, Vector3(-x, 4.15, z), Vector3(x, 4.5, z + 0.24), wood)
			box(s, Vector3(-x, 1.2, z), Vector3(x, 1.45, z + 1.1), M("8a5c36", 8))       # 툇마루
			if tiled:
				asia_roof(s, x, z, 4.5, 3.1, 1.7, 0.95, 1.45, 0.42, M("4a525c", 7), M("d9d6cc", 4), 0.42)   # 검은 기와 + 흰 회 마루
			else:                                                                      # 초가: 둥글고 두툼한 이엉
				for k in 5:
					var a0 := PI * 0.5 * k / 5.0
					var a1 := PI * 0.5 * (k + 1) / 5.0
					var c0 := cos(a0)
					var c1 := cos(a1)
					var y0 := 4.1 + sin(a0) * 3.0
					var y1 := 4.1 + sin(a1) * 3.0
					var q0 := Vector2(x * 0.45 + (x * 0.55 + 1.2) * c0, (z + 1.2) * c0)
					var q1 := Vector2(x * 0.45 + (x * 0.55 + 1.2) * c1, (z + 1.2) * c1)
					var th := M("c2a262", 6)
					quad(s, Vector3(-q1.x, y1, q1.y), Vector3(q1.x, y1, q1.y), Vector3(q0.x, y0, q0.y), Vector3(-q0.x, y0, q0.y), th)
					quad(s, Vector3(q1.x, y1, -q1.y), Vector3(-q1.x, y1, -q1.y), Vector3(-q0.x, y0, -q0.y), Vector3(q0.x, y0, -q0.y), th)
					quad(s, Vector3(q1.x, y1, q1.y), Vector3(q1.x, y1, -q1.y), Vector3(q0.x, y0, -q0.y), Vector3(q0.x, y0, q0.y), th)
					quad(s, Vector3(-q1.x, y1, -q1.y), Vector3(-q1.x, y1, q1.y), Vector3(-q0.x, y0, q0.y), Vector3(-q0.x, y0, -q0.y), th)
			for sd in [-1.0, 1.0]:                                                     # 돌담 + 기와 얹기
				box(s, Vector3(sd * (x + 1.5) - 0.3, -6, -z), Vector3(sd * (x + 1.5) + 0.3, 2.0, z + 3.4), M("a39a88", 5))
				box(s, Vector3(sd * (x + 1.5) - 0.5, 2.0, -z), Vector3(sd * (x + 1.5) + 0.5, 2.3, z + 3.4), M("4a525c", 7))
		"japan":
			var x := rng.randf_range(5.0, 6.6)
			var z := rng.randf_range(4.6, 5.6)
			var two := rng.randf() < 0.7
			var wood := M(pick.call(["4b3425", "5a4030", "3d2c22"]), 8)
			base(s, x, z, 0.5, 0.15)
			box(s, Vector3(-x, 0.5, -z), Vector3(x, 3.9, z), wood)                        # 아래층: 검게 그을린 널벽
			for i in 4:                                                                # 세로 격자창(고시)
				var u := lerpf(-x + 1.3, x - 1.3, i / 3.0)
				if i == 1:
					box(s, Vector3(u - 0.95, 0.5, z), Vector3(u + 0.95, 3.0, z + 0.06), M("241a14", 4))
					box(s, Vector3(u - 1.0, 2.2, z + 0.06), Vector3(u + 1.0, 3.15, z + 0.12), M(pick.call(["2d4470", "7a2f2a", "35553f"]), 4))   # 포렴
				else:
					box(s, Vector3(u - 0.95, 1.0, z), Vector3(u + 0.95, 3.0, z + 0.05), M("d8c79c", 4))
					for k in 8:
						box(s, Vector3(u - 0.95 + k * 0.26, 0.9, z + 0.02), Vector3(u - 0.85 + k * 0.26, 3.1, z + 0.14), M("3a281c", 4))
			var top := 3.9
			if two:                                                                    # 눈썹지붕 + 흰 회벽 2층 + 세로 틈창
				quad(s, Vector3(-x - 0.4, 4.6, z), Vector3(x + 0.4, 4.6, z), Vector3(x + 0.4, 3.7, z + 1.8), Vector3(-x - 0.4, 3.7, z + 1.8), M("5a616a", 7))
				quad(s, Vector3(-x - 0.4, 3.7, z + 1.8), Vector3(x + 0.4, 3.7, z + 1.8), Vector3(x + 0.4, 3.6, z), Vector3(-x - 0.4, 3.6, z), M("4b3425", 8))
				top = 6.9
				box(s, Vector3(-x, 3.9, -z), Vector3(x, top, z), M("f0ebdf", 10))
				for u in [-x + 0.12, 0.0, x - 0.12]:
					box(s, Vector3(u - 0.12, 3.9, z), Vector3(u + 0.12, top, z + 0.1), M("3a281c", 4))
				for u in [-x * 0.5, x * 0.5]:
					box(s, Vector3(u - 1.2, 5.0, z), Vector3(u + 1.2, 6.2, z + 0.05), dark)
					for k in 7:
						box(s, Vector3(u - 1.2 + k * 0.36, 5.0, z + 0.03), Vector3(u - 1.0 + k * 0.36, 6.2, z + 0.12), M("f0ebdf", 4))
			if rng.randf() < 0.55:
				asia_roof(s, x, z, top, 2.7, 1.2, 0.12, 1.08, 0.0, M("555d66", 7), M("3c434b", 4), 0.45)   # 곧은 맞배 기와
			else:                                                                      # 널지붕에 돌 얹기
				gable(s, x, z, top, 2.0, 1.2, M("7b6650", 2), wood)
				for i in 9:
					var u := lerpf(-x, x, (i % 3) / 2.0)
					var t := 0.25 + 0.25 * (i / 3)
					box(s, Vector3(u - 0.25, top - 0.3 + 2.3 * t, (z + 1.2) * (1.0 - t) - 0.2), Vector3(u + 0.25, top + 0.15 + 2.3 * t, (z + 1.2) * (1.0 - t) + 0.2), M("8b8b88", 4))
		"china", "lingnan", "minnan", "annam":
			var x := rng.randf_range(5.4, 7.0)
			var z := rng.randf_range(4.6, 5.8)
			var two := rng.randf() < 0.5 and style != "minnan"
			var h := 7.4 if two else 4.6
			var wall: Color = {"china": M("eeebe3", 10), "lingnan": M("7d8785", 9), "minnan": M("b0492f", 9), "annam": M("e0ac45", 10)}[style]
			var red := M("7c2f22", 4) if style != "china" else M("5b3a28", 4)
			base(s, x, z, 0.7, 0.35)
			box(s, Vector3(-x, 0.7, -z), Vector3(x, h, z), wall)
			box(s, Vector3(-x + 0.6, 0.7, z - 0.05), Vector3(x - 0.6, 3.9, z + 0.05), red)                       # 정면은 나무 문살
			for i in 5:
				var u := lerpf(-x + 1.7, x - 1.7, i / 4.0)
				if i == 2:
					box(s, Vector3(u - 0.85, 0.8, z), Vector3(u + 0.85, 3.6, z + 0.1), M("2a1712", 4))
					box(s, Vector3(u - 1.1, 3.65, z), Vector3(u + 1.1, 4.3, z + 0.2), M("1d1a18", 4))                 # 편액
					box(s, Vector3(u - 0.7, 3.85, z), Vector3(u + 0.7, 4.1, z + 0.24), M("d6a83c", 4))
				else:
					box(s, Vector3(u - 0.8, 1.0, z), Vector3(u + 0.8, 3.6, z + 0.1), M("d9b98a", 3))
			for u in [-1.75, 1.75]:                                                                           # 홍등
				dome(s, Vector3(u, 2.95, z + 0.75), 0.42, 0.42, M("d2301f", 4))
				cyl(s, Vector3(u, 2.55, z + 0.75), 0.26, 0.42, 0.4, M("d2301f", 4), 8)
			if two:
				box(s, Vector3(-x + 0.4, 4.4, z), Vector3(x - 0.4, 4.6, z + 1.0), red)
				for i in 9:
					var u := lerpf(-x + 0.5, x - 0.5, i / 8.0)
					box(s, Vector3(u - 0.05, 4.6, z + 0.88), Vector3(u + 0.05, 5.4, z + 0.98), red)
				box(s, Vector3(-x + 0.4, 5.4, z + 0.86), Vector3(x - 0.4, 5.5, z + 1.0), red)
				for i in 3:
					var u := lerpf(-x * 0.6, x * 0.6, i / 2.0)
					box(s, Vector3(u - 1.0, 5.0, z), Vector3(u + 1.0, 6.7, z + 0.06), M("d9b98a", 3))
			var tile := M("4d5355", 7) if style in ["china", "lingnan"] else (M("a4513a", 7) if style == "minnan" else M("7d5240", 7))
			asia_roof(s, x, z, h, 2.7, 1.0, 0.25 if style != "minnan" else 0.5, 1.25, 0.0, tile, M("33383a", 4) if style != "minnan" else M("c56a46", 4), 0.4)
			for sd in [-1.0, 1.0]:
				var gx: float = sd * (x + 0.35)
				if style == "china":                                                                           # 마두장: 계단식 흰 방화벽 + 검은 기와
					for k in 3:
						var hz: float = [z + 1.1, z * 0.68, z * 0.30][k]
						var top: float = h + [0.7, 2.1, 3.5][k]
						box(s, Vector3(gx - 0.3, -3, -hz), Vector3(gx + 0.3, top, hz), M("f2efe8", 10))
						box(s, Vector3(gx - 0.55, top, -hz - 0.35), Vector3(gx + 0.55, top + 0.35, hz + 0.35), M("33383a", 7))
						for e in [-1.0, 1.0]:
							box(s, Vector3(gx - 0.3, top + 0.35, e * (hz + 0.15) - 0.3), Vector3(gx + 0.3, top + 0.85, e * (hz + 0.15) + 0.3), M("33383a", 4))
				elif style == "lingnan":                                                                      # 솥귀 모양 둥근 박공
					var prev := Vector2(z + 0.4, h - 0.2)
					for k in range(1, 11):
						var a := PI * k / 10.0
						var p := Vector2(cos(a) * (z * 0.62) + (0.0), h + 1.0 + sin(a) * 3.4)
						if k == 10:
							p = Vector2(-z - 0.4, h - 0.2)
						beam(s, Vector3(gx, prev.y, prev.x), Vector3(gx, p.y, p.x), 0.75, 0.35, M("2e3335", 4))
						var a0 := Vector3(gx + sd * 0.25, prev.y, prev.x)
						var a1 := Vector3(gx + sd * 0.25, p.y, p.x)
						var ce := Vector3(gx + sd * 0.25, h - 0.5, 0)
						if sd > 0: tri(s, a1, a0, ce, wall)
						else: tri(s, a0, a1, ce, wall)
						if sd > 0: tri(s, Vector3(gx - 0.25, prev.y, prev.x), Vector3(gx - 0.25, p.y, p.x), Vector3(gx - 0.25, h - 0.5, 0), wall)
						else: tri(s, Vector3(gx + 0.25, p.y, p.x), Vector3(gx + 0.25, prev.y, prev.x), Vector3(gx + 0.25, h - 0.5, 0), wall)
						prev = p
				elif style == "minnan":                                                                       # 제비꼬리 용마루
					for f in [-0.35, 0.35]:
						beam(s, Vector3(sd * (x * 0.55), h + 2.75, 0), Vector3(sd * (x + 1.9), h + 4.7, f * 2.0), 0.28, 0.35, M("c56a46", 4))
		"hansa":
			var x := rng.randf_range(3.6, 5.0)
			var z := 6.0
			var fl := rng.randi_range(2, 4)
			var h := 1.0 + fl * 3.6
			var wall := M(pick.call(["9a4a34", "a8573c", "7f3c2e", "b5714a", "cfae7c"]), 9)
			var white := M("e8e0cc", 4)
			base(s, x, z, 0.8)
			box(s, Vector3(-x, 0.8, -z), Vector3(x, h, z), wall)
			var gh := x * 1.7
			gable(s, x - 0.1, z - 0.3, h, gh, 0.1, M(pick.call(["8e3f2b", "9c4a33", "4b4f58"]), 1), wall, true)
			var steps := 6                                                                                    # 계단 박공
			for k in steps:
				var hw := x * (1.0 - float(k) / steps) + 0.15
				var y0 := h + gh * k / steps
				var y1 := h + gh * (k + 1) / steps + 0.35
				box(s, Vector3(-hw, y0 - 0.2, z - 0.35), Vector3(hw, y1, z + 0.1), wall)
				for sd in [-1.0, 1.0]:
					var wx := x / steps + 0.2
					box(s, Vector3(sd * hw - (wx if sd > 0 else 0.1), y1, z - 0.45), Vector3(sd * hw + (0.1 if sd > 0 else wx), y1 + 0.22, z + 0.2), white)
			for f in fl:
				var y := 1.4 + f * 3.6
				if f > 0: box(s, Vector3(-x, y - 0.75, z), Vector3(x, y - 0.5, z + 0.14), white)                        # 흰 돌띠
				for i in 3:
					var u := lerpf(-x * 0.62, x * 0.62, i / 2.0)
					if f == 0 and i == 1:
						arch(s, u, 0.8, 1.5, 2.9, z, M("3f5a45", 8), white)
					else:
						win(s, u, y, 1.15, 2.1, z, white)
						box(s, Vector3(u - 0.05, y, z + 0.1), Vector3(u + 0.05, y + 2.1, z + 0.14), white)
						box(s, Vector3(u - 0.55, y + 1.2, z + 0.1), Vector3(u + 0.55, y + 1.3, z + 0.14), white)
			win(s, 0, h + gh * 0.2, 1.1, 1.8, z + 0.05, white, M("5a3a26", 8))
			box(s, Vector3(-0.12, h + gh * 0.66, z), Vector3(0.12, h + gh * 0.66 + 0.3, z + 1.7), M("4a3222", 4))         # 짐 올리는 도르래 들보
		"timber":
			var x := rng.randf_range(4.2, 5.6)
			var z := 5.0
			var fl := rng.randi_range(2, 3)
			var plaster := M(pick.call(["efe5cc", "e6d3a8", "f3ead6", "d9b98f"]), 10)
			var oak := M("3e2a1c", 4)
			base(s, x, z, 0.9)
			var y := 0.9
			for f in fl:                                                                                        # 위층일수록 앞으로 내민다
				var j := f * 0.55
				box(s, Vector3(-x, y, -z), Vector3(x, y + 3.2, z + j), plaster if f > 0 or rng.randf() < 0.5 else M("8d8372", 5))
				var zz := z + j
				for q in [y, y + 1.6, y + 3.0]:
					box(s, Vector3(-x - 0.05, q, zz), Vector3(x + 0.05, q + 0.24, zz + 0.12), oak)
				for i in 6:
					var u := lerpf(-x + 0.1, x - 0.1, i / 5.0)
					box(s, Vector3(u - 0.12, y, zz), Vector3(u + 0.12, y + 3.2, zz + 0.11), oak)
				for i in [0, 4]:                                                                              # 비스듬한 버팀목
					var u0 := lerpf(-x + 0.1, x - 0.1, i / 5.0)
					var u1 := lerpf(-x + 0.1, x - 0.1, (i + 1) / 5.0)
					if i == 4:
						var tmp := u0
						u0 = u1
						u1 = tmp
					var a := Vector3(u0, y + 0.2, zz + 0.1)
					var b := Vector3(u1, y + 1.7, zz + 0.1)
					var w := Vector3(0, 0.26, 0)
					if u0 < u1: quad(s, a + w, b + w, b, a, oak)
					else: quad(s, b + w, a + w, a, b, oak)
				for i in [1, 3]:
					var u := lerpf(-x + 0.1, x - 0.1, (i + 0.5) / 5.0)
					if f == 0 and i == 1:
						box(s, Vector3(u - 0.7, y, zz), Vector3(u + 0.7, y + 2.5, zz + 0.14), M("5a3820", 8))
					else:
						box(s, Vector3(u - 0.75, y + 1.7, zz), Vector3(u + 0.75, y + 2.95, zz + 0.13), M("b9c0a8", 3))
				y += 3.2
			var ov := (fl - 1) * 0.55
			gable(s, x, z + ov, y, x * 1.35, 0.5, M(pick.call(["8a4a34", "6d5a44", "5b4c3e"]), 1), plaster, true)
			box(s, Vector3(-0.12, y, z + ov), Vector3(0.12, y + x * 1.2, z + ov + 0.12), oak)
			for sd in [-1.0, 1.0]:
				var a := Vector3(sd * x, y, z + ov + 0.1)
				var b := Vector3(0, y + x * 1.3, z + ov + 0.1)
				var w := Vector3(0, 0.3, 0)
				if sd < 0: quad(s, a + w, b + w, b, a, oak)
				else: quad(s, b + w, a + w, a, b, oak)
			win(s, 0, y + 0.7, 1.0, 1.3, z + ov, oak, M("b9c0a8", 3))
			box(s, Vector3(x * 0.4, y, -2.2), Vector3(x * 0.4 + 1.2, y + x * 1.35 + 1.6, -1.0), M("8c4a38", 9))
		"nordic":
			var x := rng.randf_range(4.6, 6.2)
			var z := 4.4
			var fl := rng.randi_range(1, 2)
			var h := 1.0 + fl * 3.2
			var wall := M(pick.call(["8f2f22", "a23b28", "c98f2e", "7a5a38", "d8d2c0"]), 8)
			var white := M("f0ece0", 4)
			base(s, x, z, 0.9)
			box(s, Vector3(-x, 0.9, -z), Vector3(x, h, z), wall)
			for u in [-x, x]:
				box(s, Vector3(u - 0.16, 0.9, z - 0.1), Vector3(u + 0.16, h, z + 0.12), white)
			for f in fl:
				for i in 4:
					var u := lerpf(-x + 1.3, x - 1.3, i / 3.0)
					if f == 0 and i == 1: box(s, Vector3(u - 0.7, 0.9, z), Vector3(u + 0.7, 3.2, z + 0.12), M("35513f", 8))
					else: win(s, u, 1.9 + f * 3.2, 0.95, 1.35, z, white)
			gable(s, x, z, h, 3.8, 0.6, M("5d7a3a", 6) if rng.randf() < 0.45 else M("3f434a", 1), wall)              # 잔디 지붕 / 돌판 지붕
			box(s, Vector3(-0.6, h + 2, -0.6), Vector3(0.6, h + 5.0, 0.6), M("d8d2c4", 10))
		"stonegable":
			var x := rng.randf_range(4.4, 6.0)
			var z := 5.0
			var fl := rng.randi_range(2, 3)
			var h := 1.0 + fl * 3.4
			var wall := M(pick.call(["cfc3a8", "bdb196", "ddd2b8", "a9a08c"]), 5)
			base(s, x, z, 0.8)
			box(s, Vector3(-x, 0.8, -z), Vector3(x, h, z), wall)
			for f in fl:
				for i in 3:
					var u := lerpf(-x * 0.62, x * 0.62, i / 2.0)
					if f == 0 and i == 1: arch(s, u, 0.8, 1.7, 3.0, z, M("4c3524", 8), M("e8e0cc", 4))
					else:
						win(s, u, 1.8 + f * 3.4, 1.05, 1.8, z, M("e8e0cc", 4))
						for sd in [-1.0, 1.0]: box(s, Vector3(u + sd * 0.98 - 0.28, 1.8 + f * 3.4, z), Vector3(u + sd * 0.98 + 0.28, 3.6 + f * 3.4, z + 0.12), M("56738a", 8))
			hipped(s, x, z, h, 4.6, 0.4, M("4a5260", 1), 0.62)                                                   # 가파른 청회색 슬레이트 + 지붕창
			for u in [-x * 0.35, x * 0.35]:
				box(s, Vector3(u - 0.8, h + 0.6, z - 1.8), Vector3(u + 0.8, h + 2.5, z - 0.4), wall)
				box(s, Vector3(u - 0.45, h + 0.9, z - 0.5), Vector3(u + 0.45, h + 2.2, z - 0.32), dark)
				tri(s, Vector3(u, h + 3.4, z - 0.35), Vector3(u + 1.0, h + 2.5, z - 0.35), Vector3(u - 1.0, h + 2.5, z - 0.35), M("4a5260", 4))
			box(s, Vector3(x * 0.6, h, -1), Vector3(x * 0.6 + 1.3, h + 6.2, 0.2), wall)
		"iberia", "colonial":
			var x := rng.randf_range(5.0, 6.8)
			var z := 5.2
			var fl := rng.randi_range(1, 3) if style == "iberia" else rng.randi_range(1, 2)
			var h := 1.0 + fl * 3.6
			var wall := M(pick.call(["f4efe2", "f4efe2", "efdcae", "f0c9a4", "e9b98c"] if style == "iberia" else ["f3e8cf", "e8b06a", "d98a62", "efd9a2"]), 10)
			var stone := M("cdbb98", 5)
			base(s, x, z, 0.7)
			box(s, Vector3(-x, 0.7, -z), Vector3(x, h, z), wall)
			for u in [-x, x]: box(s, Vector3(u - 0.35, 0.7, z - 0.3), Vector3(u + 0.35, h, z + 0.1), stone)                # 모서리 돌
			if style == "iberia" and rng.randf() < 0.5: box(s, Vector3(-x + 0.3, 0.7, z), Vector3(x - 0.3, 1.9, z + 0.06), M("2f5f97", 3))   # 푸른 타일 띠
			for f in fl:
				for i in 3:
					var u := lerpf(-x * 0.6, x * 0.6, i / 2.0)
					if f == 0 and i == 1: arch(s, u, 0.7, 1.9, 3.1, z, M("4a2f1e", 8), stone)
					elif f > 0:                                                                              # 발코니
						win(s, u, 1.0 + f * 3.6, 1.1, 2.3, z, stone, M("355a48", 8))
						box(s, Vector3(u - 1.0, 0.75 + f * 3.6, z), Vector3(u + 1.0, 0.95 + f * 3.6, z + 0.85), stone)
						for k in 7: box(s, Vector3(u - 0.95 + k * 0.31, 0.95 + f * 3.6, z + 0.78), Vector3(u - 0.90 + k * 0.31, 1.9 + f * 3.6, z + 0.83), M("1e1e20", 4))
						box(s, Vector3(u - 1.0, 1.88 + f * 3.6, z + 0.74), Vector3(u + 1.0, 1.96 + f * 3.6, z + 0.86), M("1e1e20", 4))
					else: win(s, u, 1.7, 1.1, 1.6, z, stone)
			if style == "colonial":                                                                          # 앞쪽 나무 회랑
				for i in 5: box(s, Vector3(lerpf(-x, x, i / 4.0) - 0.14, 0, z + 2.0), Vector3(lerpf(-x, x, i / 4.0) + 0.14, 3.7, z + 2.28), M("5d3f28", 4))
				quad(s, Vector3(-x - 0.3, 4.4, z), Vector3(x + 0.3, 4.4, z), Vector3(x + 0.3, 3.6, z + 2.6), Vector3(-x - 0.3, 3.6, z + 2.6), M("b0573a", 1))
			gable(s, x, z, h, 2.3, 0.7, M(pick.call(["b45a38", "a94f32", "c06a42"]), 1), wall)
			box(s, Vector3(-x * 0.6, h, -2), Vector3(-x * 0.6 + 1.0, h + 3.4, -1), wall)
		"italy", "venice":
			var ven := style == "venice"
			var x := rng.randf_range(4.8, 6.4)
			var z := 5.2
			var fl := rng.randi_range(2, 4)
			var h := 1.0 + fl * 3.5
			var wall := M(pick.call(["c9694a", "d98a62", "e3b07a", "c55a45", "ead0a4"] if ven else ["e6b476", "d98f5e", "efd6a6", "cf7f58", "f0e0bd"]), 10)
			var stone := M("ece5d4", 4)
			base(s, x, z, 0.7)
			box(s, Vector3(-x, 0.7, -z), Vector3(x, h, z), wall)
			for f in fl:
				var y := 1.0 + f * 3.5
				if f > 0: box(s, Vector3(-x, y - 0.25, z), Vector3(x, y - 0.02, z + 0.12), stone)
				if ven and f == 1:                                                                         # 뾰족아치가 이어진 가운데 창 + 난간
					for i in 4: arch(s, -1.95 + i * 1.3, y + 0.1, 0.9, 2.9, z, dark, stone, true)
					box(s, Vector3(-2.9, y - 0.2, z), Vector3(2.9, y + 0.7, z + 0.7), stone)
					for u in [-x * 0.78, x * 0.78]: arch(s, u, y + 0.4, 0.85, 2.3, z, dark, stone, true)
					continue
				for i in 4:
					var u := lerpf(-x * 0.72, x * 0.72, i / 3.0)
					if f == 0: arch(s, u, 0.7, 1.7, 3.0, z, M("3a2a20", 8), stone, ven)                            # 1층 아치 회랑
					else:
						win(s, u, y + 0.6, 0.95, 1.9, z, stone)
						for sd in [-1.0, 1.0]: box(s, Vector3(u + sd * 0.85 - 0.25, y + 0.6, z), Vector3(u + sd * 0.85 + 0.25, y + 2.5, z + 0.12), M("3f6a52", 8))
			box(s, Vector3(-x - 0.3, h - 0.35, -z - 0.3), Vector3(x + 0.3, h, z + 0.45), stone)
			hipped(s, x, z, h, 2.1, 0.8, M(pick.call(["b25a3a", "a65236"]), 1), 0.4)
			if ven:                                                                                       # 뒤집힌 원뿔 굴뚝
				cyl(s, Vector3(x * 0.5, h + 0.6, 0), 0.4, 0.4, 2.4, wall, 8)
				cyl(s, Vector3(x * 0.5, h + 3.0, 0), 0.4, 0.95, 1.3, wall, 8)
		"ottoman":
			var x := rng.randf_range(4.6, 6.0)
			var z := 4.6
			var fl := rng.randi_range(2, 3)
			var wood := M(pick.call(["9c4a34", "b98a55", "d9c39a", "7f6a4c", "a9b2a4"]), 2)
			var trim := M("efe6d2", 4)
			base(s, x, z, 0.6)
			box(s, Vector3(-x, 0.6, -z), Vector3(x, 3.9, z), M("b7ab93", 5))
			arch(s, 0, 0.6, 1.8, 2.9, z, M("4a2f1e", 8), M("d9ccb0", 4))
			var y := 3.9
			for f in range(1, fl):                                                                          # 위층 나무벽이 길로 튀어나온 줌바
				box(s, Vector3(-x - 0.2, y, -z), Vector3(x + 0.2, y + 3.4, z + 0.3), wood)
				box(s, Vector3(-2.3, y, z), Vector3(2.3, y + 3.4, z + 1.7), wood)
				for sd in [-1.0, 1.0]: beam(s, Vector3(sd * 2.0, y - 1.2, z), Vector3(sd * 2.0, y, z + 1.6), 0.25, 0.25, M("4a3222", 4))
				for i in 4: win(s, -1.65 + i * 1.1, y + 0.9, 0.7, 1.8, z + 1.7, trim)
				for u in [-x + 1.0, x - 1.0]: win(s, u, y + 0.9, 0.8, 1.8, z + 0.3, trim)
				y += 3.4
			hipped(s, x, z + 0.8, y, 1.9, 1.3, M("a5543a", 1), 0.5)
		"levant", "maghreb", "swahili", "gulf", "haveli":
			var x := rng.randf_range(4.8, 6.6)
			var z := rng.randf_range(4.6, 6.0)
			var fl := rng.randi_range(1, 3)
			var h := 0.8 + fl * 3.7
			var wall := M(pick.call({"levant": ["d9bf8c", "e3cc9c", "c9a872"], "maghreb": ["f3efe6", "f3efe6", "eadfc8"], "swahili": ["ece5d5", "ddd2bb", "f2ede0"], "gulf": ["cfb083", "c2a071", "dcc296"], "haveli": ["d8a26a", "e6c08a", "c98658", "efe0c4"]}[style]), 5 if style == "levant" else 10)
			var wood := M("5a3a24", 3)
			base(s, x, z, 0.4, 0.1, wall.darkened(0.2))
			box(s, Vector3(-x, 0.4, -z), Vector3(x, h, z), wall)
			box(s, Vector3(-x - 0.12, h, -z - 0.12), Vector3(x + 0.12, h + 0.95, -z + 0.25), wall)
			box(s, Vector3(-x - 0.12, h, z - 0.25), Vector3(x + 0.12, h + 0.95, z + 0.12), wall)
			for sd in [-1.0, 1.0]: box(s, Vector3(sd * x - 0.2, h, -z), Vector3(sd * x + 0.2, h + 0.95, z), wall)
			quad(s, Vector3(-x, h + 0.05, -z), Vector3(x, h + 0.05, -z), Vector3(x, h + 0.05, z), Vector3(-x, h + 0.05, z), wall.darkened(0.1))
			if style in ["levant", "swahili", "maghreb"]:                                                       # 톱니 난간
				for i in 9:
					var u := lerpf(-x + 0.4, x - 0.4, i / 8.0)
					box(s, Vector3(u - 0.3, h + 0.95, z - 0.2), Vector3(u + 0.3, h + 1.5, z + 0.1), wall)
			var dc := {"levant": "5a3a24", "maghreb": "2f6a86", "swahili": "4a2c1a", "gulf": "5a3a24", "haveli": "3d5f5a"}
			box(s, Vector3(-1.5, 0.4, z), Vector3(1.5, 4.0, z + 0.14), M("efe6d2" if style != "swahili" else "7a4a2a", 5 if style != "swahili" else 3))
			arch(s, 0, 0.4, 1.8, 3.2, z + 0.12, M(dc[style], 8), M("d2ab4a" if style == "swahili" else "b89a68", 4), style in ["levant", "maghreb", "haveli"])
			for f in fl:
				var y := 1.4 + f * 3.7
				for i in 3:
					var u := lerpf(-x * 0.66, x * 0.66, i / 2.0)
					if f == 0:
						if i != 1: win(s, u, 2.3, 0.6, 0.9, z, wall.darkened(0.15))
					elif style == "levant" and i != 1:                                                       # 마슈라비야: 튀어나온 나무 살창
						box(s, Vector3(u - 0.95, y - 0.5, z), Vector3(u + 0.95, y + 2.2, z + 0.95), wood)
						box(s, Vector3(u - 1.05, y + 2.2, z), Vector3(u + 1.05, y + 2.4, z + 1.1), M("5a3a24", 4))
						box(s, Vector3(u - 0.7, y - 0.9, z), Vector3(u + 0.7, y - 0.5, z + 0.6), M("5a3a24", 4))
					elif style == "haveli":                                                                   # 기둥 달린 조각 발코니 + 차자
						arch(s, u, y, 1.2, 2.3, z, dark, M("8a4f34", 4), true)
						box(s, Vector3(u - 1.05, y - 0.5, z), Vector3(u + 1.05, y + 0.45, z + 0.9), M("9a6040", 3))
						for e in [-0.95, 0.95]: box(s, Vector3(u + e - 0.09, y + 0.45, z + 0.72), Vector3(u + e + 0.09, y + 2.4, z + 0.9), M("8a4f34", 4))
						quad(s, Vector3(u - 1.2, y + 2.8, z), Vector3(u + 1.2, y + 2.8, z), Vector3(u + 1.4, y + 2.3, z + 1.3), Vector3(u - 1.4, y + 2.3, z + 1.3), M("b5714a", 4))
					else:
						arch(s, u, y, 0.9, 1.9, z, M("3a4f5a", 3) if style == "maghreb" else dark, M("ffffff" if style == "maghreb" else "b89a68", 4), style != "gulf")
			if style == "gulf":                                                                              # 바람탑(바드기르)
				box(s, Vector3(x * 0.2, h, -2.6), Vector3(x * 0.2 + 2.6, h + 6.5, 0), wall)
				for k in 4: box(s, Vector3(x * 0.2 + 0.25 + k * 0.6, h + 3.2, 0), Vector3(x * 0.2 + 0.55 + k * 0.6, h + 6.0, 0.08), dark)
				box(s, Vector3(x * 0.2 - 0.2, h + 6.5, -2.8), Vector3(x * 0.2 + 2.8, h + 6.8, 0.2), wall)
			elif style == "maghreb" and rng.randf() < 0.3: dome(s, Vector3(-x * 0.4, h + 0.4, -1), 2.2, 2.2, M("f7f4ec", 10))
			elif style == "haveli" and rng.randf() < 0.4:                                                       # 옥상 정자(차트리)
				for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: box(s, Vector3(e.x * 1.2 - 0.12, h, e.y * 1.2 - 0.12), Vector3(e.x * 1.2 + 0.12, h + 2.6, e.y * 1.2 + 0.12), M("e6c08a", 4))
				dome(s, Vector3(0, h + 2.6, 0), 1.9, 1.7, M("efe0c4", 10), 0.12)
		"yemen":
			var x := rng.randf_range(3.8, 5.0)
			var z := 4.4
			var fl := rng.randi_range(3, 6)
			var wall := M(pick.call(["a8764a", "b98558", "946340"]), 9)
			var gyp := M("f4efe2", 4)
			base(s, x, z, 2.6, 0.12, M("8a7a62", 5))
			box(s, Vector3(-x, 0.4, -z), Vector3(x, 1.0 + fl * 3.3, z), wall)
			for f in fl:                                                                                    # 탑집: 층마다 흰 석고 띠와 부채창
				var y := 1.0 + f * 3.3
				if f > 0:
					box(s, Vector3(-x - 0.03, y - 0.35, z - 0.1), Vector3(x + 0.03, y - 0.12, z + 0.07), gyp)
					for k in 12: box(s, Vector3(lerpf(-x, x, (k + 0.25) / 12.0), y - 0.75, z), Vector3(lerpf(-x, x, (k + 0.75) / 12.0), y - 0.5, z + 0.06), gyp)
				for i in 3:
					var u := lerpf(-x * 0.62, x * 0.62, i / 2.0)
					if f == 0:
						if i == 1: arch(s, u, 0.4, 1.4, 2.4, z, M("4a2f1e", 8), gyp)
					else: arch(s, u, y + 0.2, 0.95, 2.2, z, M("3f4a52", 3) if f % 2 else dark, gyp)
			var h := 1.0 + fl * 3.3
			for i in 7: box(s, Vector3(lerpf(-x, x - 0.7, i / 6.0), h, z - 0.3), Vector3(lerpf(-x, x - 0.7, i / 6.0) + 0.7, h + 0.8, z + 0.06), gyp if i % 2 else wall)
		"kerala":
			var x := rng.randf_range(5.0, 6.6)
			var z := 4.6
			var wall := M(pick.call(["f3ecdc", "f0d9a8", "e9c9a6"]), 10)
			base(s, x + 1.4, z + 1.4, 0.8, 0.2, M("a8543c", 5))                                                 # 붉은 라테라이트 기단
			box(s, Vector3(-x, 0.8, -z), Vector3(x, 4.6, z), wall)
			for i in 6: cyl(s, Vector3(lerpf(-x - 0.9, x + 0.9, i / 5.0), 0.8, z + 1.3), 0.24, 0.20, 3.3, M("5d3a24", 4), 8)
			box(s, Vector3(-0.8, 0.8, z), Vector3(0.8, 3.4, z + 0.1), M("4a2c1a", 3))
			for u in [-x * 0.6, x * 0.6]: box(s, Vector3(u - 0.8, 1.7, z), Vector3(u + 0.8, 3.2, z + 0.08), M("6a4428", 3))
			hipped(s, x, z, 4.0, 2.4, 2.1, M("a34e34", 1), 0.8)                                                 # 낮게 드리운 겹지붕
			box(s, Vector3(-x * 0.62, 5.4, -z * 0.5), Vector3(x * 0.62, 6.6, z * 0.5), M("6a4428", 3))
			gable(s, x * 0.66, z * 0.55, 6.5, 2.5, 0.8, M("a34e34", 1), M("6a4428", 3))
		"malay":
			var x := rng.randf_range(4.6, 6.0)
			var z := 3.8
			var wood := M(pick.call(["8a5a34", "a06f42", "6f4a2e"]), 8)
			for i in 4:                                                                                     # 기둥 위 집
				for k in 3: cyl(s, Vector3(lerpf(-x + 0.4, x - 0.4, i / 3.0), -9, lerpf(-z + 0.4, z - 0.4, k / 2.0)), 0.22, 0.22, 11.4, M("4a3222", 4), 6)
			box(s, Vector3(-x - 0.6, 2.2, -z), Vector3(x + 0.6, 2.5, z + 1.5), M("7a5432", 8))
			box(s, Vector3(-x, 2.5, -z), Vector3(x, 5.3, z), wood)
			for i in 3: box(s, Vector3(lerpf(-x * 0.6, x * 0.6, i / 2.0) - 0.75, 3.0 if i != 1 else 2.5, z), Vector3(lerpf(-x * 0.6, x * 0.6, i / 2.0) + 0.75, 4.7, z + 0.08), M("3a261a", 4) if i == 1 else M("d8b070", 3))
			for k in 5: box(s, Vector3(-0.7, -0.4 + k * 0.55, z + 3.4 - k * 0.42), Vector3(0.7, -0.25 + k * 0.55, z + 3.8 - k * 0.42), M("6b4a2c", 4))
			for i in 10:                                                                                    # 말안장처럼 휜 용마루
				var u0 := lerpf(-1, 1, i / 10.0)
				var u1 := lerpf(-1, 1, (i + 1) / 10.0)
				var ry := func(u: float) -> float: return 8.2 + 2.3 * u * u
				var ex := func(u: float) -> float: return u * (x + 0.9)
				var rx := func(u: float) -> float: return u * (x + 2.3)
				var th := M("7d6338", 6)
				quad(s, Vector3(rx.call(u0), ry.call(u0), 0), Vector3(rx.call(u1), ry.call(u1), 0), Vector3(ex.call(u1), 4.6, z + 1.2), Vector3(ex.call(u0), 4.6, z + 1.2), th)
				quad(s, Vector3(rx.call(u1), ry.call(u1), 0), Vector3(rx.call(u0), ry.call(u0), 0), Vector3(ex.call(u0), 4.6, -z - 1.2), Vector3(ex.call(u1), 4.6, -z - 1.2), th)
				beam(s, Vector3(rx.call(u0), ry.call(u0), 0), Vector3(rx.call(u1), ry.call(u1), 0), 0.4, 0.3, M("4a3222", 4))
			for sd in [-1.0, 1.0]:
				var a := Vector3(sd * (x + 1.9), 10.2, 0)
				var b := Vector3(sd * (x + 0.6), 4.7, z + 0.9)
				var c := Vector3(sd * (x + 0.6), 4.7, -z - 0.9)
				if sd > 0: tri(s, a, c, b, M("a8743c", 3))
				else: tri(s, a, b, c, M("a8743c", 3))
		"siam":
			var x := rng.randf_range(4.6, 5.8)
			var z := 4.0
			var wood := M(pick.call(["8a4a2c", "7a3f28", "9c6236"]), 8)
			for i in 4:
				for k in 3: cyl(s, Vector3(lerpf(-x + 0.4, x - 0.4, i / 3.0), -9, lerpf(-z + 0.4, z - 0.4, k / 2.0)), 0.24, 0.22, 11.2, M("4a3222", 4), 6)
			box(s, Vector3(-x - 0.4, 2.0, -z - 0.4), Vector3(x + 0.4, 2.3, z + 1.6), M("6b4a2c", 8))
			box(s, Vector3(-x, 2.3, -z), Vector3(x, 5.4, z), wood)
			for i in 3: box(s, Vector3(lerpf(-x * 0.6, x * 0.6, i / 2.0) - 0.7, 2.9, z), Vector3(lerpf(-x * 0.6, x * 0.6, i / 2.0) + 0.7, 4.8, z + 0.09), M("3a261a", 4) if i == 1 else M("c99a58", 3))
			for tier in 2:                                                                                   # 겹지붕 + 뾰족한 용마루 끝
				var y := 5.2 + tier * 1.5
				var rx := x + 0.9 - tier * 1.7
				var tile := M("a5482e" if tier == 0 else "b8763a", 7)
				quad(s, Vector3(-rx, y + 4.0, 0), Vector3(rx, y + 4.0, 0), Vector3(rx, y, z + 1.2 - tier * 1.1), Vector3(-rx, y, z + 1.2 - tier * 1.1), tile)
				quad(s, Vector3(rx, y + 4.0, 0), Vector3(-rx, y + 4.0, 0), Vector3(-rx, y, -z - 1.2 + tier * 1.1), Vector3(rx, y, -z - 1.2 + tier * 1.1), tile)
				for sd in [-1.0, 1.0]:
					var zz := z + 0.8 - tier * 1.1
					var a := Vector3(sd * (rx - 0.4), y + 3.7, 0)
					if sd > 0: tri(s, a, Vector3(a.x, y, -zz), Vector3(a.x, y, zz), wood)
					else: tri(s, a, Vector3(a.x, y, zz), Vector3(a.x, y, -zz), wood)
					beam(s, Vector3(sd * rx, y + 3.9, 0), Vector3(sd * (rx + 0.9), y + 5.6, 0), 0.18, 0.3, M("d8a83a", 4))
		"hut", "taino":
			var n := 3 if style == "hut" else 2
			for i in n:                                                                                     # 둥근 흙집 / 둥근 나무집 무리
				var c := Vector3(-5.5 + i * 5.5 + (2.5 if n == 2 else 0.0), 0, rng.randf_range(-2.5, 2.0))
				var r := rng.randf_range(2.2, 3.2)
				var wall := M(pick.call(["b0713f", "a5623a", "c08a55"]), 10) if style == "hut" else M(pick.call(["8a6238", "a07a48"]), 8)
				cyl(s, c + Vector3.DOWN * 8, r, r, 10.9, wall, 14)
				if style == "hut": cyl(s, c + Vector3.UP * 1.5, r + 0.04, r + 0.04, 0.45, M("e8d8b4", 3), 14)                   # 무늬 띠
				cyl(s, c + Vector3.UP * 2.6, r + 1.1, r * 0.45, r * 0.95, M("b3924f", 6), 14)
				cyl(s, c + Vector3.UP * (2.6 + r * 0.95), r * 0.5, 0.06, r * 0.95, M("a5843f", 6), 14)
				box(s, c + Vector3(-0.6, 0, r - 0.35), c + Vector3(0.6, 2.2, r + 0.1), M("2b1c12", 4))
			if style == "taino":
				box(s, Vector3(-0.1, 0, 4.5), Vector3(0.1, 2.2, 4.7), M("5a3f26", 4))
				box(s, Vector3(3.4, 0, 4.5), Vector3(3.6, 2.2, 4.7), M("5a3f26", 4))
				beam(s, Vector3(0, 1.2, 4.6), Vector3(3.5, 1.2, 4.6), 0.9, 0.08, M("e2d3ac", 4))                              # 해먹
			else:
				cyl(s, Vector3(0, 0, 4.8), 0.5, 0.6, 1.0, M("8a4a2e", 4), 8)
	return s.commit()


## ---------- 언덕 위 상징 건물 ----------
static func icon(style: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := M("d2a53c", 4)
	match style:
		"korea":                                                                                              # 석축 홍예문 + 2층 문루, 단청
			box(s, Vector3(-17, -14, -8), Vector3(17, 6, 8), M("a59c8a", 5))
			arch(s, 0, -1, 5, 6.2, 8.02, M("2b231c", 4), M("8f8674", 5))
			for i in 12: box(s, Vector3(-17 + i * 2.9, 6, 7.2), Vector3(-15.2 + i * 2.9, 7.4, 8), M("a59c8a", 5))
			for k in 2:
				var x := 11.5 - k * 2.4
				var z := 5.2 - k * 1.1
				var y := 6.2 + k * 6.6
				box(s, Vector3(-x, y, -z), Vector3(x, y + 4.2, z), M("8a2f24", 4))
				for i in 6: box(s, Vector3(lerpf(-x, x, i / 5.0) - 0.22, y, z), Vector3(lerpf(-x, x, i / 5.0) + 0.22, y + 4.2, z + 0.3), M("a8392b", 4))
				for i in 5: box(s, Vector3(lerpf(-x, x, (i + 0.5) / 5.0) - 1.3, y + 0.8, z), Vector3(lerpf(-x, x, (i + 0.5) / 5.0) + 1.3, y + 3.2, z + 0.1), M("dcc48e", 3))
				box(s, Vector3(-x, y + 3.3, z), Vector3(x, y + 4.2, z + 0.4), M("2f7d6b", 4))
				box(s, Vector3(-x - 0.5, y + 4.2, -z - 0.5), Vector3(x + 0.5, y + 4.8, z + 0.7), M("3b6ea0", 4))
				asia_roof(s, x, z, y + 4.7, 4.2 if k else 2.6, 2.6, 1.5, 1.5, 0.42 if k else 1.0, M("454d57", 7), M("dedbd2", 4), 0.6)
		"japan":                                                                                              # 흰 천수각: 돌 기단 + 층마다 지붕과 치도리 박공
			for k in 5: box(s, Vector3(-15 + k * 0.7, -14 + k * 3, -13 + k * 0.7), Vector3(15 - k * 0.7, -11 + k * 3, 13 - k * 0.7), M("8b8678", 5))
			for k in 4:
				var x := 10.5 - k * 2.0
				var z := 8.6 - k * 1.7
				var y := 1.0 + k * 5.4
				box(s, Vector3(-x, y, -z), Vector3(x, y + 1.6, z), M("35302c", 2))
				box(s, Vector3(-x, y + 1.6, -z), Vector3(x, y + 4.4, z), M("f4f0e6", 10))
				for i in 5: box(s, Vector3(lerpf(-x * 0.8, x * 0.8, i / 4.0) - 0.35, y + 2.0, z), Vector3(lerpf(-x * 0.8, x * 0.8, i / 4.0) + 0.35, y + 3.4, z + 0.1), M("2a2624", 4))
				asia_roof(s, x, z, y + 4.3, 3.6 if k == 3 else 1.9, 1.7, 0.55, 1.25, 0.45 if k == 3 else 1.0, M("4c565f", 7), M("39424a", 4), 0.45)
				if k in [0, 2]:
					tri(s, Vector3(0, y + 7.6, z + 0.9), Vector3(3.6, y + 4.7, z + 0.9), Vector3(-3.6, y + 4.7, z + 0.9), M("f4f0e6", 10))
					quad(s, Vector3(0, y + 8.0, z - 1.5), Vector3(0, y + 8.0, z + 1.5), Vector3(4.2, y + 4.7, z + 1.5), Vector3(4.2, y + 4.7, z - 1.5), M("4c565f", 7))
					quad(s, Vector3(0, y + 8.0, z + 1.5), Vector3(0, y + 8.0, z - 1.5), Vector3(-4.2, y + 4.7, z - 1.5), Vector3(-4.2, y + 4.7, z + 1.5), M("4c565f", 7))
			for sd in [-1.0, 1.0]: beam(s, Vector3(sd * 3.0, 25.0, 0), Vector3(sd * 4.2, 26.8, 0), 0.4, 0.7, gold)       # 금 샤치
		"china", "lingnan", "minnan", "annam":                                                                    # 여덟모 층탑
			box(s, Vector3(-10, -14, -10), Vector3(10, 0, 10), M("9a9486", 5))
			for k in 7:
				var r := 6.6 - k * 0.62
				var y := k * 5.0
				cyl(s, Vector3(0, y, 0), r, r, 4.2, M("a63a28" if style != "china" else "e9e2d2", 10), 8)
				for i in 8:
					var a := TAU * (i + 0.5) / 8.0
					var d := Vector3(cos(a), 0, sin(a)) * r * 0.93
					var t := Vector3(-sin(a), 0, cos(a)) * 0.55
					quad(s, d - t + Vector3(0, y + 3.3, 0), d + t + Vector3(0, y + 3.3, 0), d + t + Vector3(0, y + 0.9, 0), d - t + Vector3(0, y + 0.9, 0), M("2a1a14", 4))
					var a0 := TAU * i / 8.0
					var a1 := TAU * (i + 1) / 8.0
					for q in 3:                                                                               # 처마 모서리가 치솟음
						var u0 := lerpf(a0, a1, q / 3.0)
						var u1 := lerpf(a0, a1, (q + 1) / 3.0)
						var l0 := 1.5 * pow(absf(q / 3.0 * 2.0 - 1.0), 2.5)
						var l1 := 1.5 * pow(absf((q + 1) / 3.0 * 2.0 - 1.0), 2.5)
						var e0 := Vector3(cos(u0), 0, sin(u0)) * (r + 2.4 + l0 * 0.4) + Vector3(0, y + 4.0 + l0, 0)
						var e1 := Vector3(cos(u1), 0, sin(u1)) * (r + 2.4 + l1 * 0.4) + Vector3(0, y + 4.0 + l1, 0)
						var i0 := Vector3(cos(u0), 0, sin(u0)) * (r - 0.4) + Vector3(0, y + 5.5, 0)
						var i1 := Vector3(cos(u1), 0, sin(u1)) * (r - 0.4) + Vector3(0, y + 5.5, 0)
						quad(s, i1, i0, e0, e1, M("3d5a4c" if style != "china" else "44494b", 7))
						quad(s, e1, e0, Vector3(e0.x * 0.7, y + 4.0, e0.z * 0.7), Vector3(e1.x * 0.7, y + 4.0, e1.z * 0.7), M("7a2f22", 4))
			cyl(s, Vector3(0, 35.0, 0), 2.6, 0.3, 3.0, M("44494b", 7), 8)
			for k in 5: cyl(s, Vector3(0, 38 + k * 0.9, 0), 0.9 - k * 0.14, 0.7 - k * 0.12, 0.5, gold, 8)
		"levant", "maghreb", "ottoman", "gulf", "yemen", "swahili":
			var ott := style == "ottoman"
			var wall := M({"levant": "dcc291", "maghreb": "ead9b8", "ottoman": "d8d3c6", "gulf": "cfb083", "yemen": "f2eddf", "swahili": "efe8d8"}[style], 5 if style in ["levant", "ottoman"] else 10)
			var dc := M({"levant": "8fa39a", "maghreb": "3f8f78", "ottoman": "7f8b93", "gulf": "3c93a5", "yemen": "f7f4ec", "swahili": "f4efe2"}[style], 4)
			box(s, Vector3(-12, -14, -22), Vector3(12, 10, 0), wall)
			for i in 13: box(s, Vector3(-12 + i * 1.95, 10, -0.6), Vector3(-11 + i * 1.95, 11.3, 0), wall)
			for i in 5: arch(s, -9 + i * 4.5, 0, 2.6, 6.4, 0, M("33271e", 3), M("f0e8d6", 4), true)
			dome(s, Vector3(0, 10, -11), 7.8, 8.2 if not ott else 6.4, dc, 0.10 if style == "gulf" else 0.0)
			cyl(s, Vector3(0, 17.8 if not ott else 16.2, -11), 0.25, 0.04, 3.2, gold, 6)
			if ott:
				for a in [Vector3(-7, 9, -3.5), Vector3(7, 9, -3.5), Vector3(-7, 9, -18), Vector3(7, 9, -18)]: dome(s, a, 3.6, 3.0, dc)
			for m in ([-15.0, 15.0] if style != "maghreb" else [-14.0]):
				if style == "maghreb":                                                                       # 네모 첨탑 + 타일 무늬
					box(s, Vector3(m - 3, -14, -6), Vector3(m + 3, 27, 0), wall)
					box(s, Vector3(m - 2.4, 14, -0.05), Vector3(m + 2.4, 24, 0.12), M("3f8f78", 3))
					box(s, Vector3(m - 1.6, 27, -4.6), Vector3(m + 1.6, 33, -1.4), wall)
					dome(s, Vector3(m, 33, -3), 1.7, 1.9, dc)
				else:
					cyl(s, Vector3(m, -14, -3), 2.1 if not ott else 1.6, 1.7 if not ott else 1.3, 38, wall, 12)
					cyl(s, Vector3(m, 20, -3), 1.8, 2.8, 1.0, wall.darkened(0.08), 12)
					cyl(s, Vector3(m, 21, -3), 2.8, 2.8, 0.9, wall, 12)
					if ott: cyl(s, Vector3(m, 24, -3), 1.7, 0.05, 9, M("6b7780", 4), 12)                                        # 연필 모양 첨탑
					else: dome(s, Vector3(m, 24, -3), 1.8, 2.8, dc, 0.1)
		"haveli", "kerala":                                                                                      # 고푸람: 층층이 줄어드는 탑문
			box(s, Vector3(-9, -14, -6), Vector3(9, 6, 6), M("b9a27c", 5))
			arch(s, 0, -1, 4, 6, 6.0, M("2b1f16", 4), M("d8c08a", 4))
			for k in 8:
				var x := 8.4 - k * 0.72
				var z := 5.4 - k * 0.42
				var y := 6.0 + k * 2.9
				var c: Color = [M("d98a4a", 10), M("e3b25a", 10), M("c9694a", 10), M("5f9a8a", 10)][k % 4]
				box(s, Vector3(-x, y, -z), Vector3(x, y + 2.3, z), c)
				box(s, Vector3(-x - 0.45, y + 2.3, -z - 0.45), Vector3(x + 0.45, y + 2.9, z + 0.45), M("efe0bc", 4))
				for i in 6 - k / 2:
					var u := lerpf(-x * 0.85, x * 0.85, float(i) / maxf(1, 5 - k / 2))
					box(s, Vector3(u - 0.42, y + 0.2, z), Vector3(u + 0.42, y + 1.7, z + 0.45), M("f0dca8", 4))
					dome(s, Vector3(u, y + 1.7, z + 0.1), 0.45, 0.6, M("c9694a", 4))
			for i in 5: cyl(s, Vector3(-2.4 + i * 1.2, 29.2, 0), 0.4, 0.06, 1.8, gold, 6)
		"siam", "malay":
			if style == "siam":                                                                              # 종 모양 황금 탑
				for k in 4: box(s, Vector3(-11 + k * 1.8, -14 + k * 4.5, -11 + k * 1.8), Vector3(11 - k * 1.8, -8 + k * 4.5, 11 - k * 1.8), M("eee6d2", 10))
				var pr := [[7.0, 6.6], [6.6, 5.6], [5.6, 5.0], [5.0, 3.2], [3.2, 1.7]]
				var y := 5.5
				for k in 5:
					cyl(s, Vector3(0, y, 0), pr[k][0], pr[k][1], [1.6, 4.0, 3.2, 2.4, 2.0][k], gold, 20)
					y += [1.6, 4.0, 3.2, 2.4, 2.0][k]
				for k in 12: cyl(s, Vector3(0, y + k * 1.1, 0), 1.7 - k * 0.12, 1.45 - k * 0.12, 0.85, gold, 10)
				cyl(s, Vector3(0, y + 13.0, 0), 0.25, 0.02, 4.5, gold, 6)
			else:                                                                                         # 겹겹이 초가 메루
				box(s, Vector3(-10, -14, -10), Vector3(10, 1.5, 10), M("a8604a", 9))
				box(s, Vector3(-5, 1.5, -5), Vector3(5, 7, 5), M("8a5a34", 3))
				for k in 7: hipped(s, 5.4 - k * 0.62, 5.4 - k * 0.62, 6.6 + k * 3.0, 2.6, 1.5, M("4a3a26", 6), 0.35)
				for k in 7: box(s, Vector3(-3.4 + k * 0.42, 8.4 + k * 3.0, -3.4 + k * 0.42), Vector3(3.4 - k * 0.42, 9.9 + k * 3.0, 3.4 - k * 0.42), M("a8743c", 4))
				cyl(s, Vector3(0, 27, 0), 0.4, 0.05, 2.5, gold, 6)
		"hut":                                                                                               # 진흙 큰 집: 나무 말뚝이 박힌 원뿔 탑
			box(s, Vector3(-13, -14, -8), Vector3(13, 7, 2), M("b57a48", 10))
			for i in 5:
				var u := -12.0 + i * 6.0
				var h: float = [12, 15, 19, 15, 12][i]
				cyl(s, Vector3(u, -14, 1), 3.0, 1.0, 14 + h, M("ad7040", 10), 10)
				cyl(s, Vector3(u, h, 1), 1.0, 0.1, 2.0, M("ad7040", 10), 8)
				for k in 4: box(s, Vector3(u - 0.12, 2 + k * h / 5.0, 2.0), Vector3(u + 0.12, 2.24 + k * h / 5.0, 4.4 - k * 0.3), M("4a3222", 4))
			box(s, Vector3(-4.4, 0, 2), Vector3(-1.6, 4, 2.12), M("2b1c12", 4))
		"taino":                                                                                             # 큰 둥근 회의집
			cyl(s, Vector3(0, -14, 0), 9, 9, 18.5, M("8a6238", 8), 20)
			cyl(s, Vector3(0, 4.2, 0), 11.5, 5.0, 6.5, M("b3924f", 6), 20)
			cyl(s, Vector3(0, 10.7, 0), 5.4, 0.3, 6.5, M("a5843f", 6), 20)
			box(s, Vector3(-1.4, -0.5, 8.4), Vector3(1.4, 3.6, 9.2), M("2b1c12", 4))
		_:                                                                                                   # 유럽 교회: 나라마다 벽·지붕·탑 모양
			var wall := M({"hansa": "9a4a34", "timber": "b3a98f", "stonegable": "c7bba0", "nordic": "ece6d6", "iberia": "f2ecdd", "colonial": "f0e2c4", "venice": "d9a27a", "italy": "ead2a6"}.get(style, "d8ccb0"), {"hansa": 9, "timber": 5, "stonegable": 5}.get(style, 10))
			var roof := M({"hansa": "4f7a68", "timber": "5b6068", "stonegable": "4a5260", "nordic": "3f434a"}.get(style, "ad5538"), 1)
			var trim := M("ece4d0", 4)
			box(s, Vector3(-8, -14, -30), Vector3(8, 14, 0), wall)
			quad(s, Vector3(0, 23, 0.6), Vector3(0, 23, -30.6), Vector3(-9, 13.6, -30.6), Vector3(-9, 13.6, 0.6), roof)
			quad(s, Vector3(0, 23, -30.6), Vector3(0, 23, 0.6), Vector3(9, 13.6, 0.6), Vector3(9, 13.6, -30.6), roof)
			tri(s, Vector3(0, 22.4, 0), Vector3(8, 14, 0), Vector3(-8, 14, 0), wall)
			var gothic := style in ["hansa", "timber", "stonegable", "nordic"]
			arch(s, 0, -1, 3.4, 6.5, 0, M("4a2f1e", 8), trim, gothic)
			if gothic: arch(s, 0, 8, 3.4, 8.0, 0, M("3d5a78", 3), trim, true)
			else:
				cyl(s, Vector3(0, 13.0, 0.1), 0.0, 0.0, 0.01, trim, 3)
				arch(s, 0, 10.5, 3.2, 3.4, 0, M("3d5a78", 3), trim)
			for i in 5:
				for sd in [-1.0, 1.0]:
					box(s, Vector3(sd * 8 - 0.15, 3.5, -27.5 + i * 5.6), Vector3(sd * 8 + 0.15, 11, -25.7 + i * 5.6), M("3d5a78", 3))
					if gothic: box(s, Vector3(sd * 8.6 - 0.7, -14, -29.7 + i * 5.6), Vector3(sd * 8.6 + 0.7, 10, -28.5 + i * 5.6), wall)        # 버팀벽
			var tx := 0.0 if style in ["nordic", "timber"] else -11.0
			var tz := -4.0
			box(s, Vector3(tx - 3.8, -14, tz - 3.8), Vector3(tx + 3.8, 28, tz + 3.8), wall)
			for y in [9.0, 19.0, 27.6]: box(s, Vector3(tx - 4.1, y, tz - 4.1), Vector3(tx + 4.1, y + 0.6, tz + 4.1), trim)
			for u in [-1.4, 1.4]: arch(s, tx + u, 21, 1.6, 5.2, tz + 3.8, M("26282c", 4), trim, gothic)
			if gothic:                                                                                       # 뾰족 첨탑
				cyl(s, Vector3(tx, 28.2, tz), 5.0, 0.08, 20 if style != "stonegable" else 13, roof, 8)
			elif style == "venice":                                                                          # 종탑: 피라미드 + 금 천사
				cyl(s, Vector3(tx, 28.2, tz), 4.8, 0.1, 10, M("5f8a78", 4), 4)
				cyl(s, Vector3(tx, 38, tz), 0.3, 0.3, 1.8, gold, 6)
			else:                                                                                         # 둥근 지붕 종탑
				dome(s, Vector3(tx, 28.2, tz), 3.7, 4.4, M("3f73a0" if style != "italy" else "b56a48", 1 if style == "italy" else 3))
				cyl(s, Vector3(tx, 32.4, tz), 0.6, 0.5, 1.6, trim, 8)
			if not gothic and style != "venice":
				box(s, Vector3(tx - 0.12, 33, tz - 0.12), Vector3(tx + 0.12, 36, tz + 0.12), gold)
	return s.commit()


## ---------- 항구 시설 ----------
const WALLS := {"korea": ["c9b28c", 8, "4a525c"], "japan": ["5a4030", 8, "555d66"], "china": ["eeebe3", 10, "4d5355"], "lingnan": ["7d8785", 9, "4d5355"], "minnan": ["b0492f", 9, "a4513a"], "annam": ["e0ac45", 10, "7d5240"],
	"hansa": ["8f4632", 9, "8e3f2b"], "timber": ["6d5a44", 8, "6d5a44"], "nordic": ["8f2f22", 8, "3f434a"], "stonegable": ["bdb196", 5, "4a5260"], "iberia": ["efe6d2", 10, "b45a38"], "colonial": ["e8c88c", 10, "b0573a"], "italy": ["d9a86c", 10, "b25a3a"], "venice": ["c9694a", 9, "b25a3a"],
	"ottoman": ["b7ab93", 5, "a5543a"], "kerala": ["e9d8b4", 10, "a34e34"], "siam": ["8a4a2c", 8, "a5482e"], "malay": ["8a5a34", 8, "7d6338"], "hut": ["b0713f", 10, "b3924f"], "taino": ["8a6238", 8, "b3924f"]}


static func facility(kind: String, style: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wl: Array = WALLS.get(style, ["d8c294", 10, "c2a071"])
	var wall := M(wl[0], wl[1])
	var wood := M("6b4a30", 8)
	var beamc := M("4a3222", 4)
	var iron := M("2a2c30", 4)
	var asia := style in ["korea", "japan", "china", "lingnan", "minnan", "annam"]
	match kind:
		"warehouse":   # 창고: 큰 쌍문 + 짐 올리는 도르래 + 높은 환기창
			box(s, Vector3(-9, -4, -7), Vector3(9, 0.6, 8), M("8f8674", 5))
			box(s, Vector3(-8.4, 0.6, -6.5), Vector3(8.4, 7.2, 6.5), wall)
			for i in 6: box(s, Vector3(lerpf(-8.5, 8.1, i / 5.0), 0.6, 6.4), Vector3(lerpf(-8.5, 8.1, i / 5.0) + 0.4, 7.2, 6.75), beamc if wl[1] != 5 else wall.darkened(0.12))
			for u: float in [-4.9, 4.9]:
				box(s, Vector3(u - 1.7, 0.6, 6.5), Vector3(u + 1.7, 4.6, 6.7), wood)
				for y in [1.2, 3.8]: box(s, Vector3(u - 1.6, y, 6.7), Vector3(u + 1.6, y + 0.18, 6.76), iron)
				box(s, Vector3(u - 0.05, 0.6, 6.7), Vector3(u + 0.05, 4.6, 6.77), iron)
			box(s, Vector3(-1.4, 4.2, 6.5), Vector3(1.4, 6.6, 6.68), wood)
			box(s, Vector3(-0.15, 7.0, 6.0), Vector3(0.15, 7.35, 9.0), beamc)
			box(s, Vector3(-0.04, 3.0, 8.6), Vector3(0.04, 7.0, 8.68), M("b59a68", 4))
			box(s, Vector3(-0.7, 1.8, 8.0), Vector3(0.7, 3.0, 9.2), M("a5824f", 8))
			if asia: asia_roof(s, 8.4, 6.5, 7.2, 4.0, 1.3, 0.35, 1.2, 0.0, M(wl[2], 7), M("33383a", 4), 0.45)
			elif style in ["hut", "taino", "malay"]: gable(s, 8.4, 6.5, 7.2, 5.0, 1.4, M(wl[2], 6), wall)
			elif style in ["levant", "maghreb", "gulf", "swahili", "haveli", "yemen"]:
				box(s, Vector3(-8.7, 7.2, -6.8), Vector3(8.7, 8.1, 6.8), wall.darkened(0.05))
			else: gable(s, 8.4, 6.5, 7.2, 4.4, 0.7, M(wl[2], 1), wall)
		"shipyard":    # 조선소: 경사대 위 갈빗대만 선 배 + 비계 + 목재 더미
			box(s, Vector3(-9, -9, -16), Vector3(9, 1.0, 12), M("8a7f6c", 5))
			for z in 7: box(s, Vector3(-3.5, 1.0, -13 + z * 3.6), Vector3(3.5, 1.5, -12.2 + z * 3.6), wood)
			box(s, Vector3(-0.35, 1.5, -14), Vector3(0.35, 2.2, 11), M("7a5430", 4))
			for i in 13:                                                    # 늑골
				var t := lerpf(-1.0, 1.0, i / 12.0)
				var w := 3.7 * pow(1.0 - pow(absf(t), 2.6), 0.55) + 0.2
				var z := t * 11.5 - 1.5
				var prev := Vector3(0, 2.0, z)
				for k in range(1, 6):
					var u := k / 5.0
					var p := Vector3(w * sin(u * PI * 0.5), 2.0 + (4.2 + t * t * 1.6) * pow(u, 2.2), z)
					beam(s, prev, p, 0.32, 0.28, M("b98a55", 4))
					beam(s, Vector3(-prev.x, prev.y, z), Vector3(-p.x, p.y, z), 0.32, 0.28, M("b98a55", 4))
					if i > 0 and i < 12 and k <= 3 and i % 12 != 0:          # 아래쪽은 판자를 이미 댐
						var t2 := lerpf(-1.0, 1.0, (i + 1) / 12.0)
						var w2 := 3.7 * pow(maxf(1.0 - pow(absf(t2), 2.6), 0.0), 0.55) + 0.2
						var z2 := t2 * 11.5 - 1.5
						var u0 := (k - 1) / 5.0
						var q0 := Vector3(w2 * sin(u0 * PI * 0.5), 2.0 + (4.2 + t2 * t2 * 1.6) * pow(u0, 2.2), z2)
						var q1 := Vector3(w2 * sin(u * PI * 0.5), 2.0 + (4.2 + t2 * t2 * 1.6) * pow(u, 2.2), z2)
						for sd: float in [-1.0, 1.0]:
							var f := Vector3(sd, 1, 1)
							quad(s, p * f, q1 * f, q0 * f, prev * f, M("9a6c40", 2))
							quad(s, q1 * f, p * f, prev * f, q0 * f, M("9a6c40", 2))
					prev = p
			for sd: float in [-1.0, 1.0]:                                      # 비계
				for i in 5:
					box(s, Vector3(sd * 5.4 - 0.12, 1, -11.5 + i * 5.0), Vector3(sd * 5.4 + 0.12, 8.0, -11.2 + i * 5.0), beamc)
				for y in [3.2, 6.0]: box(s, Vector3(sd * 5.4 - 0.7, y, -12), Vector3(sd * 5.4 + 0.7, y + 0.15, 9.5), M("a5824f", 8))
			for i in 9: cyl(s, Vector3(7.0 + (i % 3) * 0.7, 1.0 + (i / 3) * 0.6, -4), 0.32, 0.32, 0.1, M("8a6238", 4), 6)
			for i in 6: box(s, Vector3(6.6 + (i % 2) * 0.9, 1.0 + (i / 2) * 0.5, -10), Vector3(7.4 + (i % 2) * 0.9, 1.45 + (i / 2) * 0.5, -2), M("b98a55", 2))
		"crane":       # 사람이 바퀴를 밟아 돌리는 부두 기중기
			box(s, Vector3(-3, 0, -3), Vector3(3, 0.8, 3), M("8a8172", 5))
			box(s, Vector3(-2.2, 0.8, -2.2), Vector3(2.2, 6.0, 2.2), wood)
			for sd: float in [-1.0, 1.0]:
				for i in 12:
					var a := TAU * i / 12.0
					var b := TAU * (i + 1) / 12.0
					beam(s, Vector3(sd * 2.7, 3.6 + sin(a) * 2.6, cos(a) * 2.6), Vector3(sd * 2.7, 3.6 + sin(b) * 2.6, cos(b) * 2.6), 0.5, 0.25, beamc)
					if i % 3 == 0: beam(s, Vector3(sd * 2.7, 3.6, 0), Vector3(sd * 2.7, 3.6 + sin(a) * 2.6, cos(a) * 2.6), 0.18, 0.18, beamc)
			gable(s, 2.4, 2.4, 6.0, 2.4, 0.5, M(wl[2], 1 if not asia else 7), wood)
			beam(s, Vector3(0, 6.0, -1.5), Vector3(0, 13.5, 8.5), 0.5, 0.5, beamc)
			beam(s, Vector3(0, 6.0, 2.0), Vector3(0, 10.4, 4.6), 0.3, 0.3, beamc)
			box(s, Vector3(-0.05, 4.6, 8.3), Vector3(0.05, 13.4, 8.4), M("b59a68", 4))
			box(s, Vector3(-0.9, 3.0, 7.5), Vector3(0.9, 4.6, 9.2), M("a5824f", 8))
		"windmill":
			cyl(s, Vector3(0, -6, 0), 4.0, 3.9, 7, M("9a8f7c", 5), 14)
			cyl(s, Vector3(0, 1, 0), 3.8, 2.6, 10, M("efe8d8", 10) if style != "hansa" else M("8f4632", 9), 14)
			cyl(s, Vector3(0, 11, 0), 3.1, 0.2, 3.4, M("5b4632", 6 if style != "hansa" else 8), 14)
			box(s, Vector3(-0.8, 1.0, 3.4), Vector3(0.8, 3.6, 3.9), wood)
			for y in [5.5, 8.5]: box(s, Vector3(-0.4, y, 2.6), Vector3(0.4, y + 0.9, 3.4), M("1f262b", 4))
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				var d := Vector3(cos(a), sin(a), 0)
				var n := Vector3(-sin(a), cos(a), 0)
				var o := Vector3(0, 11.6, 4.0)
				quad(s, o + d * 1.4, o + d * 9.5, o + d * 9.5 + n * 0.25, o + d * 1.4 + n * 0.25, beamc)
				quad(s, o + d * 9.4 + n * 1.9, o + d * 2.0 + n * 1.9, o + d * 2.0 + n * 0.2, o + d * 9.4 + n * 0.2, M("efe6cc", 3))
				quad(s, o + d * 2.0 + n * 1.9, o + d * 9.4 + n * 1.9, o + d * 9.4 + n * 0.2, o + d * 2.0 + n * 0.2, M("efe6cc", 3))
			box(s, Vector3(-0.3, 11.3, 2.0), Vector3(0.3, 11.9, 4.1), beamc)
		"fort":        # 바닷가 포대: 둥근 보루 + 포문 + 대포 + 깃발
			var st := M("a99d86" if not asia else "9a917f", 5)
			cyl(s, Vector3(0, -10, 0), 11.5, 10.0, 16, st, 20)
			cyl(s, Vector3(0, 6, 0), 10.5, 10.5, 0.6, st.lightened(0.1), 20)
			for i in 20:
				var a := TAU * i / 20.0
				var o := Vector3(cos(a), 0, sin(a))
				if i % 2 == 0:
					var t := Vector3(-sin(a), 0, cos(a))
					var p := o * 9.7
					for q in [[p - t * 1.1 + o * 0.7, p + t * 1.1 + o * 0.7], [p + t * 1.1 - o * 0.7, p - t * 1.1 - o * 0.7]]:
						quad(s, q[1] + Vector3.UP * 8.4, q[0] + Vector3.UP * 8.4, q[0] + Vector3.UP * 6.6, q[1] + Vector3.UP * 6.6, st)
					quad(s, p - t * 1.1 - o * 0.7 + Vector3.UP * 8.4, p + t * 1.1 - o * 0.7 + Vector3.UP * 8.4, p + t * 1.1 + o * 0.7 + Vector3.UP * 8.4, p - t * 1.1 + o * 0.7 + Vector3.UP * 8.4, st)
				elif sin(a) > -0.2:
					beam(s, o * 7.6 + Vector3.UP * 7.1, o * 11.4 + Vector3.UP * 7.4, 0.6, 0.55, iron)
			for i in 8:
				var a := TAU * i / 16.0 + 0.2
				var o := Vector3(cos(a), 0, sin(a)) * 10.75
				var t := Vector3(-sin(a), 0, cos(a)) * 0.55
				quad(s, o + t + Vector3.UP * 3.4, o - t + Vector3.UP * 3.4, o - t + Vector3.UP * 2.2, o + t + Vector3.UP * 2.2, M("16181a", 4))
			cyl(s, Vector3(0, 6.55, 0), 10.2, 0.0, 0.05, st.darkened(0.1), 20)
			box(s, Vector3(-3.4, 6.5, -5), Vector3(3.4, 10.5, 0.5), wall)
			gable(s, 3.4, 2.7, 10.5, 2.2, 0.5, M(wl[2], 1 if not asia else 7), wall)
			cyl(s, Vector3(5.2, 6.5, -2), 0.14, 0.08, 12, beamc, 6)
	return s.commit()


## 집 앞 생활 소품: 통·상자·수레·장작·빨래·울타리·항아리
static func clutter(k: int, style: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := M("8a6238", 8)
	match k:
		0:
			for q in [Vector3(-1.2, 0, 0), Vector3(-0.2, 0, 0.5), Vector3(-0.6, 0, -0.9)]:
				cyl(s, q, 0.36, 0.46, 0.55, M("7a5230", 8), 9)
				cyl(s, q + Vector3.UP * 0.55, 0.46, 0.36, 0.55, M("7a5230", 8), 9)
				cyl(s, q + Vector3.UP * 0.42, 0.47, 0.47, 0.10, M("2a2c30", 4), 9)
				cyl(s, q + Vector3.UP * 1.08, 0.36, 0.0, 0.02, M("9a7044", 4), 9)
			box(s, Vector3(0.7, 0, -0.6), Vector3(1.8, 1.0, 0.5), wood)
			box(s, Vector3(0.9, 1.0, -0.4), Vector3(1.7, 1.7, 0.4), M("a5824f", 8))
		1:   # 수레
			box(s, Vector3(-1.4, 0.8, -0.8), Vector3(1.4, 0.95, 0.8), wood)
			for z: float in [-0.8, 0.75]: box(s, Vector3(-1.4, 0.95, z), Vector3(1.4, 1.4, z + 0.06), wood)
			for z: float in [-0.95, 0.95]:
				for i in 10: beam(s, Vector3(cos(TAU * i / 10.0) * 0.75, 0.75 + sin(TAU * i / 10.0) * 0.75, z), Vector3(cos(TAU * (i + 1) / 10.0) * 0.75, 0.75 + sin(TAU * (i + 1) / 10.0) * 0.75, z), 0.12, 0.10, M("4a3222", 4))
				for i in 4: beam(s, Vector3(-cos(PI * i / 4.0) * 0.7, 0.75 - sin(PI * i / 4.0) * 0.7, z), Vector3(cos(PI * i / 4.0) * 0.7, 0.75 + sin(PI * i / 4.0) * 0.7, z), 0.06, 0.06, M("4a3222", 4))
			for z: float in [-0.5, 0.5]: beam(s, Vector3(1.4, 0.85, z), Vector3(3.0, 0.5, z), 0.1, 0.1, wood)
			for i in 5: cyl(s, Vector3(-0.9 + i * 0.45, 0.95, 0.1 * (i % 2)), 0.32, 0.22, 0.75, M("c9b48a", 6), 7)
		2:   # 빨래줄
			for x: float in [-2.4, 2.4]: box(s, Vector3(x - 0.06, 0, -0.06), Vector3(x + 0.06, 2.4, 0.06), wood)
			beam(s, Vector3(-2.4, 2.3, 0), Vector3(2.4, 2.3, 0), 0.03, 0.03, M("b59a68", 4))
			for i in 5:
				var c := M(["f0ebdf", "b85a44", "5a7f9a", "e3c98a", "d8d2c4"][i], 10)
				var x := -2.0 + i * 0.85
				quad(s, Vector3(x, 2.3, 0), Vector3(x + 0.7, 2.3, 0), Vector3(x + 0.72, 1.2, 0.18), Vector3(x + 0.02, 1.25, 0.15), c)
				quad(s, Vector3(x + 0.7, 2.3, 0), Vector3(x, 2.3, 0), Vector3(x + 0.02, 1.25, 0.15), Vector3(x + 0.72, 1.2, 0.18), c)
		3:   # 장작더미
			for i in 18: beam(s, Vector3(-1.4 + (i % 6) * 0.5 + 0.12 * ((i / 6) % 2), 0.05 + (i / 6) * 0.36, -0.5), Vector3(-1.4 + (i % 6) * 0.5 + 0.12 * ((i / 6) % 2), 0.05 + (i / 6) * 0.36, 0.5), 0.34, 0.32, M("8a6a48", 4))
		4:   # 울타리
			for i in 9: box(s, Vector3(-3.2 + i * 0.8, 0, -0.05), Vector3(-3.06 + i * 0.8, 1.15 + 0.1 * (i % 2), 0.05), wood)
			for y in [0.4, 0.85]: box(s, Vector3(-3.3, y, -0.09), Vector3(3.4, y + 0.1, -0.03), wood)
		_:   # 항아리(동아시아는 짙은 옹기, 그 밖은 흙빛 단지)
			var c := M("4b3327" if style in ["korea", "japan", "china", "lingnan", "minnan", "annam"] else "b5714a", 4)
			for q in [Vector3(-0.9, 0, 0), Vector3(0.1, 0, 0.2), Vector3(0.9, 0, -0.1), Vector3(-0.4, 0, -0.8), Vector3(0.6, 0, -0.9)]:
				cyl(s, q, 0.24, 0.44, 0.45, c, 9)
				cyl(s, q + Vector3.UP * 0.45, 0.44, 0.28, 0.42, c, 9)
				cyl(s, q + Vector3.UP * 0.87, 0.34, 0.05, 0.12, c.lightened(0.1), 9)
	return s.commit()
