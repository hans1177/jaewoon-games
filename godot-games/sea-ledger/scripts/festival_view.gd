extends Control
## 축제 마당: 해 질 녘 부두 광장에서 고장 사람들과 손발을 맞춰 춤춘다.
## 북소리에 맞춰 화면의 화살표 쪽으로 쓸어 넘긴다(누르기 표시는 톡). 신이 날수록 등불이 켜지고 춤추는 사람이 늘어난다. 못 맞춰도 끝까지 간다.
signal finished(out: Array)
const Folk = preload("res://scripts/port_folk.gd")
const Human = preload("res://scripts/human.gd")
const Fest = preload("res://scripts/festival.gd")
const STEPS := 32
const DIR := {"l": Vector2.LEFT, "r": Vector2.RIGHT, "u": Vector2.UP, "d": Vector2.DOWN, "t": Vector2.ZERO}
var main: Node
var pid := ""
var lk := {}
var crowd: Array = []
var node: Node3D
var folk: Node3D
var ring: Array = []         # [사람, 자리(각도)]
var me: Node3D
var lamps: Array = []        # [빛나는 재질, 켜지는 때]
var lights: Array = []
var beat := 0.6              # 걸음 하나의 길이(초)
var clock := -3.2
var cues: Array = []         # [때, 방향, 결과(-1 아직)]
var at := 0
var tick := -99
var joy := 0.15
var good := 0
var flash := 0.0
var word := ""
var word_t := 0.0
var turn := 0.0
var from := Vector2.INF
var over := false
var hud: Control
var low := false
var rng := RandomNumberGenerator.new()


func open(p: String) -> void:
	pid = p
	lk = Fest.look(p)
	var voices = JSON.parse_string(FileAccess.get_file_as_string("res://data/festival_lines.json"))
	if voices is Dictionary:
		crowd = voices.get(Fest.kin(p), [])
	main = get_tree().current_scene
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	low = UISkin.small() or str(main.quality) == "low"
	rng.seed = hash(p + str(GameState.day / 30))
	beat = 60.0 / float(lk.bpm) * 2.0
	var ds := ["l", "r", "u", "d", "t"]
	var was := ""
	for i in STEPS:   # 앞 여덟은 좌우만, 뒤로 갈수록 여러 방향
		var pool: Array = ds.slice(0, 2) if i < 8 else (ds.slice(0, 4) if i < 16 else ds)
		var d: String = pool[rng.randi() % pool.size()]
		if d == was and rng.randf() < 0.6: d = pool[(pool.find(d) + 1) % pool.size()]
		was = d
		cues.append([(i + (0 if i % 8 != 7 else 0)) * beat, d, -1.0])
	main.cine("fest")
	main.cinema.director = _camera
	load("res://scripts/quiet.gd").hush(self, get_tree().root, true)
	set_meta("bgm", "")
	_build()
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var b := UISkin.button(L.t("FS_LEAVE"), "paper", Vector2(130, 52))
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -144
	b.offset_right = -14
	b.offset_top = 12
	b.offset_bottom = 64
	b.pressed.connect(_leave)
	add_child(b)


