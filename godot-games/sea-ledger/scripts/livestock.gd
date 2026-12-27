extends Node3D
## 가축과 개·고양이: 우리 안에서 스스로 산다. 풀을 뜯고, 몇 걸음 옮기고, 누워 되새김질하고, 서로 비켜 주고, 다가온 사람을 쳐다본다. 겉모습만 다룬다(수확·보상과 무관).
const Beast = preload("res://scripts/beast.gd")
# 하는 짓: [동작, 가장 짧게, 가장 길게, 자주]
const HABIT := {
	"cow": [["graze", 9, 20, 5], ["idle", 3, 6, 2], ["lie", 14, 30, 2], ["go", 0, 0, 3], ["stomp", 0, 0, 2], ["groom", 0, 0, 1], ["shake", 0, 0, 1], ["call", 0, 0, 1], ["scan", 0, 0, 1]],
	"sheep": [["graze", 7, 16, 6], ["idle", 2, 5, 2], ["lie", 10, 22, 1], ["go", 0, 0, 3], ["shake", 0, 0, 1], ["hop", 0, 0, 1], ["call", 0, 0, 1], ["scan", 0, 0, 1]],
	"goat": [["graze", 5, 11, 4], ["idle", 2, 4, 2], ["lie", 8, 16, 1], ["go", 0, 0, 5], ["hop", 0, 0, 2], ["butt", 0, 0, 1], ["shake", 0, 0, 1], ["groom", 0, 0, 1], ["scan", 0, 0, 1]],
	"dog": [["idle", 2, 4, 2], ["sit_loop", 5, 11, 4], ["lie", 8, 16, 2], ["sniff", 2, 2, 2], ["go", 0, 0, 5], ["stretch", 0, 0, 1], ["shake", 0, 0, 2], ["bow", 0, 0, 1], ["yawn", 0, 0, 1], ["scan", 0, 0, 1]],
	"cat": [["idle", 2, 4, 2], ["sit_loop", 5, 12, 3], ["lick", 3, 7, 3], ["lie", 10, 22, 3], ["go", 0, 0, 4], ["stretch", 0, 0, 2], ["yawn", 0, 0, 1], ["groom", 0, 0, 1], ["shake", 0, 0, 1]]}
const PACE := {"cow": 0.75, "sheep": 0.70, "goat": 0.85, "dog": 1.15, "cat": 0.62}
var pen := Rect2(-4, -2, 8, 4)      # 돌아다닐 땅(x, z)
var ground := Callable()
var watch: Node3D                   # 쳐다볼 사람
var herd: Array = []
var rng := RandomNumberGenerator.new()


func add(id: String, at: Vector2, layers := -1, z := 1.0) -> Node3D:
	if not Beast.has(id): return null
	var b: Node3D = Beast.new()
	add_child(b)
	b.build(id, layers)
	b.scale = Vector3.ONE * z * rng.randf_range(0.93, 1.06)
	b.position = Vector3(at.x, _y(at.x, at.y), at.y)
	b.rotation.y = rng.randf() * TAU
	if ground.is_valid(): b.body.ground = func(x: float, z: float) -> float: return to_global(Vector3(0, ground.call(to_local(Vector3(x, 0, z)).x, to_local(Vector3(x, 0, z)).z), 0)).y
	var a := {"b": b, "id": id, "t": rng.randf_range(1.0, 6.0), "v": 0.0, "to": Vector3.INF, "look": 0.0}
	herd.append(a)
	b.plain = UISkin.small()
	b.play(str(HABIT[id][0][0]), 0.0)
	b.anim.seek(rng.randf() * 3.0, true)
	return b

func _y(x: float, z: float) -> float:
	return ground.call(x, z) if ground.is_valid() else 0.0

func _process(d: float) -> void:
	for a in herd: _live(a, minf(d, 0.05))

func _next(a: Dictionary) -> void:
	var h: Array = HABIT[a.id]
	var sum := 0
	for q in h: sum += int(q[3])
	var r := rng.randi() % sum
	for q in h:
		r -= int(q[3])
		if r >= 0: continue
		if q[0] == "go":
			for i in 8:   # 앞쪽에서 고르고, 남이 선 자리는 피한다
				var an: float = a.b.rotation.y + rng.randf_range(-1.3, 1.3)
				var far := rng.randf_range(1.0, 3.6)
				var p: Vector3 = a.b.position + Vector3(sin(an), 0, cos(an)) * far
				if not pen.has_point(Vector2(p.x, p.z)): p = Vector3(rng.randf_range(pen.position.x, pen.end.x), 0, rng.randf_range(pen.position.y, pen.end.y))
				if herd.all(func(o): return o == a or (o.b.position - p).length() > 1.1):
					a.to = p
					break
			a.t = 14.0
		elif Beast.Body.ACTS.has(q[0]):   # 짓 하나(털기·기지개·망보기…)를 하고 다시 고른다
			a.b.play("idle", 0.6)
			a["do"] = str(q[0])
			a.t = float(Beast.Body.ACTS[q[0]].len) + rng.randf_range(0.8, 2.0)
		else:
			if a.b.clips.has(q[0]): a.b.play(q[0], 0.7)
			a.t = rng.randf_range(float(q[1]), float(q[2]))
		return

