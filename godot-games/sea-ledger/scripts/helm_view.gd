extends Control
## 직접 몰기(오너 2026-12-28 01:12 "항해시 미니게임 안 나와?"): 바람을 읽고 키를 돌려 부표 사이를 지난다.
## 바람·암초·해류 셈은 원판 Helm.luau 그대로(맞바람 0.1 ~ 옆바람 1.0, 암초 0.45배, 해류 1.3배).
## 다섯 문을 모두 지나면 원판 「순풍」 사건과 같은 값(하루 단축)을 준다. 놓쳐도 잃는 것은 없다.
signal finished(all: bool)
const Kit = preload("res://scripts/sea_kit.gd")
const BASE_GATES := 5
var gate_count := BASE_GATES
var gate_flash := 0.0
var ring_streak := 0
const WIDE := 13.0
var main: Node3D
var stage: Node3D
var pad: Control
var hud: Control
var t := 0.0
var left := 75.0
var gates: Array = []          # {p, dir, n, state}
var reefs: Array = []
var lanes: Array = []
var at := 0
var got := 0
var turn_v := 0.0
var wind := 0.0                # 바람이 불어오는 쪽(배 머리와 같은 각)
var msg := ""
var msg_t := 0.0
var done := false
var was: Array = []
var phase := "count"
var guided_ship: Node3D
var guided_bearing := 0.0
var guided_origin := Vector3.ZERO
var guided_aim_time := 0.0
var guided_engaged := false
var guided_preview_ready := false
var guided_warned := false

func open(guided_battle := false, distance_km := 0.0) -> void:
	gate_count = course_gates(distance_km)
	left = 75.0 + float(gate_count - BASE_GATES) * 13.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	main = get_tree().current_scene
	main.cine("fish")
	main.cinema.director = _drive
	main.helm_visual = true
	tree_exiting.connect(func():
		if is_instance_valid(main): main.helm_visual = false)
	load("res://scripts/quiet.gd").hush(self, get_tree().root, true)
	stage = Node3D.new()
	main.add_child(stage)
	was = [main.ship.position, main.ship_heading]
	main.ship.position = Vector3(0, main.ship.position.y, 260)   # 항구를 등지고 난바다로
	main.ship_heading = PI + randf_range(-0.2, 0.2)
	main.ship_speed = 6.0
	var h: float = main.ship_heading
	wind = h + PI + randf_range(-1.1, 1.1)   # 대체로 뒤에서 분다
	var p := Vector3(main.ship.position.x, 0, main.ship.position.z)
	var dir := h
	for i in gate_count:
		dir += randf_range(-0.42, 0.42)
		p += _fwd(dir) * (95.0 if i == 0 else 88.0)
		_gate(p, dir)
		if i % 2 == 1: _reef(p - _fwd(dir) * 44.0 + _fwd(dir + PI * 0.5) * randf_range(-10, 10))
		if i > 0 and i % 2 == 0: _lane(p - _fwd(dir) * 48.0, dir)
	pad = load("res://scripts/play_pad.gd").new()
	pad.look_drag = false
	add_child(pad)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var q := UISkin.button(L.t("HM2_SKIP"), "paper", Vector2(120, 46))
	q.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	q.offset_left = -134
	q.offset_right = -14
	q.offset_top = 12
	q.offset_bottom = 58
	q.pressed.connect(_end)
	add_child(q)
	if guided_battle: _spawn_guided_pirate()
	_say(L.t("HM2_PIRATE_LOOKOUT" if is_instance_valid(guided_ship) else "HM2_START"), 4.0 if is_instance_valid(guided_ship) else 3.5)
	Sfx.play("bell", 0.0)

# 실제 항로 거리로 체험 길이만 조절한다. 원판 항해 일수·보상은 그대로.
static func course_gates(km: float) -> int:
	return BASE_GATES + int(km >= 1500.0) + int(km >= 3500.0) + int(km >= 6000.0) + int(km >= 9000.0)

func _fwd(a: float) -> Vector3: return Vector3(-sin(a), 0, -cos(a))
func _water(x: float, z: float) -> float: return float(main._wave_height(Vector2(x, z), Time.get_ticks_msec() / 1000.0).h)

