extends Control
## 조업 갑판: 움직이는 물고기 떼를 보고 앞질러 그물을 던진다 → 떨어진 곳이 떼 한가운데면 완벽 → 밧줄을 당겼다 놓았다 하며 힘을 맞춰 끌어올린다.
## 떼 6무리·80초·보상은 원판(Life.fish_finish) 그대로. 서툴게 끌면 절반만 남는다.
signal finished(result: Dictionary)

const Net = preload("res://scripts/net_cloth.gd")
const FishObservation = preload("res://scripts/fish_observation.gd")
const NetFeedback = preload("res://scripts/net_haul_feedback.gd")
const NetDial = preload("res://scripts/net_control_visual.gd")
const MODEL := {"청어": "zoo_herring_original", "정어리": "zoo_sardine_original", "대구": "zoo_cod_original", "고등어": "zoo_mackerel_original", "연어": "zoo_salmon_original", "참치": "zoo_tuna_original", "가다랑어": "zoo_skipjack_original", "만새기": "zoo_mahi_original", "도미": "zoo_seabream_original", "농어": "zoo_seabass_original", "조기": "zoo_croaker_original"}
const HAUL := 3.3
const Pad = preload("res://scripts/play_pad.gd")
const Coach = preload("res://scripts/coach.gd")
const SkillVfx = preload("res://scripts/skill_vfx.gd")
const VfxQuality = preload("res://scripts/quiet.gd")
var pad: Pad
var coach: Coach
var casts := 0
## 작살(오너 2026-12-27 19:02): 몸길이 1.1 넘는 큰 물고기 떼에만. 한 마리를 꿰어 줄다리기로 끌어온다. 세는 법은 그물과 같다(원판 규칙)
var spear := false
var told_big := false
var prog := 0.0
var idle_t := 0.0
var dart: Node3D           # 날아가는·꽂힌 작살
var spear_mount: Node3D
var spear_launch: Marker3D
var dart_t := 0.0
var dart_a := Vector3.ZERO
var dart_visual_a := Vector3.ZERO
var dart_b := Vector3.ZERO
var line: MeshInstance3D
var dart_tip := Vector3.ZERO
var dart_tail := Vector3.ZERO
var hooked: Node3D
var spear_blend := 0.0
var spear_focus := Vector3.INF
var chase_last_pos := Vector3.INF
var chase_travel := 0.0
var chase_target: Dictionary = {}
var chase_reduced := false
var pulled := 0.0

## 어종마다 다른 떼(오너 2026-12-27 18:28). 잡히는 수와 보상은 원판 그대로, 그림자의 크기·수·깊이·빠르기·버릇만 다르다.
##  [몸길이, 그림자 배수, 떼 너비, 빠르기, 물속 깊이(옅음), 꺾는 정도, 튀어오름, 물낯 빛]
const WAY := {"정어리": [0.55, 9, 1.25, 2.6, 0.0, 2.0, 0.5, "4d7d96"], "청어": [0.65, 8, 1.3, 2.2, 0.0, 1.5, 0.4, "4d7d96"], "고등어": [0.8, 6, 1.2, 3.6, 0.0, 1.1, 0.5, "2f6f78"], "조기": [0.75, 5, 1.0, 1.7, 0.25, 0.8, 0.15, "8a7a4a"],
	"대구": [1.35, 3, 1.1, 1.2, 0.45, 0.5, 0.0, ""], "도미": [0.95, 4, 0.9, 1.4, 0.2, 0.7, 0.1, "8d4a48"], "농어": [1.15, 3, 1.0, 2.0, 0.1, 0.9, 0.3, ""], "연어": [1.2, 4, 0.8, 3.0, 0.0, 0.35, 1.5, "7d5a5a"],
	"참치": [2.1, 2, 1.5, 4.8, 0.1, 0.25, 0.35, "20405e"], "가다랑어": [1.3, 4, 1.3, 4.4, 0.0, 0.45, 0.6, "20405e"], "만새기": [1.6, 2, 1.0, 3.4, 0.0, 1.0, 0.9, "3f8a5a"]}
static func way(k: String) -> Array: return WAY.get(k, [1.0, 5, 1.0, 2.5, 0.0, 0.9, 0.35, ""])


var run: Dictionary
var main: Node3D
var stage: Node3D
var net: MeshInstance3D
var schools: Array = []
var hauls: Array = []
var left := 80.0
var spent := 0.0
var t := 0.0
var phase := "aim"          # aim · fly · haul · deck
var cur: Dictionary = {}
var quality := 1.0
var ptr := Vector2.ZERO
var pulling := false
var tension := 0.5
var good_t := 0.0
var haul_t := 0.0
var rope_t := 0.0
var bag: Array = []
var jumps: Array = []
var hud: Control
var _stop_button: Button
var _help_button: Button
var _observe_button: Button
var _observe_mode := false
var _observe_day := -1
var _observe_target := -1
var _observe_marker: MeshInstance3D
var _observe_proxy: Node3D
var _observe_watch := 0.0
var _observed: Array = []
var msg := ""
var msg_t := 0.0
var net_result: PanelContainer
var net_result_shield: ColorRect
var _net_result_final := false
var _net_pad_was_visible := false
var _net_coach_was_processing := false
var shown := 0
var missed_hauls := 0
var spear_missed_hauls := 0
var edge_hauls := 0
var tension_hauls := 0
var shake := 0.0


func open(r: Dictionary, start_spear := false) -> void:
	run = r
	spear = start_spear and not bool(r.get("lesson", false))
	_observe_day = GameState.day
	left = float(r.duration)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	main = get_tree().current_scene
	main.cine("fish")
	chase_last_pos = main.ship.position
	var settings := L._load_settings()
	chase_reduced = bool(settings.get("reduced_motion", false)) or bool(settings.get("reduce_motion", false))
	main.cinema.director = _camera
	load("res://scripts/quiet.gd").hush(self, get_tree().root, true)   # 휴대폰에서 끊기지 않게
	stage = Node3D.new()
	main.add_child(stage)
	net = Net.new()
	net.water = _water
	net.visible = false
	stage.add_child(net)
	for i in r.schools.size():
		schools.append({"i": i, "n": int(r.schools[i]), "live": false, "done": false, "p": Vector2.ZERO, "a": randf() * TAU, "v": 0.0, "fish": [], "fear": 0.0, "born": 0.0, "kind": str(r.kinds[i % r.kinds.size()])})
	for i in 3:
		_enter(schools[i])
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var nar := UISkin.small()
	var quit := UISkin.button(L.t("LF_STOP"), "paper", Vector2(110, 52 if nar else 54))
	quit.anchor_left = 1.0
	quit.anchor_right = 1.0
	quit.offset_left = -126
	quit.offset_right = -14
	quit.offset_top = 12
	quit.pressed.connect(_finish)
	add_child(quit)
	_stop_button = quit
	ptr = get_viewport_rect().size * 0.5
	if spear: ptr = size * Vector2(0.5, 0.52)
	_say(L.t("FV_HARPOON_MODE") if spear else str(r.sea))
	pad = Pad.new()
	pad.stick = false
	pad.look_drag = false
	pad.keys = [{"id": "act", "label": "PP_THROW", "icon": "throw", "at": Vector2(170 if nar else 150, 96), "r": 54, "joy": JOY_BUTTON_A, "key": KEY_SPACE}]
	pad.keys.append({"id": "swap", "label": "FT_NET", "icon": "swap", "at": Vector2(298 if nar else 262, 76), "r": 38, "joy": JOY_BUTTON_Y, "key": KEY_Q})
	_net_dial_update()
	pad.down.connect(func(id):
		if is_instance_valid(net_result): return
		if _observe_mode:
			if id == "act": _observe_select(ptr)
			elif id == "swap": _observe_cancel()
			return
		if id == "swap":
			if phase == "aim":
				_clear_net_result()
				spear = not spear
				if spear:
					ptr = size * Vector2(0.5, 0.52)
				elif is_instance_valid(dart):
					dart.visible = false
					line.visible = false
				Sfx.play("wear", -4.0)
				_say(L.t("FV_HARPOON_MODE" if spear else "FV_NET_MODE"))
			else:
				_say(L.t("FT_SWAP_BUSY"))
			return
		pulling = true
		if phase == "aim": _throw())
	pad.up.connect(func(id): if id == "act": pulling = false)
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
	_help_button = ask
	# Optional non-catch mode: existing rectangular paper button, no new circular HUD.
	_observe_button = UISkin.button(L.t("FO_OBSERVE"), "paper", Vector2(154 if nar else 176, 48 if nar else 54))
	_observe_button.anchor_top = 1.0
	_observe_button.anchor_bottom = 1.0
	_observe_button.offset_left = 14
	_observe_button.offset_right = 168 if nar else 190
	_observe_button.offset_top = -62 if nar else -68
	_observe_button.offset_bottom = -14
	_observe_button.pressed.connect(_observe_toggle)
	add_child(_observe_button)
	_observe_button.visible = not run.get("lesson", false)
	if not spear and not Coach.seen("fish") and not OS.get_cmdline_user_args().has("--test-events"): _teach()


