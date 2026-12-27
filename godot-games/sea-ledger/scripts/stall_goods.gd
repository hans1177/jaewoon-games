extends RefCounted
## 장터 진열(오너 2026-12-27 15:52 "3디 교역품 항구에서 매우 어색"): 덩어리 모형 대신 물건 꼴마다 장터답게 놓는다.
## 곡식·향신료는 벌어진 자루에 수북이, 천은 두루마리, 생선은 줄 맞춰, 술은 통, 기름은 항아리, 보배는 천 깐 작은 궤.
const Folk = preload("res://scripts/port_folk.gd")
## 물건 → [꼴, 빛깔, 알 크기 또는 둘째 빛깔]
const LOOK := {
	"salt": ["heap", "d9d6cc", 0.012], "sugar": ["heap", "d8c8a8", 0.014], "rice": ["heap", "d6ccb0", 0.012], "pepper": ["heap", "352b24", 0.015], "coffee": ["heap", "5a3a24", 0.016], "cocoa": ["heap", "6a3f28", 0.022], "cloves": ["heap", "4a2c1e", 0.015], "nutmeg": ["heap", "8a6644", 0.024],
	"spice": ["heap", "a4582a", 0.012], "tea": ["heap", "434a2e", 0.016], "saffron": ["heap", "b04a20", 0.012], "cotton": ["fluff", "d8d4c8", 0.05], "wool": ["fluff", "bfb394", 0.07], "gum_arabic": ["heap", "b88844", 0.026], "incense": ["heap", "c9b684", 0.022], "amber": ["chest", "c07a24", 0.03], "camphor": ["heap", "d4d4cc", 0.02],
	"guano": ["heap", "a89c84", 0.014], "nitrate": ["heap", "cfcabb", 0.014], "p_fertilizer": ["heap", "6a5a42", 0.016], "coal": ["heap", "24221f", 0.04], "p_spice_blend": ["heap", "8f4a26", 0.012], "p_tea_cure": ["heap", "3e3a26", 0.016], "indigo": ["heap", "26345a", 0.035], "cochineal": ["heap", "5e2430", 0.013], "maize": ["fruit", "c09030", 0.034], "raisins": ["heap", "442434", 0.017], "ambergris": ["heap", "8b8576", 0.04],
	"apple": ["fruit", "9a3024", 0.046], "dates": ["fruit", "6a3a20", 0.026], "potato": ["fruit", "9a7a50", 0.044],
	"cloth": ["bolt", "6a4038", "9a8a68"], "silk": ["bolt", "7a2c34", "a88a4a"], "linen": ["bolt", "a89c80", "8a8068"], "p_cloth_cotton": ["bolt", "8a93a0", "a89c84"], "p_cloth_wool": ["bolt", "4a5442", "6a4a38"], "p_dye": ["bolt", "304a6a", "8a3a2e"], "carpet": ["bolt", "6e2a24", "2c3e54"], "p_fur_goods": ["hide", "5e452e", "7a6248"],
	"fish": ["fish", "7f8a8e", 0.30], "capture_mahi": ["fish", "5a8a6a", 0.42], "capture_swordfish": ["fish", "4a5a70", 0.48], "p_fish_cure": ["fish", "9a7a50", 0.28],
	"olive_oil": ["jar", "9a6240", 1.0], "palm_oil": ["jar", "a0603a", 1.0], "milk": ["jar", "a89a80", 0.9], "p_olive": ["jar", "8a6a44", 0.8], "p_perfume": ["jar", "7a8a8a", 0.55], "p_resin": ["jar", "4a3a2c", 0.8], "lacquer": ["pot", "4a1a16", "b08a3a"],
	"beer": ["cask", "8a6546", 1.0], "wine": ["cask", "7a5640", 1.0], "rum": ["cask", "6a4a34", 1.0], "sake": ["cask", "a88a60", 1.0], "whale_oil": ["cask", "5a4a3a", 1.0], "p_whale_oil": ["cask", "6a5a44", 0.9], "p_aged_beer": ["cask", "6e4e36", 1.1], "p_vintage_wine": ["cask", "5e3c30", 1.1], "p_sugar_rum": ["cask", "6a4a34", 1.0], "p_beer": ["cask", "8a6546", 0.9], "p_wine": ["cask", "7a5640", 0.9], "p_sake": ["cask", "a88a60", 0.9], "p_gunpowder": ["cask", "4a4038", 0.8],
	"iron": ["ingot", "4a4a4c", 0.6], "copper": ["ingot", "9a5a38", 0.8], "tin": ["ingot", "8c9094", 0.8], "silver": ["ingot", "b4b6b8", 0.9], "p_smelt_iron": ["ingot", "505256", 0.6], "p_smelt_copper": ["ingot", "8a6a3a", 0.8],
	"gold": ["chest", "c89a30", 0.011], "gems": ["chest", "8a2440", 0.022], "pearls": ["chest", "dcd8cc", 0.016], "jade": ["chest", "5a8a62", 0.034], "p_jewelry": ["chest", "b88a34", 0.022], "p_silver_coin": ["chest", "a8aaac", 0.018], "p_amber_craft": ["chest", "b06a24", 0.028], "coral": ["chest", "b04a3c", 0.03], "pearl_shell": ["chest", "c4ccc8", 0.04],
	"timber": ["billet", "9a7450", 1.0], "ebony": ["billet", "2c2420", 1.0], "mahogany": ["billet", "6a3626", 1.0], "brazilwood": ["billet", "8a4430", 0.8], "logwood": ["billet", "6a3438", 0.8], "sandalwood": ["billet", "a08058", 0.7], "sandalwood_hi": ["billet", "a08058", 0.7], "kauri": ["billet", "a87c50", 1.0], "p_timber_plank": ["billet", "a08058", 1.0], "p_fine_wood": ["box", "6a4028", 1.0],
	"porcelain": ["pot", "d4d8da", "3a5a8a"], "glass": ["bottle", "6a8a7a", 1.0], "p_glass": ["bottle", "5a8088", 1.0], "p_fine_glass": ["bottle", "7a5a8a", 1.0], "leather": ["hide", "7a5236", "5e3e2a"], "p_leather": ["hide", "6a422c", "8a6040"], "fur": ["hide", "6a5238", "4a3a2a"], "sealskin": ["hide", "4e4e4c", "6a6458"],
	"cheese": ["wheel", "c8a04e", 1.0], "p_aged_cheese": ["wheel", "a87c3a", 1.0], "ginseng": ["bundle", "b89a64", 0.018], "p_ginseng_medicine": ["bundle", "a08050", 0.018], "cinnamon": ["bundle", "8a5030", 0.013], "vanilla": ["bundle", "30221a", 0.007], "ivory": ["tusk", "d4c8a8", 1.0], "p_ivory_carving": ["tusk", "d4c8a8", 0.7], "feathers": ["plume", "4a443e", 1.0], "marble": ["block", "c8c4ba", 1.0], "p_marble_carving": ["block", "c8c4ba", 1.0]}

