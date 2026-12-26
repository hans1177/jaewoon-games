extends Node3D
## 바다 싸움의 눈요기: 배 물보라, 포연·섬광, 포탄 꼬리·물수제비, 물기둥·거품 고리, 널빤지 파편·포탄 자국. 판정은 하나도 하지 않는다.
var low := false
var wind := Vector2(0.8, 0.6)
var water := Callable()      # (Vector3) -> 물 높이
var wakes: Array = []        # 배마다 물보라 한 벌
var rings: Array = []
var chunks: Array = []
var lights: Array = []
static var _soft: ImageTexture
static var _foam: ImageTexture


## 포연 한 덩이: 가장자리로 갈수록 아주 천천히 옅어지는 뭉게구름
static func soft() -> Texture2D:
	if _soft == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.022
		n.fractal_octaves = 4
		var im := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var v := n.get_noise_2d(x, y)
				var a := smoothstep(1.0, 0.15, d + v * 0.42)
				var l := clampf(0.80 + v * 0.55 - (y - 64) / 128.0 * 0.34, 0.45, 1.0)   # 위는 밝고 아래는 그늘
				im.set_pixel(x, y, Color(l, l, l, a * smoothstep(1.0, 0.80, d)))
		im.generate_mipmaps()
		_soft = ImageTexture.create_from_image(im)
	return _soft

## 물방울이 뭉친 물보라 덩어리(부드러운 원 하나면 솜사탕처럼 보인다)
static func foam_tex() -> ImageTexture:
	if _foam == null:
		var im := Image.create(96, 96, true, Image.FORMAT_RGBA8)
		im.fill(Color(1, 1, 1, 0))
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 230:
			var c := Vector2(48, 48) + Vector2.from_angle(r.randf() * TAU) * 44.0 * pow(r.randf(), 0.8)
			var rad := r.randf_range(0.8, 5.2) * (1.0 - c.distance_to(Vector2(48, 48)) / 60.0)
			for y in range(int(c.y - rad - 1), int(c.y + rad + 2)):
				for x in range(int(c.x - rad - 1), int(c.x + rad + 2)):
					if x >= 0 and y >= 0 and x < 96 and y < 96:
						var a := clampf(rad - Vector2(x, y).distance_to(c) + 0.5, 0, 1) * 0.8
						im.set_pixel(x, y, Color(1, 1, 1, maxf(im.get_pixel(x, y).a, a)))
		im.generate_mipmaps()
		_foam = ImageTexture.create_from_image(im)
	return _foam


func _mat(tex: Texture2D, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true   # 없으면 크기 설정이 전부 무시된다
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, cols[0])
	g.set_color(1, cols[-1])
	for i in range(1, cols.size() - 1):
		g.add_point(float(i) / (cols.size() - 1), cols[i])
	return g


func _grow(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(1.0, maxf(a, b))
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c


func _part(n: int, life: float, dir: Vector3, spread: float, v0: float, v1: float, g: Vector3, s0: float, s1: float, m: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(3, n / 2) if low else n
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = g
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.angle_max = 360.0
	var q := QuadMesh.new()
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _once(p: CPUParticles3D, at: Vector3, boom := 0.92) -> void:
	p.one_shot = true
	p.explosiveness = boom
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime * (2.0 - boom) + 0.2).timeout.connect(p.queue_free)


# ---------- 배가 가르는 물 ----------
## ship: 배 노드, ln·bm: 길이·너비. 뱃머리 좌우 물날개, 파도에 박힐 때 터지는 물, 고물 거품, 급선회 물보라
func wake(ship: Node3D, ln: float, bm: float) -> void:
	var w := {"n": ship, "ln": ln, "bm": bm, "bow": [], "old": ship.position, "yaw": ship.rotation.y, "pitch": 0.0, "slam": 0.0}
	for sd in [-1.0, 1.0]:
		var p := _part(44, 1.05, Vector3(sd, 0.85, 0.25), 15.0, 2.0, 5.0, Vector3(0, -9.8, 0), 0.8, 2.3, _mat(foam_tex()))
		p.scale_amount_curve = _grow(0.5, 1.5)
		p.color_ramp = ramp([Color(1, 1, 1, 0.0), Color(0.96, 0.99, 1.0, 0.75), Color(0.90, 0.96, 0.99, 0.0)])
		p.emitting = false
		add_child(p)
		w.bow.append(p)
	var st := _part(40, 2.4, Vector3(0, 1, 0), 60.0, 0.2, 0.9, Vector3(0, -0.6, 0), 1.0, 2.6, _mat(foam_tex()))
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	st.emission_box_extents = Vector3(bm * 0.34, 0.1, 0.8)
	st.scale_amount_curve = _grow(0.6, 1.9)
	st.color_ramp = ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(0.9, 0.97, 1.0, 0.0)])
	st.emitting = false
	add_child(st)
	w.stern = st
	wakes.append(w)


