extends Node3D
## 살아 있는 야외 배경(탐험·사냥·지상 전투 공용): 헤치면 갈라지는 풀, 떨어지는 잎, 나비·잠자리, 소리에 날아오르는 새 떼,
## 개울 물결 고리와 튀는 물고기, 사막의 모래 소용돌이. 바람 물결·구름 그림자는 foliage·terrain 셰이더가 맡는다. 화면만 만든다.
var scene: Node3D
var push: Array = []
var flocks: Array = []
var flies: Array = []
var rings: Array = []
var leaf: CPUParticles3D
var t := 0.0
var next_ring := 1.0
var next_bird := 6.0


func _ready() -> void:
	for i in 8:
		push.append(Vector4(0, 0, 1, 0))
	var veg := str(scene.sp.veg)
	if veg == "desert":
		_dust()
	else:
		_leaves({"boreal": Color("8a7a3c"), "savanna": Color("b89a4a"), "heath": Color("9a7a5a"), "jungle": Color("6f8a34")}.get(veg, Color("a08a3a")))
		_flies(4 if scene.low else 9)


## i 번째 헤치는 것의 자리(0 = 나). 멈춰 있으면 세기를 줄여 풀이 천천히 일어난다.
func part(i: int, at: Vector3, r: float, k: float) -> void:
	var old: Vector4 = push[i]
	push[i] = Vector4(at.x, at.z, r, lerpf(old.w, k, 0.2))

## 포연·칼바람: 둘레 풀이 한 번 눕는다
func blast(at: Vector3) -> void:
	push[7] = Vector4(at.x, at.z, 6.0, 1.2)

## 큰 소리: 가까운 수풀에서 새 떼가 날아오른다
func startle(at: Vector3) -> void:
	if flocks.size() >= 3:
		return
	Sfx.play("whoosh", -10.0, 1.6)
	var birds: Array = []
	var col := Color("3a342c") if randf() < 0.6 else Color("e8e6de")
	for i in 5 if scene.low else 11:
		var b := MeshInstance3D.new()
		b.mesh = _bird()
		var m := StandardMaterial3D.new()
		m.albedo_color = col.lightened(randf() * 0.12)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material_override = m
		b.scale = Vector3.ONE * randf_range(0.5, 0.75)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		var p := at + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		p.y = scene.ground(p.x, p.z) + 0.3
		birds.append({"n": b, "p": p, "v": Vector3(randf_range(-2.5, 2.5), randf_range(4.5, 7.5), randf_range(-3, 0.5)), "ph": randf() * TAU, "wait": randf() * 0.5})
	flocks.append({"b": birds, "t": 0.0, "d": Vector3(randf_range(-1, 1), 0.30, -0.8).normalized() * randf_range(9, 13)})


static var _bm: ArrayMesh
static func _bird() -> ArrayMesh:
	if _bm == null:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(-0.07, 0, 0.1), Vector3(0.07, 0, 0.1), Vector3(0, 0, -0.36), Vector3(-0.07, 0, 0.1), Vector3(0.07, 0, 0.1), Vector3(0, 0, 0.34),
			Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), Vector3(-0.62, 0.0, 0.06), Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), Vector3(0.62, 0.0, 0.06)]:
			s.add_vertex(v)
		_bm = s.commit()
	return _bm


func _leaves(c: Color) -> void:
	leaf = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.032)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	q.material = m
	leaf.mesh = q
	leaf.amount = 26 if scene.low else 90
	leaf.lifetime = 8.0
	leaf.preprocess = 8.0
	leaf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaf.emission_box_extents = Vector3(17, 1.0, 20)
	leaf.direction = Vector3(0.82, -0.3, 0.57)
	leaf.spread = 40.0
	leaf.initial_velocity_min = 0.5
	leaf.initial_velocity_max = 1.4
	leaf.gravity = Vector3(0.10, -0.16, 0.07)
	leaf.tangential_accel_min = -0.7
	leaf.tangential_accel_max = 0.7
	leaf.angle_max = 360.0
	leaf.angular_velocity_min = -160.0
	leaf.angular_velocity_max = 160.0
	leaf.particle_flag_rotate_y = true
	leaf.scale_amount_min = 0.7
	leaf.scale_amount_max = 1.7
	var g := Gradient.new()
	g.set_color(0, c.lightened(0.15))
	g.set_color(1, c.darkened(0.25))
	leaf.color_initial_ramp = g
	add_child(leaf)


func _dust() -> void:
	leaf = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 1.3)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://scripts/cinema.gd")._smoke_tex()
	q.material = m
	leaf.mesh = q
	leaf.amount = 14 if scene.low else 34
	leaf.lifetime = 7.0
	leaf.preprocess = 7.0
	leaf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaf.emission_box_extents = Vector3(26, 0.4, 26)
	leaf.direction = Vector3(0.82, 0.06, 0.57)
	leaf.spread = 8.0
	leaf.gravity = Vector3.ZERO
	leaf.initial_velocity_min = 2.0
	leaf.initial_velocity_max = 5.0
	leaf.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(0.86, 0.74, 0.54, 0.0))
	g.set_color(1, Color(0.86, 0.74, 0.54, 0.0))
	g.add_point(0.4, Color(0.86, 0.74, 0.54, 0.13))
	leaf.color_ramp = g
	add_child(leaf)


