extends Node3D
## 네발 짐승(뼈대 Q). 모양·동작은 tools/beasts/beast.py 가 만든다. 털은 겹(PC 14 · 폰 5)으로 그린다. 판정·수치는 부르는 쪽이 정한다.
const DIR := "res://assets/beasts/"
static var _info := {}
var id := "wolf"
var skel: Skeleton3D
var anim: AnimationPlayer
var clips := {}
var parts := {}
var fur: Array = []
var pace := 1.0
const Body = preload("res://scripts/beast_body.gd")
var body: Body
var _state := ""
var _sw := Vector3.ZERO
var _sv := Vector3.ZERO
var _last := Vector3.INF
signal ended(clip: String)

static func has(n: String) -> bool:
	return ResourceLoader.exists(DIR + n + ".glb")

func build(n: String, layers := -1, tint := Color.WHITE) -> Node3D:
	id = n
	if _info.is_empty(): _info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "beasts.json"))
	clips = _info[n].clips
	for c in HIT_AT: gait[c] = {"swing": [HIT_AT[c], HIT_AT[c]]}
	var s: Node3D = (load(DIR + n + ".glb") as PackedScene).instantiate()
	add_child(s)
	anim = s.find_children("*", "AnimationPlayer", true, false)[0]
	# Godot 4.3 strips the authored _loop suffix before importing and the
	# simultaneous "sit" transition collides with it. The export-only hold
	# alias restores the existing canonical gameplay clip before any consumer.
	if clips.has("sit_loop") and not anim.has_animation("sit_loop") and anim.has_animation("sit_hold"):
		var library := anim.get_animation_library("")
		if library != null and library.has_animation("sit_hold"):
			library.rename_animation("sit_hold", "sit_loop")
	skel = s.find_children("*", "Skeleton3D", true, false)[0]
	for m in s.find_children("*", "MeshInstance3D", true, false): parts[str(m.name)] = m
	var many: int = layers if layers >= 0 else (5 if UISkin.small() else 14)
	parts.body.material_override = _fur(many, 1.0, tint)
	if parts.has("jaw"): parts.jaw.material_override = _fur(8 if many >= 8 else 2, 1.0, tint)
	parts.ears.material_override = _fur(8 if many >= 8 else 2, 1.0, tint)
	if (_info[id].get("head", []) as Array).size() == 11:
		var em: ShaderMaterial = parts.ears.material_override
		while em:
			em.set_shader_parameter("front_only", 1.0)
			em = em.next_pass
	for q in [["eyes", 0.06, 0.7], ["horn", 0.35, 0.4], ["mouth", 0.42, 0.45]]:
		if not parts.has(q[0]): continue
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = q[1]
		m.metallic_specular = q[2]
		parts[q[0]].material_override = m
	for c in clips: anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR if clips[c].loop else Animation.LOOP_NONE
	_leap = _unroot("pounce")
	anim.animation_finished.connect(func(c):
		ended.emit(str(c))
		if c == "knock_down": play("get_up", 0.0)
		elif c != "die" and c != "sit": play("guard" if c in ["bite", "snap", "claw", "pounce", "growl", "hit", "stagger", "get_up", "howl"] else "idle", 0.25))
	process_priority = 10   # 녹화 자세가 놓인 다음에 몸놀림을 얹는다
	play("idle")
	body = Body.new(self)
	return self

## 덮치기의 전진(2m 남짓)을 동작에서 떼어 몸 자체를 옮긴다. 전에는 끝나면 제자리로 미끄러져 돌아왔다
signal glide(dist: float)
var _leap: Array = []             # [[시각, 앞으로 나간 거리]…]
var _went := 0.0
func _unroot(c: String) -> Array:
	if not anim.has_animation(c): return []
	var a := anim.get_animation(c)
	if a.has_meta("leap"): return a.get_meta("leap")
	var l: Array = []
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D: continue
		var z0: float = (a.track_get_key_value(t, 0) as Vector3).z
		for k in a.track_get_key_count(t):
			var v: Vector3 = a.track_get_key_value(t, k)
			l.append([a.track_get_key_time(t, k), v.z - z0])
			v.z = z0
			a.track_set_key_value(t, k, v)
		break
	a.set_meta("leap", l)
	return l

