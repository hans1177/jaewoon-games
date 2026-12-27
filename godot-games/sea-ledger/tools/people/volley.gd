extends SceneTree
## 움직임 엔진 시험 1: 배구 한 랠리(서브 → 받기 → 올리기 → 때리기 → 막기 …). 게임에는 들어가지 않는다.
## godot --path . --write-movie out.avi --fixed-fps 30 -s tools/people/volley.gd -- [cam=wide|spike|side] [secs]
const Core = preload("res://scripts/motion_core.gd")
const NET := 2.30
const R := 0.105
var H: GDScript
var P: Array = []           # {m, c(core), side(-1|1), home, busy_until}
var ball: MeshInstance3D
var hits: Array = []        # [시각, 자리, 누가, 무엇]
var cam: Camera3D
var T := 0.0
var mode := "wide"
var secs := 22.0
var rng := RandomNumberGenerator.new()
var fired := 0
var spin := Vector3.ZERO
var dust: Array = []
var focus := Vector3(0, 1.4, 0)

func _init() -> void: run.call_deferred()

func run() -> void:
	await process_frame
	H = load("res://scripts/human.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cam="): mode = a.trim_prefix("cam=")
		elif a.is_valid_float(): secs = float(a)
	rng.seed = 11
	_world()
	var looks := [["portugal", "m"], ["venice", "f"], ["swahili", "m"], ["korea", "m"], ["japan", "f"], ["denmark", "m"]]
	for i in 6:
		var l: Dictionary = H.DEFAULT.duplicate(true)
		l.sex = looks[i][1]
		l = H.nation_look(looks[i][0], l)
		l.arms = ""
		l.hat = ""
		l.outfit = "pirate"
		l.shoes = "bare"
		l.acc = []
		var tc := Color(0.62, 0.10, 0.07) if i < 3 else Color(0.05, 0.16, 0.42)
		l.dye = {"pirate_shirt": tc, "sash": Color(0.75, 0.68, 0.52), "hose": Color(0.13, 0.11, 0.10)}
		var m: Node3D = H.new()
		root.add_child(m)
		m.build(l)
		var side := -1 if i < 3 else 1
		var home: Vector3 = [Vector3(-1.6, 0, 5.2), Vector3(1.5, 0, 1.5), Vector3(-1.7, 0, 2.9)][i % 3]
		home.z *= -side * -1.0
		home = Vector3(home.x * -side, 0, side * absf(home.z))
		m.position = home
		m.rotation.y = PI if side > 0 else 0.0
		var c = Core.new(m)
		m.body = c
		c.weigh([[0.01, 0.0]])
		P.append({"m": m, "c": c, "side": side, "home": home, "free": 0.0, "face": m.rotation.y})
	for p in P: _home(p, 0.5)
	_plan()
	set_auto_accept_quit(true)
	process_frame.connect(_tick)