## 한 수 배우기: 떼 위에 던지기 → 가라앉기 기다리기 → 눈금 맞춰 당기기
func _teach() -> void:
	if phase == "deck" or is_instance_valid(net_result) or coach.active(): return
	if spear:
		_say(L.t("FT_SPEAR_HINT"))
		return
	var o := {"c": casts, "p": pulled}
	coach.start("fish", [
		{"say": "CF_THROW", "at": _near_school, "done": func(): return casts > o.c},
		{"say": "CF_PULL", "glow": "act", "done": func(): return pulled - o.p > 1.2 or phase == "aim" and casts > o.c and pulled > o.p},
		{"say": "CF_GREEN", "info": true},
		{"say": "CF_BIG", "info": true}], L.t("CO_FISHER"), load("res://scripts/hunt_view.gd")._coach_face("fisher"), pad)


func _near_school() -> Vector2:   # 가장 가까운 물고기 떼의 화면 자리
	var cam: Camera3D = main.cam
	var best := size * Vector2(0.5, 0.55)
	var bd := 1e9
	for s in schools:
		if not s.live or s.done: continue
		var p := _sea(s.p)
		if cam.is_position_behind(p): continue
		var q := cam.unproject_position(p) * size / Vector2(get_viewport().get_visible_rect().size)
		var dd := q.distance_to(size * 0.5)
		if dd < bd and Rect2(Vector2.ZERO, size).grow(-30).has_point(q):
			bd = dd
			best = q
	return best


func _water(x: float, z: float) -> float:
	return float(main._wave_height(Vector2(x, z), Time.get_ticks_msec() / 1000.0).h)

func _hand() -> Vector3:
	# Net stays at its original deck point. Harpoon originates from a
	# stationary cosmetic game mount, never a hand-held throwing pose.
	if spear and is_instance_valid(spear_launch): return spear_launch.global_position
	return main.ship.to_global(Vector3(main.ship_beam * 0.42, main.ship_length * 0.13, -1.0))


func _mount_piece(mesh: Mesh, at: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.rotation = rot
	spear_mount.add_child(m)


func _ensure_spear_mount() -> void:
	if is_instance_valid(spear_mount): return
	spear_mount = Node3D.new()
	spear_mount.name = "DeckHarpoonMount"
	stage.add_child(spear_mount)
	# Decorative low-poly game prop only. It has no collision, real device
	# simulation or mechanical firing mechanism; existing projectile remains.
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("765336")
	wood.roughness = 0.86
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("77796f")
	metal.metallic = 0.35
	metal.roughness = 0.6
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color("9c713e")
	accent.roughness = 0.68
	var base := BoxMesh.new()
	base.size = Vector3(1.25, 0.24, 1.18)
	_mount_piece(base, Vector3(0, 0.12, 0), wood)
	var post := CylinderMesh.new()
	post.top_radius = 0.26
	post.bottom_radius = 0.38
	post.height = 0.68
	_mount_piece(post, Vector3(0, 0.55, 0), metal)
	var cradle := BoxMesh.new()
	cradle.size = Vector3(0.82, 0.28, 1.0)
	_mount_piece(cradle, Vector3(0, 0.94, 0), accent)
	for side in [-1.0, 1.0]:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.23
		disc.bottom_radius = 0.23
		disc.height = 0.14
		_mount_piece(disc, Vector3(side * 0.42, 0.86, 0.18), metal, Vector3(0, 0, PI * 0.5))
	spear_launch = Marker3D.new()
	spear_launch.name = "GameLaunchPoint"
	spear_launch.position = Vector3(0, 1.12, -0.12)
	spear_mount.add_child(spear_launch)


func _place_spear_mount(focus: Vector3) -> void:
	_ensure_spear_mount()
	spear_mount.visible = spear_blend > 0.02 or spear
	# Anchor to the actual ship deck, not camera or player's hand.
	spear_mount.global_position = main.ship.to_global(Vector3(main.ship_beam * 0.32, main.ship_length * 0.13, -main.ship_length * 0.21))
	var aim := Vector3(focus.x, spear_mount.global_position.y, focus.z)
	if aim.distance_to(spear_mount.global_position) > 0.1:
		spear_mount.look_at(aim, Vector3.UP)

## 배 오른쪽 바다를 기준으로 한 자리 → 세계 좌표
func _sea(p: Vector2) -> Vector3:
	var h: float = main.ship_heading
	var right := Vector3(cos(h), 0, -sin(h))
	var fwd := Vector3(-sin(h), 0, -cos(h))
	var w: Vector3 = Vector3(main.ship.position.x, 0, main.ship.position.z) + right * p.x + fwd * p.y
	w.y = _water(w.x, w.z)
	return w


func _camera(d: float) -> void:
	if phase == "deck": return
	var cam: Camera3D = main.cam
	var side := main.ship.to_global(Vector3(main.ship_beam * 0.36, 0, 5.5)) as Vector3
	var eye := Vector3(side.x, main.ship.position.y + main.ship_length * 0.30, side.z)
	var focus := _sea(Vector2(15.0, 0.0))
	if phase in ["fly", "haul"] and not cur.is_empty() and not spear:
		focus = focus.lerp(net.center(), 0.55)
	spear_blend = move_toward(spear_blend, 1.0 if spear else 0.0, d * 3.2)
	if spear_blend > 0.0:
		# Shift over/beside the stationary game deck mount.
		var first_focus := _sea(Vector2(16.0, 0.0))
		if phase == "aim" and not chase_target.is_empty():
			first_focus = first_focus.lerp(_sea(chase_target.p), 0.72)
		if phase == "dart": first_focus = first_focus.lerp(dart_b, 0.62)
		elif phase == "haul" and is_instance_valid(dart):
			first_focus = first_focus.lerp(dart.global_position, 0.42)
		_place_spear_mount(first_focus)
		var origin := spear_launch.global_position
		var ahead := Vector3(first_focus.x - origin.x, 0, first_focus.z - origin.z).normalized()
		var first_eye := origin - ahead * 2.3 + Vector3.UP * 1.0 + ahead.cross(Vector3.UP) * 0.44
		eye = eye.lerp(first_eye, smoothstep(0.0, 1.0, spear_blend))
		if spear_focus == Vector3.INF: spear_focus = focus
		spear_focus = spear_focus.lerp(first_focus, 1.0 - exp(-5.0 * d))
		focus = focus.lerp(spear_focus, smoothstep(0.0, 1.0, spear_blend))
	else:
		spear_focus = Vector3.INF
		if is_instance_valid(spear_mount): spear_mount.visible = false
	eye += Vector3(sin(t * 0.7) * 0.10, sin(t * 0.9) * 0.14, 0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12
	cam.position = cam.position.lerp(eye, clampf(d * (7.0 if spear_blend > 0.0 else 4.0), 0, 1)) if cam.position.distance_to(eye) < 30.0 else eye
	var chase_fx := clampf(main.ship_speed / 4.5, 0.0, 1.0) if spear and not _reduced_chase_motion() else 0.0
	cam.fov = lerpf(cam.fov, lerpf(50.0 if phase == "haul" else 60.0, 58.0 + 7.0 * chase_fx, spear_blend), clampf(d * 3.0, 0, 1))
	cam.look_at(focus)
	if spear and phase == "aim":
		if not is_instance_valid(spear_launch): _place_spear_mount(focus)
		_ensure_dart()
		dart.visible = true
		line.visible = false
		var at := ptr * Vector2(get_viewport().get_visible_rect().size) / size
		var aim := cam.project_ray_origin(at) + cam.project_ray_normal(at) * 12.0
		var origin := spear_launch.global_position
		var forward := (aim - origin).normalized()
		if forward.length_squared() > 0.0:
			# The existing projectile sits on the visible mount before launch.
			_place_dart_tip(origin + forward * 1.15, aim)


## Local game cinematic chase only. The main voyage remains unchanged and
## Cinema._stop restores the pre-fishing ship position and normal camera.
func _reduced_chase_motion() -> bool:
	return chase_reduced


func _large_chase_target() -> Dictionary:
	if not chase_target.is_empty() and chase_target.live and not chase_target.done and float(chase_target.p.y) > 2.0: return chase_target
	var best: Dictionary = {}
	var score := -INF
	for s in schools:
		if not s.live or s.done or float(way(str(s.kind))[0]) < 1.1: continue
		# Existing live school only; prefer one ahead of the vessel.
		var rank := float(way(str(s.kind))[0]) * 2.0 + float(s.p.y) * 0.18 + (3.0 if s.p.y > 2.0 else 0.0)
		if rank > score:
			score = rank
			best = s
	return best


func _chase_tick(d: float) -> void:
	if not is_instance_valid(main) or not is_instance_valid(main.ship): return
	var p: Vector3 = main.ship.position
	var h: float = main.ship_heading
	var forward := Vector3(-sin(h), 0, -cos(h))
	# Preserve world-space fish as the existing cinematic ship moves; then
	# normal school swimming continues in the relative fishing coordinates.
	var moved := maxf(0.0, (p - chase_last_pos).dot(forward)) if chase_last_pos != Vector3.INF else 0.0
	chase_last_pos = p
	if moved > 0.0 and phase == "aim":
		chase_travel += moved
		for school in schools:
			if school.live and not school.done: school.p.y -= moved
	chase_target = _large_chase_target() if spear and phase == "aim" and not _observe_mode else {}
	# Bounded local forward movement; no movement while the actual hit/haul
	# interaction runs, and no navigation or map/economy fields are modified.
	var pursuing := spear and phase == "aim" and not _observe_mode and spear_blend > 0.55 and not chase_target.is_empty() and float(chase_target.p.y) > 2.0 and chase_travel < 100.0
	main.ship_speed = move_toward(main.ship_speed, 4.5 if pursuing else 0.0, d * 3.6)
	if is_instance_valid(main.bow_spray):
		main.bow_spray.visible = spear and main.ship_speed > 1.8 and not _reduced_chase_motion()


func _stop_chase() -> void:
	if is_instance_valid(main):
		main.ship_speed = 0.0
		if is_instance_valid(main.bow_spray): main.bow_spray.visible = false


# ---------- 물고기 떼 ----------
func _enter(s: Dictionary) -> void:
	s.live = true
	s.born = t
	s.p = Vector2(randf_range(11, 25), randf_range(-13, 13))
	var w := way(str(s.kind))
	s.v = float(w[3]) * randf_range(0.85, 1.15)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.02, 0.07, 0.11, 0.66 - 0.55 * float(w[4]))
	if str(w[7]) != "": dark.albedo_color = Color(dark.albedo_color.lerp(Color(str(w[7])), 0.35), dark.albedo_color.a)
	for k in int(s.n) * int(w[1]):
		var m := MeshInstance3D.new()
		var q := SphereMesh.new()
		q.radius = 0.5
		q.height = 1.0
		q.radial_segments = 8
		q.rings = 4
		m.mesh = q
		m.material_override = dark
		m.scale = Vector3(0.26, 0.03 / float(w[0]), randf_range(0.85, 1.12)) * float(w[0])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(m)
		s.fish.append([m, randf() * TAU, randf_range(0.4, 2.3) * float(w[2]), randf_range(0.6, 1.4)])


func _swim(s: Dictionary, d: float) -> void:
	s.fear = maxf(0.0, s.fear - d * 0.35)
	var w0 := way(str(s.kind))
	s.a += (sin(t * 0.6 + s.i * 2.1) * 0.9 + 0.25) * float(w0[5]) * d
	var v: Vector2 = Vector2.from_angle(s.a) * float(s.v) * (1.0 + s.fear * 2.2)
	s.p += v * d
	if s.p.x < 9.0 or s.p.x > 29.0 or absf(s.p.y) > 17.0:   # 어장 가운데로 되돌아옴
		s.a = lerp_angle(s.a, (Vector2(18, 0) - s.p).angle(), clampf(d * 3.0, 0, 1))
	var fade := clampf((t - s.born) * 0.8, 0.0, 1.0)
	for f in s.fish:
		f[1] += d * f[3] * (1.6 + s.fear * 3.0)
		var off: Vector2 = Vector2(cos(f[1]), sin(f[1]) * 0.7) * f[2] * (1.0 + s.fear * 0.7)
		var w := _sea(s.p + off)
		var m: MeshInstance3D = f[0]
		m.position = w + Vector3(0, 0.10, 0)
		if float(w0[3]) >= 2.9:   # 빨리 헤엄치는 종은 떼가 한 방향으로 달린다
			off = Vector2(cos(f[2] * 7.0 + f[3] * 9.0), sin(f[2] * 5.0 + f[3] * 11.0)) * f[2] * (1.0 + s.fear * 0.7) + Vector2.from_angle(s.a) * sin(f[1] * 0.7) * 0.5
			m.position = _sea(s.p + off) + Vector3(0, 0.10, 0)
			m.rotation.y = s.a - PI * 0.5 - main.ship_heading + sin(t * (9.0 + 4.0 / float(w0[0])) + f[1]) * 0.18
		else: m.rotation.y = -(f[1] + PI * 0.5) - main.ship_heading + sin(t * 9.0 / sqrt(float(w0[0])) + f[1]) * 0.25
		m.transparency = 1.0 - fade
	if randf() < d * float(w0[6]):   # 떼가 있는 곳에서 한 마리가 튀어오름
		_leap(_sea(s.p + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))), str(s.kind))


