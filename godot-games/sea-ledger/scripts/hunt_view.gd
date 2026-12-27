extends Control
## 사냥터: 누르고 있으면 겨누고(숨을 고르면 흔들림이 줄어듦) 떼면 쏜다. 화면 가장자리로 가면 고개를 돌리고, 앞으로 기어가면 가까워지지만 소리가 난다.
## 짐승은 풀을 뜯다 → 귀를 세우고 → 달아나거나(초식·새) 위협한 뒤 덮친다(맹수·멧돼지). 급소·처음 잡은 종·간발의 차는 따로 연출한다.
## 보상은 GameState.Life.hunt_finish 가 원판 규칙으로만 계산한다.
signal finished(result: Dictionary)

const View = preload("res://scripts/explore_view.gd")
const Scene = preload("res://scripts/explore_scene.gd")
const Land = preload("res://scripts/port_land.gd")
const Beast = preload("res://scripts/beast.gd")
const M := 0.36            # 원판 스터드 → 미터
const RELOAD := 2.3
# 사냥터 이름 → 땅 모양(항구 풍경보다 사냥터가 먼저)
const GROUND := [["습지", {"veg": "temperate", "form": "flat"}], ["사구", {"veg": "heath", "form": "dune"}], ["관목", {"veg": "med", "form": "hills"}], ["툰드라", {"veg": "boreal", "form": "flat"}], ["침엽수", {"veg": "boreal", "form": "hills"}],
	["밀림", {"veg": "jungle", "form": "hills"}], ["열대림", {"veg": "jungle", "form": "flat"}], ["산호숲", {"veg": "palm", "form": "flat"}], ["초원", {"veg": "savanna", "form": "flat"}], ["사바나", {"veg": "savanna", "form": "flat"}], ["서고츠", {"veg": "jungle", "form": "ridge"}],
	["금정산", {"veg": "eastasia", "form": "ridge"}], ["규슈", {"veg": "eastasia", "form": "hills"}], ["주장", {"veg": "bamboo", "form": "karst"}], ["숲", {"veg": "temperate", "form": "hills"}]]

var run: Dictionary
var vp: SubViewport
var ex: Node3D
var cam: Camera3D
var z := 8.0
var yaw := 0.0
var pitch := -0.02
var ptr := Vector2.ZERO
var aiming := false
var hold := 0.0
var load_t := 0.0
var left := 75.0
var spent := 0.0
var t := 0.0
var shake := 0.0
var flash := 0.0
var hurt := 0.0
var creep := 0.0
var beasts: Array = []
var next_i := 0
var next_t := 0.0
var kills: Array = []
var kcam: Dictionary = {}
var shots: Array = []
var smoke: CPUParticles3D
var hud: Control
var msg := ""
var msg_t := 0.0
var stamp := ""
var stamp_t := 0.0
var over := false
var fwd_btn: Button
var hunted0: Dictionary


func open(r: Dictionary) -> void:
	run = r
	left = float(r.duration)
	hunted0 = GameState.saga.hunted.duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	vp = View.world(self)
	ex = Scene.new()
	vp.add_child(ex)
	var land := {}
	for g in GROUND:
		if str(r.ground).contains(g[0]):
			land = g[1]
			break
	ex.build({"name": str(r.ground), "pool": ["zoo_elk"], "land": land}, Land.spec(GameState.port_id), nar, "zoo_elk")
	cam = Camera3D.new()
	cam.fov = 62.0
	vp.add_child(cam)
	_gun()
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var quit := UISkin.button(L.t("LF_STOP"), "paper", Vector2(110, 52 if nar else 54))
	quit.anchor_left = 1.0
	quit.anchor_right = 1.0
	quit.offset_left = -126
	quit.offset_right = -14
	quit.offset_top = 12
	quit.pressed.connect(_end)
	add_child(quit)
	fwd_btn = UISkin.button(L.t("LF_CREEP"), "ink", Vector2(110, 56))
	fwd_btn.anchor_top = 0.5
	fwd_btn.anchor_bottom = 0.5
	fwd_btn.offset_left = 14
	fwd_btn.offset_right = 130
	fwd_btn.offset_top = -28
	fwd_btn.offset_bottom = 28
	add_child(fwd_btn)
	ptr = get_viewport_rect().size * Vector2(0.5, 0.45)
	for i in 3:
		_spawn()
	_say(str(r.ground))


