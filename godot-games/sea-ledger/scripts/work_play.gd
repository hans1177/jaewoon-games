extends RefCounted
## 손으로 하는 과수원·공방(오너 2026-12-27 18:08 "너무 단순 클릭 아니야?"): 박자 맞춰 누르기 대신 손가락이 곧 일이 된다.
##  fruit 나무를 흔들고 바구니로 받기(풋열매는 피하기) · loom 북 밀기 · forge 풀무질 → 식기 전에 망치질 · shape 돌아가는 유리 빚기 · trace 금 따라 톱질·새김·바느질 · mix 붓고 젓기
## 점수(0~1)만 work_view 에 넘긴다. 값·보상·기록은 그대로 life.gd 규칙이 정한다.
const Folk = preload("res://scripts/port_folk.gd")
const SkillVfx = preload("res://scripts/skill_vfx.gd")
const VfxQuality = preload("res://scripts/quiet.gd")
const BY_GROUP := {"textile": "loom", "hide": "trace", "metal": "forge", "stone": "trace", "wood": "trace", "glass": "shape", "herbal": "mix", "food": "mix", "farm": "mix"}
const TOP := 0.91          # 작업대 윗면
var v: Control
var k := ""
var good := ""
var rounds := 4
var step_ := 0             # 한 판 안의 단계
var t := 0.0
var down := false
var finger := Vector2.ZERO
var tip := ""
var val := 0.0             # 게이지
var q_sum := 0.0
var q_n := 0
var node: Node3D           # 이 놀이의 물건이 붙는 곳
var parts := {}
var pts: Array = []
var rng := RandomNumberGenerator.new()


static func kind_of(g: String) -> String:
	if g in ["iron", "copper", "steel", "cannon", "weapons"]: return "forge"
	for w in GameState.Life.data().workshop:
		if str(w.output) == g:
			if g == "p_resin": return "mix"
			return BY_GROUP.get(str(w.group), "mix")
	return "trace"


func setup(view: Control, kind: String, g: String, lesson: bool) -> void:
	v = view
	k = kind
	good = g
	rng.seed = hash(g) + 7
	node = Node3D.new()
	v.stage.add_child(node)
	rounds = {"fruit": 4, "loom": 12, "forge": 3, "shape": 3, "trace": 4, "mix": 6}[k]
	if lesson: rounds = {"fruit": 2, "loom": 7, "forge": 2, "shape": 2, "trace": 2, "mix": 4}[k]
	call("_%s_set" % k)
	_round()


func step(d: float) -> void:
	t += d
	call("_%s_step" % k, d)


func press(p: Vector2) -> void:
	down = true
	finger = p
	_do("_press")


## 글쇠로 누를 때 겨누는 곳
func aim() -> Vector2:
	if k == "forge" and step_ == 1: return _scr(Vector3(parts.x, parts.y, -0.62))
	return v.size * 0.5


func drag(p: Vector2, rel: Vector2) -> void:
	finger = p
	if has_method("_%s_drag" % k): call("_%s_drag" % k, rel)


func release() -> void:
	down = false
	_do("_release")


func _do(s: String) -> void:
	if has_method("_%s%s" % [k, s]): call("_%s%s" % [k, s])


func _round() -> void:
	t = 0.0
	step_ = 0
	val = 0.0
	q_sum = 0.0
	q_n = 0
	call("_%s_round" % k)


## 한 판 끝: 점수를 넘기고 다음 판으로
func _done(q: float) -> void:
	v.mark(clampf(q, 0.0, 1.0))
	if not v.over: _round()


## 작은 성공 하나(이어서 n번)
func _skill_fx(parent: Node3D, at_: Vector3, id: String, q: float, index: int, tint := Color.WHITE) -> void:
	var settings := L._load_settings()
	var reduced := bool(settings.get("reduced_motion", false)) or bool(settings.get("reduce_motion", false))
	SkillVfx.spawn(parent, at_, id, q, v.small, VfxQuality.gfx(), reduced, hash(good + ":" + str(index)), tint)

func _hit(q: float) -> void:
	q_sum += q
	q_n += 1
	v.streak(q)


## 손가락이 가리키는 곳: 수평면(y) 또는 세로면(z)
func _at(y := INF, z := INF) -> Vector3:
	var s := Vector2(v.vp.size) / v.size
	var o: Vector3 = v.cam.project_ray_origin(finger * s)
	var n: Vector3 = v.cam.project_ray_normal(finger * s)
	var u := ((y - o.y) / minf(-0.001, n.y)) if y != INF else ((z - o.z) / maxf(0.001, n.z))
	return o + n * clampf(u, 0.1, 40.0)


func _scr(p: Vector3) -> Vector2: return v.cam.unproject_position(p) * v.size / Vector2(v.vp.size)


func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## 지피티가 그린 공방 재질(쇠·구리·가죽·모직·대리석)
func _tex(n: String, k: float, rough := 0.7, metal := 0.0, c := Color.WHITE) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	var p := "res://assets/env/craft_%s" % n
	if ResourceLoader.exists(p + ".webp"):
		m.albedo_texture = load(p + ".webp")
		m.normal_enabled = true
		m.normal_texture = load(p + "_n.webp")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * k
	return m


