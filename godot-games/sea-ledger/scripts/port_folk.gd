extends Node3D
## 부두 주민: 그 고장 사람들이 비질·망치질·톱질·밧줄·낚시·짐 나르기·수다를 한다. 보이기만 하고 돈·저장·의뢰는 건드리지 않는다.
## 멀면 만들지도 움직이지도 않는다. 한 화면 틀에 한 명씩 만들어 끊기지 않게 한다.
const Human = preload("res://scripts/human.gd")
const GaitSync = preload("res://scripts/locomotion_sync.gd")
## 고장마다 다른 차림. [옷, 쓸 것들, 신발]. dye = 그 고장에서 흔한 물감빛, jobs = 하는 일에 따른 옷
const WEAR := {
	"portugal": {"m": [["sailor", ["barret", "", "knit"], "bare"], ["pirate", ["barret", "bandana"], "sandal"], ["dockhand", ["knit", "barret"], "shoes_low"]], "f": [["fishwife", ["veil", "coif"], "bare"], ["wife", ["veil"], "shoes_low"]], "rich_m": [["voyager", ["beret"], "boots_tall"], ["merchant", ["beret"], "shoes_low"]], "guard": ["soldier", ["wide"], "boots_tall"], "jobs": {"hammer": ["cooper", ["barret", ""], "shoes_low"], "saw": ["cooper", ["knit", ""], "shoes_low"]}, "beard": ["full", "mous", "goat", "", "mous"], "dye": ["#7a3b22", "#2f4a63", "#8a6a34", "#5b2420", "#6d6a5a"]},
	"venice": {"m": [["sailor", ["barret", "cap"], "sandal"], ["pirate", ["", "cap"], "bare"], ["dockhand", ["cap", ""], "shoes_low"]], "f": [["wife", ["veil", ""], "shoes_low"], ["fishwife", ["veil", ""], "sandal"]], "rich_m": [["merchant", ["beret"], "shoes_low"]], "guard": ["soldier", ["beret"], "shoes_low"], "jobs": {"hammer": ["cooper", ["cap"], "shoes_low"], "saw": ["cooper", ["", "cap"], "sandal"]}, "beard": ["goat", "", "full", "mous"], "dye": ["#8c2f24", "#2c5f63", "#a5793a", "#3b4b2c", "#6b3550"]},
	"england": {"m": [["dockhand", ["knit", "knit", ""], "shoes_low"], ["farmer", ["wide", "knit"], "boots_tall"], ["sailor", ["knit"], "shoes_low"]], "f": [["wife", ["coif"], "shoes_low"], ["fishwife", ["coif", "wide"], "clogs"]], "rich_m": [["voyager", ["wide", "beret"], "boots_tall"]], "guard": ["soldier", ["wide"], "boots_tall"], "jobs": {"hammer": ["cooper", ["coif", "knit"], "shoes_low"], "saw": ["cooper", ["knit"], "boots_tall"]}, "beard": ["full", "full", "", "goat"], "dye": ["#5a4a30", "#3d4a35", "#6b4a2c", "#4a4f57", "#6a2f25"]},
	"netherlands": {"m": [["dockhand", ["cap", "knit"], "clogs"], ["farmer", ["wide", "cap"], "clogs"], ["sailor", ["cap", "knit"], "clogs"]], "f": [["wife", ["coif"], "clogs"], ["fishwife", ["coif"], "clogs"]], "rich_m": [["merchant", ["wide"], "shoes_low"]], "guard": ["soldier", ["wide"], "boots_tall"], "jobs": {"hammer": ["cooper", ["cap"], "clogs"], "saw": ["cooper", ["cap"], "clogs"]}, "beard": ["mous", "goat", "", "full"], "dye": ["#25344d", "#3b3a3a", "#6b5a3a", "#7c3a22", "#54624a"]},
	"denmark": {"m": [["farmer", ["knit", "knit", ""], "boots_tall"], ["hunter", ["knit"], "boots_tall"], ["dockhand", ["knit"], "boots_tall"]], "f": [["wife", ["veil", "coif"], "clogs"], ["fishwife", ["veil"], "boots_tall"]], "guard": ["soldier", ["knit"], "boots_tall"], "jobs": {"hammer": ["cooper", ["knit"], "boots_tall"], "saw": ["cooper", ["knit"], "boots_tall"]}, "beard": ["long", "full", "full", "long", "mous"], "dye": ["#4b5560", "#6d5b3e", "#3a4636", "#6a2b22", "#5c4c3c"]},
	"ottoman": {"m": [["kurta", ["cap", "turban"], "sandal"], ["sailor", ["cap", "turban"], "sandal"], ["caftan", ["turban"], "shoes_low"]], "f": [["caftan", ["veil"], "shoes_low"], ["wife", ["veil"], "shoes_low"]], "rich_m": [["caftan", ["turban"], "shoes_low"]], "guard": ["caftan", ["turban"], "boots_tall"], "jobs": {"hammer": ["cooper", ["cap"], "sandal"], "saw": ["kurta", ["cap"], "sandal"]}, "beard": ["mous", "full", "long", "mous"], "dye": ["#8a2f24", "#2f6b64", "#a3742c", "#3a4f78", "#6e6250"]},
	"swahili": {"m": [["kurta", ["cap", "cap", "turban"], "sandal"], ["lungi", ["cap", ""], "bare"], ["caftan", ["cap"], "sandal"]], "f": [["sari", ["veil", "bandana"], "sandal"], ["sari", ["veil"], "bare"]], "guard": ["kurta", ["turban"], "sandal"], "beard": ["", "goat", "full", ""], "dye": ["#d8cfb8", "#8f3a1e", "#c08a2c", "#2c4c6b", "#e4ddca"]},
	"west_africa": {"m": [["kurta", ["cap", ""], "bare"], ["lungi", ["", "cap"], "bare"], ["kurta", ["cone"], "sandal"]], "f": [["sari", ["bandana"], "bare"], ["sari", ["bandana", "veil"], "sandal"]], "guard": ["kurta", ["cap"], "sandal"], "beard": ["", "goat", ""], "dye": ["#1f3a6b", "#b8862c", "#9a3c1c", "#ded2b4", "#2d5a45"]},
	"malabar": {"m": [["lungi", ["turban", "bandana", ""], "bare"], ["lungi", ["turban", ""], "bare"], ["kurta", ["turban", "cap"], "sandal"]], "f": [["sari", ["veil", ""], "bare"], ["sari", [""], "bare"]], "rich_m": [["caftan", ["turban"], "sandal"]], "guard": ["kurta", ["turban"], "sandal"], "beard": ["mous", "mous", "", "full"], "dye": ["#b85a1c", "#d9cfae", "#8e2a35", "#c99a34", "#2f6a58"]},
	"se_asia": {"m": [["lungi", ["cone", "bandana", ""], "bare"], ["lungi", ["bandana", "cap"], "bare"], ["kurta", ["bandana", "cone"], "sandal"]], "f": [["sari", ["cone", ""], "bare"], ["sari", ["", "veil"], "sandal"]], "guard": ["kurta", ["bandana"], "sandal"], "beard": ["", "", "wisp", "mous"], "dye": ["#6b2c1c", "#31506a", "#9a7a34", "#503a28", "#3a5c3c"]},
	"new_spain": {"m": [["pirate", ["wide", "bandana"], "sandal"], ["kurta", ["wide"], "sandal"], ["dockhand", ["wide", "knit"], "shoes_low"]], "f": [["fishwife", ["veil", "wide"], "sandal"], ["wife", ["veil", ""], "bare"]], "rich_m": [["merchant", ["wide"], "shoes_low"]], "guard": ["soldier", ["wide"], "boots_tall"], "beard": ["mous", "goat", "", "full"], "dye": ["#a5422a", "#d6c9a5", "#34566b", "#8d6a30", "#56442f"]},
	"china": {"m": [["ming_work", ["cone", "", ""], "straw"], ["ming_work", ["bandana", "cone"], "shoes_low"], ["ming_work", ["", "cone"], "straw"]], "f": [["ming", ["", "", "cone"], "shoes_low"], ["ming", [""], "shoes_low"]], "rich_m": [["ming", ["", "square"], "shoes_low"]], "guard": ["ming", ["cone"], "shoes_low"], "beard": ["", "wisp", "wisp", "", "mous"], "dye": ["#33495f", "#5a5648", "#6a4a34", "#3d5a52", "#2b3038"]},
	"korea": {"m": [["joseon_work", ["pyrae", "", "hachi"], "straw"], ["joseon_work", ["", "hachi"], "straw"], ["joseon", ["", "pyrae"], "straw"]], "f": [["joseon", [""], "straw"], ["joseon", [""], "shoes_low"]], "rich_m": [["joseon", ["gat"], "shoes_low"]], "guard": ["joseon", ["pyrae"], "shoes_low"], "beard": ["wisp", "", "wisp", "long", ""], "dye": ["#dfe0dc", "#c4cbc8", "#a9b9b6", "#6f8590", "#d6d8d4", "#5c6f86"]},
	"japan": {"m": [["edo_work", ["hachi", "hachi", ""], "straw"], ["edo_work", ["cone", ""], "straw"], ["edo_work", ["", "cone"], "geta"]], "f": [["edo", ["", ""], "geta"], ["edo", ["cone", ""], "straw"]], "rich_m": [["edo", [""], "geta"]], "guard": ["edo", ["cone"], "straw"], "beard": ["", "", "mous", "wisp"], "dye": ["#22365a", "#3a4a5e", "#5d2f2c", "#5a5440", "#2b2f3a"]}}
