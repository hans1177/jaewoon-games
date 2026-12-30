extends Node3D
## 3D 무대 연출: 이야기 장면 동안 카메라·빛·배를 넘겨받는다. 게임 값은 하나도 바꾸지 않고, 끝나면 배 자리·날씨 빛을 그대로 돌려놓는다.
## eve 폭풍 전야 · fire 불타는 배 · wreck 잔해 · seize 부두 눈높이 · dawn 출항 · farewell 이웃들의 배웅 · port 항구 훑기 · storm 폭풍 바다

var main: Node3D
var kind := ""
var t := 0.0
var shake := 0.0
var _quiet_camera := false
var saved: Dictionary = {}
var acts: Array = []        # 장면이 끝나면 지울 것
var fire_light: OmniLight3D
var debris: Array = []
var director := Callable()   # 조업처럼 화면이 카메라를 직접 잡을 때

# 빛: 하늘 위·지평선 색, 구름, 어두움, 해 색·세기·방향, 안개 색·농도, 하늘 밝기
const LOOK := {
	"fish": {"top": Color(0.20, 0.40, 0.70), "hor": Color(0.90, 0.80, 0.66), "cover": 0.45, "dark": 0.0, "sun_c": Color(1.0, 0.86, 0.66), "sun": 1.5, "rot": Vector3(-30, 118, 0), "fog": Color(0.82, 0.82, 0.80), "fd": 0.0006, "energy": 1.0, "amb": 1.0},
	"battle": {"top": Color(0.20, 0.30, 0.46), "hor": Color(0.86, 0.72, 0.56), "cover": 0.62, "dark": 0.18, "sun_c": Color(1.0, 0.84, 0.62), "sun": 1.45, "rot": Vector3(-26, 128, 0), "fog": Color(0.72, 0.68, 0.64), "fd": 0.0012, "energy": 0.9, "amb": 0.95},
	"battle_dusk": {"top": Color(0.15, 0.18, 0.36), "hor": Color(1.0, 0.54, 0.28), "cover": 0.55, "dark": 0.10, "sun_c": Color(1.0, 0.60, 0.32), "sun": 1.5, "rot": Vector3(-9, 118, 0), "fog": Color(0.78, 0.48, 0.36), "fd": 0.0013, "energy": 0.8, "amb": 0.9},
	"battle_night": {"top": Color(0.02, 0.04, 0.11), "hor": Color(0.10, 0.15, 0.26), "cover": 0.40, "dark": 0.55, "sun_c": Color(0.60, 0.72, 1.0), "sun": 0.62, "rot": Vector3(-34, 128, 0), "fog": Color(0.08, 0.12, 0.20), "fd": 0.0014, "energy": 0.35, "amb": 0.75},
	"battle_rain": {"top": Color(0.22, 0.27, 0.33), "hor": Color(0.50, 0.54, 0.57), "cover": 0.92, "dark": 0.55, "sun_c": Color(0.80, 0.85, 0.90), "sun": 0.7, "rot": Vector3(-42, 100, 0), "fog": Color(0.46, 0.51, 0.55), "fd": 0.0032, "energy": 0.75, "amb": 1.0},
	"battle_storm": {"top": Color(0.09, 0.12, 0.18), "hor": Color(0.27, 0.31, 0.36), "cover": 0.96, "dark": 0.95, "sun_c": Color(0.62, 0.70, 0.84), "sun": 0.42, "rot": Vector3(-40, 80, 0), "fog": Color(0.23, 0.27, 0.32), "fd": 0.0030, "energy": 0.5, "amb": 0.8},
	"battle_fog": {"top": Color(0.58, 0.63, 0.67), "hor": Color(0.74, 0.77, 0.78), "cover": 0.80, "dark": 0.10, "sun_c": Color(0.98, 0.94, 0.86), "sun": 0.75, "rot": Vector3(-30, 128, 0), "fog": Color(0.72, 0.75, 0.76), "fd": 0.0085, "energy": 0.9, "amb": 1.1},
	"fest": {"top": Color(0.06, 0.09, 0.24), "hor": Color(0.62, 0.36, 0.30), "cover": 0.35, "dark": 0.12, "sun_c": Color(0.62, 0.66, 1.0), "sun": 0.55, "rot": Vector3(-42, 36, 0), "fog": Color(0.24, 0.20, 0.30), "fd": 0.0012, "energy": 0.9, "amb": 0.85},
	"port": {"energy": 1.0, "sun": 1.0, "amb": 1.0},
	"walk": {"energy": 1.0, "sun": 1.0, "amb": 1.0},
	"eve": {"top": Color(0.16, 0.18, 0.36), "hor": Color(0.96, 0.52, 0.30), "cover": 0.62, "dark": 0.18, "sun_c": Color(1.0, 0.58, 0.32), "sun": 0.85, "rot": Vector3(-9, 58, 0), "fog": Color(0.70, 0.44, 0.36), "fd": 0.0014, "energy": 0.66, "amb": 0.75},
	"fire": {"top": Color(0.02, 0.03, 0.08), "hor": Color(0.07, 0.08, 0.14), "cover": 0.8, "dark": 0.9, "sun_c": Color(0.45, 0.56, 0.85), "sun": 0.10, "rot": Vector3(-38, 150, 0), "fog": Color(0.05, 0.05, 0.08), "fd": 0.0022, "energy": 0.10, "amb": 0.22},
	"wreck": {"top": Color(0.05, 0.07, 0.13), "hor": Color(0.20, 0.22, 0.28), "cover": 0.85, "dark": 0.7, "sun_c": Color(0.55, 0.64, 0.85), "sun": 0.24, "rot": Vector3(-24, 150, 0), "fog": Color(0.15, 0.18, 0.23), "fd": 0.006, "energy": 0.24, "amb": 0.4},
	"seize": {"top": Color(0.36, 0.42, 0.50), "hor": Color(0.66, 0.66, 0.64), "cover": 0.86, "dark": 0.4, "sun_c": Color(0.90, 0.88, 0.84), "sun": 0.8, "rot": Vector3(-30, 66, 0), "fog": Color(0.60, 0.61, 0.62), "fd": 0.0022, "energy": 0.8, "amb": 1.0},
	"dawn": {"top": Color(0.30, 0.44, 0.68), "hor": Color(1.0, 0.76, 0.52), "cover": 0.36, "dark": 0.0, "sun_c": Color(1.0, 0.80, 0.58), "sun": 1.6, "rot": Vector3(-13, 24, 0), "fog": Color(0.96, 0.80, 0.66), "fd": 0.0005, "energy": 1.05, "amb": 1.1},
	"farewell": {"top": Color(0.24, 0.36, 0.60), "hor": Color(1.0, 0.72, 0.48), "cover": 0.42, "dark": 0.0, "sun_c": Color(1.0, 0.74, 0.50), "sun": 1.5, "rot": Vector3(-15, 34, 0), "fog": Color(0.92, 0.72, 0.58), "fd": 0.0011, "energy": 0.95, "amb": 0.9},
	"storm": {"top": Color(0.10, 0.14, 0.20), "hor": Color(0.26, 0.30, 0.35), "cover": 0.95, "dark": 0.95, "sun_c": Color(0.62, 0.70, 0.82), "sun": 0.35, "rot": Vector3(-40, 80, 0), "fog": Color(0.24, 0.28, 0.33), "fd": 0.003, "energy": 0.5, "amb": 0.7},
}