func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _gate(p: Vector3, dir: float) -> void:
	var l: Array = []
	for sd: float in [-1.0, 1.0]:
		var n := Node3D.new()
		stage.add_child(n)
		n.position = p + _fwd(dir + PI * 0.5) * WIDE * sd
		var b: Node3D = Kit.barrel(false)
		b.scale = Vector3.ONE * 2.6
		n.add_child(b)
		var pole := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.10
		cy.bottom_radius = 0.16
		cy.height = 8.0
		pole.mesh = cy
		pole.material_override = _mat(Color(0.42, 0.28, 0.16))
		pole.position.y = 4.5
		n.add_child(pole)
		var fl := MeshInstance3D.new()
		var qm := BoxMesh.new()
		qm.size = Vector3(2.8, 1.7, 0.06)
		fl.mesh = qm
		fl.material_override = _mat(Color(0.82, 0.16, 0.10) if sd < 0 else Color(0.12, 0.40, 0.78), 0.5)
		fl.position = Vector3(1.4, 7.4, 0)
		fl.name = "Flag"
		n.add_child(fl)
		l.append(n)
	gates.append({"p": p, "dir": dir, "n": l, "state": 0})

func _reef(p: Vector3) -> void:
	for i in 5:
		var r := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radial_segments = 9
		s.rings = 5
		r.mesh = s
		r.material_override = _mat(Color(0.16, 0.15, 0.14))
		stage.add_child(r)
		r.position = p + Vector3(randf_range(-6, 6), -0.4, randf_range(-6, 6))
		r.scale = Vector3(randf_range(3, 6), randf_range(2.5, 5.5), randf_range(3, 6))
		r.rotation = Vector3(randf() * 0.5, randf() * TAU, randf() * 0.5)
	reefs.append(p)

func _lane(p: Vector3, dir: float) -> void:   # 해류: 물 위를 흐르는 밝은 화살 무늬
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(16, 62)
	m.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nvoid fragment(){ vec2 u = UV; float v = fract(u.y * 7.0 + TIME * 1.6 + abs(u.x - 0.5) * -1.2); float a = smoothstep(0.55, 0.75, v) * (1.0 - smoothstep(0.85, 1.0, v)); float e = smoothstep(0.0, 0.18, u.x) * smoothstep(1.0, 0.82, u.x) * smoothstep(0.0, 0.1, u.y) * smoothstep(1.0, 0.9, u.y); ALBEDO = vec3(0.55, 0.95, 1.0); ALPHA = (a * 0.55 + 0.10) * e; }"
	m.material_override = sm
	stage.add_child(m)
	m.position = p + Vector3(0, 1.3, 0)
	m.rotation.y = dir
	lanes.append({"p": p, "dir": dir, "n": m})

static func polar(a: float) -> float:   # 원판 Helm.polar
	var d := rad_to_deg(absf(wrapf(a, -PI, PI)))
	if d < 30.0: return 0.1
	if d < 60.0: return 0.1 + (d - 30.0) / 30.0 * 0.6
	if d < 100.0: return 0.7 + (d - 60.0) / 40.0 * 0.3
	if d < 150.0: return 1.0
	return 1.0 - (d - 150.0) / 30.0 * 0.15

func _drive(d: float) -> void:
	d = minf(d, 0.05)
	t += d
	msg_t -= d
	gate_flash = maxf(0.0, gate_flash - d)
	var ship: Node3D = main.ship
	var st: Vector2 = pad.move if is_instance_valid(pad) else Vector2.ZERO
	if not done:
		left -= d
		var want := st.x * 0.62
		turn_v = lerpf(turn_v, want, 1.0 - exp(-d * 2.6))   # 키를 돌리면 배가 천천히 따라 돈다
		main.ship_heading -= turn_v * d
		main.lean = turn_v
		var eff: float = polar(main.ship_heading - wind)
		var top := 17.0 * lerpf(0.45, 1.0, eff) * (1.0 + 0.25 * maxf(0.0, st.y))
		for r in reefs:
			if Vector2(ship.position.x - r.x, ship.position.z - r.z).length() < 15.0:
				top *= 0.45
				if msg_t <= 0.0:
					_say(L.t("HM2_REEF"), 1.4)
					Sfx.play("hull_hit", 0.0)
		for q in lanes:
			var rel := Vector3(ship.position.x - q.p.x, 0, ship.position.z - q.p.z)
			if absf(rel.dot(_fwd(q.dir + PI * 0.5))) < 9.0 and absf(rel.dot(_fwd(q.dir))) < 31.0:
				top *= 1.3
				if msg_t <= 0.0: _say(L.t("HM2_LANE"), 1.2)
		main.ship_speed = move_toward(main.ship_speed, top, d * 5.0)
		if at < gates.size():
			var g: Dictionary = gates[at]
			var rel := Vector3(ship.position.x - g.p.x, 0, ship.position.z - g.p.z)
			if rel.dot(_fwd(g.dir)) > 0.0:   # 문이 선 줄을 넘었다
				var ok := absf(rel.dot(_fwd(g.dir + PI * 0.5))) < WIDE + 1.5
				g.state = 1 if ok else -1
				got += int(ok)
				at += 1
				_say(L.t("HM2_OK") if ok else L.t("HM2_MISS"), 1.0)
				if ok:
					ring_streak += 1
					gate_flash = 0.65
					Sfx.play("whoosh", -8.0, 1.15)
					Sfx.play("ring", 3.0, 1.0 + 0.05 * float(mini(ring_streak - 1, 4)))
				else:
					ring_streak = 0
					Sfx.play("drop", 3.0)
				for n in g.n: (n.get_node("Flag") as MeshInstance3D).material_override = _mat(Color(0.95, 0.76, 0.26) if ok else Color(0.35, 0.35, 0.36), 1.0 if ok else 0.0)
		if at >= gates.size() or left <= 0.0: _end()
	for g in gates:
		for n in g.n:
			n.position.y = _water(n.position.x, n.position.z) - 0.2
			n.rotation.z = 0.10 * sin(t * 1.3 + n.position.x)
	_update_guided_pirate(d)
	_camera(d)
	if is_instance_valid(hud): hud.queue_redraw()