func _wakes(d: float) -> void:
	for w in wakes:
		var s: Node3D = w.n
		if not is_instance_valid(s):
			continue
		var b := s.global_basis.orthonormalized()
		var p := s.global_position
		var sp: float = Vector2(p.x - w.old.x, p.z - w.old.z).length() / maxf(d, 0.001)
		w.old = p
		sp = clampf(sp, 0.0, 22.0)
		var turn := wrapf(s.rotation.y - float(w.yaw), -PI, PI) / maxf(d, 0.001)
		w.yaw = s.rotation.y
		var dive := (s.rotation.x - float(w.pitch)) / maxf(d, 0.001)   # 뱃머리가 내려가는 빠르기
		w.pitch = s.rotation.x
		w.slam -= d
		var bow: Vector3 = p - b.z * w.ln * 0.42
		for i in 2:
			var sd := -1.0 if i == 0 else 1.0
			var q: CPUParticles3D = w.bow[i]
			var at: Vector3 = bow + b.x * sd * w.bm * 0.16
			at.y = float(water.call(at)) + 0.25
			q.global_position = at
			var k := clampf(sp / 12.0, 0.0, 1.0)
			var outer := clampf(turn * sd * -1.6, 0.0, 1.0)   # 도는 바깥쪽이 더 튄다
			q.direction = (b.x * sd + Vector3.UP * (0.7 + 0.5 * outer) + b.z * 0.35).normalized()
			q.initial_velocity_min = 1.0 + 3.0 * k + 3.0 * outer
			q.initial_velocity_max = 2.2 + 6.0 * k + 5.0 * outer
			q.emitting = sp > 1.5
		var stern: Vector3 = p + b.z * w.ln * 0.46
		stern.y = float(water.call(stern)) + 0.1
		w.stern.global_position = stern
		w.stern.emitting = sp > 1.0
		if dive < -0.075 and sp > 3.0 and w.slam <= 0.0:   # 파도에 처박힘: 뱃머리 앞으로 크게 터진다
			w.slam = 1.6
			bow.y = float(water.call(bow)) + 0.4
			for sd in [-1.0, 1.0]:
				var c := _part(30, 1.35, (b.x * sd * 0.8 + Vector3.UP * 1.2 - b.z * 0.2).normalized(), 24.0, 4.0, 10.5, Vector3(0, -11, 0), 0.6, 2.2, _mat(foam_tex()))
				c.scale_amount_curve = _grow(0.5, 1.7)
				c.color_ramp = ramp([Color(1, 1, 1, 0.9), Color(0.95, 0.99, 1.0, 0.65), Color(0.9, 0.96, 1.0, 0.0)])
				_once(c, bow + b.x * sd * w.bm * 0.1, 0.8)


# ---------- 포구 ----------
## 포마다 다른 불꽃(원판 fitted 서명): [크기, 불꽃 빠르기, 불꽃 퍼짐, 연기 퍼짐, 연기 양, 색]
const BLAST := {"swivel": [0.55, 30.0, 14.0, 14.0, 7, Color(1.0, 0.92, 0.72)], "demi": [1.0, 38.0, 13.0, 19.0, 16, Color(1.0, 0.80, 0.52)], "culverin": [0.92, 66.0, 5.0, 8.0, 18, Color(1.0, 0.88, 0.62)],
	"mortar": [1.45, 26.0, 26.0, 34.0, 20, Color(1.0, 0.70, 0.42)], "carronade": [1.25, 30.0, 30.0, 32.0, 18, Color(1.0, 0.66, 0.38)], "steam_gun": [0.95, 44.0, 9.0, 24.0, 20, Color(1.0, 1.0, 1.0)]}

