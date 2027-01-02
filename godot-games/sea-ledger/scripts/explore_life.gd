extends Node3D
## 탐험지에서 함께 걷는 이들: 주인공·동료·개, 그리고 그 땅에 사는 짐승 떼. 겉모습만 다룬다(보상·판정 없음).
## 전투가 시작되면 걷던 자리를 넘겨주고(places), 끝나면 그 자리에서 다시 걷는다.
const Human = preload("res://scripts/human.gd")
const GaitSync = preload("res://scripts/locomotion_sync.gd")
const Beast = preload("res://scripts/beast.gd")
const Look = preload("res://scripts/captain_look.gd")
const R = preload("res://scripts/land_rules.gd")
var ex: Node3D
var hero: Node3D
var mate: Node3D
var dog: Node3D
var goal := 0.0            # 주인공이 갈 z
var v := 0.0
var mv := 0.0
var dv := 0.0
var herd: Array = []
var far_one: Node3D        # 멀리서 지나가는 큰 짐승
var far_t := 9.0
var mood := "walk"         # walk look search
var look_t := 0.0
var sniff := 2.0
var dog_to := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var low := false
var here := {}
var _knowledge_far := ""
# 실제 지식 카드·탐험지·항구의 희귀종 자료가 모두 같은 기존 네발짐승만 연결한다.
const KNOWLEDGE_FAR := {
	"am_jaguar": ["paramaribo_jungle", "paramaribo", "jaguar"],
	"am_moose": ["quebec_wilds", "quebec", "moose"],
	"zoo_bengal_tiger": ["calcutta_delta", "calcutta", "tiger"],
}

static func knowledge_far_target(card: String, site: Dictionary, port: String, rare: Array) -> String:
	var route: Array = KNOWLEDGE_FAR.get(card, [])
	if route.is_empty() or str(site.get("id", "")) != route[0] or port != route[1] or str(site.get("port", "")) != port:
		return ""
	if not (site.get("pool", []) as Array).has(card) or not rare.has(route[2]): return ""
	return str(route[2])

func setup(scene: Node3D, z: float, is_low: bool, port: String, site: Dictionary = {}, card := "") -> void:
	ex = scene
	low = is_low
	rng.randomize()
	goal = z
	here = (GameState.Life.data().ports as Dictionary).get(port, {})
	_knowledge_far = knowledge_far_target(str(card), site, port, here.get("rare", [])) if not low else ""
	var l: Dictionary = Look.clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = Human.for_nation(GameState.nation_id)
	l.arms = ""
	hero = _man(l, Vector3(ex.path_x(z), 0, z))
	hero.rotation.y = PI
	var ids: Array = GameState.saga.companions
	if not ids.is_empty() and not low:
		var best := str(ids[0])
		for id in ids:
			if R.category(str(GameState.Saga.comp(str(id)).get("role", ""))) == "warrior": best = str(id)
		var c: Dictionary = GameState.Saga.comp(best)
		var ml: Dictionary = Human.for_nation(str(c.get("nation", GameState.nation_id)))
		ml.arms = ""
		mate = _man(ml, Vector3(ex.path_x(z) + 1.5, 0, z + 1.3))
		mate.rotation.y = PI
		mate.body.friend = hero
	if Beast.has("dog") and not GameState.saga.get("pet", {}).is_empty():   # 친해진 내 강아지만 따라온다
		dog = _beast("dog", Vector3(ex.path_x(z) - 1.3, 0, z - 1.0), 5 if low else 12)
		dog.rotation.y = PI
		dog.body.mood = "happy"
	var fill := DirectionalLight3D.new()   # 해를 등지고 걸어도 옷과 털빛이 보이게 카메라 쪽에서 은은히
	fill.light_color = Color(0.88, 0.91, 1.0)
	fill.light_energy = 0.95
	fill.light_specular = 0.15
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-24, 12, 0)
	add_child(fill)
	stage(z)

func _man(l: Dictionary, at: Vector3) -> Node3D:
	var m: Node3D = Human.new()
	add_child(m)
	m.build(l)
	m.position = Vector3(at.x, ex.ground(at.x, at.z), at.z)
	m.alive(ex.ground, true)
	return m