func _world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_clouds.gdshader")
	sm.set_shader_parameter("fair", load("res://assets/env/sky_sunny.webp"))
	sm.set_shader_parameter("rain", load("res://assets/env/sky_rain.webp"))
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-42, -52, 0)
	s.light_color = Color(1.0, 0.93, 0.80)
	s.light_energy = 1.0
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 26.0
	root.add_child(s)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var fm := ShaderMaterial.new()
	fm.shader = Shader.new()
	fm.shader.code = "shader_type spatial; float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5);} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} varying vec3 w; void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;} void fragment(){ vec2 p=w.xz; float k=n(p*0.7)*0.4+n(p*4.0)*0.3+n(p*22.0)*0.3; vec3 c=mix(vec3(0.34,0.25,0.15),vec3(0.52,0.41,0.27),k); vec2 a=abs(p); float ln=step(abs(a.x-3.6),0.03)*step(a.y,7.2)+step(abs(a.y-7.2),0.03)*step(a.x,3.6); c=mix(c,vec3(0.10,0.16,0.34),clamp(ln,0.0,1.0)*0.85); ALBEDO=c; ROUGHNESS=0.95; NORMAL_MAP=vec3(0.5+(n(p*13.0)-n(p*13.0+0.3))*0.35,0.5+(n(p*13.0)-n(p*13.0+vec2(0.0,0.4)))*0.35,1.0);} "
	fl.material_override = fm
	root.add_child(fl)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.30, 0.19, 0.11)
	for x in [-4.1, 4.1]:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.065
		cm.height = 2.5
		c.mesh = cm
		c.material_override = wood
		c.position = Vector3(x, 1.25, 0)
		root.add_child(c)
	var net := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(8.2, 0.95)
	net.mesh = q
	var nm := ShaderMaterial.new()
	nm.shader = Shader.new()
	nm.shader.code = "shader_type spatial; render_mode cull_disabled; void fragment(){ vec2 p=UV*vec2(82.0,9.5); vec2 f=abs(fract(p)-0.5); float a=step(0.44,max(f.x,f.y)); float t=step(UV.y,0.07)+step(0.95,UV.y); ALBEDO=mix(vec3(0.16,0.13,0.10),vec3(0.86,0.82,0.72),clamp(t,0.0,1.0)); ALPHA=clamp(a*0.8+t,0.0,1.0); }"
	net.material_override = nm
	net.position = Vector3(0, NET - 0.475, 0)
	root.add_child(net)
	ball = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = R
	bs.height = R * 2.0
	ball.mesh = bs
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = "shader_type spatial; varying vec3 o; void vertex(){o=normalize(VERTEX);} void fragment(){ vec3 a=abs(o); float m=max(a.x,max(a.y,a.z)); vec2 q=a.x==m?o.yz/a.x:(a.y==m?o.zx/a.y:o.xy/a.z); float s=abs(fract((q.x+1.0)*1.5)-0.5); float e=min(0.5-s,(1.0-max(abs(q.x),abs(q.y)))); vec3 c=a.x==m?vec3(0.92,0.88,0.76):(a.y==m?vec3(0.86,0.60,0.16):vec3(0.92,0.88,0.76)); ALBEDO=c*mix(0.45,1.0,smoothstep(0.02,0.07,e)); ROUGHNESS=0.55; }"
	ball.material_override = bm
	root.add_child(ball)
	cam = Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.current = true

# ---------- 랠리 짜기: 언제·어디서·누가 ----------
func _plan() -> void:
	var t := 1.5
	var from := 5
	hits.append([t, Vector3(1.5, 2.45, 6.9), 3, "serve"])
	var side := -1
	for r in 2:
		t += 1.15
		var a := 0 if side < 0 else 3
		var dig := Vector3(rng.randf_range(-1.4, 1.4), 0.74, side * rng.randf_range(4.2, 5.4))
		hits.append([t, dig, a, "dig"])
		t += 1.10
		var st := Vector3(rng.randf_range(0.0, 0.9) * -side, 2.02, side * 1.55)
		hits.append([t, st, a + 1, "set"])
		t += 1.12
		var sp := Vector3(rng.randf_range(1.0, 1.7) * side, 2.78, side * 0.72)
		hits.append([t, sp, a + 2, "spike"])
		side = -side
		t -= 0.45
	hits.append([hits[-1][0] + 0.55, Vector3(1.6 * -side, R, side * 5.6), -1, "floor"])
	for h in hits: _brief(h)
	# 상대 막는 이: 때리는 순간에 함께 뛴다
	for i in hits.size():
		if hits[i][3] == "spike" and hits[i][0] - 1.0 > 0: _block(i)

func _yaw(d: Vector3) -> float: return atan2(d.x, d.z)

var cues: Array = []        # [시각, 할 일]
func _at(t: float, f: Callable) -> void: cues.append([t, f])