func _model(kind: String, long: float) -> Node3D:
	var p := "res://assets/animals/%s.glb" % str(MODEL.get(kind, "zoo_mackerel"))
	var h := Node3D.new()
	var n: Node3D = (load(p) as PackedScene).instantiate()
	h.add_child(n)
	var bb: AABB = load("res://scripts/hunt_view.gd")._bounds_of(n)
	var k := long / maxf(0.01, maxf(bb.size.z, bb.size.x))
	n.scale = Vector3.ONE * k
	n.position = -bb.get_center() * k
	for a in n.find_children("*", "AnimationPlayer", true, false):
		if not a.get_animation_list().is_empty():
			var original_fish: bool = str(MODEL.get(kind, "")).ends_with("_original") and a.has_animation("Swim_Slow")
			var nm: String = "Swim_Slow" if original_fish else a.get_animation_list()[0]
			a.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
			a.play(nm, -1, 1.0 if original_fish else 2.0)
	return h


func _leap(at: Vector3, kind: String) -> void:
	if jumps.size() > 5:
		return
	var n := _model(kind, clampf(float(way(kind)[0]) * 1.1, 0.75, 1.9))
	stage.add_child(n)
	var a := randf() * TAU
	jumps.append({"n": n, "o": at, "v": Vector3(cos(a) * 2.2, 5.2, sin(a) * 2.2), "t": 0.0, "a": a})
	_splash(at, 0.5)