# ---------- 마당 ----------
func _paint(cull := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	if cull: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(s: SurfaceTool, m: Material, p := Vector3.ZERO) -> MeshInstance3D:
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	mi.position = p
	node.add_child(mi)
	return mi


func _st() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


func _build() -> void:
	node = Node3D.new()
	main.add_child(node)
	var pf: Node3D = main.port_root.get_node("PortFolk")
	node.global_position = pf.global_position + Vector3(0, 0, 3.4)
	folk = pf
	var cs: Array = (lk.c as Array).map(func(c): return Color(c))
	# 기둥 여덟과 기둥 사이에 늘어진 줄: 깃발 천 조각과 등불이 번갈아
	var wood := _st()
	var rope := _st()
	var cloth := _st()
	var R := 7.6
	var tops: Array = []
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a) * R * 1.25, 0, sin(a) * R * 0.92)
		Folk._lathe(wood, p, [[0.0, 0.15], [0.12, 0.13], [0.2, 0.075], [4.3, 0.06], [4.36, 0.11], [4.46, 0.10], [4.54, 0.02]], Color("6b4a30"), 8)
		tops.append(p + Vector3(0, 4.3, 0))
	for i in 8:
		var a: Vector3 = tops[i]
		var b: Vector3 = tops[(i + 1) % 8]
		var pts: Array = []
		for k in 13:
			var u := k / 12.0
			pts.append(a.lerp(b, u) - Vector3(0, sin(u * PI) * 0.75, 0))
		Folk._tube(rope, pts, 0.012, Color("7a6846"), 4)
		for k in range(1, 12):
			var p: Vector3 = pts[k]
			if k % 3 == 0: _lamp(p, (i * 4 + k / 3) / 34.0, cs[(k / 3) % cs.size()])
			else:   # 삼각 천
				var side := (b - a).normalized() * 0.17
				var out := Vector3(side.z, 0, -side.x).normalized() * 0.05 * sin(k * 2.1 + i)
				for v in [p - side, p + side, p + Vector3(0, -0.44, 0) + out]:
					cloth.set_color(cs[(k + i) % cs.size()])
					cloth.add_vertex(v)
	_mesh(wood, Folk.wood())
	_mesh(rope, _paint())
	_mesh(cloth, _paint(true))
	call("_mid_" + str(lk.mid), cs)
	for q in [[Vector3(-5.5, 3.4, 2.5), 0.25], [Vector3(5.5, 3.4, 2.5), 0.5], [Vector3(0, 3.6, -5.0), 0.75]]:
		var o := OmniLight3D.new()
		o.position = q[0]
		o.light_color = Color(1.0, 0.68, 0.36)
		o.omni_range = 13.0
		o.light_energy = 0.0
		node.add_child(o)
		lights.append([o, float(q[1])])


func _lamp(p: Vector3, when: float, tint: Color) -> void:
	var s := _st()
	var c := Color("fff0cc")
	var h := 0.0
	match str(lk.lamp):
		"ball":
			c = Color("ff4a2c")
			Folk._lathe(s, p, [[-0.10, 0.02], [-0.12, 0.09], [-0.18, 0.18], [-0.28, 0.23], [-0.38, 0.18], [-0.44, 0.09], [-0.46, 0.02]], c, 12)
			h = -0.46
		"silk":   # 청사초롱: 위 붉은 비단, 아래 푸른 비단
			Folk._lathe(s, p, [[-0.10, 0.02], [-0.11, 0.13], [-0.33, 0.14]], Color("ff5a44"), 10)
			Folk._lathe(s, p, [[-0.33, 0.14], [-0.52, 0.13], [-0.53, 0.02]], Color("4a7ae0"), 10)
			h = -0.53
		"paper":
			Folk._lathe(s, p, [[-0.10, 0.06], [-0.12, 0.13], [-0.22, 0.17], [-0.42, 0.17], [-0.52, 0.13], [-0.54, 0.06]], Color("ffe6b8"), 12)
			Folk._lathe(s, p, [[-0.285, 0.176], [-0.355, 0.176]], Color("e04830"), 12)
			h = -0.54
		"glass":
			c = tint.lerp(Color.WHITE, 0.35)
			Folk._lathe(s, p, [[-0.10, 0.03], [-0.16, 0.07], [-0.24, 0.13], [-0.34, 0.10], [-0.42, 0.03], [-0.45, 0.01]], c, 10)
			h = -0.45
		"bowl":
			c = Color("ffb84a")
			Folk._lathe(s, p, [[-0.18, 0.015], [-0.24, 0.05], [-0.31, 0.045], [-0.33, 0.01]], c, 8)
			h = -0.33
		_:
			c = Color("ffd890")
			Folk._lathe(s, p, [[-0.14, 0.09], [-0.36, 0.10]], c, 6)
			h = -0.36
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.42)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.6
	_mesh(s, m)
	lamps.append([m, when])
	var f := _st()   # 틀과 술
	match str(lk.lamp):
		"bowl": Folk._lathe(f, p, [[-0.33, 0.03], [-0.36, 0.11], [-0.41, 0.09], [-0.44, 0.02]], Color("9a6a2c"), 8)
		"tin":
			Folk._lathe(f, p, [[-0.02, 0.01], [-0.05, 0.05], [-0.14, 0.115], [-0.15, 0.09]], Color("4a4440"), 6)
			Folk._lathe(f, p, [[-0.36, 0.115], [-0.39, 0.115], [-0.40, 0.01]], Color("4a4440"), 6)
		_:
			Folk._lathe(f, p, [[-0.02, 0.02], [-0.08, 0.05], [-0.11, 0.10]], Color("3a2a1e"), 8)
			Folk._lathe(f, p, [[h, 0.02], [h - 0.05, 0.03], [h - 0.20, 0.018]], Color(lk.c[0]), 6)
	_mesh(f, _paint())


