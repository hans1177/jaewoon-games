extends Node3D
## 해전 무대의 배경: 그 바다의 지형(data/landforms.json)으로 섬·암초를 짓고, 날씨·시각에 맞춰 비·번개·안개·갈매기·먼 상선을 띄운다. 화면만 만든다.
const Land = preload("res://scripts/port_land.gd")
const Explore = preload("res://scripts/explore_scene.gd")
const Feel = preload("res://scripts/ship_feel.gd")
var main: Node3D
var kind := "battle"
var front := 0.0             # 적이 있는 쪽(라디안). 의뢰 소품은 이쪽 시야에 놓는다
var low := false
var solids: Array = []       # [자리, 반지름] — 배가 뚫고 지나가지 않게 화면이 밀어낸다
var rng := RandomNumberGenerator.new()
var nz := FastNoiseLite.new()
var rain: CPUParticles3D
var far: Array = []
var bobs: Array = []         # 물결에 흔들리는 것 [노드, 박자, 물 위 높이]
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


## 퀘스트에 맞는 무대: 진행 중인 해전 의뢰의 글(이름·사연·결말)에서 단서를 읽는다. 돌려주는 값 {look, props, quest}
const CLUES := [["fog", "안개|해무|유령"], ["storm", "폭풍|태풍|비바람|벼락"], ["night", "밤|달빛|야음|어둠"], ["convoy", "상선|호송|호위|선단|수송"], ["burn", "불타|불길|약탈|습격|화공"], ["port", "항구|부두|봉쇄|포구|성벽|요새"], ["ice", "얼음|빙하|빙산"], ["reef", "암초|여울|모래톱|해협"], ["wreck", "난파|잔해|침몰|잃은|실종"]]

static func quest_stage() -> Dictionary:
	for row in GameState.quest_board():
		var q: Dictionary = row.q
		if row.ready or not str(q.kind) in ["win", "war_clear", "sea_boss"]:
			continue
		var out := stage_of(" ".join([str(q.get("name", "")), str(q.get("hook", "")), str(q.get("ending", ""))]))
		if row.active or not out.props.is_empty() or out.look != "":
			out["quest"] = q
			return out
	return {"look": "", "props": [], "quest": {}}

static func stage_of(text: String) -> Dictionary:
	var out := {"look": "", "props": [], "quest": {}}
	for c in CLUES:
		var re := RegEx.create_from_string(c[1])
		if re.search(text):
			if c[0] in ["fog", "storm", "night"]:
				if out.look == "": out.look = "battle_" + c[0]
			else:
				out.props.append(c[0])
	return out


func build(m: Node3D, k: String, center: Vector3, pid: String, props: Array = []) -> void:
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
		if "port" in props and sin(a) < 0.35:   # 항구 앞바다: 진짜 항구가 원경이라 그쪽엔 섬을 두지 않는다
			continue
		_island(sp, mat, Vector3(cos(a), 0, sin(a)) * rng.randf_range(250.0 + r, 430.0), r)
	var reefs := (5 if low else 9) + (8 if "reef" in props else 0)
	for i in reefs:   # 중경 암초
		var a := rng.randf() * TAU
		_reef(sp, mat, Vector3(cos(a), 0, sin(a)) * rng.randf_range(78 if "reef" in props else 120, 230))
	for p in props:
		match p:
			"convoy": _convoy()
			"burn": _burning()
			"ice": _ice()
	_flotsam(26 if "wreck" in props else 9)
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
	for b in bobs:
		var n: Node3D = b[0]
		n.position.y = float(main._wave_height(Vector2(n.global_position.x, n.global_position.z), Time.get_ticks_msec() / 1000.0).h) + float(b[2])
		n.rotation.x = 0.12 * sin(t * 1.1 + float(b[1]))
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


# ---------- 의뢰에 맞춘 중경 ----------
func _ship(id: String, at: Vector3, yaw: float, ln: float) -> Node3D:
	var h := Node3D.new()
	add_child(h)
	var s: Node3D = (load(Feel.model(id)) as PackedScene).instantiate()
	h.add_child(s)
	main._fix_roblox_colors(s)
	var bb: AABB = main._aabb(s)
	s.scale = Vector3.ONE * (ln / maxf(0.01, maxf(bb.size.x, bb.size.z)))
	s.rotation_degrees.y = 90.0 if bb.size.x > bb.size.z else 0.0
	s.position.y = -bb.position.y * s.scale.x - minf(bb.size.y * s.scale.x * 0.18, ln * 0.075)
	h.position = at
	h.rotation.y = yaw
	return h


