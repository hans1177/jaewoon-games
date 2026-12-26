extends Node3D
## 바다 전설의 몸. 긴 몸(바다뱀·이무기·용왕·리바이어던·마카라)과 촉수(크라켄)는 등뼈 점 24개를 매 순간 계산해 관을 휘고,
## 머리는 tools/seabeasts 가 옆모습 그림에서 만든 모형을 등뼈 맨 앞에 단다. 원점 = 물 위의 자리, 앞 = -z. 규칙·피해는 sea_battle_view 가 정한다.
const DIR := "res://assets/seabeasts/"
const Fx = preload("res://scripts/sea_fx.gd")
const N := 24
## 종: [갈래, 몸 굵기 m, 굵기 흐름(머리·앞·뒤·꼬리), 등지느러미, 지느러미 수, 목 높이 m, 혹 수, 혹 높이]
const LONG := {
	"sea_serpent": [2.2, Vector4(0.62, 0.95, 1.0, 0.04), 0.55, 46.0, 19.0, 3, 5.0],
	"imugi": [2.4, Vector4(0.62, 0.95, 1.0, 0.05), 0.0, 1.0, 20.0, 3, 4.8],
	"sea_dragon_king": [2.3, Vector4(0.60, 0.90, 1.0, 0.04), 0.60, 60.0, 22.0, 4, 6.0],
	"leviathan": [4.2, Vector4(0.80, 1.0, 1.0, 0.05), 0.42, 26.0, 18.0, 2, 6.4],
	"makara": [3.0, Vector4(0.78, 1.0, 0.9, 0.06), 0.50, 30.0, 16.0, 2, 4.8]}
var kind := ""
var view: Control
var length := 34.0
var beam := 9.0
var t := 0.0
var bodies: Array = []       # [재질, 등뼈 점, 씨앗]
var head: Node3D
var jaw: Node3D
var hit_t := -1.0            # 공격 진행 0→1
var hit_len := 1.0
var hit_at := Vector3.ZERO
var hit_stage := 1
var out_t := -1.0            # 떠나기
var beaten := false
var mats: Array = []
var man: Node3D
var drift: Array = []
static var _info := {}
static var _mesh := {}


static func info() -> Dictionary:
	if _info.is_empty(): _info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sea.json")) if FileAccess.file_exists(DIR + "sea.json") else {"-": {}}
	return _info


func build(k: String, v: Control) -> void:
	kind = k
	view = v
	if LONG.has(k): _long()
	else:
		match k:
			"kraken": _kraken()
			"charybdis": _whirl()
			"aspidochelone": _isle()
			_: _giant()
	tick(0.0, 0.0)


## 관 한 줄(촘촘한 등 쪽 각)
static func _tube(low: bool) -> ArrayMesh:
	if _mesh.has(low): return _mesh[low]
	var an: Array = [0.0, 0.10, 0.24, 0.55, 0.95, 1.4, 1.85, 2.3, 2.75, PI]
	var a2: Array = []
	for i in range(an.size() - 1, 0, -1): a2.append(-float(an[i]))
	a2.append_array(an)
	var nr := 90 if low else 150
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nr + 1:
		for a in a2:
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(float(i) / nr, a, 0))
	var w := a2.size()
	for i in nr:
		for j in w - 1:
			var p := i * w + j
			for x in [p, p + 1, p + w, p + 1, p + w + 1, p + w]: s.add_index(x)
	_mesh[low] = s.commit()
	return _mesh[low]


func _body(q: Dictionary, r: float, tp: Vector4, fin := 0.0, fn := 1.0, sucker := 0.0) -> Dictionary:
	var n := MeshInstance3D.new()
	n.mesh = _tube(view.main.quality == "low")
	n.custom_aabb = AABB(Vector3(-90, -30, -90), Vector3(180, 80, 180))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_body.gdshader")
	var tex: Texture2D = load(DIR + str(q.skin)) if q.has("skin") else load("res://assets/env/one_stone.webp")
	m.set_shader_parameter("skin", tex)
	if q.has("strip"): m.set_shader_parameter("strip", Vector4(q.strip[0], q.strip[1], q.strip[2], q.strip[3]))
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("taper", tp)
	m.set_shader_parameter("fin", fin)
	m.set_shader_parameter("fin_n", fn)
	m.set_shader_parameter("belly", sucker)
	m.set_shader_parameter("rep", float(q.get("rep", 9.0)))
	if q.has("tint"): m.set_shader_parameter("tint", Color(str(q.tint)))
	n.material_override = m
	add_child(n)
	mats.append(m)
	var pts := PackedVector3Array()
	pts.resize(N)
	var b := {"n": n, "m": m, "p": pts, "seed": bodies.size() * 1.7}
	bodies.append(b)
	return b