func _brief(h: Array) -> void:
	var t: float = h[0]
	var b: Vector3 = h[1]
	if h[2] < 0: return
	var p: Dictionary = P[h[2]]
	var c = p.c
	var s: float = p.side
	match str(h[3]):
		"serve":   # 띄워서 머리 위로 넘긴다
			var f := _yaw(Vector3(-0.3, 0, -s))
			var B := Basis(Vector3.UP, f)
			var spot := b - B * Vector3(-0.20, 0, 0.42)
			_at(t - 1.45, func():
				c.go(spot - B * Vector3(0, 0, 0.35), t - 0.75, f)
				c.weigh([[t - 1.2, 1.0, 0.5], [t + 0.7, 1.0], [t + 1.3, 0.0]])
				c.arms([[t - 1.0, Vector3(0.12, 1.02, 0.42)], [t - 0.72, Vector3(0.10, 1.72, 0.46)], [t - 0.30, Vector3(0.22, 1.86, 0.40)], [t, Vector3(0.24, 1.15, 0.20)], [t + 0.35, Vector3(0.28, 0.95, 0.10)]],
					[[t - 1.0, Vector3(-0.14, 1.00, 0.40)], [t - 0.72, Vector3(-0.34, 1.25, -0.10)], [t - 0.28, Vector3(-0.42, 1.68, -0.24)], [t - 0.12, Vector3(-0.34, 1.70, -0.20)], [t, Vector3(-0.20, 2.30, 0.40)], [t + 0.16, Vector3(-0.06, 1.55, 0.62)], [t + 0.42, Vector3(0.05, 0.95, 0.34)]])
				c.twist.to(c.clock, [[t - 0.30, Vector3(-0.30, -0.55, -0.10)], [t, Vector3(0.10, 0.25, 0.12)], [t + 0.25, Vector3(0.42, 0.40, 0.05)], [t + 0.8, Vector3.ZERO]])
				c.fing.r.to(c.clock, [[t - 0.3, Vector3(0.1, 0.8, -0.6)], [t, Vector3(0, 0.85, 0.5)], [t + 0.3, Vector3(0.2, -0.7, 0.6)]])
				c.palm.r.to(c.clock, [[t - 0.3, Vector3(0, 0.5, 0.8)], [t, Vector3(0, -0.45, 0.9)], [t + 0.3, Vector3(0.1, -0.7, -0.6)]])
				c.palm.l.to(c.clock, [[t - 1.0, Vector3(0, 1, 0.1)], [t - 0.6, Vector3(0, 1, 0.1)], [t, Vector3(0, 0, -1)]])
				c.hip.to(c.clock, [[t - 0.75, Vector3(0, -0.14, -0.05)], [t, Vector3(0, 0.02, 0.05)], [t + 0.5, Vector3(0, -0.06, 0)], [t + 1.0, Vector3.ZERO]]))
			_at(t - 0.75, func(): c.go(spot, t - 0.05))
			_at(t + 0.5, func(): _home(p, t + 2.0))
		"dig":   # 낮게 들어가 두 팔을 판처럼 모아 다리로 밀어 올린다
			var i := hits.find(h)
			var src: Vector3 = hits[i - 1][1]
			var f := _yaw((src - b) * Vector3(1, 0, 1))
			var B := Basis(Vector3.UP, f)
			var spot := b - B * Vector3(0, 0, 0.56)
			spot.y = 0
			_at(hits[i - 1][0] + 0.10, func():
				c.go(spot, t - 0.16, f)
				c.stance = 0.27
				c.weigh([[t - 0.45, 1.0], [t + 0.35, 1.0], [t + 0.8, 0.0]])
				c.arms([[t - 0.50, Vector3(0.26, 0.86, 0.46)], [t - 0.20, Vector3(0.035, 0.60, 0.66)], [t, Vector3(0.03, 0.60, 0.74)], [t + 0.22, Vector3(0.05, 0.86, 0.78)], [t + 0.55, Vector3(0.26, 0.90, 0.34)]],
					[[t - 0.50, Vector3(-0.26, 0.86, 0.46)], [t - 0.20, Vector3(-0.035, 0.605, 0.66)], [t, Vector3(-0.03, 0.605, 0.74)], [t + 0.22, Vector3(-0.05, 0.865, 0.78)], [t + 0.55, Vector3(-0.26, 0.90, 0.34)]])
				for q in ["l", "r"]:
					c.pole[q] = Core._side(q, Vector3(0.35, -0.9, -0.2))
					c.fing[q].to(c.clock, [[t - 0.25, Vector3(0, -0.45, 0.9)], [t + 0.2, Vector3(0, -0.15, 1.0)]])
					c.palm[q].to(c.clock, [[t - 0.25, Core._side(q, Vector3(-0.8, 0.6, 0.2))], [t + 0.2, Core._side(q, Vector3(-0.8, 0.6, 0.1))]])
				c.twist.to(c.clock, [[t - 0.30, Vector3(0.62, 0, 0)], [t, Vector3(0.58, 0, 0)], [t + 0.25, Vector3(0.20, 0, 0)], [t + 0.7, Vector3.ZERO]])
				c.hip.to(c.clock, [[t - 0.28, Vector3(0, -0.36, -0.10)], [t - 0.08, Vector3(0, -0.38, -0.10)], [t + 0.20, Vector3(0, -0.10, 0.02)], [t + 0.7, Vector3(0, -0.03, 0)]]))
			_at(t + 0.55, func(): _home(p, t + 1.9))
		"set":   # 공 밑으로 들어가 이마 위에서 손끝으로 밀어 올린다
			var i := hits.find(h)
			var to: Vector3 = hits[i + 1][1]
			var f := _yaw((to - b) * Vector3(1, 0, 1))
			var B := Basis(Vector3.UP, f)
			var spot := b - B * Vector3(0, 0, 0.20)
			spot.y = 0
			_at(hits[i - 1][0] + 0.06, func():
				c.stance = 0.16
				c.go(spot, t - 0.18, f)
				c.weigh([[t - 0.42, 1.0, 1.0], [t + 0.40, 1.0, 1.0], [t + 0.85, 0.0]])
				for q in ["l", "r"]:
					c.pole[q] = Core._side(q, Vector3(0.9, -0.5, 0.35))
					c.hand[q].to(c.clock, [[t - 0.42, Core._side(q, Vector3(0.24, 1.60, 0.24))], [t - 0.10, Core._side(q, Vector3(0.135, 1.80, 0.19))], [t, Core._side(q, Vector3(0.125, b.y - 0.10, 0.17))], [t + 0.18, Core._side(q, Vector3(0.17, 2.12, 0.30))], [t + 0.42, Core._side(q, Vector3(0.24, 1.90, 0.32))], [t + 0.8, Core._side(q, Vector3(0.25, 1.0, 0.2))]])
					c.fing[q].to(c.clock, [[t - 0.35, Core._side(q, Vector3(-0.35, 0.85, -0.25))], [t, Core._side(q, Vector3(-0.30, 0.90, 0.0))], [t + 0.2, Core._side(q, Vector3(0.05, 0.75, 0.65))]])
					c.palm[q].to(c.clock, [[t - 0.35, Core._side(q, Vector3(-0.55, 0.45, 0.6))], [t, Core._side(q, Vector3(-0.70, 0.45, 0.4))], [t + 0.2, Core._side(q, Vector3(-0.35, -0.5, 0.75))]])
				c.twist.to(c.clock, [[t - 0.25, Vector3(-0.12, 0, 0)], [t, Vector3(-0.16, 0, 0)], [t + 0.25, Vector3(-0.05, 0, 0)], [t + 0.8, Vector3.ZERO]])
				c.hip.to(c.clock, [[t - 0.22, Vector3(0, -0.22, 0)], [t - 0.05, Vector3(0, -0.14, 0)], [t + 0.18, Vector3(0, 0.02, 0.03)], [t + 0.6, Vector3.ZERO]]))
			_at(t + 0.6, func(): _home(p, t + 1.8))
		"spike":   # 도움닫기 → 두 발 도약 → 활처럼 젖힘 → 때림
			var i := hits.find(h)
			var hi := 0.62
			var up: float = 0.36 * 0 + sqrt(2.0 * hi / 9.8)
			var take: float = t - up - 0.02
			var aim: Vector3 = hits[i + 1][1]
			var f := _yaw((aim - b) * Vector3(1, 0, 1))
			var fly := Vector3(0, 0, -s) * 0.55
			var B := Basis(Vector3.UP, f)
			var under := b - B * Vector3(-0.17, 0, 0.36)
			under.y = 0
			var off := under - fly * (t - take)
			var back := off - Vector3(0.35 * s, 0, -s * 2.2)
			_at(hits[i - 2][0] + 0.2, func(): c.go(back, hits[i - 1][0] - 0.05, _yaw(Vector3(-s * 0.2, 0, -s))))
			_at(hits[i - 1][0] + 0.02, func():
				c.stance = 0.17
				var land: float = take + 2.0 * up
				c.root.to(c.clock, [[take - 0.16, off - fly * 0.10 * 1.0], [take, off, fly], [land, off + fly * (land - take), fly * 0.8], [land + 0.30, off + fly * (land - take) + fly * 0.18]])
				c.turn(f + 0.35, take - 0.05)
				c.weigh([[take - 0.45, 1.0], [t + 0.55, 1.0], [land + 0.9, 0.0]])
				c.pole.r = Vector3(-0.8, 0.35, -0.5)
				c.pole.l = Vector3(0.7, -0.4, -0.3)
				c.arms([[take - 0.42, Vector3(0.30, 0.95, 0.20)], [take - 0.16, Vector3(0.34, 0.95, -0.50)], [take + 0.04, Vector3(0.24, 1.42, 0.52)], [take + 0.20, Vector3(0.16, 1.98, 0.40)], [t - 0.06, Vector3(0.20, 1.78, 0.42)], [t + 0.03, Vector3(0.22, 1.20, 0.22)], [t + 0.35, Vector3(0.34, 1.12, 0.20)], [land + 0.3, Vector3(0.34, 0.95, 0.24)]],
					[[take - 0.42, Vector3(-0.30, 0.95, 0.20)], [take - 0.16, Vector3(-0.34, 0.95, -0.50)], [take + 0.03, Vector3(-0.30, 1.40, 0.42)], [t - 0.17, Vector3(-0.46, 1.74, -0.12)], [t - 0.085, Vector3(-0.36, 1.66, -0.26)], [t, Vector3(-0.17, b.y - hi - 0.03, 0.36)], [t + 0.11, Vector3(-0.02, 1.62, 0.66)], [t + 0.30, Vector3(0.14, 0.98, 0.34)], [land + 0.35, Vector3(-0.26, 0.92, 0.26)]])
				c.twist.to(c.clock, [[take - 0.15, Vector3(0.42, 0, 0)], [take + 0.12, Vector3(-0.12, -0.20, 0)], [t - 0.12, Vector3(-0.42, -0.62, -0.16)], [t, Vector3(0.02, 0.10, 0.14)], [t + 0.14, Vector3(0.46, 0.42, 0.10)], [land + 0.1, Vector3(0.34, 0.12, 0)], [land + 0.7, Vector3.ZERO]])
				c.fing.r.to(c.clock, [[take, Vector3(0, 0.6, 0.6)], [t - 0.12, Vector3(0.1, 0.7, -0.7)], [t, Vector3(0, 0.86, 0.5)], [t + 0.12, Vector3(0.1, -0.5, 0.85)], [t + 0.35, Vector3(0.2, -0.9, 0.2)]])
				c.palm.r.to(c.clock, [[take, Vector3(0.3, -0.5, 0.6)], [t - 0.12, Vector3(0, 0.7, 0.7)], [t, Vector3(0.05, -0.5, 0.86)], [t + 0.12, Vector3(0.1, -0.85, -0.5)], [t + 0.35, Vector3(0.8, 0, -0.5)]])
				c.fing.l.to(c.clock, [[take + 0.15, Vector3(0, 0.95, 0.3)], [t, Vector3(-0.4, 0.2, 0.8)], [t + 0.5, Vector3(0, -0.5, 0.8)]])
				for q in ["l", "r"]:   # 공중에서 무릎을 접었다가 때리며 편다
					c.air[q].to(c.clock, [[take, Core._side(q, Vector3(0.12, 0.02, -0.02))], [take + 0.16, Core._side(q, Vector3(0.13, 0.24, -0.30))], [t - 0.04, Core._side(q, Vector3(0.14, 0.30, -0.42))], [t + 0.12, Core._side(q, Vector3(0.13, 0.10, 0.06))], [land, Core._side(q, Vector3(0.17, 0.0, 0.03))]])
				c.jump(take, hi, 0.34)
				c.air.l.k[0][1] = Vector3(0.12, 0.02, -0.02)
				c.air.r.k[0][1] = Vector3(-0.12, 0.02, -0.02))
			_at(take + 0.1, func(): c.turn(f, t))
			_at(t + 1.0, func(): _home(p, t + 2.3))

