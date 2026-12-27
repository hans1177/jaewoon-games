extends Node3D
## 적이 사는 곳: 야영지·갱도 앞·짐승 굴·거인의 자리. 싸움터(풀밭) 뒤쪽을 채워 '왜 여기 있는지'가 보이게 한다. 겉모습만 다룬다.
const Folk = preload("res://scripts/port_folk.gd")
const Arch = preload("res://scripts/port_arch.gd")
var fire: OmniLight3D
var t := 0.0
var ex: Node3D

func build(scene: Node3D, mid: Vector3, theme: String, low: bool) -> void:
	ex = scene
	var c := Vector3(mid.x, 0, mid.z - 7.2)
	position = Vector3(c.x, ex.ground(c.x, c.z), c.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme + str(int(mid.x * 10.0)))
	var a := SurfaceTool.new()   # 천·돌(건물 재질)
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := SurfaceTool.new()   # 나무·통·상자·밧줄
	w.begin(Mesh.PRIMITIVE_TRIANGLES)
	match theme:
		"wolves": _den(a, w, rng)
		"giant": _giant(a, w, rng)
		"mine": _mine(a, w, rng)
		_: _camp(a, w, rng, theme == "bandit")
	for q in [[a, _arch()], [w, Folk._stuff_mat("cask")]]:
		(q[0] as SurfaceTool).generate_normals()
		var m: ArrayMesh = (q[0] as SurfaceTool).commit()
		if m.get_surface_count() == 0: continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = q[1]
		add_child(mi)
	if theme != "wolves": _fire(Vector3(0.4, _y(0.4, 1.7), 1.7), 1.6 if theme == "giant" else 1.0, low)

func _arch() -> ShaderMaterial:
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/arch.gdshader")
	am.set_shader_parameter("tex", load("res://assets/env/mat_color.webp"))
	am.set_shader_parameter("nrm", load("res://assets/env/mat_normal.webp"))
	return am

func _y(x: float, z: float) -> float: return ex.ground(position.x + x, position.z + z) - position.y
func _p(x: float, z: float, up := 0.0) -> Vector3: return Vector3(x, _y(x, z) + up, z)

func _tent(a: SurfaceTool, w: SurfaceTool, at: Vector3, yaw: float, k: float, col: Color) -> void:   # 처진 천막: 세 칸으로 휘어 내려온다
	var b := Basis(Vector3.UP, yaw)
	for sd in [-1.0, 1.0]:
		for i in 4:
			for j in 3:
				var q: Array = []
				for g in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var u: float = g[0] / 4.0
					var v: float = g[1] / 3.0
					var sag := 0.16 * sin(PI * u) * (1.0 - v) + 0.10 * sin(PI * v)
					q.append(at + b * (Vector3(sd * (v * 1.55 + sag * 0.4), 2.1 * (1.0 - v) - sag + 0.04, (u - 0.5) * 3.0) * k))
				var c := col.darkened(0.10 * (i % 2) + 0.05 * j)
				if sd > 0: Arch.quad(a, q[0], q[1], q[2], q[3], c)
				else: Arch.quad(a, q[1], q[0], q[3], q[2], c)
				if sd > 0: Arch.quad(a, q[1], q[0], q[3], q[2], c.darkened(0.35))
				else: Arch.quad(a, q[0], q[1], q[2], q[3], c.darkened(0.35))
	for e in [-1.5, 1.5]:
		for sd in [-1.0, 1.0]: Folk._tube(w, [at + b * (Vector3(sd * 0.55, 0, e * 1.02) * k), at + b * (Vector3(-sd * 0.12, 2.32, e * 1.0) * k)], 0.045 * k, Color("6d5640"), 7)
		for sd in [-1.0, 1.0]: Folk._tube(w, [at + b * (Vector3(0, 2.1, e) * k), at + b * (Vector3(sd * 1.5, 0.02, e * 1.75) * k)], 0.012, Color("94825a"), 5)

