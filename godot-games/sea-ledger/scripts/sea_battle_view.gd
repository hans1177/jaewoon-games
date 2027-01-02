extends Control
## 직접 조종하는 해전(3D). 배를 돌려 옆면을 대고, 조준을 모아 포를 쏘고, 붉은 원을 피하고, 붙으면 박자로 백병전.
## 피해·기술·결말은 naval_rules(원판 combat.gd 그대로), 화면 틀은 battle_hud(지상 전투와 공용).
## 거리·속도·적의 움직임은 로블판 NavalBattle 수치(스터드 × 0.7 m).
signal finished

const Hud = preload("res://scripts/battle_hud.gd")
const Rules = preload("res://scripts/naval_rules.gd")
const Faces = preload("res://scripts/faces.gd")
const Names = preload("res://scripts/naval_ui.gd")
const M := 0.7
const Feel = preload("res://scripts/ship_feel.gd")
const Fleet = preload("res://scripts/fleet.gd")
const Fx = preload("res://scripts/sea_fx.gd")
const Scene = preload("res://scripts/sea_scene.gd")
const Paint = preload("res://scripts/ship_paint.gd")
const Kit = preload("res://scripts/sea_kit.gd")
const Legends = preload("res://scripts/legends.gd")
const Beast = preload("res://scripts/sea_beast.gd")
## 전설: 배를 타고 나오는 이는 배 모형으로(id → [배, 바다 모습]), 괴물은 sea_beast
const LEGEND_SHIP := {"ghost_ship": ["galleon", "battle_fog"], "barbarossa": ["galley", "battle_dusk"], "grace_omalley": ["galley", "battle_rain"], "stortebeker": ["carrack", "battle"], "wokou": ["sekibune", "battle_dusk"], "zheng_zhilong": ["junk", "battle"], "ching_shih": ["junk", "battle_dusk"], "blackbeard": ["brigantine", "battle_fog"]}
const LEGEND_SEA := {"kraken": "battle_storm", "sea_serpent": "battle_rain", "siren": "battle_dusk", "charybdis": "battle_storm", "leviathan": "battle_storm", "sea_monk": "battle_fog", "aspidochelone": "battle", "umibozu": "battle_night", "imugi": "battle_rain", "makara": "battle_dusk", "sea_dragon_king": "battle_storm"}
const RELOAD := 3.0        # 한쪽 옆면을 다시 채우는 데 걸리는 배수(원판 재장전 × 3 — 양쪽 옆면을 번갈아 쓰게)
const WINDUP := 0.9        # 원판 NavalFeel: 적 포격 예고
const COUNTER := 1.85      # 원판 NavalFeel: 피한 뒤 반격 틈
const RING := 20.0 * M     # 원판 F.radius
const ARC := 0.72          # 옆면으로 인정하는 각(라디안)

var main: Node3D
var stage: Node3D
var foe: Node3D
var hud: Control
var rules
var phase := "idle"        # duel · grapple · board · sink · result
var t := 0.0
var foe_h := 0.0
var foe_v := 0.0
var foe_len := 34.0
var foe_beam := 9.0
var throttle := 0.7
var reload := {"L": 0.0, "R": 0.0}
var foe_reload := {"L": 1.6, "R": 1.6}
var hold := ""             # 조준 중인 기술("-" 이면 보통 포격)
var aim := 0.0
var auto_side := ""
var auto_aim := 0.0
var evade_t := 0.0
var counter_t := 0.0
var warn: Dictionary = {}
var balls: Array = []
var shake := 0.0
var wind := Vector2(0.82, 0.57)
var gun: Array
var my_id := ""
var foe_id := ""
var special: Dictionary      # 배마다 하나뿐인 기술(ship_feel)
var spec_t := 0.0
var allies: Array = []
var flag_mats: Array = []
var ports: Array = []        # 적 포문 불빛
var base_len := 34.0
var shot_no := 0
var key: OmniLight3D
var fx: Node3D
var my_guns: Array = []
var foe_guns: Array = []
var my_kind := "demi"
var foe_kind := "demi"
var arc_n: MeshInstance3D    # 내 포 사거리 부채꼴
var items: Array = []        # 물병·기뢰·폭발통
var next_item := 7.0
var item_no := 0
var slow_t := 0.0
var foe_slow := 0.0
var whole := false           # 보스·요새 등에서는 물병만
var sea: Node3D
var props: Array = []        # 촬영용: 무대 소품
var look := ""             # 촬영용: 날씨·때를 정해 줄 때
var foe_gun: Array
var ring_n: MeshInstance3D
var aim_n: MeshInstance3D
var mark := 0.0
var zone := Vector2(0.4, 0.6)
var pause := 0.0
var pick_skill := ""
var side := 1.0
var ropes: Array = []
var far_t := 0.0
var flee_tried := false
var outcome: Array = []
var end_t := 0.0
var level := 1
var me_f: Dictionary
var foe_f: Dictionary
var panel: Control
var top_box: VBoxContainer
var bag := {}              # 이번 일제 사격으로 들어간 피해(숫자 한 번에 띄우기)
var map_was := false
var smoked := {}
var legend := ""           # 바다 전설과의 결전이면 그 id
var legend_sea := false    # 바다에서 만난 것(크라켄·유령선)
var beast: Node3D          # 괴물이면 그 몸
var stage_no := 1
var rim: OmniLight3D
var next_hit := 0.0
var pull_t := 0.0
var drag_t := 0.0
var daze_t := 0.0
var gone_t := 0.0          # 잠수·안개로 맞지 않는 동안
var decoys: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func start_legend(id: String, at_sea: bool, rng: Callable) -> bool:
	if not Legends.begin(id, at_sea): return false
	legend = id
	legend_sea = at_sea
	start(rng)
	return true


## 모의 해전: 언제든 연습(오너 2026-12-27 22:29 "해전 어디서 진입?"). 보상도 손해도 없다
var drill := false
var career_round := 0
func start_drill(rng: Callable) -> void:
	drill = true
	start(rng)


## 의뢰 해전: 그 의뢰의 무대에서 바로 싸운다. 판정·보상은 항해 중 만난 해적과 같다
var job := {}
func start_quest(q: Dictionary, rng: Callable) -> void:
	job = q
	GameState.day += 1
	start(rng)


## 함대전: 파도가 이어진다(wars.gd). 이기면 결과 판의 단추가 다음 파도를 연다
var war := {}
func start_war(id: String, rng: Callable) -> bool:
	if not GameState.Wars.begin(id): return false
	war = GameState.Wars.now()
	start(rng)
	return true