func _glide() -> void:
	if _state != "pounce" or _leap.is_empty() or not anim.is_playing(): return
	var t := anim.current_animation_position
	var z: float = _leap[-1][1]
	for i in range(1, _leap.size()):
		if float(_leap[i][0]) >= t:
			z = lerpf(_leap[i - 1][1], _leap[i][1], inverse_lerp(_leap[i - 1][0], _leap[i][0], t))
			break
	var dz := (z - _went) * scale.x
	_went = z
	if glide.get_connections().is_empty(): position += global_basis.z.normalized() * dz
	else: glide.emit(dz)

func _fur(n: int, k: float, tint: Color) -> ShaderMaterial:
	var first: ShaderMaterial
	var prev: ShaderMaterial
	for i in n + 1:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/beast_fur.gdshader")
		m.set_shader_parameter("shell", float(i) / n)
		m.set_shader_parameter("len_k", k)
		m.set_shader_parameter("tint", tint)
		var uv: Array = _info[id].uv
		if uv.size() == 4:
			m.set_shader_parameter("skin", load(DIR + id + "_skin.jpg"))
			m.set_shader_parameter("skin_uv", Vector4(uv[0], uv[1], uv[2], uv[3]))
			m.set_shader_parameter("skin_k", 1.0)
			var hu: Array = _info[id].get("head", [])
			if hu.size() == 11:
				m.set_shader_parameter("head", load(DIR + id + "_head.jpg"))
				m.set_shader_parameter("head_u", Vector3(hu[0], hu[1], hu[2]))
				m.set_shader_parameter("head_v", Vector3(hu[3], hu[4], hu[5]))
				m.set_shader_parameter("head_x", hu[6])
				m.set_shader_parameter("eye", Vector4(hu[7], hu[8], hu[9], hu[10]))
		if n < 8: m.set_shader_parameter("cell", 115.0)   # 겹이 적을 땐 굵은 다발로 — 멀리서 자글거리지 않게
		if prev: prev.next_pass = m
		else: first = m
		prev = m
		fur.append(m)
	return first

## 사람용 동작 이름 → 짐승 동작(지상전이 사람·짐승을 같은 말로 부른다)
const SAME := {"guard_break": "stagger", "kneel": "growl", "block": "snap", "parry": "snap", "dodge": "hit", "taunt": "howl", "slash1": "claw", "heavy_1": "pounce", "heavy_2": "pounce", "heavy_3": "claw", "stun": "stagger", "victory": "howl", "die_back": "die", "die_front": "die", "die_spin": "die", "die_launch": "die"}
const HIT_AT := {"bite": 0.40, "snap": 0.22, "claw": 0.36, "pounce": 0.80}
var gait := {}
var look := {"arms": "", "sex": "m"}
var rank := 1
var fx: Node3D                    # 효과를 빌려 쓸 사람(human.gd)
func guard() -> void: play("guard", 0.25)
func is_act(s: String) -> bool: return clips.has(s) and not clips[s].loop
func attack(n := 0) -> void: play(["bite", "claw", "pounce"][n % 3], 0.1)
func hit_in(secs: float) -> void:   # 웅크렸다가 제 빠르기로 덮친다
	_wind = [float(HIT_AT.get(_state, 0.4)), secs]
var _wind: Array = []
func die(_how := "") -> void: play("die", 0.08)
func hit_mark(w: Dictionary) -> void:
	if fx and not w.is_empty(): fx._sparks(global_position + Vector3(0, 0.65 * scale.y, 0) + global_basis.z * 0.2, Vector3.UP, 16, Color(w.tint[0], w.tint[1], w.tint[2]), 3.0, "blade")
func _ring(a: Vector3, r: float, c: Color, t: float, stand := false) -> void:
	if fx: fx._ring(a, r, c, t, stand)