static func look(gid: String) -> Array:
	if LOOK.has(gid): return LOOK[gid]
	if gid.begins_with("b_"):   # 명품은 같은 꼴의 완성품처럼
		for k in LOOK:
			if str(k).begins_with("p_") and gid.ends_with(str(k).substr(1)): return LOOK[k]
	return ["box", "7a5a3c", 1.0]

## s = {W 나무, C 천, P 흙그릇, M 쇠, G 유리}, seeds = 알갱이 [[자리, 크기, 빛깔]…]
static func lay(s: Dictionary, seeds: Array, gid: String, sx: float, top: float, r: RandomNumberGenerator, low: bool) -> void:
	var q := look(gid)
	var c := Color(str(q[1]))
	var k := str(q[0])
	var on: Array = [Vector3(sx * 0.42, top, 0.50), Vector3(sx * 0.80, top, 0.46), Vector3(sx * 1.18, top, 0.52)]   # 상 위 세 자리
	var gr := Vector3(sx * 1.02, 0, 1.24)      # 바닥
	var up := Vector3(sx * 0.78, 0.955, -0.73) # 선반
	match k:
		"heap", "fluff":
			for p in on.slice(0, 2): _open(s, seeds, p, 0.90, c, float(q[2]), k == "fluff", r, low)
			_basket(s, seeds, on[2], 0.80, c, float(q[2]), r, low)
			_open(s, seeds, gr, 1.25, c, float(q[2]), k == "fluff", r, low)
			_open(s, seeds, gr + Vector3(-sx * 0.50, 0, 0.10), 1.05, c.lightened(0.06), float(q[2]), k == "fluff", r, low)
			Folk._bag(s.C, up, r, 0.62)
			Folk._bag(s.C, up + Vector3(sx * 0.42, 0, 0), r, 0.55)
		"fruit":
			for p in on: _basket(s, seeds, p, 0.88, c, float(q[2]), r, low)
			_basket(s, seeds, gr, 1.30, c, float(q[2]), r, low)
			_basket(s, seeds, gr + Vector3(-sx * 0.52, 0, 0.08), 1.10, c, float(q[2]), r, low)
		"bolt":
			var c2 := Color(str(q[2]))
			for i in 7:   # 눕혀 쌓은 두루마리
				var row := 0 if i < 4 else 1
				var x := sx * 0.80 - 0.42 + (i if row == 0 else i - 4) * 0.21 + row * 0.10
				_roll(s.C, Vector3(x, top + 0.075 + row * 0.135, 0.50), 0.072, 0.52, [c, c2, c.darkened(0.25), c2.lightened(0.12)][i % 4], r)
			for i in 4: _fold(s.C, up + Vector3(-0.18, i * 0.055, 0), Vector3(0.36, 0.05, 0.24), [c, c2][i % 2])
			for i in 4: _roll(s.C, gr + Vector3((i % 2) * 0.17 - 0.1, 0.40, (i / 2) * 0.16 - 0.1), 0.07, 0.80, [c2, c, c.darkened(0.2), c2][i], r, true)
			_basket(s, [], gr, 1.25, c, 0.0, r, low)
			_drape(s.C, sx, top, c)
		"fish":
			for i in 7: _fishy(s.P, Vector3(sx * 0.80 - 0.42 + i * 0.14, top + 0.03, 0.52 + r.randf_range(-0.03, 0.03)), float(q[2]), c.darkened(r.randf() * 0.2), r.randf_range(-0.12, 0.12))
			for i in 3: _fishy(s.P, gr + Vector3(-0.12 + i * 0.12, 0.34, 0), float(q[2]) * 0.9, c.darkened(r.randf() * 0.2), 0.5)
			Folk._lathe(s.W, gr, [[0.0, 0.0], [0.0, 0.24], [0.30, 0.29], [0.33, 0.29], [0.33, 0.26], [0.26, 0.24], [0.26, 0.0]], Color("7c5d42"), 18)
			for i in 4: _fishy(s.P, up + Vector3(-0.3 + i * 0.2, 0.03, 0.02), float(q[2]) * 0.8, c.darkened(0.2), 0.1)
		"jar", "pot", "bottle":
			var t: SurfaceTool = s.G if k == "bottle" else s.P
			for i in 5: _jar(t, k, Vector3(sx * 0.80 - 0.42 + i * 0.21, top, 0.50 + (i % 2) * 0.10 - 0.05), (0.62 if k == "jar" else 0.55) * r.randf_range(0.85, 1.1), c.darkened(r.randf() * 0.15), q[2])
			for i in 3: _jar(t, k, up + Vector3(-0.28 + i * 0.27, 0, 0), 0.5, c, q[2])
			if k == "jar":
				_jar(t, k, gr, 1.35, c, q[2])
				_jar(t, k, gr + Vector3(-sx * 0.46, 0, 0.05), 1.1, c.darkened(0.1), q[2])
			else: _straw(s, seeds, gr, c, k, q[2], t, r)
		"cask":
			for i in 2: Folk._cask(s.W, on[i], 0.34 * float(q[2]), 0.135 * float(q[2]), c)
			for i in 3: Folk._lathe(s.W, on[2] + Vector3((i - 1) * 0.13, 0, (i % 2) * 0.12), [[0.0, 0.0], [0.0, 0.05], [0.12, 0.055], [0.12, 0.045], [0.02, 0.04], [0.02, 0.0]], Color("8d6b4c"), 12)   # 맛보기 잔
			Folk._cask(s.W, gr, 0.78 * float(q[2]), 0.29, c)
			Folk._cask(s.W, gr + Vector3(-sx * 0.62, 0, 0.02), 0.60 * float(q[2]), 0.23, c.lightened(0.05))
			Folk._cask(s.W, up, 0.28, 0.11, c)
			Folk._cask(s.W, up + Vector3(sx * 0.32, 0, 0), 0.28, 0.11, c)
		"ingot":
			for i in 9:
				var row := 0 if i < 5 else (1 if i < 8 else 2)
				var x: float = sx * 0.80 - 0.36 + [i, i - 5 + 0.5, i - 8 + 1.0][row] * 0.17
				_bar(s.M, Vector3(x, top + row * 0.062, 0.50), Vector3(0.14, 0.06, 0.34), c.darkened(r.randf() * 0.2))
			for i in 6: _bar(s.M, gr + Vector3((i % 3) * 0.17 - 0.2, (i / 3) * 0.07, 0), Vector3(0.15, 0.065, 0.4), c.darkened(r.randf() * 0.25))
		"chest":
			for p in [on[0], on[2]]:
				_box(s.W, p, Vector3(0.36, 0.13, 0.26), Color("5e3f2a"))
				_fold(s.C, p + Vector3(-0.17, 0.115, -0.12), Vector3(0.34, 0.03, 0.24), Color("4a1f28"))
				_pile(seeds, p + Vector3(0, 0.14, 0), 0.13, 0.05, c, float(q[2]), r, low)
			_fold(s.C, on[1] + Vector3(-0.15, 0, -0.12), Vector3(0.30, 0.012, 0.26), Color("2e2434"))
			_pile(seeds, on[1] + Vector3(0, 0.014, 0), 0.10, 0.02, c.lightened(0.1), float(q[2]), r, low)
			_box(s.W, gr, Vector3(0.62, 0.34, 0.42), Color("5a3c28"))
		"billet":
			for i in 8:
				var row := 0 if i < 4 else (1 if i < 7 else 2)
				var x: float = [i, i - 4 + 0.5, i - 7 + 1.0][row] * 0.105 - 0.16
				Folk._tube(s.W, [Vector3(sx * 0.80 - 0.42, top + 0.05 + row * 0.09, 0.42 + x), Vector3(sx * 0.80 + 0.42, top + 0.05 + row * 0.09, 0.42 + x)], 0.05, c.darkened(r.randf() * 0.2), 7)
			for i in 6: Folk._tube(s.W, [gr + Vector3(-0.40, 0.08 + (i / 3) * 0.13, (i % 3) * 0.15 - 0.15), gr + Vector3(0.40, 0.08 + (i / 3) * 0.13, (i % 3) * 0.15 - 0.15)], 0.07, c.darkened(r.randf() * 0.25), 8)
		"hide":
			var c3 := Color(str(q[2]))
			for i in 6: _fold(s.C, Vector3(sx * 0.80 - 0.32 + r.randf() * 0.04, top + i * 0.03, 0.28 + r.randf() * 0.03), Vector3(0.62, 0.026, 0.46), [c, c3][i % 2].darkened(r.randf() * 0.15))
			for i in 3: _roll(s.C, gr + Vector3((i - 1) * 0.17, 0.09, 0), 0.085, 0.55, [c, c3, c][i], r)
			_drape(s.C, sx, top, c)
		"wheel":
			for i in 3: Folk._lathe(s.P, on[i] + Vector3(0, 0, 0), [[0.0, 0.0], [0.0, 0.14], [0.02, 0.155], [0.09, 0.155], [0.11, 0.14], [0.11, 0.0]], c.darkened(i * 0.05), 22)
			for i in 3: Folk._lathe(s.P, on[i % 2] + Vector3(0.02, 0.112 * (1 + i / 2), 0.01), [[0.0, 0.0], [0.0, 0.14], [0.02, 0.15], [0.09, 0.15], [0.105, 0.135], [0.105, 0.0]], c.darkened(0.08), 22)
			for i in 3: Folk._lathe(s.P, gr + Vector3(0, i * 0.16, 0), [[0.0, 0.0], [0.0, 0.22], [0.03, 0.24], [0.13, 0.24], [0.155, 0.22], [0.155, 0.0]], c.darkened(0.12 * (i % 2)), 24)
		"bundle":
			for p in on:
				for i in 14:
					var o := Vector3(r.randf_range(-0.05, 0.05), 0.03 + r.randf() * 0.05, r.randf_range(-0.05, 0.05))
					Folk._tube(s.C, [p + o + Vector3(-0.15, 0, 0), p + o * 0.6 + Vector3(0, 0.01, 0), p + o * 1.2 + Vector3(0.15, 0, r.randf_range(-0.02, 0.02))], float(q[2]) * r.randf_range(0.7, 1.1), c.darkened(r.randf() * 0.25), 5)
				Folk._coil(s.C, p + Vector3(0, 0.05, 0), 0.07, 1.0, 0.0, 0.008, Color("7a2a22"))
			_open(s, seeds, gr, 1.1, c, 0.025, false, r, low)
		"tusk":
			for i in 3:
				var a: Array = []
				for j in 9: a.append(Vector3(sx * 0.80 - 0.40 + j * 0.10, top + 0.04 + 0.16 * pow(j / 8.0, 2.0), 0.34 + i * 0.15))
				for j in 8: Folk._tube(s.P, [a[j], a[j + 1]], 0.042 * (1.0 - j * 0.105), c.darkened(0.05 * i), 9)
			_box(s.W, gr, Vector3(0.7, 0.3, 0.4), Color("7c5d42"))
		"plume":
			for p in [on[0], on[2], gr]:
				_jar(s.P, "jar", p, 0.75 if p != gr else 1.2, Color("7a5a44"), 1.0)
				for i in 9:
					var d := Vector3(r.randf_range(-0.16, 0.16), 0.0, r.randf_range(-0.12, 0.12))
					var b: Vector3 = p + Vector3(0, 0.36 if p != gr else 0.58, 0)
					_leaf(s.C, b, b + Vector3(d.x * 0.6, 0.24, d.z * 0.6), b + Vector3(d.x * 1.6, 0.36, d.z * 1.6), [c, Color("a8a294")][i % 2])
		"block":
			for i in 3: _bar(s.P, Vector3(sx * 0.80 - 0.28 + i * 0.28, top, 0.50), Vector3(0.24, 0.16 + 0.05 * (i % 2), 0.28), c.darkened(i * 0.05))
			_bar(s.P, gr, Vector3(0.62, 0.36, 0.44), c.darkened(0.08))
		_:
			for i in 2: _box(s.W, on[i * 2], Vector3(0.40, 0.22, 0.28), c)
			_box(s.W, gr, Vector3(0.66, 0.42, 0.44), c.lightened(0.06))

