extends Node3D
## 바다 전설의 몸. 긴 몸(바다뱀·이무기·용왕·리바이어던·마카라)과 촉수(크라켄)는 등뼈 점 24개를 매 순간 계산해 관을 휘고,
## 머리는 tools/seabeasts 가 옆모습 그림에서 만든 모형을 등뼈 맨 앞에 단다. 원점 = 물 위의 자리, 앞 = -z. 규칙·피해는 sea_battle_view 가 정한다.
const DIR := "res://assets/seabeasts/"
const Fx = preload("res://scripts/sea_fx.gd")
const N := 24
## 종: [갈래, 몸 굵기 m, 굵기 흐름(머리·앞·뒤·꼬리), 등지느러미, 지느러미 수, 목 높이 m, 혹 수, 혹 높이]
const LONG := {
	"sea_serpent": [2.2, Vector4(0.62, 0.95, 1.0, 0.04), 0.55, 46.0, 19.0, 3, 5.0],
	"imugi": [2.4, Vector4(0.62, 0.95, 1.0, 0.05), 0.0, 1.0, 20.0, 3, 4.8],
	"sea_dragon_king": [2.3, Vector4(0.60, 0.90, 1.0, 0.04), 0.60, 60.0, 22.0, 4, 6.0],
	"leviathan": [4.2, Vector4(0.80, 1.0, 1.0, 0.05), 0.42, 26.0, 18.0, 2, 6.4],
	"makara": [3.0, Vector4(0.78, 1.0, 0.9, 0.06), 0.50, 30.0, 16.0, 2, 4.8]}
var kind := ""
var view: Control
var length := 34.0
var beam := 9.0
var t := 0.0
var bodies: Array = []       # [재질, 등뼈 점, 씨앗]
var head: Node3D
var jaw: Node3D
var hit_t := -1.0            # 공격 진행 0→1
var hit_len := 1.0
var hit_at := Vector3.ZERO
var hit_stage := 1
var out_t := -1.0            # 떠나기
var beaten := false
var mats: Array = []
var man: Node3D
var drift: Array = []
var foams: Array = []
static var _info := {}
static var _mesh := {}


## 모습이 다 된 전설만 카드로 내보인다(긴 몸은 머리 모형이 있어야 한다)
static func ready_kind(k: String) -> bool:
	return ResourceLoader.exists(DIR + k + ".glb") if LONG.has(k) else (not k in ["siren", "sea_monk", "umibozu", "aspidochelone"] or ResourceLoader.exists(DIR + k + ".glb") or ResourceLoader.exists("res://assets/ogres/" + k + ".glb"))


static func info() -> Dictionary:
	if _info.is_empty(): _info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sea.json")) if FileAccess.file_exists(DIR + "sea.json") else {"-": {}}
	return _info


func build(k: String, v: Control) -> void:
	kind = k
	view = v
	if LONG.has(k): _long()
	else:
		match k:
			"kraken": _kraken()
			"charybdis": _whirl()
			"aspidochelone": _isle()
			_: _giant()
	tick(0.0, 0.0)


## 관 한 줄(촘촘한 등 쪽 각)
static func _tube(low: bool) -> ArrayMesh:
	if _mesh.has(low): return _mesh[low]
	var an: Array = [0.0, 0.10, 0.24, 0.55, 0.95, 1.4, 1.85, 2.3, 2.75, PI]
	var a2: Array = []
	for i in range(an.size() - 1, 0, -1): a2.append(-float(an[i]))
	a2.append_array(an)
	var nr := 90 if low else 150
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nr + 1:
		for a in a2:
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(float(i) / nr, a, 0))
	var w := a2.size()
	for i in nr:
		for j in w - 1:
			var p := i * w + j
			for x in [p, p + 1, p + w, p + 1, p + w + 1, p + w]: s.add_index(x)
	_mesh[low] = s.commit()
	return _mesh[low]


func _body(q: Dictionary, r: float, tp: Vector4, fin := 0.0, fn := 1.0, sucker := 0.0) -> Dictionary:
	var n := MeshInstance3D.new()
	n.mesh = _tube(view.main.quality == "low")
	n.custom_aabb = AABB(Vector3(-90, -30, -90), Vector3(180, 80, 180))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_body.gdshader")
	var tex: Texture2D = load(DIR + str(q.skin)) if q.has("skin") else load("res://assets/env/one_stone.webp")
	m.set_shader_parameter("skin", tex)
	if q.has("strip"): m.set_shader_parameter("strip", Vector4(q.strip[0], q.strip[1], q.strip[2], q.strip[3]))
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("taper", tp)
	m.set_shader_parameter("fin", fin)
	m.set_shader_parameter("fin_n", fn)
	m.set_shader_parameter("belly", sucker)
	m.set_shader_parameter("rep", float(q.get("rep", 9.0)))
	if not q.has("skin"): m.set_shader_parameter("tint", Color(0.80, 0.42, 0.34) if kind == "kraken" else Color(0.46, 0.56, 0.42))
	if q.has("tint"): m.set_shader_parameter("tint", Color(str(q.tint)))
	n.material_override = m
	add_child(n)
	mats.append(m)
	var pts := PackedVector3Array()
	pts.resize(N)
	var b := {"n": n, "m": m, "p": pts, "seed": bodies.size() * 1.7}
	bodies.append(b)
	return b


func _ringfoam(r: float) -> MeshInstance3D:   # 몸 둘레 거품 고리
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * 5.2
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/root_foam.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/env/foam.webp"))
	m.set_shader_parameter("r0", 0.36)
	m.set_shader_parameter("seed", foams.size() * 0.37)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	foams.append(n)
	return n

## 몸이 물 높이를 지나는 자리마다 고리를 옮긴다
func _ring_at(k: int, at: Vector3, on: bool) -> void:
	if k >= foams.size(): return
	foams[k].visible = on
	if not on: return
	var g := to_global(Vector3(at.x, 0, at.z))
	foams[k].global_position = Vector3(g.x, view._water(g) + 0.22, g.z)

