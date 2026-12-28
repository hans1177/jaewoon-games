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
# 사냥터 이름 → 땅 모양(항구 풍경보다 사냥터가 먼저)
const GROUND := [["습지", {"veg": "temperate", "form": "flat"}], ["사구", {"veg": "heath", "form": "dune"}], ["관목", {"veg": "med", "form": "hills"}], ["툰드라", {"veg": "boreal", "form": "flat"}], ["침엽수", {"veg": "boreal", "form": "hills"}],
	["밀림", {"veg": "jungle", "form": "hills"}], ["열대림", {"veg": "jungle", "form": "flat"}], ["산호숲", {"veg": "palm", "form": "flat"}], ["초원", {"veg": "savanna", "form": "flat"}], ["사바나", {"veg": "savanna", "form": "flat"}], ["서고츠", {"veg": "jungle", "form": "ridge"}],
	["금정산", {"veg": "eastasia", "form": "ridge"}], ["규슈", {"veg": "eastasia", "form": "hills"}], ["주장", {"veg": "bamboo", "form": "karst"}], ["숲", {"veg": "temperate", "form": "hills"}]]

var run: Dictionary
var vp: SubViewport
var ex: Node3D
var cam: Camera3D
const Pad = preload("res://scripts/play_pad.gd")
const Coach = preload("res://scripts/coach.gd")
const FAR := 62.0          # 옆으로 걸어 다닐 수 있는 끝(땅은 90)
const DEEP := -112.0       # 안쪽 끝(땅은 -150). 전에는 22m 만 걸을 수 있었다
var z := 16.0              # 사냥터 어귀에서 시작해 안으로 들어간다
var px := 0.0
var vel := Vector2.ZERO
var walked := 0.0
var pad: Pad
var coach: Coach
var fired := 0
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
var stoop := 0.0
var bob := 0.0
var flash := 0.0
var hurt := 0.0
const DODGE = preload("res://scripts/land_rules.gd").MOVES.dodge
var dodge_at := -10.0
var dodge_dir := Vector2.ZERO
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
var hunted0: Dictionary
var dog: Node3D
var dog_speed := 0.0
var dog_next_hint := 3.0
var dog_hint_end := 0.0
var dog_dir := Vector2.ZERO
var dog_sniff_pending := false
var foot_y := INF
var intro_bird_shown := false
var intro_bird_name := ""
const SHORT_BIRDS := ["pheasant", "quail", "guineafowl", "peafowl", "turkey"]


func open(r: Dictionary) -> void:
	run = r
	left = float(r.duration)
	hunted0 = GameState.saga.hunted.duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	vp = View.world(self)
	ex = Scene.new()
	ex.hunt_wading = true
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
	pad = Pad.new()
	pad.keys = [{"id": "shoot", "label": "PP_SHOOT", "icon": "shoot", "at": Vector2(92, 104), "r": 56, "axis": JOY_AXIS_TRIGGER_RIGHT},
		{"id": "crouch", "label": "PP_CROUCH", "icon": "crouch", "at": Vector2(214, 72), "r": 38, "joy": JOY_BUTTON_B, "key": KEY_C, "toggle": true}]
	pad.keys.append({"id": "dodge", "label": "LB_DODGE", "icon": "dodge", "plate": true, "at": Vector2(82, 229), "r": 38, "joy": JOY_BUTTON_X, "key": KEY_R})
	var ok_arms := unlocked()
	arm = str(L._load_settings().get("hunt_arm", "")) if not run.get("lesson", false) else "bow"
	if not ok_arms.has(arm): arm = ok_arms[-1]
	if ok_arms.size() > 1: pad.keys.append({"id": "swap", "label": "HA_" + arm.to_upper(), "icon": "swap", "at": Vector2(196, 172), "r": 34, "joy": JOY_BUTTON_Y, "key": KEY_Q})
	pad.down.connect(func(id):
		if id == "shoot": aiming = true
		elif id == "dodge" and not over and kcam.is_empty() and t - dodge_at >= DODGE.cd:
			dodge_at = t
			var dir: Vector2 = pad.move
			if dir.length() < 0.2: dir = Vector2.RIGHT
			dodge_dir = Vector2(dir.x, -dir.y).normalized().rotated(-yaw)
			Sfx.play("whoosh")
		elif id == "swap": _swap_arm())
	pad.up.connect(func(id):
		if id == "shoot" and aiming:
			aiming = false
			_fire())
	add_child(pad)
	coach = Coach.new()
	add_child(coach)
	var ask := UISkin.button("?", "paper", Vector2(52, 52))
	ask.anchor_left = 1.0
	ask.anchor_right = 1.0
	ask.offset_left = -186
	ask.offset_right = -134
	ask.offset_top = 12
	ask.pressed.connect(_teach)
	add_child(ask)
	px = ex.path_x(z)
	_open_dog(nar)
	_gun()
	_arm_key()
	for q in ["crossbow", "gun"]:   # 새 무기를 물려받은 첫날
		if ok_arms.has(q) and not Coach.seen("arm_" + q) and not run.get("lesson", false):
			L._save_settings({"taught_arm_" + q: true, "hunt_arm": q})
			stamp = L.t("HA_GIFT", {"name": L.t("HA_" + q.to_upper())})
			stamp_t = -0.4
	ptr = get_viewport_rect().size * Vector2(0.5, 0.45)
	for i in 3:
		_spawn()
	_say(str(r.ground) + (" · " + L.t("HV_FIRST_BIRD", {"name": intro_bird_name}) if intro_bird_name != "" else ""))
	if not Coach.seen("hunt") and not OS.get_cmdline_user_args().has("--test-events"): _teach()


## 한 수 배우기: 걷기 → 숙이기 → 둘러보기 → 겨누고 숨 고르기 → 쏘기 → 맹수
func _teach() -> void:
	if over or coach.active(): return
	var o := {"w": walked, "f": fired, "y": yaw}
	coach.start("hunt", [
		{"say": "CH_WALK", "glow": "stick", "drag": Vector2(0, -46), "done": func(): return walked - o.w > 3.0},
		{"say": "CH_CROUCH", "glow": "crouch", "done": func(): return pad.held("crouch")},
		{"say": "CH_LOOK", "at": func(): return size * Vector2(0.62, 0.52), "drag": Vector2(90, 0), "done": func(): return absf(angle_difference(yaw, o.y)) > 0.25},
		{"say": "CH_AIM", "glow": "shoot", "done": func(): return aiming and hold > 0.9},
		{"say": "CH_FIRE", "glow": "shoot", "done": func(): return fired > o.f},
		{"say": "CH_DROP" if arm == "bow" else "CH_HEAD", "info": true},
		{"say": "CH_BEAST", "info": true}], L.t("CO_HUNTER"), _coach_face("hunter"), pad)