const WEAR_AS := {"spain": "portugal", "france": "england", "sweden": "denmark", "portugal": "portugal"}
const NEAR := 170.0
## 종교인(오너 2026-12-27 16:39): 그 항구 믿음(data/faith.json)에 맞는 수수한 옷. [옷, 겉빛, 속빛, 모자, 머리, 수염]. 노리개로 그리지 않는다
const CLERIC := {"iberia": ["caftan", "#4a3626", "#d8cfb8", "", "short01", ""], "hansa": ["caftan", "#2c2a2a", "#d8cfb8", "", "short01", ""], "orthodox": ["caftan", "#1e1c20", "#3a3438", "cap", "long01", "full"], "ottoman": ["caftan", "#d9d0ba", "#e8e0cc", "turban", "", "full"], "levant": ["caftan", "#e2d8c0", "#d8cdb0", "turban", "", "full"], "gulf": ["caftan", "#3b4a44", "#d8cdb0", "turban", "", "full"],
	"swahili": ["kurta", "#e6decb", "#e6decb", "cap", "", "goat"], "malay": ["kurta", "#dfe2d2", "#4b6a56", "cap", "short01", "wisp"], "kerala": ["kurta", "#c9862f", "#e6d6b0", "", "short01", "mous"], "haveli": ["kurta", "#e8dfc8", "#c98a3a", "", "", ""], "siam": ["kurta", "#c26a1c", "#a8521a", "", "", ""],
	"china": ["ming_work", "#8f8468", "#5a5444", "", "", ""], "korea": ["joseon_work", "#8c8c86", "#5e5f5c", "", "", ""], "japan": ["edo_work", "#2c2a30", "#c9b27a", "", "", ""], "annam": ["ming_work", "#7a5a34", "#5a4430", "", "", "wisp"]}
## 항구 나라 → 옷차림 본. 없는 나라는 바다 구역으로 고른다. 원주민 지역의 옛 옷은 아직 없어 정착지 뱃사람 차림으로 둔다.
const KIN := {"norway": "denmark", "finland": "sweden", "russia": "sweden", "gotland": "sweden", "scotland": "england", "ireland": "england", "germany": "netherlands", "poland": "netherlands", "prussia": "netherlands", "livonia": "netherlands", "estonia": "netherlands",
	"sicily": "venice", "naples": "venice", "sardinia": "venice", "papal": "venice", "tuscany": "venice", "italy": "venice", "corsica": "venice", "crete": "venice", "dalmatia": "venice", "ragusa": "venice", "austria": "venice", "malta": "venice", "gibraltar": "spain", "mallorca": "spain", "canary": "spain",
	"greece": "ottoman", "levant": "ottoman", "cyprus": "ottoman", "rhodes": "ottoman", "egypt": "ottoman", "algeria": "ottoman", "morocco": "ottoman", "tripoli": "ottoman", "tunisia": "ottoman", "hejaz": "ottoman", "yemen": "ottoman", "mesopotamia": "ottoman", "oman": "ottoman", "persia": "ottoman"}