func _beast(id: String, at: Vector3, layers: int) -> Node3D:
	var b: Node3D = Beast.new()
	add_child(b)
	b.build(id, layers)
	if id == "dog": load("res://scripts/puppy_view.gd").apply_coat(b, int(GameState.saga.get("pet", {}).get("coat", 0)))
	b.body.ground = ex.ground
	b.position = Vector3(at.x, ex.ground(at.x, at.z), at.z)
	return b

## 새 구역: 앞쪽 풀밭에 그 땅의 짐승 떼를 풀어 둔다
func stage(z: float) -> void:
	if ex.tidal_flat: return
	for h in herd:
		if h.b.position.z > z + 2.0 or h.gone: h.b.queue_free()
	herd = herd.filter(func(h): return not h.b.is_queued_for_deletion())
	var kinds: Array = (here.get("common", ["deer"]) as Array).filter(func(k): return Beast.has(str(k)) and not str(k) in ["boar", "wolf", "fox"])
	if kinds.is_empty(): kinds = ["deer"] if Beast.has("deer") else []
	if kinds.is_empty() or herd.size() > 2: return
	var id := str(kinds[rng.randi() % kinds.size()])
	var side := -1.0 if rng.randf() < 0.6 else 1.0
	var zc := z - rng.randf_range(12.0, 16.0)
	var c := Vector3(ex.path_x(zc) + side * rng.randf_range(4.5, 7.0), 0, zc)
	for i in (2 if low else 4):
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * (0.6 + 1.5 * i * 0.6)
		var b := _beast(id, p, 4 if low else 8)
		b.scale = Vector3.ONE * rng.randf_range(0.88, 1.05) * (0.72 if i == 3 else 1.0)   # 막내 한 마리
		b.rotation.y = rng.randf() * TAU
		b.play("graze" if b.clips.has("graze") else "idle", 0.0)
		b.anim.seek(rng.randf() * 2.0, true)
		herd.append({"b": b, "st": "eat", "t": rng.randf_range(1.0, 5.0), "v": 0.0, "dir": b.rotation.y, "gone": false, "news": -1.0})

func alarm(from: Vector3) -> void:   # 싸움·큰 소리: 모두 달아난다
	for h in herd: if h.st != "run": h.news = 0.1 + h.b.position.distance_to(from) * 0.05

## 살펴보기: 무릎을 굽히고 흔적을 줍는다 → 끝나는 데 걸리는 초
func search() -> float:
	mood = "search"
	hero.play("harvest", 0.3)
	if dog: dog.play("sniff", 0.3)
	return 2.6

func rest() -> void:
	mood = "look"
	hero.play("idle", 0.4)

func _process(d: float) -> void:
	if hero == null or not visible: return
	d = minf(d, 0.05)
	_walk(d)
	if mate: _follow(d)
	if dog: _dog(d)
	for h in herd: _wild(h, d)
	_far(d)

func _walk(d: float) -> void:
	if mood == "search": return
	var left := hero.position.z - goal
	var top := clampf(left * 0.9, 0.0, 3.4) if left > 0.12 else 0.0   # 멀면 달리고 가까우면 걸음을 줄인다
	v = move_toward(v, top, d * (5.5 if top > v else 5.0))
	if v > 0.06:
		mood = "walk"
		var z: float = hero.position.z - v * d
		var x: float = ex.path_x(z)
		var yaw := atan2(ex.path_x(z - 1.2) - x, -1.2)
		hero.rotation.y = lerp_angle(hero.rotation.y, yaw, 1.0 - exp(-6.0 * d))
		var from: Vector3 = hero.position
		hero.position = Vector3(x, ex.ground(x, z), z)
		GaitSync.travel(hero, hero.position - from, d, v)
		hero.body.gaze = Vector3.INF
	elif mood == "walk":
		mood = "look"
		hero.play("idle", 0.45)
	if mood == "look":   # 멈추면 가까운 짐승이나 앞길을 살핀다
		look_t -= d
		if look_t <= 0.0:
			look_t = rng.randf_range(2.0, 4.5)
			var h := herd.filter(func(q): return not q.gone)
			hero.body.friend = h[rng.randi() % h.size()].b if not h.is_empty() and rng.randf() < 0.7 else null

