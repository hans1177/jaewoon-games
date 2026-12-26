extends Node3D
## 해전 무대의 배경: 그 바다의 지형(data/landforms.json)으로 섬·암초를 짓고, 날씨·시각에 맞춰 비·번개·안개·갈매기·먼 상선을 띄운다. 화면만 만든다.
const Land = preload("res://scripts/port_land.gd")
const Explore = preload("res://scripts/explore_scene.gd")
const Feel = preload("res://scripts/ship_feel.gd")
var main: Node3D
var kind := "battle"
var low := false
var solids: Array = []       # [자리, 반지름] — 배가 뚫고 지나가지 않게 화면이 밀어낸다
var rng := RandomNumberGenerator.new()
var nz := FastNoiseLite.new()
var rain: CPUParticles3D
var far: Array = []
var bolt: MeshInstance3D
var next_bolt := 3.0
var bolt_t := 0.0
var sun0 := 1.0
var t := 0.0


## 그날 그 바다의 하늘: 날씨가 궂으면 그대로, 맑으면 때(낮·노을·달밤)를 섞는다
static func look(day: int, pid: String) -> String:
	var w := str(load("res://scripts/voyage.gd").weather(day, pid).id)
	if w == "storm": return "battle_storm"
	if w == "rain": return "battle_rain"
	if w == "calm" and hash(pid + str(day)) % 2 == 0: return "battle_fog"   # 바람 없는 날엔 해무
	return ["battle", "battle", "battle_dusk", "battle", "battle_night"][absi(hash(pid + str(day))) % 5]


func build(m: Node3D, k: String, center: Vector3, pid: String) -> void:
	main = m
	kind = k
	low = main.quality == "low"
	rng.seed = hash(pid)
	nz.seed = rng.randi() % 9999
	nz.frequency = 0.012
	nz.fractal_octaves = 4
	position = Vector3(center.x, 0, center.z)
	var sp := Land.spec(pid)
	var mat := Land.terrain_mat(sp)
	var n := 3 if low else 5
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * i / n + rng.randf_range(-0.35, 0.35)
		var r := rng.randf_range(38, 92)
		_island(sp, mat, Vector3(cos(a), 0, sin(a)) * rng.randf_range(250.0 + r, 430.0), r)
	for i in (5 if low else 9):   # 암초: 가까운 바다에 드문드문
		var a := rng.randf() * TAU
		_reef(sp, mat, Vector3(cos(a), 0, sin(a)) * rng.randf_range(125, 235))
	if kind in ["battle", "battle_dusk", "battle_fog"]:
		_gulls()
	for i in 2:   # 싸움을 보고 달아나는 상선
		var h := Node3D.new()
		add_child(h)
		var s: Node3D = (load(Feel.model(["cog", "caravel", "carrack", "dhow"][rng.randi() % 4])) as PackedScene).instantiate()
		h.add_child(s)
		main._fix_roblox_colors(s)
		var bb: AABB = main._aabb(s)
		s.scale = Vector3.ONE * (30.0 / maxf(0.01, maxf(bb.size.x, bb.size.z)))
		s.rotation_degrees.y = 90.0 if bb.size.x > bb.size.z else 0.0
		s.position.y = -bb.position.y * s.scale.x - 2.2
		var a := rng.randf() * TAU
		h.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(210, 270)
		h.rotation.y = atan2(-cos(a), -sin(a))
		far.append(h)
	if kind in ["battle_rain", "battle_storm"]:
		_rain()
	sun0 = main.local_sun.light_energy


func _h(sp: Dictionary, x: float, z: float, r: float) -> float:
	var d := Vector2(x, z).length()
	var ang := atan2(z, x)
	var edge := r * (0.82 + 0.22 * nz.get_noise_2d(cos(ang) * 60.0, sin(ang) * 60.0 + r))   # 울퉁불퉁한 해안선
	var q := 1.0 - d / edge
	if q <= 0.0:
		return q * r * 0.25
	var n := nz.get_noise_2d(x * 1.6, z * 1.6)
	var n2 := absf(nz.get_noise_2d(x * 3.6 + 40.0, z * 3.6))
	var h := 0.0
	match str(sp.form):
		"alps", "fjord": h = pow(q, 0.72) * r * (0.78 + 0.55 * n) - n2 * r * 0.16
		"volcano": h = r * 0.95 * pow(q, 1.55) - smoothstep(0.86, 1.0, q) * r * 0.20 + n2 * 3.0
		"karst": h = smoothstep(0.10, 0.30, n2 + 0.10 * n) * r * (0.45 + 0.75 * absf(nz.get_noise_2d(x * 1.1 + 9.0, z * 1.1))) * smoothstep(0.0, 0.10, q)   # 물에서 솟은 기암 기둥
		"mesa", "table": h = smoothstep(0.0, 0.20, q + n * 0.08) * r * 0.42 + n * 2.0
		"ridge": h = pow(q, 0.9) * r * (0.46 + 0.5 * n) + n2 * 2.0
		"dune": h = q * r * 0.16 + n2 * 4.0
		"flat": h = q * r * 0.10 + n * 1.5
		_: h = pow(q, 0.9) * r * (0.28 + 0.30 * n)
	if sp.coast in ["cliff", "chalk", "rocky"]:   # 바다에서 곧장 선 벼랑
		h += smoothstep(0.0, 0.07, q) * (9.0 if sp.coast != "rocky" else 4.0) * (1.0 + n)
	return maxf(h, q * 6.0)