## 놀람은 옆으로 번진다: 사람이 갑자기 다가오면 한 마리가 고개를 들고, 곁의 짐승이 잇따라 비켜선다. 개는 반긴다
func _nerves(a: Dictionary, d: float) -> void:
	var b: Node3D = a.b
	a["scare"] = maxf(0.0, float(a.get("scare", 0.0)) - d)
	if a.has("news"):   # 곁에서 번져 온 놀람
		a.news -= d
		if a.news <= 0.0:
			a.erase("news")
			_spook(a, a.get("from", b.position), false)
	if not (watch and is_instance_valid(watch)): return
	var w: Vector3 = watch.global_position
	var near := b.global_position.distance_to(w)
	var was := float(a.get("near", near))
	a.near = near
	var rush := (was - near) / maxf(d, 0.001)
	if a.id == "dog":
		b.body.mood = "happy" if near < 3.2 else "calm"
		if near < 2.4 and rng.randf() < d * 0.12: b.body.act("bow")
	elif a.id != "cat" and near < 1.9 and rush > 1.2 and a.scare <= 0.0: _spook(a, to_local(w), true)

func _spook(a: Dictionary, from: Vector3, first: bool) -> void:
	if a.scare > 0.0: return
	var b: Node3D = a.b
	a.scare = 2.4
	a["do"] = ""
	b.body.mood = "afraid"
	get_tree().create_timer(3.0).timeout.connect(func(): if is_instance_valid(b): b.body.mood = "calm")
	var away: Vector3 = b.position - from
	away.y = 0.0
	var p: Vector3 = b.position + away.normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * rng.randf_range(1.6, 3.0)
	a.to = Vector3(clampf(p.x, pen.position.x, pen.end.x), 0, clampf(p.z, pen.position.y, pen.end.y))
	a.t = 3.0
	if b._state in ["graze", "lie"]: b.play("idle", 0.25)
	if first:
		for o in herd:
			if o != a and o.id != "dog" and o.id != "cat" and not o.has("news"):
				var far: float = o.b.position.distance_to(b.position)
				if far < 5.0:
					o["news"] = 0.12 + far * 0.16
					o["from"] = from

func _live(a: Dictionary, d: float) -> void:
	var b: Node3D = a.b
	a.t -= d
	if str(a.get("do", "")) != "" and a.b._state == "idle" and a.b.body.act(str(a.do)): a.do = ""
	_nerves(a, d)
	# 사람이 다가오면 잠깐씩 고개를 든다
	b.gaze = Vector3.INF
	if watch and is_instance_valid(watch):
		var far := b.global_position.distance_to(watch.global_position)
		a.look = maxf(0.0, a.look - d)
		if a.look <= 0.0 and far < 4.5 and rng.randf() < d * 0.35: a.look = rng.randf_range(1.8, 4.0)
		if a.look > 0.0: b.gaze = watch.global_position + Vector3(0, 1.45, 0)
	var top := 0.0
	if a.to != Vector3.INF:
		var go: Vector3 = a.to - b.position
		go.y = 0.0
		for o in herd:   # 부딪히기 전에 비켜 간다
			if o == a: continue
			var off: Vector3 = b.position - o.b.position
			off.y = 0.0
			if off.length() < 1.3: go += off.normalized() * (1.3 - off.length()) * 2.2
		if go.length() < 0.25 or a.t <= 0.0:
			a.to = Vector3.INF
			a.t = 0.6
		else:
			var yaw := atan2(go.x, go.z)
			var dif := angle_difference(b.rotation.y, yaw)
			a["w"] = lerpf(float(a.get("w", 0.0)), clampf(dif * 1.8, -1.3, 1.3), 1.0 - exp(-4.0 * d))   # 고개부터 돌리고 몸이 따라온다
			b.rotation.y += float(a.w) * d
			top = float(PACE[a.id]) * (2.6 if float(a.get("scare", 0.0)) > 0.0 else 1.0) * clampf(1.15 - absf(dif) * 0.6, 0.35, 1.0) * clampf(go.length() * 1.2, 0.4, 1.0)
	a.v = move_toward(float(a.v), top, d * (0.9 if top > a.v else 1.4))
	if a.v > 0.06:
		b.position += b.global_basis.z.normalized() * a.v * d
		b.position.y = _y(b.position.x, b.position.z)
		b.move(maxf(a.v, 0.16))
	elif a.to == Vector3.INF:
		if b._state in ["walk", "trot"]: b.play("idle", 0.6)
		if a.t <= 0.0: _next(a)
	if ground.is_valid():   # 비탈에 맞춰 몸이 기운다
		var f: Vector3 = b.basis.z.normalized() * 0.4
		var up: float = _y(b.position.x + f.x, b.position.z + f.z) - _y(b.position.x - f.x, b.position.z - f.z)
		b.rotation.x = lerpf(b.rotation.x, -atan2(up, 0.8) * 0.8, 1.0 - exp(-5.0 * d))