## 벌어진 자루에 수북한 알갱이
static func _open(s: Dictionary, seeds: Array, at: Vector3, z: float, c: Color, g: float, fluff: bool, r: RandomNumberGenerator, low: bool) -> void:
	var sack := Color(["a3957a", "94866a", "ae9f82"][r.randi() % 3])
	Folk._lathe(s.C, at, [[0.0, 0.0], [0.0, 0.15 * z], [0.05 * z, 0.205 * z], [0.18 * z, 0.215 * z], [0.27 * z, 0.195 * z], [0.31 * z, 0.215 * z], [0.325 * z, 0.235 * z], [0.31 * z, 0.255 * z], [0.28 * z, 0.25 * z], [0.265 * z, 0.225 * z]], sack, 22, 0.05, r.randf() * 9.0)
	Folk._lathe(s.P, at + Vector3(0, 0.27 * z, 0), [[0.0, 0.20 * z], [0.045 * z, 0.15 * z], [0.085 * z, 0.08 * z], [0.10 * z, 0.0]], c.darkened(0.08), 16, 0.05, r.randf() * 9.0)
	_pile(seeds, at + Vector3(0, 0.275 * z, 0), 0.20 * z, 0.10 * z, c, g if not fluff else g * z, r, low)

static func _basket(s: Dictionary, seeds: Array, at: Vector3, z: float, c: Color, g: float, r: RandomNumberGenerator, low: bool) -> void:
	for i in 7: Folk._coil(s.C, at + Vector3(0, (0.02 + i * 0.045) * z, 0), (0.17 + i * 0.012) * z, 1.0, 0.0, 0.024 * z, Color("8d7349").darkened(0.12 * (i % 2)))
	Folk._lathe(s.C, at, [[0.0, 0.0], [0.0, 0.17 * z], [0.28 * z, 0.235 * z]], Color("6e5636"), 16)
	if g <= 0.0: return
	Folk._lathe(s.P, at + Vector3(0, 0.24 * z, 0), [[0.0, 0.22 * z], [0.05 * z, 0.13 * z], [0.07 * z, 0.0]], c.darkened(0.12), 14)
	_pile(seeds, at + Vector3(0, 0.25 * z, 0), 0.20 * z, 0.08 * z, c, g, r, low)