static func _coach_face(id: String) -> Texture2D:
	for p in ["res://assets/portraits/coach/%s.webp" % id]:
		if ResourceLoader.exists(p): return load(p)
	return load("res://scripts/village.gd").face({"hunter": "hunt", "fisher": "catch"}[id])


## 머스킷: 오른쪽 아래에 총열만 보인다
var gun: Node3D
## 무기 셋(오너 2026-12-27 19:02): 활은 조용하지만 화살이 휘어 떨어지고, 석궁은 흔들리지 않지만 느리고, 화승총은 곧고 멀지만 다 달아난다.
## 잡는 힘(급소 한 방·몸통 한 칸)과 보상은 셋이 같다. 여는 때: 활 처음부터 · 석궁 여덟 마리 · 화승총 숙련(원판 등급 20)
const ARM := {"bow": {"load": 1.2, "noise": 7.0, "v": 44.0, "drop": 7.5}, "crossbow": {"load": 2.8, "noise": 16.0, "v": 66.0, "drop": 6.0}, "gun": {"load": 4.2, "noise": 48.0, "v": 0.0, "drop": 0.0}}
var arm := "bow"
var arrows: Array = []     # 날아가는 화살 {n, p, v, t}
var cord: MeshInstance3D   # 당기는 활시위
var nock: Node3D           # 메긴 화살
var tips: Array = []       # 시위가 걸리는 활 양 끝(활 기준)
var rig: Node3D            # 내 몸: 활 든 두 팔이 보인다(오너 2026-12-27 19:08 "실사화")
var archer: Node3D
var stave: Node3D
var _back := 1.0
var _half := 0.9
var _u := 0.0
static func unlocked() -> Array:
	var l: Array = ["bow"]
	if GameState.Life.count("hunt") >= 8: l.append("crossbow")
	if int(GameState.Life.rank("hunt").i) >= 1: l.append("gun")
	return l

func _drop_arm() -> void:
	gun.queue_free()
	if rig: rig.queue_free()
	rig = null
	archer = null
	nock = null

func _swap_arm() -> void:
	var l := unlocked()
	if l.size() < 2 or aiming: return
	arm = l[(l.find(arm) + 1) % l.size()]
	L._save_settings({"hunt_arm": arm})
	_drop_arm()
	_gun()
	load_t = 0.6
	Sfx.play("wear", -4.0)
	_say(L.t("HA_" + arm.to_upper()))
	_arm_key()

func _arm_key() -> void:
	for q in pad.keys:
		if q.id == "swap": q.label = "HA_" + arm.to_upper()
		elif q.id == "shoot": q.icon = {"gun": "shoot"}.get(arm, arm)
func _match_mat() -> Material:   # 화승: 꼰 삼끈
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.28, 0.19)
	m.roughness = 1.0
	return m
func _gun() -> void:
	gun = Node3D.new()
	cam.add_child(gun)
	if arm != "gun":
		_bow()
		return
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


## 활과 석궁: 고장 활 모형 그대로. 시위는 당기는 만큼 뒤로 간다
func _bow() -> void:
	var H = load("res://scripts/human.gd")
	if arm == "crossbow":
		var m0: Node3D = (load("res://assets/people/arm_crossbow.glb") as PackedScene).instantiate()
		for n in m0.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = H.worn(str(mi.name), "crossbow") if str(mi.name) != "rope" else _match_mat()
		gun.add_child(m0)
		m0.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)) * Basis.from_scale(Vector3.ONE * 1.15)   # 총처럼 앞으로 눕혀 겨눈다
		m0.position = Vector3(-0.02, -0.02, -0.32)
		nock = _arrow_mesh(0.36)
		nock.position = Vector3(-0.02, 0.028, -0.40)
		gun.add_child(nock)
		return
	# 활: 선장의 몸을 눈 자리에 세우고 머리만 감춘다. 두 팔과 활은 실제 활쏘기 동작으로 움직인다
	var name_: String = str(H.NATION_BOW.get(GameState.nation_id, "english_longbow"))
	rig = Node3D.new()
	cam.add_child(rig)
	archer = H.new()
	rig.add_child(archer)
	var l: Dictionary = load("res://scripts/captain_look.gd").clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = H.for_nation(GameState.nation_id)
	l = l.duplicate(true)
	l.arms = name_
	archer.build(l)
	archer.rotation.y = PI
	archer.position = Vector3(-0.05, -1.64, 0.10) * Vector3(1, archer.scale.y, 1)
	archer.set_process(false)
	for k in archer.parts:
		var mi: MeshInstance3D = archer.parts[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for h in ["hat_", "hair_", "beard_", "brow", "lashes", "eyes", "tie_", "gat_", "manggeon", "earring", "eyepatch", "collar", "necklace", "cross"]:
			if str(k).begins_with(h): mi.visible = false
	tips.clear()
	for at in archer.skel.get_children():
		if not at is BoneAttachment3D: continue
		if at.bone_name != "hand_l":
			at.visible = false
			continue
		stave = at.get_child(0)
	var span := AABB()
	for n in stave.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(mi.name) == "rope":
			span = mi.get_aabb()
			mi.visible = false
	_back = signf(span.get_center().x) if absf(span.get_center().x) > 0.01 else 1.0
	_half = maxf(absf(span.position.y), absf(span.end.y))
	tips = [Vector3(span.get_center().x, span.position.y, 0), Vector3(span.get_center().x, span.end.y, 0)]
	for n in stave.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var role: String = str(mi.name)
		if not role in ["wood", "horn", "grip"]: continue
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hunt_bow_cosmetic.gdshader")
		m.set_shader_parameter("wood", load("res://assets/env/one_wood.webp"))
		m.set_shader_parameter("base", {"wood": Color(0.38, 0.24, 0.14), "horn": Color(0.29, 0.22, 0.16), "grip": Color(0.14, 0.085, 0.05)}[role])
		m.set_shader_parameter("cosmetic_role", {"wood": 1, "horn": 2, "grip": 3}[role])
		m.set_shader_parameter("bend", Vector2(_back * 0.26 / _half, 0.09 / (_half * _half)))
		mi.material_override = m
		mi.add_to_group("hunt_bow_display", false)
	cord = MeshInstance3D.new()
	cord.mesh = ImmediateMesh.new()
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.78, 0.70, 0.56)
	cm.roughness = 1.0
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cord.material_override = cm
	rig.add_child(cord)
	nock = _arrow_mesh(0.76)
	rig.add_child(nock)
	archer.anim.play("aim")
	archer.anim.pause()