func _mid_drum(cs: Array) -> void:   # 낮은 단 위의 큰북
	var s := _st()
	for q in [[1.15, 0.0, 0.22], [0.95, 0.22, 0.42]]: Folk._slab(s, Vector3(-q[0], q[1], -q[0] * 0.8), Vector3(q[0], q[2], q[0] * 0.8), Color("8a5c38"))
	for x: float in [-0.52, 0.52]:
		Folk._tube(s, [Vector3(x, 0.42, 0.30), Vector3(x, 1.5, -0.02)], 0.05, Color("7a2a20"), 6)
		Folk._tube(s, [Vector3(x, 0.42, -0.34), Vector3(x, 1.5, -0.02)], 0.05, Color("7a2a20"), 6)
	_mesh(s, Folk.wood())
	var d := _st()
	Folk._lathe(d, Vector3.ZERO, [[-0.36, 0.40], [-0.28, 0.45], [0.0, 0.50], [0.28, 0.45], [0.36, 0.40]], cs[0], 22)
	for y: float in [-0.361, 0.361]: Folk._lathe(d, Vector3.ZERO, [[y, 0.40], [y, 0.005]] if y > 0 else [[y, 0.005], [y, 0.40]], Color("eadcbc"), 22)
	for y: float in [-0.29, 0.29]:
		for k in 18:
			var a := TAU * k / 18.0
			Folk._lathe(d, Vector3(cos(a) * 0.455, y, sin(a) * 0.455), [[-0.02, 0.0], [0.0, 0.022], [0.02, 0.0]], Color("d8b050"), 5)
	var mi := _mesh(d, _paint(true), Vector3(0, 1.22, -0.02))
	mi.rotation.x = PI * 0.5


func _mid_pole(cs: Array) -> void:   # 꽃 기둥과 색 띠
	var s := _st()
	Folk._lathe(s, Vector3.ZERO, [[0.0, 0.32], [0.18, 0.30], [0.22, 0.11], [5.4, 0.07], [5.5, 0.0]], Color("a07a50"), 10)
	for k in 26:   # 나선 띠
		var a := k * 0.62
		Folk._tube(s, [Vector3(cos(a) * 0.115, 0.4 + k * 0.19, sin(a) * 0.115), Vector3(cos(a + 0.62) * 0.11, 0.59 + k * 0.19, sin(a + 0.62) * 0.11)], 0.022, cs[0], 4)
	for w in [[4.75, 0.62], [3.95, 0.40]]:   # 잎과 꽃을 엮은 테
		for k in 30:
			var a := TAU * k / 30.0
			var q := Vector3(cos(a) * w[1], w[0] + sin(k * 2.4) * 0.03, sin(a) * w[1])
			Folk._lathe(s, q, [[-0.08, 0.0], [0.0, 0.085], [0.08, 0.0]], Color("4a7a3a") if k % 3 != 0 else [cs[0], Color("f2e2b0"), cs[2]][(k / 3) % 3], 6)
	_mesh(s, _paint())
	var r := _st()
	for k in 10:
		var a := TAU * k / 10.0
		var o := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-o.z, 0, o.x) * 0.045
		for i in 10:
			var u := i / 10.0
			var u2 := (i + 1) / 10.0
			var p0 := o * lerpf(0.62, 2.5, u) + Vector3(0, lerpf(4.7, 1.55, u) - sin(u * PI) * 0.30, 0)
			var p1 := o * lerpf(0.62, 2.5, u2) + Vector3(0, lerpf(4.7, 1.55, u2) - sin(u2 * PI) * 0.30, 0)
			for v in [p0 - t, p0 + t, p1 + t, p0 - t, p1 + t, p1 - t]:
				r.set_color(cs[k % cs.size()])
				r.add_vertex(v)
	_mesh(r, _paint(true))