func _box(c: Vector3, d: Vector3, m: Material, to: Node3D = node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = d
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	to.add_child(mi)
	return mi


func _rod(a: Vector3, b: Vector3, r: float, m: Material, to: Node3D = node) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	Folk._tube(s, [a, b], r, Color.WHITE, 10)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	to.add_child(mi)
	return mi


func _turned(prof: Array, m: Material, n := 28) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	Folk._lathe(s, Vector3.ZERO, prof, Color.WHITE, n)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	node.add_child(mi)
	return mi


func _anim(s: String) -> void:
	if v.man._state != s: v.man.play(s, 0.2)


# ---------- 과수원: 흔들고 받기 ----------
var fly: Array = []        # 떨어지는 열매 {n, v, ripe, st}
var hang: Array = []
var due: Array = []
var ripe_n := 0
var got_n := 0
var bad_n := 0
const RIM := 1.02
func _fruit_set() -> void:
	hang = v.hang
	hang.shuffle()
	parts.o = v.tree_at
	parts.green = _mat(Color(0.52, 0.64, 0.24), 0.45)
	for i in hang.size():
		var a: Node3D = hang[i]
		var ripe := i % 10 >= 3
		a.set_meta("ripe", ripe)
		if not ripe:
			(a as MeshInstance3D).material_override = parts.green
			a.scale *= 0.82
	var b: Node3D = v.basket
	b.get_parent().remove_child(b)
	v.man.add_child(b)
	b.position = Vector3(0, 0.86, 0.40)
	b.scale = Vector3.ONE * 0.86 / v.man.scale.x
	parts.pile = 0


func _fruit_round() -> void:
	tip = "WP_SHAKE"
	due = []
	fly = []
	parts.dir = 0.0
	parts.gone = 0.0


func _fruit_drag(rel: Vector2) -> void:
	if step_ != 0: return
	var dir := signf(rel.x)
	if absf(rel.x) < 1.0: return
	val += absf(rel.x) / v.size.x * 0.55
	if dir != parts.dir:   # 방향을 바꿀 때 가지가 크게 휜다
		parts.dir = dir
		val += 0.07
		v.leaves(parts.o + Vector3(rng.randf_range(-1.2, 1.2), 2.4, -0.6))
		Sfx.play("rustle", -4.0, rng.randf_range(0.8, 1.1))
	parts.kick = clampf(rel.x / v.size.x * 9.0, -1.0, 1.0)


func _fruit_step(d: float) -> void:
	var tr: Node3D = v.tree_node
	parts.kick = lerpf(float(parts.get("kick", 0.0)), 0.0, 1.0 - exp(-5.0 * d))
	tr.rotation.z = lerpf(tr.rotation.z, -float(parts.kick) * 0.055, 1.0 - exp(-14.0 * d))
	var o: Vector3 = parts.o
	var man: Node3D = v.man
	if step_ == 0:
		if v.auto:
			val += d * 0.9
			parts.kick = sin(t * 14.0)
		else: val = maxf(0.0, val - d * 0.10)
		if val >= 1.0:
			step_ = 1
			tip = "WP_CATCH"
			_pick(o)
	else:
		for q in due:
			q[0] -= d
			if q[0] <= 0.0: _let_go(q[1])
		due = due.filter(func(q): return q[0] > 0.0)
	# 사람: 손가락(또는 좌우 글쇠)을 따라 바구니를 옮긴다
	var want := man.position.x
	if step_ == 1:
		if v.auto:
			for f in fly:
				if f.ripe and f.st == 0:
					want = f.n.global_position.x
					break
		elif down: want = _at(INF, man.position.z).x
		want -= Input.get_axis("ui_left", "ui_right") * 0.8   # 카메라가 +z 를 본다: 화면 오른쪽이 -x
	want = clampf(want, o.x - 2.1, o.x + 2.1)
	var was := man.position.x
	man.position.x = move_toward(was, want, d * 4.2)
	var vel := (man.position.x - was) / maxf(d, 0.001)
	man.position.y = v.ex.ground(man.position.x, man.position.z)
	_anim("carry_walk")
	man.pace = clampf(absf(vel) / 1.5, 0.0, 2.2)
	man.rotation.y = lerp_angle(man.rotation.y, PI - clampf(vel * 0.22, -0.75, 0.75), 1.0 - exp(-10.0 * d))
	for f in fly:
		var n: Node3D = f.n
		if f.st == 0:
			f.v += 3.4 * d
			n.global_position.y -= f.v * d
			n.global_position.z = lerpf(n.global_position.z, man.position.z - 0.36, 1.0 - exp(-4.0 * d))
			n.rotation += Vector3(2.0, 0, 1.4) * d
			var rim := man.position.y + RIM
			var bx: Vector3 = v.basket.global_position
			if n.global_position.y < rim + 0.16 and n.global_position.y > rim - 0.22 and Vector2(n.global_position.x - bx.x, 0).length() < 0.40: _caught(f)
			elif n.global_position.y < v.ex.ground(n.global_position.x, n.global_position.z) + 0.03:
				f.st = 2
				v.dust(n.global_position, Color(0.42, 0.36, 0.22))
				Sfx.play("flop", -10.0, 0.9)
				if f.ripe: v.streak(0.0)
	if step_ == 1 and due.is_empty() and fly.all(func(f): return f.st != 0):
		parts.gone += d
		if parts.gone > 0.5: _done((got_n - 0.5 * bad_n) / maxf(1.0, ripe_n))


func _pick(o: Vector3) -> void:   # 이번에 떨어질 일곱: 익은 것 다섯, 풋열매 둘
	ripe_n = 0
	got_n = 0
	bad_n = 0
	var late := 0.15
	var last := 99.0
	for want in [true, true, false, true, true, false, true]:
		var best: Node3D = null
		for a in hang:
			if bool(a.get_meta("ripe")) == want and absf(a.global_position.x - o.x) < 1.95 and a.global_position.z < o.z + 0.9 and (best == null or absf(absf(a.global_position.x - last) - 1.1) < absf(absf(best.global_position.x - last) - 1.1)): best = a
		if best == null: continue
		hang.erase(best)
		last = best.global_position.x
		due.append([late, best])
		if want: ripe_n += 1
		late += lerpf(0.62, 0.42, v.at / float(rounds))


func _let_go(a: Node3D) -> void:
	var g := a.global_position
	a.get_parent().remove_child(a)
	node.add_child(a)
	a.global_position = g
	a.scale = Vector3.ONE * (1.75 if a.get_meta("ripe") else 1.5)
	fly.append({"n": a, "v": 0.2, "ripe": a.get_meta("ripe"), "st": 0})


func _caught(f: Dictionary) -> void:
	f.st = 1
	var n: Node3D = f.n
	n.get_parent().remove_child(n)
	v.basket.add_child(n)
	var i: int = parts.pile
	parts.pile = i + 1
	var a := i * 2.4
	var r := 0.17 * sqrt(fmod(i * 0.37, 1.0))
	n.position = Vector3(cos(a) * r, 0.16 + 0.012 * minf(i, 16.0), sin(a) * r)
	n.scale = Vector3.ONE * 1.5
	if f.ripe:
		got_n += 1
		Sfx.play("catch", -2.0, 0.95 + 0.03 * v.combo)
		v.streak(1.0)
		# Real ripe fruit is already in the basket. No effect on green fruit.
		_skill_fx(v.basket, n.position + Vector3(0, 0.07, 0), "orchard_ripe_catch", 1.0, i)
	else:
		bad_n += 1
		Sfx.play("reel_miss", -6.0, 0.9)
		v.streak(0.0)
		v.say("WP_GREEN", 0.0)


# ---------- 작업대 공통 ----------
func _bench_cam(eye := Vector3(-0.35, 1.78, -2.55), look := Vector3(-0.02, 1.02, -0.35)) -> void:
	v.cam_to = eye
	v.cam_look = look


func _tone() -> Color:
	return {"p_cloth_wool": Color(0.82, 0.75, 0.62), "p_cloth_cotton": Color(0.93, 0.91, 0.85), "p_dye": Color(0.16, 0.24, 0.50)}.get(good, Color(0.80, 0.70, 0.55))


# ---------- 베틀: 북을 좌우로 민다 ----------
func _loom_set() -> void:
	_bench_cam(Vector3(-0.05, 1.95, -2.05), Vector3(0.0, 0.98, -0.52))
	var wd: Material = v.slab("wood", Color(0.70, 0.52, 0.34), 1.6)
	var dk: Material = v.slab("wood", Color(0.42, 0.29, 0.19), 1.6)
	for x in [-0.62, 0.62]:
		_box(Vector3(x, TOP + 0.05, -0.62), Vector3(0.07, 0.10, 0.74), dk)
		_box(Vector3(x, TOP + 0.24, -0.46), Vector3(0.06, 0.42, 0.06), wd)
	for z in [-0.95, -0.29]: _rod(Vector3(-0.66, TOP + 0.10, z), Vector3(0.66, TOP + 0.10, z), 0.035, wd)
	_rod(Vector3(-0.64, TOP + 0.44, -0.46), Vector3(0.64, TOP + 0.44, -0.46), 0.022, wd)
	var th := _mat(Color(0.90, 0.86, 0.76), 0.95)
	for g in 2:   # 날실 두 벌: 번갈아 벌어진다
		var w := Node3D.new()
		node.add_child(w)
		parts["warp%d" % g] = w
		for i in 24:
			var x := -0.48 + 0.0417 * (i + 0.5 * g) - 0.01
			_rod(Vector3(x, 0, -0.95), Vector3(x, 0, -0.46), 0.0032, th, w)
			_rod(Vector3(x, 0, -0.46), Vector3(x, 0, -0.29), 0.0032, th, w)
	parts.cloth = Node3D.new()
	node.add_child(parts.cloth)
	parts.reed = _box(Vector3(0, TOP + 0.16, -0.46), Vector3(1.10, 0.11, 0.022), wd)
	var sh := _turned([[-0.115, 0.002], [-0.08, 0.020], [0.0, 0.030], [0.08, 0.020], [0.115, 0.002]], v.slab("wood", Color(0.86, 0.62, 0.34), 3.0), 16)
	sh.rotation.z = PI * 0.5
	sh.scale = Vector3(0.75, 1, 1)
	parts.shuttle = sh
	parts.side = 1.0
	sh.position = Vector3(0.62, TOP + 0.12, -0.56)
	parts.weft = _rod(Vector3.ZERO, Vector3(1, 0, 0), 0.004, _mat(_tone(), 0.95))
	parts.weft.visible = false


func _loom_round() -> void:
	tip = "WP_SHUTTLE"
	parts.go = false
	_anim("knit")


func _loom_press() -> void:
	parts.go = step_ == 0


func _loom_step(d: float) -> void:
	var sh: Node3D = parts.shuttle
	var side: float = parts.side
	var n: int = v.at
	var open := 0.035 if step_ == 0 else 0.0
	for g in 2:
		var w: Node3D = parts["warp%d" % g]
		w.position.y = lerpf(w.position.y, TOP + 0.12 + open * (1.0 if (g + n) % 2 else -1.0), 1.0 - exp(-12.0 * d))
	if step_ == 0:
		val += d
		var x := sh.position.x
		if v.auto: x = move_toward(x, -side * 0.62, d * 2.2)
		elif Input.is_action_pressed("ui_accept"): x = move_toward(x, -side * 0.62, d * 2.0)
		elif parts.go and down:
			var want := clampf(_at(TOP + 0.12).x, -0.62, 0.62)
			x = lerpf(x, want, 1.0 - exp(-16.0 * d)) if signf(want - x) == -side else x   # 되돌아가지는 않는다
		if val < 0.05 and x != sh.position.x: Sfx.play("whoosh", -12.0, 1.3)
		sh.position.x = x
		sh.position.y = TOP + 0.12 + 0.01 * sin(t * 6.0)
		var wf: Node3D = parts.weft
		wf.visible = absf(x - side * 0.62) > 0.05
		wf.position = Vector3(side * 0.5, TOP + 0.12, -0.56)
		wf.scale.x = clampf(x, -0.5, 0.5) - side * 0.5
		if absf(x + side * 0.60) < 0.06:   # 다 건넜다 → 바디로 친다
			step_ = 1
			t = 0.0
			parts.side = -side
			parts.q = 1.0 if val < 1.5 else (0.75 if val < 2.4 else 0.4)
			Sfx.play("whoosh", -8.0, 1.2 + 0.03 * n)
	else:
		var zz := -0.95 + 0.42 * (n + 1.0) / rounds
		var u := clampf(t / 0.30, 0.0, 1.0)
		parts.reed.position.z = lerpf(-0.46, zz, sin(u * PI))
		if u >= 0.5 and parts.weft.visible:
			parts.weft.visible = false
			Sfx.play("loom", -3.0, 0.95 + 0.01 * n)
			_cloth_row(n)
			# Actual completed weft row; reuse authored cloth color, not a new reward.
			_skill_fx(node, Vector3(0, TOP + 0.138, zz), "loom_row_success", float(parts.q), n, _tone().lightened(0.30))
			v.shake = 0.010
		if u >= 1.0: _done(parts.q)


func _cloth_row(n: int) -> void:
	var w := 0.42 / rounds
	var c := _tone()
	var rows := maxi(2, int(24.0 / rounds))
	for r in rows:
		var z := -0.95 + w * n + w * (r + 0.5) / rows
		var band := c.darkened(0.22) if (n * rows + r) % 9 == 4 else c
		for i in 1:
			var m := _tex("wool", 5.0, 0.97, 0.0, band.lightened(0.18 + 0.05 * ((n * rows + r) % 2)))
			_box(Vector3(0, TOP + 0.122, z), Vector3(1.0, 0.012, w / rows * 0.94), m, parts.cloth)


# ---------- 대장간: 풀무질 → 식기 전에 망치질 ----------
const HITS := 5
func _forge_set() -> void:
	_bench_cam(Vector3(-0.42, 1.72, -2.30), Vector3(0.02, 1.02, -0.45))
	var ir := _tex("forge_iron", 3.0, 0.5, 0.6)
	_box(Vector3(0, TOP + 0.03, -0.62), Vector3(0.42, 0.06, 0.26), ir)
	_box(Vector3(0, TOP + 0.10, -0.62), Vector3(0.24, 0.10, 0.17), ir)
	_box(Vector3(0, TOP + 0.18, -0.62), Vector3(0.62, 0.07, 0.24), ir)
	var horn := _turned([[0.0, 0.10], [0.10, 0.075], [0.22, 0.012]], ir, 16)
	horn.position = Vector3(-0.30, TOP + 0.175, -0.62)
	horn.rotation.z = PI * 0.5
	horn.scale = Vector3(0.35, 1, 1.1)
	parts.y = TOP + 0.24
	parts.bar = Node3D.new()
	node.add_child(parts.bar)
	parts.hot = _mat(Color(0.23, 0.22, 0.23), 0.55, 0.6)
	parts.hot.emission_enabled = true
	for i in 10:   # 열 토막: 때린 곳이 납작하고 넓어진다
		var b := _box(Vector3(-0.225 + 0.05 * i, 0, 0), Vector3(0.052, 0.062, 0.062), parts.hot, parts.bar)
		parts["b%d" % i] = b
	parts.bar.position = Vector3(0, parts.y, -0.62)
	var tong := _mat(Color(0.12, 0.12, 0.13), 0.5, 0.7)
	_rod(Vector3(0.25, parts.y + 0.02, -0.62), Vector3(0.72, parts.y + 0.05, -0.40), 0.011, tong)
	_rod(Vector3(0.25, parts.y - 0.02, -0.62), Vector3(0.74, parts.y + 0.02, -0.44), 0.011, tong)
	parts.glow = v.lamp(Vector3(0, parts.y + 0.25, -0.75), Color(1.0, 0.45, 0.14), 0.0, 2.6)
	parts.air = 0.0


func _forge_round() -> void:
	tip = "WP_BELLOWS"
	parts.x = 99.0
	for i in 10:
		var b: Node3D = parts["b%d" % i]
		b.scale = Vector3(1.0, rng.randf_range(0.95, 1.35), rng.randf_range(0.85, 1.05))
	_anim("idle")


func _forge_press() -> void:
	if step_ == 0:
		Sfx.play("bellows", -2.0)
		return
	if t < 0.16: return
	t = 0.0
	var x := _at(parts.y).x
	_strike(x)


func _strike(x: float) -> void:
	var e := absf(x - float(parts.x))
	var q := 0.0
	if val < 0.30: q = 0.15   # 다 식었다
	elif e < 0.055: q = 1.0
	elif e < 0.12: q = 0.65
	else: q = 0.2
	_anim("hammer")
	v.man.pace = 1.6
	Sfx.play("anvil", -4.0 if q >= 0.6 else -10.0, 0.92 + 0.03 * q_n if q >= 0.6 else 0.7)
	v.sparks(Vector3(clampf(x, -0.25, 0.25), parts.y + 0.05, -0.64), q * val)
	v.shake = 0.03 * (0.4 + q)
	for i in 10:
		var b: Node3D = parts["b%d" % i]
		var w := exp(-pow((b.position.x - x) / 0.055, 2.0)) * (0.5 + 0.5 * q)
		b.scale.y = lerpf(b.scale.y, 0.50, w)
		b.scale.z = lerpf(b.scale.z, 1.75, w)
	_hit(q)
	if q_n >= HITS or val < 0.18:   # 담금질
		step_ = 2
		t = 0.0
		tip = ""
		v.splash(Vector3(0, parts.y, -0.62), Color(0.85, 0.88, 0.9))
		Sfx.play("quench", -3.0)
		return
	_bump()


func _bump() -> void:   # 다음에 때릴 곳: 앞 자리에서 떨어진 데
	var x := float(parts.x)
	while absf(x - float(parts.x)) < 0.11 or x > 1.0: x = rng.randf_range(-0.20, 0.20)
	parts.x = x


func _forge_step(d: float) -> void:
	match step_:
		0:
			if v.auto: down = val < 0.86
			val = clampf(val + (0.42 if down else -0.16) * d, 0.0, 1.08)
			if v.embers: v.embers.speed_scale = 2.4 if down else 1.0
			if not down and val > 0.55 or val >= 1.08:
				parts.over = val >= 0.99
				if parts.over: v.say("WP_BURNT", 0.0)
				q_sum += 0.2 if parts.over else (1.0 if val > 0.80 else 0.6)
				q_n = 0
				step_ = 1
				t = 0.0
				tip = "WP_STRIKE"
				_bump()
		1:
			val = maxf(0.0, val - 0.105 * d)
			if v.auto and t > 0.55:
				t = 0.0
				_strike(parts.x)
			elif val <= 0.16: _strike(99.0)
		2:
			val = maxf(0.0, val - 1.6 * d)
			if t > 0.8: _done(q_sum / (HITS + 1.0))
	var h: float = clampf(val, 0.0, 1.0)
	parts.hot.emission = Color(0.55, 0.03, 0.0).lerp(Color(1.0, 0.42, 0.08), smoothstep(0.2, 0.7, h)).lerp(Color(1.0, 0.86, 0.55), smoothstep(0.75, 1.0, h))
	parts.hot.emission_energy_multiplier = 3.2 * smoothstep(0.10, 0.9, h)
	parts.glow.light_energy = 2.4 * h


# ---------- 유리: 도는 덩어리를 본 모양에 맞춘다 ----------
const RING := 11
const VASES := [[0.10, 0.15, 0.17, 0.16, 0.13, 0.09, 0.07, 0.065, 0.07, 0.085, 0.10], [0.07, 0.06, 0.05, 0.07, 0.12, 0.155, 0.17, 0.165, 0.15, 0.14, 0.14], [0.13, 0.17, 0.185, 0.17, 0.13, 0.08, 0.055, 0.05, 0.05, 0.05, 0.075]]
func _shape_set() -> void:
	_bench_cam(Vector3(-0.10, 1.60, -2.25), Vector3(0.0, 1.16, -0.5))
	_turned([[0.0, 0.20], [0.035, 0.20], [0.036, 0.0]], v.slab("wood", Color(0.5, 0.36, 0.24), 2.0)).position = Vector3(0, TOP, -0.62)
	var m := _mat(Color(1.0, 0.62, 0.30, 0.86), 0.06)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.34, 0.06)
	m.emission_energy_multiplier = 0.9
	m.rim_enabled = true
	parts.m = m
	parts.glow = v.lamp(Vector3(0, TOP + 0.35, -0.95), Color(1.0, 0.55, 0.22), 1.1, 2.4)