## 화살 한 대: 가늘어지는 물푸레 대, 실로 감은 깃 셋(하나는 빛깔이 다른 수깃), 잎 모양 쇠촉. 촉이 -z
static func _arrow_mesh(ln: float) -> Node3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var F = load("res://scripts/port_folk.gd")
	F._tube(s, [Vector3.ZERO, Vector3(0, 0, -ln)], 0.0042, Color("a9814f"), 8)
	F._tube(s, [Vector3(0, 0, 0.004), Vector3(0, 0, -0.016)], 0.0050, Color("3c2415"), 8)
	for z in [-0.026, -0.150, -ln + 0.012]: F._tube(s, [Vector3(0, 0, z), Vector3(0, 0, z - 0.014)], 0.0052, Color("5a1f16"), 8)
	F._tube(s, [Vector3(0, 0, -ln + 0.004), Vector3(0, 0, -ln - 0.020)], 0.0052, Color("55565a"), 8)   # 촉 자루
	var tip := [Vector3(0, 0, -ln - 0.066), Vector3(0.0105, 0, -ln - 0.032), Vector3(0, 0, -ln - 0.012), Vector3(-0.0105, 0, -ln - 0.032)]
	for up in [0.0034, -0.0034]:
		var ridge := Vector3(0, up, -ln - 0.030)
		for i in 4:
			var tri := [ridge, tip[i], tip[(i + 1) % 4]]
			if up < 0.0: tri.reverse()
			for q in tri:
				s.set_color(Color("74767c"))
				s.add_vertex(q)
	for i in 3:
		var a := TAU * i / 3.0 + PI * 0.5
		var d := Vector3(cos(a), sin(a), 0)
		var side: Vector3 = d.cross(Vector3.BACK)
		var c0 := Color("e9e2d2") if i > 0 else Color("c9a27a")
		for j in 12:   # 앞은 낮고 뒤로 갈수록 높다가 비스듬히 끊긴다
			var q := []
			for w in [j / 12.0, (j + 1) / 12.0]:
				var h: float = 0.0185 * pow(sin(minf(1.0, w * 1.15) * PI * 0.5), 1.4) * (1.0 if w < 0.88 else 1.0 - (w - 0.88) * 4.0)
				q.append([Vector3(0, 0, lerpf(-0.148, -0.038, w)) + d * 0.004, Vector3(0, 0, lerpf(-0.148, -0.038, w) + h * 0.55) + d * (0.004 + h) + side * h * 0.18])
			var c: Color = c0.darkened(0.16 * float(j % 2) + (0.28 if j in [3, 8] else 0.0))
			for v in [q[0][0], q[0][1], q[1][1], q[0][0], q[1][1], q[1][0]]:
				s.set_color(c)
				s.add_vertex(v)
	s.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hunt_bow_cosmetic.gdshader")
	m.set_shader_parameter("cosmetic_role", 4)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := Node3D.new()
	n.add_child(mi)
	return n


func _bow_tick() -> void:   # 팔·활대·시위·화살
	if arm == "gun" or nock == null: return
	nock.visible = load_t <= 0.25
	if arm != "bow" or archer == null: return
	var d := get_process_delta_time()
	var u := clampf(hold / 0.85, 0.0, 1.0) if aiming else 0.0
	_u = lerpf(_u, u, 1.0 - exp(-(40.0 if u < _u else 18.0) * d))
	# 동작 자리: 0.62 = 시위에 손을 얹음 · 1.05 = 귀까지 당김 · 1.75 = 막 놓음. 메기는 동안은 처음(화살 꺼내기)부터
	var lt: float = float(ARM.bow.load)
	var at := lerpf(0.66, 1.05, smoothstep(0.0, 1.0, _u))
	if load_t > lt - 0.22: at = 1.75
	elif load_t > 0.0: at = lerpf(0.0, 0.62, clampf(1.0 - load_t / (lt - 0.22), 0.0, 1.0))
	archer.anim.seek(at, true)
	for g in archer.get_tree().get_nodes_in_group("hunt_bow_display"):
		(g.material_override as ShaderMaterial).set_shader_parameter("display_pose", _u)
	var inv := rig.global_transform.affine_inverse()
	var sk: Skeleton3D = archer.skel
	var ends: Array = []
	for q in tips:
		var yy: float = q.y * q.y
		ends.append(inv * (stave.global_transform * Vector3(q.x + _back * 0.26 / _half * yy * _u, q.y * (1.0 - 0.09 / (_half * _half) * yy * _u), 0)))
	var pull: Vector3 = (ends[0] + ends[1]) * 0.5
	if load_t <= 0.25:   # 손가락이 시위를 쥔 자리
		var f1 := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("index_02_r")).origin
		var f2 := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("middle_02_r")).origin
		pull = pull.lerp(inv * ((f1 + f2) * 0.5), smoothstep(0.0, 0.25, _u) if _u > 0.02 else 0.0)
	var rest: Vector3 = inv * (stave.global_transform * Vector3(-_back * 0.012, 0.045, 0))   # 줌통 위
	nock.position = pull
	if rest.distance_to(pull) > 0.05: nock.look_at(rig.global_transform * (pull + (rest - pull).normalized()), cam.global_basis.y)
	var im: ImmediateMesh = cord.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[ends[0], pull], [pull, ends[1]]]:
		var side: Vector3 = (q[1] - q[0]).cross(Vector3(0, 0, 1)).normalized() * 0.0014
		for v in [q[0] - side, q[0] + side, q[1] + side, q[0] - side, q[1] + side, q[1] - side]:
			im.surface_set_normal(Vector3(0, 0, 1))
			im.surface_add_vertex(v)
	im.surface_end()