func _splash(at: Vector3, big: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(14 + 46 * big)
	p.lifetime = 0.9
	p.gravity = Vector3(0, -9.8, 0)
	p.direction = Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = 2.0 * big + 1.0
	p.initial_velocity_max = 6.0 * big + 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 4.4 * big if big > 0.8 else 0.3
	p.emission_ring_inner_radius = 3.4 * big if big > 0.8 else 0.0
	p.emission_ring_height = 0.1
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.22
	p.mesh = main.bow_spray.mesh
	p.color_ramp = main.bow_spray.color_ramp
	p.position = at
	stage.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


# ---------- 던지기·당기기 ----------
## Player watches a projected live school. A temporary exact GLB visualization follows
## its existing marker; it is never a new catchable creature, school or spawn.
func _observe_toggle() -> void:
	if is_instance_valid(net_result): return
	if _observe_mode:
		_observe_cancel()
		return
	if phase != "aim" or coach.active() or not FishObservation.valid_session(run, _observe_day, maxf(0.0, float(run.duration) - left)) or left <= 0.0: return
	_clear_net_result()
	_stop_chase()
	_observe_mode = true
	pulling = false
	_observe_button.text = L.t("FO_CANCEL")
	_say(L.t("FO_AIM"))

func _observe_cancel() -> void:
	_observe_mode = false
	_observe_target = -1
	_observe_marker = null
	_observe_watch = 0.0
	if is_instance_valid(_observe_proxy): _observe_proxy.queue_free()
	_observe_proxy = null
	if is_instance_valid(_observe_button): _observe_button.text = L.t("FO_OBSERVE")

func _observe_select(at: Vector2) -> void:
	if not _observe_mode or phase != "aim" or _observe_target >= 0 or coach.active() or left <= FishObservation.WATCH: return
	var cam: Camera3D = main.cam
	var hit := FishObservation.pick(run, schools, cam, at, size, get_viewport().get_visible_rect().size)
	if hit.is_empty():
		_say(L.t("FO_NO_TARGET"))
		return
	var i := int(hit.i)
	if _observed.any(func(r): return int(r.i) == i):
		_say(L.t("FO_ALREADY"))
		return
	var s: Dictionary = schools[i]
	var kd := str(s.kind)
	var source_id := str(MODEL.get(kd, ""))
	# Only the actual independent model for this school's species is eligible.
	# Never substitute a generic fish model or infer from the available port kinds.
	if source_id == "" or not source_id.ends_with("_original") or not ResourceLoader.exists("res://assets/animals/%s.glb" % source_id):
		_say(L.t("FO_NO_MODEL"))
		return
	var proxy := _model(kd, maxf(0.60, float(way(kd)[0])))
	if proxy.find_children("*", "MeshInstance3D", true, false).is_empty():
		proxy.free()
		_say(L.t("FO_NO_MODEL"))
		return
	_observe_proxy = proxy
	stage.add_child(proxy)
	_observe_target = i
	_observe_marker = hit.marker
	_observe_watch = 0.0
	_observe_proxy.global_position = _observe_marker.global_position + Vector3(0, 0.18, 0)
	_observe_proxy.rotation.y = _observe_marker.rotation.y
	_say(L.t("FO_WATCH"))

func _observe_tick(d: float) -> void:
	if not _observe_mode: return
	if phase != "aim" or coach.active() or left <= 0.0 or not FishObservation.valid_session(run, _observe_day, maxf(0.0, float(run.duration) - left)):
		_observe_cancel()
		return
	if _observe_target < 0: return
	var s: Dictionary = schools[_observe_target]
	var cam: Camera3D = main.cam
	var q: Variant = FishObservation.marker_point(_observe_marker, cam, size, get_viewport().get_visible_rect().size)
	if q == null or not FishObservation.valid_school(run, s) or not is_instance_valid(_observe_proxy):
		_observe_cancel()
		_say(L.t("FO_LOST"))
		return
	_observe_proxy.global_position = _observe_marker.global_position + Vector3(0, 0.18, 0)
	_observe_proxy.rotation.y = _observe_marker.rotation.y
	if not _observe_proxy.is_visible_in_tree() or not cam.is_position_in_frustum(_observe_proxy.global_position):
		_observe_cancel()
		_say(L.t("FO_LOST"))
		return
	_observe_watch += d
	if _observe_watch < FishObservation.WATCH: return
	_observed.append({"i": _observe_target, "kind": str(s.kind), "model": str(MODEL.get(str(s.kind), "")), "watch": _observe_watch, "elapsed": maxf(0.0, float(run.duration) - left), "port": str(run.port), "day": _observe_day})
	var linked: String = load("res://scripts/fish_knowledge.gd").card_for(str(s.kind), GameState.Life.here())
	_observe_cancel()
	_say(L.t("FO_RECORDED" if linked != "" else "FO_UNLINKED"))

func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_observe_button): return
	if (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_X):
		_observe_toggle()
		get_viewport().set_input_as_handled()

func _throw() -> void:
	if _observe_mode or is_instance_valid(net_result): return
	if spear and spear_blend < 0.75:
		_say(L.t("FT_FP_AIM"))
		return
	var cam: Camera3D = main.cam
	var at := ptr * Vector2(get_viewport().get_visible_rect().size) / size
	var o := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	if dir.y > -0.03:
		_say(L.t("FT_AIM_WATER"))
		return
	var p := o + dir * (o.y / -dir.y)
	var from := _hand()
	var flat := Vector3(p.x - from.x, 0, p.z - from.z)
	if flat.length() > 34.0:
		p = from + flat.normalized() * 34.0
	p.y = _water(p.x, p.z)
	_clear_net_result()
	_stop_chase()
	if spear:   # 손가락은 굵고 물고기는 빠르다: 가까운 고기의 앞쪽으로 겨눔을 당겨 준다(오너 2026-12-28 01:12 "작살 안 되고")
		var near: Node3D = null
		var bd := 5.0
		for s in schools:
			if not s.live or s.done: continue
			for f in s.fish:
				var q: float = Vector2(f[0].position.x - p.x, f[0].position.z - p.z).length() - 1.6 * minf(1.5, float(way(str(s.kind))[0]))
				if q < bd:
					bd = q
					near = f[0]
		if near:
			var was: Vector3 = near.get_meta("was", near.position)
			var v: Vector3 = (near.position - was) / maxf(get_process_delta_time(), 0.008)
			var goal := near.position + v.limit_length(4.0) * maxf(6.0, from.distance_to(near.position)) / 24.0
			p = p.lerp(Vector3(goal.x, _water(goal.x, goal.z), goal.z), 0.85 if bd < 2.5 else 0.6)
		_dart(from, p)
		return
	net.throw(from, p)
	phase = "fly"
	casts += 1
	cur = {}
	Sfx.play("whoosh")


func _ensure_dart() -> void:
	if is_instance_valid(dart): return
	dart = Node3D.new()
	stage.add_child(dart)
	var m0: Node3D = (load("res://assets/people/arm_spear.glb") as PackedScene).instantiate()
	for q in m0.find_children("*", "MeshInstance3D", true, false): (q as MeshInstance3D).material_override = load("res://scripts/human.gd").worn(str(q.name), "spear")
	m0.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * 1.25)   # 촉이 -z
	dart.add_child(m0)
	var bb: AABB = load("res://scripts/hunt_view.gd")._bounds_of(dart)
	dart_tip = Vector3(bb.get_center().x, bb.get_center().y, bb.position.z)
	dart_tail = Vector3(bb.get_center().x, bb.get_center().y, bb.end.z)
	line = MeshInstance3D.new()
	line.mesh = ImmediateMesh.new()
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.72, 0.62, 0.42)
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = lm
	stage.add_child(line)
	dart.visible = false
	line.visible = false


## 실제 모델의 촉 위치를 화면의 도착점에 일치시킨다(게임 장식).
func _place_dart_tip(at: Vector3, ahead: Vector3) -> void:
	dart.global_position = at
	if at.distance_to(ahead) > 0.01:
		var dir := (ahead - at).normalized()
		dart.look_at(ahead, Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.995 else Vector3.UP)
	dart.global_position = at - dart.global_basis * dart_tip


func _dart_rope_point() -> Vector3:
	return dart.to_global(dart_tail)


func _dart(from: Vector3, p: Vector3) -> void:
	var visual_start := dart.to_global(dart_tip) if is_instance_valid(dart) and dart.visible else from + Vector3(0, 0.6, 0)
	_ensure_dart()
	dart.visible = true
	line.visible = true
	dart_a = from + Vector3(0, 0.6, 0)  # 기존 도착 타이밍은 그대로
	dart_visual_a = visual_start
	dart_b = p
	dart_t = 0.0
	phase = "dart"
	casts += 1
	cur = {}
	hooked = null
	_place_dart_tip(dart_visual_a, dart_b)
	_say(L.t("FT_FP_FLY"))
	Sfx.play("whoosh", 0.0, 1.35)


func _rope(a: Vector3, b: Vector3, slack: float) -> void:   # 작살 밧줄
	var im: ImmediateMesh = line.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side := (b - a).cross(Vector3.UP).normalized() * 0.022
	for i in 17:
		var u := i / 16.0
		var q := a.lerp(b, u) - Vector3(0, sin(u * PI) * slack, 0)
		if i < 16: q.y = maxf(q.y, _water(q.x, q.z) + 0.02)
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(q - side)
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(q + side)
	im.surface_end()