## 지켜야 할 상선 무리: 가까운 중경을 나란히 지나간다
func _convoy() -> void:
	var a := front - 0.85
	for i in 3:
		var at := Vector3(cos(a), 0, sin(a)) * 135.0 + Vector3(-sin(a), 0, cos(a)) * (i - 1) * 46.0
		var h := _ship(["cog", "carrack", "cog"][i], at, atan2(sin(a), -cos(a)), rng.randf_range(26, 34))
		load("res://scripts/ship_paint.gd").skin(h)
		far.append(h)
		solids.append([at, 9.0])


## 당한 배: 기운 채 불타며 검은 연기를 올린다
func _burning() -> void:
	var a := front - 0.02
	var at := Vector3(cos(a), 0, sin(a)) * 118.0
	var h := _ship("caravel", at, rng.randf() * TAU, 30.0)
	load("res://scripts/ship_paint.gd").skin(h, 1.0, Color(0.30, 0.22, 0.18))
	h.rotation.z = 0.34
	h.rotation.x = -0.12
	h.position.y = -1.6
	solids.append([at, 14.0])
	var c: Node3D = main.cinema
	c._puff(Vector3(0, 3, 4), 40, 1.1, Vector2(4, 8), Vector2(2.2, 4.8), [Color(1.0, 0.86, 0.42, 0.95), Color(1.0, 0.42, 0.10, 0.75), Color(0.35, 0.05, 0.02, 0.0)], true, 2.4, h)
	c._puff(Vector3(0, 9, 0), 46, 7.5, Vector2(6, 10), Vector2(7, 16), [Color(0.30, 0.12, 0.06, 0.0), Color(0.09, 0.075, 0.075, 0.62), Color(0.04, 0.04, 0.05, 0.0)], false, 3.5, h)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.light_energy = 6.0
	l.omni_range = 60.0
	l.position = Vector3(0, 8, 0)
	h.add_child(l)


## 유빙: 물에 뜬 얼음판과 푸른 얼음산
func _ice() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.94, 0.98)
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(0.05, 0.12, 0.17)
	for i in (9 if low else 22):
		var big := i < 3
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_smooth_group(-1)   # 깨진 면이 각지게
		var r := rng.randf_range(13, 24) if big else rng.randf_range(2.0, 6.0)
		var n3 := FastNoiseLite.new()
		n3.seed = rng.randi() % 9999
		n3.noise_type = FastNoiseLite.TYPE_CELLULAR
		n3.frequency = 0.9
		var rows := 9
		var cols := 18
		var pt := func(j: int, k: int) -> Vector3:
			var an := TAU * (k % cols) / cols
			var ph := lerpf(-0.45, PI * 0.5, float(j) / rows)
			var d := Vector3(cos(an) * cos(ph), sin(ph), sin(an) * cos(ph))
			var w := 1.0 + n3.get_noise_3dv(d * 1.3) * 0.75
			return Vector3(d.x * w, d.y * w * (1.15 if big else 0.22), d.z * w) * r
		for j in rows:
			for k in cols:
				for v in [pt.call(j, k), pt.call(j + 1, k), pt.call(j, k + 1), pt.call(j, k + 1), pt.call(j + 1, k), pt.call(j + 1, k + 1)]:
					s.set_color(Color(0.55, 0.78, 0.90).lerp(Color(1, 1, 1), smoothstep(0.0, r * 0.7, v.y)))
					s.add_vertex(v)
		s.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = s.commit()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color.WHITE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		var a := front + rng.randf_range(-0.8, 0.8) if big else rng.randf() * TAU
		mi.position = Vector3(cos(a), 0, sin(a)) * (rng.randf_range(150, 240) if big else rng.randf_range(35, 190))
		add_child(mi)
		if big:
			solids.append([mi.position, r])
			_surf(mi.position, r)
		else:
			bobs.append([mi, rng.randf() * TAU, 0.0])


## 근경: 떠다니는 널빤지·통·돛조각
func _flotsam(n: int) -> void:
	var kit = load("res://scripts/sea_kit.gd")
	for i in n:
		var h: Node3D
		if i % 5 == 0:
			h = kit.barrel(false)
			h.rotation.z = 1.4
		else:
			h = Node3D.new()
			kit.box(h, Vector3(rng.randf_range(1.0, 4.5), 0.12, rng.randf_range(0.22, 0.5)), Vector3.ZERO, kit.mat("wood"))
		var a := rng.randf() * TAU
		h.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(24, 130)
		h.rotation.y = rng.randf() * TAU
		add_child(h)
		bobs.append([h, rng.randf() * TAU, 0.1])