static func _cross(p: PackedVector3Array, from: int) -> int:   # from 뒤로 물을 지나는 첫 점
	for i in range(maxi(1, from), p.size()):
		if (p[i - 1].y > 0.0) != (p[i].y > 0.0): return i
	return -1

func _part(file: String) -> Node3D:
	if not ResourceLoader.exists(DIR + file + ".glb"): return null
	var n: Node3D = (load(DIR + file + ".glb") as PackedScene).instantiate()
	add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var s := ShaderMaterial.new()
		var fin := str(m.name).begins_with("card")
		s.shader = load("res://shaders/sea_card.gdshader" if fin else "res://shaders/sea_head.gdshader")
		s.set_shader_parameter("skin", load(DIR + file + ("_card.png" if fin else "_skin.jpg")))
		s.set_shader_parameter("tint", Color(str(info().get(kind, {}).get("tint", "ffffff"))))
		if not str(m.name).begins_with("bits"): (m as MeshInstance3D).material_override = s
		else:
			s.shader = load("res://shaders/sea_bits.gdshader")
			(m as MeshInstance3D).material_override = s
		var hg: Array = info().get(file, {}).get("hinge", [0, 0, 0])
		s.set_shader_parameter("hinge", Vector3(hg[0], hg[1], hg[2]))
		if file == kind: jaws.append(s)
		mats.append(s)
	return n


# ---------- 긴 몸 ----------
func _long() -> void:
	var c: Array = LONG[kind]
	_body(info().get(kind, {}), c[0], c[1], c[2], c[3])
	for i in 7: _ringfoam(c[0] * 1.35)
	head = _part(kind)
	length = 40.0
	beam = 8.0 + c[0] * 2.0
	moves = load("res://scripts/sea_moves.gd").new()
	moves.b = self
	match kind:
		"sea_dragon_king": _legs()
		"imugi": _pearl()
		"sea_serpent": _brood()

func _long_tick(d: float) -> void:
	var b: Dictionary = bodies[0]
	var p: PackedVector3Array = b.p
	var mv = moves
	mv.t = t
	mv.h = hit_t if hit_t <= 2.0 else -1.0
	mv.S = to_local(view.main.ship.global_position) if view.main.get("ship") else Vector3(0, 0, -27)
	mv.S.y = 0.0
	if hit_t >= 0.0:
		mv.H = to_local(hit_at)
		mv.H.y = 0.0
	var want: PackedVector3Array = mv.pose()
	var ri := _rise()
	if not b.has("vis"):
		b["vis"] = []
		b.vis.resize(N)
	for i in N:
		var q := want[i] - Vector3(0, (1.0 - ri) * 26.0, 0)
		var g := to_global(q)   # 바다 기준으로 스며든다: 괴물이 자리를 옮겨도 몸이 한꺼번에 튀지 않는다
		if b.vis[i] == null: b.vis[i] = g
		b.vis[i] = (b.vis[i] as Vector3).lerp(g, 1.0 - exp(-d * float(mv.rate)) if d > 0.0 else 1.0)
		p[i] = to_local(b.vis[i])
	b.p = p
	b.m.set_shader_parameter("path", p)
	var sm: float = info().get(kind, {}).get("strip_m", 0.0)
	if sm > 0.0:
		var arc := PackedFloat32Array()
		var run := 0.0
		for i in N:
			if i > 0: run += p[i].distance_to(p[i - 1]) / sm
			arc.append(run)
		b.m.set_shader_parameter("arc", arc)
		b.m.set_shader_parameter("arc_on", 1.0)
	var from := 1
	for k in 7:
		var x := _cross(p, from)
		_ring_at(k, p[maxi(0, x)], x > 0)
		if x > 0 and k < 3: _foam(d / 3.0, [p[x]])
		from = x + 1 if x > 0 else N
	if head:
		var go := (p[0] - p[1]).normalized()
		var f := go.lerp((mv.look - p[0]).normalized(), mv.lw)
		if f.length() < 0.15 or absf(f.normalized().y) > 0.98: f = f + Vector3(0.05, 0, -0.3)
		head.position = p[0]
		head.basis = Basis.looking_at(f.normalized(), Vector3.UP)
		gape = lerpf(gape, mv.mouth, 1.0 - exp(-d * 14.0)) if d > 0.0 else mv.mouth
		for m in jaws: m.set_shader_parameter("open", gape)
	_extras(d, p)


# ---------- 괴물마다 딸린 것 ----------
var gape := 0.05
var legs: Array = []
var orb: Node3D
var pillar: MeshInstance3D
var brood: Array = []

func _legs() -> void:   # 용왕의 네 다리
	var tex: Texture2D = load(DIR + "sea_dragon_king_skin.jpg")
	for q in [[5, 1.0], [5, -1.0], [12, 1.0], [12, -1.0]]:
		var n: Node3D = (load(DIR + "dragon_leg.glb") as PackedScene).instantiate()
		add_child(n)
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = Color(0.72, 0.80, 0.80)
		m.vertex_color_use_as_albedo = true
		m.uv1_scale = Vector3(0.16, 0.10, 1)
		m.uv1_offset = Vector3(0.46, 0.44, 0)
		m.roughness = 0.42
		for x in n.find_children("*", "MeshInstance3D", true, false): (x as MeshInstance3D).material_override = m
		legs.append([n, q[0], q[1]])