const ZONE := {"atlantic_europe": "portugal", "mediterranean": "venice", "north_sea": "netherlands", "red_sea": "ottoman", "east_asia": "china", "southeast_asia": "se_asia", "south_asia": "malabar", "west_africa": "west_africa", "east_africa": "swahili", "americas": "new_spain"}
## [하는 일, 자리 x, z, 보는 쪽(도, 0 = 바다)]. 자리는 부두 가운데가 원점, z 가 클수록 바다
const JOBS := [["sweep", 13, 1, -40], ["talk", -3, 5, 62], ["talk", -1.7, 5.7, -118], ["carry", -14, 8, 0], ["fish", 9, 14.6, 0], ["walk", -20, 10.8, 0], ["hammer", 24, 4, 200], ["guard", 17, 11.5, 0], ["cleric", -4.5, -3.0, 25], ["rope", -9, 13.0, -45], ["saw", 30, 2.5, 160], ["walk", 26, 9.0, 0], ["talk", 21, -9, 150], ["talk", 20.2, -10.4, -20], ["carry", 34, 8, 0], ["fish", -24, 14.6, 8], ["walk", 4, -31, 0], ["drink", -18, 1, 30], ["sweep", -34, -28, 90]]
## 부두 살림: [무엇, x, z, 돌림]. 배 줄 말뚝·통·수레·독·그물·널·자루
const STUFF := [["cask", 5.5, 4.5, 20], ["cart", -8.5, 1.0, 25], ["jar", 28, -6, 0], ["net", 5.5, 12.6, 30], ["plank", 34.5, 2.0, 80], ["sack", -13.4, 6.2, 0], ["cask", 38, 9.5, 200], ["net", -28, 12.4, -20], ["sack", 3.2, 6.6, 50], ["cask", -21.5, 3.4, 110], ["coil", -6.5, 13.4, 0], ["coil", 13.0, 13.6, 0], ["cart", 45, -2, -60], ["plank", -52, 4, 10], ["jar", -36, -7, 0]]
## 가판대(stall_row.gd) 뒤의 상인과 앞의 손님
const SHOP := [["sell", 19.6, -15.95, 0], ["talk", 19.9, -13.0, 180], ["sell", -19.6, -15.95, 0], ["talk", -20.0, -13.1, 172], ["sell", 25.7, -16.2, -6]]
static var jobs: Array = JOBS.slice(0, 4) + SHOP.slice(0, 4) + JOBS.slice(4) + SHOP.slice(4)
var pid := ""
var kin := "portugal"
var low := false
var want := 0
var stroll_want := 0
var active_budget := 10
var _active_wait := 0.0
var _active_slots := {}
const EXTRA_JOBS := [["sweep", -39, 9, 45], ["carry", -60, 6, 90], ["hammer", 43, 5, 180], ["talk", -34, -3, 65], ["talk", -32.4, -2.3, -115], ["saw", 55, 5, 180], ["walk", 57, 1, 90], ["sweep", 58, -5, -90]]
## 낮은 사양은 동시에 움직이는 기존 10명 한도를 지키고, 부두 입구의 일꾼·대화·낚시를 먼저 보인다.
## jobs 원래 인덱스를 유지하여 차림/직업 씨앗은 바뀌지 않는다.
const LOW_ORDER := [0, 1, 2, 3, 8, 9, 4, 5, 11, 13, 14, 24, 25, 26, 6, 7, 10, 12, 15, 16, 17, 18, 19, 20, 21, 22, 23, 27, 28, 29, 30, 31]
static func crowd_target(lots: int, low_quality: bool, level := 1) -> int:
	# 활성 필지와 발전도에 맞춰 전체 주민을 늘려도 동시에 움직이는 수는 기존 한도를 지킨다.
	if lots <= 0: return 10 if low_quality else 24
	var lv := clampi(level, 1, 5)
	if low_quality: return mini(14, (11 if lots < 18 else 12) + floori(float(lv - 1) / 2.0))
	return mini(32, (22 if lots < 18 else (24 if lots < 24 else 26)) + 2 * (lv - 1))

static func job_at(i: int) -> Array:
	return jobs[i] if i < jobs.size() else EXTRA_JOBS[i - jobs.size()]

static func active_limit(low_quality: bool, tier: int) -> int:
	return 10 if low_quality or tier >= 3 else 24
var folk: Array = []
var on := false
var rng := RandomNumberGenerator.new()


func setup(p: String, country: String, region: String, low_: bool, tier := 0) -> void:
	pid = p
	process_priority = 30   # 걷는 동작이 정해진 뒤에 팔을 얹는다
	low = low_
	kin = country if Human.NATION.has(country) else str(KIN.get(country, ZONE.get(region, "portugal")))
	# 기존 항구 배치의 실제 활성 필지를 기준으로 인구 밀도를 다르게 한다(실제 역사 인구 추정치 아님).
	var city = load("res://scripts/port_city.gd")
	var level := clampi(GameState.harbor_level(p), 1, 5)
	var lots: Array = city.plots(p, level)
	stroll_want = mini(jobs.size() + EXTRA_JOBS.size(), crowd_target(lots.size(), low, level))
	active_budget = active_limit(low, tier)
	want = mini(stroll_want, 8) if low else (10 if tier >= 3 else stroll_want)
	rng.seed = hash(p + "folk")
	_stuff(country, region)