func start(rng: Callable) -> void:
	career_round = GameState.begin_combat_trial_round() if not drill and legend == "" else 0
	main = get_tree().current_scene
	level = maxi(1, GameState.enemy_level(rng) + int(war.get("lvOffset", 0))) if legend == "" else 10
	foe_f = Combat.pirate(level, rng) if legend == "" else Legends.fighter(legend)
	if not war.is_empty(): foe_f.name = str(war.name)
	whole = legend != ""
	me_f = GameState.player_fighter()
	rules = Rules.new()
	rules.setup(me_f, foe_f, rng, level)
	foe_id = foe_ship(level) if legend == "" else str(LEGEND_SHIP.get(legend, ["galleon"])[0])
	if war.has("shipId") and GameState.data.Ships.has(str(war.shipId)): foe_id = str(war.shipId)
	my_id = GameState.ship_id
	gun = Feel.GUN[Feel.gun(my_id)]
	my_kind = str(GameState.Refit.st().cannon)
	if my_kind == "basic": my_kind = Feel.gun(my_id)
	foe_kind = Feel.gun(foe_id)
	foe_gun = Feel.GUN[Feel.gun(foe_id)]
	special = Feel.special(my_id)
	if main.map_ui:
		map_was = main.map_ui.visible
		main.map_ui.visible = false
	if main.built_ship != GameState.ship_id:
		main._swap_ship()
	var act: Dictionary = Scene.quest_stage() if look == "" else {"look": "", "props": props, "quest": {}}
	if drill and look == "": act = {"look": "", "props": [], "quest": {}}
	if not job.is_empty() and look == "":
		act = Scene.stage_of(" ".join([str(job.get("name", "")), str(job.get("hook", "")), str(job.get("ending", ""))]))
		act.quest = job
	if legend != "" and look == "": act = {"look": str(LEGEND_SHIP[legend][1]) if LEGEND_SHIP.has(legend) else str(LEGEND_SEA.get(legend, "battle")), "props": [], "quest": {}}
	var lk: String = look if look != "" else (str(act.look) if act.look != "" else Scene.look(GameState.day, GameState.port_id))
	main.cine(lk)
	main.cinema.director = _drive
	if "port" in act.props:   # 항구가 걸린 의뢰: 진짜 항구 앞바다에서 싸운다(원경 = 그 항구)
		main.ship.position = Vector3(0, main.ship.position.y, 40)
	stage = Node3D.new()
	main.add_child(stage)
	fx = Fx.new()
	fx.low = main.quality == "low"
	fx.water = _water
	stage.add_child(fx)
	sea = Scene.new()
	stage.add_child(sea)
	var a := randf() * TAU
	sea.front = a if look == "" else -0.17
	sea.build(main, lk, main.ship.position, GameState.port_id, act.props)
	foe = Node3D.new()
	stage.add_child(foe)
	if legend != "" and not LEGEND_SHIP.has(legend):
		beast = Beast.new()
		foe.add_child(beast)
		beast.build(legend, self)
		beast.scale = Vector3.ONE * (1.0 if legend == "charybdis" else (1.55 if legend == "kraken" else (2.25 if legend == "leviathan" else (1.75 if Beast.LONG.has(legend) else 1.35))))
		foe_len = beast.length
		foe_beam = beast.beam
		foe.set_meta("top", 14.0)
		_key_lamp()
		key.light_energy = 15.0
		key.omni_range = 130.0
		rim = OmniLight3D.new()   # 뒤에서 비추는 찬빛: 어두운 바다에서도 윤곽이 산다
		rim.light_color = Color(0.55, 0.75, 1.0)
		rim.light_energy = 11.0
		rim.omni_range = 90.0
		rim.shadow_enabled = false
		stage.add_child(rim)
	else:
		foe_len = 28.0 if foe_id == "ship-pirate-small" else Feel.length(foe_id)
		if legend != "": foe_len = maxf(foe_len, 38.0)   # 원판 전설 배 길이 54
		foe_beam = _model(foe, foe_id, foe_len)
		_pirate_dress()
		if legend == "ghost_ship": Paint.ghost(foe)
	base_len = main.ship_length   # 배 크기도 선체에 따라 다르게(26~44 m)
	var k := Feel.length(my_id) / base_len
	main.ship.scale = Vector3.ONE * k
	main.ship_length *= k
	main.ship_beam *= k
	main.ocean_mat.set_shader_parameter("ship_len", main.ship_length)
	main.ship.scale = Vector3.ONE   # 대포는 실제 크기로 달고, 배 모형만 키운다
	for c in main.ship.get_children():
		if c is Node3D:
			c.scale *= k
			c.position *= k
	Paint.skin(main.ship)
	my_guns = Paint.guns(main.ship, my_id, main.ship_length, int(GameState.ship_def().get("cannons", 4)), str(GameState.Refit.st().cannon))
	Paint.lamps(main.ship, main.ship_length, main.ship_beam, lk in ["battle_night", "battle_storm", "battle_fog"] and main.quality != "low")
	_flag(main.ship, Vector3(0, float(main._aabb(main.ship).end.y) - main.ship.position.y + 0.4, 0), 4.2, "res://assets/ui/flags/%s.png" % GameState.nation_id)
	wind = Vector2.from_angle(randf() * TAU)
	var s: Vector3 = main.ship.position
	foe.position = s + Vector3(cos(a) * 78.0, 0, sin(a) * 78.0)
	main.ship_heading = randf() * TAU
	foe_h = main.ship_heading + PI
	main.ship.rotation.y = main.ship_heading
	for q in Fleet.line_up():
		var an := Node3D.new()
		stage.add_child(an)
		var al := {"n": an, "id": q[0], "guns": q[1], "h": main.ship_heading, "len": Feel.length(q[0]), "v": 0.0}
		al.beam = _model(an, q[0], al.len)
		Paint.skin(an)
		al.g = Paint.guns(an, q[0], al.len, int(GameState.data.Ships.get(q[0], {}).get("cannons", 4)))
		allies.append(al)
	for i in allies.size():
		allies[i].n.position = _slot(i)
	fx.wind = wind
	fx.wake(main.ship, main.ship_length, main.ship_beam)
	if beast == null: fx.wake(foe, foe_len, foe_beam)
	for al in allies:
		fx.wake(al.n, al.len, al.beam)
	ring_n = _ring(Color(1.0, 0.16, 0.08))
	aim_n = _ring(Color(1.0, 0.86, 0.40))
	arc_n = MeshInstance3D.new()
	var ap := PlaneMesh.new()
	ap.size = Vector2.ONE * 2.0 * float(gun[0]) * M
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/gun_arc.gdshader")
	am.set_shader_parameter("half_arc", ARC)
	arc_n.mesh = ap
	arc_n.material_override = am
	arc_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(arc_n)
	hud = Hud.new()
	add_child(hud)
	hud.put("fire", 0, "naval_fire", L.t("NB_FIRE"), KEY_SPACE)
	hud.put("evade", 1, "naval_skill", L.t(special.name), KEY_SHIFT)
	for i in 2:   # 가진 포격 기술(원판 기본 장착: 일제 사격·산탄)
		var ids: Array = me_f.skills.filter(func(x): return Combat.load_data().Skills[x].phase != "boarding" and not Combat.load_data().Skills[x].steamOnly)
		if i < ids.size():
			hud.put(str(ids[i]), 2 + i, "naval_fire", L.t("NB_SK_" + str(ids[i]).to_upper()), [KEY_Q, KEY_E][i])
			hud.buttons[ids[i]].tone = Color(1.0, 0.55, 0.30)
	hud.put("board", 4, "field_attack", L.t("NB_BOARD"), KEY_F)
	hud.buttons.board.show = false
	hud.down.connect(_down)
	hud.up.connect(_up)
	view_eye = Eye.new()
	view_eye.open(self, hud, "view_sea", ["CV_0", "CV_4", "CV_2", "CV_5"], 112.0 if UISkin.small() else 150.0)
	_pick_goal()
	_crew_up()
	hud.hint = L.t("NB_HINT_M") if UISkin.small() else L.t("NB_HINT")
	top_box = VBoxContainer.new()
	top_box.anchor_left = 1.0
	top_box.anchor_right = 1.0
	var nar := UISkin.small()
	top_box.offset_left = -(120 if nar else 170)
	top_box.offset_right = -12
	top_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_box.offset_top = 66 if nar else 96
	add_child(top_box)
	var auto := UISkin.button(L.t("NB_AUTO"), "paper", Vector2(0, 40 if nar else 46))
	auto.pressed.connect(_auto)
	top_box.add_child(auto)
	visible = true
	phase = "duel"
	t = 0.0
	hud.tip = L.t("NB_GUN", {"name": L.t("RG_" + my_kind.to_upper()) if my_kind != Feel.gun(my_id) else L.t("SG_" + my_kind.to_upper()), "n": int(float(gun[0]) * M)}) + "  ·  " + L.t(special.name)
	hud.say(L.t("BATTLE_BANNER", {"name": _nm(str(foe_f.name)), "lv": level}) if legend == "" else L.t("LG_RISE", {"name": Legends.name(legend)}), Color(1.0, 0.70, 0.42), 2.6)
	if legend != "":
		stage_no = 1
		next_hit = 2.4
		hud.top = beast != null
		hud.tip = L.t("LG_PHASE", {"n": 1, "name": Legends.tx(legend, "p1")}) + "\n" + str(hud.tip)
	if not act.quest.is_empty():
		hud.tip = L.t("NB_QUEST", {"name": GameState.Quests.text(act.quest, "name")}) + "\n" + str(hud.tip)
	Sfx.play("horn", 2.0)
	_bars()


## 그 바다에서 만날 법한 배
static func foe_ship(lv: int) -> String:
	var p: Dictionary = GameState.port(GameState.port_id)
	var la := float(p.get("lat", 38.0))
	var lo := float(p.get("lon", -9.0))
	var l: Array
	if lo < -30.0: l = ["ship-pirate-small", "caravel", "brigantine"]
	elif lo > 125.0 and la > 25.0: l = ["kobaya", "sekibune", "junk"]
	elif lo > 95.0 and la < 20.0: l = ["prau", "coracora", "javanese_jong"]
	elif lo > 95.0: l = ["kobaya", "junk", "junk"]
	elif lo > 40.0: l = ["sambuk", "kotia", "baghlah"]
	elif la < 25.0: l = ["ship-pirate-small", "caravel", "xebec"]
	elif la < 46.0 and lo > -6.0: l = ["ship-pirate-small", "galley", "xebec"]
	else: l = ["ship-pirate-small", "privateer", "brigantine"]
	var id: String = l[clampi((lv - 1) / 3, 0, 2)]
	return id


func _nm(n: String) -> String:
	if legend != "" and n == str(foe_f.name): return Legends.name(legend)
	return L.t(Names.NAMES[n]) if Names.NAMES.has(n) else n


func _model(on: Node3D, id: String, want: float) -> float:   # 돌려주는 값 = 배 너비
	var m: Node3D = (load(Feel.model(id)) as PackedScene).instantiate()
	on.add_child(m)
	main._fix_roblox_colors(m)
	var keep := on.position
	on.position = Vector3.ZERO
	var bb: AABB = main._aabb(m)
	m.scale = Vector3.ONE * (want / maxf(0.01, maxf(bb.size.x, bb.size.z)))
	bb = main._aabb(m)
	if bb.size.x > bb.size.z:
		m.rotation_degrees.y = 90.0
		bb = main._aabb(m)
	m.position -= Vector3(bb.get_center().x, bb.position.y + minf(bb.size.y * 0.10, want * 0.040), bb.get_center().z)
	on.position = keep
	on.set_meta("top", bb.size.y * 0.82)
	return minf(bb.size.x, bb.size.z)


## 해적선 꾸밈: 때와 물이끼, 검은 깃발, 고물 등불, 쏠 때 벌어지는 포문 불빛
func _pirate_dress() -> void:
	Paint.skin(foe, 1.0, Color(0.42, 0.20, 0.17) if level % 2 else Color(0.30, 0.29, 0.30))   # 낡은 널빤지, 검붉거나 먹빛 돛
	foe_guns = Paint.guns(foe, foe_id, foe_len, int(foe_f.cannons))
	Paint.lamps(foe, foe_len, foe_beam, main.quality != "low")
	_key_lamp()
	var top: float = foe.get_meta("top")
	if legend != "ghost_ship":
		_flag(foe, Vector3(0, top + 0.6, -foe_len * 0.02), 5.2)
		_flag(foe, Vector3(0, foe_len * 0.24, foe_len * 0.47), 3.2)
	_port_glow()


func _key_lamp() -> void:
	var lamp := OmniLight3D.new()   # 역광에서도 적선의 모양이 읽히게 내 쪽에서 비추는 약한 빛
	lamp.light_color = Color(0.86, 0.90, 1.0)
	lamp.light_energy = 5.5
	lamp.omni_range = 75.0
	lamp.omni_attenuation = 0.6
	lamp.shadow_enabled = false
	stage.add_child(lamp)
	key = lamp


func _port_glow() -> void:
	var n := clampi(int(foe_f.cannons) / 2, 2, 8)
	for sd in [-1.0, 1.0]:
		for i in n:
			var g := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(1.5, 1.5)
			var m2 := StandardMaterial3D.new()
			m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m2.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m2.albedo_color = Color(1.0, 0.42, 0.12, 0.0)
			m2.albedo_texture = load("res://scripts/cinema.gd")._smoke_tex()
			q.material = m2
			g.mesh = q
			g.position = Vector3(foe_beam * 0.5 * sd, foe_len * 0.075, (float(i) / maxf(1.0, n - 1) - 0.5) * foe_len * 0.56)
			foe.add_child(g)
			ports.append([m2, "R" if sd > 0.0 else "L"])