func _part(file: String) -> Node3D:
	if not ResourceLoader.exists(DIR + file + ".glb"): return null
	var n: Node3D = (load(DIR + file + ".glb") as PackedScene).instantiate()
	add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/sea_head.gdshader")
		s.set_shader_parameter("skin", load(DIR + file + "_skin.jpg"))
		s.set_shader_parameter("tint", Color(str(info().get(kind, {}).get("tint", "ffffff"))))
		if not str(m.name).begins_with("bits"): (m as MeshInstance3D).material_override = s
		else:
			var b := StandardMaterial3D.new()
			b.vertex_color_use_as_albedo = true
			b.roughness = 0.25
			(m as MeshInstance3D).material_override = b
		mats.append(s)
	return n


# ---------- 긴 몸 ----------
func _long() -> void:
	var c: Array = LONG[kind]
	_body(info().get(kind, {}), c[0], c[1], c[2], c[3])
	head = _part(kind)
	length = 40.0
	beam = 8.0 + c[0] * 2.0

func _long_tick(d: float) -> void:
	var c: Array = LONG[kind]
	var b: Dictionary = bodies[0]
	var p: PackedVector3Array = b.p
	var neck := 8                      # 앞 8점 = 물 위로 세운 목
	var up: float = c[4] * _rise()
	var hum := float(c[5])
	var lunge := 0.0
	var aim := Vector3(0, 0, -1)
	if hit_t >= 0.0:   # 물러섰다가(0~0.7) 내리꽂고(0.7~1) 돌아온다(1~1.8)
		lunge = -0.35 * smoothstep(0.0, 0.6, hit_t) + 1.35 * smoothstep(0.70, 1.0, hit_t) - 1.0 * smoothstep(1.05, 1.8, hit_t)
		aim = to_local(hit_at)
	var reach := Vector3(aim.x, 0, aim.z)
	var far := minf(reach.length(), 34.0)
	reach = reach.normalized() if reach.length() > 0.1 else Vector3(0, 0, -1)
	var sway := sin(t * 0.8) * 1.6
	var hd := Vector3(sway, up + sin(t * 1.3) * 0.7, -6.0) - reach * -1.0 * lunge * far * 0.8 + Vector3(0, -up * 0.78 * clampf(lunge, 0.0, 1.0), 0)
	for i in N:
		var k := float(i) / (N - 1)
		var q: Vector3
		if i < neck:   # 백조처럼 굽은 목
			var u := float(i) / neck
			var base := Vector3(0, -2.5, 4.0)
			var a := hd + Vector3(0, 0.4, 3.0) + reach * -2.0
			var m1 := Vector3(hd.x * 0.4, up * 0.95, 3.5)
			var m2 := Vector3(0, up * 0.32, 0.5)
			var v := 1.0 - u
			q = hd * v * v * v + (hd * 0.35 + a * 0.65) * 0.0 + (3.0 * v * v * u) * (m1 + (hd - m1) * 0.35) + (3.0 * v * u * u) * m2 + u * u * u * base
		else:   # 물 위로 넘실대는 혹
			var u := float(i - neck) / (N - 1 - neck)
			var z := 4.0 + u * 60.0
			var y := sin((u * hum * 2.0 - 0.15) * PI - t * 1.1) * float(c[6]) * (1.0 - 0.35 * u) - 1.4
			q = Vector3(sin(u * 5.0 - t * 0.9) * (1.0 + 5.0 * u), lerpf(-2.5, y, smoothstep(0.0, 0.18, u)) * _rise() - (1.0 - _rise()) * 9.0, z)
		p[i] = q
	b.p = p
	b.m.set_shader_parameter("path", p)
	if head:
		var f := (p[0] - p[1]).normalized().lerp(reach * 1.0 + Vector3(0, -0.12 - 0.5 * clampf(lunge, 0, 1), 0), 0.72).normalized()
		head.position = p[0]
		head.basis = Basis.looking_at(f, Vector3.UP) * Basis.from_scale(Vector3.ONE * float(info().get(kind, {}).get("head", 1.0)))
	_foam(d, [p[7] , p[neck + 3], p[neck + 8]])