func _loose(o: Vector3, dir: Vector3) -> void:   # 화살을 놓는다
	var a: Dictionary = ARM[arm]
	var u := clampf(hold / 0.85, 0.35, 1.0) if arm == "bow" else 1.0
	var n := _arrow_mesh(0.62 if arm == "bow" else 0.36)
	ex.add_child(n)
	n.scale = Vector3.ONE * 2.4   # 날아가는 화살이 눈에 보이게
	var tail := MeshInstance3D.new()   # 뒤로 남는 바람 자국
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tail.mesh = ImmediateMesh.new()
	tail.material_override = tm
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	ex.add_child(tail)
	n.set_meta("tail", tail)
	# 눈에서가 아니라 활에서 떠난 것처럼: 활 아래에서 시작해 겨눈 줄로 모인다(맞는 셈은 그대로)
	var iv: Basis = ex.global_basis.inverse()
	n.set_meta("off", iv * (cam.global_basis.x * -0.06 - cam.global_basis.y * 0.42))
	n.set_meta("path", [o + dir * 0.6 + n.get_meta("off")])
	Sfx.play("loose", 2.0)
	arrows.append({"n": n, "p": o + dir * 0.6 + Vector3(0, -0.04, 0), "v": dir * float(a.v) * u, "t": 0.0, "g": float(a.drop)})


func _tail(n: Node3D, p: Vector3) -> void:
	var l: Array = n.get_meta("path")
	l.append(p)
	if l.size() > 14: l.pop_front()
	var im: ImmediateMesh = n.get_meta("tail").mesh
	im.clear_surfaces()
	if l.size() < 2: return
	var eye: Vector3 = ex.to_local(cam.global_position)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in l.size():
		var k := float(i) / (l.size() - 1)
		var dir: Vector3 = (l[mini(i + 1, l.size() - 1)] - l[maxi(i - 1, 0)]).normalized()
		var sd := dir.cross((eye - l[i]).normalized()).normalized() * (0.022 + 0.0050 * eye.distance_to(l[i])) * k
		for q in [sd, -sd]:
			im.surface_set_color(Color(1.0, 0.96, 0.84, 0.80 * k))
			im.surface_add_vertex(l[i] + q)
	im.surface_end()

func _tail_end(n: Node3D) -> void:
	var tl: MeshInstance3D = n.get_meta("tail")
	var tw := tl.create_tween()
	tw.tween_property(tl, "transparency", 1.0, 0.35)
	tw.tween_callback(tl.queue_free)

func _fly(d: float) -> void:
	for w in arrows.duplicate():
		var p0: Vector3 = w.p
		w.v.y -= w.g * d
		w.p += w.v * d
		w.t += d
		var seg: Vector3 = w.p - p0
		var seen: Vector3 = w.p + (w.n.get_meta("off") as Vector3) * (1.0 - smoothstep(0.0, 0.55, float(w.t)))
		w.n.position = seen
		_tail(w.n, seen)
		w.n.look_at(ex.to_global(w.p + w.v), Vector3.UP if absf(w.v.normalized().y) < 0.95 else Vector3.RIGHT)
		var hit := _aimed(ex.to_global(p0), seg.normalized(), seg.length())
		if not hit.is_empty():
			arrows.erase(w)
			_tail_end(w.n)
			w.n.global_position = ex.to_global(p0 + seg.normalized() * float(hit.d if hit.has("d") else seg.length()))
			w.n.reparent(hit.b.n)   # 맞은 자리에 꽂혀 함께 움직인다
			_hit(hit.b, hit.head)
		elif w.p.y < ex.ground(w.p.x, w.p.z) or w.t > 4.0:   # 땅에 꽂혀 남는다. 가까이 떨어지면 짐승이 고개를 든다
			arrows.erase(w)
			_tail_end(w.n)
			_say(L.t("HV_MISS"))
			Sfx.play("drop", -10.0, 1.4)
			for b in beasts:
				if b.st in ["graze", "walk"] and b.n.position.distance_to(w.p) < 6.0: _state(b, "alert", randf_range(0.8, 1.5))


## 이 선분이 처음 닿는 짐승 {b, head, d}
func _aimed(o: Vector3, dir: Vector3, far := 1e9) -> Dictionary:
	var best := {}
	var bd := far
	for b in beasts:
		if b.st in ["dead", "gone"]: continue
		var f := Vector3(sin(b.n.rotation.y), 0, cos(b.n.rotation.y))
		var p: Vector3 = b.n.position
		for s in [[p + f * b.len * 0.38 + Vector3(0, b.h * 0.84, 0), b.h * 0.17, true], [p + f * b.len * 0.12 + Vector3(0, b.h * 0.56, 0), b.h * 0.30, false], [p - f * b.len * 0.18 + Vector3(0, b.h * 0.54, 0), b.h * 0.29, false]]:
			var q := _ray(o, dir, s[0], s[1] + 0.06)
			if q > 0.0 and (q < bd or (s[2] and not best.is_empty() and best.b == b and not best.head and q < far)):
				bd = q
				best = {"b": b, "head": s[2]}
	return best


# ---------- 짐승 ----------
func _has_clip(ap: AnimationPlayer, names: Array) -> bool:
	if ap == null: return false
	for want in names:
		for a in ap.get_animation_list():
			if a.to_lower().ends_with(str(want).to_lower()): return true
	return false

## First actual bird crosses the player's view at real authored scale, closer than the old invisible 16–26m pass.
static func bird_intro_point(px_: float, z_: float, yaw_: float, side: float, distance: float) -> Vector3:
	return Vector3(px_ - sin(yaw_) * distance - cos(yaw_) * side * 2.0, 0, z_ - cos(yaw_) * distance + sin(yaw_) * side * 2.0)

func _bird_intro_position(side: float) -> Vector3:
	var eye := maxf(ex.ground(px, z), ex.ground(px, z - 1.0)) + 1.58
	var p := bird_intro_point(px, z, yaw, side, 7.2)
	for dist in [7.2, 8.4, 9.6]:
		var q := bird_intro_point(px, z, yaw, side, dist)
		if absf(q.x) > 76.0 or q.z < -140.0 or q.z > 24.0: continue
		p = q
		if absf(ex.ground(q.x, q.z) - eye) < 1.6: break
	p.x = clampf(p.x, -76.0, 76.0)
	p.z = clampf(p.z, -140.0, 24.0)
	p.y = ex.ground(p.x, p.z)
	return p