func _pearl() -> void:   # 이무기가 노리는 여의주 + 회오리 물기둥
	orb = Node3D.new()
	add_child(orb)
	for q in [[0.95, Color(1.0, 0.93, 0.72), 1.0], [1.9, Color(1.0, 0.78, 0.36, 0.22), 0.0], [3.0, Color(0.55, 0.85, 1.0, 0.10), 0.0]]:
		var n := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = q[0]
		sm.height = q[0] * 2.0
		n.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = q[1]
		if q[2] < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.rim_enabled = true
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.86, 0.56)
	l.light_energy = 6.0
	l.omni_range = 34.0
	orb.add_child(l)
	pillar = _column(0.0)
	add_child(pillar)

## 회오리 물기둥(wall 0) · 해일 벽(wall 1)
func _column(wall: float) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 28
	var nv := 12
	for j in nv + 1:
		var v := float(j) / nv
		for i in nu + 1:
			var u := float(i) / nu
			var a := (u - 0.5) * (TAU if wall < 0.5 else 1.9)
			var r := (3.4 + 3.0 * pow(1.0 - v, 3.0) + 1.6 * v * v) if wall < 0.5 else 26.0 - 2.6 * v * v * v + 1.5 * (1.0 - v)
			var out := Vector3(sin(a), 0, cos(a))
			s.set_uv(Vector2(u, v))
			s.set_normal(out)
			s.add_vertex(out * r + Vector3(0, v * (17.0 if wall < 0.5 else 11.0) * (1.0 if wall < 0.5 else sin(u * PI) * 0.6 + 0.4) - 1.0, -26.0 * wall))
	for j in nv:
		for i in nu:
			var k := j * (nu + 1) + i
			for x in [k, k + 1, k + nu + 1, k + 1, k + nu + 2, k + nu + 1]: s.add_index(x)
	var n := MeshInstance3D.new()
	n.mesh = s.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/spout.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/env/foam.webp"))
	m.set_shader_parameter("wall", wall)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func spout_at(c: Vector3, k: float) -> void:
	if pillar == null: return
	pillar.position = pillar.position.lerp(Vector3(c.x, -0.5, c.z), 0.2)
	pillar.scale = Vector3(1, maxf(0.05, k * _rise()), 1)

func _brood() -> void:   # 바다뱀이 부르는 새끼들(부르기 전엔 물속)
	for i in 4:
		var b := _body(info().get(kind, {}), 0.62, Vector4(0.62, 0.95, 1.0, 0.04), 0.55, 30.0)
		bodies.erase(b)
		var hd := _part(kind)
		hd.scale = Vector3.ONE * 0.29
		brood.append({"b": b, "h": hd, "on": 0.0, "a": TAU * i / 4.0})

func _extras(d: float, p: PackedVector3Array) -> void:
	for q in legs:   # 다리는 몸을 따라가며 허공을 젓는다
		var i: int = q[1]
		var ax := (p[i - 1] - p[i + 1]).normalized()
		var x := Vector3.UP.cross(-ax)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		var up := (-ax).cross(x).normalized() * -1.0
		if up.y < 0.0: up = -up
		var sd: float = q[2]
		var bs := Basis(ax.cross(up).normalized(), up, -ax)
		var swing := sin(t * 2.1 + i + (0.0 if sd > 0.0 else 1.8)) * 0.42 - 0.35
		(q[0] as Node3D).transform = Transform3D(bs * Basis(Vector3(0, 0, 1), sd * 0.62) * Basis(Vector3(1, 0, 0), swing) * Basis.from_scale(Vector3(sd, 1, 1) * 1.15), p[i] + bs.x * sd * 1.3 - up * 0.7)
	if orb:
		var k: float = _Mv.w(hit_t, 0.0, 0.8, 1.1, 1.8) if hit_t >= 0.0 and hit_stage == 4 else 0.0
		orb.position = orb.position.lerp(p[0] + Vector3(sin(t * 0.9) * 1.2, 5.6 + sin(t * 1.3) * 0.5 + 3.0 * k, -2.0), 1.0 - exp(-d * 5.0) if d > 0.0 else 1.0)
		orb.scale = Vector3.ONE * (1.0 + 0.06 * sin(t * 5.0) + 1.5 * k) * maxf(0.01, _rise())
	for i in brood.size():
		var q: Dictionary = brood[i]
		q.on = move_toward(q.on, 1.0 if stage >= 2 and out_t < 0.0 else 0.0, d * 0.6)
		var S: Vector3 = moves.S
		var bite := _Mv.w(hit_t, 0.55, 0.95, 1.05, 1.6) if hit_t >= 0.0 and hit_stage in [1, 4] else 0.0
		var pts: PackedVector3Array = q.b.p
		for k in N:   # 돌고래 떼처럼 배 둘레를 넘나든다
			var s := t * 0.55 + float(q.a) - k * 0.030
			var y := sin(s * 5.0 + i) * 2.6 - 0.9 - 8.0 * (1.0 - float(q.on))
			var r := 13.5 + 1.5 * sin(s * 2.0 + i)
			pts[k] = S + Vector3(sin(s) * r, y, cos(s) * r) * Vector3(1.0 - 0.32 * bite, 1, 1.0 - 0.32 * bite) + Vector3(0, 2.2 * bite * (1.0 - k / float(N)), 0)
		q.b.p = pts
		q.b.m.set_shader_parameter("path", pts)
		q.b.n.visible = q.on > 0.01
		var hd: Node3D = q.h
		hd.visible = q.on > 0.01
		hd.position = pts[0]
		hd.basis = Basis.looking_at((pts[0] - pts[1]).normalized(), Vector3.UP) * Basis.from_scale(Vector3.ONE * 0.29)


# ---------- 공격 효과(자리는 제 좌표) ----------
const _Mv = preload("res://scripts/sea_moves.gd")
var stage := 1

func gush(at: Vector3, big: float) -> void:   # 몸이 물을 뚫는 큰 물기둥
	var g := to_global(at)
	view.fx.splash(g, big)
	view.fx.splash(g + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), big * 0.6)
	view.shake = maxf(view.shake, 0.5 * big)
	Sfx.play("splash", -2.0, 0.55)