func _exit_tree() -> void:
	if main and main.bow_spray: main.bow_spray.visible = true


func active() -> bool:
	return kind != ""


func start(k: String) -> void:
	if k == "":
		_stop()
		return
	if not LOOK.has(k) or k == kind:
		return
	if kind == "":
		saved = {"pos": main.ship.position, "head": main.ship_heading, "speed": main.ship_speed, "rot": main.local_sun.rotation_degrees, "sea": main.sea_state}
	_clear()
	kind = k
	_quiet_camera = OS.has_feature("mobile") or bool(L._load_settings().get("reduce_motion", false))
	t = 0.0
	shake = 0.0
	_light(LOOK[k])
	main.ship.visible = k != "wreck"
	if main.bow_spray: main.bow_spray.visible = k in ["storm", "port"]   # 가까이서 보면 뭉친 솜처럼 보인다
	main.ship_speed = 0.0
	match k:
		"eve":
			_ship(Vector3(14, 0, -212), PI * 0.5)
		"fire":
			_ship(Vector3(0, 0, 90), 0.7)
			_burn()
			shake = 1.0
		"battle", "battle_dusk", "battle_night", "battle_rain", "battle_storm", "battle_fog":
			_ship(Vector3(0, 0, 1500), 0.0)
			var sea: float = {"battle_storm": 1.75, "battle_rain": 1.25, "battle_fog": 0.6}.get(k, 1.0)
			main.sea_state = sea
			main.ocean_mat.set_shader_parameter("sea_state", sea)
		"fish":
			_ship(Vector3(0, 0, 40), 0.35)
		"wreck":
			_debris()
		"dawn":
			_ship(Vector3(-4, 0, -186), PI)
			main.ship_speed = 5.0
		"farewell":
			_ship(Vector3(70, 0, -120), PI)
		"storm":
			_ship(Vector3(0, 0, 120), 0.4)
			main.sea_state = 1.9
			main.ocean_mat.set_shader_parameter("sea_state", 1.9)