func _flag(on: Node3D, at: Vector3, w: float, pic := "res://assets/ui/flags/pirate.png") -> void:
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(w, w * 0.62)
	q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 14
	q.subdivide_depth = 5
	q.center_offset = Vector3(w * 0.5, 0, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flag_wave.gdshader")
	m.set_shader_parameter("tex", load(pic))
	n.add_to_group("dress")
	n.mesh = q
	n.material_override = m
	n.position = at
	n.rotation.y = -Vector2(wind.x, wind.y).angle()
	on.add_child(n)
	flag_mats.append(n)


## 선단 배 i 의 자리(진형)
func _slot(i: int) -> Vector3:
	var h: float = main.ship_heading
	var sd := 1.0 if _gap().dot(Vector3(cos(h), 0, -sin(h))) > 0.0 else -1.0
	var o: Vector2 = Fleet.place(Fleet.st().form, i, sd)
	return main.ship.position + Vector3(cos(h), 0, -sin(h)) * o.x + fwd(h) * o.y


func _sail_allies(d: float) -> void:
	for i in allies.size():
		var al: Dictionary = allies[i]
		var n: Node3D = al.n
		var to := flat(_slot(i) - n.position)
		var gap := flat(foe.position - n.position)
		var far := to.length()
		al.h = rotate_toward(al.h, head(to) if far > 9.0 else float(main.ship_heading), d * Feel.turn(al.id) * 1.3)
		al.v = move_toward(al.v, minf(17.0, far * 0.7 + float(main.ship_speed) * 0.8) if far > 3.0 else float(main.ship_speed), d * 6.0)
		n.position += fwd(al.h) * al.v * d
		if gap.length() < 17.0:
			n.position -= gap.normalized() * (17.0 - gap.length())
		_ride(n, al.h, al.len, al.beam, d)


## 물결 타기(배 하나)
func _ride(n: Node3D, h: float, ln: float, bm: float, d: float) -> void:
	var f := fwd(h)
	var r := Vector3(cos(h), 0, -sin(h))
	var p := n.position
	var a := _water(p + f * ln * 0.42)
	var b := _water(p - f * ln * 0.42)
	var l := _water(p - r * bm * 0.5)
	var e := _water(p + r * bm * 0.5)
	var mean := (a + b + l + e) * 0.25
	n.position.y = lerpf(p.y, mean + (maxf(maxf(a, b), maxf(l, e)) - mean) * 0.45, clampf(d * 5.0, 0, 1))
	n.rotation.x = lerp_angle(n.rotation.x, clampf(atan2(a - b, ln * 0.84) * 0.9, -0.14, 0.14), clampf(d * 3.0, 0, 1))
	n.rotation.z = lerp_angle(n.rotation.z, clampf(atan2(l - e, bm) * 0.7, -0.18, 0.18), clampf(d * 2.5, 0, 1))
	n.rotation.y = h


func _ring(c: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_mark.gdshader")
	m.set_shader_parameter("tint", c)
	n.material_override = m
	n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(n)
	return n


func _water(p: Vector3) -> float:
	return float(main._wave_height(Vector2(p.x, p.z), Time.get_ticks_msec() / 1000.0).h)

static func fwd(h: float) -> Vector3:
	return Vector3(-sin(h), 0, -cos(h))

static func head(v: Vector3) -> float:
	return atan2(-v.x, -v.z)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _gap() -> Vector3:
	return flat(foe.position - main.ship.position)

## 상대가 내 어느 옆면에 있나: ["L"·"R", 옆면 한가운데에서 벗어난 각]
static func beam_of(h: float, to: Vector3) -> Array:
	var r := wrapf(head(to) - h, -PI, PI)
	return ["R" if r < 0.0 else "L", absf(absf(r) - PI * 0.5)]

func _wind_f(id: String, h: float) -> float:   # 원판 windFactor + 배마다 다른 돛·노
	return Feel.wind(id, fwd(h).dot(Vector3(wind.x, 0, wind.y)))


# ---------- 조작 ----------
func _down(id: String) -> void:
	if phase == "duel":
		if hud.buttons[id].cd > 0.0:
			return
		match id:
			"evade":
				spec_t = special.dur        # 원판 고유 기술: 돌진 2.6초 · 방어 2초 · 회피 4초 · 연사 6초
				if special.id == "evade":
					evade_t = special.dur
				hud.cool("evade", special.cd)
				hud.fired("evade", 1.4)
				Sfx.play({"guard": "stamp", "rapid": "reload"}.get(special.id, "whoosh"))
				hud.say(L.t(special.name) + "!", Color(0.62, 0.90, 1.0), 1.0)
			"board":
				_grapple()
			_:
				var b := beam_of(main.ship_heading, _gap())
				if float(b[1]) > ARC:
					hud.say(L.t("NB_TURN"), Color(1.0, 0.86, 0.5), 1.0)
					return
				if _gap().length() > float(gun[0]) * M:   # 원판: 사거리 밖이면 쏘지 않는다
					hud.say(L.t("NB_FAR", {"n": int(float(gun[0]) * M)}), Color(1.0, 0.86, 0.5), 1.0)
					return
				hold = "-" if id == "fire" else id
				aim = 1.0 if counter_t > 0.0 else 0.0
	elif phase == "board":
		if id == "fire":
			_strike()
		elif rules.ready(rules.a, id):
			pick_skill = "" if pick_skill == id else id
			hud.fired(id, 0.5)


func _up(id: String) -> void:
	if phase == "duel" and hold != "" and (id == "fire" or id == hold):
		var s := "" if hold == "-" else hold
		hold = ""
		_broadside(true, s, aim)
		if counter_t > 0.0:
			counter_t = 0.0


# ---------- 포격 ----------
func _broadside(mine: bool, skill: String, q: float) -> void:
	var from: Node3D = main.ship if mine else foe
	var h: float = main.ship_heading if mine else foe_h
	var to: Node3D = foe if mine else main.ship
	var g: Array = gun if mine else foe_gun
	var b := beam_of(h, flat(to.position - from.position))
	if mine and (reload[b[0]] > 0.0 or flat(to.position - from.position).length() > float(g[0]) * M): return
	if float(b[1]) > ARC and mine:
		hud.say(L.t("NB_TURN"), Color(1.0, 0.86, 0.5), 1.0)
		return
	var x: Dictionary = rules.a if mine else rules.b
	var y: Dictionary = rules.b if mine else rules.a
	var v: Dictionary = rules.volley(x, y, skill, q)
	(reload if mine else foe_reload)[b[0]] = float(g[4]) * RELOAD
	var n := clampi(int(x.f.cannons), 2, 16)
	var guns: Array = [null]   # 포탄 하나하나가 어느 배에서 나가는가(선단 몫만큼 나눔)
	if mine:
		var own := int(GameState.ship_def().get("cannons", 4))
		guns = []
		for i in own: guns.append(null)
		for al in allies:
			for i in int(al.guns): guns.append(al)
	var sd := 1.0 if b[0] == "R" else -1.0
	var right := Vector3(cos(h), 0, -sin(h)) * sd
	var ln: float = main.ship_length if mine else foe_len
	var bm: float = main.ship_beam if mine else foe_beam
	shot_no += 1
	v["no"] = shot_no
	bag[shot_no] = {"n": n, "left": n, "h": 0.0, "c": 0.0, "mine": mine, "at": from.position if mine else warn.at}
	for i in n:
		var along := (float(i) / (n - 1) - 0.5) * ln * 0.56
		var o := from.position + fwd(h) * along + right * bm * 0.5 + Vector3(0, ln * 0.075, 0)
		var out := right
		var al: Variant = guns[i * guns.size() / n]
		if al != null:
			var ab := beam_of(al.h, flat(to.position - al.n.position))
			out = Vector3(cos(al.h), 0, -sin(al.h)) * (1.0 if ab[0] == "R" else -1.0)
			o = al.n.position + fwd(al.h) * randf_range(-0.28, 0.28) * float(al.len) + out * float(al.beam) * 0.5 + Vector3(0, float(al.len) * 0.075, 0)
		var dist := flat(to.position - o).length()
		var dur := float(g[1]) * 1.5 * clampf(dist / (float(g[0]) * M), 0.35, 1.6) + 0.22
		var delay := 0.075 * i + randf() * 0.03
		var tv: Vector3 = (fwd(foe_h) * foe_v) if mine else (fwd(main.ship_heading) * float(main.ship_speed))
		var aim_p: Vector3
		var sig: float
		if mine:   # 조준을 오래 모을수록 탄착이 모인다
			aim_p = to.position + tv * (dur + delay) + fwd(foe_h) * (float(i) / (n - 1) - 0.5) * foe_len * 0.6
			sig = dist * lerpf(0.17, 0.032, q)
		else:      # 적은 예고한 자리에 쏜다 → 벗어나면 빗나간다
			aim_p = warn.p + fwd(main.ship_heading) * (float(i) / (n - 1) - 0.5) * 16.0
			sig = 3.4 * (1.6 if dist > float(g[0]) * M else 1.0)
		aim_p += Vector3(randfn(0, sig), 0, randfn(0, sig))
		var gk: String = my_kind if mine else foe_kind
		var gs: Array = (my_guns if mine else foe_guns) if al == null else al.g
		if al != null: gk = Feel.gun(al.id)
		var mine_side := out.dot((Vector3(cos(h), 0, -sin(h)) if al == null else Vector3(cos(al.h), 0, -sin(al.h)))) > 0.0
		var on_side: Array = gs.filter(func(x): return (float(x.side) > 0.0) == mine_side)
		var gp: Dictionary = on_side[i % on_side.size()] if not on_side.is_empty() else {}
		if not gp.is_empty():
			o = (gp.n.get_parent() as Node3D).to_global(gp.mouth)
		var m: Node3D = fx.ball(skill, 0.20 * float(g[3]), gk)
		m.position = o
		m.visible = false
		balls.append({"n": m, "a": o, "b": aim_p, "t": -delay, "dur": dur, "arc": float(g[2]) * M * 0.25 * clampf(dist / (float(g[0]) * M), 0.3, 1.0), "gun": gp, "gk": gk, "big": 0.55 + 0.30 * float(g[3]), "v": v, "k": n, "mine": mine, "dir": out, "kind": skill, "skip": skill == "" and randf() < 0.22})
	if mine:
		var id := skill if skill != "" else "fire"
		hud.fired(id, 1.4)
		shake = maxf(shake, 0.6)


func _balls(d: float) -> void:
	for b in balls.duplicate():
		var was: float = b.t
		b.t += d
		if b.t < 0.0:
			continue
		if was < 0.0:   # 포구 섬광·연기·반동
			b.n.visible = true
			var up := Vector3(0, 0.9, 0) if b.gk == "mortar" else Vector3(0, 0.06, 0)
			if not b.gun.is_empty() and is_instance_valid(b.gun.n):
				b.a = (b.gun.n.get_parent() as Node3D).to_global(b.gun.mouth)   # 배가 움직인 만큼 포구도 옮겨 간다
				b.gun.kick = 1.0
			fx.muzzle(b.a, ((b.dir as Vector3) + up).normalized(), 1.0, b.gk)
			Sfx.play("cannon", (1.0 if b.mine else -2.0) - (4.0 if b.gk == "swivel" else 0.0), randf_range(0.95, 1.05) * {"swivel": 0.95, "culverin": 0.62, "mortar": 0.38, "carronade": 0.46, "steam_gun": 1.2}.get(b.gk, 0.54))
			if b.mine:
				shake = maxf(shake, 0.35)
				main.ship.rotation.z += 0.010 * (1.0 if main.ship.global_basis.x.dot(b.dir) > 0.0 else -1.0)
			else:
				foe.rotation.z += 0.010
		var k: float = b.t / b.dur
		var p: Vector3 = (b.a as Vector3).lerp(b.b + Vector3(0, 1.5, 0), k) + Vector3(0, 4.0 * b.arc * k * (1.0 - k), 0)
		b.n.position = p
		if b.kind == "chain_shot":
			b.n.rotation.y += d * 26.0
		if k >= 1.0:
			if b.skip and not _inside(b, p):   # 물수제비: 물을 차고 한 번 더 튄다(판정은 새 자리에서)
				b.skip = false
				var on: Vector3 = flat((b.b as Vector3) - (b.a as Vector3)).normalized()
				fx.splash(p, 0.5)
				Sfx.play("splash", -7.0, 1.5)
				b.a = Vector3(p.x, _water(p) + 0.4, p.z)
				b.b = b.a + on * randf_range(9.0, 15.0)
				b.t = 0.0
				b.dur = 0.34
				b.arc = 2.6
				continue
			_land(b, p)
			b.n.queue_free()
			balls.erase(b)


func _inside(b: Dictionary, p: Vector3) -> bool:
	var tgt: Node3D = foe if b.mine else main.ship
	var h: float = foe_h if b.mine else float(main.ship_heading)
	var rel := flat(p - tgt.position)
	return absf(rel.dot(fwd(h))) < (foe_len if b.mine else float(main.ship_length)) * 0.47 + 0.6 and absf(rel.dot(Vector3(cos(h), 0, -sin(h)))) < (foe_beam if b.mine else float(main.ship_beam)) * 0.5 + 1.8


func _land(b: Dictionary, p: Vector3) -> void:
	var tgt: Node3D = foe if b.mine else main.ship
	var ln: float = foe_len if b.mine else float(main.ship_length)
	var hit: bool = _inside(b, p) and not (b.mine and gone_t > 0.0)
	var acc: Dictionary = bag.get(b.v.no, {"h": 0.0, "c": 0.0, "left": 1, "mine": b.mine, "at": Vector3.ZERO})
	if hit and phase in ["duel", "grapple"]:
		if not b.mine and special.id == "guard" and spec_t > 0.0:   # 원판 2초 철벽: 피해를 막고 불티만
			fx.clang(p, -(b.dir as Vector3))
			Sfx.play("armor", 3.0, 0.8)
			acc["guard"] = true
			acc.left -= 1
			if acc.left <= 0:
				bag.erase(b.v.no)
				hud.say(L.t("NB_GUARDED"), Color(0.62, 0.90, 1.0), 1.0)
			return
		var y: Dictionary = rules.b if b.mine else rules.a
		var h0 := float(y.f.hull)
		var c0 := float(y.f.crew)
		rules.hit(y, b.v, b.k)
		acc.h += h0 - float(y.f.hull)
		acc.c += c0 - float(y.f.crew)
		var hx := cos(foe_h) if b.mine else cos(main.ship_heading)   # 맞은 쪽 뱃전 겉면에 자국이 남게
		var hz := -sin(foe_h) if b.mine else -sin(main.ship_heading)
		var out := Vector3(hx, 0, hz)
		if out.dot(b.dir) > 0.0: out = -out
		var hb: float = foe_beam if b.mine else float(main.ship_beam)
		var ax := Vector3(-out.z, 0, out.x)
		var rel := flat(p - tgt.position)
		fx.hit(tgt.position + ax * rel.dot(ax) + out * hb * 0.48 + Vector3(0, ln * randf_range(0.04, 0.10), 0), out, tgt)
		Sfx.play("hull_hit", 5.0, randf_range(0.85, 1.1))
		if not b.mine:
			hud.hurt = maxf(hud.hurt, 0.7)
			shake = maxf(shake, 1.0)
			if OS.has_feature("mobile"):
				Input.vibrate_handheld(40)
	else:
		_shot_water(p, b.mine)
		fx.splash(p, 0.5 if b.kind == "grapeshot" else float(b.big))
		Sfx.play("sea_splash", -2.0, randf_range(0.85, 1.1))
	acc.left -= 1
	if acc.left <= 0:   # 마지막 한 발까지 떨어진 뒤 합계를 한 번에
		bag.erase(b.v.no)
		if acc.mine and acc.h + acc.c >= 0.5: goal.good = int(goal.good) + 1
		if acc.h + acc.c >= 0.5:
			var sp: Vector2 = main.cam.unproject_position(tgt.position + Vector3(0, ln * 0.4, 0))
			hud.pop_text(sp, "-%d" % roundi(acc.h), Color(1.0, 0.84, 0.44) if acc.mine else Color(1.0, 0.40, 0.30))
			if acc.c >= 0.5:
				hud.pop_text(sp + Vector2(0, 34), L.t("NB_CREW", {"n": roundi(acc.c)}), Color(0.72, 0.88, 1.0))
		elif acc.mine:
			hud.say(L.t("NB_MISS"), Color(0.8, 0.86, 0.94), 0.9)
		if not acc.mine and acc.h + acc.c < 0.5 and flat(main.ship.position - (acc.at as Vector3)).length() >= 4.0 * M:   # 원판: 가만히 있다 빗나간 것은 반격 틈이 아니다
			goal.dodge = int(goal.dodge) + 1
			counter_t = COUNTER   # 원판: 피해 냈으면 반격 틈
			hud.say(L.t("NB_COUNTER"), Color(0.50, 1.0, 0.62), 1.6)
			Sfx.play("win", -10.0, 1.4)
	_bars()


## 많이 상한 배: 연기 → 불
func _wounds() -> void:
	for w in [["a", main.ship, main.ship_length], ["b", foe, foe_len]]:
		var f: Dictionary = (rules.a if w[0] == "a" else rules.b).f
		var k := float(f.hull) / float(f.maxHull)
		var lv := 2 if k < 0.30 else (1 if k < 0.60 else 0)
		if w[0] == "b" and beast: continue
		if lv > int(smoked.get(w[0], 0)):
			smoked[w[0]] = lv
			var z := randf_range(-0.25, 0.25) * float(w[2])
			main.cinema._puff(Vector3(0, float(w[2]) * 0.10, z), 26, 3.6, Vector2(3, 6), Vector2(2.5, 6.0), [Color(0.2, 0.18, 0.17, 0.0), Color(0.12, 0.11, 0.11, 0.55), Color(0.10, 0.10, 0.11, 0.0)], false, 1.2, w[1])
			if lv == 2:
				main.cinema._puff(Vector3(0, float(w[2]) * 0.08, -z), 30, 1.0, Vector2(3, 6.5), Vector2(1.4, 3.0), [Color(1.0, 0.86, 0.42, 0.95), Color(1.0, 0.42, 0.10, 0.75), Color(0.35, 0.05, 0.02, 0.0)], true, 1.6, w[1])
				if w[0] == "b":
					hud.say(L.t("NB_BURN"), Color(1.0, 0.66, 0.34), 1.4)


# ---------- 매 프레임(main 물리 끝에서) ----------
func _drive(d: float) -> void:
	d = minf(d, 0.05)
	t += d
	match phase:
		"duel": _duel(d)
		"grapple": _pull(d)
		"board": _board(d)
		"sink": _sink(d)
	_float_foe(d)
	_balls(d)
	_recoil(d)
	_wounds()
	_camera(d)


var turn_v := 0.0
var helm_t := 0.0
# ---------- 동료가 알아서 거든다(오너 2026-12-28 01:13 "누르는 게 아니라 자동 지원"). 피해 수치는 건드리지 않고 배 다루기만 돕는다 ----------
var helpers: Array = []      # [{id, st, at}]
func _crew_up() -> void:
	helpers = []
	var S = GameState.Saga
	var seat := {}
	for st in GameState.saga.stations: seat[str(GameState.saga.stations[st])] = str(st)
	for id in GameState.saga.companions:
		var st: String = seat.get(str(id), str(S.data().seat.get(str(id), "")))
		if st == "" or helpers.any(func(q): return q.st == st) or helpers.size() >= 4: continue
		helpers.append({"id": str(id), "st": st, "at": 5.0 + helpers.size() * 4.0})

func _mates(d: float) -> void:
	for q in helpers:
		q.at -= d
		if q.at > 0.0: continue
		var used := false
		match q.st:
			"gunner":   # 재장전을 끝내 준다
				for k in ["L", "R"]:
					if float(reload[k]) > 1.2:
						reload[k] = 0.0
						used = true
			"helm":   # 포격이 예고되면 배를 빠르게 튼다
				if not warn.is_empty():
					helm_t = 3.0
					main.ship_speed *= 1.15
					used = true
			"scholar":   # 탄이 떨어질 때를 더 일찍 읽어 준다
				if warn.has("t") and float(warn.t) > 0.5:
					warn.t = float(warn.t) + 0.45
					used = true
			"mate":   # 돛줄을 노려 적 배를 늦춘다
				if _gap().length() < 60.0 and foe_slow <= 0.0:
					foe_slow = 4.0
					used = true
			"boatswain":   # 고유 기술을 곧바로 다시 쓰게
				if hud.buttons.evade.cd > 3.0:
					hud.buttons.evade.cd = 0.0
					used = true
			"surgeon":   # 어지럼·끌림을 풀고 기술을 한 박자 앞당긴다
				if daze_t > 0.0 or drag_t > 0.0 or slow_t > 0.0 or rules.a.cd.values().any(func(v): return int(v) > 0):
					daze_t = 0.0
					drag_t = 0.0
					slow_t = 0.0
					for k in rules.a.cd: rules.a.cd[k] = maxi(0, int(rules.a.cd[k]) - 1)
					used = true
		if not used:
			q.at = 0.4
			continue
		q.at = 20.0
		for o in helpers: o.at = maxf(o.at, 3.0)   # 한꺼번에 나서지 않는다
		_cut_in(q)
		break

func _cut_in(q: Dictionary) -> void:   # 얼굴이 옆에서 들어와 한마디
	var nar := UISkin.small()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.plate(true))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var f := TextureRect.new()
	f.texture = Faces.crew(q.id)
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	f.clip_contents = true
	f.custom_minimum_size = Vector2.ONE * (46.0 if nar else 72.0)
	h.add_child(f)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	for w in [[str(GameState.Saga.comp(q.id).get("name", "")) + " · " + L.t("NB_SP_" + str(q.st).to_upper()), 14 if nar else 20, Color(0.60, 0.94, 1.0)], [L.t("NB_SL_" + str(q.st).to_upper()), 12 if nar else 17, Color(1.0, 0.95, 0.84)]]:
		var l := Label.new()
		l.text = w[0]
		l.add_theme_font_size_override("font_size", w[1])
		l.add_theme_color_override("font_color", w[2])
		v.add_child(l)
	add_child(p)
	p.reset_size()
	var y := 146.0 if nar else 200.0
	p.position = Vector2(-p.size.x - 20.0, y)
	var tw := p.create_tween()
	tw.tween_property(p, "position:x", 12.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.9)
	tw.tween_property(p, "position:x", -p.size.x - 20.0, 0.25)
	tw.tween_callback(p.queue_free)
	Sfx.play("ring", 0.0)


func _duel(d: float) -> void:
	var ship: Node3D = main.ship
	var gap := _gap()
	var dist := gap.length()
	fight_t += d
	evade_t -= d
	spec_t -= d
	var dash: bool = special.id == "dash" and spec_t > 0.0
	counter_t -= d
	for k in ["L", "R"]:
		reload[k] = maxf(0.0, reload[k] - d * (2.5 if special.id == "rapid" and spec_t > 0.0 else 1.0))   # 원판 연사: 재장전 0.4배
		foe_reload[k] = maxf(0.0, foe_reload[k] - d)
	# 패드 방향은 화면 기준. 입력이 있을 때는 자동 조타보다 우선한다.
	var st: Vector2 = hud.stick.limit_length(1.0)
	var steering := st.length() > 0.12
	throttle = st.length() if steering else 0.0
	turn_v = 0.0
	if steering:
		var right := flat(main.cam.global_basis.x).normalized()
		if daze_t > 0.0: st.x = -st.x
		var wish: Vector3 = right * st.x + Vector3.UP.cross(right) * st.y
		var rate: float = Feel.turn(my_id) * (1.73 if evade_t > 0.0 else 1.0) * (1.35 if helm_t > 0.0 else 1.0)
		var delta_h := angle_difference(main.ship_heading, head(wish))
		turn_v = -clampf(delta_h / maxf(d, 0.0001), -rate, rate)
		main.ship_heading -= turn_v * d
		throttle *= maxf(0.0, cos(delta_h))
	main.lean = turn_v
	helm_t -= d
	_mates(d)
	if steering: pass
	elif dash:   # 돌진: 뱃머리를 적에게
		main.ship_heading = rotate_toward(main.ship_heading, head(gap), d * 1.4)
	elif dist < 80.0:
		var w1 := head(gap) + PI * 0.5
		var w2 := head(gap) - PI * 0.5
		var w := w1 if absf(wrapf(w1 - main.ship_heading, -PI, PI)) < absf(wrapf(w2 - main.ship_heading, -PI, PI)) else w2
		main.ship_heading = rotate_toward(main.ship_heading, w, d * 0.26 * smoothstep(0.02, 0.35, absf(wrapf(w - main.ship_heading, -PI, PI))))
	var top := (12.0 + float(rules.a.f.speed) * 1.2) * M * 0.62
	main.ship_speed = move_toward(main.ship_speed, top * (1.0 if dash else throttle) * _wind_f(my_id, main.ship_heading) * (1.0 - float(rules.a.speedDebuff)) * (2.0 if dash else (1.3 if evade_t > 0.0 else 1.0)) * (0.62 if slow_t > 0.0 else 1.0) * (0.65 if drag_t > 0.0 else 1.0), d * 5.0)
	# 적: 원판처럼 거리를 재며 옆면을 대고 맴돈다
	var bear := head(-gap)
	var pref := 66.0 * M
	var want := bear + (0.15 if dist > pref + 16.0 else (-1.9 if dist < pref - 22.0 else 1.45))
	foe_h = rotate_toward(foe_h, want, d * 0.42)
	foe_v = move_toward(foe_v, (17.0 if dist > pref else 11.0) * M * 0.62 * float(rules.b.f.speed) / 7.0 * _wind_f(foe_id, foe_h) * (1.0 - float(rules.b.speedDebuff)) * (0.62 if foe_slow > 0.0 else 1.0), d * 4.0)
	foe.position += fwd(foe_h) * foe_v * d
	var touch: float = (main.ship_beam + foe_beam) * 0.5 + 1.5   # 배끼리 뚫고 지나가지 않게
	if dist < touch:
		foe.position += gap.normalized() * (touch - dist)
	ship.position += sea.push(ship.position, main.ship_beam)   # 섬·암초
	foe.position += sea.push(foe.position, foe_beam)
	# 적 포격: 예고 → 발사
	if legend != "":
		_legend(d, dist)
	elif warn.is_empty():
		var b := beam_of(foe_h, -gap)
		if t > 2.4 and float(b[1]) < ARC and foe_reload[b[0]] <= 0.0 and dist < float(foe_gun[0]) * M:
			var fly := float(foe_gun[1]) * 1.5 * clampf(dist / (float(foe_gun[0]) * M), 0.35, 1.6) + 0.22
			warn = {"t": WINDUP, "at": ship.position, "p": flat(ship.position + fwd(main.ship_heading) * float(main.ship_speed) * (WINDUP + fly))}
			hud.say(L.t("NB_WARN"), Color(1.0, 0.42, 0.30), 0.9)
			Sfx.play("bell", -2.0, 1.7)
	else:
		warn.t -= d
		if warn.t <= 0.0:
			_broadside(false, rules.pick(rules.b, "ranged"), rules.rng.call())
			warn = {}
	ring_n.visible = not warn.is_empty()
	if ring_n.visible:
		_mark(ring_n, warn.p, RING if legend == "" else _hit_r(), 1.0 - float(warn.t) / WINDUP)
	# 조준
	var ready: bool
	# 기본 포격은 같은 포대가 조준을 마치면 발사. 수동 기술과 반격이 우선.
	var target := _gap()
	var mb := beam_of(main.ship_heading, target)
	ready = reload[mb[0]] <= 0.0
	if hold == "" and ready and gone_t <= 0.0 and float(mb[1]) < ARC and target.length() < float(gun[0]) * M:
		if auto_side != mb[0]:
			auto_side = mb[0]
			auto_aim = 0.0
		auto_aim = minf(1.0, auto_aim + d / 1.1)
		if auto_aim >= 1.0 or counter_t > 0.0:
			_broadside(true, "", 1.0)
			counter_t = 0.0
			auto_aim = 0.0
			ready = false
	else:
		auto_aim = 0.0
	if hold != "":
		aim = minf(1.0, aim + d / 1.1)
		if float(mb[1]) > ARC:
			hold = ""
	aim_n.visible = hold != ""
	if aim_n.visible:
		_mark(aim_n, flat(foe.position + fwd(foe_h) * foe_v * 0.8), maxf(5.0, dist * lerpf(0.17, 0.032, aim) * 1.7), aim)
	hud.gauge = aim if hold != "" else auto_aim
	arc_n.position = Vector3(ship.position.x, _water(ship.position) + 0.6, ship.position.z)
	arc_n.rotation.y = main.ship_heading
	var fullr := float(gun[4]) * RELOAD
	var arm := arc_n.material_override as ShaderMaterial
	arm.set_shader_parameter("load", Vector2(1.0 - float(reload.L) / fullr, 1.0 - float(reload.R) / fullr))
	arm.set_shader_parameter("show", 1.0 if hold != "" else 0.55)
	_items(d)
	for id in hud.buttons:
		var bt: Dictionary = hud.buttons[id]
		if id in ["evade", "board"]:
			continue
		if not bt.held:
			bt.on = float(mb[1]) < ARC and dist < float(gun[0]) * M and (id == "fire" or rules.ready(rules.a, id))
			bt.num = str(int(rules.a.cd.get(id, 0))) if id != "fire" and int(rules.a.cd.get(id, 0)) > 0 else ""
		if not ready and bt.cd < reload[mb[0]] - 0.05:
			hud.cool(id, reload[mb[0]])
			bt.cd_max = float(gun[4]) * RELOAD
		elif ready and bt.cd > 0.0:
			bt.cd = minf(bt.cd, 0.01)
	var close := dist < 30.0
	if close and not hud.buttons.board.show:
		hud.buttons.board.glint = 0.0
		hud.say(L.t("NB_CLOSE"), Color(1.0, 0.86, 0.5), 1.4)
	hud.buttons.board.show = close
	var cv: Vector2 = main.cam.unproject_position(ship.position + Vector3(wind.x, 0, wind.y) * 5.0) - main.cam.unproject_position(ship.position)
	hud.wind = Vector3(cv.x, cv.y, 1.0)
	hud.sides[0].tag = L.t("NB_SAIL", {"n": roundi(throttle * 100.0)})
	hud.sides[1].tag = "%dm" % int(dist)
	# 멀리 벗어나 버티면 한 번 도망을 시도(원판 확률)
	far_t = far_t + d if dist > 175.0 else 0.0
	if far_t > 2.5 and not flee_tried:
		flee_tried = true
		if rules.rng.call() < rules.flee_chance():
			_end(["draw", "fled"])
		else:
			hud.say(L.t("NB_CAUGHT"), Color(1.0, 0.5, 0.35), 2.0)
			foe.position = ship.position + gap.normalized() * 70.0
	var o: Array = rules.down()
	if not o.is_empty() and balls.is_empty():
		_end(o)


## 전설의 공격(원판 Bosses.Patterns): 단계마다 이름·넓이·간격·앞지름이 다르다. 붉은 원이 뜨고 0.9초 뒤 그 안에 있으면 맞는다.
func _hit_r() -> float:   # 원판 NavalFeel.radius: 회피 중이면 11/20
	return (0.55 if evade_t > 0.0 else 1.0) * float(warn.r) * M

func _legend(d: float, dist: float) -> void:
	pull_t -= d
	drag_t -= d
	daze_t -= d
	gone_t -= d
	next_hit -= d
	if pull_t > 0.0 and dist > 40.0 * M:   # 소용돌이에 끌려간다
		main.ship.position += _gap().normalized() * minf(8.0 * M * d, dist - 40.0 * M)
	var ph := Legends.phase(float(rules.b.f.hull) / float(rules.b.f.maxHull))
	if ph > stage_no and float(rules.b.f.hull) > 0.0:
		stage_no = ph
		next_hit = maxf(next_hit, 0.5)
		hud.say(L.t("LG_PHASE", {"n": ph, "name": Legends.tx(legend, "p%d" % ph)}), Color(1.0, 0.76, 0.41), 2.2)
		hud.tip = L.t("LG_PHASE", {"n": ph, "name": Legends.tx(legend, "p%d" % ph)})
		shake = maxf(shake, 1.2)
		Sfx.play("bell", -2.0, 0.6)
		if beast: beast.rage(ph)
	if warn.is_empty():
		if next_hit <= 0.0 and dist < 105.0 * M:
			var p := Legends.pattern(legend, stage_no)
			next_hit = float(p.interval)
			warn = {"t": WINDUP, "at": main.ship.position, "r": float(p.radius), "ph": stage_no, "p": flat(main.ship.position + fwd(main.ship_heading) * float(main.ship_speed) * float(p.lead))}
			hud.say(Legends.tx(legend, "p%d" % stage_no) + "!", Color(1.0, 0.59, 0.41), 0.9)
			Sfx.play("bell", -2.0, 1.7)
			if beast: beast.strike(stage_no, warn.p, WINDUP, float(p.radius) * M)
			else: _salvo(warn.p, float(p.radius) * M)
			if legend == "sea_serpent" and stage_no == 3:
				gone_t = 0.9
			elif legend == "ghost_ship" and stage_no == 2:
				gone_t = 0.9
			elif legend == "siren" and stage_no == 3:   # 환영 둘: 다치지 않는 가짜 원
				var cross := Vector3(cos(main.ship_heading), 0, -sin(main.ship_heading))
				for s in [-1.0, 1.0]:
					var g := _ring(Color(0.86, 0.36, 0.80))
					decoys.append([g, flat(warn.p + cross * float(p.radius) * M * 2.2 * s), WINDUP, float(p.radius) * M])
	else:
		warn.t -= d
		if warn.t <= 0.0: _legend_hit()
	for q in decoys.duplicate():
		q[2] -= d
		_mark(q[0], q[1], q[3], 1.0 - q[2] / WINDUP)
		if q[2] <= 0.0:
			q[0].queue_free()
			decoys.erase(q)
	if t > 200.0 and balls.is_empty(): _end(["draw", "stalemate"])


func _legend_hit() -> void:
	var w := warn
	var r := _hit_r()
	warn = {}
	var hit := flat(main.ship.position - (w.p as Vector3)).length() <= r
	for i in 7:   # 떨어진 자리의 물기둥
		var a := TAU * i / 7.0
		var q: Vector3 = w.p + Vector3(cos(a), 0, sin(a)) * r * (0.0 if i == 0 else randf_range(0.35, 0.9))
		q.y = _water(q)
		fx.splash(q, 1.5 if i == 0 else 0.7)
	Sfx.play("splash", 0.0, 0.6)
	shake = maxf(shake, 0.7)
	if legend == "sea_serpent" and int(w.ph) == 3:   # 배 밑을 지나 반대편으로
		foe.position = main.ship.position - _gap()
		fx.splash(foe.position, 1.6)
	if not hit:
		hud.say(L.t("LG_DODGE"), Color(0.62, 0.90, 1.0), 0.8)
		return
	if special.id == "guard" and spec_t > 0.0:
		fx.clang(main.ship.position + Vector3(0, 3, 0), Vector3.UP)
		hud.say(L.t("NB_GUARDED"), Color(0.62, 0.90, 1.0), 1.0)
		return
	var f: Dictionary = rules.b.f
	var n: float = float(f.cannons) * 1.6 * float(f.cannonMult) * (0.85 + 0.3 * float(rules.rng.call())) * float(Legends.data().sim.volley)
	rules.a.f.hull = maxf(0.0, float(rules.a.f.hull) - n)
	rules.a.f.crew = maxf(1.0, float(rules.a.f.crew) - n * 0.06)
	hud.hurt = maxf(hud.hurt, 0.8)
	shake = maxf(shake, 1.6)
	fx.hit(main.ship.position + Vector3(0, 3, 0), Vector3.UP, main.ship)
	hud.pop_text(main.cam.unproject_position(main.ship.position + Vector3(0, main.ship_length * 0.4, 0)), "-%d" % roundi(n), Color(1.0, 0.40, 0.30))
	if OS.has_feature("mobile"): Input.vibrate_handheld(60)
	match "%s%d" % [legend, int(w.ph)]:
		"kraken3":
			pull_t = 2.0
			hud.say(L.t("LG_PULL"), Color(0.51, 0.82, 1.0), 1.4)
		"kraken4":
			main.cinema._puff(Vector3(0, 3, 0), 40, 3.0, Vector2(2, 5), Vector2(4, 9), [Color(0.02, 0.02, 0.03, 0.0), Color(0.02, 0.02, 0.03, 0.8), Color(0.05, 0.05, 0.06, 0.0)], false, 6.0, main.ship)
		"sea_serpent2":
			drag_t = 2.0
			hud.say(L.t("LG_COIL"), Color(0.51, 0.82, 1.0), 1.4)
		"siren2":
			daze_t = 2.0
			hud.say(L.t("LG_DAZE"), Color(1.0, 0.67, 0.86), 1.4)
	_bars()


## 배를 탄 전설: 예고한 자리로 포화가 날아간다(맞고 안 맞고는 붉은 원이 정한다)
func _salvo(at: Vector3, r: float) -> void:
	for i in mini(foe_guns.size(), 8):
		var gp: Dictionary = foe_guns[i]
		if not is_instance_valid(gp.n): continue
		var o: Vector3 = (gp.n.get_parent() as Node3D).to_global(gp.mouth)
		var out := (at - o)
		out.y = 0.0
		get_tree().create_timer(0.05 * i).timeout.connect(func():
			if phase != "duel" or not is_instance_valid(fx): return
			fx.muzzle(o, (out.normalized() + Vector3(0, 0.1, 0)).normalized(), 1.0, foe_kind)
			gp.kick = 1.0
			Sfx.play("cannon", -4.0, randf_range(0.7, 0.8)))


func _recoil(d: float) -> void:
	for l in [my_guns, foe_guns] + allies.map(func(a): return a.g):
		for g in l:
			if g.kick > 0.0 and is_instance_valid(g.n):   # 뒤로 확 밀렸다가 천천히 제자리
				g.kick = maxf(0.0, float(g.kick) - d * 0.9)
				var back: float = 0.75 * smoothstep(0.0, 0.85, g.kick)
				g.n.position = (g.n.get_meta("home") as Vector3) - Vector3(float(g.side) * back, 0, 0)


# ---------- 바다에 떠다니는 것(원판 NavalArenaProps 규칙) ----------
## 11초(폰 13초)마다 하나, 셋까지, 30초 뒤 사라짐. 물병=기술 5초 빨리 · 기뢰=닿으면 1.2초 느림 · 폭발통=포탄이나 배가 닿으면 1.4초 뒤 폭발, 12스터드 안이면 고유 기술(적은 장전)이 1.8초 늦음
func _items(d: float) -> void:
	slow_t -= d
	foe_slow -= d
	next_item -= d
	if next_item <= 0.0:
		next_item = 13.0 if UISkin.small() else 11.0
		if items.size() < 3:
			item_no += 1
			_drop("water" if whole else ["water", "mine", "barrel"][(item_no - 1) % 3])
	for it in items.duplicate():
		it.t += d
		var n: Node3D = it.n
		if it.kind == "mine":
			n.position += (it.drift as Vector3) * d
		n.position.y = _water(n.position) + (0.85 if it.kind != "water" else 0.75) + sin(t * 1.9 + float(it.ph)) * 0.16
		n.rotation = Vector3(sin(t * 1.3 + float(it.ph)) * 0.22, n.rotation.y + d * 0.25, sin(t * 1.1 + float(it.ph)) * 0.22)
		it.tag.position = main.cam.unproject_position(n.position + Vector3(0, 3.6, 0)) - Vector2(80, 14)
		it.tag.visible = not main.cam.is_position_behind(n.position)
		var mine_touch := _touch(main.ship.position, float(main.ship_heading), main.ship_length, n.position, 1.4)
		var foe_touch := _touch(foe.position, foe_h, foe_len, n.position, 1.4)
		if it.kind == "water":
			if flat(n.position - main.ship.position).length() < maxf(12.0 * M, main.ship_length * 0.30):
				var cut := 0.0
				for id in hud.buttons:
					if id in ["evade"]:
						var was: float = hud.buttons[id].cd
						hud.buttons[id].cd = maxf(0.0, was - 5.0)
						cut = maxf(cut, was - float(hud.buttons[id].cd))
				hud.say(L.t("NB_BOTTLE", {"n": "%.0f" % cut}) if cut > 0.05 else L.t("NB_BOTTLE0"), Color(0.60, 0.94, 1.0), 1.4)
				Sfx.play("win", -8.0, 1.5)
				fx.splash(n.position, 0.45)
				_take(it)
		elif it.kind == "mine":
			if mine_touch or foe_touch:
				if mine_touch:
					slow_t = 1.2
					shake = 1.2
					hud.hurt = 0.5
				else:
					foe_slow = 1.2
				hud.say(L.t("NB_MINE" if mine_touch else "NB_MINE_FOE"), Color(1.0, 0.68, 0.52), 1.4)
				fx.blast(n.position, 0.7)
				Sfx.play("shot", -2.0, 0.5)
				_take(it)
		else:
			if (mine_touch or foe_touch) and it.fuse < 0.0:
				_light(it)
			if it.fuse >= 0.0:
				it.fuse -= d
				(it.glow as OmniLight3D).light_energy = 3.0 + 3.0 * sin(t * 30.0)
				if it.fuse < 0.0:
					fx.blast(n.position, 1.25)
					Sfx.play("shot", 2.0, 0.42)
					shake = maxf(shake, 1.0)
					if _touch(main.ship.position, float(main.ship_heading), main.ship_length, n.position, 12.0 * M):
						hud.cool("evade", maxf(float(hud.buttons.evade.cd), 1.8))
						hud.say(L.t("NB_BARREL_ME"), Color(1.0, 0.80, 0.46), 1.4)
						shake = 1.8
					elif _touch(foe.position, foe_h, foe_len, n.position, 12.0 * M):
						for k in foe_reload:
							foe_reload[k] = maxf(foe_reload[k], 1.8)
						hud.say(L.t("NB_BARREL_FOE"), Color(0.62, 1.0, 0.66), 1.4)
					_take(it)
					continue
		if it.t > 30.0 and it.fuse < 0.0 and items.has(it):
			_take(it)


static func _touch(p: Vector3, h: float, ln: float, at: Vector3, r: float) -> bool:   # 원판 touches: 뱃길 방향 알약 모양
	var v := flat(at - p)
	var half := clampf(ln * 0.16, 2.8, 5.6)
	var along := maxf(0.0, absf(v.dot(fwd(h))) - maxf(0.0, ln * 0.5 - half))
	var cross := v.dot(Vector3(cos(h), 0, -sin(h)))
	return along * along + cross * cross <= (half + r) * (half + r)


func _light(it: Dictionary) -> void:
	it.fuse = 1.4
	it.tag.text = "!!"
	it.tag.add_theme_color_override("font_color", Color(1.0, 0.5, 0.36))
	hud.say(L.t("NB_BARREL"), Color(1.0, 0.72, 0.40), 1.3)
	Sfx.play("bell", -5.0, 1.3)

## 내 포탄이 물에 떨어진 자리에 폭발통이 있으면 불이 붙는다
func _shot_water(p: Vector3, mine: bool) -> void:
	if mine:
		for it in items:
			if it.kind == "barrel" and it.fuse < 0.0 and flat(it.n.position - p).length() < 3.2:
				_light(it)
				return


func _take(it: Dictionary) -> void:
	items.erase(it)
	it.n.queue_free()
	it.tag.queue_free()


func _drop(kind: String) -> void:
	for it in items:
		if it.kind == kind:
			return
	var h: float = main.ship_heading
	var right := Vector3(cos(h), 0, -sin(h))
	var p: Vector3 = flat(main.ship.position) + (fwd(h) * randf_range(55, 85) + right * randf_range(-38, 38)) * M
	if flat(p - foe.position).length() < 24.0 * M or sea.push(p, 3.0) != Vector3.ZERO:
		return
	var n: Node3D = {"water": Kit.bottle, "mine": Kit.mine, "barrel": Kit.barrel}[kind].call()
	n.scale = Vector3.ONE * 1.7
	n.position = p
	stage.add_child(n)
	var c: Color = {"water": Color(0.58, 0.94, 1.0), "mine": Color(1.0, 0.60, 0.48), "barrel": Color(1.0, 0.85, 0.48)}[kind]
	var g := OmniLight3D.new()
	g.light_color = c
	g.light_energy = 1.6
	g.omni_range = 9.0
	g.position.y = 1.6
	n.add_child(g)
	var tag := Label.new()
	tag.text = L.t("NB_IT_" + kind.to_upper())
	tag.size = Vector2(160, 28)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 14 if UISkin.small() else 18)
	tag.add_theme_color_override("font_color", c)
	tag.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10))
	tag.add_theme_constant_override("outline_size", 6)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)
	items.append({"kind": kind, "n": n, "tag": tag, "t": 0.0, "ph": randf() * TAU, "fuse": -1.0, "glow": g, "drift": (-fwd(h) * 6.0 + right * randf_range(-1, 1)) * M if kind == "mine" else Vector3.ZERO})