func bolt(at: Vector3) -> void:   # 벼락: 갈라지는 두 줄기 + 바다를 물들이는 섬광
	var e := to_global(at)
	e.y = view._water(e)
	var im := ImmediateMesh.new()
	var cam: Camera3D = view.main.cam
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for br in 3:
		var a := e + Vector3(randf_range(-9, 9), 62.0, randf_range(-9, 9)) if br == 0 else e + Vector3(randf_range(-3, 3), 34.0 - br * 9.0, randf_range(-3, 3))
		var z := e if br == 0 else a + Vector3(randf_range(-14, 14), -16.0, randf_range(-10, 10))
		var last := a
		var n := 26 if br == 0 else 10
		for i in range(1, n + 1):
			var q := a.lerp(z, float(i) / n) + (Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * (1.7 if br == 0 else 1.2) if i < n else Vector3.ZERO)
			var sd := (q - last).cross(cam.global_position - q).normalized() * (0.26 if br == 0 else 0.11)
			for v in [last - sd, last + sd, q + sd, last - sd, q + sd, q - sd]: im.surface_add_vertex(v)
			last = q
	im.surface_end()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.80, 0.90, 1.0)
	_show(im, m, 0.34, true)
	view.fx.flash(e + Vector3(0, 12, 0), Color(0.72, 0.84, 1.0), 16.0, 120.0, 0.30)
	view.fx.splash(e, 1.2)
	Sfx.play("splash", 1.0, 0.4)

func ray(at: Vector3) -> void:   # 여의주에서 뻗는 빛줄기
	var a: Vector3 = orb.global_position if orb else to_global(Vector3(0, 22, 0))
	var e := to_global(at)
	e.y = view._water(e)
	var cam: Camera3D = view.main.cam
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in [[0.6, 2.6], [0.25, 1.1]]:
		var sd := (e - a).cross(cam.global_position - a).normalized()
		for v in [a - sd * k[0], a + sd * k[0], e + sd * k[1], a - sd * k[0], e + sd * k[1], e - sd * k[1]]: im.surface_add_vertex(v)
	im.surface_end()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.86, 0.50, 0.75)
	_show(im, m, 0.55, false)
	view.fx.flash(e + Vector3(0, 8, 0), Color(1.0, 0.85, 0.5), 18.0, 110.0, 0.5)
	view.fx.splash(e, 1.6)

func _show(mesh: Mesh, m: StandardMaterial3D, secs: float, flick: bool) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.fx.add_child(n)
	var c := m.albedo_color
	var tw := n.create_tween()
	if flick:
		tw.tween_property(m, "albedo_color", Color(c, 0.15), secs * 0.25)
		tw.tween_property(m, "albedo_color", c, 0.03)
	tw.tween_property(m, "albedo_color", Color(c, 0.0), secs * 0.7)
	tw.tween_callback(n.queue_free)

func wave(at: Vector3, secs: float) -> void:   # 해일: 괴물 쪽에서 일어나 배를 덮고 지나간다
	var n := _column(1.0)
	view.fx.add_child(n)
	var a := to_global(Vector3(at.x * 0.3, 0, -2.0))
	var e := to_global(at)
	var dir := e - a
	dir.y = 0.0
	n.position = Vector3(a.x, view.sea.sea_y if view.sea and view.sea.get("sea_y") != null else 0.0, a.z)
	n.rotation.y = atan2(dir.x, dir.z)
	n.scale = Vector3(0.7, 0.1, 0.8)
	var far := a + dir * 1.75
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "position", Vector3(far.x, n.position.y, far.z), secs * 2.4)
	tw.tween_property(n, "scale", Vector3(1.35, 1.25, 1.2), secs * 0.9).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(n, "scale", Vector3(1.6, 0.03, 1.2), secs * 1.1)
	tw.chain().tween_callback(n.queue_free)

func breath(at: Vector3) -> void:   # 용의 숨결: 입에서 뻗어 물 위에서 퍼지는 서린 불길
	var e := to_global(at)
	for i in 3:
		get_tree().create_timer(0.13 * i).timeout.connect(func():
			if head == null or not is_instance_valid(view.fx): return
			var o := head.to_global(Vector3(0, -0.4, -5.2))
			var dir := (e - o)
			var c: CPUParticles3D = view.fx._part(46, 0.75, dir.normalized(), 5.5, dir.length() / 0.62, dir.length() / 0.50, Vector3.ZERO, 1.6, 3.4, view.fx._mat(view.fx.soft(), true))
			c.scale_amount_curve = view.fx._grow(0.35, 2.4)
			c.color_ramp = view.fx.ramp([Color(0.85, 1.0, 1.0, 0.85), Color(0.25, 0.70, 1.0, 0.55), Color(0.05, 0.22, 0.60, 0.0)])
			view.fx._once(c, o, 0.55)
			view.fx.flash(o.lerp(e, 0.6), Color(0.35, 0.75, 1.0), 9.0, 60.0, 0.3))

func fountain(from: Vector3, at: Vector3) -> void:   # 코·등에서 뿜어 포물선으로 쏟아지는 물
	var e := to_global(at)
	for i in 4:
		get_tree().create_timer(0.10 * i).timeout.connect(func():
			if head == null or not is_instance_valid(view.fx): return
			var o := head.to_global(Vector3(0, 3.6, -6.6)) if from == Vector3.INF else to_global(from)
			var tm := 1.15
			var v := (e - o) / tm + Vector3(0, 0.5 * 20.0 * tm, 0)
			var c: CPUParticles3D = view.fx._part(38, tm, v.normalized(), 3.5, v.length() * 0.94, v.length() * 1.04, Vector3(0, -20.0, 0), 0.9, 2.2, view.fx._mat(view.fx.foam_tex()))
			c.scale_amount_curve = view.fx._grow(0.5, 1.8)
			c.color_ramp = view.fx.ramp([Color(1, 1, 1, 0.95), Color(0.88, 0.96, 1.0, 0.8), Color(0.85, 0.94, 0.98, 0.0)])
			view.fx._once(c, o, 0.4))