static func _pile(seeds: Array, at: Vector3, rad: float, h: float, c: Color, g: float, r: RandomNumberGenerator, low: bool) -> void:
	var n := mini(int(1.6 * rad * rad / (g * g)), 90 if low else 260)
	for i in n:
		var a := r.randf() * TAU
		var q := sqrt((i + 0.5) / n)
		seeds.append([at + Vector3(cos(a) * q * rad, h * (1.0 - q * q) + g * 0.3, sin(a) * q * rad), g * r.randf_range(0.8, 1.2), c.lightened(r.randf() * 0.12).darkened(r.randf() * 0.08) * 1.12])

static func _roll(s: SurfaceTool, at: Vector3, rad: float, l: float, c: Color, r: RandomNumberGenerator, stand := false) -> void:
	var d := Vector3(0, l * 0.5, 0) if stand else Vector3(0, 0, l * 0.5)
	Folk._tube(s, [at - d, at - d * 0.98, at + d * 0.98, at + d], rad, c.darkened(r.randf() * 0.12), 14)
	for i in 3:   # 말린 끝의 소용돌이
		var e := at + d * 1.002
		var p: Array = []
		for j in 13:
			var a := TAU * j / 12.0
			p.append(e + (Vector3(cos(a), 0, sin(a)) if stand else Vector3(cos(a), sin(a), 0)) * rad * (0.94 - i * 0.3))
		Folk._tube(s, p, rad * 0.13, c.lightened(0.05 * i).darkened(0.1), 4)