func _follow(d: float) -> void:
	var want: Vector3 = hero.position + Vector3(1.45, 0, 1.25)
	var to := want - mate.position
	to.y = 0.0
	mv = move_toward(mv, clampf(to.length() * 1.3, 0.0, 3.8) if to.length() > 0.45 else 0.0, d * 2.6)
	if mv > 0.08:
		mate.rotation.y = lerp_angle(mate.rotation.y, atan2(to.x, to.z), 1.0 - exp(-5.0 * d))
		var from: Vector3 = mate.position
		mate.position += to.normalized() * mv * d
		mate.position.y = ex.ground(mate.position.x, mate.position.z)
		GaitSync.travel(mate, mate.position - from, d, mv)
	elif mate._state in ["walk", "run"]: mate.play("idle", 0.4)

## 개: 앞장서 냄새를 맡고, 뒤처지면 달려오고, 짐승 떼를 보면 귀를 세운다
func _dog(d: float) -> void:
	sniff -= d
	if dog.busy(): return
	if sniff <= 0.0:
		sniff = rng.randf_range(2.2, 5.0)
		dog_to = Vector3(rng.randf_range(-2.4, -0.7) if rng.randf() < 0.7 else 2.2, 0, rng.randf_range(-4.2, -0.6))
		if v < 0.1:
			var r := rng.randf()
			if r < 0.30:
				dog.play("sniff", 0.35)
				return
			if r < 0.5: dog.body.act("shake")
			elif r < 0.65: dog.body.act("scan")
			elif r < 0.75: dog.body.act("stretch")
	if dog.body.act_n != "": return
	var to: Vector3 = hero.position + dog_to - dog.position
	to.y = 0.0
	dv = move_toward(dv, clampf(to.length() * 1.5, 0.0, 5.2) if to.length() > 0.5 else 0.0, d * 5.0)
	if dv > 0.12:
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(to.x, to.z), 1.0 - exp(-5.0 * d))
		dog.position += dog.global_basis.z.normalized() * dv * d
		dog.position.y = ex.ground(dog.position.x, dog.position.z)
		dog.move(dv)
	else:
		if dog._state in ["walk", "trot", "run"]: dog.play("idle", 0.35)
		dog.gaze = hero.global_position + Vector3(0, 1.4, 0) if fmod(sniff, 2.0) > 1.2 else Vector3.INF

func _wild(h: Dictionary, d: float) -> void:
	if h.gone: return
	var b: Node3D = h.b
	h.t -= d
	var from := hero.position - b.position
	from.y = 0.0
	var near := from.length()
	if h.news >= 0.0:   # 곁에서 번져 온 놀람
		h.news -= d
		if h.news < 0.0: _bolt(h)
	match str(h.st):
		"eat":
			if near < 9.5:
				h.st = "alert"
				h.t = rng.randf_range(0.9, 2.0)
				b.play("idle", 0.25)
				b.gaze = hero.global_position + Vector3(0, 1.4, 0)
				b.body.act("call" if rng.randf() < 0.2 else "scan")
			elif h.t <= 0.0:
				h.t = rng.randf_range(3.0, 8.0)
				var r := rng.randf()
				if r < 0.35:
					h.st = "step"
					h.dir = b.rotation.y + rng.randf_range(-1.0, 1.0)
					h.t = rng.randf_range(1.2, 2.6)
				elif r < 0.6:
					b.play("idle", 0.5)
					b.body.act(["scan", "stomp", "shake", "groom"][rng.randi() % 4])
				else: b.play("graze" if b.clips.has("graze") else "idle", 0.5)
		"step":
			h.v = move_toward(h.v, 0.7, d)
			if h.t <= 0.0:
				h.st = "eat"
				h.v = 0.0
				b.play("graze" if b.clips.has("graze") else "idle", 0.5)
		"alert":
			h.dir = atan2(from.x, from.z)
			b.rotation.y = lerp_angle(b.rotation.y, h.dir, 1.0 - exp(-1.5 * d))
			if near > 14.0:
				h.st = "eat"
				b.gaze = Vector3.INF
			elif h.t <= 0.0 or near < 5.0:
				_bolt(h)
				for o in herd: if o != h and o.st != "run" and o.news < 0.0: o.news = 0.10 + o.b.position.distance_to(b.position) * 0.10
		"run":
			h.v = move_toward(h.v, 8.0, d * 9.0)
			h.dir += sin(h.t * 2.3 + float(b.get_instance_id() % 7)) * 0.4 * d
			if near > 34.0:
				h.gone = true
				b.visible = false
				b.process_mode = Node.PROCESS_MODE_DISABLED
	if h.v > 0.05 and h.st in ["run", "step"]:
		b.rotation.y = lerp_angle(b.rotation.y, h.dir, 1.0 - exp(-(6.0 if h.st == "run" else 2.0) * d))
		b.position += b.global_basis.z.normalized() * h.v * d
		b.position.y = ex.ground(b.position.x, b.position.z)
		b.move(h.v)