## 머스킷: 오른쪽 아래에 총열만 보인다
var gun: Node3D
func _match_mat() -> Material:   # 화승: 꼰 삼끈
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.28, 0.19)
	m.roughness = 1.0
	return m
func _gun() -> void:
	gun = Node3D.new()
	cam.add_child(gun)
	var m0: Node3D = (load("res://assets/people/arm_matchlock_musket.glb") as PackedScene).instantiate()
	for n in m0.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = load("res://scripts/human.gd").worn(str(n.name), "matchlock_musket") if str(n.name) != "rope" else _match_mat()
	gun.add_child(m0)
	var bb := _bounds_of(m0)
	var ax := bb.size.max_axis_index()
	var k := 1.5 / maxf(0.01, bb.size[ax])
	m0.basis = Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)) * Basis.from_scale(Vector3.ONE * k)   # 총구가 앞, 개머리가 아래, 발화 장치가 왼쪽에서 보인다
	m0.position = -(m0.basis * bb.get_center()) + Vector3(0, -0.02, -0.35)
	for n in m0.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke = CPUParticles3D.new()
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.amount = 26
	smoke.lifetime = 1.8
	smoke.local_coords = false
	smoke.direction = Vector3(0, 0.15, -1)
	smoke.spread = 13.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 7.0
	smoke.damping_min = 3.0
	smoke.damping_max = 5.0
	smoke.gravity = Vector3(0.3, 0.35, 0)
	smoke.scale_amount_min = 0.3
	smoke.scale_amount_max = 0.9
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.86, 0.62, 0.9))
	g.add_point(0.12, Color(0.88, 0.87, 0.84, 0.6))
	g.set_color(g.get_point_count() - 1, Color(0.8, 0.8, 0.8, 0.0))
	smoke.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://scripts/cinema.gd")._smoke_tex()
	q.material = m
	smoke.mesh = q
	smoke.position = Vector3(0, 0, -1.25)
	gun.add_child(smoke)


# ---------- 짐승 ----------
func _spawn() -> void:
	if next_i >= run.spawns.size():
		return
	var id := str(run.spawns[next_i])
	var sp: Dictionary = GameState.Life.data().species[id]
	var h := float(sp.h) * M
	var n: Node3D
	var ap: AnimationPlayer
	var holder := Node3D.new()
	ex.add_child(holder)
	var bb: AABB
	var k := 1.0
	var beast: Node3D = null
	if Beast.has(id):   # 원화로 만든 네발짐승: 스스로 걷고 숨 쉰다
		beast = Beast.new()
		holder.add_child(beast)
		beast.build(id)
		n = beast
		var bs: Array = Beast._info[id].size
		bb = AABB(Vector3(-bs[0] * 0.5, 0, -bs[2] * 0.5), Vector3(bs[0], bs[1], bs[2]))
		h = float(bs[1]) * randf_range(0.92, 1.08)   # 실제 몸집 그대로
		k = h / float(bs[1])
	else:
		n = (load("res://assets/animals/%s.glb" % id) as PackedScene).instantiate()
		var list := n.find_children("*", "AnimationPlayer", true, false)
		ap = list[0] if not list.is_empty() else null
		holder.add_child(n)
		bb = _bounds_of(n)
		k = h / maxf(0.01, bb.size.y)
	n.scale = Vector3.ONE * k
	n.position.y = -bb.position.y * k
	var side := -1.0 if randf() < 0.5 else 1.0
	var bz := z - randf_range(20.0, 46.0)
	var p := Vector3(ex.path_x(bz) + side * randf_range(3.0, 15.0), 0, bz)
	p.y = ex.ground(p.x, p.z)
	holder.position = p
	var b := {"i": next_i, "id": id, "sp": sp, "n": holder, "ap": ap, "h": h, "len": maxf(bb.size.x, bb.size.z) * k, "hp": int(sp.hp), "st": "graze", "t": randf_range(1.0, 4.0), "dir": randf() * TAU, "goal": p, "fly": sp.get("flap") != null or id in ["pheasant", "quail", "duck", "wildduck", "goose", "guineafowl", "peafowl", "turkey"], "up": 0.0, "near": false, "beast": beast, "v": 0.0}
	beasts.append(b)
	_anim(b, ["Graze", "Peck", "Idle"])
	next_i += 1