static func _fold(s: SurfaceTool, at: Vector3, d: Vector3, c: Color) -> void:
	Folk._slab(s, at, at + d, c)

static func _drape(s: SurfaceTool, sx: float, top: float, c: Color) -> void:   # 상 앞으로 늘어뜨린 한 폭
	for i in 6:
		var x := sx * 0.80 - 0.24 + i * 0.08
		var w := 0.012 * sin(i * 2.1)
		for j in 4:
			var y := top + 0.012 - j * 0.13
			var a := Vector3(x, y, 0.93 + w)
			var b := Vector3(x + 0.08, y, 0.93 + 0.012 * sin((i + 1) * 2.1))
			for v in [a, b, b - Vector3(0, 0.13, 0), a, b - Vector3(0, 0.13, 0), a - Vector3(0, 0.13, 0)]:
				s.set_smooth_group(0)
				s.set_color(c.darkened(0.06 * (i % 2)))
				s.set_uv(Vector2(v.x, v.y))
				s.add_vertex(v)

static func _fishy(s: SurfaceTool, at: Vector3, l: float, c: Color, yaw: float) -> void:
	var f := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	var sd := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var prof := [0.02, 0.10, 0.135, 0.13, 0.10, 0.06, 0.025]
	var ring := func(i: int, j: int) -> Vector3:
		var a := TAU * j / 8.0
		return at + f * l * (0.42 - i * 0.13) + sd * cos(a) * prof[i] * l * 0.85 + Vector3(0, sin(a) * prof[i] * l * 0.42, 0)
	for i in 6:
		for j in 8:
			var k := c.lightened(0.28) if j >= 4 else c   # 배는 밝게
			for v in [ring.call(i, j), ring.call(i, j + 1), ring.call(i + 1, j + 1), ring.call(i, j), ring.call(i + 1, j + 1), ring.call(i + 1, j)]: _v(s, v, k)
	var t := at - f * l * 0.36
	for g in [-1.0, 1.0]:
		for v in [t, t - f * l * 0.16 + sd * g * l * 0.10, t - f * l * 0.10]: _v(s, v + Vector3(0, 0.004, 0), c.darkened(0.2))
	for g in [-1.0, 1.0]: Folk._lathe(s, at + f * l * 0.36 + sd * g * l * 0.05 + Vector3(0, l * 0.025, 0), [[0.0, l * 0.014], [l * 0.012, 0.0]], Color("14110f"), 6)