func _shape_round() -> void:
	tip = "WP_SHAPE"
	pts = []
	for i in RING: pts.append(0.115)
	parts.goal = VASES[v.at % VASES.size()]
	parts.m.emission_energy_multiplier = 0.9
	_shape_mesh()
	_anim("polish")


func _shape_mesh() -> void:
	if parts.get("vase"): parts.vase.queue_free()
	var pr: Array = [[0.0, 0.0]]
	for i in (RING - 1) * 3 + 1:   # 매끈하게
		var u := i / 3.0
		var a := int(u)
		pr.append([0.44 * u / (RING - 1), cubic_interpolate(pts[a], pts[mini(a + 1, RING - 1)], pts[maxi(a - 1, 0)], pts[mini(a + 2, RING - 1)], u - a)])
	parts.vase = _turned(pr, parts.m, 32)
	parts.vase.position = Vector3(0, TOP + 0.037, -0.62)
	parts.dirty = false


func _err() -> float:
	var e := 0.0
	for i in RING: e += absf(pts[i] - parts.goal[i])
	return e / RING


func _shape_step(d: float) -> void:
	if parts.get("vase"): parts.vase.rotation.y += d * 7.0
	if step_ == 0:
		val = clampf(1.0 - (_err() - 0.006) / 0.034, 0.0, 1.0)
		if v.auto:
			for i in RING: pts[i] = lerpf(pts[i], parts.goal[i], 1.0 - exp(-1.3 * d))
			_shape_mesh()
		elif down:
			var p := _at(INF, -0.62)
			var y := (p.y - TOP - 0.037) / 0.44 * (RING - 1)
			var r := clampf(absf(p.x), 0.045, 0.20)
			if y > -0.8 and y < RING - 0.2:
				for i in RING:
					var w := exp(-pow((i - y) / 0.95, 2.0))
					pts[i] = lerpf(pts[i], r, w * (1.0 - exp(-5.5 * d)))
				_shape_mesh()
		if val >= 0.97 or t > 16.0:
			step_ = 1
			parts.q = 1.0 if val >= 0.97 else val
			t = 0.0
			Sfx.play("glass", -4.0)
	else:   # 식으며 맑아진다
		parts.m.emission_energy_multiplier = 0.9 * maxf(0.0, 1.0 - t)
		if t > 1.1: _done(parts.q)