## 배웅 나온 이웃 여섯: 한 화면 틀에 한 명씩 만들어 끊기지 않게 한다. 차림은 부두 주민과 같은 규칙(port_folk.look)
const BYE := [["wave", -4.4, 13.4, 6], ["clap", -2.6, 12.5, -4], ["wave", -0.9, 13.6, 0], ["idle", 0.9, 12.7, -10], ["wave", 2.5, 13.5, -14], ["idle_b", -6.2, 12.6, 14]]
func _neighbor() -> void:
	var folk: Node3D = main.port_root.get_node_or_null("PortFolk") if main.port_root else null
	var n := acts.size()
	if folk == null or n >= (4 if folk.low else BYE.size()): return
	var b: Array = BYE[n]
	var m = load("res://scripts/human.gd").new()
	add_child(m)
	acts.append(m)
	m.build(folk.look(n, "walk"))
	m.scale *= 1.12
	m.global_position = folk.global_position + Vector3(b[1], 0, b[2])
	m.rotation_degrees.y = b[3]
	m.alive(Callable(), true)
	m.play(b[0], 0.0)


func _ship(p: Vector3, h: float) -> void:
	main.ship.position = Vector3(p.x, main.ship.position.y, p.z)
	main.ship_heading = h
	main.trail.clear()


func _light(k: Dictionary) -> void:
	main.local_weather_day = -1
	main._refresh_local_weather()
	var env: Environment = main.local_environment
	var sun: DirectionalLight3D = main.local_sun
	env.background_energy_multiplier = float(k.energy)
	if not k.has("top"):
		sun.rotation_degrees = saved.rot
		return
	var sm := env.sky.sky_material as ShaderMaterial
	sm.set_shader_parameter("top", k.top)
	sm.set_shader_parameter("horizon", k.hor)
	sm.set_shader_parameter("cover", k.cover)
	sm.set_shader_parameter("dark", k.dark)
	env.fog_light_color = k.fog
	env.fog_density = k.fd
	env.ambient_light_energy *= float(k.amb)
	sun.light_color = k.sun_c
	sun.light_energy = k.sun
	sun.rotation_degrees = k.rot
	main.ocean_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)


func _stop() -> void:
	if main.bow_spray: main.bow_spray.visible = true
	if kind == "":
		return
	_clear()
	kind = ""
	director = Callable()
	main.ship.visible = true
	main.ship.position = saved.pos
	main.ship_heading = saved.head
	main.ship_speed = 0.0
	main.ship.rotation = Vector3(0, main.ship_heading, 0)
	main.trail.clear()
	main.local_sun.rotation_degrees = saved.rot
	main.local_environment.background_energy_multiplier = 1.0
	main.ocean_mat.set_shader_parameter("sun_dir", main.local_sun.global_transform.basis.z)
	main.local_weather_day = -1
	main._refresh_local_weather()
	main.cam.position = Vector3.ZERO   # 다음 프레임에 배 뒤로 바로 돌아간다
	main.cam.fov = 55.0


func _clear() -> void:
	for a in acts:
		if is_instance_valid(a):
			a.queue_free()
	acts.clear()
	debris.clear()
	fire_light = null