func _camp(a: SurfaceTool, w: SurfaceTool, r: RandomNumberGenerator, bandit: bool) -> void:
	var cloth := [Arch.M("cbb98e", 10), Arch.M("8d4b34", 10), Arch.M("a9a07a", 10)]
	_tent(a, w, _p(-4.4, -0.8), 0.7, 1.05, cloth[0])
	_tent(a, w, _p(4.6, -1.4), -0.6, 1.15, cloth[1 if bandit else 2])
	_tent(a, w, _p(0.6, -4.2), 0.1, 1.25, cloth[2 if bandit else 0])
	for q in [[-2.6, 0.2, 0.62], [-3.3, 0.9, 0.5], [2.7, 0.4, 0.66], [3.4, 1.3, 0.52]]: Folk._crate(w, _p(q[0], q[1]), Vector3.ONE * q[2])
	Folk._crate(w, _p(2.75, 0.42, 0.66), Vector3(0.5, 0.42, 0.5))
	for q in [[-1.9, -0.9], [2.0, -1.0]]: Folk._cask(w, _p(q[0], q[1]), 0.82, 0.30, Color("8a5f3c"))
	for q in [[-2.2, 1.5], [3.0, 2.1], [-3.6, 1.7]]: Folk._bag(w, _p(q[0], q[1]), r, 0.9)
	for s in [-1.0, 1.0]: _log(w, _p(0.4 + s * 1.45, 1.9 + 0.2 * s), 0.35 * s + PI * 0.5, 1.5)   # 불 둘레 통나무 자리
	for s in [-0.62, 0.62]: Folk._tube(w, [_p(0.4 + s, 1.7), _p(0.4 + s, 1.7, 1.05)], 0.035, Color("5b4632"), 6)
	Folk._tube(w, [_p(-0.32, 1.7, 1.0), _p(1.12, 1.7, 1.0)], 0.03, Color("5b4632"), 6)
	Folk._lathe(w, _p(0.4, 1.7, 0.48), [[0.0, 0.0], [0.0, 0.15], [0.12, 0.21], [0.26, 0.20], [0.27, 0.215], [0.27, 0.19], [0.05, 0.13], [0.05, 0.0]], Color("2f2c2a"), 18)   # 솥
	Folk._tube(w, [_p(0.4, 1.7, 0.75), _p(0.4, 1.7, 1.0)], 0.008, Color("2a2622"), 5)
	var f := _p(-1.4, -2.6)   # 깃대
	Folk._tube(w, [f, f + Vector3(0.05, 4.4, 0)], 0.055, Color("5b4632"), 8)
	for i in 5:
		var x0 := 0.05 + i * 0.32
		var y0 := 4.2 - 0.05 * i + 0.05 * sin(i * 1.6)
		var y1 := 4.2 - 0.05 * (i + 1) + 0.05 * sin((i + 1) * 1.6)
		var c := Arch.M("6e1f18" if bandit else "2b2a30", 10)
		var h := 0.95 - 0.10 * i
		var q := [f + Vector3(x0, y0, 0.06 * sin(i)), f + Vector3(x0 + 0.32, y1, 0.06 * sin(i + 1.0)), f + Vector3(x0 + 0.32, y1 - h + 0.08, 0.06 * sin(i + 1.0)), f + Vector3(x0, y0 - h, 0.06 * sin(i))]
		Arch.quad(a, q[0], q[1], q[2], q[3], c)
		Arch.quad(a, q[1], q[0], q[3], q[2], c)
	for i in 3:   # 기대 세운 창
		Folk._tube(w, [_p(-2.9 + i * 0.14, -0.35), _p(-3.05 + i * 0.16, -0.75, 1.95)], 0.017, Color("6d5640"), 6)

func _log(w: SurfaceTool, at: Vector3, yaw: float, l: float) -> void:
	var d := Vector3(sin(yaw), 0, cos(yaw)) * l * 0.5
	var p: Array = range(7).map(func(i): return at + d * (i / 3.0 - 1.0) + Vector3(0, 0.17 + 0.012 * sin(i * 2.0), 0))
	Folk._tube(w, p, 0.17, Color("5e4a36"), 12)
	for e in [-1.0, 1.0]: Folk._tube(w, [at + d * e + Vector3(0, 0.17, 0), at + d * (e * 1.008) + Vector3(0, 0.17, 0), at + d * (e * 1.009) + Vector3(0, 0.17, 0)], 0.150, Color("b48d5e"), 12)