func _spawn() -> void:
	if next_i >= run.spawns.size():
		return
	var id := str(run.spawns[next_i])
	var bird := GameState.Life.FLYING_BIRDS.has(id)
	var bird_path := GameState.Life.bird_model_path(id, OS.has_feature("mobile") or UISkin.small()) if bird else ""
	if bird and bird_path.is_empty():
		# Direct scripted lessons also cannot instantiate a rejected or missing bird.
		next_i += 1
		return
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
		n = (load(bird_path if bird else "res://assets/animals/%s.glb" % id) as PackedScene).instantiate()
		var list := n.find_children("*", "AnimationPlayer", true, false)
		ap = list[0] if not list.is_empty() else null
		holder.add_child(n)
		bb = _bounds_of(n)
		k = h / maxf(0.01, bb.size.y)
	n.scale = Vector3.ONE * k
	n.position.y = -bb.position.y * k
	var first_bird := bird and not intro_bird_shown and GameState.Life.approved_hunt_birds().has(id) and _has_clip(ap, ["Fly_Flap", "FlyFlap"])
	var side := 1.0 if next_i % 2 == 0 else -1.0
	var p := Vector3.ZERO
	for k2 in 12:   # 앞쪽 부채꼴 안, 땅 끝에서 떨어진 곳
		var aa := yaw + randf_range(-0.75, 0.75)
		var far := randf_range(20.0, 46.0)
		p = Vector3(px - sin(aa) * far, 0, z - cos(aa) * far)
		if absf(p.x) < 76.0 and p.z > -140.0 and p.z < 24.0: break
	p.x = clampf(p.x, -76.0, 76.0)
	p.z = clampf(p.z, -140.0, 24.0)
	p.y = ex.ground(p.x, p.z)
	if first_bird: p = _bird_intro_position(side)
	holder.position = p
	var b := {"i": next_i, "id": id, "sp": sp, "n": holder, "ap": ap, "h": h, "len": (bb.size.z if bird else maxf(bb.size.x, bb.size.z)) * k, "hp": int(sp.hp), "st": "graze", "t": randf_range(1.0, 4.0), "dir": randf() * TAU, "goal": p, "fly": bird, "up": 0.0, "near": false, "beast": beast, "v": 0.0}
	beasts.append(b)
	if first_bird:
		intro_bird_shown = true
		intro_bird_name = str(sp.name)
		var eye := maxf(ex.ground(px, z), ex.ground(px, z - 1.0)) + 1.58
		b.up = clampf(eye + 0.30 - p.y, 1.05, 3.4)
		b["flight_y"] = p.y + b.up
		b["intro_left"] = 2.0
		b.dir = yaw + side * PI * 0.5
		holder.position.y = b.flight_y
		holder.rotation.y = b.dir
		_state(b, "airborne", 3.7 if SHORT_BIRDS.has(id) else 5.0)
	else: _anim(b, ["Graze", "Peck", "Idle"])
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
		"flee": _anim(b, ["Fly_Flap", "FlyFlap"] if b.fly and _has_clip(b.ap, ["Fly_Flap", "FlyFlap"]) else ["Gallop", "Run", "Walk"], 1.25)
		"airborne": _anim(b, ["Fly_Flap", "FlyFlap"])
		"land":
			if _has_clip(b.ap, ["Fly_Land", "Land"]): _anim(b, ["Fly_Land", "Land"], 1.0, false)
			else: _anim(b, ["Fly_Flap", "FlyFlap"])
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
		"airborne":
			var flyby := float(b.get("intro_left", 0.0)) > 0.0
			if flyby:
				b.intro_left = maxf(0.0, float(b.intro_left) - d)
				speed = clampf(float(b.sp.speed) * M * 0.65, 2.5, 4.2)
				# Move across the field at a smooth world altitude; never inflate the model for mobile.
				b.up = maxf(0.65, float(b.flight_y) - ex.ground(n.position.x, n.position.z))
			else:
				b.dir += sin(t * 0.6 + b.i) * d * 0.28
				speed = clampf(float(b.sp.speed) * M * 0.6, 2.6, 5.5)
				b.up = move_toward(float(b.up), 1.35 if SHORT_BIRDS.has(b.id) else 2.7, d * 0.8)
			if not SHORT_BIRDS.has(b.id) and _has_clip(b.ap, ["Fly_Glide", "FlyGlide"]) and fmod(b.t, 2.6) > 1.2:
				_anim(b, ["Fly_Glide", "FlyGlide"])
			else: _anim(b, ["Fly_Flap", "FlyFlap"])
			if absf(n.position.x) > 63.0 or n.position.z < -116.0 or n.position.z > 15.0:
				var center := Vector3(0, 0, -40) - n.position
				b.dir = rotate_toward(b.dir, atan2(center.x, center.z), d * 1.2)
			if dist < (3.5 if flyby else 9.0 + creep * 8.0):
				_run(b)
			elif b.t <= 0.0:
				b["land_from"] = float(b.up)
				_state(b, "land", 0.78)
		"land":
			var u := clampf(float(b.t) / 0.78, 0.0, 1.0)
			b.up = float(b.get("land_from", b.up)) * u * u
			speed = 2.6 * u
			if b.t <= 0.0:
				b.up = 0.0
				_state(b, "graze", randf_range(2.5, 6.0))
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
			var toward := atan2(to.x, to.z)
			speed = float(b.sp.speed) * M * 1.25
			b["ran"] = float(b.get("ran", 0.0)) + d
			if way(b.id, "circle") and b.ran < 5.0 and dist < 16.0:   # 무리 짐승은 둘레를 돌며 틈을 본다
				b.dir = toward + (1.35 if int(b.i) % 2 else -1.35)
				speed *= 0.62
			elif way(b.id, "low") and dist > 9.0:   # 큰 고양이는 낮게 기어 오다가 가까이서 덮친다. 겨누고 있으면 옆으로 비켜 온다
				b.dir = toward + sin(t * 0.8 + b.i) * (0.75 if aiming else 0.35)
				speed *= 0.42
				if b.beast: b.beast.body.low = 0.8
			elif way(b.id, "over"):   # 멧돼지·들소는 곧장 달려와 못 멈추고 지나친다
				b.dir = rotate_toward(b.dir, toward, d * (2.6 if dist > 7.0 else 0.35))
				speed *= 1.12
				if dist > 9.0 and absf(angle_difference(b.dir, toward)) > 1.5: b.dir = rotate_toward(b.dir, toward, d * 3.0)
			else: b.dir = toward
			if b.beast and dist <= 9.0: b.beast.body.low = 0.0
			b.near = dist < 6.0
			if dist < 2.0 and t - dodge_at < DODGE.invuln:
				_run(b)
			elif dist < 2.0:
				hurt = 1.0
				shake = 1.0
				left = maxf(0.0, left - 7.0)
				_say(L.t("HV_HIT", {"name": str(b.sp.name)}))
				Sfx.play("reel_miss")
				_run(b)
		"flee":
			speed = float(b.sp.speed) * M * 1.5
			b["ran"] = float(b.get("ran", 0.0)) + d
			var zig := way(b.id, "zig")
			b.dir += sin(t * (5.0 if zig else 1.7) + b.i) * d * (2.4 if zig else (2.2 if b.h < 0.6 else 0.5))
			if way(b.id, "tire") and b.ran > 5.0:   # 빠른 짐승은 오래 못 뛴다: 숨을 고르며 걷는다
				speed *= 0.30
				if b.ran > 8.0: b.ran = 0.0
			if way(b.id, "bound") and not b.fly:   # 껑충껑충
				b.up = maxf(0.0, sin(b.ran * 7.5)) * 0.42
			if (b.id == "fox" or way(b.id, "turn")) and not b.get("looked", false) and dist > 30.0:   # 멈춰서 한 번 돌아본다
				b["looked"] = true
				b.dir = atan2(to.x, to.z)
				_state(b, "alert", 1.3)
				return
			if b.fly and way(b.id, "foot"):   # 달리다가 급하면 낮게 푸드덕
				var low_flight := maxf(0.0, sin(b.ran * 2.2) - 0.55) * 2.2 if dist < 22.0 else 0.0
				b.up = move_toward(float(b.up), low_flight, d * 2.6)
			elif b.fly and way(b.id, "short") and b.ran > 3.2:   # 짧게 날고 풀숲에 내려앉는다
				b.up = maxf(0.0, b.up - d * 2.6)
				if b.up <= 0.0 and dist > 14.0:
					_state(b, "graze", randf_range(3.0, 6.0))
					return
			elif b.fly:
				var lift := 2.0 if way(b.id, "burst") and b.ran < 0.8 else (0.45 if way(b.id, "skim") and b.ran < 2.4 else 1.0)
				b.up += lift * float(b.sp.get("climb", 6.0) if b.sp.get("climb") != null else 6.0) * M * d
			if dist > 78.0 or absf(n.position.x) > 84.0 or n.position.z < -146.0 or n.position.z > 28.0:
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
	if b.st in ["graze", "walk", "alert"] and not b.fly: b.up = maxf(0.0, b.up - d * 3.0)
	n.position += Vector3(sin(b.dir), 0, cos(b.dir)) * speed * d
	n.position.y = ex.ground(n.position.x, n.position.z) + b.up
	n.rotation.y = lerp_angle(n.rotation.y, b.dir, clampf(d * 7.0, 0, 1))