static func _v(s: SurfaceTool, v: Vector3, c: Color) -> void:
	s.set_smooth_group(0)
	s.set_color(c)
	s.set_uv(Vector2(v.x, v.z) * 2.0)
	s.add_vertex(v)

static func _jar(s: SurfaceTool, k: String, at: Vector3, z: float, c: Color, x: Variant) -> void:
	match k:
		"bottle":
			Folk._lathe(s, at, [[0.0, 0.0], [0.0, 0.075 * z], [0.02 * z, 0.09 * z], [0.20 * z, 0.09 * z], [0.27 * z, 0.05 * z], [0.32 * z, 0.026 * z], [0.44 * z, 0.024 * z], [0.45 * z, 0.034 * z], [0.47 * z, 0.032 * z], [0.47 * z, 0.0]], c, 16)
		"pot":
			var b := Color(str(x))
			var p := [[0.0, 0.0], [0.0, 0.07], [0.03, 0.08], [0.06, 0.085], [0.14, 0.13], [0.22, 0.145], [0.26, 0.14], [0.32, 0.10], [0.35, 0.06], [0.40, 0.055], [0.42, 0.07], [0.42, 0.05], [0.36, 0.045]]
			for i in p.size() - 1: Folk._lathe(s, at, [[p[i][0] * z, p[i][1] * z], [p[i + 1][0] * z, p[i + 1][1] * z]], b if i in [2, 5, 8] else c, 20)
		_:
			Folk._lathe(s, at, [[0.0, 0.0], [0.0, 0.085 * z], [0.03 * z, 0.10 * z], [0.18 * z, 0.165 * z], [0.30 * z, 0.17 * z], [0.40 * z, 0.125 * z], [0.45 * z, 0.075 * z], [0.49 * z, 0.07 * z], [0.51 * z, 0.09 * z], [0.53 * z, 0.085 * z]], c, 20)
			Folk._lathe(s, at + Vector3(0, 0.525 * z, 0), [[0.0, 0.08 * z], [0.03 * z, 0.075 * z], [0.045 * z, 0.03 * z], [0.05 * z, 0.0]], Color("9c8c6a"), 12)
			for g in [-1.0, 1.0]: Folk._tube(s, [at + Vector3(g * 0.075, 0.47, 0) * z, at + Vector3(g * 0.17, 0.46, 0) * z, at + Vector3(g * 0.185, 0.38, 0) * z, at + Vector3(g * 0.145, 0.34, 0) * z], 0.014 * z, c.darkened(0.1), 6)