func _mid_fire(_cs: Array) -> void:
	var s := _st()
	for k in 14:
		var a := TAU * k / 14.0
		Folk._lathe(s, Vector3(cos(a) * 0.92, 0, sin(a) * 0.92), [[0.0, 0.17], [0.12, 0.18], [0.2, 0.10], [0.22, 0.0]], Color("8a8072").darkened(0.12 * (k % 3)), 7, 0.12, k)
	for k in 7:
		var a := TAU * k / 7.0
		Folk._tube(s, [Vector3(cos(a) * 0.62, 0.04, sin(a) * 0.62), Vector3(cos(a + 0.5) * 0.08, 0.95, sin(a + 0.5) * 0.08)], 0.075, Color("4a3222"), 7)
	_mesh(s, _paint())
	var C = main.cinema
	C._puff(Vector3(0, 0.35, 0), 30, 0.8, Vector2(0.9, 2.0), Vector2(0.35, 0.95), [Color(1.0, 0.82, 0.40, 0.9), Color(1.0, 0.42, 0.10, 0.7), Color(0.4, 0.06, 0.02, 0.0)], true, 0.28, node)
	C._puff(Vector3(0, 0.8, 0), 14, 2.4, Vector2(1.0, 2.4), Vector2(0.03, 0.06), [Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.5, 0.15, 1.0), Color(1.0, 0.2, 0.05, 0.0)], true, 0.4, node)
	var o := OmniLight3D.new()
	o.position = Vector3(0, 1.1, 0)
	o.light_color = Color(1.0, 0.55, 0.22)
	o.light_energy = 3.0
	o.omni_range = 9.0
	node.add_child(o)


func _mid_rose(cs: Array) -> void:   # 소원 천을 매단 장미나무
	var s := _st()
	Folk._lathe(s, Vector3.ZERO, [[0.0, 0.85], [0.35, 0.80], [0.36, 0.0]], Color("b8a888"), 16)
	var tips: Array = []
	for k in 9:
		var a := TAU * k / 9.0 + 0.3
		var o := Vector3(cos(a), 0, sin(a))
		var tip := o * (0.75 + 0.2 * (k % 3)) + Vector3(0, 2.0 + 0.45 * (k % 3), 0)
		Folk._tube(s, [Vector3(0, 0.34, 0) + o * 0.05, o * 0.18 + Vector3(0, 1.1, 0), tip], 0.04, Color("5a4028"), 6)
		tips.append(tip)
	for t in tips:
		for k in 16:
			var p: Vector3 = t + Vector3(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.5, 0.25), rng.randf_range(-0.42, 0.42))
			Folk._lathe(s, p, [[-0.09, 0.0], [-0.02, 0.12], [0.07, 0.0]], Color("3f6a34").lightened(rng.randf() * 0.15), 5)
			if k % 4 == 0: Folk._lathe(s, p + Vector3(0, 0.05, 0), [[-0.06, 0.0], [0.0, 0.075], [0.05, 0.05], [0.06, 0.0]], Color("d8486a"), 7)
	_mesh(s, _paint())
	var r := _st()
	for t in tips:
		for k in 3:
			var p: Vector3 = t + Vector3(rng.randf_range(-0.4, 0.4), -0.35, rng.randf_range(-0.4, 0.4))
			for v in [p, p + Vector3(0.07, 0, 0), p + Vector3(0.09, -0.42, 0.04), p, p + Vector3(0.09, -0.42, 0.04), p + Vector3(0.02, -0.42, 0.04)]:
				r.set_color(cs[k % cs.size()])
				r.add_vertex(v)
	_mesh(r, _paint(true))