# ---------- 크라켄 ----------
func _kraken() -> void:
	var q: Dictionary = info().get("tentacle", {})
	for i in 8:
		_body(q, 1.6 if i < 6 else 1.3, Vector4(0.05, 0.22, 0.62, 1.55), 0.0, 1.0, 1.0)
		_ringfoam(2.6)
	_ringfoam(6.4)
	_kraken_head()
	length = 34.0
	beam = 20.0

## 머리통: 뒤로 기운 자루 같은 몸통 + 눈두덩 + 눈 아래로 좁아졌다 다리로 퍼지는 목
var eyes: Array = []
var face_yaw := 0.0
var glow: Array = []
var jaws: Array = []
var moves: RefCounted
## 원화로 만든 머리통(tools/seabeasts/kraken.py) + 움직이는 눈
func _kraken_art() -> void:
	var g: Node3D = (load(DIR + "kraken.glb") as PackedScene).instantiate()
	head.add_child(g)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/octo_skin.gdshader")
	m.set_shader_parameter("art_on", 1.0)
	m.set_shader_parameter("art", load(DIR + "kraken_skin.jpg"))
	for n in g.find_children("*", "MeshInstance3D", true, false): (n as MeshInstance3D).material_override = m
	mats.append(m)
	for q in info().kraken.eyes:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.3
		sm.height = 2.6
		sm.radial_segments = 64
		sm.rings = 40
		e.mesh = sm
		var em := ShaderMaterial.new()
		em.shader = load("res://shaders/octo_eye.gdshader")
		e.material_override = em
		var out := Vector3(q[3], q[4] * 0.3, q[5]).normalized()
		e.position = Vector3(q[0], q[1], q[2]) - out * 0.50
		e.set_meta("base", Basis.looking_at(out.lerp(Vector3(0, 0, -1), 0.45).normalized(), Vector3.UP))
		e.basis = e.get_meta("base")
		head.add_child(e)
		mats.append(em)
		eyes.append(e)

func _kraken_head() -> void:
	head = Node3D.new()
	add_child(head)
	if ResourceLoader.exists(DIR + "kraken.glb"):
		_kraken_art()
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [높이, 반폭, 앞뒤 반지름, 뒤로 밀림]
	var prof := [[-6.0, 12.5, 12.0, 0.0], [-2.6, 10.2, 9.8, 0.0], [-0.2, 7.2, 7.0, 0.1], [1.4, 5.4, 5.2, 0.3], [2.6, 4.7, 4.6, 0.5], [4.2, 5.2, 5.0, 0.9], [6.0, 6.1, 5.8, 1.8], [8.0, 6.7, 6.3, 3.0], [10.2, 6.5, 6.1, 4.5], [12.2, 5.5, 5.2, 6.0], [13.8, 3.9, 3.8, 7.3], [14.9, 2.0, 2.1, 8.3], [15.3, 0.05, 0.05, 8.7]]
	var fine: bool = view.main.quality != "low"
	var rows := 112 if fine else 64
	var cols := 120 if fine else 72
	for i in rows + 1:
		var x := float(i) / rows * (prof.size() - 1)
		var k := mini(int(x), prof.size() - 2)
		var f := x - k
		var q: Array = []
		for c in 4: q.append(cubic_interpolate(prof[k][c], prof[k + 1][c], prof[maxi(0, k - 1)][c], prof[mini(prof.size() - 1, k + 2)][c], f))
		for j in cols + 1:
			var a := TAU * j / cols
			var v := Vector3(sin(a) * maxf(0.05, q[1]), q[0], -cos(a) * maxf(0.05, q[2]) + q[3])
			var web := 0.0
			if q[0] < 1.6:   # 다리 사이 물갈퀴: 다리 쪽은 뻗고 사이는 움푹
				web = smoothstep(1.6, -2.0, q[0])
				var lobes := cos(8.0 * (a - PI / 8.0))
				v.x *= 1.0 + 0.16 * lobes * web
				v.z *= 1.0 + 0.16 * lobes * web
			var dark := 0.0
			for s in [-1.0, 1.0]:   # 눈두덩: 솟은 언덕, 눈 둘레 도톰한 고리와 겹주름, 화난 눈썹뼈
				var c := Vector3(4.55 * s, 4.55, -3.45)
				var o := Vector3(s * 0.75, 0.25, -0.66).normalized()
				var dv := v - c
				v += o * exp(-(v - Vector3(3.9 * s, 4.4, -2.7)).length_squared() / 6.0) * 1.7
				var rr := (dv - o * dv.dot(o)).length()
				if dv.dot(o) > -3.2:
					v += o * (0.55 * exp(-pow((rr - 1.75) / 0.34, 2.0)) + 0.30 * exp(-pow((rr - 2.75) / 0.36, 2.0)) + 0.16 * exp(-pow((rr - 3.6) / 0.34, 2.0)))
					dark = maxf(dark, exp(-pow(rr / 1.9, 4.0)))
				v += (o + Vector3(0, 0.7, 0)).normalized() * 0.95 * exp(-pow((dv.y - 1.75 - 0.25 * absf(dv.x)) / 0.55, 2.0)) * exp(-pow((dv.x + 0.5 * s) / 2.0, 2.0)) * (1.0 if cos(a) > -0.1 else 0.0)
			if cos(a) > 0.0:
				var mid := exp(-pow(sin(a) * 2.6, 2.0))
				v.z += 0.9 * mid * exp(-pow((q[0] - 3.4) / 1.8, 2.0))                                   # 두 눈 사이 골
				v.z += 0.22 * mid * exp(-pow((q[0] - 5.6) / 2.4, 2.0)) * sin(q[0] * 5.0)               # 미간 주름
			st.set_uv(Vector2(dark, web))
			st.set_smooth_group(0)
			st.add_vertex(v)
	for i in rows:
		for j in cols:
			var p0 := i * (cols + 1) + j
			for x in [p0, p0 + 1, p0 + cols + 1, p0 + 1, p0 + cols + 2, p0 + cols + 1]: st.add_index(x)
	st.generate_normals(true)
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/octo_skin.gdshader")
	n.material_override = m
	head.add_child(n)
	mats.append(m)
	for s in [-1.0, 1.0]:   # 물 뿜는 대롱
		var tube := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.62
		tm.bottom_radius = 1.25
		tm.height = 3.6
		tm.radial_segments = 22
		tm.rings = 8
		tm.cap_top = false
		tube.mesh = tm
		tube.material_override = m
		tube.position = Vector3(6.3 * s, 2.0, -0.6)
		tube.rotation = Vector3(-0.5, 0, -1.05 * s)
		head.add_child(tube)
	for s in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.5
		sm.height = 3.0
		sm.radial_segments = 72
		sm.rings = 48
		e.mesh = sm
		var em := ShaderMaterial.new()
		em.shader = load("res://shaders/octo_eye.gdshader")
		e.material_override = em
		e.position = Vector3(4.55 * s, 4.55, -3.45)
		e.set_meta("base", Basis.looking_at(Vector3(s * 0.72, 0.02, -0.70), Vector3.UP))
		e.basis = e.get_meta("base")
		head.add_child(e)
		mats.append(em)
		eyes.append(e)