## 짚 깐 나무 상자에 그릇
static func _straw(s: Dictionary, seeds: Array, at: Vector3, c: Color, k: String, x: Variant, t: SurfaceTool, r: RandomNumberGenerator) -> void:
	_box(s.W, at, Vector3(0.66, 0.26, 0.46), Color("8d6b4c"))
	for i in 40:
		var a := at + Vector3(r.randf_range(-0.28, 0.28), 0.26 + r.randf() * 0.05, r.randf_range(-0.18, 0.18))
		var d := Vector3(r.randf_range(-0.1, 0.1), r.randf_range(-0.02, 0.04), r.randf_range(-0.1, 0.1))
		Folk._tube(s.C, [a, a + d], 0.004, Color("a8905a").darkened(r.randf() * 0.3), 3)
	for i in 3: _jar(t, k, at + Vector3(-0.2 + i * 0.2, 0.24, (i % 2) * 0.1 - 0.04), 0.7, c, x)

static func _bar(s: SurfaceTool, at: Vector3, d: Vector3, c: Color) -> void:   # 위가 좁은 덩이
	var h := d * 0.5
	var b := [Vector3(-h.x, 0, -h.z), Vector3(h.x, 0, -h.z), Vector3(h.x, 0, h.z), Vector3(-h.x, 0, h.z)]
	var u: Array = b.map(func(v): return Vector3(v.x * 0.80, d.y, v.z * 0.90))
	for i in 4:
		var j := (i + 1) % 4
		for v in [b[i], b[j], u[j], b[i], u[j], u[i]]: _f(s, at + v, c)
	for v in [u[0], u[1], u[2], u[0], u[2], u[3]]: _f(s, at + v, c.lightened(0.08))