func _island(sp: Dictionary, mat: Material, at: Vector3, r: float) -> void:
	var na := 40 if low else 84
	var nr := 14 if low else 30
	var veg: Dictionary = Land.VEG[sp.veg]
	var g0 := Color(veg.ground[0])
	var g1 := Color(veg.ground[1])
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nr + 1:
		for i in na + 1:
			var a := TAU * (i % na) / na
			var d := r * 1.12 * pow(float(j) / nr, 0.85)
			var x := cos(a) * d
			var z := sin(a) * d
			var c := g0.lerp(g1, clampf(nz.get_noise_2d(x * 4.0, z * 4.0) + 0.5, 0, 1)).darkened(0.12)
			c.a = 0.0
			s.set_color(c)
			s.add_vertex(Vector3(x, _h(sp, x, z, r), z))
	for j in nr:
		for i in na:
			var a := j * (na + 1) + i
			for k in [a, a + 1, a + na + 1, a + 1, a + na + 2, a + na + 1]:
				s.add_index(k)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	solids.append([at, r * 0.95])
	_surf(at, r * 0.98)
	# 나무: 가파르지 않은 데만
	var dense: float = clampf(float(veg.dense), 0.2, 1.4)
	var picks: Array = []
	for e in veg.trees:
		for q in int(e[1]):
			picks.append(str(e[0]))
	var by := {}
	for i in int((46 if low else 170) * dense * r / 60.0):
		var a := rng.randf() * TAU
		var d := r * sqrt(rng.randf()) * 0.86
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = _h(sp, p.x, p.z, r)
		var slope := absf(_h(sp, p.x + 1.5, p.z, r) - p.y) + absf(_h(sp, p.x, p.z + 1.5, r) - p.y)
		if p.y < 2.2 or slope > 2.6 or p.y > r * 0.72:
			continue
		var k: String = picks[rng.randi() % picks.size()]
		if not by.has(k): by[k] = []
		by[k].append(at + p)
	for k in by:
		var kind_ := "oak" if k == "round" else str(k)
		if Explore.PHOTO.has(k) and ResourceLoader.exists("res://assets/wild/tree_%s.webp" % Explore.PHOTO[k][0][0]):
			var f: Array = Explore.PHOTO[k][0]
			Explore.photo_put(self, f[0], by[k], f[1], f[2], f[3], rng)
		else:
			var lm := ShaderMaterial.new()
			lm.shader = load("res://shaders/foliage.gdshader")
			lm.set_shader_parameter("leaves", load("res://assets/env/leaves.png"))
			var xf: Array = []
			var tint: Array = []
			for p: Vector3 in by[k]:
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.0, 1.7)), p))
				var t_ := rng.randf_range(0.7, 1.0)
				tint.append(Color(t_, t_, t_ * 0.9))
			Land.multi(self, Land.tree(kind_, rng), xf, tint, lm, false)


## 암초: 물 위로 솟은 바위 몇 개와 부서지는 흰 파도
func _reef(sp: Dictionary, mat: Material, at: Vector3) -> void:
	var tall: bool = sp.form == "karst"
	for i in rng.randi_range(2, 4):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n3 := FastNoiseLite.new()
		n3.seed = rng.randi() % 9999
		n3.frequency = 0.7
		var n := 16
		for j in 11:
			for k in n + 1:
				var a := TAU * (k % n) / n
				var ph := lerpf(-0.6, PI * 0.5, j / 10.0)
				var d := Vector3(cos(a) * cos(ph), sin(ph), sin(a) * cos(ph))
				var r := 1.0 + n3.get_noise_3dv(d * 1.6) * 0.6 + absf(n3.get_noise_3dv(d * 5.0)) * 0.25
				s.set_color(Color("50584a") * Color(1, 1, 1, 0))
				s.add_vertex(d * r)
		for j in 10:
			for k in n:
				var a := j * (n + 1) + k
				for q in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
					s.add_index(q)
		s.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = s.commit()
		mi.material_override = mat
		var k2 := rng.randf_range(1.8, 5.0)
		mi.scale = Vector3(k2, k2 * (rng.randf_range(2.2, 3.6) if tall else rng.randf_range(0.7, 1.4)), k2)
		mi.position = at + Vector3(rng.randf_range(-7, 7), -0.8, rng.randf_range(-7, 7))
		mi.rotation.y = rng.randf() * TAU
		add_child(mi)
	solids.append([at, 11.0])
	_surf(at, 11.0)


