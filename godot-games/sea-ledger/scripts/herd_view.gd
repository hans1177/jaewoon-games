extends Control
## 가축 몰기: 손가락(마우스) 자리로 개가 달려간다. 가축은 개를 피해 무리 지어 움직이니, 뒤에서 밀어 울타리 안으로 넣는다. 서두르면 흩어진다.
signal finished(result: Dictionary)
const View = preload("res://scripts/explore_view.gd")
const Scene = preload("res://scripts/explore_scene.gd")
const Land = preload("res://scripts/port_land.gd")
const Beast = preload("res://scripts/beast.gd")
const Folk = preload("res://scripts/port_folk.gd")
const PEN := Rect2(3.2, -2.7, 5.2, 5.4)
const GATE := 1.25
const FIELD := Rect2(-9.0, -5.2, 17.6, 10.4)
var vp: SubViewport
var ex: Node3D
var cam: Camera3D
var o := Vector3.ZERO
var dog: Node3D
var dog_v := 0.0
var goal := Vector2(-8.0, 3.6)
var held := false
var flock: Array = []      # {b, p, v, in}
var walls: Array = []      # [a, b]
var hud: Control
var t := 0.0
var over := false
var auto := false
var small := false
var rng := RandomNumberGenerator.new()
var flash := ""
var flash_t := 0.0
var man: Node3D

func open(_j: Dictionary) -> void:
	small = UISkin.small()
	rng.seed = hash("herd" + GameState.port_id)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = View.world(self)
	ex = Scene.new()
	vp.add_child(ex)
	ex.build({"name": "herd:" + GameState.port_id, "pool": ["bot_apple"], "land": {"form": "flat"}}, Land.spec(GameState.port_id).duplicate(), small, "bot_apple")
	o = Vector3(ex.path_x(0.0), 0, 0)
	var W := load("res://scripts/work_view.gd")
	var w: Control = W.new()   # 풀 치우기·울타리 솜씨는 밭 화면 것을 빌려 쓴다
	w.ex = ex
	w.stage = ex
	w.origin = o
	w.small = small
	w._clear(Rect2(o.x + FIELD.position.x - 1.0, FIELD.position.y - 1.0, FIELD.size.x + 2.0, FIELD.size.y + 7.0))
	w._mow(Rect2(o.x + FIELD.position.x, FIELD.position.y, FIELD.size.x, FIELD.size.y))
	w.free()
	var a := PEN.position
	var b := PEN.end
	walls = [[Vector2(a.x, a.y), Vector2(b.x, a.y)], [Vector2(b.x, a.y), Vector2(b.x, b.y)], [Vector2(b.x, b.y), Vector2(a.x, b.y)], [Vector2(a.x, a.y), Vector2(a.x, -GATE)], [Vector2(a.x, GATE), Vector2(a.x, b.y)],
		[Vector2(a.x, -GATE), Vector2(a.x - 2.4, -3.0)], [Vector2(a.x, GATE), Vector2(a.x - 2.4, 3.0)]]
	for q in walls: _fence(q[0], q[1])
	var east := str(GameState.port(GameState.port_id).get("country", "")) in ["korea", "japan", "china"]
	var kinds: Array = ["goat", "goat", "cow", "goat", "goat"] if east else ["sheep", "sheep", "sheep", "goat", "sheep"]
	for i in kinds.size():
		var n: Node3D = Beast.new()
		ex.add_child(n)
		n.build(kinds[i], 4 if small else 9)
		n.scale = Vector3.ONE * (1.25 if kinds[i] != "cow" else 0.95)
		var p := Vector2(rng.randf_range(-7.0, -1.5), rng.randf_range(-3.2, 3.2))
		n.rotation.y = rng.randf() * TAU
		n.play("graze" if n.clips.has("graze") else "idle", 0.0)
		flock.append({"b": n, "p": p, "v": Vector2.ZERO, "in": false, "calm": rng.randf() * 3.0, "home": Vector2.INF})
	dog = Beast.new()
	ex.add_child(dog)
	dog.build("dog", 5 if small else 12)
	dog.scale = Vector3.ONE * 1.35
	dog.position = _on(Vector2(-8.4, 4.2))
	man = load("res://scripts/human.gd").new()
	ex.add_child(man)
	var lk: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))
	if lk.is_empty(): lk = load("res://scripts/human.gd").for_nation(GameState.nation_id)
	lk.arms = ""
	man.build(lk)
	man.play("idle", 0.0)
	man.position = _on(Vector2(PEN.position.x - 0.3, GATE + 1.6))
	man.rotation.y = -PI * 0.5
	cam = Camera3D.new()
	cam.fov = 40.0
	vp.add_child(cam)
	cam.position = _on(Vector2(0.2, 11.6)) + Vector3(0, 9.0, 0)
	cam.look_at(_on(Vector2(0.1, 0.1)))
	for q in vp.find_children("*", "", true, false):   # 풀밭은 한낮처럼 환하게: 짐승과 개가 잘 보여야 몰 수 있다
		if q is DirectionalLight3D: q.light_energy *= 1.9
		elif q is WorldEnvironment: q.environment.ambient_light_energy *= 2.0
	man.alive(ex.ground, true)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var quit := UISkin.button(L.t("LF_STOP"), "paper", Vector2(110, 52 if small else 54))
	quit.anchor_left = 1.0
	quit.anchor_right = 1.0
	quit.offset_left = -126
	quit.offset_right = -14
	quit.offset_top = 12
	quit.pressed.connect(func(): _done(false))
	add_child(quit)