## 길잡이 첫 해전 예고: 원래 배 자산의 지역별 외형만 보여 준다. 충돌체·전투·보상은 없다.
func _spawn_guided_pirate() -> void:
	var port: Dictionary = GameState.port(GameState.port_id)
	var lo := float(port.get("lon", -9.0))
	var la := float(port.get("lat", 38.0))
	var id := "caravel"
	if lo > 125.0 and la > 25.0: id = "kobaya"
	elif lo > 95.0 and la < 20.0: id = "prau"
	elif lo > 95.0: id = "kobaya"
	elif lo > 40.0: id = "sambuk"
	var path := "res://assets/ships/%s.glb" % id
	if not ResourceLoader.exists(path): path = "res://assets/ships/caravel.glb"
	if not ResourceLoader.exists(path): return  # 예고 외형이 없어도 원래 지도 조우는 진행한다.
	var scene := load(path) as PackedScene
	if scene == null: return
	guided_ship = Node3D.new()
	stage.add_child(guided_ship)
	var model := scene.instantiate() as Node3D
	if model == null: return
	guided_ship.add_child(model)
	guided_preview_ready = true
	main._fix_roblox_colors(model)
	var bb: AABB = main._aabb(model)
	var ln := 31.0
	model.scale = Vector3.ONE * (ln / maxf(0.01, maxf(bb.size.x, bb.size.z)))
	bb = main._aabb(model)
	if bb.size.x > bb.size.z:
		model.rotation_degrees.y = 90.0
		bb = main._aabb(model)
	model.position -= Vector3(bb.get_center().x, bb.position.y + minf(bb.size.y * 0.10, ln * 0.040), bb.get_center().z)
	# 기존 해전과 같은 해적 깃발과 바람 셰이더. 저비용 단일 메시.
	var flag := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(5.2, 3.2)
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.subdivide_width = 14
	mesh.subdivide_depth = 5
	mesh.center_offset = Vector3(2.6, 0, 0)
	flag.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flag_wave.gdshader")
	mat.set_shader_parameter("tex", load("res://assets/ui/flags/pirate.png"))
	flag.material_override = mat
	flag.position = Vector3(0, bb.size.y * 0.90, -ln * 0.02)
	guided_ship.add_child(flag)
	guided_bearing = float(main.ship_heading)
	guided_origin = main.ship.position
	_update_guided_pirate(0.0)

func _update_guided_pirate(d: float) -> void:
	if not is_instance_valid(guided_ship): return
	# 처음 본 자리에서 바다 위로 다가온다. 사용자 배의 방향을 따라 회전시키지 않는다.
	# 선수 방향이 아니라 실제 상대 위치로 접근해야 하며, 돌아가거나 키를 놓으면 그냥 지나친다.
	var s: Vector3 = main.ship.position
	var approach := smoothstep(0.0, 24.0, t)
	var dist := lerpf(390.0, 145.0, approach)
	var p := guided_origin + _fwd(guided_bearing + 0.27) * dist
	p.y = _water(p.x, p.z)
	guided_ship.position = p
	guided_ship.rotation = Vector3(0.025 * sin(t * 1.1), guided_bearing + PI - 0.35, 0.045 * sin(t * 0.7))
	if done: return
	if not guided_warned and t >= 4.0 and msg_t <= 0.0:
		guided_warned = true
		_say(L.t("HM2_PIRATE_LOOKOUT"), 4.0)
	var rel := Vector3(p.x - s.x, 0, p.z - s.z)
	# 게임의 시각적 조우 범위: 가까운 배를 향한 방향이 한동안 유지될 때 한 번만 전투로 넘긴다.
	var heading := _fwd(float(main.ship_heading))
	var aiming := t >= 4.0 and rel.length() <= 155.0 and rel.length() > 1.0 and heading.dot(rel.normalized()) >= cos(deg_to_rad(12.0))
	guided_aim_time = guided_aim_time + d if aiming else 0.0
	if guided_aim_time >= 0.65 and not guided_engaged:
		guided_engaged = true
		_end()