static func _f(s: SurfaceTool, v: Vector3, c: Color) -> void:
	s.set_smooth_group(-1)
	s.set_color(c)
	s.set_uv(Vector2(v.x + v.y, v.z + v.y))
	s.add_vertex(v)

static func _box(s: SurfaceTool, at: Vector3, d: Vector3, c: Color) -> void:
	var h := d * 0.5
	Folk._slab(s, at + Vector3(-h.x, 0, -h.z), at + Vector3(h.x, d.y, h.z), c)
	for g in [-1.0, 1.0]: Folk._slab(s, at + Vector3(g * h.x * 0.8 - 0.02, 0, -h.z - 0.008), at + Vector3(g * h.x * 0.8 + 0.02, d.y + 0.008, h.z + 0.008), c.darkened(0.3))

static func _leaf(s: SurfaceTool, a: Vector3, b: Vector3, e: Vector3, c: Color) -> void:
	var w := (e - a).cross(Vector3(0, 0, 1)).normalized() * 0.035
	for v in [a, b - w, b + w, b - w, e, b + w]: _v(s, v, c)

static func materials() -> Dictionary:
	var m := {"M": StandardMaterial3D.new(), "G": StandardMaterial3D.new()}
	for k in m:
		m[k].vertex_color_use_as_albedo = true
		m[k].vertex_color_is_srgb = true
		m[k].cull_mode = BaseMaterial3D.CULL_DISABLED
	m.M.metallic = 0.7
	m.M.roughness = 0.42
	m.G.roughness = 0.12
	m.G.metallic_specular = 0.8
	m.G.albedo_color = Color(1, 1, 1, 0.72)
	m.G.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

## 알갱이를 한꺼번에
static func grains(seeds: Array) -> MultiMeshInstance3D:
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 1.7
	sp.radial_segments = 6
	sp.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sp
	mm.instance_count = seeds.size()
	for i in seeds.size():
		var q: Array = seeds[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(i * 1.7, i * 2.3, i * 0.9)).scaled(Vector3.ONE * float(q[1])), q[0]))
		mm.set_instance_color(i, (q[2] as Color).srgb_to_linear())
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