func _mark(n: MeshInstance3D, p: Vector3, r: float, k: float) -> void:
	n.position = Vector3(p.x, _water(p) + 0.5, p.z)
	n.scale = Vector3(r, 1, r)
	(n.material_override as ShaderMaterial).set_shader_parameter("fill", k)


func _float_foe(d: float) -> void:
	if phase == "sink" and outcome[0] == "a" and str(outcome[1]) == "sunk":
		foe.rotation.y = foe_h
	elif beast:
		var face := head(-_gap()) + (0.0 if legend in ["kraken", "charybdis"] or Beast.LONG.has(legend) else 0.55)   # 괴물은 늘 내 배를 마주 본다
		foe.rotation = Vector3(0, lerp_angle(foe.rotation.y, face, clampf(d * 1.1, 0.0, 1.0)) if t > 0.2 else face, 0)
		foe.position.y = 0.0
		beast.tick(d, float(foe_v))
	else:
		_ride(foe, foe_h, foe_len, foe_beam, d)
	_sail_allies(d)
	if key:
		key.position = foe.position - _gap().normalized() * 26.0 + Vector3(0, 22, 0)
	if beast and is_instance_valid(rim):
		key.position = foe.position - _gap().normalized().rotated(Vector3.UP, 0.8) * 38.0 + Vector3(0, 40.0 if legend in ["sea_dragon_king", "imugi"] else 26.0, 0)
		key.light_energy = 26.0 if legend in ["sea_dragon_king", "imugi"] else 15.0
		rim.position = foe.position + _gap().normalized().rotated(Vector3.UP, 0.5) * 24.0 + Vector3(0, 20, 0)
	var glow := 0.0 if warn.is_empty() else 1.0 - float(warn.t) / WINDUP   # 쏘기 직전 포문이 달아오른다
	var bs := str(beam_of(foe_h, -_gap())[0])
	for q in ports:
		(q[0] as StandardMaterial3D).albedo_color.a = move_toward((q[0] as StandardMaterial3D).albedo_color.a, glow * 0.95 if q[1] == bs else 0.0, d * 5.0)
	for f in flag_mats:
		f.global_rotation = Vector3(0, -Vector2(wind.x, wind.y).angle(), 0)