func _camera(d: float) -> void:
	var cam: Camera3D = main.cam
	var s: Vector3 = main.ship.position
	var f := _fwd(main.ship_heading)
	var speed_fx := smoothstep(0.0, 1.0, clampf((float(main.ship_speed) - 6.0) / 16.0, 0.0, 1.0))
	var eye := s - f * float(main.ship_length) * lerpf(1.15, 1.0, speed_fx) + Vector3(0, float(main.ship_length) * lerpf(0.52, 0.41, speed_fx), 0) + _fwd(main.ship_heading + PI * 0.5) * turn_v * 6.0
	cam.position = cam.position.lerp(eye, 1.0 - exp(-d * 3.4)) if cam.position.distance_to(eye) < 80.0 else eye
	cam.look_at(s + f * 34.0 + Vector3(0, 3.0, 0), Vector3.UP)
	cam.fov = lerpf(cam.fov, 60.0 + 14.0 * speed_fx, 1.0 - exp(-d * 3.0))

func _say(s: String, secs: float) -> void:
	msg = s
	msg_t = secs

func _end() -> void:
	if done: return
	done = true
	var all := got >= gate_count
	_say(L.t("HM2_PIRATE_FIGHT") if guided_engaged else (L.t("HM2_PIRATE_AVOID") if is_instance_valid(guided_ship) else (L.t("HM2_ALL") if all else L.t("HM2_SOME", {"n": got, "all": gate_count}))), 2.4)
	Sfx.play("win" if all else "accept", 0.0)
	pad.visible = false
	await get_tree().create_timer(2.2).timeout
	stage.queue_free()
	main.lean = 0.0
	main.helm_visual = false
	main.ship.position = was[0]
	main.ship_heading = was[1]
	main.ship_speed = 0.0
	main.cine("")
	finished.emit(all)
	queue_free()

func _txt(p: Vector2, s: String, fs: int, c: Color, mid := false) -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	if mid: p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	hud.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.05, 0.04, 0.03, 0.9 * c.a))
	hud.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

## Screen-space ring projected from the actual gate plane; it is not an extra collider.
func _draw_gate_ring(nar: bool) -> void:
	if at >= gates.size(): return
	var g: Dictionary = gates[at]
	var cam: Camera3D = main.cam
	var p: Vector3 = g.p
	var distance: float = p.distance_to(main.ship.position)
	if distance < 22.0 or distance > 175.0: return
	var side := _fwd(float(g.dir) + PI * 0.5)
	var center := p + Vector3.UP * 10.0
	var scale_ui := size / get_viewport_rect().size
	var points := PackedVector2Array()
	var count := 24 if nar else 40
	for j in count + 1:
		var a := TAU * float(j) / float(count)
		var w := center + side * cos(a) * WIDE + Vector3.UP * sin(a) * 10.0
		if cam.is_position_behind(w): return
		points.append(cam.unproject_position(w) * scale_ui)
	var alpha := 0.62 + 0.16 * sin(t * 4.0)
	hud.draw_polyline(points, Color(0.6, 0.38, 0.10, alpha * 0.38), 7.0 if nar else 9.0, true)
	hud.draw_polyline(points, Color(1.0, 0.83, 0.38, alpha), 2.8 if nar else 3.5, true)