# ---------- 금 따라가기: 톱질 · 새김 · 바느질 ----------
const LINES := [[[-0.42, -0.62], [0.42, -0.62]], [[-0.40, -0.50], [-0.15, -0.76], [0.15, -0.48], [0.40, -0.74]], [[-0.36, -0.62], [-0.20, -0.46], [0.02, -0.54], [0.06, -0.72], [0.24, -0.78], [0.38, -0.60]], [[-0.34, -0.74], [-0.38, -0.54], [-0.14, -0.46], [0.02, -0.62], [0.18, -0.78], [0.38, -0.70], [0.34, -0.50]]]
func _trace_set() -> void:
	_bench_cam(Vector3(-0.05, 2.05, -1.85), Vector3(0.0, 0.95, -0.56))
	var g := "hide"
	for w in GameState.Life.data().workshop:
		if str(w.output) == good: g = str(w.group)
	parts.g = g
	var m: Material = {"wood": v.slab("wood", Color(0.84, 0.62, 0.40), 1.6), "stone": _tex("marble", 1.6, 0.35)}.get(g, _tex("leather", 2.0, 0.8))
	_box(Vector3(0, TOP + 0.02, -0.62), Vector3(1.12, 0.04 if g != "hide" else 0.012, 0.52), m)
	parts.y = TOP + (0.041 if g != "hide" else 0.027)
	parts.groove = _mat({"wood": Color(0.22, 0.12, 0.06), "stone": Color(0.42, 0.39, 0.36)}.get(g, Color(0.95, 0.86, 0.62)), 0.95)
	var tool_ := Node3D.new()
	node.add_child(tool_)
	parts.tool = tool_
	var st := _mat(Color(0.72, 0.74, 0.78), 0.25, 0.9)
	_rod(Vector3.ZERO, Vector3(-0.02, 0.10, 0.03), 0.004 if g == "hide" else 0.008, st, tool_)
	if g != "hide": _rod(Vector3(-0.02, 0.10, 0.03), Vector3(-0.05, 0.24, 0.08), 0.016, v.slab("wood", Color(0.55, 0.34, 0.18), 3.0), tool_)