const Eye = preload("res://scripts/battle_eye.gd")
var view_eye: Node
var deck_look := Vector3.ZERO

# ---------- 이번 목표와 별(지상전과 같은 규칙 · 표시만, 보상은 그대로) ----------
var goal := {}
func _pick_goal() -> void:
	var l := ["speed", "untouched", "dodge", "tight"]
	fight_t = 0.0
	goal = {"kind": l[randi() % l.size()], "limit": 100 if legend == "" else 240, "dodge": 0, "shots": 0, "good": 0}
	get_tree().create_timer(3.0).timeout.connect(func():
		if is_instance_valid(hud) and phase == "duel": hud.say(L.t("LB_AIM", {"t": _goal_text()}), Color(0.72, 0.92, 1.0), 3.0))

func _goal_text() -> String:
	return L.t("NB_GOAL_" + str(goal.kind).to_upper(), {"n": goal.limit})

func goal_stars() -> Array:   # [별, 이뤘나]
	var hp: float = float(rules.a.f.hull) / float(rules.a.f.maxHull)
	var ok: bool = {"speed": fight_t <= goal.limit, "untouched": hp >= 0.7, "dodge": int(goal.dodge) >= 3, "tight": int(goal.good) >= 4}[goal.kind]
	return [1 + int(ok) + int(fight_t <= goal.limit * 1.5 and hp >= 0.5), ok]