func _dart_fly(d: float) -> void:
	var far := dart_a.distance_to(dart_b)
	dart_t = minf(1.0, dart_t + d * 24.0 / maxf(6.0, far))
	var at := dart_visual_a.lerp(dart_b, dart_t) + Vector3(0, sin(dart_t * PI) * far * 0.07, 0)
	var ahead := dart_visual_a.lerp(dart_b, minf(1.0, dart_t + 0.05)) + Vector3(0, sin(minf(1.0, dart_t + 0.05) * PI) * far * 0.07 - 0.02, 0)
	_place_dart_tip(at, ahead)
	_rope(_hand(), _dart_rope_point(), 0.4)
	if dart_t < 1.0: return
	_splash(dart_b, 0.7)
	Sfx.play("splash", -2.0, 1.2)
	shake = 0.25
	var best := {}
	var bd := 99.0
	for s in schools:
		if not s.live or s.done: continue
		for f in s.fish:
			var dd := Vector2(f[0].position.x - dart_b.x, f[0].position.z - dart_b.z).length()
			if dd < bd:
				bd = dd
				best = s
		var w := _sea(s.p)
		if Vector2(w.x - dart_b.x, w.z - dart_b.z).length() < 8.0: s.fear = 1.0
	var ln: float = way(str(best.get("kind", "")))[0] if not best.is_empty() else 1.0
	if bd > 0.85 + ln * 0.60:
		_say(L.t("FV_HARPOON_MISS"))
	else:
		cur = best
		cur.done = true
		quality = 1.0 if ln >= 1.1 and bd < 0.45 + ln * 0.35 else 0.5   # 작은 고기는 작살로 절반만 건진다
		# Real in-game impact event only: existing splash, brief camera cue,
		# dry feedback sound; no blood or invented hit/reward.
		_splash(dart_b, 0.95)
		Sfx.play("stamp", -4.0)
		if not _reduced_chase_motion(): shake = maxf(shake, 0.38)
		_say(L.t("FV_HARPOON_HIT", {"name": NetFeedback.species(str(cur.kind))}))
		for f in cur.fish: (f[0] as Node3D).queue_free()
		cur.fish = []
		for k in int(cur.n):
			var n := _model(str(cur.kind), clampf(ln * 1.1, 1.0, 2.1))
			stage.add_child(n)
			bag.append([n, randf() * TAU, randf_range(0.5, 1.5)])
			n.visible = k == 0   # 한 마리의 줄다리기만 보여 준다. 기존 어획 판정은 그대로.
			if k == 0:
				hooked = n
				n.global_position = dart_b - Vector3(0, 0.16, 0)
				_place_dart_tip(n.to_global(Vector3(0, 0.06, 0)), n.global_position + (n.global_position - _hand()).normalized())
	phase = "haul"
	haul_t = 0.0
	prog = 0.0
	good_t = 0.0
	tension = 0.5


func _land() -> void:
	_splash(net.target, 1.0)
	Sfx.play("splash")
	shake = 0.4
	var best := {}
	var bd := 99.0
	for s in schools:
		if s.live and not s.done:
			var w := _sea(s.p)
			var d := Vector2(w.x - net.target.x, w.z - net.target.z).length()
			if d < bd:
				bd = d
				best = s
			if d < 11.0:
				s.fear = 1.0
	if bd > 5.6:
		_say(L.t("FV_MISS"))
		cur = {}
	else:
		cur = best
		cur.done = true
		cur.fear = 0.0
		quality = 1.0 if bd < 2.5 else 0.5
		_say(L.t("FV_PERFECT" if quality == 1.0 else "FV_EDGE"))
		for f in cur.fish:
			(f[0] as Node3D).queue_free()
		cur.fish = []
		for k in int(cur.n):
			var n := _model(str(cur.kind), clampf(float(way(str(cur.kind))[0]) * 1.1, 0.8, 1.9))
			stage.add_child(n)
			bag.append([n, randf() * TAU, randf_range(0.5, 1.5)])
	phase = "haul"
	haul_t = 0.0
	prog = 0.0
	good_t = 0.0
	tension = 0.5


func _haul(d: float) -> void:
	haul_t += d
	var empty := cur.is_empty()
	# 물고기는 끌어내리고, 누르면 올라간다. 초록 칸에 오래 둘수록 온전히 남는다.
	var heavy := 0.0 if empty else 0.30 + 0.10 * float(cur.n)
	tension = clampf(tension + ((0.95 if pulling else 0.0) - 0.42 - heavy * 0.25 * sin(t * 3.1 + sin(t * 1.3) * 2.0)) * d, 0.0, 1.0)
	var ok := absf(tension - _zone()) < 0.17
	if ok or empty:
		good_t += d
	# 그물은 초록 칸에서 자동 회수한다. 빈 그물과 작살은 기존 방식 유지.
	if empty:
		prog += d / 1.4
	elif spear:
		prog += d / HAUL * (1.35 if pulling and ok else (0.75 if pulling else (0.55 if ok else 0.12)))
	elif ok:
		prog += d / HAUL * 1.35
	net.pull = clampf(prog, 0.0, 1.0)
	idle_t = 0.0 if pulling or empty or ok else idle_t + d
	if idle_t > 1.1 and msg_t <= 0.0:
		_say(L.t("FV_HOLD"))
		idle_t = 0.0
	pad.glow = "act" if not empty and tension < _zone() - 0.10 else ""
	rope_t -= d
	if rope_t <= 0.0 and (pulling if spear else ok and not empty):
		Sfx.play("rope", -8.0, 0.9 + tension * 0.3)
		rope_t = 0.28
	var c: Vector3 = Vector3.ZERO if spear else net.center() - Vector3(0, 0.6, 0)
	if spear:   # 걸린 한 마리에는 작살이 붙고, 줄이 팽팽해지며 물고기가 버틴다.
		var hw := _hand()
		c = dart_b.lerp(Vector3(hw.x, 0, hw.z), net.pull * 0.9)
		var sd := (dart_b - hw).cross(Vector3.UP).normalized()
		c += sd * sin(t * 1.9) * 2.4 * (1.0 - net.pull) * (0.0 if empty else 1.0)
		c.y = _water(c.x, c.z) - 0.25
		if empty or not is_instance_valid(hooked):
			var at := c + Vector3(0, 0.45, 0)
			_place_dart_tip(at, c + (c - hw).normalized() * 2.0 - Vector3(0, 0.9, 0))
			_rope(hw, _dart_rope_point(), lerpf(1.2, 0.05, tension))
	for b in bag:   # 자루 안에서 파닥파닥
		b[1] += d * 9.0 * b[2]
		var n: Node3D = b[0]
		if spear and n == hooked:
			n.global_position = c + Vector3(0, 0.25 + sin(b[1]) * 0.09, 0)
			n.rotation = Vector3(sin(b[1] * 1.7) * 0.22, atan2(c.x - _hand().x, c.z - _hand().z) + sin(b[1]) * 0.38, cos(b[1] * 2.1) * 0.20)
			var hit := n.to_global(Vector3(0, 0.06, 0))
			_place_dart_tip(hit, hit + (c - _hand()).normalized() * 2.0 - Vector3(0, 0.8, 0))
			_rope(_hand(), _dart_rope_point(), lerpf(1.2, 0.05, tension))
			var lm: StandardMaterial3D = line.material_override
			lm.albedo_color = Color("d9b67a").lerp(Color("e39a63"), smoothstep(0.75, 1.0, tension))
		else:
			n.position = c + Vector3(cos(b[1] * 0.4) * 0.8, sin(b[1]) * 0.35, sin(b[1] * 0.5) * 0.8)
			n.rotation = Vector3(sin(b[1] * 1.7) * 0.6, b[1] * 0.3, cos(b[1] * 2.1) * 0.8)
	if net.pull > 0.5 and randf() < d * 9.0:
		_splash(Vector3(c.x, _water(c.x, c.z), c.z), 0.25)   # 물이 뚝뚝
	if net.pull < 1.0:
		return
	for b in bag:
		(b[0] as Node3D).queue_free()
	bag.clear()
	hooked = null
	net.phase = "idle"
	net.visible = false
	if dart:
		dart.visible = false
		line.visible = false
	phase = "aim"
	if empty:
		missed_hauls += 1
		if spear: spear_missed_hauls += 1
		_show_net_result("miss", "", 0, "")
		return
	var partial_reason := ""
	if quality == 1.0 and good_t / haul_t < 0.55:
		quality = 0.5
		tension_hauls += 1
		partial_reason = "FV_NET_LOOSE"
		if spear: _say(L.t("FV_TORN"))
	elif quality < 1.0:
		edge_hauls += 1
		partial_reason = "FV_HARPOON_EDGE" if spear else "FV_NET_EDGE"
	hauls.append({"i": int(cur.i), "q": quality})
	var landed := maxi(1, int(floor(int(cur.n) * quality + 0.5)))
	shown += landed
	_show_net_result("full" if quality == 1.0 else "partial", str(cur.kind), landed, partial_reason)
	# Only a genuinely recorded net haul, and let the existing final deck reveal stand alone.
	if not spear and hauls.size() < schools.size():
		var fx_settings := L._load_settings()
		var reduced := bool(fx_settings.get("reduced_motion", false)) or bool(fx_settings.get("reduce_motion", false))
		SkillVfx.spawn(stage, Vector3(c.x, _water(c.x, c.z) + 0.05, c.z), "net_haul_success", quality, UISkin.small(), VfxQuality.gfx(), reduced, hash(str(cur.i) + ":net"))
	Sfx.play("flop")
	shake = 0.25
	cur = {}
	for s in schools:
		if not s.live:
			_enter(s)
			break
	# The last real haul must be acknowledged just like every earlier haul.
	# The existing single settlement is invoked only from the result action.