func _block(i: int) -> void:
	var h: Array = hits[i]
	var s: float = -signf(h[1].z)
	var p: Dictionary = P[2 if s < 0 else 5]
	for g in hits:   # 곧 때려야 하는 사람은 막지 않는다
		if g[2] == P.find(p) and absf(g[0] - h[0]) < 1.9: p = P[1 if s < 0 else 4]
	for g in hits:
		if g[2] == P.find(p) and absf(g[0] - h[0]) < 1.55: return
	var c = p.c
	var t: float = h[0]
	var nx: Vector3 = hits[i + 1][1]
	var cross_: float = lerpf(h[1].x, nx.x, absf(h[1].z) / (absf(h[1].z) + absf(nx.z)))
	var x: float = cross_ + (0.50 if h[1].x < cross_ else -0.50)   # 공이 지나가는 길 바로 옆
	var spot := Vector3(x, 0, s * 0.62)
	var f := PI if s > 0 else 0.0
	_at(t - 1.0, func():
		c.go(spot, t - 0.42, f)
		c.stance = 0.16
		c.weigh([[t - 0.55, 1.0, 1.0], [t + 0.45, 1.0, 1.0], [t + 0.95, 0.0]])
		for q in ["l", "r"]:
			c.pole[q] = Core._side(q, Vector3(0.9, -0.3, 0.1))
			c.hand[q].to(c.clock, [[t - 0.45, Core._side(q, Vector3(0.24, 1.42, 0.30))], [t - 0.12, Core._side(q, Vector3(0.20, 1.95, 0.30))], [t + 0.05, Core._side(q, Vector3(0.15, 2.14, 0.34))], [t + 0.30, Core._side(q, Vector3(0.20, 1.85, 0.34))], [t + 0.7, Core._side(q, Vector3(0.28, 1.0, 0.24))]])
			c.fing[q].to(c.clock, [[t - 0.3, Vector3(0, 1, 0.05)], [t + 0.1, Vector3(0, 0.95, 0.3)], [t + 0.6, Vector3(0, 0.1, 1)]])
			c.palm[q].to(c.clock, [[t - 0.3, Vector3(0, 0, 1)], [t + 0.1, Vector3(0, -0.3, 0.95)], [t + 0.6, Vector3(0, -1, 0)]])
			c.air[q].to(c.clock, [[t - 0.28, Core._side(q, Vector3(0.12, 0.02, 0))], [t, Core._side(q, Vector3(0.12, 0.07, -0.10))], [t + 0.35, Core._side(q, Vector3(0.15, 0, 0.02))]])
		c.jump(t - 0.29, 0.46, 0.26))
	_at(t + 0.9, func(): _home(p, t + 2.2))