var fight_t := 0.0


func _camera(d: float) -> void:
	var cam: Camera3D = main.cam
	var s: Vector3 = main.ship.position
	var gap := _gap()
	var to := gap.normalized() if gap.length() > 0.5 else Vector3.FORWARD
	var eye: Vector3
	var look: Vector3
	var fov := 56.0
	if phase in ["grapple", "board"]:   # 두 갑판 사이로 낮게
		var a := t * 0.10
		var along := fwd(main.ship_heading)
		eye = s + gap * 0.5 + along * (44.0 * cos(a + 0.5)) - to * (34.0 * sin(a + 0.5)) + Vector3(0, 21.0 + sin(t * 0.4), 0)
		look = s + gap * 0.5 + Vector3(0, 4.5, 0)
		fov = 52.0
	elif phase in ["sink", "result"]:
		var tgt: Vector3 = foe.position if outcome.is_empty() or outcome[0] != "b" else s
		var a2 := head(-to) + 0.7 + end_t * 0.07
		eye = tgt + Vector3(sin(a2), 0, cos(a2)) * 46.0 + Vector3(0, 12.0, 0)
		look = tgt + Vector3(0, 6, 0)
		fov = 48.0
	else:   # 내 배 어깨 너머로 늘 적이 보이게
		var back := -to.rotated(Vector3.UP, 0.62)
		var more := 1.0 + 0.16 * allies.size()   # 함대가 있으면 더 높고 멀리서
		eye = s + back * 47.0 * more + Vector3(0, 25.0 * more * more, 0)
		look = s.lerp(foe.position, 0.52) + Vector3(0, 3.0, 0)
		if beast:   # 거대한 괴물: 내 배를 한쪽에 두고 더 멀리서 올려다본다
			eye = s - to.rotated(Vector3.UP, 0.86) * 50.0 * more + Vector3(0, 12.5 * more, 0)
			look = s.lerp(foe.position, 0.60) + Vector3(0, 9.5, 0)
		fov = 58.0 - (6.0 * aim if hold != "" else 0.0)
		view_eye.tick(d)
		var o: Vector2 = view_eye.orbit
		var z: float = view_eye.zoom
		match int(view_eye.view):
			1:   # 갑판: 키 앞에 선 선장의 눈높이. 배가 기울면 눈도 같이 기운다
				var h: float = main.ship_heading
				eye = s - fwd(h) * float(main.ship_length) * 0.40 + Vector3(0, float(main.ship_length) * 0.235, 0)
				var ahead := to.lerp(fwd(h), 0.15).normalized().rotated(Vector3.UP, o.x)
				look = eye + ahead * 60.0 + Vector3(0, -7.0 - o.y * 26.0, 0)
				fov = 70.0 - (14.0 * aim if hold != "" else 0.0)
			2:   # 위에서: 두 배와 붉은 원이 한눈에
				var mid := s.lerp(foe.position, 0.45)
				eye = mid + Vector3(0, clampf(gap.length() * 0.95 + 26.0, 62.0, 130.0) * z, 0) - to.rotated(Vector3.UP, 0.62 + o.x) * 30.0 * z
				look = mid
				fov = 54.0
			3:   # 뱃전: 물 가까이에서 두 배를 나란히
				eye = s + to.rotated(Vector3.UP, 2.05 + o.x) * 44.0 * z + Vector3(0, 6.5 + maxf(0.0, o.y) * 34.0, 0)
				look = s.lerp(foe.position, 0.34) + Vector3(0, 6.0, 0)
				fov = 60.0
			_:
				var off := eye - s
				eye = s + (off * z).rotated(Vector3.UP, o.x) + Vector3(0, o.y * 34.0, 0)
				look = look.lerp(s + Vector3(0, 5, 0), clampf(absf(o.x) * 0.8, 0.0, 1.0))
	eye.y = maxf(eye.y, _water(eye) + 1.6)
	shake = maxf(0.0, shake - d * 1.9)
	eye += Vector3(sin(t * 53.0), sin(t * 61.0), sin(t * 47.0)) * shake * 0.45
	var stick: float = 14.0 if phase == "duel" and view_eye.view == 1 else 2.6
	if phase != "duel" and view_eye.button: view_eye.button.visible = false
	cam.position = cam.position.lerp(eye, clampf(d * stick, 0, 1)) if cam.position.distance_to(eye) < 160.0 else eye
	cam.fov = lerpf(cam.fov, fov, clampf(d * 4.0, 0, 1))
	cam.look_at(look, Vector3.UP)
	if phase == "duel" and view_eye.view == 1: cam.rotate_object_local(Vector3.FORWARD, main.ship.rotation.z * 0.35)
	if main.main_cam_shot != Vector3.ZERO:
		cam.position = main.main_cam_shot
		cam.fov = 46.0
		cam.look_at(s + Vector3(0, 6, 0), Vector3.UP)