func _zone() -> float:
	return 0.5 + 0.16 * sin(t * 1.1)

func _net_dial_update() -> void:
	if not is_instance_valid(pad) or pad.keys.is_empty(): return
	if spear or _observe_mode or not phase in ["aim", "fly", "haul"]:
		pad.keys[0].erase("net_dial")
		return
	var fly: float = 1.0 if net.phase == "sink" else float(net.t) / 0.9
	pad.keys[0]["net_dial"] = NetDial.state(phase, prog, tension, _zone(), fly, not cur.is_empty(), t, chase_reduced)


func _process(d: float) -> void:
	# This is a reading pause, not gameplay time. No timer, catch, or progress
	# advances while the result is waiting for an explicit decision.
	if is_instance_valid(net_result): return
	d = minf(d, 0.05)
	t += d
	msg_t -= d
	shake = maxf(0.0, shake - d * 1.5)
	if phase == "deck":
		return
	_chase_tick(d)
	if not coach.active(): left -= d   # 배우는 동안은 시간이 멈춘다
	spent += d
	if phase == "haul" and (pulling if spear else absf(tension - _zone()) < 0.17): pulled += d
	pad.keys[0].label = "FO_SELECT" if _observe_mode else ("PP_PULL" if phase == "haul" else ("FT_FP_FIRE" if spear else "PP_THROW"))
	pad.keys[0].icon = "observe" if _observe_mode else ("pull" if phase == "haul" else ("harpoon" if spear else "throw"))
	pad.keys[0].plate = _observe_mode
	pad.keys[1].label = "FO_CANCEL" if _observe_mode else ("FT_TO_NET" if spear else "FT_TO_SPEAR")   # 누르면 무엇이 되는지를 적는다
	pad.keys[1].icon = "throw" if spear else "harpoon"
	if phase == "aim" and not coach.active() and not _observe_mode:   # 큰 물고기가 오면 작살 단추가 빛난다(오너 22:35 "작살은?")
		var big: bool = schools.any(func(q): return q.live and not q.done and float(way(str(q.kind))[0]) >= 1.1)
		if big and not spear and not told_big:
			told_big = true
			_say(L.t("FT_BIG"))
		pad.glow = "swap" if big and not spear else ""
	if pad.move.length() > 0.05: ptr = (ptr + pad.move * Vector2(1, -1) * size.y * 0.75 * d).clamp(Vector2(20, size.y * 0.2), size - Vector2(20, 20))   # 패드·글쇠로 겨누기
	net.hand = _hand()
	for s in schools:
		for f in s.fish: if is_instance_valid(f[0]): f[0].set_meta("was", f[0].position)
		if s.live and not s.done:
			_swim(s, d)
	_observe_tick(d)
	_observe_button.disabled = phase != "aim" or coach.active() or left <= 0.0
	for j in jumps.duplicate():
		j.t += d
		j.v.y -= 9.8 * d
		j.o += j.v * d
		j.n.position = j.o
		j.n.rotation = Vector3(-atan2(j.v.y, 2.2), j.a, 0)
		if j.t > 0.3 and j.o.y < _water(j.o.x, j.o.z):
			_splash(j.o, 0.4)
			j.n.queue_free()
			jumps.erase(j)
	if phase == "dart": _dart_fly(d)
	elif phase == "fly" and net.phase == "sink":
		_land()
	elif phase == "haul":
		if not spear: net.phase = "haul"
		_haul(d)
	if is_instance_valid(net_result): return
	if left <= 0.0 and phase == "aim":
		_finish()
	_net_dial_update()
	hud.queue_redraw()


# The actual _haul completion is the only source of this result. A
# recovered school is pending final settlement, not yet cargo or a reward.
func _show_net_result(status: String, kind: String, count_: int, reason: String) -> void:
	_clear_net_result()
	_net_result_final = left <= 0.0 or hauls.size() >= schools.size()
	pulling = false
	_stop_chase()
	_net_pad_was_visible = is_instance_valid(pad) and pad.visible
	if is_instance_valid(pad):
		pad.let_go()
		pad.hide()
	_net_coach_was_processing = is_instance_valid(coach) and coach.is_processing()
	if is_instance_valid(coach): coach.set_process(false)
	net_result_shield = ColorRect.new()
	net_result_shield.name = "NetHaulResultShield"
	net_result_shield.color = Color(0.02, 0.035, 0.05, 0.55)
	net_result_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	net_result_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(net_result_shield)
	net_result = NetFeedback.new()
	add_child(net_result)
	net_result.present(status, kind, count_, reason, bool(run.get("lesson", false)), size, spear, _net_result_final)
	net_result.continued.connect(func(): _ack_net_result(false))
	net_result.finish_requested.connect(func(): _ack_net_result(true))
	msg_t = 0.0

func _ack_net_result(end_fishing: bool) -> void:
	if not is_instance_valid(net_result): return
	var finish_now := end_fishing or _net_result_final
	_clear_net_result()
	if finish_now: _finish()

func _clear_net_result() -> void:
	if not is_instance_valid(net_result): return
	net_result.hide()
	net_result.queue_free()
	net_result = null
	if is_instance_valid(net_result_shield):
		net_result_shield.hide()
		net_result_shield.queue_free()
	net_result_shield = null
	_net_result_final = false
	pulling = false
	if is_instance_valid(pad):
		pad.let_go()
		if phase != "deck": pad.visible = _net_pad_was_visible
	if is_instance_valid(coach): coach.set_process(_net_coach_was_processing and phase != "deck")

func go_back() -> void:
	if is_instance_valid(net_result):
		_ack_net_result(false)
	elif phase != "deck":
		_finish()


func _say(s: String) -> void:
	msg = s
	msg_t = 1.8