const Arch = preload("res://scripts/port_arch.gd")
func _stuff(country: String, region: String) -> void:
	var by := {}
	for r in STUFF:
		if not by.has(r[0]): by[r[0]] = []
		by[r[0]].append(Transform3D(Basis(Vector3.UP, deg_to_rad(r[3])), Vector3(r[1], 0, r[2])))
	by["bollard"] = range(-6, 7).map(func(i): return Transform3D(Basis(), Vector3(i * 15.0 + 4.0, 0, 15.0)))
	for k in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _thing(k, Arch.style_of(pid, country, region))
		mm.instance_count = by[k].size()
		for i in by[k].size(): mm.set_instance_transform(i, by[k][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = _stuff_mat(k)
		add_child(n)


## 매끈한 소품: 돌려 깎기(통·독·자루)와 관(밧줄). 곡면이라 각지지 않는다.
static func _lathe(s: SurfaceTool, at: Vector3, prof: Array, c: Color, n := 20, wob := 0.0, seed_ := 0.0) -> void:
	for i in prof.size() - 1:
		for k in n:
			var v: Array = []
			for q in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * q[1] / n
				var w := 1.0 + wob * (sin(a * 3.0 + seed_) + 0.6 * sin(a * 5.0 + seed_ * 2.0 + float(prof[q[0]][0]) * 9.0))
				v.append([at + Vector3(cos(a) * prof[q[0]][1] * w, prof[q[0]][0], sin(a) * prof[q[0]][1] * w), Vector2(float(prof[q[0]][0]) * 0.35, float(q[1]) / n)])
			for t in [0, 1, 2, 0, 2, 3]:
				s.set_smooth_group(0)
				s.set_color(c)
				s.set_uv(v[t][1])
				s.add_vertex(v[t][0])


static func _tube(s: SurfaceTool, pts: Array, r: float, c: Color, n := 6) -> void:
	var rings: Array = []
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := x.cross(d)
		rings.append(range(n + 1).map(func(k): return (pts[i] as Vector3) + (x * cos(TAU * k / n) + y * sin(TAU * k / n)) * r))
	for i in pts.size() - 1:
		for k in n:
			for t in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				s.set_smooth_group(0)
				s.set_color(c)
				s.set_uv(Vector2(t[0] * 0.5, t[1] / 3.0))
				s.add_vertex(rings[t[0]][t[1]])


static func _coil(s: SurfaceTool, at: Vector3, r: float, turns: float, rise: float, th: float, c: Color, shrink := 0.0) -> void:
	var p: Array = []
	for i in int(turns * 20) + 1:
		var a := TAU * i / 20.0
		p.append(at + Vector3(cos(a), 0, sin(a)) * (r - shrink * i / 20.0) + Vector3(0, rise * i / 20.0, 0))
	_tube(s, p, th, c)


static func _slab(s: SurfaceTool, lo: Vector3, hi: Vector3, c: Color) -> void:   # 결이 긴 쪽으로 가는 널
	var e := hi - lo
	var lx := e.x >= e.z
	for f in [[Vector3(0, 1, 0), 0, 2, 1], [Vector3(0, -1, 0), 0, 2, 1], [Vector3(1, 0, 0), 2, 1, 0], [Vector3(-1, 0, 0), 2, 1, 0], [Vector3(0, 0, 1), 0, 1, 2], [Vector3(0, 0, -1), 0, 1, 2]]:
		var n: Vector3 = f[0]
		var q: Array = []
		for w in [[0, 0], [1, 0], [1, 1], [0, 1]]:
			var v := Vector3.ZERO
			v[f[1]] = lo[f[1]] + e[f[1]] * w[0]
			v[f[2]] = lo[f[2]] + e[f[2]] * w[1]
			v[f[3]] = hi[f[3]] if n[f[3]] > 0 else lo[f[3]]
			q.append(v)
		var cw: bool = (q[1] - q[0]).cross(q[2] - q[0]).dot(n) < 0.0
		for t in ([0, 1, 2, 0, 2, 3] if cw else [0, 2, 1, 0, 3, 2]):
			s.set_smooth_group(-1)
			s.set_color(c)
			s.set_uv(Vector2(q[t].x if lx else q[t].z, (q[t].z if lx else q[t].x) + q[t].y) * Vector2(0.30, 0.22) + Vector2(lo.x * 3.7, snappedf(lo.y * 5.3 + lo.z * 2.1 + lo.x, 0.0625)))
			s.add_vertex(q[t])


static func _cask(s: SurfaceTool, at: Vector3, h: float, r: float, c: Color) -> void:
	var p: Array = [[0.0, r * 0.80]]
	for i in 9: p.append([h * i / 8.0, r * (0.80 + 0.20 * sin(PI * i / 8.0))])
	p.append([h, r * 0.73])
	p.append([h - 0.04, r * 0.72])
	p.append([h - 0.04, 0.0])
	_lathe(s, at, p, c)
	for y in [0.05, 0.26, 0.74, 0.95]:
		var q: float = r * (0.80 + 0.20 * sin(PI * y)) + 0.008
		_lathe(s, at, [[h * y - 0.028, q - 0.01], [h * y - 0.024, q], [h * y + 0.024, q], [h * y + 0.028, q - 0.01]], Color(0.13, 0.125, 0.12))


static func _stuff_mat(k: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t := "cloth" if k in ["sack", "coil", "net"] else ("plaster" if k == "jar" else "wood")
	m.albedo_texture = load("res://assets/env/one_%s.webp" % t)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/env/one_%s_n.webp" % t)
	m.albedo_color = Color(1.02, 0.91, 0.79) if t == "wood" else Color(1.35, 1.35, 1.35)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.55 if k == "jar" else 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _thing(k: String, style: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hemp := Color("a5946c")
	var r := RandomNumberGenerator.new()
	r.seed = hash(k)
	match k:
		"cask":
			_cask(s, Vector3(-1.0, 0, 0), 1.0, 0.40, Color("9a7350"))
			_cask(s, Vector3(-0.15, 0, 0.35), 0.96, 0.38, Color("8a6546"))
			_cask(s, Vector3(-0.5, 0, -0.62), 1.0, 0.40, Color("a37c58"))
			_crate(s, Vector3(0.95, 0, 0), Vector3(0.95, 0.72, 0.75))
			_crate(s, Vector3(1.0, 0.72, 0.05), Vector3(0.66, 0.48, 0.52))
		"cart":
			for i in 5: _slab(s, Vector3(-1.3, 0.78, -0.62 + i * 0.25), Vector3(1.2, 0.83, -0.385 + i * 0.25), Color("93704e").darkened(0.08 * (i % 3)))
			for z in [-0.64, 0.60]:
				_slab(s, Vector3(-1.3, 0.83, z), Vector3(1.2, 1.12, z + 0.04), Color("7f5f41"))
				for x in [-1.25, -0.4, 0.4, 1.12]: _slab(s, Vector3(x, 0.74, z - 0.02), Vector3(x + 0.07, 1.2, z + 0.06), Color("6b4f36"))
				_slab(s, Vector3(1.2, 0.68, z), Vector3(2.7, 0.76, z + 0.07), Color("7f5f41"))
			for z in [-0.80, 0.80]:
				for w in [[0.66, 0.050, "7d5c3e"], [0.71, 0.022, "2b2a29"]]:
					var p: Array = []
					for i in 33: p.append(Vector3(cos(TAU * i / 32.0) * w[0], 0.73 + sin(TAU * i / 32.0) * w[0], z))
					_tube(s, p, w[1], Color(w[2]))
				for i in 10: _tube(s, [Vector3(0, 0.73, z), Vector3(cos(TAU * i / 10.0) * 0.64, 0.73 + sin(TAU * i / 10.0) * 0.64, z)], 0.026, Color("86654a"))
				_tube(s, [Vector3(0, 0.73, z - 0.13), Vector3(0, 0.73, z + 0.13)], 0.095, Color("6b4f36"), 12)
			_tube(s, [Vector3(0, 0.73, -0.8), Vector3(0, 0.73, 0.8)], 0.05, Color("5a4430"))
			for i in 4: _bag(s, Vector3(-0.95 + i * 0.52, 0.83, 0.12 * (1 if i % 2 else -1)), r, 0.9)
		"jar":
			var c := Color("6a4a3a") if style in ["korea", "japan", "china", "lingnan", "minnan", "annam"] else Color("a06a45")
			for q in [Vector3(-0.8, 0, 0), Vector3(0.05, 0, 0.25), Vector3(0.8, 0, -0.05), Vector3(-0.35, 0, -0.7), Vector3(0.5, 0, -0.8)]:
				var z := r.randf_range(0.8, 1.1)
				var p: Array = []
				for w in [[0.0, 0.17], [0.03, 0.20], [0.20, 0.31], [0.40, 0.37], [0.55, 0.355], [0.68, 0.27], [0.75, 0.175], [0.80, 0.16], [0.83, 0.20], [0.86, 0.20], [0.86, 0.14], [0.76, 0.13]]: p.append([w[0] * z, w[1] * z])
				_lathe(s, q, p, c.lightened(r.randf() * 0.12), 24)
		"bollard":
			_lathe(s, Vector3.ZERO, [[0.0, 0.20], [0.55, 0.17], [0.60, 0.175], [0.64, 0.23], [0.72, 0.24], [0.79, 0.20], [0.82, 0.0]], Color("6d5540"))
			_coil(s, Vector3(0, 0.24, 0), 0.215, 3.0, 0.072, 0.036, Color("c8b88e"))
			_tube(s, [Vector3(0.215, 0.24, 0), Vector3(0.25, 0.10, 0.25), Vector3(0.18, 0.035, 0.6), Vector3(-0.05, 0.035, 0.95)], 0.036, Color("c8b88e"))
		"coil":
			for i in 4: _coil(s, Vector3(0, 0.045 + i * 0.085, 0), 0.47 - 0.02 * i, 1.0, 0.0, 0.045, hemp.darkened(0.05 * (i % 3)))
			_coil(s, Vector3(0, 0.05, 0), 0.38, 3.0, 0.0, 0.045, hemp.darkened(0.12), 0.095)
			_tube(s, [Vector3(0.45, 0.30, 0), Vector3(0.58, 0.16, 0.14), Vector3(0.72, 0.045, 0.3), Vector3(1.0, 0.045, 0.42), Vector3(1.35, 0.045, 0.32)], 0.045, hemp)
		"net":   # 말리는 그물 더미 + 코르크
			_lathe(s, Vector3.ZERO, [[0.0, 1.12], [0.05, 1.02], [0.16, 0.80], [0.24, 0.50], [0.28, 0.22], [0.29, 0.0]], Color("5c4c36"), 22, 0.07, 2.0)
			for i in 34:
				var a := r.randf() * TAU
				var p: Array = []
				for t in 7:
					var u := -1.0 + t / 3.0
					var g := Vector2(cos(a), sin(a)) * u + Vector2(-sin(a), cos(a)) * (r.randf_range(-0.05, 0.05) + (i - 17) / 17.0 * 0.85)
					var q := g.length()
					p.append(Vector3(g.x, 0.30 * sqrt(maxf(0.0, 1.0 - q * q * 0.8)) + 0.025, g.y))
				_tube(s, p, 0.012, Color(["8d7a58", "9c8a66", "7a6848"][i % 3]), 4)
			for i in 11:
				var a := TAU * i / 11.0
				_lathe(s, Vector3(cos(a) * 1.08, 0.03, sin(a) * 1.02), [[0.0, 0.0], [0.0, 0.06], [0.03, 0.075], [0.06, 0.06], [0.06, 0.0]], Color("c49a68"), 10)
		"plank":
			for i in 14:
				var y := (i / 5) * 0.075
				var x := -0.62 + (i % 5) * 0.27 + (i / 5) * 0.07
				_slab(s, Vector3(x, y, -1.7 + r.randf() * 0.3), Vector3(x + 0.24, y + 0.06, 1.4 + r.randf() * 0.4), Color(["a5835c", "957450", "b08f68"][i % 3]))
		"sack":
			for q in [Vector3(-0.50, 0, 0), Vector3(0.10, 0, 0.12), Vector3(0.68, 0, -0.08), Vector3(-0.18, 0.36, 0.03), Vector3(0.38, 0.36, 0.0)]: _bag(s, q, r, 1.0)
	s.generate_normals()
	s.generate_tangents()
	return s.commit()


static func _bag(s: SurfaceTool, at: Vector3, r: RandomNumberGenerator, z: float) -> void:
	var p: Array = []
	for w in [[0.0, 0.0], [0.0, 0.20], [0.05, 0.29], [0.18, 0.325], [0.30, 0.29], [0.38, 0.20], [0.43, 0.085], [0.46, 0.055], [0.49, 0.075], [0.55, 0.12], [0.555, 0.0]]: p.append([w[0] * z, w[1] * z])
	_lathe(s, at, p, Color(["b7a789", "a99a7c", "c4b596"][r.randi() % 3]), 22, 0.045, r.randf() * 9.0)
	_coil(s, at + Vector3(0, 0.455 * z, 0), 0.062 * z, 1.5, 0.012, 0.012, Color("7a6848"))


static func _crate(s: SurfaceTool, at: Vector3, d: Vector3) -> void:
	var h := d * 0.5
	var n := int(d.y / 0.17)
	for i in n:   # 가로 널 네 면
		var y0 := at.y + d.y * i / n + 0.006
		var y1 := at.y + d.y * (i + 1) / n - 0.006
		var c := Color(["a27f58", "93714d", "ad8a63"][(i + n) % 3])
		for g in [-1.0, 1.0]:
			_slab(s, Vector3(at.x - h.x, y0, at.z + g * h.z - 0.012), Vector3(at.x + h.x, y1, at.z + g * h.z + 0.012), c)
			_slab(s, Vector3(at.x + g * h.x - 0.012, y0, at.z - h.z), Vector3(at.x + g * h.x + 0.012, y1, at.z + h.z), c.darkened(0.06))
	for gx in [-1.0, 1.0]:
		for gz in [-1.0, 1.0]: _slab(s, Vector3(at.x + gx * h.x - 0.045, at.y, at.z + gz * h.z - 0.035), Vector3(at.x + gx * h.x + 0.045, at.y + d.y, at.z + gz * h.z + 0.035), Color("7f5f41"))
	for i in 4: _slab(s, Vector3(at.x - h.x + d.x * i / 4 + 0.005, at.y + d.y - 0.03, at.z - h.z), Vector3(at.x - h.x + d.x * (i + 1) / 4 - 0.005, at.y + d.y, at.z + h.z), Color("a27f58").darkened(0.07 * (i % 2)))


var hero: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))   # 지금 주인공 모습(닮은 주민을 피하려고)
var faces_used: Array = []

func look(i: int, job: String) -> Dictionary:
	var sex := "f" if rng.randf() < 0.42 and job not in ["guard", "cleric"] else "m"
	var nid: String = {"se_asia": "malabar", "west_africa": "swahili"}.get(kin, kin)
	var b: Dictionary = Human.DEFAULT.duplicate(true)
	b.sex = sex
	var l: Dictionary = Human.nation_look(nid, b)
	var east: bool = nid in ["korea", "japan", "china"]
	var w: Dictionary = WEAR.get(kin, WEAR[WEAR_AS.get(nid, "portugal")])
	var kit: Array = w[sex]
	if (job == "talk" or job == "sell" and rng.randf() < 0.5) and w.has("rich_" + sex): kit = w["rich_" + sex]
	if sex == "m" and w.get("jobs", {}).has(job): kit = [w.jobs[job]]
	if job == "guard": kit = [w.guard]
	var q: Array = kit[rng.randi() % kit.size()]   # [옷, 모자들, 신발]
	if l.outfit != q[0]: l.dye = {}
	l.outfit = q[0]
	l.hat = str(q[1][rng.randi() % (q[1] as Array).size()])
	if low and l.hat == "turban": l.hat = "cap"   # 겹이 많은 두건은 폰에서 무겁다
	l.shoes = q[2]
	l.acc = (["manggeon"] if nid == "korea" and sex == "m" else [])
	if nid in ["malabar", "swahili"] and sex == "f": l.acc = ["earring", "necklace"]
	if kin in ["se_asia", "west_africa"]:
		var t: Dictionary = Human.TYPES[kin]
		l.merge({"type": kin, "skin": t.skin, "hair_col": t.hair}, true)
	if not east: l.hair = Human.HAIRS[sex][rng.randi() % 3]
	elif nid == "korea" and sex == "f": l.hair = ["daenggi", "jjok", "jjok"][rng.randi() % 3]
	elif nid == "japan": l.hair = (["chonmage", "sohatsu"] if sex == "m" else ["suihatsu", "sohatsu"])[rng.randi() % 2]
	l.beard = str(w.beard[rng.randi() % (w.beard as Array).size()]) if sex == "m" else ""
	l.age = rng.randf_range(0.0, 0.9)
	if l.age > 0.7: l.hair_col = "gray"
	l.build = rng.randf_range(-0.4, 0.6)
	l.strong = rng.randf_range(-0.2, 0.7) if job in ["carry", "hammer", "saw", "rope"] else 0.0
	l.height = rng.randf_range(0.95, 1.04)
	var best := {}   # 주인공·먼저 선 이웃과 가장 덜 닮은 얼굴을 고른다
	var far := -1.0
	for i2 in 7:
		var c2: Dictionary = l.duplicate(true)
		Human.nation_face(c2, nid if not kin in ["se_asia", "west_africa"] else "", rng.randi() % 24, rng)
		var gap := 99.0
		if hero.has("type"): gap = Human.face_gap(c2, hero) * 0.8
		for q3 in faces_used: gap = minf(gap, Human.face_gap(c2, q3))
		if gap > far:
			far = gap
			best = c2
	best.beard = l.beard if rng.randf() < 0.5 else best.beard   # 마을 사람은 고장 수염과 나라 수염을 섞는다
	if l.hair_col == "gray": best.hair_col = "gray"
	l = best
	faces_used.append(l)
	if faces_used.size() > 16: faces_used.pop_front()
	l.arms = "spear" if job == "guard" else ""
	for k in l.dye:   # 같은 고장 사람도 물 빠진 정도가 다르다
		l.dye[k] = (l.dye[k] as Color).lerp(Color(0.30, 0.26, 0.20), rng.randf_range(0.05, 0.45))
	var c: Dictionary = Human.CLOTH[l.outfit]
	var tones: Array = w.dye
	for k in ["doublet", "jerkin", "gown_skirt", "lungi_skirt", "hose", "wide", "shawl", "caftan"]:   # 고장마다 흔한 물감이 다르다
		if not c.has(k) or l.outfit in ["merchant", "voyager"]: continue
		var hue := Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear()
		var base: Color = l.dye.get(k, c[k][1])
		l.dye[k] = base.lerp(hue, rng.randf_range(0.35, 0.9) * (0.45 if k in ["hose", "wide"] else 1.0)) * rng.randf_range(0.75, 1.1)
		l.dye[k].a = 1.0
	for q2 in [["tunic_skirt", "doublet"], ["caftan_skirt", "caftan"]]:   # 이어진 옷은 같은 빛
		if c.has(q2[0]) and l.dye.has(q2[1]): l.dye[q2[0]] = l.dye[q2[1]]
	if l.hat in ["cap", "veil", "coif", "turban", "knit"]:   # 두건·모자도 사람마다 빛깔이 다르다
		var hk: String = Human.HATS[l.hat].keys()[0]
		l.dye[hk] = (Human.HATS[l.hat][hk][1] as Color).lerp(Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear(), rng.randf_range(0.0, 0.8 if l.hat != "coif" else 0.25)) * rng.randf_range(0.6, 1.0)
		l.dye[hk].a = 1.0
	for k in ["jo", "mi", "ed"]:   # 원화 옷: 그림 천에 물 빠진 정도만 다르게
		if c.has(k + "_top"):
			var a2 := Color(1, 1, 1).lerp(Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear() * 2.2, rng.randf_range(0.0, 0.45)) * rng.randf_range(0.55, 0.85)
			var b2 := Color(1, 1, 1).lerp(Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear() * 2.2, rng.randf_range(0.0, 0.45)) * rng.randf_range(0.55, 0.85)
			for q4 in ["_top", "_sleeve_skirt"]: l.dye[k + q4] = Color(a2.r, a2.g, a2.b)
			for q4 in ["_low_skirt", "_low2_skirt", "_low3_skirt"]: l.dye[k + q4] = Color(b2.r, b2.g, b2.b)
	if c.has("jeo_long"):   # 동아시아 활동복: 윗옷과 소매는 한 천, 자락·치마는 다른 빛
		var top := (c.jeo_long[1] as Color).lerp(Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear(), rng.randf_range(0.25, 0.85)) * rng.randf_range(0.8, 1.05)
		var low := (top * 0.72).lerp(Color(str(tones[rng.randi() % tones.size()])).srgb_to_linear() * 0.8, rng.randf_range(0.2, 0.9))
		for k in ["jeo_long", "sl_bound_skirt"]: l.dye[k] = Color(top.r, top.g, top.b, 1)
		for k in ["jarak_skirt", "jarak_s_skirt"] if l.outfit in ["joseon", "ming", "ming"] else ["chima_skirt", "hakama_skirt"]:
			if c.has(k): l.dye[k] = Color(low.r, low.g, low.b, 1)
		for k in ["jarak_skirt", "jarak_s_skirt"]:
			if c.has(k) and not l.dye.has(k): l.dye[k] = l.dye.jeo_long
	for k in ["pirate_shirt", "doublet", "hose", "wide"]:
		if not l.dye.has(k) and Human.CLOTH[l.outfit].has(k):
			l.dye[k] = (Human.CLOTH[l.outfit][k][1] as Color).lerp([Color(0.34, 0.22, 0.12), Color(0.16, 0.20, 0.24), Color(0.42, 0.38, 0.30), Color(0.20, 0.22, 0.12), Color(0.30, 0.10, 0.07)][rng.randi() % 5], rng.randf_range(0.2, 0.75))
	if sex == "f" and l.dye.has("doublet") and l.outfit in ["wife", "fishwife"]:   # 살빛으로 물든 윗옷은 맨등처럼 보인다 → 바랜 아마빛으로
		l.dye.doublet = (l.dye.doublet as Color).lerp(Color(0.36, 0.38, 0.38), 0.7)
	if job == "cleric":
		var q9: Array = CLERIC.get(str(load("res://scripts/port_town.gd").faith(pid).get("shape", "")), ["kurta", "#d9cfb4", "#8a6a3a", "", "short01", "goat"])
		l.merge({"outfit": q9[0], "hat": q9[3] if not (low and q9[3] == "turban") else "cap", "hair": q9[4], "beard": q9[5], "sex": "m", "arms": "", "acc": [], "dye": {}, "hair_col": "gray" if l.age > 0.5 else l.hair_col}, true)
		var c9: Dictionary = Human.CLOTH[l.outfit]
		for k in c9:
			if not c9[k] is Array: continue
			var col := Color(str(q9[2] if k in ["doublet", "wide", "sash", "neck_edge", "wrap_line", "jarak_s_edge_skirt", "wide_belt", "tail_knot", "caftan_trim"] else q9[1])).srgb_to_linear()
			l.dye[k] = Color(col.r, col.g, col.b, 1)
	return l


func _add(i: int) -> void:
	var job_index: int = LOW_ORDER[i] if low else i
	var j: Array = job_at(job_index)
	var m = Human.new()
	add_child(m)
	m.build(look(job_index, j[0]))
	m.position = Vector3(j[1], 0, j[2])
	m.rotation_degrees.y = j[3]
	m.scale *= 1.12   # 건물·노점이 실물보다 커서 조금 키운다
	var f := {"m": m, "slot": job_index, "job": str(j[0]), "home": m.position, "yaw": deg_to_rad(j[3]), "t": rng.randf_range(0.0, 3.0), "step": 0, "goal": m.position, "v": 0.0}
	folk.append(f)
	if f.job in ["talk", "sell"]:   # 마주 선 이가 말 상대
		for o in folk:
			if int(o.slot) != job_index and not o.has("pal_slot") and o.job in ["talk", "sell"] and o.m.position.distance_to(m.position) < 3.0:
				f.pal_slot = o.slot
				f.pal_m = o.m
				o.pal_slot = job_index
				o.pal_m = m
				o.talk_turn = true
				f.talk_turn = false
				o.t = 0.0
				f.t = 0.0
				break
	match f.job:
		"sweep", "hammer", "saw", "rope": m.play(f.job, 0.0)
		"fish": m.play("fish_reel", 0.0)
		"talk", "sell": m.play(["talk", "idle_b"][job_index % 2], 0.0)
		"guard": m.play("idle", 0.0)
		_: m.play(["idle", "idle_b", "idle_fold"][rng.randi() % 3], 0.0)
	m.alive(Callable(), true)
	_active_wait = 0.0
	if m.anim.current_animation != "": m.anim.seek(rng.randf() * m.anim.current_animation_length, true)
	match f.job:   # 일감
		"hammer": _box(m.position + m.basis.z * 0.62, Vector3(1.0, 0.72, 0.6), f.yaw)
		"saw":
			_box(m.position + m.basis.z * 0.72, Vector3(1.9, 0.10, 0.28), f.yaw, 0.66)
			for s in [-0.6, 0.6]: _box(m.position + m.basis.z * 0.72 + m.basis.x * s, Vector3(0.10, 0.66, 0.42), f.yaw)
		"carry":
			f.load = _box(Vector3.ZERO, Vector3(0.46, 0.34, 0.36), 0.0)
			f.load.visible = false


static var _wood: StandardMaterial3D
static func wood() -> StandardMaterial3D:
	if _wood == null:
		_wood = StandardMaterial3D.new()
		_wood.albedo_color = Color(0.80, 0.66, 0.50)
		_wood.albedo_texture = load("res://assets/env/one_wood.webp")
		_wood.normal_enabled = true
		_wood.normal_texture = load("res://assets/env/one_wood_n.webp")
		_wood.roughness = 0.88
		_wood.uv1_triplanar = true
		_wood.uv1_scale = Vector3.ONE * 0.9
	return _wood


func _box(at: Vector3, d: Vector3, yaw: float, up := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if minf(d.x, d.y) < 0.2: _slab(st, d * Vector3(-0.5, 0, -0.5), d * Vector3(0.5, 1, 0.5), Color("a27f58"))
	else: _crate(st, Vector3.ZERO, d)
	st.generate_normals()
	st.generate_tangents()
	var b := MeshInstance3D.new()
	b.mesh = st.commit()
	b.material_override = _stuff_mat("cask")
	add_child(b)
	b.position = Vector3(at.x, up, at.z)
	b.rotation.y = yaw
	return b


# 멀리 있는 모델은 그대로 보이더라도 뼈·손·줄 계산은 가까운 주민만 한다.
# 걷거나 카메라가 움직여도 기존 모바일 10/PC 24 동시 동작 한도를 넘지 않는다.
func _refresh_active(cam: Camera3D) -> void:
	var candidates: Array = []
	for f in folk:
		var distance: float = f.m.global_position.distance_to(cam.global_position)
		if walking and distance >= (30.0 if low else 62.0): continue
		var score := distance - (2.0 if _active_slots.has(f.slot) else 0.0)
		candidates.append([score, f.slot])
	candidates.sort_custom(func(a, b): return float(a[0]) < float(b[0]) or (is_equal_approx(float(a[0]), float(b[0])) and int(a[1]) < int(b[1])))
	_active_slots.clear()
	for i in mini(active_budget, candidates.size()): _active_slots[candidates[i][1]] = true
	for f in folk:
		var pm := Node.PROCESS_MODE_INHERIT if _active_slots.has(f.slot) else Node.PROCESS_MODE_DISABLED
		if f.m.process_mode != pm: f.m.process_mode = pm


func _process(d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var far := cam.global_position.distance_to(global_position) > (NEAR if not low else 120.0)
	if far == on:
		on = not far
		visible = on
		_active_wait = 0.0
		if not on:
			_active_slots.clear()
			for f in folk: f.m.process_mode = Node.PROCESS_MODE_DISABLED
	if not on: return
	wait -= d
	if folk.size() < want and (wait <= 0.0 or folk.size() < 6):
		_add(folk.size())
		wait = 0.45
	_active_wait -= d
	if _active_wait <= 0.0:
		_refresh_active(cam)
		_active_wait = 0.28
	for f in folk:
		if _active_slots.has(f.slot): _live(f, minf(d, 0.1))


## 항구 방문·산책 중 발전도에 맞는 주민. 동시 애니메이션 예산은 별도로 유지한다.
var walking := false
var wait := 0.0
func stroll(on_: bool) -> void:
	walking = on_
	if on_: want = maxi(want, stroll_want)
	_active_wait = 0.0


func _go(f: Dictionary, d: float, top := 1.25) -> bool:   # 부드럽게 출발하고 멈춘다. 닿으면 true
	var m = f.m
	var to: Vector3 = f.goal - m.position
	to.y = 0
	var dist := to.length()
	if dist < 0.15:
		f.v = 0.0
		return true
	for o in folk:   # 앞사람을 비켜 간다
		if o.slot == f.slot: continue
		var gap: Vector3 = m.position - o.m.position
		if gap.length() < 1.3 and gap.dot(to) < 0.0: to += gap.cross(Vector3.UP).normalized() * dist * 0.9
	var yaw := atan2(to.x, to.z)
	m.rotation.y = lerp_angle(m.rotation.y, yaw, 1.0 - exp(-d * 4.5))
	var face := maxf(0.0, cos(wrapf(yaw - m.rotation.y, -PI, PI)))
	f.v = move_toward(f.v, minf(top, 0.35 + dist * 0.9) * face, d * 1.6)
	var next: Vector3 = m.position + Vector3(sin(m.rotation.y), 0, cos(m.rotation.y)) * f.v * d
	# 느리게 비키더라도 다음 발걸음으로 옆 주민 안을 통과하지 않는다.
	for o in folk:
		if o.slot == f.slot: continue
		var gap: float = m.position.distance_to(o.m.position)
		var next_gap: float = next.distance_to(o.m.position)
		if next_gap < 0.82 and next_gap < gap:
			f.v = 0.0
			GaitSync.travel(m, Vector3.ZERO, d, 0.0)
			return false
	var from: Vector3 = m.position
	m.position = next
	GaitSync.travel(m, m.position - from, d, f.v)
	return false


func _turn(f: Dictionary, yaw: float, d: float) -> void:
	f.m.rotation.y = lerp_angle(f.m.rotation.y, yaw, 1.0 - exp(-d * 3.0))


func _live(f: Dictionary, d: float) -> void:
	var m = f.m
	f.t -= d
	if f.has("pal_m"): m.body.friend = f.pal_m
	match f.job:
		"talk", "sell":   # 한 사람이 먼저 말하고 상대가 듣는다. 가까운 두 사람만 번갈아 동작한다.
			var paired: bool = f.has("pal_slot") and _active_slots.has(f.pal_slot)
			if paired:
				if int(f.slot) < int(f.pal_slot) and f.t <= 0.0:
					var speak: bool = f.get("talk_turn", true)
					m.play("talk" if speak else "idle_b", 0.65)
					f.pal_m.play("idle_b" if speak else "talk", 0.65)
					f.talk_turn = not speak
					f.t = rng.randf_range(3.5, 6.0)
			elif f.t <= 0.0:
				m.play(["talk", "idle_b", "idle_fold"][rng.randi() % 3], 0.8)
				f.t = rng.randf_range(4.0, 9.0)
		"walk":
			if f.step == 0:
				if f.t <= 0.0:
					var x := rng.randf_range(-72.0, 62.0)
					if int(f.slot) >= jobs.size():
						x = f.home.x + (-3.0 if m.position.x > f.home.x else 3.0)
					elif absf(x - m.position.x) < 14.0: x = m.position.x + (24.0 if m.position.x < 0 else -24.0)
					f.goal = Vector3(x, 0, f.home.z + rng.randf_range(-0.8, 0.8))
					f.step = 1
			elif _go(f, d):
				m.play(["idle", "idle_b", "idle_fold"][rng.randi() % 3], 0.6)
				m.anim.speed_scale = 1.0
				f.t = rng.randf_range(3.0, 9.0)
				f.step = 0
			if f.step == 0: _turn(f, f.yaw, d)
		"carry":   # 쌓인 짐 → 배 쪽 → 빈손으로 돌아옴
			var a: Vector3 = f.home
			var b: Vector3 = f.home + (Vector3(7, 0, 1.0) if int(f.slot) >= jobs.size() else Vector3(17, 0, 3.0))
			match int(f.step):
				0:
					f.goal = a
					if _go(f, d):
						m.play("pickup")
						f.t = 1.5
						f.step = 1
				1:
					if f.t < 0.55: f.load.visible = true
					if f.t <= 0.0: f.step = 2
				2:
					f.goal = b
					if _go(f, d, 0.95):
						m.play("pickup")
						f.t = 1.6
						f.step = 3
				3:
					if f.t < 0.9: f.load.visible = false
					if f.t <= 0.0: f.step = 0
			if f.load.visible: _hold(f)
		"rope":   # 말뚝에 맨 배 줄을 당긴다
			var h := _hands(m)
			_line(f, [h[0] + Vector3(0, -0.5, 0) - m.global_basis.z * 0.15, h[0], h[1], global_transform * Vector3(-11.0, 0.42, 15.0)], [0.10, 0.03, 0.16], 0.013, Color("94825a"))
		"fish":
			if m.tool_at:
				var tip: Vector3 = m.tool_at.global_transform * Vector3(0, 2.44, 0)
				var sea := Vector3(tip.x + 0.3, minf(global_position.y - 2.4, tip.y), maxf(tip.z, global_position.z + 17.0) + 0.6)
				_line(f, [tip, sea], [0.25], 0.004, Color(0.75, 0.73, 0.66))
			if f.t <= 0.0:
				f.step = 1 - int(f.step)
				m.play("fish_cast" if f.step == 1 else "fish_reel", 0.5)
				f.t = 3.0 if f.step == 1 else rng.randf_range(8.0, 16.0)
		"drink":
			if f.t <= 0.0:
				m.play("drink")
				f.t = rng.randf_range(6.0, 13.0)


func _hands(m: Node3D) -> Array:
	return ["hand_r", "hand_l"].map(func(b): return m.skel.global_transform * (m.skel.get_bone_global_pose(m.skel.find_bone(b)) * (m.skel.get_bone_global_rest(m.skel.find_bone("middle_01" + b.right(2))).origin - m.skel.get_bone_global_rest(m.skel.find_bone(b)).origin) ))


## 늘어지는 줄: 점마다 이어 가운데가 처진다(짧은 막대 여덟 개씩)
func _line(f: Dictionary, pts: Array, sag: Array, r: float, c: Color) -> void:
	if not f.has("line"):
		var cy := CylinderMesh.new()
		cy.top_radius = r
		cy.bottom_radius = r
		cy.height = 1.0
		cy.radial_segments = 6
		cy.rings = 0
		var mt := StandardMaterial3D.new()
		mt.albedo_color = c
		mt.roughness = 0.95
		cy.material = mt
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cy
		mm.instance_count = 8 * (pts.size() - 1)
		f.line = MultiMeshInstance3D.new()
		f.line.multimesh = mm
		f.line.top_level = true
		f.line.custom_aabb = AABB(Vector3(-200, -20, -400), Vector3(400, 60, 400))
		add_child(f.line)
		f.line.global_transform = Transform3D.IDENTITY
	for k in pts.size() - 1:
		var last: Vector3 = pts[k]
		for i in 8:
			var t := (i + 1) / 8.0
			var q: Vector3 = (pts[k] as Vector3).lerp(pts[k + 1], t) - Vector3(0, sag[k] * 4.0 * t * (1.0 - t), 0)
			var d := q - last
			var up := d.normalized() if d.length() > 0.0005 else Vector3.UP
			var x := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			f.line.multimesh.set_instance_transform(k * 8 + i, Transform3D(Basis(x, up * maxf(d.length(), 0.001), x.cross(up)), (q + last) * 0.5))
			last = q


## 짐을 안은 두 팔: 걷는 동작 위에 팔만 앞으로 굽혀 얹는다
func _hold(f: Dictionary) -> void:
	var sk: Skeleton3D = f.m.skel
	var ch := sk.get_bone_global_pose(sk.find_bone("spine_03"))
	var box_at := ch.origin + ch.basis * Vector3(0, -0.12, 0.33)
	for sd in ["r", "l"]:
		var s := -1.0 if sd == "r" else 1.0
		var up := sk.find_bone("upperarm_" + sd)
		var lo := sk.find_bone("lowerarm_" + sd)
		var ha := sk.find_bone("hand_" + sd)
		var p0 := sk.get_bone_global_pose(up).origin
		var goal := box_at + ch.basis * Vector3(s * 0.225, -0.13, -0.02)
		var l1 := sk.get_bone_global_rest(up).origin.distance_to(sk.get_bone_global_rest(lo).origin)
		var l2 := sk.get_bone_global_rest(lo).origin.distance_to(sk.get_bone_global_rest(ha).origin)
		var v := goal - p0
		var dd := clampf(v.length(), 0.1, (l1 + l2) * 0.98)
		var dir := v.normalized()
		var h := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
		var pole := ch.basis * Vector3(s * 0.75, -0.7, -0.35)
		pole = (pole - dir * pole.dot(dir)).normalized()
		var el := p0 + dir * h + pole * sqrt(maxf(0.0, l1 * l1 - h * h))
		_aim(sk, up, lo, el)
		_aim(sk, lo, ha, p0 + dir * dd)
	var g: Transform3D = sk.global_transform * Transform3D(ch.basis, box_at)
	f.load.global_transform = Transform3D(g.basis.orthonormalized(), g.origin - g.basis.y.normalized() * 0.17)


func _aim(sk: Skeleton3D, b: int, child: int, at: Vector3) -> void:
	var g := sk.get_bone_global_pose(b)
	var now := (sk.get_bone_global_pose(child).origin - g.origin).normalized()
	var to := (at - g.origin).normalized()
	if now.cross(to).length() < 0.0001: return
	var q := Quaternion(now, to)
	var par := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis
	sk.set_bone_pose_rotation(b, (par.inverse() * Basis(q) * g.basis).get_rotation_quaternion())