func _bars() -> void:
	var a: Dictionary = rules.a.f
	var b: Dictionary = rules.b.f
	var red := Color(0.80, 0.24, 0.16)
	var blue := Color(0.26, 0.50, 0.80)
	hud.sides[0] = {"name": L.t("CB_N_US"), "tex": Faces.hero(), "tag": hud.sides[0].get("tag", ""),
		"bars": [[a.hull, a.maxHull, red, L.t("NB_HULL", {"n": ceili(a.hull), "m": int(a.maxHull)})], [a.crew, a.maxCrew, blue, L.t("NB_CREWS", {"n": ceili(a.crew), "m": int(a.maxCrew)})]]}
	hud.sides[1] = {"name": ("%s  Lv.%d" % [_nm(str(foe_f.name)), level] if legend == "" else Legends.name(legend)), "tex": null, "tag": hud.sides[1].get("tag", ""),
		"bars": [[b.hull, b.maxHull, red, L.t("NB_HULL", {"n": ceili(b.hull), "m": int(b.maxHull)})], [b.crew, b.maxCrew, blue, L.t("NB_CREWS", {"n": ceili(b.crew), "m": int(b.maxCrew)})]]}


# ---------- 접현 백병전 ----------
func _grapple() -> void:
	phase = "grapple"
	hold = ""
	arc_n.visible = false
	for it in items.duplicate(): _take(it)
	warn = {}
	ring_n.visible = false
	aim_n.visible = false
	side = 1.0 if _gap().dot(Vector3(cos(main.ship_heading), 0, -sin(main.ship_heading))) > 0.0 else -1.0
	pause = 1.8
	hud.fired("board", 1.4)
	hud.say(L.t("NB_ROPE"), Color(1.0, 0.86, 0.5), 1.6)
	Sfx.play("rope")
	for i in 5:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.07
		c.bottom_radius = 0.07
		c.height = 1.0
		c.radial_segments = 5
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.62, 0.50, 0.34)
		c.material = mt
		m.mesh = c
		stage.add_child(m)
		ropes.append([m, (i - 2) * 5.0])