# ---------- 크라켄 ----------
func _kraken() -> void:
	var q: Dictionary = info().get("tentacle", {})
	for i in 8:
		_body(q, 1.6 if i < 6 else 1.3, Vector4(0.06, 0.34, 0.75, 1.35), 0.0, 1.0, 1.0)
	head = _part("kraken")
	length = 34.0
	beam = 20.0

func _kraken_tick(d: float) -> void:
	var up := _rise()
	if head: head.position = Vector3(0, -7.0 * (1.0 - up) - 0.6 + sin(t * 0.7) * 0.5, 2.0)
	var wet: Array = []
	for j in bodies.size():
		var b: Dictionary = bodies[j]
		var p: PackedVector3Array = b.p
		var a := TAU * (j + 0.5) / bodies.size()
		var out := Vector3(sin(a), 0, -cos(a))
		var tall := (20.0 + 6.0 * sin(j * 2.3)) * up
		var strike := 0.0
		var goal := out * 16.0
		var use: bool = hit_t >= 0.0 and (j in _arms())
		if use:
			strike = smoothstep(0.62, 0.98, hit_t) - smoothstep(1.25, 1.9, hit_t)
			goal = to_local(hit_at) + Vector3(sin(j * 2.1), 0, cos(j * 2.1)) * 3.0
			tall *= 1.0 + 0.45 * smoothstep(0.0, 0.55, hit_t) * (1.0 - strike)
		var root := out * 9.0 + Vector3(0, -3.0 - 8.0 * (1.0 - up), 0)
		for i in N:   # 점 0 = 촉수 끝, 23 = 뿌리
			var u := 1.0 - float(i) / (N - 1)
			var curl := sin(t * 0.9 + b.seed + u * 3.2) * u
			var side := out.cross(Vector3.UP)
			var q1 := root + out * (8.0 * sin(u * 2.4) + 3.5 * curl) + side * (4.0 * curl + 2.5 * sin(t * 0.6 + b.seed * 2.0) * u) + Vector3(0, tall * sin(minf(u * 1.9, PI * 0.5 + (u - 0.6) * 1.3)), 0)
			if strike > 0.0:
				var flat := Vector3(goal.x, 0.6, goal.z)
				var q2 := root.lerp(flat, u) + Vector3(0, 7.0 * sin(u * PI) * (1.0 - 0.6 * strike), 0)
				q1 = q1.lerp(q2, strike)
			p[i] = q1
		b.p = p
		b.m.set_shader_parameter("path", p)
		if j % 2 == 0: wet.append(root + Vector3(0, 3, 0))
	_foam(d, wet)

func _arms() -> Array:   # 1단계 한 가닥, 2단계 둘, 3·4단계 넷
	var near := 0
	var best := 1e9
	var g := to_local(hit_at)
	for j in 8:
		var a := TAU * (j + 0.5) / 8.0
		var v := (Vector3(sin(a), 0, -cos(a)) * 8.0).distance_to(g)
		if v < best:
			best = v
			near = j
	return [[near], [near, (near + 1) % 8], [near, (near + 1) % 8, (near + 7) % 8], [near, (near + 1) % 8, (near + 7) % 8, (near + 2) % 8]][clampi(hit_stage - 1, 0, 3)]


# ---------- 소용돌이 ----------
func _whirl() -> void:   # 물 자체가 파인다(ocean.gdshader whirl). 가장자리에 부서진 바위와 난파선 널
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var K = load("res://scripts/port_folk.gd")
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var n := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = rng.randf_range(1.8, 4.2)
		m.height = m.radius * rng.randf_range(2.2, 4.4)
		m.radial_segments = 7
		m.rings = 4
		n.mesh = m
		var s := StandardMaterial3D.new()
		s.albedo_texture = load("res://assets/env/one_stone.webp")
		s.normal_enabled = true
		s.normal_texture = load("res://assets/env/one_stone_n.webp")
		s.albedo_color = Color(0.34, 0.35, 0.36)
		s.uv1_triplanar = true
		s.uv1_scale = Vector3.ONE * 0.22
		s.roughness = 0.45
		n.material_override = s
		n.position = Vector3(cos(a) * 25.0, -0.6, sin(a) * 25.0)
		n.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		add_child(n)
	for i in 8:
		var n := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.14, rng.randf_range(2.5, 6.0))
		n.mesh = bm
		n.material_override = K.wood()
		add_child(n)
		drift.append([n, rng.randf() * TAU, rng.randf_range(7.0, 20.0)])
	length = 40.0
	beam = 34.0