func _on(p: Vector2) -> Vector3:
	var x := o.x + p.x
	return Vector3(x, ex.ground(x, p.y), p.y)

func _fence(a: Vector2, b: Vector2) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int(a.distance_to(b) / 1.1) + 1)
	var pts: Array = range(n).map(func(i): return _on(a.lerp(b, i / float(n - 1))))
	for p in pts: Folk._tube(s, [p - Vector3(0, 0.2, 0), p + Vector3(rng.randf_range(-0.04, 0.04), 1.05, 0)], 0.065, Color("6d5640"), 8)
	for i in n - 1:
		for h in [0.42, 0.82]: Folk._tube(s, [pts[i] + Vector3(0, h, 0), pts[i].lerp(pts[i + 1], 0.5) + Vector3(0, h - 0.03, 0), pts[i + 1] + Vector3(0, h + rng.randf_range(-0.05, 0.05), 0)], 0.045, Color("86694c"), 7)
	# 기존 울타리 위치·벽 수·난수·충돌은 그대로, 유효한 노멀/탄젠트와 검증한 목재 재질만 바꾼다.
	s.generate_normals()
	s.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = _fence_material()
	ex.add_child(mi)


static var _fence_wood: StandardMaterial3D
static func _fence_material() -> StandardMaterial3D:
	if _fence_wood == null:
		_fence_wood = Folk._stuff_mat("cask")
		_fence_wood.albedo_texture = preload("res://assets/env/herd_fence_wood_color.jpg")
		_fence_wood.normal_texture = preload("res://assets/env/herd_fence_wood_normal.png")
		_fence_wood.normal_scale = 0.3
		_fence_wood.metallic = 0.0
		_fence_wood.roughness = 1.0
		_fence_wood.roughness_texture = preload("res://assets/env/herd_fence_wood_mr.png")
		_fence_wood.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return _fence_wood

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = e.pressed
		if held: _aim(e.position)
	elif e is InputEventMouseMotion and held: _aim(e.position)

func _aim(at: Vector2) -> void:
	var k := Vector2(vp.size) / size
	var a := cam.project_ray_origin(at * k)
	var d := cam.project_ray_normal(at * k)
	if d.y > -0.05: return
	var p := a + d * ((_on(Vector2.ZERO).y + 0.1 - a.y) / d.y)
	goal = Vector2(p.x - o.x, p.z).clamp(FIELD.position, FIELD.end)