func _mine(a: SurfaceTool, w: SurfaceTool, r: RandomNumberGenerator) -> void:
	var o := _p(0, -3.6)
	var dark := Arch.M("0d0b0a", 4)
	Arch.box(a, o + Vector3(-1.5, -0.4, -1.4), o + Vector3(1.5, 2.7, -1.2), dark)
	for i in 3:   # 갱도 들보 세 겹
		var z := -i * 0.75
		for sd in [-1.45, 1.45]: Folk._tube(w, [o + Vector3(sd * (1.0 - i * 0.04), -0.3, z), o + Vector3(sd * 0.92, 2.75, z)], 0.14, Color("5f4a35"), 9)
		Folk._tube(w, [o + Vector3(-1.8, 2.72, z), o + Vector3(1.8, 2.78, z)], 0.16, Color("6b533b"), 9)
	for i in 12: _boulder(a, o + Vector3((-1 if i % 2 == 0 else 1) * r.randf_range(1.9, 3.8), r.randf_range(-0.2, 1.9), r.randf_range(-1.6, 0.0)), r.randf_range(0.5, 1.15), r)
	for i in 5: _boulder(a, o + Vector3(r.randf_range(-1.8, 1.8), r.randf_range(3.0, 3.6), -0.8), r.randf_range(0.6, 1.1), r)
	for i in 14: Folk._slab(w, _p(-0.65, -2.6 + i * 0.5, 0.0), _p(-0.65, -2.6 + i * 0.5, 0.0) + Vector3(1.3, 0.06, 0.16), Color("5b4632"))
	for sd in [-0.42, 0.42]: Folk._tube(w, range(8).map(func(i): return _p(sd, -2.8 + i, 0.10)), 0.03, Color("3f3a36"), 6)
	var c := _p(0, 0.2, 0.18)
	Folk._crate(w, c, Vector3(1.05, 0.72, 1.5))
	for i in 9: _boulder(a, c + Vector3(r.randf_range(-0.38, 0.38), 0.72, r.randf_range(-0.6, 0.6)), r.randf_range(0.13, 0.22), r, ["8a6a3a", "c9a24a", "6f6a62"][i % 3])
	_tent(a, w, _p(5.0, -1.2), -0.7, 1.05, Arch.M("a9a07a", 10))
	for q in [[2.6, 0.7], [-2.9, 0.4], [-3.5, 1.2]]: Folk._cask(w, _p(q[0], q[1]), 0.8, 0.29, Color("7d573a"))
	for q in [[-2.4, 1.5], [3.2, 1.7]]: Folk._bag(w, _p(q[0], q[1]), r, 0.85)
	for i in 2: Folk._tube(w, [_p(1.9 + i * 0.3, -2.3), _p(1.95 + i * 0.3, -2.75, 1.25)], 0.02, Color("6d5640"), 6)   # 기대 둔 곡괭이 자루

func _boulder(a: SurfaceTool, at: Vector3, r: float, g: RandomNumberGenerator, col := "7d776b") -> void:
	var c := Arch.M(col, 5)
	var k := Vector3(g.randf_range(0.8, 1.25), g.randf_range(0.65, 0.95), g.randf_range(0.8, 1.2)) * r
	var ph := g.randf() * TAU
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * j / 5.0
		var an := TAU * (i % 9) / 9.0 + ph
		var w := 1.0 + 0.16 * sin(an * 3.0 + j * 1.7 + ph) + 0.10 * sin(an * 5.0 + j)
		return at + Vector3(sin(th) * cos(an), cos(th), sin(th) * sin(an)) * k * w
	for j in 5:
		for i in 9: Arch.quad(a, pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1), c.darkened(0.08 * ((i + j) % 3)))

func _bone(w: SurfaceTool, at: Vector3, yaw: float, l: float) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw)) * l * 0.5
	var c := Color("cfc4a8")
	Folk._tube(w, [at - d, at - d * 0.8, at, at + d * 0.8, at + d], l * 0.055, c, 7)
	for e in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			var q: Vector3 = at + d * e + Vector3(-d.z, 0, d.x).normalized() * s * l * 0.06
			Folk._tube(w, [q - d.normalized() * l * 0.05, q, q + d.normalized() * l * 0.05], l * 0.075, c, 7)

func _den(a: SurfaceTool, w: SurfaceTool, r: RandomNumberGenerator) -> void:   # 바위 처마 밑 굴, 파헤친 흙, 흩어진 뼈
	var o := _p(0, -3.4)
	Arch.box(a, o + Vector3(-1.6, -0.5, -1.2), o + Vector3(1.6, 1.4, -1.0), Arch.M("0c0a09", 4))
	for i in 16:
		var an := lerpf(-0.3, PI + 0.3, i / 15.0)
		_boulder(a, o + Vector3(cos(an) * r.randf_range(2.2, 2.9), sin(an) * r.randf_range(1.6, 2.1), r.randf_range(-1.3, -0.3)), r.randf_range(0.7, 1.35), r, ["7d776b", "6d6a5e", "857c6a"][i % 3])
	_boulder(a, o + Vector3(0, 2.7, -0.6), 2.0, r)
	for i in 11: _bone(w, _p(r.randf_range(-3.2, 3.2), r.randf_range(-1.6, 2.2), 0.04), r.randf() * TAU, r.randf_range(0.28, 0.62))
	for i in 7:   # 갈비뼈
		var x := -2.6 + i * 0.13
		Folk._tube(w, range(6).map(func(k): return _p(x, 0.9, 0.0) + Vector3(0, sin(PI * k / 5.0) * 0.36, cos(PI * k / 5.0) * 0.26)), 0.014, Color("cfc4a8"), 5)
	_log(w, _p(3.6, 0.6), 0.9, 2.6)
	for i in 6: _boulder(a, _p(r.randf_range(-5, 5), r.randf_range(-2.5, 1.0)), r.randf_range(0.25, 0.6), r)