# ---------- 섬 고래 ----------
func _isle() -> void:
	head = _part(kind)
	length = 46.0
	beam = 18.0


# ---------- 사람 모습의 거인(우미보즈·바다 수도사·세이렌) ----------
func _giant() -> void:
	var Og = load("res://scripts/ogre.gd")
	if Og.has_kind(kind):
		man = Og.new()
		add_child(man)
		man.build({"kind": kind, "arms": "staff" if kind == "sea_monk" else ""})
		var h: float = Og.info(kind).height
		man.scale = Vector3.ONE * ({"siren": 9.0, "sea_monk": 17.0}.get(kind, 17.0) / h)
		man.rotation.y = PI
	else: head = _part(kind)
	length = 22.0
	beam = 13.0


# ---------- 공통 ----------
func _rise() -> float:   # 처음에 솟아오르고, 떠날 때 가라앉는다
	var a := smoothstep(0.0, 2.2, t)
	if view.gone_t > 0.0: a *= 0.15
	if out_t >= 0.0: a *= 1.0 - smoothstep(0.5, 3.6, out_t)
	return a

func strike(ph: int, at: Vector3, secs: float, _r: float) -> void:
	hit_t = 0.0
	hit_len = secs
	hit_at = at
	hit_stage = ph
	if man: man.play("staff_1" if false else "taunt", 0.2)

func rage(_ph: int) -> void:
	for m in mats:
		if m is ShaderMaterial: m.set_shader_parameter("aura", Color(0.9, 0.25, 0.10) * 0.5)
	get_tree().create_timer(1.6).timeout.connect(func():
		for m in mats:
			if m is ShaderMaterial: m.set_shader_parameter("aura", Color.BLACK))

func _exit_tree() -> void:
	if kind == "charybdis" and view and view.main and view.main.get("ocean_mat"): view.main.ocean_mat.set_shader_parameter("whirl", Vector4.ZERO)

func leave(lost: bool) -> void:
	out_t = 0.0
	beaten = lost

var _sp := 0.0
func _foam(d: float, at: Array) -> void:   # 몸이 물을 뚫는 자리의 물보라
	_sp -= d
	if _sp > 0.0 or view.fx == null: return
	_sp = 0.32 if view.main.quality != "low" else 0.6
	var p: Vector3 = to_global(at[randi() % at.size()])
	p.y = view._water(p)
	view.fx.splash(p, randf_range(0.35, 0.7))

func tick(d: float, _v: float) -> void:
	t += d
	if hit_t >= 0.0:
		hit_t += d / maxf(0.05, hit_len)
		if hit_t > 2.0: hit_t = -1.0
	if out_t >= 0.0: out_t += d
	var sea: float = view._water(global_position) if view.sea else 0.0
	position.y = sea
	for m in mats:
		if m is ShaderMaterial: m.set_shader_parameter("sea_y", sea)
	if LONG.has(kind): _long_tick(d)
	elif kind == "kraken": _kraken_tick(d)
	elif kind == "charybdis":
		var pw := _rise() * (1.0 + 0.3 * sin(clampf(hit_t, 0.0, 1.0) * PI))
		if view.main.get("ocean_mat"): view.main.ocean_mat.set_shader_parameter("whirl", Vector4(global_position.x, global_position.z, 30.0, pw))
		position.y = 0.0
		for q in drift:
			q[1] += d * 14.0 / q[2]
			var r: float = 1.0 - q[2] / 30.0
			q[0].position = Vector3(cos(q[1]) * q[2], sea + pw * (0.9 * smoothstep(1.0, 0.82, 1.0 - r) - 10.0 * r * r) + 0.2, sin(q[1]) * q[2])
			q[0].rotation = Vector3(0.2, -q[1], 0.15)
	elif man:
		man.position.y = -7.5 - 14.0 * (1.0 - _rise()) + sin(t * 0.7) * 0.4 + (4.5 if kind == "siren" else 0.0)
	elif head:
		head.position.y = -10.0 * (1.0 - _rise()) + sin(t * 0.5) * 0.35
		head.rotation.z = sin(t * 0.4) * 0.03
	if d > 0.0 and not LONG.has(kind) and kind != "kraken": _foam(d, [Vector3(beam * 0.4, 0, 0), Vector3(-beam * 0.4, 0, 2), Vector3(0, 0, beam * 0.4)])