func _bolt(h: Dictionary) -> void:
	var b: Node3D = h.b
	var away := b.position - hero.position
	h.st = "run"
	h.v = 1.5
	h.news = -1.0
	h.dir = atan2(away.x, minf(away.z, -2.0)) + rng.randf_range(-0.35, 0.35)   # 숲 안쪽으로
	b.gaze = Vector3.INF
	b.body.act_n = ""
	b.body.mood = "afraid"
	b.move(3.0)

func _far(d: float) -> void:   # 가끔 멀리서 큰 짐승이 숲 사이를 지나간다
	if ex.tidal_flat: return
	far_t -= d
	if far_one == null:
		if far_t > 0.0 or low: return
		var big: Array = (here.get("rare", []) as Array).filter(func(k): return Beast.has(str(k)))
		if big.is_empty(): big = ["fox"] if Beast.has("fox") else []
		if big.is_empty(): return
		# 기존 추첨 난수는 그대로 소비하고, 첫 희귀종 자리만 선택한 지식 대상에 맞춘다.
		var chosen := str(big[rng.randi() % big.size()])
		if _knowledge_far != "" and big.has(_knowledge_far): chosen = _knowledge_far
		_knowledge_far = ""
		far_one = _beast(chosen, Vector3(ex.path_x(hero.position.z - 24.0) - 15.0, 0, hero.position.z - 24.0), 6)
		far_one.rotation.y = PI * 0.5
		return
	var stop: bool = far_one.body.act_n != ""
	if far_t < -7.0 and far_t > -7.2 and not stop:
		far_one.play("idle", 0.4)
		far_one.body.act("scan")
		return
	if stop:
		far_one.gaze = hero.global_position
		return
	far_one.gaze = Vector3.INF
	far_one.position += far_one.global_basis.z.normalized() * 1.2 * d
	far_one.position.y = ex.ground(far_one.position.x, far_one.position.z)
	far_one.move(1.2)
	if absf(far_one.position.x - hero.position.x) > 22.0 and far_t < -10.0:
		far_one.queue_free()
		far_one = null
		far_t = rng.randf_range(14.0, 26.0)

## 전투로 넘기고 돌려받는 자리
func places() -> Dictionary:
	return {"hero": hero.position, "yaw": hero.rotation.y, "dog": dog.position if dog else hero.position, "mate": mate.position if mate else hero.position}

func hand_over(on: bool) -> void:
	for m in [hero, mate, dog]:
		if m:
			m.visible = not on
			m.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

func back_from(w: Control) -> void:   # 이긴 자리에서 이어 걷는다
	hand_over(false)
	if is_instance_valid(w.hero):
		hero.position = w.hero.position
		hero.rotation.y = w.hero.rotation.y
	if dog and not (w.pet as Dictionary).is_empty() and is_instance_valid(w.pet.man):
		dog.position = w.pet.man.position
		dog.rotation = w.pet.man.rotation
		dog.body.mood = "happy"
	if mate and (w.mate as Dictionary).has("man") and is_instance_valid(w.mate.man): mate.position = w.mate.man.position
	goal = minf(goal, hero.position.z)
	rest()