func _crack(a: Vector3, c: Color) -> void:
	if fx: fx._crack(a, c)
func _sparks(a: Vector3, d: Vector3, n: int, c: Color, v: float, f: String) -> void:
	if fx: fx._sparks(a, d, n, c, v, f)
func aura(c: Color) -> void:
	for m in fur: m.set_shader_parameter("aura", c)
func status(k: String, secs: float) -> void:
	var c: Color = {"stun": Color(1.0, 0.9, 0.5), "burn": Color(1.0, 0.35, 0.1), "poison": Color(0.4, 0.9, 0.3), "slow": Color(0.4, 0.5, 1.0)}.get(k, Color.WHITE)
	aura(c * 0.7)
	if k == "stun": play("stagger", 0.1)
	get_tree().create_timer(secs).timeout.connect(func(): aura(Color.BLACK))
func fade(_k := "dust") -> void:   # 짐승은 누워 있다가 조용히 사라진다
	var tw := create_tween()
	tw.tween_method(func(x: float): for m in fur: m.set_shader_parameter("gone", x), 0.0, 1.0, 1.4)
	for n in ["eyes", "horn", "mouth"]: if parts.has(n): (parts[n] as MeshInstance3D).visible = false
	tw.tween_callback(func(): visible = false)

func play(c: String, blend := 0.18) -> void:
	c = SAME.get(c, c)
	if not anim.has_animation(c): return
	if c == _state and clips[c].loop: return
	_state = c
	pace = 1.0
	_wind.clear()
	_went = 0.0
	anim.play(c, blend)
	if not clips[c].loop: anim.seek(0.0)

func busy() -> bool:
	return not clips[_state].loop and anim.is_playing()

## 실제 가축 체격과 원본 보폭 속도로 보행을 고른다. 왕복 전환을 피하고 저속 발 미끄러짐을 줄인다.
const LIVESTOCK_GAIT := ["cow", "sheep", "goat", "horse", "pig", "ox"]

static func livestock_gait(v: float, ws: float, ts: float, rs: float, previous: String) -> String:
	var moving := previous in ["walk", "trot", "run"]
	if v < (0.12 if moving else 0.18): return "idle"
	var wt := sqrt(ws * ts)
	var tr := sqrt(ts * rs)
	# 경계 양쪽에 10% 여유를 둔다. 한 걸음마다 걷기와 뛰기가 번갈아 바뀌지 않는다.
	if previous == "walk": wt *= 1.10; tr *= 1.10
	elif previous == "trot": wt *= 0.90; tr *= 1.10
	elif previous == "run": wt *= 0.90; tr *= 0.90
	return "walk" if v < wt else ("trot" if v < tr else "run")


## 속도(m/s)에 맞는 걸음을 고르고 발이 미끄러지지 않게 빠르기를 맞춘다
func move(v: float) -> void:
	if id in LIVESTOCK_GAIT and clips.has("walk") and clips.has("trot") and clips.has("run"):
		var ws := float(clips.walk.speed) * scale.x
		var ts := float(clips.trot.speed) * scale.x
		var rs := float(clips.run.speed) * scale.x
		if ws > 0.0 and ts > ws and rs > ts:
			var stock_gait := livestock_gait(v, ws, ts, rs, _state)
			if stock_gait == "idle":
				play("guard" if _state == "guard" else "idle", 0.3)
				return
			play(stock_gait, 0.22)
			# 기존 0.6 하한은 큰 가축이 천천히 걷는 속도보다 훨씬 빨랐다.
			pace = clampf(v / (float(clips[stock_gait].speed) * scale.x), 0.05, 2.0)
			return
	if v < 0.15:
		play("guard" if _state == "guard" else "idle", 0.3)
		return
	var g := "walk" if v < 1.7 else ("trot" if v < 4.6 else "run")
	play(g, 0.22)
	pace = clampf(v / (float(clips[g].speed) * scale.x), 0.6, 1.7)