func _pull(d: float) -> void:
	pause -= d
	main.ship_speed = move_toward(main.ship_speed, 0.0, d * 8.0)
	foe_v = 0.0
	var h: float = main.ship_heading
	var want: Vector3 = main.ship.position + Vector3(cos(h), 0, -sin(h)) * side * (main.ship_beam * 0.5 + foe_beam * 0.5 + 1.2)
	foe.position = foe.position.lerp(Vector3(want.x, foe.position.y, want.z), clampf(d * 2.4, 0, 1))
	var al := h if absf(wrapf(h - foe_h, -PI, PI)) < PI * 0.5 else h + PI
	foe_h = lerp_angle(foe_h, al, clampf(d * 3.0, 0, 1))
	_rope_draw()
	if pause <= 0.0 and phase == "grapple":
		var o: Array = rules.before_board()
		if not o.is_empty():
			_end(o)
			return
		phase = "board"
		hud.wind = Vector3.ZERO
		hud.buttons.clear()
		hud.put("fire", 0, "field_attack", L.t("NB_RUSH"), KEY_SPACE)
		var ids: Array = me_f.skills.filter(func(x): return Combat.load_data().Skills[x].phase != "ranged" and not Combat.load_data().Skills[x].steamOnly)
		for i in mini(3, ids.size()):
			hud.put(str(ids[i]), i + 1, "field_weapon", L.t("NB_SK_" + str(ids[i]).to_upper()), [KEY_Q, KEY_E, KEY_R][i])
		hud.hint = L.t("NB_HINT_BOARD")
		_next_round()


func _rope_draw() -> void:
	var h: float = main.ship_heading
	for r in ropes:
		var a: Vector3 = main.ship.position + fwd(h) * float(r[1]) + Vector3(cos(h), 0, -sin(h)) * side * float(main.ship_beam) * 0.42 + Vector3(0, 3.6, 0)
		var b: Vector3 = foe.position + fwd(h) * (float(r[1]) + 1.0) - Vector3(cos(h), 0, -sin(h)) * side * foe_beam * 0.42 + Vector3(0, 3.4, 0)
		var m: MeshInstance3D = r[0]
		m.position = (a + b) * 0.5
		var v := b - a
		m.basis = Basis(Quaternion(Vector3.UP, v.normalized())) * Basis.from_scale(Vector3(1, v.length(), 1))


func _next_round() -> void:
	mark = 0.0
	var c := randf_range(0.38, 0.84)
	zone = Vector2(c - 0.075, c + 0.075)
	pause = 0.0
	for id in hud.buttons:
		if id != "fire":
			hud.buttons[id].on = rules.ready(rules.a, id)
			hud.buttons[id].num = str(int(rules.a.cd.get(id, 0))) if int(rules.a.cd.get(id, 0)) > 0 else ""


func _strike() -> void:
	if pause > 0.0 or phase != "board":
		return
	var miss := absf(mark - (zone.x + zone.y) * 0.5)
	_round(clampf(1.0 - maxf(0.0, miss - 0.03) / 0.26, 0.0, 1.0))


func _round(q: float) -> void:
	var r: Dictionary = rules.board_round(pick_skill, q)
	pick_skill = ""
	pause = 0.55
	var mid: Vector3 = (main.ship.position + foe.position) * 0.5
	hud.fired("fire", 0.8 + q)
	var sp: Vector2 = main.cam.unproject_position(mid + Vector3(0, 8, 0))
	hud.pop_text(sp + Vector2(70, 0), "-%d" % roundi(r.dealt), Color(1.0, 0.86, 0.46))
	hud.pop_text(sp - Vector2(70, 0), "-%d" % roundi(r.taken), Color(1.0, 0.42, 0.32))
	hud.say(L.t("NB_PERFECT" if q > 0.95 else ("NB_GOOD" if q > 0.5 else "NB_LATE")), Color(0.5, 1.0, 0.62) if q > 0.95 else Color(1.0, 0.9, 0.62), 0.6)
	shake = maxf(shake, 0.3 + q * 0.5)
	Sfx.play("stamp", -4.0, 1.5)
	for i in 3:
		var al := randf_range(-10, 10)
		fx.muzzle(mid + fwd(main.ship_heading) * al + Vector3(0, 4.2, 0), _gap().normalized() * (1.0 if randf() < 0.5 else -1.0), 0.35)
	_bars()
	var o: Array = rules.board_over()
	if not o.is_empty():
		_end(o)


func _board(d: float) -> void:
	_pull(d)
	hud.gauge = mark
	hud.gauge_zone = zone
	for id in hud.buttons:
		if id != "fire":
			hud.buttons[id].heat = 1.0 if id == pick_skill else hud.buttons[id].heat
	if pause > 0.0:
		pause -= d
		if pause <= 0.0:
			_next_round()
		return
	mark += d / 1.15
	if mark >= 1.0:
		_round(0.0)   # 박자를 놓침
	hud.sides[0].tag = L.t("NB_ROUND", {"n": rules.rounds, "m": Combat.BOARDING_ROUNDS})


# ---------- 끝 ----------
func _auto() -> void:
	if phase not in ["duel", "board"]:
		return
	var r: Dictionary = rules.auto()
	rules.a.f = r.a
	rules.b.f = r.b
	rules.log.append_array(r.log)
	_end([r.winner, r.reason])


func _end(o: Array) -> void:
	outcome = o
	phase = "sink"
	arc_n.visible = false
	for it in items.duplicate(): _take(it)
	end_t = 0.0
	warn = {}
	ring_n.visible = false
	aim_n.visible = false
	hud.buttons.clear()
	hud.gauge = -1.0
	hud.hint = ""
	hud.tip = ""
	hud.wind = Vector3.ZERO
	top_box.visible = false
	_bars()
	hud.say(L.t("BATTLE_REASON_" + str(o[1]).to_upper()) if beast == null or o[0] != "a" else L.t("LG_DOWN", {"name": Legends.name(legend)}), Color(1.0, 0.88, 0.5), 3.0)
	if str(o[1]) == "sunk" and not (beast and o[0] == "a"):
		var at: Node3D = foe if o[0] == "a" else main.ship
		for i in 4:
			fx.hit(at.position + Vector3(randf_range(-4, 4), randf_range(3, 9), randf_range(-4, 4)), Vector3.UP, null)
		Sfx.play("cannon", 5.0, 0.6)
		shake = 1.6


func _sink(d: float) -> void:
	end_t += d
	main.ship_speed = move_toward(main.ship_speed, 0.0, d * 4.0)
	foe_v = move_toward(foe_v, 0.0, d * 3.0)
	if beast:
		if end_t - d <= 0.0: beast.leave(outcome[0] == "a")
		beast.tick(d, 0.0)
	elif outcome[0] == "a" and str(outcome[1]) == "sunk":   # 뱃머리부터 기울며 가라앉음
		var k := clampf(end_t / 6.0, 0.0, 1.0)
		foe.rotation.z = lerp_angle(foe.rotation.z, 0.75 * k * side, clampf(d * 2.0, 0, 1))
		foe.rotation.x = lerp_angle(foe.rotation.x, -0.42 * k, clampf(d * 2.0, 0, 1))
		foe.position.y = _water(foe.position) - 15.0 * k * k
		if randf() < d * 7.0:
			var p := foe.position + fwd(foe_h) * randf_range(-12, 12)
			p.y = _water(p)
			fx.splash(p, 0.8)
	if end_t > (4.6 if str(outcome[1]) == "sunk" else 2.2) and panel == null:
		_result()


func _result() -> void:
	phase = "result"
	var nar := UISkin.small()
	var win: bool = outcome[0] == "a"
	var p := PanelContainer.new()
	panel = p
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 320 if nar else 460
	v.add_theme_constant_override("separation", 6 if nar else 10)
	p.add_child(v)
	var lines: Array = [[L.t("NB_WIN" if win else ("NB_LOSE" if outcome[0] == "b" else "NB_DRAW")), 24 if nar else 38, Color(0.45, 0.22, 0.06)], [(L.t("BATTLE_REASON_" + str(outcome[1]).to_upper()) if beast == null else Legends.tx(legend, "title")), 14 if nar else 18, Color(0.35, 0.24, 0.13)]]
	var said: Array = [["NB_DRILL_END", {}]] if drill else GameState.battle_settle(rules.result(outcome), level, career_round) if legend == "" else Legends.settle(legend, rules.result(outcome))
	var more := false
	if not war.is_empty():
		var wr: Array = GameState.Wars.settle(rules.result(outcome))
		said = said + wr[0]
		more = wr[1]
		war = GameState.Wars.now() if more else {}
	for msg in said:
		lines.append([L.t(msg[0], msg[1]), 15 if nar else 19, Color(0.24, 0.14, 0.06)])
	if win:
		var gs: Array = goal_stars()
		lines.insert(1, ["★".repeat(gs[0]) + "☆".repeat(3 - gs[0]), 24 if nar else 34, Color(0.80, 0.50, 0.08)])
		lines.insert(2, [L.t("LB_AIM_OK" if gs[1] else "LB_AIM_NO", {"t": _goal_text()}), 14 if nar else 18, Color(0.20, 0.38, 0.18) if gs[1] else Color(0.45, 0.33, 0.22)])
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i][0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", lines[i][1])
		l.add_theme_color_override("font_color", lines[i][2])
		if i == 0 and L.title_font:
			l.add_theme_font_override("font", L.title_font)
		l.modulate.a = 0.0
		v.add_child(l)
		create_tween().tween_property(l, "modulate:a", 1.0, 0.3).set_delay(0.25 * i)
	var b := UISkin.button(L.t("WR_NEXT", {"name": str(war.name)}) if more else L.t("BATTLE_CONTINUE"), "gold", Vector2(200, 46 if nar else 58))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_close)
	v.add_child(b)
	p.scale = Vector2(0.9, 0.9)
	p.set_deferred("pivot_offset", Vector2(v.custom_minimum_size.x * 0.5, 90))
	create_tween().tween_property(p, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("win" if win else "lose")


func _close() -> void:
	visible = false
	phase = "idle"
	main.lean = 0.0
	turn_v = 0.0
	main.cine("")
	main._swap_ship()   # 바꿔 둔 크기를 되돌린다
	stage.queue_free()
	allies.clear()
	ports.clear()
	flag_mats.clear()
	spec_t = 0.0
	my_guns = []
	foe_guns = []
	next_item = 7.0
	item_no = 0
	if main.map_ui:
		main.map_ui.visible = map_was
	for c in get_children():
		c.queue_free()
	balls.clear()
	ropes.clear()
	bag.clear()
	smoked.clear()
	panel = null
	evade_t = 0.0
	counter_t = 0.0
	far_t = 0.0
	flee_tried = false
	hold = ""
	warn = {}
	reload = {"L": 0.0, "R": 0.0}
	foe_reload = {"L": 1.6, "R": 1.6}
	outcome = []
	legend = ""
	drill = false
	job = {}
	beast = null
	whole = false
	decoys.clear()
	for k in ["pull_t", "drag_t", "daze_t", "gone_t"]: set(k, 0.0)
	if not war.is_empty():
		await get_tree().process_frame
		start(func() -> float: return randf())
		return
	finished.emit()


## 촬영·검사용
func skip_to_end() -> void:
	_auto()