func _home(p: Dictionary, by: float) -> void:   # 제자리로 돌아가 낮은 준비 자세
	var c = p.c
	c.stance = 0.24
	c.go(p.home, maxf(by, c.clock + 0.6), PI if p.side > 0 else 0.0)
	c.hip.to(c.clock, [[by, Vector3(0, -0.13, -0.03)]])
	c.twist.to(c.clock, [[by, Vector3(0.24, 0, 0)]])
	c.weigh([[by, 0.75]])
	for q in ["l", "r"]:
		c.pole[q] = Core._side(q, Vector3(0.6, -0.7, -0.4))
		c.hand[q].to(c.clock, [[by, Core._side(q, Vector3(0.25, 0.95, 0.36))]])
		c.fing[q].to(c.clock, [[by, Core._side(q, Vector3(-0.2, 0.1, 1))]])
		c.palm[q].to(c.clock, [[by, Core._side(q, Vector3(-0.7, 0.4, 0.4))]])

func _ball_at(t: float) -> Vector3:
	var i := -1
	for k in hits.size():
		if hits[k][0] <= t: i = k
	if i < 0:   # 서브 던져 올리기
		var h: Array = hits[0]
		var u: float = t - (h[0] - 0.72)
		var c = P[h[2]].c
		var hold_: Vector3 = P[h[2]].m.global_transform * c.hand.l.at(c.clock) + Vector3(0, 0.12, 0)
		if u < 0.0: return hold_
		if toss == Vector3.INF: toss = hold_
		var d := 0.72
		var v: Vector3 = (h[1] - toss + Vector3(0, 4.9 * d * d, 0)) / d
		return toss + v * u - Vector3(0, 4.9 * u * u, 0)
	if i >= hits.size() - 1:
		var l: Array = hits[-1]
		var u: float = t - l[0]
		var b: Vector3 = l[1] + Vector3(-0.3, 0, signf(l[1].z) * 2.6) * minf(u, 1.6) * (1.0 - 0.25 * minf(u, 1.6))
		return b + Vector3(0, absf(sin(u * 5.0)) * 0.55 * exp(-u * 1.6), 0)
	var a: Array = hits[i]
	var b: Array = hits[i + 1]
	var d: float = b[0] - a[0]
	var u: float = t - a[0]
	var g := 9.8 if a[3] != "spike" else 3.0
	var v: Vector3 = (b[1] - a[1] + Vector3(0, 0.5 * g * d * d, 0)) / d
	return a[1] + v * u - Vector3(0, 0.5 * g * u * u, 0)