func _trace_round() -> void:
	tip = {"wood": "WP_SAW", "stone": "WP_CARVE"}.get(parts.g, "WP_SEW")
	for c in parts.get("cut", []): c.queue_free()
	parts.cut = []
	pts = []
	var c := Curve3D.new()
	var ln: Array = LINES[mini(v.at, LINES.size() - 1)]
	for i in ln.size():
		var a := Vector3(ln[maxi(i - 1, 0)][0], 0, ln[maxi(i - 1, 0)][1])
		var b := Vector3(ln[mini(i + 1, ln.size() - 1)][0], 0, ln[mini(i + 1, ln.size() - 1)][1])
		c.add_point(Vector3(ln[i][0], parts.y, ln[i][1]), -(b - a) * 0.17, (b - a) * 0.17)
	for i in 41: pts.append(c.sample_baked(c.get_baked_length() * i / 40.0))
	pts.reverse()   # 화면 왼쪽(+x)에서 시작
	parts.i = 0
	parts.off = 0.0
	parts.offn = 0
	_anim({"wood": "saw", "stone": "carve"}.get(parts.g, "sew"))


func _trace_step(d: float) -> void:
	var i: int = parts.i
	if step_ == 1:
		if t > 0.5: _done(parts.q)
		return
	var at := _at(parts.y)
	if v.auto: at = pts[mini(i + 1, 40)]
	if down or v.auto:
		var near := at.distance_to(pts[mini(i + 1, 40)])
		if near < 0.13:
			var lead := i
			for j in range(i + 1, mini(i + 5, 41)):   # 손가락이 간 만큼만 따라간다
				if at.distance_to(pts[j]) <= at.distance_to(pts[lead]) + 0.004: lead = j
			lead = mini(lead, i + (2 if not v.auto else 1))
			var e := INF
			for j in range(maxi(0, i - 2), mini(41, i + 6)): e = minf(e, at.distance_to(pts[j]))
			for j in range(i, lead):
				_groove(pts[j], pts[j + 1], j)
				parts.off += e
				parts.offn += 1
			if lead > i and lead % 3 == 0:
				Sfx.play("saw" if parts.g == "wood" else ("chop" if parts.g == "stone" else "wear"), -9.0, 0.9 + rng.randf() * 0.25)
				if parts.g != "hide": v._burst(pts[lead], 6, 0.5, Color(0.86, 0.70, 0.46, 0.7) if parts.g == "wood" else Color(0.9, 0.9, 0.88, 0.7), 0.012, 0.6, 3.0)
			i = lead
			parts.i = i
			val = i / 40.0
	parts.tool.position = parts.tool.position.lerp(pts[i] + Vector3(0, 0.012 * absf(sin(t * 16.0)) * (1.0 if down else 0.0), 0), 1.0 - exp(-20.0 * d))
	if i >= 40:
		step_ = 1
		var e: float = parts.off / maxf(1.0, parts.offn)
		parts.q = clampf(1.0 - (e - 0.022) / 0.06, 0.2, 1.0) * (1.0 if t < 9.0 else 0.75)
		if parts.q > 0.93: parts.q = 1.0
		t = 0.0
	elif t > 22.0: _done(val * 0.6)