func _mid_carpet(cs: Array) -> void:   # 꽃잎으로 그린 둥근 그림과 놋 등잔
	var s := _st()
	var pal := [Color("f6f0e0"), cs[2], cs[0], cs[1], Color("7a2a6a"), cs[2], Color("4a8a3a")]
	for r in 14:
		var rad := 0.12 + r * 0.115
		var n := int(TAU * rad / 0.10)
		for k in n:
			var a := TAU * k / n
			var petal := int(a / TAU * 8.0 + (0.5 if r % 4 < 2 else 0.0)) % 2
			var c: Color = pal[(r / 2 + petal) % pal.size()]
			Folk._lathe(s, Vector3(cos(a) * rad, 0.012, sin(a) * rad), [[0.0, 0.055], [0.03, 0.035], [0.035, 0.0]], c.lightened(rng.randf() * 0.12), 5)
	Folk._lathe(s, Vector3.ZERO, [[0.0, 0.22], [0.05, 0.20], [0.09, 0.05], [0.62, 0.04], [0.66, 0.16], [0.70, 0.17], [0.72, 0.0]], Color("b88a34"), 14)
	_mesh(s, _paint())
	for k in 5:
		var a := TAU * k / 5.0
		_lamp(Vector3(cos(a) * 0.12, 1.08, sin(a) * 0.12), 0.0, cs[0])


func _mid_palm(cs: Array) -> void:   # 야자 잎 문과 북 셋
	var s := _st()
	for m: float in [-1.0, 1.0]:
		var pts: Array = []
		for k in 11:
			var u := k / 10.0
			pts.append(Vector3(m * 1.35 * cos(u * PI * 0.5), sin(u * PI * 0.5) * 2.7, -0.6))
		Folk._tube(s, pts, 0.055, Color("7a5a34"), 6)
		for k in range(1, 11):
			var p: Vector3 = pts[k]
			for z: float in [-1.0, 1.0]: Folk._tube(s, [p, p + Vector3(m * 0.30, 0.14, 0.12 * z), p + Vector3(m * 0.55, -0.12, 0.2 * z)], 0.028, Color("5a8a3a").darkened(0.08 * (k % 3)), 4)
	for q in [[-0.62, 0.62, 0.26], [0.0, 0.86, 0.30], [0.64, 0.50, 0.24]]:
		var h: float = q[1]
		var r: float = q[2]
		Folk._lathe(s, Vector3(q[0], 0, 0.1), [[0.0, r * 0.7], [h * 0.4, r * 0.62], [h * 0.75, r], [h, r]], Color("8a4a2a"), 14)
		Folk._lathe(s, Vector3(q[0], 0, 0.1), [[h, r], [h + 0.015, r * 0.96], [h + 0.02, 0.0]], Color("e8d8b0"), 14)
		Folk._lathe(s, Vector3(q[0], 0, 0.1), [[h * 0.78, r + 0.012], [h * 0.88, r + 0.012]], cs[2], 14)
	_mesh(s, _paint(true))