## 촉수는 길이가 변하지 않는다: 뿌리에서 마디마다 방향을 조금씩 굽혀 나가고, 끝으로 갈수록 더 말린다.
## 굽힘이 뿌리에서 끝으로 물결처럼 옮겨 가서(늦게 따라오는 끝) 채찍처럼 보인다. 가닥마다 키·빠르기·하는 짓이 다르다.
func _kraken_tick(d: float) -> void:
	var up := _rise()
	if head:
		_ring_at(8, head.position, up > 0.5)
		var duck := 0.35 * smoothstep(0.0, 0.5, hit_t) * (1.0 - smoothstep(0.9, 1.6, hit_t)) if hit_t >= 0.0 else 0.0
		head.position = Vector3(sin(t * 0.33) * 1.2, -17.0 * (1.0 - up) - 0.2 + sin(t * 0.7) * 0.7 - duck * 4.0, 3.5)
		var see := 0.0
		var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
		if eye:   # 배를 노려보되 얼굴이 화면에도 보이게 카메라 쪽으로 절반쯤 돌린다
			var l := to_local(eye.global_position)
			see = clampf(wrapf(atan2(-l.x, -l.z), -PI, PI), -1.5, 1.5) * 0.62
		face_yaw = lerpf(face_yaw, see, 1.0 - exp(-d * 1.6)) if d > 0.0 else see
		head.rotation = Vector3(0.06 * sin(t * 0.5) - duck * 0.5, face_yaw + sin(t * 0.27) * 0.18, 0.05 * sin(t * 0.41 + 1.0))
		(mats[bodies.size()] as ShaderMaterial).set_shader_parameter("breath", 0.5 + 0.5 * sin(t * 1.15))
		var blink := maxf(0.0, 1.0 - absf(fposmod(t, 5.3) - 5.0) * 7.0)
		var look_at_ := to_local(view.main.ship.global_position) if view.main.get("ship") else Vector3(-20, 2, -30)
		for e in eyes:   # 눈은 늘 내 배를 쫓는다(돌아가는 한도 안에서)
			var b0: Basis = e.get_meta("base")
			var want: Vector3 = (head.basis.inverse() * (look_at_ - head.position - e.position)).normalized()
			var fw := -b0.z
			var ang := fw.angle_to(want)
			if ang > 0.01: want = fw.slerp(want, minf(1.0, 0.55 / ang))
			e.basis = Basis.looking_at(want, Vector3.UP)
			(e.material_override as ShaderMaterial).set_shader_parameter("lid", blink)
			(e.material_override as ShaderMaterial).set_shader_parameter("angry", clampf(0.35 + 0.22 * (float(view.stage_no) - 1.0 if view.get("stage_no") else 0.0) + (0.4 if hit_t >= 0.0 and hit_t < 1.0 else 0.0), 0.0, 1.0))
			(e.material_override as ShaderMaterial).set_shader_parameter("wide", clampf(hit_t * 2.0, 0.0, 1.0) * (1.0 - smoothstep(1.0, 1.8, hit_t)) if hit_t >= 0.0 else 0.0)
	var wet: Array = []
	var arms: Array = _arms() if hit_t >= 0.0 else []
	for j in bodies.size():
		var b: Dictionary = bodies[j]
		var p: PackedVector3Array = b.p
		var h1: float = fposmod(sin(j * 12.99) * 43758.5, 1.0)
		var h2: float = fposmod(sin(j * 78.23) * 12543.1, 1.0)
		var a := TAU * (j + 0.5) / bodies.size() + (h1 - 0.5) * 0.5
		var out := Vector3(sin(a), 0, -cos(a))
		var side := out.cross(Vector3.UP)
		var ln: float = lerpf(22.0, 38.0, h2)
		var sp := lerpf(0.55, 0.95, h1)
		var born := smoothstep(0.25 * j / 8.0 * 4.0, 0.25 * j / 8.0 * 4.0 + 1.6, t)   # 차례로 솟는다
		var rest: float = 0.5 + 0.5 * sin(t * 0.21 * sp + b.seed * 3.0)                      # 이따금 물속으로 낮아진다
		var amt: float = up * born * lerpf(0.62, 1.0, smoothstep(0.1, 0.5, rest))
		var root: Vector3 = out * lerpf(8.0, 11.0, h1) + Vector3(0, -4.0 - ln * 0.62 * (1.0 - amt), 0)
		var dir := (Vector3.UP * 1.0 + out * lerpf(-0.10, 0.34, h2) + side * (h1 - 0.5) * 0.7).normalized()
		var seg := ln / (N - 1)
		var idle: Array = [root]
		for i in range(1, N):
			var u := float(i) / (N - 1)
			var w: float = t * sp * 1.5 - u * 4.2 + b.seed
			var bend: float = (sin(w) * 0.120 + sin(w * 0.47 + 1.3) * 0.085) * (0.45 + 1.1 * u)
			var twist: float = (cos(w * 0.8) * 0.075 + sin(t * 0.3 * sp + b.seed * 2.0) * 0.05) * (0.2 + u)
			var curl: float = 0.030 * (1.0 - u) + 0.58 * pow(maxf(0.0, u - 0.46) / 0.54, 1.9) * (0.75 + 0.35 * sin(t * 0.5 * sp + b.seed))   # 끝이 도르르 말린다
			dir = dir.rotated(side, -(bend + curl)).rotated(out, twist).normalized()
			idle.append(idle[i - 1] + dir * seg)
		if j in arms:   # 뒤로 젖혔다가(0~0.6) 내리찍고(0.6~1) 물 위를 끌며 돌아온다(1~2)
			var goal: Vector3 = to_local(hit_at) + Vector3(sin(j * 2.1), 0, cos(j * 2.1)) * 2.5
			var to := Vector3(goal.x - root.x, 0, goal.z - root.z)
			var tl := to.length()
			to = to.normalized()
			var reel := smoothstep(0.0, 0.55, hit_t) * (1.0 - smoothstep(0.55, 0.80, hit_t))
			var slam := smoothstep(0.58, 0.98, hit_t)
			var back := smoothstep(1.15, 2.0, hit_t)
			var long_ := maxf(ln, tl * 1.22)
			for i in N:
				var u := float(i) / (N - 1)
				var raise := root + Vector3.UP * long_ * 0.80 * u - to * long_ * 0.30 * u * u + Vector3.UP * 0.0
				var late := clampf(slam * 1.35 - u * 0.35, 0.0, 1.0)            # 뿌리가 먼저, 끝이 늦게 떨어진다
				late = late * late * (3.0 - 2.0 * late)
				var lay: Vector3 = root.lerp(goal, u) + Vector3(0, 8.5 * sin(minf(u * 1.25, 1.0) * PI) * (1.0 - 0.45 * late) + 0.5, 0)
				lay.y = maxf(lay.y, 0.35 if u > 0.75 else lay.y)
				var q1: Vector3 = (idle[i] as Vector3).lerp(raise, clampf(maxf(reel, slam * (1.0 - back) * (1.0 - late)), 0.0, 1.0))
				q1 = q1.lerp(lay, late * (1.0 - back))
				idle[i] = q1
		if not b.has("vis"): b["vis"] = idle.duplicate()
		for i in N:   # 살이 무거워 조금 늦게 따라온다. 끝일수록 더 늦다
			var u := float(i) / (N - 1)
			var k := 1.0 - exp(-d * lerpf(26.0, 9.0, u) * (1.8 if j in arms else 1.0)) if d > 0.0 else 1.0
			b.vis[i] = (b.vis[i] as Vector3).lerp(idle[i], k)
		for i in N: p[N - 1 - i] = b.vis[i]
		b.p = p
		b.m.set_shader_parameter("path", p)
		var c0 := _cross(p, N / 2)
		_ring_at(j, p[maxi(0, c0)], c0 > 0)
		wet.append(Vector3(root.x, 0, root.z))
	_foam(d, wet)