func muzzle(at: Vector3, dir: Vector3, k := 1.0, kind := "demi") -> void:
	var q: Array = BLAST.get(kind, BLAST.demi)
	var big: float = float(q[0]) * k
	var steam := kind == "steam_gun"
	if not steam:
		var f := _part(14, 0.20 if kind != "culverin" else 0.26, dir, float(q[2]), 6.0, float(q[1]), Vector3.ZERO, 1.1 * big, 3.0 * big, _mat(soft(), true))   # 혀처럼 뻗는 불
		f.color_ramp = ramp([Color(1.0, 0.96, 0.74, 1.0), Color(1.0, 0.56, 0.16, 0.9), Color(0.8, 0.2, 0.05, 0.0)])
		_once(f, at, 1.0)
	var s := _part(int(q[4]), 6.0 if kind in ["mortar", "carronade"] else 4.8, dir, float(q[3]), 3.0, 21.0 if kind != "swivel" else 12.0, Vector3(wind.x, 0.9 if steam else 0.25, wind.y) * 1.5, 3.4 * big, 6.6 * big, _mat(soft()))   # 바람에 길게 흐르는 포연
	s.damping_min = 5.0
	s.damping_max = 9.0
	s.scale_amount_curve = _grow(0.45, 2.3)
	s.angular_velocity_min = -20.0
	s.angular_velocity_max = 20.0
	var c: Color = q[5]
	s.color_ramp = ramp([Color(c.r, c.g, c.b, 0.95), Color(0.93, 0.91, 0.87, 0.80) if not steam else Color(0.98, 0.99, 1.0, 0.7), Color(0.82, 0.83, 0.84, 0.42), Color(0.72, 0.74, 0.76, 0.0)])
	_once(s, at + dir * 0.6)
	if not steam:
		var e := _part(8 if kind != "carronade" else 22, 0.7, dir, 26.0, 6.0, 20.0, Vector3(0, -9, 0), 0.05, 0.16, _mat(null, true))   # 타다 만 화약 불티
		e.color_ramp = ramp([Color(1.0, 0.86, 0.5, 1.0), Color(1.0, 0.4, 0.1, 0.0)])
		_once(e, at)
	if kind == "mortar" and water.is_valid():   # 구포 반동이 수면을 때림
		ring(Vector3(at.x, float(water.call(at)), at.z), 6.0, 1.2)
	flash(at + dir * 2.0, Color(1.0, 0.70, 0.36) if not steam else Color(0.9, 0.95, 1.0), 7.0 * big, 26.0, 0.16)


## 순간 불빛(바다와 뱃전을 물들인다)
func flash(at: Vector3, c: Color, e: float, r: float, secs: float) -> void:
	if low and lights.size() >= 1 or lights.size() >= 4:
		return
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	l.position = at
	add_child(l)
	lights.append([l, secs, secs, e])


# ---------- 포탄 ----------
## kind: "" 둥근 탄 · chain_shot 사슬탄 · grapeshot 산탄
func ball(kind: String, r: float, g := "demi") -> Node3D:
	var n := Node3D.new()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.06, 0.06, 0.07)
	iron.metallic = 0.7
	iron.roughness = 0.38
	iron.emission_enabled = true
	iron.emission = Color(0.10, 0.03, 0.01)
	var pts: Array = [Vector3.ZERO]
	if kind == "chain_shot": pts = [Vector3(-r * 2.6, 0, 0), Vector3(r * 2.6, 0, 0)]
	elif kind == "grapeshot":
		pts = []
		for i in (5 if low else 9): pts.append(Vector3(randfn(0, 0.8), randfn(0, 0.5), randfn(0, 0.8)))
	for q in pts:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = r * (0.45 if kind == "grapeshot" else 1.0)
		s.height = s.radius * 2.0
		s.radial_segments = 10
		s.rings = 5
		s.material = iron
		m.mesh = s
		m.position = q
		n.add_child(m)
	if kind == "chain_shot":
		var c := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(r * 5.2, r * 0.28, r * 0.28)
		b.material = iron
		c.mesh = b
		n.add_child(c)
	var t := _part({"culverin": 34, "mortar": 26, "swivel": 10}.get(g, 20), {"culverin": 0.95, "mortar": 0.8, "swivel": 0.28}.get(g, 0.55), Vector3.UP, 180.0, 0.0, 0.3, Vector3(0, 0.3, 0), r * 1.5, r * 2.6, _mat(soft()))   # 연기 꼬리
	t.scale_amount_curve = _grow(1.0, 1.9)
	t.color_ramp = ramp([Color(0.95, 0.90, 0.82, 0.42), Color(0.82, 0.83, 0.85, 0.0)])
	n.add_child(t)
	add_child(n)
	return n