## 종마다 다른 버릇(오너 2026-12-27 18:28). 빠르기·체력·보상은 원판 숫자 그대로, 움직이는 길만 다르다.
##  zig 갈지자 · bound 껑충 · herd 떼로 · tire 오래 못 뛴다(초) · hide 달아나다 숨는다 · low 몸을 낮춰 다가온다 · circle 둘레를 돈다 · over 지나쳐 돌아선다 · short 짧게 날고 내려앉는다 · burst 바로 솟구친다 · skim 낮게 뜬다 · foot 날지 않고 뛴다 · turn 달아나다 뒤돌아본다
const WAY := {"deer": ["bound", "herd", "turn"], "reindeer": ["herd"], "moose": ["turn"], "fox": ["zig"], "cheetah": ["tire"], "ostrich": ["zig", "tire"],
	"bear": [], "boar": ["over"], "bison": ["herd", "over"], "buffalo": ["herd", "over"], "wolf": ["circle"], "hyena": ["circle"], "lion": ["low"], "tiger": ["low"], "leopard": ["low"], "jaguar": ["low"],
	"pheasant": ["burst"], "quail": ["short", "herd"], "guineafowl": ["foot", "herd", "zig"], "peafowl": ["foot"], "turkey": ["foot"], "goose": ["skim", "herd"], "duck": ["skim"], "wildduck": ["burst", "herd"], "pigeon": ["burst", "herd"], "pelican": ["skim"], "flamingo": ["skim", "herd"], "cflamingo": ["skim", "herd"], "seaeagle": ["burst"], "macaw": ["zig"], "toucan": ["short"]}
static func way(id: String, w: String) -> bool: return w in WAY.get(id, [])


func _run(b: Dictionary) -> void:
	b["ran"] = 0.0
	var away: Vector3 = b.n.position - cam.position
	b.dir = atan2(away.x, away.z) + randf_range(-0.7, 0.7)
	_state(b, "flee")
	for o in beasts:   # 무리는 한 마리가 뛰면 같은 쪽으로 함께 뛴다
		if o != b and o.id == b.id and (way(b.id, "herd") or randf() < 0.5) and o.st in ["graze", "walk", "alert"] and (o.n.position - b.n.position).length() < 22.0:
			_state(o, "flee")
			o.dir = b.dir + randf_range(-0.25, 0.25)


# ---------- 쏘기 ----------
func _sway() -> Vector2:
	var k := 26.0 if not aiming else (lerpf(20.0, 3.0, clampf(hold / 0.9, 0, 1)) + (0.0 if arm == "crossbow" else maxf(0.0, hold - (3.2 if arm == "bow" else 2.4)) * 9.0))   # 석궁은 오래 겨눠도 떨리지 않는다
	return Vector2(sin(t * 1.9) + 0.4 * sin(t * 4.7), cos(t * 1.5) + 0.4 * cos(t * 5.1)) * k * (1.0 + creep)