func _draw_hud() -> void:
	var s := hud.size
	var f := L.title_font if L.title_font else ThemeDB.fallback_font
	var nar := UISkin.small()
	var ts := 16 if nar else 24
	if phase == "aim" and _observe_mode:
		# Restrained observation brackets; no catch ring or throw indicator.
		for k in 4:
			var side := Vector2.from_angle(PI * 0.5 * k)
			hud.draw_line(ptr + side * 10.0, ptr + side * 22.0, Color(0.75, 0.92, 0.72), 2.0, true)
		if _observe_target >= 0:
			_text(L.t("FO_WATCH_PCT", {"n": mini(100, int(_observe_watch / FishObservation.WATCH * 100.0))}), Vector2(s.x * 0.5, s.y * 0.30), 14 if nar else 20, Color(0.75, 0.92, 0.72), true)
	elif phase == "aim" and spear:   # 1인칭 조준: 십자선과 중앙 점
		hud.draw_circle(ptr, 2.0, Color(1, 0.94, 0.72, 0.95))
		for i in 4: hud.draw_line(ptr + Vector2.from_angle(i * PI * 0.5) * 8, ptr + Vector2.from_angle(i * PI * 0.5) * 20, Color(1, 0.90, 0.60, 0.9), 2.0, true)
		_text(L.t("FT_FP_AIM_MOUSE" if pad.dev == "mouse" else ("FT_FP_AIM_PAD" if pad.dev == "pad" else "FT_FP_AIM")), Vector2(s.x * 0.5, s.y * 0.15), 13 if nar else 18, Color(1, 0.94, 0.82), true)
		var chase_line := L.t("FV_HARPOON_SEARCH") if chase_target.is_empty() else L.t("FV_HARPOON_CHASE", {"name": NetFeedback.species(str(chase_target.kind)), "speed": "%.1f" % (main.ship_speed * 1.94)})
		if msg_t <= 0.0 and not is_instance_valid(net_result): _text(chase_line, Vector2(s.x * 0.5, s.y * 0.23), 15 if nar else 21, Color(0.94, 0.91, 0.62), true)
	elif phase == "aim":   # 떨어질 자리
		var pulse := 1.0 + 0.06 * sin(t * 5.0)
		hud.draw_set_transform(ptr, 0.0, Vector2(1.0, 0.45))
		hud.draw_arc(Vector2.ZERO, 46 * pulse, 0, TAU, 40, Color(1, 0.94, 0.76, 0.9), 3.0, true)
		hud.draw_arc(Vector2.ZERO, 20 * pulse, 0, TAU, 30, Color(1, 0.80, 0.40, 0.9), 2.0, true)
		hud.draw_set_transform(Vector2.ZERO)
	elif phase == "haul" and not cur.is_empty():   # 밧줄 힘 눈금(세로)
		var species_label := NetFeedback.species(str(cur.kind)) + " ×%d" % int(cur.n)
		_text(species_label, Vector2(s.x * 0.5, s.y * 0.39), 15 if nar else 24, Color(0.98, 0.93, 0.70), true)
		var pull_label := L.t("FV_PULL")
		var pull_fs := 14 if nar else ts - 7
		var pull_x := s.x * 0.94 - 6.0
		var meter_top := s.y * 0.26
		var meter_h := s.y * 0.48
		if nar:
			# 실제 위쪽 단추 아래에 설명을 배치하고 화면 안쪽 여백을 지킨다 (표시만).
			var header_bottom := 12.0
			for b in [_stop_button, _help_button]:
				if is_instance_valid(b): header_bottom = maxf(header_bottom, b.get_rect().end.y)
			meter_top = maxf(meter_top, header_bottom + f.get_ascent(pull_fs) + 30.0)
			meter_h = minf(meter_h, maxf(24.0, s.y - meter_top - 24.0))
			var half_w := f.get_string_size(pull_label, HORIZONTAL_ALIGNMENT_LEFT, -1, pull_fs).x * 0.5
			pull_x = clampf(pull_x, 10.0 + half_w, s.x - 10.0 - half_w)
		var r := Rect2(s.x * 0.94, meter_top, 26, meter_h)
		hud.draw_rect(r.grow(4), Color(0.12, 0.07, 0.03, 0.85))
		hud.draw_rect(r, Color(0.42, 0.20, 0.12))
		var zc := r.end.y - _zone() * r.size.y
		hud.draw_rect(Rect2(r.position.x, zc - 0.17 * r.size.y, r.size.x, 0.34 * r.size.y), Color(0.36, 0.62, 0.30))
		var y := r.end.y - tension * r.size.y
		hud.draw_rect(Rect2(r.position.x - 9, y - 4, r.size.x + 18, 8), Color(1, 0.90, 0.60))
		# 지금 어떻게 할지 크게: 당겨 / 놓아 / 그대로
		var off := tension - _zone()
		var good := absf(off) < 0.17
		var word := L.t("FV_G_OK" if good else ("FV_G_PULL" if off < 0.0 else "FV_G_REST"))
		var wc := Color(0.55, 1.0, 0.55) if good else (Color(1.0, 0.86, 0.35) if off < 0.0 else Color(1.0, 0.50, 0.40))
		_text(word, Vector2(s.x * 0.5, s.y * 0.60), (24 if nar else 38) + int(2.0 * sin(t * 8.0) * (0.0 if good else 1.0)), wc, true)
		var bw := s.x * 0.34
		var br := Rect2(s.x * 0.5 - bw * 0.5, s.y * 0.64, bw, 10 if nar else 14)
		hud.draw_rect(br.grow(3), Color(0.06, 0.05, 0.04, 0.8))
		hud.draw_rect(Rect2(br.position, Vector2(bw * clampf(prog, 0.0, 1.0), br.size.y)), Color(1.0, 0.78, 0.30))
		_text(L.t("FV_G_UP", {"n": int(clampf(prog, 0.0, 1.0) * 100)}), Vector2(s.x * 0.5, br.end.y + (20 if nar else 28)), 13 if nar else 18, Color(1, 0.95, 0.85), true)
		# 회수율과 실제 어획 판정은 별개: 판정 수치는 바꾸지 않고 현재 이유만 보여준다.
		var green_ratio := clampf(good_t / maxf(0.001, haul_t), 0.0, 1.0)
		var quality_label := L.t("FV_G_QUALITY", {"n": int(green_ratio * 100)}) if quality == 1.0 else L.t("FV_G_HALF")
		var quality_fs := 14 if nar else 19
		while quality_fs > 11 and f.get_string_size(quality_label, HORIZONTAL_ALIGNMENT_LEFT, -1, quality_fs).x > s.x * 0.60: quality_fs -= 1
		var quality_y := br.end.y + (20 if nar else 28) + f.get_descent(13 if nar else 18) + f.get_ascent(quality_fs) + 5.0
		_text(quality_label, Vector2(s.x * 0.5, quality_y), quality_fs, Color(0.62, 0.96, 0.58) if quality == 1.0 and green_ratio >= 0.55 else Color(1.0, 0.76, 0.42), true)
		if not good:   # 화살표가 눈금을 초록 칸 쪽으로
			var ax := r.position.x - 20.0
			var sg := -1.0 if off < 0.0 else 1.0
			var ay := y + sg * (14.0 + 5.0 * sin(t * 8.0))
			hud.draw_colored_polygon(PackedVector2Array([Vector2(ax, ay + 12 * sg), Vector2(ax - 9, ay), Vector2(ax + 9, ay)]), wc)
		_text(pull_label, Vector2(pull_x, r.position.y - 14), pull_fs, Color(1, 0.94, 0.80), true)
	_text(L.t("FT_FP_FIGHT" if spear and phase == "haul" and not cur.is_empty() else ("FO_OBSERVE" if _observe_mode else ("FT_SPEAR" if spear else "FT_NET"))), Vector2(s.x * 0.5, s.y * 0.10), ts + 2, Color(1, 0.86, 0.5), true)
	_text("%d" % ceili(maxf(0, left)), Vector2(16, 34), ts + 8, Color(1, 0.86, 0.5) if left > 10 else Color(1, 0.45, 0.35))
	_text(L.t("FV_COUNT", {"n": shown, "h": hauls.size(), "all": schools.size()}), Vector2(16, 34 + ts + 8), ts - 4, Color(1, 0.95, 0.85))
	if msg_t > 0.0 and not is_instance_valid(net_result):
		_text(msg, Vector2(s.x * 0.5, s.y * 0.2), ts + 10, Color(1, 0.90, 0.62, clampf(msg_t * 2.0, 0, 1)), true)


func _text(tx: String, p: Vector2, n: int, c: Color, mid := false) -> void:
	var f := L.title_font if L.title_font else ThemeDB.fallback_font
	if mid:
		p.x -= f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x * 0.5
	hud.draw_string_outline(f, p, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n, 7, Color(0.1, 0.06, 0.03, c.a))
	hud.draw_string(f, p, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)


func _gui_input(e: InputEvent) -> void:
	if is_instance_valid(net_result):
		accept_event()
		return
	if _observe_mode:
		if e is InputEventMouseMotion or e is InputEventScreenDrag: ptr = e.position
		elif e is InputEventScreenTouch and e.pressed:
			ptr = e.position
			_observe_select(ptr)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			ptr = e.position
			_observe_select(ptr)
		accept_event()
		return
	if spear and phase == "aim" and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		if not pad.held("act"): ptr = e.position
		accept_event()
		return
	if e is InputEventMouseButton and pad.held("act"): return   # 단추를 누른 손가락은 바다를 누른 것이 아니다
	if e is InputEventMouseMotion:
		ptr = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		ptr = e.position
		pulling = e.pressed
		if e.pressed and phase == "aim" and not spear:
			_throw()
	accept_event()