func _groove(a: Vector3, b: Vector3, j: int) -> void:
	if parts.g == "hide" and j % 3 == 2: return   # 땀 사이
	parts.cut.append(_rod(a, b.lerp(a, 0.0), 0.0055 if parts.g != "hide" else 0.0048, parts.groove))


# ---------- 달이고 빚기: 금까지 붓고 고르게 젓는다 ----------
func _mix_set() -> void:
	_bench_cam(Vector3(-0.15, 1.95, -2.05), Vector3(0.0, 1.06, -0.52))
	var cu := _tex("copper", 3.0, 0.34, 0.75)
	cu.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pot := _turned([[0.0, 0.0], [0.0, 0.15], [0.03, 0.22], [0.10, 0.275], [0.20, 0.29], [0.27, 0.28], [0.275, 0.305], [0.285, 0.305], [0.285, 0.275], [0.20, 0.275], [0.10, 0.262], [0.035, 0.20]], cu, 40)
	pot.position = Vector3(0, TOP, -0.60)
	var c: Color = {"p_tea_cure": Color(0.32, 0.16, 0.07), "p_wine": Color(0.36, 0.05, 0.10), "p_vintage_wine": Color(0.36, 0.05, 0.10), "p_beer": Color(0.78, 0.50, 0.14), "p_aged_beer": Color(0.66, 0.38, 0.10), "p_olive": Color(0.74, 0.66, 0.16), "p_spice_blend": Color(0.70, 0.34, 0.08), "p_perfume": Color(0.80, 0.62, 0.36), "cheese": Color(0.96, 0.93, 0.82), "p_aged_cheese": Color(0.95, 0.86, 0.58), "p_sake": Color(0.93, 0.92, 0.84), "p_sugar_rum": Color(0.62, 0.34, 0.10), "p_ginseng_medicine": Color(0.64, 0.42, 0.18), "p_fertilizer": Color(0.36, 0.28, 0.18), "p_resin": Color(0.60, 0.38, 0.12)}.get(good, Color(0.66, 0.50, 0.28))
	parts.c = c
	parts.wet = _mat(c, 0.12)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.004
	disc.radial_segments = 40
	var l := MeshInstance3D.new()
	l.mesh = disc
	l.material_override = parts.wet
	node.add_child(l)
	parts.pool = l
	parts.level = 0.10
	parts.mark = _turned([[0.0, 0.281], [0.008, 0.281], [0.008, 0.270], [0.0, 0.270], [0.0, 0.281]], _mat(Color(1.0, 0.86, 0.40), 0.4), 40)
	parts.mark.position = Vector3(0, TOP + 0.2, -0.60)
	var jug := _turned([[0.0, 0.0], [0.0, 0.07], [0.05, 0.10], [0.12, 0.095], [0.18, 0.05], [0.22, 0.055], [0.23, 0.065]], v.slab("plaster", Color(0.66, 0.42, 0.28), 2.0), 24)
	parts.jug = jug
	parts.fall = _rod(Vector3.ZERO, Vector3(0, -1, 0), 0.011, parts.wet)
	parts.fall.visible = false
	var spoon := Node3D.new()
	node.add_child(spoon)
	_rod(Vector3(0, -0.05, 0), Vector3(-0.05, 0.42, 0.10), 0.012, v.slab("wood", Color(0.72, 0.52, 0.32), 3.0), spoon)
	parts.spoon = spoon
	for i in 5:
		var sw := _rod(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0.012), 0.004, _mat(c.lightened(0.35), 0.2))
		parts["s%d" % i] = sw