# ---------- 물에 떨어짐 ----------
## 폭발통·기뢰
func blast(at: Vector3, big := 1.0) -> void:
	var f := _part(26, 0.5, Vector3.UP, 80.0, 4.0, 22.0 * big, Vector3(0, 4, 0), 3.0 * big, 6.5 * big, _mat(soft(), true))
	f.damping_min = 14.0
	f.damping_max = 22.0
	f.color_ramp = ramp([Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.50, 0.12, 0.95), Color(0.5, 0.10, 0.03, 0.0)])
	_once(f, at + Vector3(0, 1, 0), 1.0)
	var s := _part(18, 4.2, Vector3.UP, 46.0, 3.0, 14.0 * big, Vector3(wind.x, 1.2, wind.y), 3.6 * big, 7.0 * big, _mat(soft()))
	s.damping_min = 4.0
	s.damping_max = 8.0
	s.scale_amount_curve = _grow(0.5, 2.0)
	s.color_ramp = ramp([Color(0.40, 0.26, 0.16, 0.9), Color(0.17, 0.15, 0.14, 0.75), Color(0.3, 0.3, 0.3, 0.0)])
	_once(s, at + Vector3(0, 1.5, 0))
	splash(at, 1.5 * big)
	hit(at + Vector3(0, 1.2, 0), Vector3.UP, null)
	ring(at, 15.0 * big, 1.4)
	flash(at + Vector3(0, 4, 0), Color(1.0, 0.62, 0.28), 14.0, 60.0, 0.35)


func splash(at: Vector3, big := 1.0) -> void:
	at.y = float(water.call(at))
	var c := _part(40, 1.7, Vector3.UP, 5.0, 6.0 * big, 20.0 * big, Vector3(0, -15, 0), 1.3 * big, 3.0 * big, _mat(foam_tex()))   # 곧게 솟는 물기둥
	c.scale_amount_curve = _grow(0.5, 1.5)
	c.color_ramp = ramp([Color(1, 1, 1, 0.95), Color(0.94, 0.98, 1.0, 0.85), Color(0.86, 0.94, 0.98, 0.0)])
	_once(c, at)
	var k := _part(30, 1.1, Vector3.UP, 50.0, 4.0 * big, 9.5 * big, Vector3(0, -13, 0), 0.8 * big, 2.0 * big, _mat(foam_tex()))   # 왕관처럼 퍼지는 물
	k.color_ramp = ramp([Color(1, 1, 1, 0.85), Color(0.9, 0.96, 1.0, 0.0)])
	_once(k, at)
	var m := _part(6, 2.4, Vector3.UP, 40.0, 0.5, 2.2, Vector3(wind.x * 0.8, -0.3, wind.y * 0.8), 2.0 * big, 4.0 * big, _mat(soft()))   # 바람에 날리는 물안개
	m.scale_amount_curve = _grow(0.5, 1.8)
	m.color_ramp = ramp([Color(0.95, 0.98, 1.0, 0.0), Color(0.95, 0.98, 1.0, 0.26), Color(0.95, 0.98, 1.0, 0.0)])
	_once(m, at + Vector3(0, 2.0, 0))
	ring(at, 7.5 * big, 2.2)


## 번지는 거품 고리
func ring(at: Vector3, r: float, secs: float) -> void:
	if rings.size() > (6 if low else 16):
		return
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foam_ring.gdshader")
	n.mesh = q
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at + Vector3(0, 0.25, 0)
	n.rotation.y = randf() * TAU
	add_child(n)
	rings.append([n, m, 0.0, secs, r])