func _fire() -> void:
	if load_t > 0.0 or over or not kcam.is_empty():
		return
	load_t = float(ARM[arm].load)
	fired += 1
	flash = 1.0 if arm == "gun" else 0.0
	shake = 0.55 if arm == "gun" else 0.12
	var at := (ptr + _sway()) * Vector2(vp.size) / size
	var o := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var hit := {}
	if arm == "gun":
		smoke.restart()
		Sfx.play("shot")
		ex.wild.startle(cam.global_position + Vector3(0, 0, -22))
		ex.wild.blast(cam.global_position - cam.global_basis.z * 3.0)
		get_tree().create_timer(0.9).timeout.connect(func(): if not over: Sfx.play("reload", -4.0))
		hit = _aimed(o, dir)
	else:
		Sfx.play("whoosh", -5.0, 1.5 if arm == "bow" else 1.2)
		if arm == "crossbow":
			Sfx.play("lever", -4.0, 1.2)
			get_tree().create_timer(1.6).timeout.connect(func(): if not over: Sfx.play("lever", -8.0, 0.8))
		_loose(o, dir)
	for b in beasts:   # 쏘는 소리에 놀람: 활은 바로 곁만, 총은 멀리까지
		if (hit.is_empty() or b != hit.b) and b.st in ["graze", "walk", "alert"] and (b.n.position - cam.position).length() < float(ARM[arm].noise):
			if str(b.sp.act) == "charge" and randf() < 0.6: _state(b, "threat", 1.3)
			else: _run(b)
	if arm != "gun": return
	if hit.is_empty():
		_say(L.t("HV_MISS"))
		return
	_hit(hit.b, hit.head)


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
		if not coach.active(): left -= d   # 배우는 동안은 시간이 멈춘다
		load_t = maxf(0.0, load_t - d)
		hold = hold + d if aiming else 0.0
		_move(d)
		_tick_dog(d)
		_bow_tick()
		_fly(d)
		for b in beasts:
			if b.st != "gone" and not (coach.active() and b.st in ["alert", "threat", "charge"]):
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
	pad.visible = kcam.is_empty()
	hud.queue_redraw()
	if ex and ex.wild:   # 나와 짐승이 풀을 헤친다
		ex.wild.part(0, cam.global_position, 1.4, 0.9)
		for i in mini(6, beasts.size()):
			if is_instance_valid(beasts[i].n):
				ex.wild.part(i + 1, beasts[i].n.global_position, maxf(0.8, float(beasts[i].len) * 0.8), 0.9)


## 입양한 실제 동료가 곁에서 냄새를 맡는다. 사냥감 추가·피해·보상·저장은 건드리지 않는다.
func _open_dog(nar: bool) -> void:
	if GameState.saga.get("pet", {}).is_empty() or not Beast.has("dog"): return
	dog = load("res://scripts/puppy_view.gd").make(ex, 5 if nar else 10)
	dog.body.ground = ex.ground
	dog.body.mood = "happy"
	dog.position = Vector3(px - 1.6, ex.ground(px - 1.6, z - 2.2), z - 2.2)
	dog.rotation.y = PI


static func scent_direction(dir: Vector2, angle: float) -> String:
	var front := dir.dot(Vector2(-sin(angle), -cos(angle)))
	var side := dir.dot(Vector2(cos(angle), -sin(angle)))
	if front > 0.707: return "FRONT"
	if front < -0.707: return "BACK"
	return "RIGHT" if side > 0.0 else "LEFT"


func _scent() -> Vector2:
	var best := 32.0
	var found := Vector2.ZERO
	for b in beasts:
		if b.st not in ["graze", "walk", "alert"] or not is_instance_valid(b.n): continue
		var at: Vector3 = b.n.position
		var to := Vector2(at.x - px, at.z - z)
		# 공중의 새·죽은 짐승·맹수 공격은 땅의 흔적으로 거짓 안내하지 않는다.
		if float(b.get("up", 0.0)) > 1.0 or to.length() < 5.0 or to.length() >= best: continue
		best = to.length()
		found = to.normalized()
	return found


func _tick_dog(d: float) -> void:
	if not is_instance_valid(dog): return
	var me := Vector2(px, z)
	var front := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(cos(yaw), -sin(yaw))
	if t >= dog_next_hint and not aiming and not coach.active() and msg_t <= 0.0 and vel.length() < 1.7:
		dog_next_hint = t + 8.0
		var scent := _scent()
		if scent != Vector2.ZERO:
			dog_dir = scent
			dog_hint_end = t + 3.4
			dog_sniff_pending = true
			_say(L.t("HV_DOG_" + scent_direction(scent, yaw)))
			if Sfx.streams.has("dog_bark"): Sfx.play("dog_bark", -12.0)
	var tracking := t < dog_hint_end and not aiming
	var target := me + (dog_dir * 3.1 - side * 1.2 if tracking else front * (1.6 if aiming else 2.4) - side * 1.9)
	target.x = clampf(target.x, -FAR, FAR)
	target.y = clampf(target.y, DEEP, 18.0)
	var from := Vector2(dog.position.x, dog.position.z)
	var to := target - from
	if not tracking: dog_sniff_pending = false
	# 따라가야 할 땐 냄새 맡기 동작을 자연스럽게 걷기로 이어 준다.
	if dog.busy() and to.length() <= 1.1: return
	dog_speed = move_toward(dog_speed, clampf(to.length() * 1.6, 0.0, 5.2) if to.length() > 0.45 else 0.0, d * 6.0)
	if dog_speed > 0.12 and to.length() > 0.30:
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(to.x, to.y), 1.0 - exp(-6.0 * d))
		var step := to.limit_length(dog_speed * d * (0.70 if ex.stream_depth(from.x, from.y) > 0.08 else 1.0))
		var pos := from + step
		dog.position = Vector3(pos.x, ex.ground(pos.x, pos.y), pos.y)
		dog.move(step.length() / maxf(d, 0.001))
	elif tracking and dog_sniff_pending:
		dog_sniff_pending = false
		dog.rotation.y = lerp_angle(dog.rotation.y, atan2(dog_dir.x, dog_dir.y), 1.0 - exp(-6.0 * d))
		dog.play("sniff", 0.28)
	elif not dog.busy():
		dog.move(0.0)
	dog.gaze = Vector3(me.x + dog_dir.x * 5.0, dog.position.y + 0.45, me.y + dog_dir.y * 5.0) if tracking else Vector3(px, dog.position.y + 1.2, z)