## 불: 갑판 네 곳과 돛대에서 오르는 불길, 짙은 연기 기둥, 튀는 불티, 흔들리는 불빛
func _burn() -> void:
	var L_: float = main.ship_length
	for z in [-0.30, -0.08, 0.14, 0.34]:
		_puff(Vector3(randf_range(-1, 1), L_ * 0.10, z * L_), 46, 1.15, Vector2(4.0, 8.5), Vector2(2.2, 4.8), [Color(1.0, 0.86, 0.42, 0.95), Color(1.0, 0.42, 0.10, 0.75), Color(0.35, 0.05, 0.02, 0.0)], true, 2.2)
	for h in [0.30, 0.48, 0.62]:
		_puff(Vector3(0, L_ * h, L_ * (0.18 - h * 0.35)), 26, 0.9, Vector2(3.0, 6.5), Vector2(1.6, 3.4), [Color(1.0, 0.80, 0.36, 0.9), Color(1.0, 0.34, 0.08, 0.65), Color(0.3, 0.04, 0.02, 0.0)], true, 1.6)
	_puff(Vector3(0, L_ * 0.42, 0), 60, 6.5, Vector2(6.0, 10.0), Vector2(7.0, 15.0), [Color(0.30, 0.12, 0.06, 0.0), Color(0.09, 0.075, 0.075, 0.62), Color(0.04, 0.04, 0.05, 0.0)], false, 3.5)
	_puff(Vector3(0, L_ * 0.25, 0), 110, 3.2, Vector2(7.0, 17.0), Vector2(0.12, 0.32), [Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.5, 0.15, 1.0), Color(1.0, 0.2, 0.05, 0.0)], true, 6.0)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.52, 0.20)
	fire_light.omni_range = 120.0
	fire_light.omni_attenuation = 1.1
	fire_light.position = Vector3(0, L_ * 0.38, 0)
	main.ship.add_child(fire_light)
	acts.append(fire_light)


func _puff(at: Vector3, n: int, life: float, vel: Vector2, size: Vector2, cols: Array, add: bool, box: float, on: Node3D = null) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(6, n / 2) if main.quality == "low" else n
	p.lifetime = life
	p.preprocess = life * 0.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(box, 0.5, box)
	p.direction = Vector3(0.18, 1, 0)
	p.spread = 14.0
	p.gravity = Vector3(1.4, 1.0, 0.0)
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	p.angle_max = 360.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.45))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(1, 0.15 if add else 1.6))
	c.max_value = 1.6
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, cols[0])
	g.set_color(1, cols[2])
	g.add_point(0.4, cols[1])
	p.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	m.albedo_texture = _smoke_tex()
	q.material = m
	p.mesh = q
	p.position = at
	(on if on else main.ship).add_child(p)
	acts.append(p)
	return p

## 몽글몽글한 덩어리 무늬(동그라미 한 장이면 풍선처럼 보인다)
static var _tex: ImageTexture
static func _smoke_tex() -> ImageTexture:
	if _tex == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.045
		n.fractal_octaves = 4
		var im := Image.create(96, 96, true, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var d := Vector2(x - 47.5, y - 47.5).length() / 47.5
				var a := clampf((1.0 - d) * 1.5 - 0.25 + n.get_noise_2d(x, y) * 0.95, 0.0, 1.0) * smoothstep(1.0, 0.7, d)
				im.set_pixel(x, y, Color(1, 1, 1, a))
		im.generate_mipmaps()
		_tex = ImageTexture.create_from_image(im)
	return _tex


## 잔해: 물 위에 흩어진 널판·궤짝·통. 한가운데에 유품처럼 떠 있는 널빤지 하나
func _debris() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.24, 0.17, 0.11)
	wood.roughness = 0.9
	var char_ := wood.duplicate() as StandardMaterial3D
	char_.albedo_color = Color(0.07, 0.06, 0.055)
	for i in 26:
		var n := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(1.2, 5.5), 0.16, randf_range(0.28, 0.6)) if i % 5 != 0 else Vector3(0.45, 0.45, randf_range(5, 9))
		n.mesh = b
		n.material_override = char_ if i % 3 == 0 else wood
		var r := 2.5 + sqrt(randf()) * 26.0
		var a := randf() * TAU
		n.position = Vector3(cos(a) * r, 0, 90 + sin(a) * r)
		n.rotation.y = randf() * TAU
		add_child(n)
		acts.append(n)
		debris.append([n, randf() * TAU])
	for i in 4:
		var c: Node3D = main._place("res://assets/shared/naval/crate.glb", Vector3(randf_range(-14, 14), 0, 90 + randf_range(-14, 10)), randf() * 360.0, 1.7, self)
		if c:
			acts.append(c)
			debris.append([c, randf() * TAU])


