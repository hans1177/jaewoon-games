extends MeshInstance3D
## 던지는 그물: 점과 줄로 된 천. 가장자리에 납추가 달려 원심력으로 펼쳐지고, 공중에선 가운데가 부풀고, 물에선 천천히 가라앉고, 당기면 졸라매져 자루가 된다.

const RINGS := 7
const SPOKES := 22
var pos: PackedVector3Array
var old: PackedVector3Array
var im := ImmediateMesh.new()
var target := Vector3.ZERO        # 떨어질 곳
var from := Vector3.ZERO
var hand := Vector3.ZERO          # 밧줄 끝(배)
var t := 0.0
var phase := "idle"               # idle · fly · sink · haul
var pull := 0.0                   # 0~1 졸라매고 끌려온 정도
var radius := 5.0
var water: Callable               # (x,z) → 물 높이
var rope_pts := 10


func _init() -> void:
	mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0


func throw(a: Vector3, b: Vector3) -> void:
	from = a
	target = b
	hand = a
	t = 0.0
	pull = 0.0
	phase = "fly"
	pos = PackedVector3Array()
	for r in RINGS + 1:
		for s in SPOKES:
			var an := TAU * s / SPOKES
			pos.append(a + Vector3(cos(an), 0, sin(an)) * 0.12 * r)
	old = pos.duplicate()
	visible = true


func center() -> Vector3:
	var c := Vector3.ZERO
	for s in SPOKES:
		c += pos[s]
	return c / SPOKES


func _process(d: float) -> void:
	if phase == "idle":
		return
	d = minf(d, 0.04)
	t += d
	var g := Vector3(0, -7.0, 0)
	var u := clampf(t / 0.9, 0.0, 1.0)
	for i in pos.size():
		var r := i / SPOKES
		var s := i % SPOKES
		var p := pos[i]
		var v := (p - old[i])
		old[i] = p
		if phase == "fly":   # 가운데는 포물선, 가장자리는 돌며 벌어짐(추가 앞서고 가운데가 뒤로 부푼다)
			var c := from.lerp(target, u) + Vector3(0, sin(u * PI) * 5.5, 0)
			var an := TAU * s / SPOKES + t * 5.0 * (1.0 - u * 0.6)
			var open_ := radius * smoothstep(0.05, 0.85, u) * r / RINGS
			var want := c + Vector3(cos(an), 0, sin(an)) * open_ + Vector3(0, (0.9 - 1.5 * r / RINGS) * (1.0 - absf(u - 0.5)) + sin(an * 3.0 + t * 9.0) * 0.16, 0)
			pos[i] = p.lerp(want, clampf(d * 16.0, 0.0, 1.0))
			continue
		var w: float = water.call(p.x, p.z)
		if p.y < w:
			v *= 0.80
			p += v + g * d * d * (0.55 if r == RINGS else 0.10)
		else:
			p += v * 0.97 + g * d * d * (1.4 if r == RINGS else 1.0)
		if phase == "haul":
			var goal := target.lerp(hand, pull) + Vector3(0, lerpf(-0.6, 1.2, pull), 0)
			var tight := lerpf(1.0, 0.24, clampf(pull * 2.4 + 0.2, 0.0, 1.0))
			var an2 := TAU * s / SPOKES
			var k := float(r) / RINGS
			var bag := Vector3(cos(an2), 0, sin(an2)) * sin(k * PI * 0.92) * radius * tight * 0.62 + Vector3(0, -k * 0.4 - (1.0 - absf(k * 2.0 - 1.0)) * 1.4 * (1.0 - tight), 0)
			if r == RINGS:
				bag = Vector3(cos(an2), 0, sin(an2)) * radius * tight * 0.35 + Vector3(0, 0.5, 0)
			p = p.lerp(goal + bag, clampf(d * 3.2, 0.0, 1.0))
		pos[i] = p
	if phase != "fly":
		var rest := radius / RINGS * (1.0 if phase == "sink" else 0.8)
		for it in 2:
			for i in pos.size():
				if i + SPOKES < pos.size():
					_tie(i, i + SPOKES, rest)
	elif u >= 1.0:
		phase = "sink"
	_draw_net()


func _tie(a: int, b: int, rest: float) -> void:
	var e := pos[b] - pos[a]
	var l := e.length()
	if l > rest:
		e *= (l - rest) / l * 0.5
		pos[a] += e
		pos[b] -= e


func _draw_net() -> void:
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var dry := Color(0.80, 0.70, 0.50)
	var wet := Color(0.36, 0.38, 0.32)
	for r in RINGS + 1:
		for s in SPOKES:
			var i := r * SPOKES + s
			var j := r * SPOKES + (s + 1) % SPOKES
			var c := wet if phase != "fly" else dry
			if r == RINGS: c = Color(0.22, 0.22, 0.24)
			im.surface_set_color(c)
			if r > 0:
				im.surface_add_vertex(pos[i])
				im.surface_add_vertex(pos[j])
			if r < RINGS:   # 마름모 그물코: 바로 아래와 비스듬한 아래
				im.surface_add_vertex(pos[i])
				im.surface_add_vertex(pos[i + SPOKES])
				im.surface_add_vertex(pos[i])
				im.surface_add_vertex(pos[(r + 1) * SPOKES + (s + 1) % SPOKES])
	# 손줄: 늘어지다가 당기면 팽팽
	var a := hand
	var b := center()
	var sag := lerpf(3.0, 0.3, pull) * (0.4 if phase == "fly" else 1.0)
	im.surface_set_color(Color(0.72, 0.60, 0.40))
	for k in rope_pts:
		for q in [k, k + 1]:
			var x: float = float(q) / rope_pts
			im.surface_add_vertex(a.lerp(b, x) - Vector3(0, sin(x * PI) * sag, 0))
	im.surface_end()