func _arms() -> Array:   # 1단계 한 가닥, 2단계 둘, 3·4단계 넷
	var near := 0
	var best := 1e9
	var g := to_local(hit_at)
	for j in 8:
		var a := TAU * (j + 0.5) / 8.0
		var v := (Vector3(sin(a), 0, -cos(a)) * 8.0).distance_to(g)
		if v < best:
			best = v
			near = j
	return [[near], [near, (near + 1) % 8], [near, (near + 1) % 8, (near + 7) % 8], [near, (near + 1) % 8, (near + 7) % 8, (near + 2) % 8]][clampi(hit_stage - 1, 0, 3)]


# ---------- 소용돌이 ----------
func _whirl() -> void:   # 물 자체가 파인다(ocean.gdshader whirl). 가장자리에 부서진 바위와 난파선 널
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var K = load("res://scripts/port_folk.gd")
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var n := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = rng.randf_range(1.8, 4.2)
		m.height = m.radius * rng.randf_range(2.2, 4.4)
		m.radial_segments = 7
		m.rings = 4
		n.mesh = m
		var s := StandardMaterial3D.new()
		s.albedo_texture = load("res://assets/env/one_stone.webp")
		s.normal_enabled = true
		s.normal_texture = load("res://assets/env/one_stone_n.webp")
		s.albedo_color = Color(0.34, 0.35, 0.36)
		s.uv1_triplanar = true
		s.uv1_scale = Vector3.ONE * 0.22
		s.roughness = 0.45
		n.material_override = s
		n.position = Vector3(cos(a) * 25.0, -0.6, sin(a) * 25.0)
		n.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		add_child(n)
	for i in 8:
		var n := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.14, rng.randf_range(2.5, 6.0))
		n.mesh = bm
		n.material_override = K.wood()
		add_child(n)
		drift.append([n, rng.randf() * TAU, rng.randf_range(7.0, 20.0)])
	length = 40.0
	beam = 34.0


# ---------- 섬 고래 ----------
func _isle() -> void:
	head = _part(kind)
	length = 46.0
	beam = 18.0