## 매 프레임: 카메라 길. main 의 물리 처리 끝에서 부른다.
func drive(d: float) -> void:
	t += d
	if director.is_valid():
		director.call(d)
		return
	var cam: Camera3D = main.cam
	var s: Vector3 = main.ship.position
	var e := 1.0 - exp(-t * 0.35)   # 처음엔 빨리, 점점 느리게
	var pos := cam.position
	var look := s
	var fov := 50.0
	match kind:
		"eve":   # 부두 끝에서 배 쪽으로 미끄러지며 돛대를 올려다봄
			pos = Vector3(-62, 9.5, -196).lerp(Vector3(-24, 6.0, -190), e)
			look = s + Vector3(2, 9.0, 0).lerp(Vector3(0, 13.0, 0), e)
			fov = lerpf(52.0, 42.0, e)
		"fire":   # 낮은 물높이에서 돌며 다가감, 배는 기울며 가라앉음
			var a := 0.9 + t * 0.05
			var r := lerpf(66.0, 47.0, e)
			pos = s + Vector3(cos(a) * r, 5.0 + 3.5 * e, sin(a) * r)
			look = Vector3(s.x, 9.0, s.z)
			fov = 48.0
			main.ship.rotation.z = lerp_angle(main.ship.rotation.z, 0.30 * minf(1.0, t / 16.0), 0.5)
			main.ship.rotation.x = lerp_angle(main.ship.rotation.x, -0.16 * minf(1.0, t / 14.0), 0.5)
			main.ship.position.y = float(main._wave_height(Vector2(s.x, s.z), Time.get_ticks_msec() / 1000.0).h) - minf(3.4, t * 0.15)
			if fire_light:
				fire_light.light_energy = 9.0 + 3.0 * sin(t * 13.0) + 2.0 * sin(t * 23.7)
		"wreck":
			pos = Vector3(-7, 5.5, 104).lerp(Vector3(-2.5, 2.1, 97), e)
			look = Vector3(0, 0.2, 90)
			fov = 44.0
		"seize":   # 부두 위 사람 눈높이로 마을을 향해 천천히
			pos = Vector3(-34, 6.4, -231).lerp(Vector3(-20, 6.0, -240), e)
			look = Vector3(-4, 8.0, -300)
			fov = 46.0
		"dawn":   # 배 뒤에서 함께 해 뜨는 먼바다로 나아간다(옆에서 보던 것은 뿌연 언덕만 남았다: 오너 2026-12-27 17:51)
			var u := 1.0 - exp(-t * 0.12)
			pos = s + Vector3(lerpf(-24.0, -20.0, u), lerpf(5.0, 11.0, u), lerpf(-44.0, -64.0, u))
			look = s + Vector3(lerpf(0.0, 5.0, u), 12.0, 20.0)
			fov = lerpf(50.0, 46.0, u)
			main.ship_speed = move_toward(main.ship_speed, 7.0, d * 0.8)
		"farewell":   # 멀어지는 배 위에서 부두를 돌아본다
			_neighbor()
			var q: Vector3 = main.port_root.get_node("PortFolk").global_position if main.port_root and main.port_root.has_node("PortFolk") else Vector3(0, 2.5, -260)
			pos = q + Vector3(-0.6, 1.5, 21.5).lerp(Vector3(-2.4, 2.6, 27.0), 1.0 - exp(-t * 0.10))
			look = q + Vector3(-2.6, 0.1, 12.5)
			fov = 40.0
		"storm":
			var a2 := 2.4 + t * 0.03
			pos = s + Vector3(cos(a2) * 44.0, 7.0, sin(a2) * 44.0)
			look = s + Vector3(0, 7, 0)
			shake = maxf(shake, 0.25)
		_:   # port: 물 위에서 항구를 옆으로 훑음
			pos = Vector3(-88.0 + 34.0 * e + t * 0.4, 16.0 - 3.0 * e, -168.0 - 8.0 * e)
			look = Vector3(6, 13, -292)
			fov = 46.0
	if kind in ["wreck", "fire", "storm", "dawn"]:   # 카메라가 물속에 잠기지 않게
		pos.y = maxf(pos.y, float(main._wave_height(Vector2(pos.x, pos.z), Time.get_ticks_msec() / 1000.0).h) + 1.4)
	for b in debris:
		var n: Node3D = b[0]
		var w := float(main._wave_height(Vector2(n.position.x, n.position.z), Time.get_ticks_msec() / 1000.0).h)
		n.position.y = w + 0.05
		n.rotation.x = 0.10 * sin(t * 0.9 + b[1])
		n.rotation.z = 0.12 * sin(t * 0.7 + b[1] * 2.0)
	shake = maxf(0.0, shake - d * 0.35)
	if shake > 0.0 and not _quiet_camera:
		pos += Vector3(sin(t * 31.0), sin(t * 37.0), sin(t * 29.0)) * shake * 0.35
	look.y -= pos.distance_to(look) * tan(deg_to_rad(fov * 0.5)) * 0.42   # 아래쪽 말 판에 가리지 않게 주인공을 화면 위쪽에
	cam.position = pos
	cam.fov = fov
	cam.look_at(look, Vector3.UP)