var plain := false   # 폰의 배경 가축. 사냥감·적·곁의 개는 늘 온전히
func _process(d: float) -> void:
	if anim == null or d <= 0.0: return
	if plain:   # 녹화 동작만(관절 풀이가 폰에서 한 마리에 5ms 를 먹던 것)
		anim.speed_scale = pace
		_glide()
		return
	anim.speed_scale = pace
	if not _wind.is_empty():
		_wind[1] -= d
		var p := anim.current_animation_position
		if p >= _wind[0]: _wind.clear()
		elif p < _wind[0] * 0.45: anim.speed_scale = 1.0
		elif _wind[1] > (_wind[0] - p) / 1.2: anim.speed_scale = 0.05
		else: anim.speed_scale = 1.2
	_glide()
	var here := global_position
	if _last == Vector3.INF: _last = here
	var v := (here - _last) / d
	_last = here
	if _state in ["walk", "trot", "run"] and v.length() < 0.2: v = global_basis.z * float(clips[_state].speed)
	_sv += ((-v * 0.022).limit_length(0.12) - _sw) * 70.0 * minf(d, 0.04) - _sv * 7.0 * minf(d, 0.04)
	_sw += _sv * minf(d, 0.04)
	var loc := global_basis.inverse() * _sw
	for m in fur: m.set_shader_parameter("sway", loc)
	body.tick(d)   # 그 안에서 _supple 을 부른다


## 부드러운 몸놀림(녹화 동작 위에 얹는다): 돌 때 척추가 휘고, 꼬리는 늦게 따라오며 출렁이고, 가까운 사람을 바라본다
var gaze := Vector3.INF
var _yaw := INF
var _turn := 0.0
var _tl := [0.0, 0.0]              # 꼬리 늦음: 각, 각속도
var _gz := [0.0, 0.0]              # 바라보는 각(좌우, 위아래)
const CALM := ["idle", "walk", "trot", "lie", "sit_loop", "guard", "sit"]
func _supple(d: float) -> void:
	var y := global_rotation.y
	if _yaw == INF: _yaw = y
	var w := clampf(angle_difference(_yaw, y) / d, -4.0, 4.0)
	_yaw = y
	_turn = lerpf(_turn, w, 1.0 - exp(-6.0 * d))
	var h := minf(d, 0.04)
	_tl[1] += ((-_turn * 0.22 - _tl[0]) * 60.0 - _tl[1] * 6.5) * h
	_tl[0] = clampf(_tl[0] + _tl[1] * h, -0.7, 0.7)
	var want := Vector2.ZERO
	if gaze != Vector3.INF and _state in CALM:
		var l := global_transform.affine_inverse() * gaze - skel.get_bone_global_pose(skel.find_bone("head")).origin
		if l.z > -0.4 * l.length(): want = Vector2(clampf(atan2(l.x, maxf(0.05, l.z)), -1.15, 1.15), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.6))
	for i in 2: _gz[i] = lerpf(_gz[i], want[i], 1.0 - exp(-3.2 * d))
	if absf(_turn) + absf(_tl[0]) + absf(_gz[0]) + absf(_gz[1]) < 0.004: return
	for q in [["spine1", _turn * 0.045, 0.0], ["spine2", _turn * 0.045, 0.0], ["neck1", _turn * 0.05 + _gz[0] * 0.28, -_gz[1] * 0.25], ["neck2", _turn * 0.05 + _gz[0] * 0.30, -_gz[1] * 0.25], ["head", _gz[0] * 0.38, -_gz[1] * 0.45],
			["tail1", _tl[0] * 0.5, 0.0], ["tail2", _tl[0] * 0.6, 0.0], ["tail3", _tl[0] * 0.7, 0.0], ["tail4", _tl[0] * 0.8, 0.0], ["tail5", _tl[0] * 0.8, 0.0]]:
		var b := skel.find_bone(q[0])
		if b >= 0: skel.set_bone_pose_rotation(b, (Quaternion(Vector3.UP, q[1]) * Quaternion(Vector3.RIGHT, q[2]) * skel.get_bone_pose_rotation(b)).normalized())