## 바위·해안에 부서지는 흰 파도 띠
func _surf(at: Vector3, r: float) -> void:
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2) * r * 1.35
	q.subdivide_width = 1
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surf.gdshader")
	m.set_shader_parameter("inner", 1.0 / 1.35 * 0.86)
	n.mesh = q
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at + Vector3(0, 0.7, 0)
	add_child(n)


func _gulls() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/gull.gdshader")
	var xf: Array = []
	var tint: Array = []
	for i in 8 if low else 20:
		xf.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(1.4, 2.1)), Vector3(rng.randf_range(-90, 90), rng.randf_range(14, 34), rng.randf_range(-90, 90))))
		tint.append(Color.WHITE)
	Land.multi(self, load("res://scripts/wild_life.gd")._bird(), xf, tint, m, false)


func _rain() -> void:
	rain = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 1.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.86, 0.94, 0.34)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	rain.mesh = q
	rain.amount = 260 if low else 900
	rain.lifetime = 0.9
	rain.preprocess = 0.9
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(34, 1, 34)
	rain.direction = Vector3(0.22, -1, 0.1)
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 34.0
	rain.initial_velocity_max = 42.0
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


## 번개: 수평선 구름에서 꺾여 내려오는 줄기. 한 번에 하나, 화면 전체가 하얘지지 않게 빛만 잠깐
func _strike() -> void:
	bolt_t = 0.34
	var a := rng.randf() * TAU
	var at := Vector3(cos(a), 0, sin(a)) * 420.0
	if bolt:
		bolt.queue_free()
	var im := ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.86, 0.92, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, m)
	var side := Vector3(-sin(a), 0, cos(a))
	var todo: Array = [[at + Vector3(0, 190, 0), 1.7, 11]]
	while not todo.is_empty():
		var b: Array = todo.pop_back()
		var p: Vector3 = b[0]
		for i in int(b[2]):
			var q: Vector3 = p + side * rng.randf_range(-15, 15) + Vector3(0, -rng.randf_range(11, 22), 0)
			var w: Vector3 = side * float(b[1])
			for v in [p - w, p + w, q + w * 0.85, p - w, q + w * 0.85, q - w * 0.85]:
				im.surface_add_vertex(v)
			if b[1] > 1.0 and rng.randf() < 0.28 and todo.size() < 4:
				todo.append([q, float(b[1]) * 0.45, 4])
			p = q
			if p.y < 0.0:
				break
	im.surface_end()
	bolt = MeshInstance3D.new()
	bolt.mesh = im
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt)
	get_tree().create_timer(0.9).timeout.connect(func(): Sfx.play("shot", -7.0, 0.28))


## 배가 섬·암초에 닿으면 밀어낼 만큼
func push(p: Vector3, r: float) -> Vector3:
	for s in solids:
		var d := Vector3(p.x - position.x - s[0].x, 0, p.z - position.z - s[0].z)
		var need: float = float(s[1]) + r
		if d.length() < need:
			return d.normalized() * (need - d.length())
	return Vector3.ZERO


func _process(d: float) -> void:
	t += d
	var cam := get_viewport().get_camera_3d()
	if rain and cam:
		rain.global_position = cam.global_position + Vector3(0, 20, 0) - cam.global_basis.z * 24.0
	for h in far:
		h.position -= h.global_basis.z * d * 2.4
		h.position.y = float(main._wave_height(Vector2(h.global_position.x, h.global_position.z), Time.get_ticks_msec() / 1000.0).h)
		h.rotation.z = sin(t * 0.8 + h.position.x) * 0.05
	if kind == "battle_storm":
		next_bolt -= d
		if next_bolt <= 0.0:
			next_bolt = rng.randf_range(7.0, 14.0)
			_strike()
	if bolt_t > 0.0:
		bolt_t -= d
		main.local_sun.light_energy = sun0 + 1.5 * maxf(0.0, bolt_t / 0.34) * (0.6 + 0.4 * sin(bolt_t * 70.0))
		bolt.visible = bolt_t > 0.0 and fmod(bolt_t, 0.11) > 0.03
		if bolt_t <= 0.0:
			main.local_sun.light_energy = sun0