# ---------- 사람 모습의 거인(우미보즈·바다 수도사·세이렌) ----------
func _giant() -> void:
	var Og = load("res://scripts/ogre.gd")
	if Og.has_kind(kind):
		man = Og.new()
		add_child(man)
		man.build({"kind": kind, "arms": "staff" if kind == "sea_monk" else ""})
		var h: float = Og.info(kind).height
		man.scale = Vector3.ONE * ({"siren": 9.0, "sea_monk": 17.0}.get(kind, 17.0) / h)
		man.rotation.y = PI
	else:
		head = _part(kind)
		for q in info().get(kind, {}).get("eyes", []):   # 어둠 속에 빛나는 눈
			var e := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.62
			sm.height = 0.86
			e.mesh = sm
			var em := StandardMaterial3D.new()
			em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			em.albedo_color = Color(0.93, 0.95, 0.88)
			e.material_override = em
			e.position = Vector3(q[0], q[1], q[2])
			head.add_child(e)
			glow.append(e)
	length = 22.0
	beam = 13.0


# ---------- 공통 ----------
func _rise() -> float:   # 처음에 솟아오르고, 떠날 때 가라앉는다
	var a := smoothstep(0.0, 2.2, t)
	if view.gone_t > 0.0: a *= 0.15
	if out_t >= 0.0: a *= 1.0 - smoothstep(0.5, 3.6, out_t)
	return a

func strike(ph: int, at: Vector3, secs: float, _r: float) -> void:
	hit_t = 0.0
	hit_len = secs
	hit_at = at
	hit_stage = ph
	stage = maxi(stage, ph)
	if moves: moves.begin(ph)
	if man: man.play("staff_1" if false else "taunt", 0.2)

func rage(_ph: int) -> void:
	stage = maxi(stage, _ph)
	for m in mats:
		if m is ShaderMaterial: m.set_shader_parameter("aura", Color(0.9, 0.25, 0.10) * (0.10 if kind == "kraken" else 0.4))
	get_tree().create_timer(1.6).timeout.connect(func():
		for m in mats:
			if m is ShaderMaterial: m.set_shader_parameter("aura", Color.BLACK))

func _exit_tree() -> void:
	if kind == "charybdis" and view and view.main and view.main.get("ocean_mat"): view.main.ocean_mat.set_shader_parameter("whirl", Vector4.ZERO)

func leave(lost: bool) -> void:
	out_t = 0.0
	beaten = lost

var _sp := 0.0
func _foam(d: float, at: Array) -> void:   # 몸이 물을 뚫는 자리의 물보라
	_sp -= d
	if _sp > 0.0 or view.fx == null: return
	_sp = 0.32 if view.main.quality != "low" else 0.6
	var p: Vector3 = to_global(at[randi() % at.size()])
	p.y = view._water(p)
	view.fx.splash(p, randf_range(0.35, 0.7))

func tick(d: float, _v: float) -> void:
	t += d
	if hit_t >= 0.0:
		hit_t += d / maxf(0.05, hit_len)
		if hit_t > 2.0: hit_t = -1.0
	if out_t >= 0.0: out_t += d
	var sea: float = view._water(global_position) if view.sea else 0.0
	position.y = sea
	for m in mats:
		if m is ShaderMaterial: m.set_shader_parameter("sea_y", sea)
	if LONG.has(kind): _long_tick(d)
	elif kind == "kraken": _kraken_tick(d)
	elif kind == "charybdis":
		var pw := _rise() * (1.0 + 0.3 * sin(clampf(hit_t, 0.0, 1.0) * PI))
		if view.main.get("ocean_mat"): view.main.ocean_mat.set_shader_parameter("whirl", Vector4(global_position.x, global_position.z, 30.0, pw))
		position.y = 0.0
		for q in drift:
			q[1] += d * 14.0 / q[2]
			var r: float = 1.0 - q[2] / 30.0
			q[0].position = Vector3(cos(q[1]) * q[2], sea + pw * (0.9 * smoothstep(1.0, 0.82, 1.0 - r) - 10.0 * r * r) + 0.2, sin(q[1]) * q[2])
			q[0].rotation = Vector3(0.2, -q[1], 0.15)
	elif man:
		man.position.y = -7.5 - 14.0 * (1.0 - _rise()) + sin(t * 0.7) * 0.4 + (4.5 if kind == "siren" else 0.0)
	elif head:
		head.position.y = -10.0 * (1.0 - _rise()) + sin(t * 0.5) * 0.35
		head.rotation.z = sin(t * 0.4) * 0.03
		var hit := smoothstep(0.55, 1.0, hit_t) * (1.0 - smoothstep(1.05, 1.8, hit_t)) if hit_t >= 0.0 else 0.0
		if kind == "aspidochelone":   # 섬인 줄 알았던 고래: 옆으로 떠 있다가 몸을 솟구쳤다 내리친다
			head.rotation.y = -1.05 + 0.06 * sin(t * 0.17)
			head.position.y = -13.0 * (1.0 - _rise()) + 0.8 + sin(t * 0.45) * 0.5 + 2.6 * hit
			head.rotation.x = 0.16 * hit
		else:   # 우미보즈: 말없이 솟아 내려다본다
			head.rotation.x = -0.34 * hit + 0.02 * sin(t * 0.6)
			head.position.y = -21.0 * (1.0 - _rise()) - 1.0 + sin(t * 0.5) * 0.35
			var shut := 1.0 - 0.94 * smoothstep(0.93, 1.0, sin(t * 0.9))
			for e in glow: (e as Node3D).scale = Vector3(1.0, shut, 1.0) * (1.0 + 0.5 * hit)
	if d > 0.0 and not LONG.has(kind) and kind != "kraken": _foam(d, [Vector3(beam * 0.4, 0, 0), Vector3(-beam * 0.4, 0, 2), Vector3(0, 0, beam * 0.4)])