func _mid_marigold(_cs: Array) -> void:   # 주황 꽃길과 향 그릇
	var s := _st()
	for i in 520:
		var u := rng.randf_range(-2.0, 2.0)
		var w := 0.34 + 0.08 * sin(u * 3.0)
		var cross := i % 2 == 0
		var p := Vector3(u, 0.01, rng.randf_range(-w, w)) if cross else Vector3(rng.randf_range(-w, w), 0.01, u)
		Folk._lathe(s, p, [[0.0, 0.05], [0.035, 0.055], [0.06, 0.02], [0.062, 0.0]], Color("ee8a1a").lerp(Color("f6c03a"), rng.randf()), 6)
	Folk._lathe(s, Vector3.ZERO, [[0.0, 0.30], [0.06, 0.22], [0.22, 0.13], [0.42, 0.30], [0.56, 0.36], [0.58, 0.31], [0.50, 0.0]], Color("a85a34"), 16)
	for k in 3:
		var a := TAU * k / 3.0
		Folk._lathe(s, Vector3(cos(a) * 0.29, 0.36, sin(a) * 0.29), [[-0.05, 0.0], [0.0, 0.05], [0.05, 0.0]], Color("2a8a7a"), 6)
	_mesh(s, _paint())
	main.cinema._puff(Vector3(0, 0.6, 0), 14, 3.2, Vector2(0.4, 0.8), Vector2(0.3, 0.8), [Color(0.9, 0.88, 0.84, 0.0), Color(0.86, 0.84, 0.82, 0.22), Color(0.8, 0.8, 0.8, 0.0)], false, 0.08, node)


# ---------- 춤추는 사람들 ----------
func _join() -> void:
	var want := mini(int(round(lerpf(4.0, 7.0 if low else 12.0, joy))), 7 if low else 12)
	if ring.size() >= want: return
	var i := ring.size()
	var m: Node3D = Human.new()
	node.add_child(m)
	if i == 0:
		var l: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))
		if l.is_empty(): l = Human.for_nation(GameState.nation_id)
		l = l.duplicate(true)
		l.arms = ""
		m.build(l)
		me = m
	else: m.build(folk.look(i + 20, "talk"))
	var slot: float = [0.0, 0.5, 0.25, 0.75, 0.125, 0.625, 0.375, 0.875, 0.0625, 0.5625, 0.3125, 0.8125][i]
	ring.append([m, slot])
	m.alive(Callable(), true)
	m.play(str(lk.dance), 0.2)
	if m.body and "speed" in m.body and not m.body.job.is_empty(): m.body.speed = float(m.body.job.len) / (beat * maxf(1.0, round(float(m.body.job.len) / beat)))
	_seat(ring[-1])


func _seat(q: Array) -> void:
	var a: float = TAU * float(q[1]) + turn + PI * 0.5
	var r := 2.75 if lk.mid != "pole" else 2.9
	q[0].position = Vector3(cos(a) * r, 0, sin(a) * r)
	q[0].rotation.y = atan2(-cos(a), -sin(a)) + (0.5 if lk.dance == "dance_ring" else 0.0)


func _camera(_d: float) -> void:
	var cam: Camera3D = main.cam
	var t: float = main.cinema.t
	var a := PI * 0.5 + sin(t * 0.11) * 0.34
	var r := 8.2 - 0.9 * smoothstep(0.0, 6.0, t)
	cam.global_position = node.global_position + Vector3(cos(a) * r, 2.5 + 0.25 * sin(t * 0.17), sin(a) * r)
	cam.look_at(node.global_position + Vector3(0, 1.55 - (0.3 if low else 0.0), 0), Vector3.UP)
	cam.fov = 47.0


func _process(d: float) -> void:
	if over: return
	clock += d
	flash = maxf(0.0, flash - d * 2.5)
	word_t -= d
	_join()
	turn -= d * 0.16 * (1.0 if ring.size() > 0 else 0.0)
	for q in ring: _seat(q)
	for l in lamps: l[0].emission_energy_multiplier = lerpf(l[0].emission_energy_multiplier, (2.1 + flash * 1.2) if joy >= float(l[1]) else 0.12, 1.0 - exp(-d * 4.0))
	for l in lights: l[0].light_energy = lerpf(l[0].light_energy, (2.6 + flash) if joy >= float(l[1]) else 0.0, 1.0 - exp(-d * 2.0))
	# 북: 한 걸음을 여덟로 나눈 장단. x 큰북 · o 작은북
	var n := floori(clock / (beat * 0.5))
	if n != tick:
		tick = n
		var pat: String = lk.beat
		var ch := pat[posmod(n, pat.length())]
		if ch == "x": Sfx.play("drum", -4.0)
		elif ch == "o": Sfx.play("drum_hi", -9.0, 1.0 + 0.06 * (n % 3))
	if at < cues.size() and clock > float(cues[at][0]) + 0.30: _judge(0.0)
	if at >= cues.size() and clock > float(cues[-1][0]) + beat * 1.5: _end()
	hud.queue_redraw()