func _giant(a: SurfaceTool, w: SurfaceTool, r: RandomNumberGenerator) -> void:   # 돌 의자, 큰 뼈, 뽑아 놓은 나무
	var o := _p(0, -3.6)
	Arch.box(a, o + Vector3(-1.5, -0.4, -0.7), o + Vector3(1.5, 1.05, 0.9), Arch.M("8b8374", 5))
	Arch.box(a, o + Vector3(-1.7, -0.4, -1.4), o + Vector3(1.7, 3.1, -0.65), Arch.M("7d7567", 5))
	for sd in [-1.85, 1.85]: Arch.box(a, o + Vector3(sd - 0.35, -0.4, -0.9), o + Vector3(sd + 0.35, 1.75, 0.8), Arch.M("857d6e", 5))
	for i in 14:
		var an := TAU * i / 14.0
		var q := Vector2(cos(an) * 6.2, sin(an) * 4.6 - 0.6)
		if q.y > 1.6: continue
		_boulder(a, _p(q.x, q.y), r.randf_range(0.7, 1.5), r)
	for q in [[-3.0, -0.6, 0.4, 1.9], [3.1, 0.3, 2.0, 1.6], [2.3, -1.7, 1.1, 1.3]]: _bone(w, _p(q[0], q[1], 0.1), q[2], q[3])
	for i in 2: _log(w, _p(-4.2 + i * 0.5, 1.1 + i * 0.3, 0.05 + 0.3 * i), 1.1 + i * 0.1, 4.0)
	for q in [[2.9, 1.6], [-2.4, 0.5]]: Folk._cask(w, _p(q[0], q[1]), 1.0, 0.36, Color("6f4d33"))
	Folk._lathe(w, _p(0.4, 1.7, 0.75), [[0.0, 0.0], [0.0, 0.34], [0.26, 0.50], [0.58, 0.47], [0.60, 0.50], [0.60, 0.44], [0.10, 0.30], [0.10, 0.0]], Color("2f2c2a"), 22)
	for s in [-0.9, 0.9]: Folk._tube(w, [_p(0.4 + s, 1.7), _p(0.4 + s * 0.2, 1.7, 2.2)], 0.06, Color("5b4632"), 7)

func _fire(at: Vector3, k: float, low: bool) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6: Folk._tube(s, [at + Vector3(cos(i * 1.05) * 0.42, 0.04, sin(i * 1.05) * 0.42) * k, at + Vector3(cos(i * 1.05 + 0.3) * 0.05, 0.34, sin(i * 1.05 + 0.3) * 0.05) * k], 0.045 * k, Color("2e2119"), 7)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = Folk._stuff_mat("cask")
	add_child(mi)
	var tex: Texture2D = load("res://scripts/cinema.gd")._smoke_tex()
	for q in [[18 if low else 34, 0.75, Color(1.0, 0.55, 0.16, 0.85), Color(0.9, 0.12, 0.02, 0.0), 0.55, 1.5, true], [8 if low else 16, 3.4, Color(0.30, 0.28, 0.26, 0.30), Color(0.4, 0.4, 0.42, 0.0), 1.5, 0.9, false]]:
		var p := CPUParticles3D.new()
		var m := QuadMesh.new()
		m.size = Vector2.ONE * float(q[4]) * k
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = tex
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mt.vertex_color_use_as_albedo = true
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if q[6]: mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.material = mt
		p.mesh = m
		p.amount = q[0]
		p.lifetime = q[1]
		p.preprocess = q[1]
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.18 * k
		p.direction = Vector3.UP
		p.spread = 9.0
		p.gravity = Vector3(0.12, 0.35, 0)
		p.initial_velocity_min = q[5] * 0.6 * k
		p.initial_velocity_max = q[5] * k
		p.angle_max = 360.0
		p.scale_amount_min = 0.5
		var cu := Curve.new()
		cu.add_point(Vector2(0, 0.7 if q[6] else 0.35))
		cu.add_point(Vector2(1, 0.12 if q[6] else 1.0))
		p.scale_amount_curve = cu
		var g := Gradient.new()
		g.set_color(0, q[2])
		g.set_color(1, q[3])
		p.color_ramp = g
		p.position = at + Vector3(0, 0.22 if q[6] else 0.9, 0) * k
		add_child(p)
	fire = OmniLight3D.new()
	fire.light_color = Color(1.0, 0.58, 0.26)
	fire.omni_range = 7.5 * k
	fire.light_energy = 2.2
	fire.position = at + Vector3(0, 0.8, 0) * k
	add_child(fire)

func _process(d: float) -> void:
	t += d
	if fire: fire.light_energy = 2.1 + 0.45 * sin(t * 11.0) * sin(t * 7.3) + 0.25 * sin(t * 23.0)