var toss := Vector3.INF

func _tick() -> void:
	var d := 1.0 / 30.0
	T += d
	for q in cues:
		if q[0] <= T and q.size() == 2:
			q.append(true)
			(q[1] as Callable).call()
	var b := _ball_at(T)
	ball.position = b
	ball.rotate(Vector3(0.9, 0.2, 0.4).normalized(), d * (13.0 if fired > 0 and fired <= hits.size() and hits[fired - 1][3] == "spike" else 4.0))
	for p in P: p.c.gaze = b
	while fired < hits.size() and hits[fired][0] <= T:
		if hits[fired][3] in ["floor", "spike"]: _puff(hits[fired][1] * Vector3(1, 0 if hits[fired][3] == "floor" else 1, 1), hits[fired][3] == "floor")
		fired += 1
		if fired == hits.size():
			for i in 6:
				var win: bool = P[i].side != signf(hits[-1][1].z)
				P[i].c.weigh([[T + 0.4, 0.0]])
				P[i].c.hip.to(P[i].c.clock, [[T + 0.5, Vector3.ZERO]])
				P[i].c.twist.to(P[i].c.clock, [[T + 0.5, Vector3(0.0 if win else 0.35, 0, 0)]])
				if win: P[i].m.play("victory", 0.4)
	for q in dust:
		q[1] += d
		(q[0] as MeshInstance3D).scale = Vector3.ONE * (0.3 + q[1] * 2.4)
		((q[0] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = maxf(0.0, 0.5 - q[1] * 0.9)
	focus = focus.lerp(Vector3(b.x * 0.35, 1.25 + maxf(0.0, b.y - 2.0) * 0.22, b.z * 0.42), 1.0 - exp(-3.0 * d))
	match mode:
		"side":
			cam.position = Vector3(8.6, 2.0, focus.z * 0.8)
			cam.look_at(focus + Vector3(0, 0.1, 0))
			cam.fov = 38.0
		"spike":
			cam.position = Vector3(4.4, 1.25, 2.4)
			cam.look_at(Vector3(0.6, 1.55, 0.2))
			cam.fov = 50.0
		_:
			cam.position = Vector3(7.6, 2.2, 5.6 - 0.42 * T)
			cam.look_at(focus)
			cam.fov = 41.0
	if T > secs: quit()

func _puff(at: Vector3, big: bool) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.9 if big else 0.35)
	m.mesh = q
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	s.albedo_texture = load("res://scripts/sea_fx.gd").soft()
	s.albedo_color = Color(0.86, 0.76, 0.60, 0.5) if big else Color(1, 1, 1, 0.35)
	m.material_override = s
	root.add_child(m)
	m.position = at + Vector3(0, 0.1, 0)
	dust.append([m, 0.0])
