extends Node3D
## 가축과 개·고양이: 우리 안에서 스스로 산다. 풀을 뜯고, 몇 걸음 옮기고, 누워 되새김질하고, 서로 비켜 주고, 다가온 사람을 쳐다본다. 겉모습만 다룬다(수확·보상과 무관).
const Beast = preload("res://scripts/beast.gd")
# 하는 짓: [동작, 가장 짧게, 가장 길게, 자주]
const HABIT := {
	"cow": [["graze", 9, 20, 5], ["idle", 3, 6, 2], ["lie", 14, 30, 2], ["go", 0, 0, 3]],
	"sheep": [["graze", 7, 16, 6], ["idle", 2, 5, 2], ["lie", 10, 22, 1], ["go", 0, 0, 3]],
	"goat": [["graze", 5, 11, 4], ["idle", 2, 4, 2], ["lie", 8, 16, 1], ["go", 0, 0, 5]],
	"dog": [["idle", 2, 4, 2], ["sit_loop", 5, 11, 4], ["lie", 8, 16, 2], ["sniff", 2, 2, 2], ["go", 0, 0, 5]],
	"cat": [["idle", 2, 4, 2], ["sit_loop", 5, 12, 3], ["lick", 3, 7, 3], ["lie", 10, 22, 3], ["go", 0, 0, 4]]}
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
	var a := {"b": b, "id": id, "t": rng.randf_range(1.0, 6.0), "v": 0.0, "to": Vector3.INF, "look": 0.0}
	herd.append(a)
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
		else:
			if a.b.clips.has(q[0]): a.b.play(q[0], 0.7)
			a.t = rng.randf_range(float(q[1]), float(q[2]))
		return

func _live(a: Dictionary, d: float) -> void:
	var b: Node3D = a.b
	a.t -= d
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
			top = float(PACE[a.id]) * clampf(1.15 - absf(dif) * 0.6, 0.35, 1.0) * clampf(go.length() * 1.2, 0.4, 1.0)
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