# ---------- 끝: 갑판에 쏟아붓기 ----------
func _finish() -> void:
	if phase == "deck" or is_instance_valid(net_result):
		return
	var unfinished := phase in ["fly", "dart", "haul"]
	_stop_chase()
	if is_instance_valid(spear_mount): spear_mount.visible = false
	_observe_cancel()
	_observe_button.visible = false
	phase = "deck"
	pad.visible = false
	coach.visible = false
	var lesson := bool(run.get("lesson", false))
	var rank_before: int = int(GameState.Life.rank("catch").i)
	var observed := FishObservation.settle(run, _observed, _observe_day, spent) if not _observed.is_empty() else {}
	var out: Dictionary = GameState.Life.fish_finish(run, hauls, spent) if not lesson else {"n": hauls.size(), "goods": {}, "lost": 0}
	if not observed.is_empty(): out["fish_study"] = FishObservation.combine(out.get("fish_study", {}), observed)
	var loaded := int(out.goods.get("fish", 0))
	var count := loaded
	var full: bool = int(out.n) >= schools.size() and not out.goods.is_empty() and int(out.lost) == 0
	hud.visible = false
	# Accepted records come from the real settlement, not all visual hauls.
	# Allocate only actual loaded fish in settlement order, as FishKnowledge does.
	var stars: Array = []
	var landed_kinds: Array = []
	var remaining := loaded
	var receipt: Array = out.get("fish_hauls", [])
	if lesson:
		# Keep practice deck animation, explicitly without real cargo/reward.
		for h in hauls:
			var got := maxi(1, int(floor(int(run.schools[h.i]) * float(h.q) + 0.5)))
			receipt.append({"i": int(h.i), "count": got})
			count += got
		remaining = count
	for h in receipt:
		var kd := str(run.kinds[int(h.i) % run.kinds.size()])
		var got := mini(remaining, int(h.count))
		remaining -= got
		if got <= 0: continue
		for i in got: landed_kinds.append(kd)
		var had: Array = stars.filter(func(q): return q.kind == kd)
		if not had.is_empty(): had[0].n += got
		else: stars.append({"kind": kd, "name": NetFeedback.species(kd), "sub": L.t("FV_NET_LESSON") if lesson else "", "n": got, "node": func() -> Node3D: return _model(kd, 1.6)})
	stars.sort_custom(func(a, b): return float(way(a.kind)[0]) > float(way(b.kind)[0]))
	var reasons: Array = []
	var species_line := NetFeedback.settled_species(run, receipt, count)
	if not species_line.is_empty(): reasons.append(species_line)
	var rank_after: int = int(GameState.Life.rank("catch").i)
	if not lesson and loaded > 0 and rank_after > rank_before:
		reasons.append(L.t("MARINE_MILESTONE_FISH", {"rank": L.t("LF_RANK_%d" % rank_after)}))
	if lesson: reasons.append(L.t("FV_NET_LESSON"))
	if missed_hauls > spear_missed_hauls: reasons.append(L.t("FV_END_MISS", {"n": missed_hauls - spear_missed_hauls}))
	if spear_missed_hauls > 0: reasons.append(L.t("FV_HARPOON_MISSES", {"n": spear_missed_hauls}))
	if edge_hauls > 0: reasons.append(L.t("FV_END_EDGE", {"n": edge_hauls}))
	if tension_hauls > 0: reasons.append(L.t("FV_END_TENSION", {"n": tension_hauls}))
	if unfinished: reasons.append(L.t("FV_NET_UNFINISHED"))
	elif left <= 0.0 and out.n == 0: reasons.append(L.t("FV_NET_TIMEOUT"))
	elif not lesson and int(out.n) < hauls.size(): reasons.append(L.t("FV_NET_TIME_REJECT"))
	elif hauls.is_empty() and missed_hauls == 0: reasons.append(L.t("FV_NET_NO_HAUL"))
	out["display_success"] = not out.goods.is_empty()
	var result_title := L.t("FV_NET_PRACTICE_END") if lesson else (L.t("FV_NET_STORED", {"n": loaded}) if out.display_success else L.t("FV_NET_NOT_STORED"))
	var end := func():
		_clear_net_result()
		stage.queue_free()
		main.cine("")
		load("res://scripts/catch_result.gd").show_on(self, result_title, reasons, out, func(): finished.emit(out); queue_free(), stars)
	if count == 0:
		end.call()
		return
	_deck(count, out, full, landed_kinds)
	await get_tree().create_timer(4.6).timeout
	end.call()

## 갑판 위로 물고기가 와르르 — 쌓이고 튀고 파닥인다. 귀한 해산물은 빛나며 떠오른다.
func _deck(n: int, out: Dictionary, full: bool, landed_kinds: Array) -> void:
	var vp: SubViewport = load("res://scripts/explore_view.gd").world(self)
	move_child(vp.get_parent(), 0)
	var planks := StandardMaterial3D.new()
	planks.albedo_texture = load("res://assets/env/one_wood.webp") if ResourceLoader.exists("res://assets/env/one_wood.webp") else null
	planks.albedo_color = Color(0.72, 0.52, 0.36)
	planks.uv1_scale = Vector3(1, 1, 1)
	planks.roughness = 0.55
	for i in 15:   # 널판 갑판
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.58, 0.12, 12)
		b.mesh = bm
		var m := planks.duplicate() as StandardMaterial3D
		m.albedo_color = m.albedo_color.darkened(0.05 + 0.16 * fmod(i * 0.618, 1.0))
		b.material_override = m
		b.position = Vector3((i - 7) * 0.6, -0.06, 0)
		vp.add_child(b)
	var rail := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(9.4, 0.7, 0.2)
	rail.mesh = rm
	rail.material_override = planks
	rail.position = Vector3(0, 0.35, -3.4)
	vp.add_child(rail)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 48.0
	var heap := Net.new()   # 그물이 열리며 떨어짐
	heap.water = func(_x, _z): return 0.05
	vp.add_child(heap)
	heap.radius = 2.4
	heap.throw(Vector3(0, 4.0, 0), Vector3(0, 0.1, 0))
	if full:
		Sfx.play("bell")
	var fish: Array = []
	var kinds: Array = landed_kinds
	for i in mini(n, 24):
		var f := _model(kinds[i % kinds.size()], randf_range(0.65, 0.85))
		vp.add_child(f)
		f.position = Vector3(0, 30, 0)
		fish.append({"n": f, "p": Vector3(randf_range(-0.7, 0.7), 4.2 + i * 0.28, randf_range(-0.6, 0.6)), "v": Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.6, 0.6)), "r": Vector3(randf() * TAU, randf() * TAU, 0), "w": randf_range(3, 7), "hit": false, "s": randf() * TAU})
	var gem: Sprite3D
	for g in out.goods:
		if str(g) != "fish":
			var art := GoodIcon.texture3d(str(g), GameState.port_id, false)
			if art == null: continue    # 그림이 없는 보상도 정상 정산; 장식 연출만 생략
			gem = Sprite3D.new()
			gem.texture = art
			gem.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gem.pixel_size = 1.1 / maxf(1.0, gem.texture.get_width())
			gem.modulate = Color(1.4, 1.3, 1.1, 0.0)
			vp.add_child(gem)
	var tt := 0.0
	while tt < 3.4 and is_instance_valid(vp):
		var d := minf(get_process_delta_time(), 0.05)
		tt += d
		cam.position = Vector3(sin(tt * 0.25) * 1.6, 2.7 - tt * 0.18, 4.8 - tt * 0.25)
		cam.look_at(Vector3(0, 0.45, 0))
		for f in fish:
			f.v.y -= 9.8 * d
			f.p += f.v * d
			var pile: float = 0.12 + 0.42 * exp(-Vector2(f.p.x, f.p.z).length_squared() * 0.55) * clampf(n / 14.0, 0.3, 1.4)
			if f.p.y < pile:
				f.p.y = pile
				if not f.hit:
					f.hit = true
					Sfx.play("flop", -6.0, randf_range(0.8, 1.25))
				f.v = Vector3(f.v.x * 0.5 + randf_range(-0.25, 0.25), absf(f.v.y) * 0.24 + (1.5 if randf() < d * 1.6 else 0.0), f.v.z * 0.5 + randf_range(-0.25, 0.25))
				f.r.x = lerp_angle(f.r.x, 0.0, 0.3)
				f.r.z = lerp_angle(f.r.z, PI * 0.5, 0.3)
			f.p.x = clampf(f.p.x, -2.4, 2.4)
			f.p.z = clampf(f.p.z, -2.0, 1.8)
			f.n.position = f.p
			f.n.rotation = f.r + (Vector3(0, sin(tt * f.w * 3.0 + f.s) * 0.35, 0) if f.hit else Vector3(tt * f.w, 0, tt * 2.0))
		if gem:
			gem.modulate.a = clampf(tt - 1.6, 0, 1)
			gem.position = Vector3(0, 0.7 + clampf(tt - 1.5, 0, 1.2) * 0.9, 0.5)
		await get_tree().process_frame