func _move(d: float) -> void:
	var vs := size
	if pad.dev == "mouse":
		var e := (ptr / vs - Vector2(0.5, 0.5)) * 2.0
		var pan := Vector2(signf(e.x) * maxf(0.0, absf(e.x) - 0.45), signf(e.y) * maxf(0.0, absf(e.y) - 0.55)) * (0.5 if aiming else 1.4)
		yaw -= pan.x * d * 1.5
		pitch -= pan.y * d * 1.1
		pad.look = Vector2.ZERO
	else:   # 조준점은 가운데, 끌거나 오른쪽 스틱으로 고개를 돌린다
		ptr = ptr.lerp(vs * Vector2(0.5, 0.46), 1.0 - exp(-12.0 * d))
		var l := pad.take_look() * (0.45 if aiming else 1.0) / vs.y * 2.4
		yaw -= l.x
		pitch -= l.y * 0.8
	yaw = wrapf(yaw, -PI, PI)
	pitch = clampf(pitch, -0.35, 0.42)
	# 걷기: 숙이면 느리지만 발소리가 작다. 겨누는 동안은 거의 선다
	var mv := pad.move
	if Input.is_action_pressed("throttle_up"): mv.y = maxf(mv.y, 1.0)
	var low: bool = pad.held("crouch")
	var top := (1.5 if low else 3.6) * (0.25 if aiming else 1.0)
	# 실제 물 깊이에 맞춰 발걸음만 무거워진다. 강제 벽·순간이동 없음.
	top *= lerpf(1.0, 0.64, smoothstep(0.04, 0.34, ex.stream_depth(px, z)))
	var want := (Vector2(-sin(yaw), -cos(yaw)) * mv.y + Vector2(cos(yaw), -sin(yaw)) * mv.x).limit_length(1.0) * top
	if t - dodge_at < DODGE.invuln: want = dodge_dir * 9.0
	vel = vel.lerp(want, 1.0 - exp(-13.0 * d))
	var was := Vector2(px, z)
	px = clampf(px + vel.x * d, -FAR, FAR)
	z = clampf(z + vel.y * d, DEEP, 18.0)
	walked += was.distance_to(Vector2(px, z))
	creep = move_toward(creep, clampf(vel.length() / 3.6, 0.0, 1.0) * (0.45 if low else 1.0), d * 5.0)
	stoop = lerpf(stoop, 0.55 if low else 0.0, 1.0 - exp(-7.0 * d))
	var b0 := bob
	bob += vel.length() * d * 2.6
	if floori(bob / PI) != floori(b0 / PI) and was.distance_to(Vector2(px, z)) > 0.01:
		var wet: bool = ex.stream_depth(px, z) > 0.08
		Sfx.play("splash" if wet else "rustle", (-22.0 if low else -11.0), randf_range(0.8, 1.15))
	var x := px
	var y: float = maxf(ex.ground(x, z), ex.ground(x, z - 1.0))
	# 급한 둑에서도 눈높이는 부드럽게 연결하되 지면 속으로 내려가지 않는다.
	foot_y = y if is_inf(foot_y) else clampf(lerpf(foot_y, y, 1.0 - exp(-12.0 * d)), y - 0.12, y + 0.20)
	cam.position = Vector3(x, foot_y + 1.58 - stoop + sin(bob) * 0.035 * creep, z)
	cam.rotation = Vector3(pitch + flash * 0.03 + randf_range(-1, 1) * shake * 0.012, yaw + randf_range(-1, 1) * shake * 0.012, sin(t * 0.8) * 0.004)
	cam.fov = lerpf(cam.fov, 34.0 if aiming else 62.0, clampf(d * 7.0, 0, 1))
	gun.visible = true
	var g := cam.project_ray_normal(ptr * Vector2(vp.size) / vs)
	gun.position = Vector3(0.20 if not aiming else 0.09, -0.21 if not aiming else -0.13, -0.45 + flash * 0.10)
	gun.look_at(gun.global_position + g, Vector3.UP)
	if rig:
		rig.position = rig.position.lerp(Vector3.ZERO if aiming else Vector3(0.04, -0.13, 0.05), 1.0 - exp(-9.0 * d))
		rig.look_at(rig.global_position + g, Vector3.UP)
	if load_t > 0.0 and load_t < float(ARM[arm].load) - 0.25:
		gun.position.y -= 0.16 * sin(clampf(load_t / float(ARM[arm].load), 0, 1) * PI)
		gun.rotation.x += 0.5 * sin(clampf(load_t / float(ARM[arm].load), 0, 1) * PI)


## 탄환을 따라 날아가 쓰러지는 순간을 천천히 돈다
func _kill_cam(d: float) -> void:
	kcam.t += d
	var b: Dictionary = kcam.b
	var n: Node3D = b.n
	_think(b, d * (0.22 if kcam.t < 0.9 else 0.5))   # 맞는 순간은 아주 느리게
	gun.visible = false
	if rig: rig.visible = false
	var c := n.position + Vector3(0, b.h * 0.5, 0)
	var r: float = maxf(2.4, float(b.len) * 1.5)
	var a: float = atan2(kcam.from.x - c.x, kcam.from.z - c.z) + kcam.a + maxf(0.0, kcam.t - 0.45) * 0.55
	var orbit := c + Vector3(sin(a) * r, b.h * 0.35 + 0.4, cos(a) * r)
	orbit.y = maxf(orbit.y, ex.ground(orbit.x, orbit.z) + 0.5)
	var u := smoothstep(0.0, 0.45, kcam.t)
	cam.position = (kcam.from as Vector3).lerp(orbit, u)
	cam.look_at(c)
	cam.fov = lerpf(34.0, 48.0, u)
	if kcam.t > 3.6:
		if b.beast: b.beast.pace = 1.0
		if b.ap:
			b.ap.speed_scale = 1.0
		kcam = {}
		if rig: rig.visible = true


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
			hud.draw_arc(p, r + 6, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - load_t / float(ARM[arm].load)), 32, Color(1, 0.8, 0.4, 0.9), 3.0, true)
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
	if pad.dev == "touch":   # 손가락은 조작판이 맡는다
		accept_event()
		return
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
	pad.visible = false
	coach.visible = false
	var out: Dictionary = GameState.Life.hunt_finish(run, kills, spent) if not run.get("lesson", false) else {"n": kills.size(), "goods": {}, "food": 0, "lost": 0}
	var lines: Array = []
	for k in kills:
		lines.append(str(GameState.Life.data().species[k.id].name) + (" ★ " + L.t("HV_HEAD") if k.head else ""))
	var stars: Array = []
	for k in kills:   # 같은 짐승은 한 번만, 급소를 맞힌 것을 앞세운다
		var nm := str(GameState.Life.data().species[k.id].name)
		if stars.any(func(q): return q.name == nm): continue
		var id := str(k.id)
		stars.append({"name": nm, "sub": L.t("HV_HEAD") if k.head else "", "n": kills.filter(func(q): return q.id == k.id).size(), "node": func() -> Node3D: return _trophy(id)})
	load("res://scripts/catch_result.gd").show_on(self, L.t("HV_RESULT", {"n": out.n}) if out.n > 0 else L.t("HV_NONE"), lines, out, func(): finished.emit(out); queue_free(), stars)


## 성공 장면에 세울 짐승 한 마리
static func _trophy(id: String) -> Node3D:
	if Beast.has(id):
		var b := Beast.new()
		b.ready.connect(func(): b.build(id), CONNECT_ONE_SHOT)
		return b
	return (load("res://assets/animals/%s.glb" % id) as PackedScene).instantiate()