## 나비(꽃 위를 팔랑)·잠자리(개울 위에서 멈췄다 휙)
func _flies(n: int) -> void:
	for i in n:
		var dragon: bool = scene.has_stream() and i % 3 == 0
		var h := Node3D.new()
		add_child(h)
		var wings: Array = []
		var col: Color = Color(0.75, 0.90, 1.0, 0.6) if dragon else [Color("f2e8c8"), Color("e8a83a"), Color("7aa8d8"), Color("e8e8f0")][randi() % 4]
		for sd in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.10, 0.022) if dragon else Vector2(0.055, 0.065)
			q.orientation = PlaneMesh.FACE_Y
			q.center_offset = Vector3(q.size.x * 0.5 * sd, 0, 0)
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if dragon:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			q.material = m
			w.mesh = q
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.add_child(w)
			wings.append(w)
		var z := randf_range(-26, 6)
		var x: float = scene.stream_x(z) if dragon else scene.path_x(z) + randf_range(1.6, 7.0) * (1.0 if randf() < 0.5 else -1.0)
		flies.append({"n": h, "w": wings, "dragon": dragon, "o": Vector3(x, 0, z), "p": Vector3(x, 0, z), "goal": Vector3(x, 0, z), "wait": randf(), "ph": randf() * TAU})


## 개울: 물결 고리가 번지고 가끔 물고기가 튄다
func _ring() -> void:
	var z: float = randf_range(-30, 4)
	var n := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.97, 1.0, 0.5)
	n.mesh = tm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = Vector3(scene.stream_x(z) + randf_range(-1.5, 1.5), 6.18, z)
	n.scale = Vector3(0.05, 0.02, 0.05)
	add_child(n)
	rings.append([n, m, 0.0])


func _process(d: float) -> void:
	d = minf(d, 0.05)
	t += d
	var cam := get_viewport().get_camera_3d()
	if leaf and cam:
		leaf.global_position = Vector3(cam.global_position.x, scene.ground(cam.global_position.x, cam.global_position.z) + (0.6 if str(scene.sp.veg) == "desert" else 6.5), cam.global_position.z - 13.0)
	for i in 8:
		var v: Vector4 = push[i]
		v.w = maxf(0.0, v.w - d * (1.3 if i < 7 else 0.8))
		push[i] = v
	for m in [scene.grass_mat] + scene.photo_mats:
		m.set_shader_parameter("push", push)
	if cam:   # 혼자 두어도 가끔 멀리서 새가 난다
		next_bird -= d
		if next_bird <= 0.0:
			next_bird = randf_range(12, 24)
			var z: float = cam.global_position.z - randf_range(24, 44)
			startle(Vector3(scene.path_x(z) + randf_range(-16, 16), 0, z))
	if scene.has_stream():
		next_ring -= d
		if next_ring <= 0.0:
			next_ring = randf_range(0.5, 2.0)
			_ring()
	for r in rings.duplicate():
		r[2] += d
		var k: float = float(r[2]) / 1.8
		(r[0] as Node3D).scale = Vector3(0.1 + 1.1 * k, 0.02, 0.1 + 1.1 * k)
		(r[1] as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - k)
		if k >= 1.0:
			r[0].queue_free()
			rings.erase(r)
	for f in flocks.duplicate():
		f.t += d
		for b in f.b:
			b.wait -= d
			b.n.visible = b.wait <= 0.0
			if b.wait > 0.0:
				continue
			b.v = (b.v as Vector3).lerp(f.d + Vector3(sin(t * 1.3 + b.ph), sin(t * 1.9 + b.ph) * 0.6, cos(t * 1.1 + b.ph)) * 2.2, d * 0.9)
			b.p += b.v * d
			b.n.position = b.p
			b.n.look_at(b.n.global_position + b.v, Vector3.UP)
			var flap := sin(t * 19.0 + b.ph)
			b.n.rotate_object_local(Vector3.FORWARD, flap * 0.35)
			b.n.scale.x = 0.62 * (0.55 + 0.45 * absf(flap))
		if f.t > 9.0:
			for b in f.b:
				b.n.queue_free()
			flocks.erase(f)
	for y in flies:
		y.wait -= d
		if y.wait <= 0.0:
			y.wait = randf_range(1.0, 2.6) if y.dragon else randf_range(0.4, 1.3)
			y.goal = y.o + Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4))
		var to: Vector3 = y.goal - y.p
		y.p += to * minf(1.0, d * (6.0 if y.dragon else 1.2))
		var gy: float = 6.55 if y.dragon else float(scene.ground(y.p.x, y.p.z)) + 0.75
		y.n.position = Vector3(y.p.x, gy + sin(t * (3.0 if y.dragon else 5.0) + y.ph) * (0.05 if y.dragon else 0.16), y.p.z)
		if Vector2(to.x, to.z).length() > 0.05:
			y.n.rotation.y = lerp_angle(y.n.rotation.y, atan2(-to.x, -to.z), d * 5.0)
		var a: float = sin(t * (60.0 if y.dragon else 15.0) + y.ph) * (0.35 if y.dragon else 1.1)
		y.w[0].rotation.z = -a
		y.w[1].rotation.z = a