# ---------- 배에 맞음 ----------
func hit(at: Vector3, out: Vector3, on: Node3D) -> void:
	var f := _part(6, 0.12, out, 40.0, 3.0, 14.0, Vector3.ZERO, 0.8, 2.0, _mat(soft(), true))
	f.color_ramp = ramp([Color(1.0, 0.92, 0.6, 1.0), Color(1.0, 0.4, 0.1, 0.0)])
	_once(f, at, 1.0)
	var s := _part(14, 2.8, out + Vector3(0, 0.4, 0), 34.0, 1.0, 7.0, Vector3(wind.x, 0.8, wind.y), 1.8, 3.6, _mat(soft()))
	s.scale_amount_curve = _grow(0.5, 1.9)
	s.damping_min = 2.0
	s.damping_max = 4.0
	s.color_ramp = ramp([Color(0.34, 0.27, 0.21, 0.75), Color(0.36, 0.33, 0.31, 0.42), Color(0.4, 0.4, 0.4, 0.0)])
	_once(s, at)
	var d := _part(16, 1.1, out + Vector3(0, 0.5, 0), 48.0, 4.0, 13.0, Vector3(0, -13, 0), 0.06, 0.24, _mat(null))   # 톱밥·작은 조각
	d.color_ramp = ramp([Color(0.40, 0.28, 0.17, 1.0), Color(0.22, 0.15, 0.10, 0.8)])
	_once(d, at)
	flash(at + out, Color(1.0, 0.56, 0.24), 4.0, 14.0, 0.12)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.26, 0.17, 0.10)
	wood.roughness = 0.9
	for i in (2 if low else 5):   # 빙글빙글 날아가 바다에 떨어지는 널빤지
		var n := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.5, 1.7), 0.07, randf_range(0.10, 0.22))
		b.material = wood
		n.mesh = b
		n.position = at
		add_child(n)
		chunks.append({"n": n, "v": (out + Vector3(randfn(0, 0.5), randf_range(0.5, 1.3), randfn(0, 0.5))) * randf_range(4.0, 9.0), "r": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "t": 0.0, "wet": false})
	if on:   # 포탄 자국: 배에 붙어 남는다
		var h := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * randf_range(1.1, 1.9)
		var m := StandardMaterial3D.new()
		m.albedo_texture = soft()
		m.albedo_color = Color(0.03, 0.02, 0.02, 1.0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material = m
		h.mesh = q
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(h)
		h.global_position = at + out * 0.12
		h.look_at(at + out * 3.0, Vector3.UP)
		h.add_to_group("shot_marks")


## 철벽 방어: 튕겨 나가는 불똥
func clang(at: Vector3, out: Vector3) -> void:
	var p := _part(26, 0.6, out + Vector3(0, 0.6, 0), 44.0, 8.0, 22.0, Vector3(0, -16, 0), 0.05, 0.16, _mat(null, true))
	p.color_ramp = ramp([Color(1.0, 0.95, 0.75, 1.0), Color(1.0, 0.5, 0.15, 0.0)])
	_once(p, at, 1.0)
	flash(at + out, Color(0.8, 0.9, 1.0), 5.0, 14.0, 0.14)


func _process(d: float) -> void:
	d = minf(d, 0.05)
	_wakes(d)
	for l in lights.duplicate():
		l[1] -= d
		(l[0] as OmniLight3D).light_energy = float(l[3]) * maxf(0.0, float(l[1]) / float(l[2]))
		if l[1] <= 0.0:
			l[0].queue_free()
			lights.erase(l)
	for r in rings.duplicate():
		r[2] += d
		var k: float = float(r[2]) / float(r[3])
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		(r[0] as Node3D).scale = Vector3.ONE * float(r[4]) * (0.15 + 0.85 * e)
		(r[0] as Node3D).position.y = float(water.call(r[0].position)) + 0.22
		(r[1] as ShaderMaterial).set_shader_parameter("age", k)
		if k >= 1.0:
			r[0].queue_free()
			rings.erase(r)
	for c in chunks.duplicate():
		c.t += d
		var n: Node3D = c.n
		if not c.wet:
			c.v.y -= 11.0 * d
			n.position += c.v * d
			n.rotation += c.r * d
			var w: float = float(water.call(n.position))
			if n.position.y < w:
				c.wet = true
				ring(Vector3(n.position.x, w, n.position.z), 1.6, 1.2)
		else:   # 물에 떠서 흔들리다 가라앉음
			n.position.y = float(water.call(n.position)) + 0.05 - maxf(0.0, c.t - 7.0) * 0.4
			n.rotation = Vector3(0.12 * sin(c.t * 1.7), n.rotation.y, 0.14 * sin(c.t * 1.3))
		if c.t > 10.0:
			n.queue_free()
			chunks.erase(c)