func _process(d: float) -> void:
	d = minf(d, 0.05)
	t += d
	flash_t = maxf(0.0, flash_t - d)
	hud.queue_redraw()
	if over: return
	if auto: _think()
	# 개
	var dp := Vector2(dog.position.x - o.x, dog.position.z)
	var go := goal - dp
	dog_v = move_toward(dog_v, clampf(go.length() * 2.2, 0.0, 5.2) if go.length() > 0.25 else 0.0, d * 9.0)
	if go.length() > 0.2:
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(go.x, go.y), 1.0 - exp(-8.0 * d))
		dp += go.normalized() * minf(dog_v * d, go.length())
	dog.position = _on(dp)
	dog.move(dog_v)
	# 무리
	var mid := Vector2.ZERO
	var out := 0
	for s in flock:
		if not s.in:
			mid += s.p
			out += 1
	if out > 0: mid /= out
	for s in flock:
		var f := Vector2.ZERO
		var gap: Vector2 = s.p - dp
		var far := gap.length()
		var scare := 0.0
		if s.in:   # 안에 들어간 뒤에는 안쪽 풀로 간다
			if s.home == Vector2.INF: s.home = Vector2(rng.randf_range(PEN.position.x + 1.6, PEN.end.x - 0.8), rng.randf_range(PEN.position.y + 0.9, PEN.end.y - 0.9))
			var h: Vector2 = s.home - s.p
			f += h.limit_length(1.0) * 1.1 if h.length() > 0.4 else Vector2.ZERO
		else:
			scare = clampf((4.2 - far) / 3.0, 0.0, 1.0)
			f += gap.normalized() * scare * 3.0
			if far < 1.5: f += gap.normalized().rotated(rng.randf_range(-0.9, 0.9)) * 2.2   # 너무 붙으면 튄다
			f += (mid - s.p).limit_length(1.0) * (0.25 + 0.75 * scare)
			var g: Vector2 = Vector2(PEN.position.x + 0.9, 0.0) - s.p   # 문이 가까우면 스스로 들어간다
			if g.length() < 3.4 and scare > 0.0: f += g.normalized() * 1.5
			var c := s.p.clamp(FIELD.position + Vector2.ONE * 0.8, FIELD.end - Vector2.ONE * 0.8) as Vector2
			f += (c - s.p) * 4.0
		for q in flock:
			if q == s: continue
			var e: Vector2 = s.p - q.p
			if e.length() < 1.15: f += e.normalized() * (1.15 - e.length()) * 5.0
		s.v = (s.v as Vector2).lerp(f.limit_length(2.9 if scare > 0.0 else 1.1), 1.0 - exp(-3.2 * d))
		if s.v.length() < 0.12: s.v = Vector2.ZERO
		s.p += s.v * d
		for w in walls:
			var c := Geometry2D.get_closest_point_to_segment(s.p, w[0], w[1])
			var e2: Vector2 = s.p - c
			if e2.length() < 0.42 and e2.length() > 0.001: s.p = c + e2.normalized() * 0.42
		var b: Node3D = s.b
		b.position = _on(s.p)
		if s.v.length() > 0.2:
			b.rotation.y = lerp_angle(b.rotation.y, atan2(s.v.x, s.v.y), 1.0 - exp(-5.0 * d))
			b.move(maxf(0.4, s.v.length()))
		elif b._state in ["walk", "trot", "run"]: b.play("graze" if b.clips.has("graze") else "idle", 0.5)
		if not s.in and s.p.x > PEN.position.x + 0.75 and absf(s.p.y) < PEN.size.y * 0.5:
			s.in = true
			Sfx.play("stamp", -4.0)
			flash = "%d / %d" % [flock.filter(func(q): return q.in).size(), flock.size()]
			flash_t = 1.2
			man.play("pickup", 0.2)
	if flock.all(func(s): return s.in): _done(true)

func _think() -> void:   # 촬영·시험: 문에서 가장 먼 녀석의 뒤로 돌아간다
	var gate := Vector2(PEN.position.x, 0.0)
	var worst: Dictionary = {}
	for s in flock:
		if not s.in and (worst.is_empty() or s.p.distance_to(gate) > worst.p.distance_to(gate)): worst = s
	if worst.is_empty(): return
	goal = (worst.p + (worst.p - gate).normalized() * 2.3).clamp(FIELD.position, FIELD.end)

func _done(all: bool) -> void:
	if over: return
	over = true
	if not all:
		finished.emit({})
		queue_free()
		return
	Sfx.play("win")
	flash = L.t("HD_DONE")
	flash_t = 2.0
	dog.play("sit_loop" if dog.clips.has("sit_loop") else "idle", 0.4)
	await get_tree().create_timer(1.8).timeout
	finished.emit({"grade": 3 if t < 45.0 else 2})
	queue_free()

func _draw_hud() -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var px := 18 if small else 26
	var n := flock.filter(func(q): return q.in).size()
	hud.draw_string_outline(f, Vector2(18, 20 + px), L.t("HD_COUNT", {"n": n, "all": flock.size()}), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.08, 0.05, 0.02, 0.85))
	hud.draw_string(f, Vector2(18, 20 + px), L.t("HD_COUNT", {"n": n, "all": flock.size()}), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.92, 0.70))
	if t < 9.0 or n == 0:
		hud.draw_string_outline(f, Vector2(0, size.y - 22), L.t("HD_TIP"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(px * 0.78), 8, Color(0.08, 0.05, 0.02, 0.85))
		hud.draw_string(f, Vector2(0, size.y - 22), L.t("HD_TIP"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(px * 0.78), Color(1, 0.96, 0.86))
	if flash_t > 0.0:
		hud.draw_string_outline(f, Vector2(0, size.y * 0.24), flash, HORIZONTAL_ALIGNMENT_CENTER, size.x, px * 2, 12, Color(0.08, 0.05, 0.02, 0.8 * minf(1.0, flash_t)))
		hud.draw_string(f, Vector2(0, size.y * 0.24), flash, HORIZONTAL_ALIGNMENT_CENTER, size.x, px * 2, Color(1.0, 0.86, 0.42, minf(1.0, flash_t)))
	if held or auto:   # 개가 갈 자리
		var k := size / Vector2(vp.size)
		var c := cam.unproject_position(_on(goal)) * k
		hud.draw_set_transform(c, 0.0, Vector2(1.0, 0.5))
		hud.draw_arc(Vector2.ZERO, 16 + 3 * sin(t * 6.0), 0, TAU, 28, Color(1.0, 0.86, 0.42, 0.9), 3.0, true)
		hud.draw_set_transform(Vector2.ZERO)