func _mix_round() -> void:
	step_ = v.at % 2   # 0 붓기 · 1 젓기
	tip = "WP_POUR" if step_ == 0 else "WP_STIR"
	parts.goal = 0.10 + 0.045 * (v.at / 2 + 1) + rng.randf_range(-0.008, 0.008)
	parts.turn = 0.0
	parts.fast = 0.0
	parts.last = null
	parts.wait = false
	parts.began = false
	_anim("idle" if step_ == 0 else "stir")


func _mix_press() -> void:
	parts.last = null
	if step_ == 0 and not parts.wait: parts.began = true


func _mix_release() -> void:
	if step_ != 0 or not parts.began or parts.wait: return
	if parts.goal - parts.level > 0.02 and not v.auto: return   # 아직 모자라면 더 부어도 된다
	_poured()


func _poured() -> void:
	parts.wait = true
	t = 0.0
	var e := absf(parts.level - parts.goal)
	parts.q = 1.0 if e < 0.006 else (0.7 if e < 0.014 else 0.35)


func _mix_step(d: float) -> void:
	var c0 := Vector3(0, TOP, -0.60)
	var pouring: bool = step_ == 0 and not parts.wait and (down and parts.began or v.auto)
	if step_ == 0:
		if pouring:
			parts.level += d * 0.030
			if v.auto and parts.level >= parts.goal or parts.level > parts.goal + 0.03: _poured()
		if parts.wait and t > 0.45: _done(parts.q)
	else:
		var a: float = parts.get("ang", 0.0)
		if v.auto or Input.is_action_pressed("ui_accept"): a += d * 6.0
		elif down:
			var p := _at(TOP + float(parts.level))
			a = atan2(p.z - c0.z, p.x)
		else: parts.last = null
		if parts.last != null:
			var da := absf(angle_difference(parts.last, a))
			var w := da / maxf(d, 0.001)
			parts.turn += minf(da, 0.6)
			parts.fast = lerpf(parts.fast, w, 1.0 - exp(-4.0 * d))
			parts["snd"] = float(parts.get("snd", 0.0)) - da
			if parts.snd < 0.0:
				parts.snd = PI * 1.2
				Sfx.play("stir", -4.0, rng.randf_range(0.9, 1.1))
			if w > 0.5:   # 고르게 저을수록 좋다: 너무 빠르면 넘친다
				q_sum += 1.0 if parts.fast > 2.0 and parts.fast < 10.0 else 0.35
				q_n += 1
				if parts.fast > 13.0 and rng.randf() < d * 6.0: v.splash(c0 + Vector3(0, 0.28, 0), parts.c)
		parts.last = a if down or v.auto or Input.is_action_pressed("ui_accept") else null
		parts.ang = a
		val = clampf(parts.turn / (TAU * 4.0), 0.0, 1.0)
		if parts.turn >= TAU * 4.0: _done(clampf(0.1 + q_sum / maxf(1.0, q_n), 0.0, 1.0))
	var lv: float = parts.level
	parts.pool.position = c0 + Vector3(0, lv, 0)
	var rr := lerpf(0.20, 0.272, clampf((lv - 0.03) / 0.08, 0.0, 1.0))
	parts.pool.scale = Vector3(rr, 1, rr)
	parts.mark.visible = step_ == 0
	parts.mark.position.y = TOP + parts.goal
	var jug: Node3D = parts.jug
	jug.visible = step_ == 0
	jug.position = Vector3(0.34, TOP + 0.42, -0.56)
	jug.rotation.z = lerpf(jug.rotation.z, 1.75 if pouring else 0.75, 1.0 - exp(-7.0 * d))
	parts.fall.visible = pouring and jug.rotation.z > 1.5
	parts.fall.position = Vector3(0.13, TOP + 0.375, -0.58)
	parts.fall.scale.y = 0.375 - lv
	var ag: float = parts.get("ang", 0.0)
	parts.spoon.visible = step_ == 1
	parts.spoon.position = c0 + Vector3(cos(ag) * 0.16, lv, sin(ag) * 0.16)
	for i in 5:   # 물결 다섯
		var sw: Node3D = parts["s%d" % i]
		var b := ag - 0.45 - i * 0.55
		sw.visible = step_ == 1 and parts.fast > 1.0
		sw.position = c0 + Vector3(cos(b) * (0.16 + 0.012 * i), lv + 0.003, sin(b) * (0.16 + 0.012 * i))
		sw.rotation.y = -b + PI * 0.5
		sw.scale = Vector3(1.0 - 0.14 * i, 1, 1)