func _judge(q: float) -> void:
	cues[at][2] = q
	at += 1
	joy = clampf(joy + (0.045 if q > 0.9 else (0.028 if q > 0.0 else -0.03)), 0.08, 1.0)
	if q > 0.0:
		good += 1
		flash = 1.0
		Sfx.play("clap", -8.0 if q > 0.9 else -13.0, randf_range(0.95, 1.08))
	word = "FS_GREAT" if q > 0.9 else ("FS_GOOD" if q > 0.0 else "FS_MISS")
	word_t = 0.6


func _swipe(dir: String) -> void:
	if at >= cues.size() or over: return
	var off := absf(clock - float(cues[at][0]))
	if off > 0.34: return   # 너무 이르면 아직 세지 않는다
	_judge((1.0 if off < 0.14 else 0.6) if dir == str(cues[at][1]) else 0.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: from = e.position
		elif from != Vector2.INF:
			var v: Vector2 = e.position - from
			from = Vector2.INF
			if v.length() < 24.0: _swipe("t")
		accept_event()
	elif e is InputEventMouseMotion and from != Vector2.INF:   # 손을 떼지 않아도 충분히 쓸면 바로 센다
		var v: Vector2 = e.position - from
		if v.length() > 46.0:
			from = Vector2.INF
			_swipe(("r" if v.x > 0 else "l") if absf(v.x) > absf(v.y) else ("d" if v.y > 0 else "u"))
		accept_event()


func _unhandled_input(e: InputEvent) -> void:
	for q in [["ui_left", "l"], ["ui_right", "r"], ["ui_up", "u"], ["ui_down", "d"], ["ui_accept", "t"]]:
		if e.is_action_pressed(q[0]):
			_swipe(q[1])
			get_viewport().set_input_as_handled()
			return


# ---------- 화면 ----------
func _arrow(c: Vector2, r: float, d: String, col: Color) -> void:
	if d == "t":
		hud.draw_circle(c, r * 0.36, col)
		return
	var v: Vector2 = DIR[d]
	var n := Vector2(-v.y, v.x)
	hud.draw_colored_polygon(PackedVector2Array([c + v * r * 0.62, c + n * r * 0.52, c + n * r * 0.20, c + n * r * 0.20 - v * r * 0.55, c - n * r * 0.20 - v * r * 0.55, c - n * r * 0.20, c - n * r * 0.52]), col)


func _draw_hud() -> void:
	var f: Font = get_theme_default_font()
	var s := hud.size
	var nar := UISkin.small()
	var y := s.y - (62.0 if nar else 96.0)
	var r := 34.0 if nar else 50.0
	var hit := Vector2(s.x * 0.5, y)
	# 길: 오른쪽에서 흘러와 가운데 고리에서 맞춘다
	hud.draw_rect(Rect2(s.x * 0.18, y - r * 0.92, s.x * 0.64, r * 1.84), Color(0.07, 0.05, 0.04, 0.55))
	hud.draw_line(Vector2(s.x * 0.18, y - r * 0.92), Vector2(s.x * 0.82, y - r * 0.92), Color(0.85, 0.66, 0.32, 0.8), 2.0)
	hud.draw_line(Vector2(s.x * 0.18, y + r * 0.92), Vector2(s.x * 0.82, y + r * 0.92), Color(0.85, 0.66, 0.32, 0.8), 2.0)
	for i in range(maxi(0, at - 2), mini(cues.size(), at + 5)):
		var q: Array = cues[i]
		var x := hit.x + (float(q[0]) - clock) / (beat * 3.0) * s.x * 0.32
		if x > s.x * 0.80 or x < s.x * 0.20: continue
		var done: bool = float(q[2]) >= 0.0
		var col := Color(0.96, 0.84, 0.52) if not done else (Color(0.55, 0.85, 0.45) if float(q[2]) > 0.0 else Color(0.55, 0.42, 0.38))
		col.a = 0.45 if done else 1.0
		_arrow(Vector2(x, y), r * (1.0 if i == at else 0.78), str(q[1]), col)
	hud.draw_arc(hit, r * (1.0 + flash * 0.14), 0, TAU, 48, Color(1.0, 0.86, 0.5), 4.0 + flash * 3.0, true)
	# 흥 막대
	var w := s.x * 0.30
	var gx := Rect2(16, 18, w, 14)
	hud.draw_rect(gx.grow(2), Color(0.07, 0.05, 0.04, 0.7))
	hud.draw_rect(Rect2(gx.position, Vector2(w * joy, 14)), Color(0.95, 0.62, 0.22))
	var fs := 17 if nar else 22
	_text(f, Vector2(16, 18 + 14 + fs + 6), Fest.title(pid, Fest.today(pid)) if not Fest.today(pid).is_empty() else L.t("FS_HEAD"), fs)
	# 네 걸음마다 구경꾼 한마디. 판정과 독립적으로 표시한다.
	if clock >= 0.0 and not crowd.is_empty():
		var idx := mini(floori(clock / (beat * 4.0)), crowd.size() - 1)
		var msg: String = L.t(str(crowd[idx]))
		var width := f.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(s.x * 0.5, s.y * 0.30)
		hud.draw_rect(Rect2(pos.x - width * 0.5 - 12, pos.y - fs - 5, width + 24, fs + 14), Color(0.09, 0.06, 0.04, 0.85))
		_center(f, pos.y, msg, fs)
	if clock < 0.0: _center(f, s.y * 0.26, L.t("FS_HOW"), fs + 3)
	elif word_t > 0.0: _center(f, y - r * 1.35, L.t(word), fs + 7, Color(1, 0.9, 0.55) if word != "FS_MISS" else Color(0.86, 0.80, 0.74))


func _text(f: Font, p: Vector2, t: String, fs: int, c := Color(1, 0.95, 0.82)) -> void:
	hud.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.08, 0.05, 0.03, 0.9))
	hud.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _center(f: Font, y: float, t: String, fs: int, c := Color(1, 0.95, 0.82)) -> void:
	_text(f, Vector2((hud.size.x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5, y), t, fs, c)


func _end() -> void:
	if over: return
	over = true
	var first := Fest.stamp(pid, joy)
	hud.visible = false
	for q in ring: q[0].play("clap" if q[0].anim.has_animation("clap") or q[0].body.book().has("clap") else "wave", 0.3)
	Sfx.play("win", -8.0)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UISkin.card(UISkin.small()))
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	for q in [[L.t("FS_END_A" if joy > 0.75 else ("FS_END_B" if joy > 0.4 else "FS_END_C")), 24], [L.t("FS_STAMP" if first else "FS_AGAIN", {"n": Fest.stamps().size(), "nation": GameState.nation_name(Fest.kin(pid))}), 18]]:
		var l := Label.new()
		l.text = q[0]
		l.add_theme_font_size_override("font_size", int(q[1]) - (4 if UISkin.small() else 0))
		l.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var b := UISkin.button(L.t("CLOSE"), "gold", Vector2(200, 54))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_leave)
	v.add_child(b)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 22)


func _leave() -> void:
	over = true
	finished.emit([])
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(node): node.queue_free()
	if is_instance_valid(main) and main.cinema: main.cine("")