func _draw_hud() -> void:
	var nar := UISkin.small()
	var w := size.x
	# 가장자리 얇은 물안개 흐름: 고속에서만, 중앙 시야를 가리지 않는다.
	var speed_fx := smoothstep(0.0, 1.0, clampf((float(main.ship_speed) - 10.0) / 12.0, 0.0, 1.0))
	if speed_fx > 0.01:
		for j in 8:
			var side := -1.0 if j % 2 == 0 else 1.0
			var flow := fposmod(t * (1.4 + speed_fx * 2.4) + j * 0.271, 1.0)
			var x := w * lerpf(0.14, 0.01, flow)
			var y := size.y * (0.34 + fposmod(j * 0.173, 0.28))
			var a := Vector2(x if side < 0.0 else w - x, y)
			var b := a + Vector2(side * w * (0.012 + speed_fx * 0.025), (y - size.y * 0.5) * 0.09)
			hud.draw_line(a, b, Color(0.78, 0.93, 1.0, 0.12 * speed_fx * sin(flow * PI)), 1.5, true)
	_draw_gate_ring(nar)
	if gate_flash > 0.0:
		var p := 1.0 - gate_flash / 0.65
		var center := size * Vector2(0.5, 0.42)
		hud.draw_arc(center, size.y * lerpf(0.08, 0.28, p), 0.0, TAU, 36, Color(1.0, 0.83, 0.38, (1.0 - p) * 0.65), 3.0, true)
		if ring_streak > 1: _txt(center, "×%d" % ring_streak, 19 if nar else 26, Color(1.0, 0.85, 0.45, 1.0 - p), true)
	for i in gates.size():   # 부표 문 다섯 칸
		var c := Vector2(w * 0.5 + (float(i) - float(gates.size() - 1) * 0.5) * (34.0 if nar else 48.0), 28 if nar else 38)
		hud.draw_circle(c, 13 if nar else 18, Color(0.08, 0.06, 0.04, 0.8))
		var stt: int = gates[i].state
		hud.draw_circle(c, 10 if nar else 14, Color(1.0, 0.78, 0.28) if stt == 1 else (Color(0.42, 0.40, 0.40) if stt == -1 else (Color(0.30, 0.55, 0.80) if i == at else Color(0.24, 0.22, 0.20))))
	_txt(Vector2(18, 38), "%d" % ceili(maxf(0.0, left)), 26 if nar else 36, Color(1, 0.88, 0.55))
	# 바람: 배 머리를 위로 놓고 불어 가는 쪽 화살표, 빛깔 = 지금 돛이 받는 정도
	var o := Vector2(46, 92 if nar else 122)
	var eff: float = polar(main.ship_heading - wind)
	var col := Color(0.95, 0.42, 0.30).lerp(Color(0.45, 0.92, 0.55), clampf(eff, 0.0, 1.0))
	hud.draw_circle(o, 27, Color(0.06, 0.07, 0.10, 0.75))
	hud.draw_arc(o, 27, 0, TAU, 40, Color(0.9, 0.72, 0.38), 2.0, true)
	var a: float = main.ship_heading - (wind + PI)
	var v := Vector2(sin(a), -cos(a))
	hud.draw_line(o - v * 16, o + v * 10, col, 4.0, true)
	hud.draw_colored_polygon(PackedVector2Array([o + v * 20, o + v * 8 + v.orthogonal() * 8, o + v * 8 - v.orthogonal() * 8]), col)
	_txt(Vector2(82, o.y + 6), L.t("HM2_WIND", {"n": int(eff * 100)}), 14 if nar else 19, col)
	if at < gates.size():   # 다음 문을 가리킨다
		var cam: Camera3D = main.cam
		var g: Vector3 = gates[at].p + Vector3(0, 9, 0)
		var k := size / get_viewport_rect().size
		var p := cam.unproject_position(g) * k
		if cam.is_position_behind(g) or not Rect2(Vector2(40, 50), size - Vector2(80, 110)).has_point(p):
			var rel := (gates[at].p - main.ship.position) as Vector3
			var side: float = signf(rel.dot(_fwd(main.ship_heading - PI * 0.5)))
			p = Vector2(w - 54 if side > 0 else 54, size.y * 0.42)
			hud.draw_colored_polygon(PackedVector2Array([p + Vector2(18 * side, 0), p + Vector2(-8 * side, -14), p + Vector2(-8 * side, 14)]), Color(1, 0.82, 0.36))
		else:
			var b := 5.0 * sin(t * 5.0)
			hud.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 12 + b), p + Vector2(-13, -8 + b), p + Vector2(13, -8 + b)]), Color(1, 0.82, 0.36))
			_txt(p + Vector2(0, -16 + b), "%dm" % int((gates[at].p - main.ship.position).length()), 14 if nar else 18, Color(1, 0.92, 0.7), true)
	if msg_t > 0.0: _txt(Vector2(w * 0.5, size.y * 0.24), msg, 21 if nar else 34, Color(1, 0.92, 0.66, clampf(msg_t * 2.0, 0, 1)), true)