# ---------- 화면 표시 ----------
func draw(hud: Control) -> void:
	var sm: bool = v.small
	var ink := Color(0.05, 0.03, 0.02, 0.6)
	var gold := Color(1.0, 0.82, 0.36)
	var w := 200.0 if sm else 320.0
	var bar := func(u: float, lo: float, hi: float, c: Color):   # 아래 가운데 게이지
		var p := Vector2((v.size.x - w) * 0.5, v.size.y - (52.0 if sm else 88.0))
		var h := 10.0 if sm else 15.0
		hud.draw_rect(Rect2(p - Vector2(3, 3), Vector2(w + 6, h + 6)), ink)
		if hi > lo: hud.draw_rect(Rect2(p + Vector2(w * lo, 0), Vector2(w * (hi - lo), h)), Color(0.45, 0.80, 0.36, 0.75))
		hud.draw_rect(Rect2(p + Vector2(0, h * 0.2), Vector2(w * clampf(u, 0, 1), h * 0.6)), c)
	match k:
		"fruit":
			if step_ == 0:
				bar.call(val, 0, 0, gold)
				_arrows(hud, _scr(parts.o + Vector3(0, 2.1, -0.8)), 64.0 if sm else 104.0)
		"loom":
			if step_ == 0 and not (down and parts.go):
				var s := _scr(parts.shuttle.position)
				hud.draw_arc(s, (24.0 if sm else 40.0) + 3.0 * sin(t * 5.0), 0, TAU, 40, Color(gold, 0.9), 3.0, true)
				var to := _scr(Vector3(-float(parts.side) * 0.5, TOP + 0.12, -0.56))
				_arrow(hud, s.lerp(to, 0.30), s.lerp(to, 0.42 + 0.04 * sin(t * 5.0)))
		"forge":
			if step_ == 0: bar.call(val / 1.08, 0.80 / 1.08, 0.99 / 1.08, Color(1.0, 0.45, 0.12))
			elif step_ == 1:
				bar.call(val, 0, 0, Color(1.0, 0.25 + 0.5 * val, 0.10))
				var s := _scr(Vector3(parts.x, parts.y + 0.05, -0.62))
				hud.draw_arc(s, (17.0 if sm else 28.0) + 2.0 * sin(t * 12.0), 0, TAU, 36, ink, 6.0, true)
				hud.draw_arc(s, (17.0 if sm else 28.0) + 2.0 * sin(t * 12.0), 0, TAU, 36, Color(1, 0.95, 0.8), 3.0, true)
		"shape":
			bar.call(val, 0.0, 0.0, gold if val < 0.9 else Color(0.5, 0.86, 0.42))
			if step_ == 0:
				for sx in [-1.0, 1.0]:
					var ln := PackedVector2Array()
					for i in RING: ln.append(_scr(Vector3(sx * parts.goal[i], TOP + 0.037 + 0.44 * i / (RING - 1.0), -0.62)))
					hud.draw_polyline(ln, ink, 6.0, true)
					hud.draw_polyline(ln, Color(1.0, 0.96, 0.82, 0.95), 2.5, true)
		"trace":
			if step_ == 0:
				for j in range(int(parts.i) + 1, 41):
					if j % 2: hud.draw_line(_scr(pts[j - 1]), _scr(pts[j]), Color(0.98, 0.93, 0.78) if parts.g == "hide" else Color(0.55, 0.10, 0.05), 3.0 if sm else 4.0, true)
				if not down:
					var s := _scr(pts[parts.i])
					hud.draw_arc(s, (20.0 if sm else 32.0) + 3.0 * sin(t * 5.0), 0, TAU, 40, Color(gold, 0.95), 3.5, true)
		"mix":
			if step_ == 1:
				bar.call(val, 0, 0, gold)
				if not down:
					var a := t * 3.0
					var ps := PackedVector2Array()
					for i in 16: ps.append(_scr(Vector3(cos(a + i * 0.12) * 0.17, TOP + float(parts.level), -0.60 + sin(a + i * 0.12) * 0.17)))
					hud.draw_polyline(ps, Color(gold, 0.9), 4.0, true)
					hud.draw_circle(ps[15], 6.0, gold)


func _arrow(hud: Control, a: Vector2, b: Vector2) -> void:
	var d := (b - a).normalized()
	var n := d.orthogonal()
	hud.draw_line(a, b, Color(1.0, 0.9, 0.6, 0.95), 4.0, true)
	hud.draw_colored_polygon(PackedVector2Array([b + d * 12.0, b + n * 8.0, b - n * 8.0]), Color(1.0, 0.9, 0.6, 0.95))


func _arrows(hud: Control, c: Vector2, r: float) -> void:
	var s := sin(t * 5.0) * 8.0
	_arrow(hud, c + Vector2(r * 0.4 + s, 0), c + Vector2(r + s, 0))
	_arrow(hud, c - Vector2(r * 0.4 - s, 0), c - Vector2(r - s, 0))