static func _bounds_of(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var x := (m as MeshInstance3D).transform
		var q := m.get_parent()
		while q != root and q is Node3D:
			x = (q as Node3D).transform * x
			q = q.get_parent()
		var bb: AABB = x * (m as MeshInstance3D).get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


func _anim(b: Dictionary, names: Array, speed := 1.0, loop := true) -> void:
	var ap: AnimationPlayer = b.ap
	if ap == null:
		return
	for want in names:
		for a in ap.get_animation_list():
			if a.to_lower().ends_with(str(want).to_lower()):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
				if ap.current_animation != a:
					ap.play(a, 0.2, speed)
				ap.speed_scale = 1.0
				return


func _state(b: Dictionary, st: String, secs := 0.0) -> void:
	b.st = st
	b.t = secs
	if b.beast:
		var q: Node3D = b.beast
		q.gaze = Vector3.INF
		match st:
			"graze": q.play("graze" if q.clips.has("graze") else ("sniff" if randf() < 0.6 else "idle"), 0.5)
			"alert":
				q.play("idle", 0.25)
				q.gaze = cam.global_position
				q.body.act("scan")
			"threat":   # 덤비기 전 버릇: 곰은 앞발을 들고, 굽 있는 짐승은 땅을 긁고, 맹수는 낮게 노린다
				var how := "rear" if q.id == "bear" else ("paw" if q.id in q.Body.HOOF else "")
				q.play("idle" if how != "" else ("growl" if str(b.sp.act) == "charge" else "idle"), 0.2)
				q.body.mood = "angry"
				if how != "": q.body.act(how)
				else: q.body.low = 0.8
			"dead": q.die()
		if st != "threat": q.body.low = 0.0
		if st in ["graze", "walk"]: q.body.mood = "calm"
		elif st == "flee": q.body.mood = "afraid"
		return
	match st:
		"graze": _anim(b, ["Graze", "Peck", "Feed", "Idle"])
		"walk": _anim(b, ["Walk", "Waddle"])
		"alert": _anim(b, ["Alert", "Idle_Look", "Idle"])
		"flee": _anim(b, ["Fly_Flap", "FlyFlap"] if b.fly and b.ap != null else ["Gallop", "Run", "Walk"], 1.25)
		"threat": _anim(b, ["Threat", "Roar", "Alert"])
		"charge": _anim(b, ["Gallop", "Run", "Trot"], 1.35)
		"dead": _anim(b, ["Death"], 1.0, false)


func _think(b: Dictionary, d: float) -> void:
	var n: Node3D = b.n
	var me := cam.position
	var to := Vector3(me.x - n.position.x, 0, me.z - n.position.z)
	var dist := to.length()
	b.t -= d
	var speed := 0.0
	match str(b.st):
		"graze":
			if b.t <= 0.0:
				b.goal = n.position + Vector3(randf_range(-7, 7), 0, randf_range(-5, 5))
				_state(b, "walk", randf_range(2.0, 5.0))
			if dist < 11.0 + creep * 13.0:
				_state(b, "alert", randf_range(0.9, 1.8))
		"walk":
			var g: Vector3 = b.goal - n.position
			g.y = 0
			b.dir = atan2(g.x, g.z)
			speed = 0.9
			if g.length() < 0.6 or b.t <= 0.0:
				_state(b, "graze", randf_range(2.0, 6.0))
			if dist < 11.0 + creep * 13.0:
				_state(b, "alert", randf_range(0.9, 1.8))
		"alert":
			b.dir = lerp_angle(b.dir, atan2(to.x, to.z), clampf(d * 5.0, 0, 1))
			if b.t <= 0.0:
				if str(b.sp.act) == "charge" and dist < 32.0:
					_state(b, "threat", 2.4 if b.id == "bear" else 1.2)
				elif dist < 20.0 or creep > 0.4:
					_run(b)
				else:
					_state(b, "graze", 3.0)
		"threat":
			b.dir = atan2(to.x, to.z)
			if b.t <= 0.0 and creep < 0.1 and not aiming and dist > 12.0 and int(b.hp) == int(b.sp.hp):   # 멈춰 서서 총을 내리면 봐준다
				_state(b, "graze", 4.0)
				_say(L.t("HV_CALM", {"name": str(b.sp.name)}))
			elif b.t <= 0.0:
				_state(b, "charge")
				_say(L.t("HV_CHARGE", {"name": str(b.sp.name)}))
		"charge":
			b.dir = atan2(to.x, to.z)
			speed = float(b.sp.speed) * M * 1.25
			b.near = dist < 6.0
			if dist < 2.0:
				hurt = 1.0
				shake = 1.0
				left = maxf(0.0, left - 7.0)
				_say(L.t("HV_HIT", {"name": str(b.sp.name)}))
				Sfx.play("reel_miss")
				_run(b)
		"flee":
			speed = float(b.sp.speed) * M * 1.5
			b.dir += sin(t * (1.7 if b.h > 0.6 else 5.0) + b.i) * d * (0.5 if b.h > 0.6 else 2.2)   # 작은 짐승은 갈지자로 뛴다
			if b.id == "fox" and not b.get("looked", false) and dist > 30.0:   # 여우는 멈춰서 한 번 돌아본다
				b["looked"] = true
				b.dir = atan2(to.x, to.z)
				_state(b, "alert", 1.3)
				return
			if b.fly:
				b.up += float(b.sp.get("climb", 6.0) if b.sp.get("climb") != null else 6.0) * M * d
			if dist > 78.0 or absf(n.position.x) > 80.0:
				b.st = "gone"
				n.queue_free()
				return
		"dead":
			b.up = maxf(0.0, b.up - d * 9.0)
			n.position.y = ex.ground(n.position.x, n.position.z) + b.up
			return
	if b.beast and b.st in ["walk", "flee", "charge"]:
		b.v = move_toward(float(b.v), speed, d * 9.0)
		b.beast.move(float(b.v))
		speed = b.v
	elif b.beast: b.v = 0.0
	n.position += Vector3(sin(b.dir), 0, cos(b.dir)) * speed * d
	n.position.y = ex.ground(n.position.x, n.position.z) + b.up
	n.rotation.y = lerp_angle(n.rotation.y, b.dir, clampf(d * 7.0, 0, 1))


func _run(b: Dictionary) -> void:
	var away: Vector3 = b.n.position - cam.position
	b.dir = atan2(away.x, away.z) + randf_range(-0.7, 0.7)
	_state(b, "flee")
	for o in beasts:   # 무리는 한 마리가 뛰면 같은 쪽으로 함께 뛴다
		if o != b and o.id == b.id and o.st in ["graze", "walk", "alert"] and (o.n.position - b.n.position).length() < 22.0:
			_state(o, "flee")
			o.dir = b.dir + randf_range(-0.25, 0.25)


# ---------- 쏘기 ----------
func _sway() -> Vector2:
	var k := 26.0 if not aiming else (lerpf(20.0, 3.0, clampf(hold / 0.9, 0, 1)) + maxf(0.0, hold - 2.4) * 9.0)
	return Vector2(sin(t * 1.9) + 0.4 * sin(t * 4.7), cos(t * 1.5) + 0.4 * cos(t * 5.1)) * k * (1.0 + creep)


func _fire() -> void:
	if load_t > 0.0 or over or not kcam.is_empty():
		return
	load_t = RELOAD
	flash = 1.0
	shake = 0.55
	smoke.restart()
	Sfx.play("shot")
	ex.wild.startle(cam.global_position + Vector3(0, 0, -22))
	ex.wild.blast(cam.global_position - cam.global_basis.z * 3.0)
	get_tree().create_timer(0.9).timeout.connect(func(): if not over: Sfx.play("reload", -4.0))
	var at := (ptr + _sway()) * Vector2(vp.size) / size
	var o := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var best := {}
	var bd := 1e9
	var head := false
	for b in beasts:
		if b.st in ["dead", "gone"]:
			continue
		var f := Vector3(sin(b.n.rotation.y), 0, cos(b.n.rotation.y))
		var p: Vector3 = b.n.position
		for s in [[p + f * b.len * 0.38 + Vector3(0, b.h * 0.84, 0), b.h * 0.17, true], [p + f * b.len * 0.12 + Vector3(0, b.h * 0.56, 0), b.h * 0.30, false], [p - f * b.len * 0.18 + Vector3(0, b.h * 0.54, 0), b.h * 0.29, false]]:
			var q := _ray(o, dir, s[0], s[1] + 0.06)
			if q > 0.0 and (q < bd or (s[2] and best == b and not head)):
				bd = q
				best = b
				head = s[2]
	for b in beasts:   # 총소리에 놀람
		if b != best and b.st in ["graze", "walk", "alert"] and (b.n.position - cam.position).length() < 48.0:
			if str(b.sp.act) == "charge" and randf() < 0.6:
				_state(b, "threat", 1.3)
			else:
				_run(b)
	if best.is_empty():
		_say(L.t("HV_MISS"))
		return
	_hit(best, head)


func _ray(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var m := o - c
	var b := m.dot(d)
	var k := b * b - (m.dot(m) - r * r)
	return -1.0 if k < 0.0 or b > 0.0 else -b - sqrt(k)


func _hit(b: Dictionary, head: bool) -> void:
	b.hp = 0 if head else int(b.hp) - 1
	if b.beast: b.beast.body.hurt = 1.0 - float(b.hp) / maxf(1.0, float(b.sp.hp))   # 다친 짐승은 절뚝인다
	Sfx.play("flop", 2.0, 0.7)
	if b.hp > 0:
		_say(L.t("HV_WOUND", {"name": str(b.sp.name)}))
		if str(b.sp.act) == "charge":
			_state(b, "charge")
		else:
			_run(b)
		return
	var close: bool = b.near and b.st == "charge"
	kills.append({"i": int(b.i), "head": head, "id": b.id})
	_state(b, "dead")
	var first: bool = not hunted0.has(b.id) and not kills.slice(0, kills.size() - 1).any(func(k): return k.id == b.id)
	_say(L.t("HV_CLOSE") if close else (L.t("HV_HEAD") if head else L.t("HV_DOWN", {"name": str(b.sp.name)})))
	if head or close or first or b.sp.get("rare") == true:   # 느린 화면으로 탄환을 따라가 한 바퀴
		kcam = {"b": b, "t": 0.0, "from": cam.position, "a": randf_range(-0.6, 0.6)}
		if b.beast: b.beast.pace = 0.35
		if b.ap:
			b.ap.speed_scale = 0.35
	if first:
		stamp = L.t("HV_FIRST", {"name": str(b.sp.name)})
		stamp_t = -0.9
	next_t = 2.5


func _process(d: float) -> void:
	if over or cam == null:
		return
	d = minf(d, 0.05)
	t += d
	flash = maxf(0.0, flash - d * 7.0)
	hurt = maxf(0.0, hurt - d * 0.8)
	shake = maxf(0.0, shake - d * 1.8)
	msg_t -= d
	if stamp != "":
		var was := stamp_t
		stamp_t += d
		if was < 0.0 and stamp_t >= 0.0:
			Sfx.play("stamp")
			shake = 0.3
		if stamp_t > 2.2:
			stamp = ""
	spent += d
	if kcam.is_empty():
		left -= d
		load_t = maxf(0.0, load_t - d)
		hold = hold + d if aiming else 0.0
		_move(d)
		for b in beasts:
			if b.st != "gone":
				_think(b, d)
		next_t -= d
		var alive := beasts.filter(func(b): return not b.st in ["dead", "gone"]).size()
		if next_t <= 0.0 and alive < 3 and next_i < run.spawns.size():
			_spawn()
			next_t = 3.0
		if left <= 0.0 or (run.get("lesson", false) and not kills.is_empty()) or (alive == 0 and next_i >= run.spawns.size()):
			_end()
			return
	else:
		_kill_cam(d)
	hud.queue_redraw()
	if ex and ex.wild:   # 나와 짐승이 풀을 헤친다
		ex.wild.part(0, cam.global_position, 1.4, 0.9)
		for i in mini(6, beasts.size()):
			if is_instance_valid(beasts[i].n):
				ex.wild.part(i + 1, beasts[i].n.global_position, maxf(0.8, float(beasts[i].len) * 0.8), 0.9)


func _move(d: float) -> void:
	var vs := size
	var e := (ptr / vs - Vector2(0.5, 0.5)) * 2.0
	var pan := Vector2(signf(e.x) * maxf(0.0, absf(e.x) - 0.45), signf(e.y) * maxf(0.0, absf(e.y) - 0.55)) * (0.5 if aiming else 1.4)
	yaw = clampf(yaw - pan.x * d * 1.5, -1.15, 1.15)
	pitch = clampf(pitch - pan.y * d * 1.1, -0.35, 0.42)
	var walk := 1.0 if (fwd_btn.button_pressed or Input.is_action_pressed("throttle_up")) and z > -14.0 else 0.0
	creep = move_toward(creep, walk, d * 2.0)
	z -= creep * d * 1.6
	var x: float = ex.path_x(z)
	var y: float = maxf(ex.ground(x, z), ex.ground(x, z - 1.0))
	cam.position = Vector3(x, y + 1.35 + sin(t * 6.0) * 0.03 * creep, z)   # 몸을 낮춘 눈높이
	cam.rotation = Vector3(pitch + flash * 0.03 + randf_range(-1, 1) * shake * 0.012, yaw + randf_range(-1, 1) * shake * 0.012, sin(t * 0.8) * 0.004)
	cam.fov = lerpf(cam.fov, 34.0 if aiming else 62.0, clampf(d * 7.0, 0, 1))
	gun.visible = true
	var g := cam.project_ray_normal(ptr * Vector2(vp.size) / vs)
	gun.position = Vector3(0.20 if not aiming else 0.09, -0.21 if not aiming else -0.13, -0.45 + flash * 0.10)
	gun.look_at(gun.global_position + g, Vector3.UP)
	if load_t > 0.0 and load_t < RELOAD - 0.25:
		gun.position.y -= 0.16 * sin(clampf(load_t / RELOAD, 0, 1) * PI)
		gun.rotation.x += 0.5 * sin(clampf(load_t / RELOAD, 0, 1) * PI)


## 탄환을 따라 날아가 쓰러지는 순간을 천천히 돈다
func _kill_cam(d: float) -> void:
	kcam.t += d
	var b: Dictionary = kcam.b
	var n: Node3D = b.n
	_think(b, d * 0.35)
	gun.visible = false
	var c := n.position + Vector3(0, b.h * 0.5, 0)
	var r: float = maxf(2.4, float(b.len) * 1.5)
	var a: float = atan2(kcam.from.x - c.x, kcam.from.z - c.z) + kcam.a + maxf(0.0, kcam.t - 0.45) * 0.55
	var orbit := c + Vector3(sin(a) * r, b.h * 0.35 + 0.4, cos(a) * r)
	orbit.y = maxf(orbit.y, ex.ground(orbit.x, orbit.z) + 0.5)
	var u := smoothstep(0.0, 0.45, kcam.t)
	cam.position = (kcam.from as Vector3).lerp(orbit, u)
	cam.look_at(c)
	cam.fov = lerpf(34.0, 48.0, u)
	if kcam.t > 2.3:
		if b.beast: b.beast.pace = 1.0
		if b.ap:
			b.ap.speed_scale = 1.0
		kcam = {}


func _say(s: String) -> void:
	msg = s
	msg_t = 1.8


func _draw_hud() -> void:
	var s := hud.size
	var f := L.title_font if L.title_font else ThemeDB.fallback_font
	var nar := UISkin.small()
	var ts := 16 if nar else 24
	if kcam.is_empty():
		var p := ptr + _sway()
		var ready := load_t <= 0.0
		var c := Color(1, 0.94, 0.78, 0.9) if ready else Color(0.8, 0.5, 0.4, 0.7)
		var r := 20.0 if aiming else 30.0
		for k in 4:
			var v := Vector2.from_angle(k * PI * 0.5)
			hud.draw_line(p + v * r * 0.45, p + v * r, c, 2.0, true)
		hud.draw_circle(p, 2.0, c)
		if not ready:
			hud.draw_arc(p, r + 6, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - load_t / RELOAD), 32, Color(1, 0.8, 0.4, 0.9), 3.0, true)
	else:   # 영화 띠
		var h := s.y * 0.09
		hud.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
		hud.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	hud.draw_string_outline(f, Vector2(16, 34), "%d" % ceili(maxf(0, left)), HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 8, 6, Color(0.1, 0.06, 0.03))
	hud.draw_string(f, Vector2(16, 34), "%d" % ceili(maxf(0, left)), HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 8, Color(1, 0.86, 0.5) if left > 10 else Color(1, 0.45, 0.35))
	var y := 62.0
	for k in kills:
		var tx := str(GameState.Life.data().species[k.id].name) + (" ★" if k.head else "")
		hud.draw_string_outline(f, Vector2(16, y), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, ts - 5, 5, Color(0.1, 0.06, 0.03))
		hud.draw_string(f, Vector2(16, y), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, ts - 5, Color(1, 0.95, 0.85))
		y += ts + 2
	if msg_t > 0.0:
		var a := clampf(msg_t * 2.0, 0, 1)
		var w := f.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 10).x
		hud.draw_string_outline(f, Vector2((s.x - w) * 0.5, s.y * 0.22), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 10, 8, Color(0.1, 0.05, 0.02, a))
		hud.draw_string(f, Vector2((s.x - w) * 0.5, s.y * 0.22), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 10, Color(1, 0.90, 0.62, a))
	if stamp != "" and stamp_t >= 0.0:   # 사냥 일지 도장
		var k2 := 1.0 + maxf(0.0, 0.18 - stamp_t) * 7.0
		var a2 := clampf(2.2 - stamp_t, 0, 1)
		hud.draw_set_transform(s * Vector2(0.78, 0.72), -0.14, Vector2.ONE * k2)
		var red := Color(0.80, 0.14, 0.10, 0.92 * a2)
		var sw := f.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 6).x + 44
		hud.draw_rect(Rect2(-sw * 0.5, -34, sw, 62), Color(0.97, 0.90, 0.76, 0.92 * a2))
		hud.draw_rect(Rect2(-sw * 0.5, -34, sw, 62), red, false, 4.0)
		hud.draw_rect(Rect2(-sw * 0.5 + 6, -28, sw - 12, 50), red, false, 1.5)
		hud.draw_string(f, Vector2(-sw * 0.5 + 22, 8), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, ts + 6, red)
		hud.draw_set_transform(Vector2.ZERO)
	if flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.92, 0.7, flash * 0.35))
	if hurt > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0.05, 0.02, hurt * 0.45))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		ptr = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		ptr = e.position
		if e.pressed:
			aiming = true
		elif aiming:
			aiming = false
			_fire()
	accept_event()


func _end() -> void:
	if over:
		return
	over = true
	var out: Dictionary = GameState.Life.hunt_finish(run, kills, spent) if not run.get("lesson", false) else {"n": kills.size(), "goods": {}, "food": 0, "lost": 0}
	var lines: Array = []
	for k in kills:
		lines.append(str(GameState.Life.data().species[k.id].name) + (" ★ " + L.t("HV_HEAD") if k.head else ""))
	load("res://scripts/catch_result.gd").show_on(self, L.t("HV_RESULT", {"n": out.n}) if out.n > 0 else L.t("HV_NONE"), lines, out, func(): finished.emit(out); queue_free())
