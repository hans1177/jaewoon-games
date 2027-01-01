extends Control
## 지상전: 탐험 길목에서 무리와 싸운다. 주인공 1 + 동료 1 + 동물 1(동물은 뼈대 Q 가 끝나면 들어온다).
## 규칙·수치는 land_rules.gd(원본 ActionCombat·FieldScene), 동작·효과는 human.gd. 이기면 원래 탐험 정산을 이어 갈 뿐 전투 보상은 따로 없다(원본과 같음).
signal ended(win: bool)
const R = preload("res://scripts/land_rules.gd")
const Human = preload("res://scripts/human.gd")
const GaitSync = preload("res://scripts/locomotion_sync.gd")
const OffhandVisual = preload("res://scripts/battle_offhand_visual.gd")
const Beast = preload("res://scripts/beast.gd")
const Ogre = preload("res://scripts/ogre.gd")
const Look = preload("res://scripts/captain_look.gd")
const Origin = preload("res://scripts/origin.gd")
const Hud = preload("res://scripts/battle_hud.gd")
const Faces = preload("res://scripts/faces.gd")
const STUD := 0.30                 # 원본 1스터드 = 화면 0.30 m
const U := STUD * 2.0              # 규칙 거리 1
const ARENA := 11.0
const WOMEN := ["c_merian", "t_nun", "t_bhikkhuni", "t_gunner", "t_surgeon", "t_mate", "t_master_gunner", "h_england", "h_france", "h_ottoman", "h_japan", "h_portugal"]
const ALLY_ARMS := {"warrior": "axe", "gunner": "wheellock_pistol", "clergy": "staff", "doctor": "rapier", "navigator": "axe", "merchant": "cutlass", "scholar": "rapier"}
const REGION_NATION := {"east_asia": ["china", "korea", "japan"], "southeast_asia": ["malabar", "china"], "south_asia": ["malabar"], "red_sea": ["ottoman"], "west_africa": ["swahili"], "east_africa": ["swahili"], "north_sea": ["england", "denmark", "netherlands"], "americas": ["new_spain", "spain"], "mediterranean": ["venice", "spain", "ottoman"]}
const FOE_ARMS := {"grunt": ["blade", "dagger", "mace", "cutlass"], "archer": ["bow", "crossbow", "wheellock_pistol"], "shield": ["axe", "mace"], "charger": ["doubleaxe", "spear", "warhammer"], "boss": ["doubleaxe", "warhammer"]}
## 지역마다 만나는 맹수(원본 괴물·들짐승 지역 배치를 따름)
const REGION_BEAST := {"north_sea": "wolf", "east_asia": "tiger", "south_asia": "tiger", "southeast_asia": "tiger", "west_africa": "lion", "east_africa": "lion", "red_sea": "lion", "americas": "jaguar", "mediterranean": "boar"}
## 유적·광산을 지키는 큰 사람형 괴물(두목 자리에만 선다. 수치는 원본 두목 그대로)
const REGION_OGRE := {"north_sea": ["troll", "draugr", "loup_garou"], "mediterranean": ["minotaur", "cyclops"], "east_asia": ["oni", "tengu"], "southeast_asia": ["rakshasa", "oni"], "south_asia": ["rakshasa"], "red_sea": ["persian_div", "ghoul"], "west_africa": ["ghoul"], "east_africa": ["persian_div"], "americas": ["golem"]}
const BOSS_TINT := {"hunter": Color(0.44, 0.85, 0.45), "mountain": Color(0.56, 0.84, 1.0), "pirate": Color(1.0, 0.68, 0.28), "looter": Color(0.79, 0.62, 1.0)}
const BOSS_ACT := {"wave": "heavy_1", "rupture": "heavy_1", "sweep": "heavy_3", "charge": "heavy_2", "roar": "taunt", "rally": "taunt", "frenzy": "taunt", "ambush": "heavy_2", "volley": "slash1", "crossfire": "slash1", "snare": "slash1"}
var ex: Node3D
var world: Node
var cam: Camera3D
var mid := Vector3.ZERO
var hero: Node3D
var offhand_visual: Node
var pl := {}
var arms := "rapier"
var wpn: Array = []
var rank := 1
var danger := 1
var foes: Array = []
var mate := {}
var pet := {}                      # 배에서 기르는 개: 덮쳐서 빈틈을 만든다(피해 수치는 원본에 없어 연출만)
var hud: Control
var fill: DirectionalLight3D
var now := 0.0
var over := false
var yaw := 0.0
var vel := Vector3.ZERO
var push := Vector3.ZERO           # 회피·파고들기로 미끄러지는 힘
var target: Dictionary = {}
var held := false
var gauge := 0.0                   # 동료 지원 게이지
var ult := 0.0
var next_ult := 0.0
var next_help := 0.0
var streak := 0
var streak_t := -100.0
var hits := 0                      # 숙련 경험치(원본: 평타가 실제로 닿은 수)
var last_auto := -100.0
var basic := 0
var slow_until := -1.0             # 완벽 회피 느린 시간
var slowed := -1.0                 # 내가 둔해짐
var poison := -1.0
var poison_next := 0.0
var next_turn := 0.0
var skill := ""                    # 지금 나가는 기술(heavy·sweep·ult·riposte·behind)
var skill_at := 0.0
var shake := 0.0
var rng := RandomNumberGenerator.new()
var low := false
var beast := ""                   # 촬영용: 맹수 종 지정
var bot := false                   # 시험·촬영: 스스로 싸운다


func open(scene: Node3D, camera: Camera3D, center: Vector3, dgr: int, port: String, theme := "") -> void:
	ex = scene
	world = scene.get_parent()
	cam = camera
	mid = center
	danger = maxi(1, dgr)
	low = UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	rng.randomize()
	_dust_assets()   # 먼지의 공용 메시·재질·곡선을 미리 준비한다(첫 타격 때 재생성하지 않는다)
	var l: Dictionary = Look.clean(GameState.saga.get("look", {}))
	var saved_look := not l.is_empty()
	if not saved_look: l = Human.for_nation(GameState.nation_id)
	var sword: String = Human.NATION_SWORD.get(GameState.nation_id, "rapier")
	var far_arm: String = Human.NATION_BOW.get(GameState.nation_id, "crossbow")
	var loadout: Array = load("res://scripts/personal_equipment.gd").battle_pair()
	if str(loadout[0]) == "": loadout = _origin_loadout(str(l.arms), saved_look, sword, far_arm, str(GameState.saga.get("origin", "")), GameState.nation_id, GameState.year())
	arms = str(loadout[0])
	reserve = str(loadout[1])
	l.arms = arms
	wpn = R.weapon(arms)
	rank = Human.rank_of(int((GameState.saga.get("mastery", {}) as Dictionary).get(arms, 0)))
	pl = R.new_player()
	hero = _man(l, mid + Vector3(0, 0, 4.5))
	_sync_offhand()
	hero.rotation.y = PI
	hero.struck.connect(_on_beat)
	hero.glide.connect(func(z): _glide(hero, z, target))
	hero.slammed.connect(func(): _area("ult"))
	hero.guard()
	yaw = PI
	_mate()
	_pet()
	port_ = port
	theme_ = theme
	waves = [2, 2, 3, 3, 4][clampi(danger, 1, 5) - 1]
	_spawn(port, theme)
	fill = DirectionalLight3D.new()   # 역광에서도 얼굴과 옷이 보이게 카메라 쪽에서 은은히
	fill.light_color = Color(0.86, 0.90, 1.0)
	fill.light_energy = 1.15
	fill.light_specular = 0.15
	fill.shadow_enabled = false
	world.add_child(fill)
	hud = Hud.new()
	add_child(hud)
	hud.put("hit", 0, "field_attack", L.t("LB_HIT"), KEY_F)
	hud.put("dodge", 1, "field_dodge", L.t("LB_DODGE"), KEY_R)
	hud.put("guard", 2, "field_weapon", L.t("LB_GUARD"), KEY_G)
	hud.put("ult", 3, "naval_skill", L.t("LB_ULT"), KEY_Q)
	if reserve != "": hud.put("swap", 4, "field_weapon", L.t("LB_SWAP"), KEY_E)
	hud.down.connect(_down)
	hud.up.connect(func(id):
		if id == "hit": held = false
		elif id == "guard": holding = false)
	hud.over = _marks
	_view_button()
	_props()
	_pick_aim()
	hud.hint = "" if low else L.t("LB_KEYS")
	hud.say(L.t("LB_START_W", {"name": L.t("LB_" + str(foes[0].sp).to_upper())}) if theme == "wolves" else L.t("LB_START"), Color(1.0, 0.86, 0.55), 1.8)
	Sfx.play("horn", 0.0)
	_place_cam(1.0)


## 탐험하던 자리에서 그대로 이어서 싸운다
func start_from(p: Dictionary) -> void:
	hero.position = p.hero
	hero.rotation.y = p.yaw
	if not pet.is_empty(): pet.man.position = p.dog
	if mate.has("man"): mate.man.position = p.mate


func _man(l: Dictionary, at: Vector3) -> Node3D:
	var m: Node3D = Human.new()
	world.add_child(m)
	m.build(l)
	m.position = Vector3(at.x, ex.ground(at.x, at.z), at.z)
	m.alive(ex.ground)
	m.combat_motion = true
	return m


func _mate() -> void:
	var ids: Array = GameState.saga.companions
	if ids.is_empty(): return
	var best := str(ids[0])
	for id in ids:
		if R.category(str(GameState.Saga.comp(str(id)).get("role", ""))) == "warrior": best = str(id)
	var c: Dictionary = GameState.Saga.comp(best)
	var role := R.category(str(c.get("role", "")))
	var l: Dictionary = load("res://scripts/persona.gd").look("crew/%s.webp" % best)   # 대화창 얼굴과 같은 사람
	l.arms = load("res://scripts/personal_equipment.gd").companion_weapon(best, str(ALLY_ARMS[role]))
	mate = {"id": best, "name": str(c.name), "role": role, "ready": {}, "tex": Faces.crew(best), "man": _man(l, mid + Vector3(1.6, 0, 5.4)), "act": 0.0, "spar": 3.0, "line": ""}
	mate.man.job = role
	mate.man.lite = low
	mate.man.glide.connect(func(z): _glide(mate.man, z, _near(mate.man)))
	mate.man.rotation.y = PI
	mate.man.guard()


func _pet() -> void:
	var own: Dictionary = GameState.saga.get("pet", {})
	if not Beast.has("dog") or own.is_empty(): return   # 첫 의뢰에서 친해진 강아지만 함께 싸운다(오너 2026-12-27 22:31)
	var b: Node3D = Beast.new()
	world.add_child(b)
	b.build("dog", 5 if low else 12)
	load("res://scripts/puppy_view.gd").apply_coat(b, int(own.get("coat", 0)))
	b.fx = hero
	b.body.ground = ex.ground
	b.position = hero.position + Vector3(-1.4, 0, 0.8)
	b.rotation.y = PI
	b.guard()
	b.glide.connect(func(z): _glide(b, z, _near(b)))
	pet = {"man": b, "next": 1.5, "tex": load("res://assets/portraits/pet_dog.webp"), "line_t": -1.0}

## 개: 스스로 판단해 싸운다. 피해는 없고(원본에 수치가 없다) 상대를 잠깐 비틀거리게 할 뿐이다.
## 덮치기 · 물고 흔들기 · 발목 물기 · 위험 알리기 · 주인 지키기 · 협공(비틀거리는 적에게 바로 달려든다)
func _dog(d: float) -> void:
	if pet.is_empty(): return
	var b: Node3D = pet.man
	var foe := _near(b)
	var cast := {}
	for e in foes:
		if not e.ac.dead and not (e.cast as Dictionary).is_empty(): cast = e
		if not e.ac.dead and e.ac.state == "stagger" and e.man.position.distance_to(b.position) < 9.0 and now - float(pet.get("hit_t", -9.0)) > 2.2:
			foe = e
			pet.next = minf(pet.next, now + 0.15)
	if b.busy(): return
	if foe.is_empty():
		b.guard()
		return
	var weak: bool = pl.hp / pl.max < 0.35
	if not cast.is_empty() and now >= pet.get("bark", 0.0):   # 큰 기술을 먼저 알아채고 짖는다
		pet.bark = now + 9.0
		b.rotation.y = _yaw_to(b.position, cast.man.position)
		b.play("snap", 0.06)
		_dog_say("WARN")
		return
	var fp: Vector3 = foe.man.position
	var girth: float = 0.55 + 0.45 * foe.man.scale.x
	var side: Vector3 = hero.global_basis.x.normalized()
	var spot: Vector3 = hero.position - side * 1.6 - hero.global_basis.z.normalized() * 0.4
	var go: bool = now >= pet.next and cast.is_empty()
	if not cast.is_empty(): spot = hero.position + (b.position - fp).normalized() * 3.2   # 바닥 예고에서 물러난다
	elif weak and not go: spot = hero.position + (fp - hero.position).normalized() * 1.3
	elif go: spot = fp + (b.position - fp).normalized() * (girth + pet.get("reach", 2.2))
	else:   # 노리며 상대 둘레를 돈다
		var a := atan2(b.position.x - fp.x, b.position.z - fp.z) + 0.7 * float(pet.get("turn", 1.0))
		spot = fp + Vector3(sin(a), 0, cos(a)) * (girth + 2.4)
	var g := spot - b.position
	g.y = 0.0
	if go and g.length() < 0.6:
		_dog_act(b, foe, weak)
		return
	if g.length() > 0.35:
		var v := g.normalized() * clampf(g.length() * 2.6, 1.4, 7.0 if go else 3.0)
		_move(b, v * d)
		var want := atan2(v.x, v.z)
		if not go and v.length() < 1.6: want = _yaw_to(b.position, fp)
		b.rotation.y = lerp_angle(b.rotation.y, want, 1.0 - exp(-d * 9.0))
		b.move(v.length())
	else:
		b.guard()
		b.rotation.y = lerp_angle(b.rotation.y, _yaw_to(b.position, fp), 1.0 - exp(-d * 7.0))


func _dog_act(b: Node3D, foe: Dictionary, weak: bool) -> void:
	var n: int = int(pet.get("n", 0))
	pet.n = n + 1
	pet.hit_t = now
	pet.turn = 1.0 if rng.randf() < 0.5 else -1.0
	pet.next = now + rng.randf_range(2.6, 4.2)
	pet.reach = [0.35, 2.2, 0.35][pet.n % 3]
	b.rotation.y = _yaw_to(b.position, foe.man.position)
	var far: bool = b.position.distance_to(foe.man.position) > 1.9 + 0.45 * foe.man.scale.x
	var kind := "pounce" if far else ("bite" if n % 2 == 0 else "claw")
	b.play(kind, 0.07)
	_dog_say("GUARD" if weak else {"pounce": "POUNCE", "bite": "BITE", "claw": "CLAW"}[kind])
	_dog_land(b, foe, float(Beast.HIT_AT[kind]))
	if kind == "bite":   # 물고 흔든 뒤 한 번 더 덥석
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(b) and not foe.ac.dead and not over and b._state in ["bite", "guard"]:
				b.play("snap", 0.05)
				_dog_land(b, foe, 0.22))


func _dog_land(b: Node3D, foe: Dictionary, at: float) -> void:
	get_tree().create_timer(at).timeout.connect(func():
		if not is_instance_valid(b) or not is_instance_valid(foe.man) or foe.ac.dead or over: return
		if b.position.distance_to(foe.man.position) > 2.2 + 0.6 * foe.man.scale.x: return
		b.hit_mark(Human.links().weapons.dagger)
		foe.man.hit_mark(Human.links().weapons.dagger)
		Sfx.play("reel_hit", -9.0, 1.5)
		if foe.man.body: foe.man.body.hit(foe.man.position - b.position, 0.6)
		if not foe.boss and foe.ac.state in ["chase", "recover", "idle"]:
			foe.react = now + 0.7
			foe.man.play("stagger", 0.05)
			foe.kb = (foe.man.position - b.position).normalized() * 2.5)


func _dog_say(k: String) -> void:
	pet.line_t = now + 1.8
	pet.line = L.t("LB_D_" + k)

func _foe_look(kind: String, i: int, nids: Array) -> Dictionary:
	var l: Dictionary = Human.for_nation(nids[i % nids.size()])
	l.outfit = "soldier" if kind == "shield" else (["pirate", "sailor", "hunter"][(i + danger) % 3] if kind != "charger" else "pirate")
	l.hat = ["bandana", "knit", "", "bandana"][i % 4]
	l.acc = ["earring"] if i % 2 == 0 else (["eyepatch"] if i % 3 == 0 else [])
	var cloth: Color = [Color(0.36, 0.13, 0.08), Color(0.46, 0.36, 0.18), Color(0.10, 0.17, 0.28), Color(0.16, 0.22, 0.13), Color(0.30, 0.20, 0.13)][(i * 2 + danger) % 5]
	l.dye = {"doublet": cloth, "hat_bandana": Color(0.40, 0.05, 0.04) if i % 2 == 0 else Color(0.08, 0.10, 0.16), "wide": Color(0.17, 0.15, 0.13)}
	l.beard = ["full", "", "full"][i % 3]
	l.build = rng.randf_range(-0.3, 0.5)
	l.strong = rng.randf_range(0.0, 0.7)
	l.height = rng.randf_range(0.95, 1.06)
	for k in ["jaw", "face_wide", "nose_long", "brow"]: l.morph[k] = rng.randf_range(-0.6, 0.8)
	var a: String = FOE_ARMS[kind][i % (FOE_ARMS[kind] as Array).size()]
	if a == "blade": a = Human.NATION_SWORD.get(nids[i % nids.size()], "rapier")
	if a == "bow": a = Human.NATION_BOW.get(nids[i % nids.size()], "crossbow")
	l.arms = a
	if kind == "boss":   # 두목: 덩치·긴 겉옷·넓은 모자·금붙이로 한눈에 다르게
		l.outfit = ["merchant", "hunter", "caftan"][danger % 3] if nids[0] != "ottoman" else "caftan"
		l.hat = "wide" if l.outfit != "caftan" else "turban"
		l.acc = ["necklace", "eyepatch"] if i % 2 == 0 else ["necklace", "earring"]
		l.beard = "full"
		l.build = 0.8
		l.strong = 1.0
		l.height = 1.08
		l.wear = 0.85
		var red := Color(0.34, 0.035, 0.03)
		l.dye = {"coat": red, "coat_skirt": red, "caftan": red, "caftan_skirt": red, "jerkin": Color(0.16, 0.07, 0.04), "jerkin_skirt": Color(0.16, 0.07, 0.04), "doublet": Color(0.09, 0.075, 0.07), "hat_wide": Color(0.05, 0.04, 0.04)}
	return l


var coming := 0
func _spawn(port: String, theme: String) -> void:
	var regs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json"))
	var nids: Array = REGION_NATION.get(str(regs.get(port, "")), ["portugal", "spain"])
	# 항구·탐험지·발견 종류와 차수에 따라 선봉과 지원 병종을 바꾼다.
	var ks := R.kinds(danger)
	var on_trail := ex.get("trail") != null and int(ex.get("trail")) >= 0
	if on_trail:
		var count := ks.size()
		var local := posmod(int(ex.get("route_seed")) + hash(port + theme) + wave - 1, 4)
		if theme == "wolves":
			ks.fill("grunt")
			if local != 0: ks[2] = "charger"
			if danger >= 3 and local >= 2: ks[1] = "charger"
		else:
			var front := "shield" if theme in ["mine", "looter"] else "charger"
			var flank := "charger" if front == "shield" else "shield"
			match local:
				0: ks = ["grunt", "archer", "grunt", "grunt"] if danger < 3 else ["grunt", "archer", front, "grunt", "archer"]
				1: ks = [front, "grunt", "grunt", "grunt", "archer"]
				2: ks = ["grunt", flank, "archer", "grunt", front]
				3: ks = ["archer", "grunt", "archer", "grunt", "grunt"] if danger < 3 else [front, flank, "grunt", "archer", front]
			ks = ks.slice(0, count)

	var sp: String = beast if beast != "" else REGION_BEAST.get(str(regs.get(port, "")), "wolf")
	if theme == "wolves": ks = ks.map(func(k): return "grunt" if k == "archer" else ("charger" if k == "shield" else k))   # 짐승은 쏘거나 방패를 들지 않는다
	if wave > 1 and not on_trail: ks = ks.slice(wave % ks.size()) + ks.slice(0, wave % ks.size())   # 물결마다 앞장서는 이가 다르다
	ks = ks.slice(0, 3 if low else 5)   # 원본은 20명 넘게 흩어져 있다 → 스팀판은 한 구역 한 무리(사람마다 실사 몸)
	if danger >= 3 and wave == waves: ks = ks.slice(0, 1 if low else 2) + ["boss"]
	if theme == "wolves" and sp != "wolf": ks = ks.slice(-2)   # 큰 맹수는 떼로 다니지 않는다
	coming = ks.size()
	for i in ks.size():
		if wave > 1 and i > 0 and not bot:   # 한꺼번에 만들면 뚝 끊긴다. 하나씩 달려온다
			await get_tree().create_timer(0.5).timeout
			if over or not is_instance_valid(hero): return
		coming -= 1
		var k: String = ks[i]
		var a := lerpf(-0.9, 0.9, (i + 0.5) / ks.size())
		var at := mid + Vector3(sin(a) * 5.0, 0, -2.0 - cos(a) * (4.5 if k == "archer" else (4.0 if k == "boss" else 2.4)))
		if wave > 1:   # 뒤이어 오는 무리는 양옆과 뒤에서 달려든다
			var sd := 1.0 if (i + wave) % 2 == 0 else -1.0
			at = hero.position + Vector3(sd * (8.5 + i * 0.7), 0, (i - 1) * 2.4)
		var wild: bool = theme == "wolves" and Beast.has(sp)
		var m: Node3D
		if wild:
			m = Beast.new()
			world.add_child(m)
			m.build(sp, -1, Color(1, 1, 1).lerp([Color(0.75, 0.72, 0.70), Color(1.1, 1.0, 0.88), Color(0.9, 0.95, 1.05)][i % 3], 0.7))
			m.fx = hero
			m.body.ground = ex.ground
			m.position = Vector3(at.x, ex.ground(at.x, at.z), at.z)
		else:
			var og := ""
			if k == "boss" and theme in ["looter", "mine"]:
				var l: Array = (REGION_OGRE.get(str(regs.get(port, "")), []) as Array).filter(func(x): return Ogre.has_kind(x))
				if beast != "" and Ogre.has_kind(beast): og = beast
				elif not l.is_empty(): og = l[absi(hash(port + theme)) % l.size()]
			if og != "":
				m = Ogre.new()
				world.add_child(m)
				m.build({"kind": og})
				m.alive(ex.ground)
				m.combat_motion = true
				m.position = Vector3(at.x, ex.ground(at.x, at.z), at.z)
				sp = og
			else: m = _man(_foe_look(k, i, nids), at)
		var e := {"ac": R.new_enemy(k), "man": m, "kind": k, "boss": k == "boss", "elite": k in ["shield", "charger"], "ready": {}, "side": 1.0 if i % 2 == 0 else -1.0, "turn": 0.0, "fall": -100.0, "rise": 0.0, "dodge": -100.0, "parry": 0.0,
			"counter": 0.0, "slow": 0.0, "venom": 0.0, "kb": Vector3.ZERO, "react": 0.0, "act": 0.0, "goal": at, "think": 0.0, "weak": 0.0, "armor": 0.0, "cast": {}, "next": 2.0, "last_skill": "", "phase": 1, "role": theme if R.BOSS.has(theme) else "giant", "disarm": 0, "disarmed": 0.0, "wild": wild or m is Ogre, "sp": sp}
		if e.elite: m.scale = Vector3.ONE * 1.12
		if e.boss:
			m.scale = Vector3.ONE * (1.0 if m is Ogre else 1.42 if not wild else (1.3 if sp in ["wolf", "boar"] else 1.15))
			var glow := ShaderMaterial.new()   # 고유 색 테두리 빛
			glow.shader = load("res://shaders/status_skin.gdshader")
			glow.set_shader_parameter("tint", _tint(e) * 0.45)
			if wild or m is Ogre: m.aura(_tint(e) * 0.22)
			else:
				for n in m.parts: (m.parts[n] as MeshInstance3D).material_overlay = glow
			hud_boss = e
		m.rank = 3 if e.elite else (8 if e.boss else 1)
		if m is Human: m.lite = low
		m.guard()
		if wave == 1: _at_home(e, i)
		foes.append(e)
		m.glide.connect(func(z): if not over and not e.ac.dead: _glide(m, z, {"man": hero, "ac": {"dead": false}}))
var hud_boss: Dictionary = {}


# ---------- 손 ----------
## 원본 탐험 싸움에는 스물 넘는 적이 흩어져 있고 두 차례로 몰려온다. 한 화면에 셋~다섯씩 물결로 나눈다(적의 힘·체력은 원본 그대로)
var port_ := ""
var theme_ := ""
var wave := 1
var waves := 1
var resting := false
var facts: Control
func _facts() -> void:   # 위 가운데: 몇 번째 무리 / 남은 적 / 이번 목표
	if is_instance_valid(facts): facts.queue_free()
	var alive := _alive_count()
	var a: String = {"speed": "%ds" % int(aim.limit), "untouched": "70%+", "weak": "%d/5" % int(aim.weak), "boss": "1st"}[aim.kind]
	facts = UISkin.facts([["swords", "%d/%d" % [wave, waves]], ["mask", "×%d" % alive], ["star", ""], [{"speed": "day", "untouched": "hull", "weak": "find", "boss": "flag"}[aim.kind], a]], true)
	facts.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(facts)
	facts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	facts.offset_left = -170
	facts.offset_right = 170
	facts.offset_top = 8
var _seen := []
func _alive_count() -> int:
	var n := 0
	for e in foes:
		if not e.ac.dead: n += 1
	return n

func _watch() -> void:
	var now_ := [wave, _alive_count(), aim.weak]
	if now_ != _seen:
		_seen = now_
		_facts()

func _next_wave() -> void:
	if over or not is_instance_valid(hero): return
	resting = false
	wave += 1
	for e in foes:
		# 이전 무리의 시체가 사라지면 발밑 그림자도 함께 거둔다.
		var spot: MeshInstance3D = _spots.get(e.man)
		if is_instance_valid(spot): spot.queue_free()
		_spots.erase(e.man)
		e.man.queue_free()
	foes = []
	target = {}
	_spawn(port_, theme_)
	hud.say(L.t("LB_LAST" if wave == waves else "LB_WAVE", {"n": wave, "all": waves}), Color(1.0, 0.72, 0.40), 1.8)
	Sfx.play("horn", 0.0)
	shake = maxf(shake, 0.2)


# ---------- 이번 목표와 별(원본 FieldScene 「전투 목표」: 표시만, 보상은 그대로) ----------
var aim := {}
func _pick_aim() -> void:
	var l := ["speed", "untouched", "weak"]
	if danger >= 3: l.append("boss")
	var total := 0
	for w in waves: total += 3 if low else 4
	aim = {"kind": l[rng.randi() % l.size()], "at": now, "limit": 25 + total * 8, "weak": 0}
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(hud) and not over: hud.say(L.t("LB_AIM", {"t": L.t("LB_AIM_" + str(aim.kind).to_upper(), {"n": aim.limit})}), Color(0.72, 0.92, 1.0), 3.0))

func _stars() -> Array:   # [별, 이뤘나]
	var took: float = now - float(aim.at)
	var hp: float = pl.hp / pl.max
	var ok: bool = {"speed": took <= aim.limit, "untouched": hp >= 0.7, "weak": int(aim.weak) >= 5, "boss": aim.get("boss_first", false)}.get(aim.kind, false)
	return [1 + int(ok) + int(took <= aim.limit * 1.5 and hp >= 0.5), ok]


# ---------- 화약통과 회복약(원본 수치: 통 내구 4, 반경 14스터드 안 적에게 3배·기절, 나는 8스터드 안이면 8 피해 / 약은 졸개 40% 12, 두목 30) ----------
var kegs: Array = []
var potions: Array = []
func _props() -> void:
	var F = load("res://scripts/port_folk.gd")
	for i in (2 if low else 3):
		var a := TAU * (i + 0.35) / 3.0 + rng.randf() * 0.6
		var p := mid + Vector3(cos(a) * 5.6, 0, sin(a) * 4.6)
		p.y = ex.ground(p.x, p.z)
		var n := Node3D.new()
		world.add_child(n)
		n.position = p
		var mi := MeshInstance3D.new()
		mi.mesh = F._thing("cask", "brick")
		mi.material_override = F._stuff_mat("cask")
		mi.scale = Vector3.ONE * 0.85
		n.add_child(mi)
		var st := SurfaceTool.new()   # 붉은 띠와 심지: 터지는 통이라는 표시
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bb: AABB = mi.mesh.get_aabb()
		var r := bb.size.x * 0.5 * 0.85
		F._lathe(st, Vector3.ZERO, [[bb.size.y * 0.36, r + 0.012], [bb.size.y * 0.50, r + 0.012]], Color("b02a1e"), 18)
		F._tube(st, [Vector3(0, bb.size.y * 0.84, 0), Vector3(0.05, bb.size.y * 0.84 + 0.12, 0), Vector3(0.13, bb.size.y * 0.84 + 0.17, 0.03)], 0.014, Color("e8d8b0"), 5)
		st.generate_normals()
		var band := MeshInstance3D.new()
		band.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		band.material_override = m
		n.add_child(band)
		kegs.append({"n": n, "hp": 4})

func _tap_keg(k: Dictionary, power: int) -> void:
	if not kegs.has(k): return
	k.hp -= power
	hero._sparks(k.n.position + Vector3(0, 0.8, 0), Vector3.UP, 12, Color(1.0, 0.75, 0.35), 2.4, "shield")
	Sfx.play("wood", 2.0)
	if k.hp > 0: return
	kegs.erase(k)
	var c: Vector3 = k.n.position
	k.n.queue_free()
	_boom(c)
	var n := 0
	for e in foes.duplicate():
		if not e.ac.dead and e.man.position.distance_to(c) <= 14.0 * STUD:
			if _hurt(e, 3.0, 6.0, true, 9, true, 1.0): n += 1
	if hero.position.distance_to(c) <= 8.0 * STUD and now >= pl.safe:
		var r := R.take_hit(pl, 8.0, now)
		if r[0] > 0:
			hud.hurt = 1.0
			hud.pop_text(_screen(hero, 1.9), str(r[0]), Color(1.0, 0.45, 0.36))
			push = (hero.position - c).normalized() * 5.0
	hud.say(L.t("LB_BOOM", {"n": n}) if n > 0 else L.t("LB_BOOM_0"), Color(1.0, 0.66, 0.30), 1.4)
	for o in kegs.duplicate():
		if o.n.position.distance_to(c) <= 14.0 * STUD: _tap_keg(o, 9)

func _boom(c: Vector3) -> void:
	Sfx.play("cannon", 4.0, 0.9)
	Sfx.play("wood", 2.0, 0.7)
	shake = 1.1
	_dust(c, 44, 5.0)
	hero._sparks(c + Vector3(0, 0.7, 0), Vector3.UP, 60, Color(1.0, 0.62, 0.22), 7.0, "shield")
	hero._ring(c + Vector3(0, 0.1, 0), 4.2, Color(1.0, 0.6, 0.25), 0.6)
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.62, 0.28)
	o.light_energy = 14.0
	o.omni_range = 12.0
	world.add_child(o)
	o.position = c + Vector3(0, 1.2, 0)
	var tw := o.create_tween()
	tw.tween_property(o, "light_energy", 0.0, 0.7)
	tw.tween_callback(o.queue_free)
	if ex.wild: ex.wild.blast(c)

func _drop(e: Dictionary) -> void:
	if not e.boss and rng.randf() >= 0.4: return
	var F = load("res://scripts/port_folk.gd")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	F._lathe(st, Vector3.ZERO, [[0.0, 0.02], [0.01, 0.10], [0.10, 0.13], [0.20, 0.09], [0.24, 0.04], [0.32, 0.035], [0.33, 0.05], [0.36, 0.045], [0.37, 0.0]], Color("d8483a"), 14)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = Color(0.9, 0.22, 0.12)
	m.emission_energy_multiplier = 0.7
	mi.material_override = m
	world.add_child(mi)
	var p: Vector3 = e.man.position
	mi.position = Vector3(p.x, ex.ground(p.x, p.z) + 0.3, p.z)
	potions.append({"n": mi, "heal": 30.0 if e.boss else 12.0, "t": 0.0})

func _things(d: float) -> void:
	for p in potions.duplicate():
		p.t += d
		p.n.rotation.y += d * 2.0
		p.n.position.y = ex.ground(p.n.position.x, p.n.position.z) + 0.34 + 0.07 * sin(p.t * 3.0)
		var to: Vector3 = hero.position - p.n.position
		to.y = 0.0
		if to.length() < 3.0 and p.t > 0.6: p.n.position += to.normalized() * d * 7.0
		if to.length() < 0.8 and p.t > 0.6:
			var up := minf(p.heal, pl.max - pl.hp)
			pl.hp += up
			hud.pop_text(_screen(hero, 1.9), "+%d" % int(up), Color(0.55, 1.0, 0.55))
			Sfx.play("magic", 0.0)
			p.n.queue_free()
			potions.erase(p)


# ---------- 보는 법(오너 2026-12-27 21:53): 뒤 · 어깨너머 · 위에서 · 내 눈. 빈 곳을 끌면 돌려 보고, 두 손가락·휠로 멀고 가깝게 ----------
const VIEWS := [[4.7, 2.25, 0.9, 52.0], [2.9, 1.80, 0.75, 56.0], [6.2, 6.4, 0.0, 50.0], [0.0, 1.62, 0.0, 70.0]]
const Eye = preload("res://scripts/battle_eye.gd")
var eye: Node
func _view_button() -> void:
	eye = Eye.new()
	eye.open(self, hud, "view_land", ["CV_0", "CV_1", "CV_2", "CV_3"])
	eye.changed.connect(_show_view)
	_show_view()

func _show_view() -> void:
	for k in hero.parts:   # 내 눈으로 볼 때는 머리만 감춘다
		for h in ["hat_", "hair_", "beard_", "brow", "lashes", "eyes", "tie_", "gat_", "manggeon", "earring", "eyepatch", "collar", "necklace", "cross"]:
			if str(k).begins_with(h):
				var n: Node3D = hero.parts[k]
				if not n.has_meta("was"): n.set_meta("was", n.visible)
				n.visible = n.get_meta("was") and eye.view != 3


func _down(id: String) -> void:
	if over: return
	match id:
		"hit":
			held = true
			_swing()
		"dodge": _dodge()
		"guard":
			if _busy(): return
			holding = true   # 누르는 동안 막는다(피해 70% 줄임 = 원판). 막 누른 0.25초는 패링(원판, 4초마다)
			pl.guard = true
			guard_end = now + 0.45
			hero.play("parry", 0.05)
			Sfx.play("armor", -4.0, 1.3)
			if R.try_move(pl, "parry", now)[0]:
				pl.parry_at = now
				hud.cool("guard", 0.25)
		"ult": _ultimate()
		"swap": _swap()
var guard_end := -1.0
var holding := false


func _busy() -> bool:   # 큰 기술·쓰러짐 중에는 새 동작을 받지 않는다
	return skill != "" or hero._state in ["knock_down", "get_up"] or hero._state.begins_with("dg_") and now < dodge_end


# ---------- 무기 바꾸기 · 쏘기 (원본 FieldScene: 예비 무기, 명중 0.94/0.92/0.89, 거리·움직임·회피로 깎임, 한 번에 한 발) ----------
var reserve := ""
var next_shot := 0.0
var bolts: Array = []             # 날아갈 화살·탄: [닿을 때, 적, 피해 배수, 큰 기술인가, 평타인가]
var swap_at := -1.0

## 출신의 기존 시각/전투 장비만 쓴다. 사용자가 확정한 외형은 우선하며 이전 저장의 기본 장비도 유지한다.
static func _origin_loadout(current: String, saved_look: bool, sword: String, far_arm: String, origin_id: String, nation: String, year_: int) -> Array:
	var pair := Origin.gear(origin_id, year_)
	var primary := ""
	var secondary := ""
	if not pair.is_empty():
		primary = Origin.visual(str(pair[0]), nation, year_)
		secondary = Origin.visual(str(pair[1]), nation, year_)
		if not saved_look and _origin_arm_ok(primary, year_): current = primary
	# Preserve old handling when the player chose an unsupported/empty hand appearance.
	var active := current if Human.FAMILY.has(current) or _far(current) else sword
	var spare := sword if _far(active) else far_arm
	if not pair.is_empty():
		var candidate := primary if secondary == active else secondary
		if candidate != active and _origin_arm_ok(candidate, year_): spare = candidate
	return [active, spare]

static func _origin_arm_ok(a: String, year_: int) -> bool:
	return a != "" and Human.ARMS.has(a) and int(Human.ARMS[a][4]) <= year_ and (Human.FAMILY.has(a) or _far(a))

static func _far(a: String) -> bool:
	return a != "" and bool(R.weapon(a)[1]) and Human.ARMS.has(a)

# The equipment store owns authorization, era and compatibility. Older
# default/unconfigured saves deliberately retain Human's original left slot.
func _sync_offhand() -> void:
	var equipment = load("res://scripts/personal_equipment.gd")
	if offhand_visual == null:
		offhand_visual = OffhandVisual.new()
		hero.add_child(offhand_visual)
	var item: String = equipment.battle_offhand(arms)
	offhand_visual.sync(hero, arms, item, bool(equipment.ONE_HAND.has(arms)))


# Both tap and held input use the same authored mastery chain limit.
static func next_chain_hit(current: int, mastery_rank: int) -> int:
	return clampi(current + 1, 1, clampi(mastery_rank, 1, 10))


func _swap() -> void:
	if reserve == "" or reserve == arms or over or _busy() or now < swap_at: return
	swap_at = now + 0.7
	_learn()
	var a := arms
	arms = reserve
	reserve = a
	wpn = R.weapon(arms)
	rank = Human.rank_of(int((GameState.saga.get("mastery", {}) as Dictionary).get(arms, 0)))
	pl.guard = false
	pl.combo = 0
	bolts.clear()
	hero.look.arms = arms
	hero.play("idle", 0.08)
	hero._arm()
	_sync_offhand()
	hero.guard()
	next_shot = now + 0.45
	hud.cool("swap", 0.7)
	hud.say(L.t("HR_W_" + arms.to_upper()), Color(0.86, 0.92, 1.0), 0.9)
	Sfx.play("draw", 1.0)

func _fire(big: bool) -> void:
	if now < next_shot: return
	var r := R.try_move(pl, "heavy" if big else "rush", now)
	if not r[0]: return
	_aim()
	if not target.is_empty(): hero.rotation.y = lerp_angle(hero.rotation.y, face, 0.8)
	next_shot = now + (1.05 if str(wpn[0]) == "firearm" else 0.85)
	hero.attack(0)
	bolts.append([now + 0.20, target, float(r[1]) * (R.ult_mult(rank) if big else 1.0), big, not big])

func _loose(b: Array) -> void:   # 시위를 놓는 순간
	var gun := _is_gun(arms)
	var from: Vector3 = hero.position + Vector3(0, 1.42, 0) + hero.global_basis.z.normalized() * 0.7
	var fwd: Vector3 = hero.global_basis.z.normalized()
	var aim_at: Vector3 = from + fwd * 14.0
	var e: Dictionary = b[1]
	var landed := false
	if not e.is_empty() and not e.ac.dead:
		var to: Vector3 = e.man.position - hero.position
		to.y = 0.0
		var ang := rad_to_deg(absf(wrapf(_yaw_to(hero.position, e.man.position) - hero.rotation.y, -PI, PI)))
		if to.length() / U <= float(wpn[2]) + 1.5 and ang <= 40.0:
			var acc := (0.94 if arms == "crossbow" else (0.92 if str(wpn[0]) == "bow" else 0.89)) - 0.27 * clampf(to.length() / U / float(wpn[2]), 0.0, 1.0)
			if vel.length() > 1.5: acc -= 0.10
			if e.man._state in ["walk", "run"]: acc -= 0.085
			if b[3]: acc += 0.08
			landed = rng.randf() <= clampf(acc, 0.35, 0.98)
			var tall: float = 1.2 if not e.man is Beast else 0.6
			aim_at = e.man.position + Vector3(0, tall, 0)
			if not landed: aim_at += hero.global_basis.x.normalized() * (1.0 if rng.randf() < 0.5 else -1.0) * (0.9 + to.length() * 0.055) + Vector3(0, 0.36 if rng.randf() < 0.5 else -0.27, 0) + fwd * 4.0
	_shot(from, aim_at, arms)
	shake = maxf(shake, 0.16 if gun else 0.05)
	if gun: _muzzle(from + fwd * 0.55, fwd)
	if landed:
		if _hurt(e, float(b[2]), 5.0 if b[3] else 2.5, bool(b[3]), 9 if b[3] else basic, true, float(wpn[3])) and b[4]:
			streak = streak + 1 if now - streak_t < 3.0 else 1
			streak_t = now
			hits += 1
			_gain(7.0)
	elif not e.is_empty(): hud.pop_text(_screen(e.man, 1.9), L.t("LB_STRAY"), Color(0.78, 0.76, 0.70))

static func _is_gun(w: String) -> bool:
	return w.contains("pistol") or w.contains("musket") or w == "tanegashima" or w == "ottoman_kubur"

func _muzzle(at: Vector3, fwd: Vector3) -> void:   # 총구 불꽃 한 번과 흰 화약 연기
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.36)
	l.light_energy = 5.0
	l.omni_range = 6.0
	world.add_child(l)
	l.position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(l.queue_free)
	_gun_smoke(at, fwd)

func _gun_smoke(at: Vector3, fwd: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 12 if low else 22
	p.lifetime = 1.7
	p.direction = fwd
	p.spread = 14.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 4.5
	p.damping_min = 2.5
	p.damping_max = 4.5
	p.gravity = Vector3(0.25, 0.3, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var g := Gradient.new()
	g.set_color(0, Color(0.95, 0.92, 0.86, 0.55))
	g.set_color(1, Color(0.8, 0.8, 0.8, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft()
	q.material = m
	p.mesh = q
	world.add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(2.2).timeout.connect(p.queue_free)

func _learn() -> void:   # 숙련은 실제로 맞힌 무기에 쌓인다(원본). 바꿀 때마다 따로 적는다
	if hits <= 0: return
	var ms: Dictionary = GameState.saga.get("mastery", {})
	var was := Human.rank_of(int(ms.get(arms, 0)))
	ms[arms] = mini(9999, int(ms.get(arms, 0)) + hits)
	GameState.saga["mastery"] = ms
	hits = 0
	GameState.save_game()
	if Human.rank_of(int(ms[arms])) > was: hud.hint = L.t("LB_RANK", {"n": Human.rank_of(int(ms[arms]))})

func _swing() -> void:
	if _busy() or over: return
	pl.guard = false
	if wpn[1]:
		_fire(false)
		return
	_aim()
	if not target.is_empty() and _gap(target) < 3.4:   # 빈틈이면 특별한 한 방
		if now < pl.counter or target.ac.stagger > 0.9:
			var back: bool = not _front(target)
			skill = "behind" if back else "riposte"
			skill_at = now + 0.32
			hero.play(skill, 0.06)
			return
	if hero._state.ends_with("_chain"):
		hero.chain_to = next_chain_hit(hero.chain_to, rank)   # 다시 누르면 다음 타로 이어진다
		return
	hero.combo(maxi(rank, 1), 1)


func _dodge() -> void:
	if skill == "ult" or over: return
	var r := R.try_move(pl, "dodge", now)
	if not r[0]: return
	skill = ""
	pl.guard = false
	var w := _wish()
	if w.length() < 0.2: w = hero.global_basis.z * -1.0
	w = w.normalized()
	hero.dodge(hero.global_basis.inverse() * w)
	push = w * 9.0
	_dust(hero.position, 12)
	get_tree().create_timer(0.4).timeout.connect(func(): if is_instance_valid(hero): _dust(hero.position, 10))
	dodge_end = now + 0.42
	hud.cool("dodge", R.MOVES.dodge.cd)
	hud.fired("dodge", 0.7)
	Sfx.play("evade", 2.0)
var dodge_end := -1.0


func _ultimate() -> void:
	if ult < 100.0 or now < next_ult or _busy() or foes.all(func(e): return e.ac.dead or _gap(e) > 30.0 * U): return
	_aim()
	if wpn[1]:   # 쏘는 무기: 숨을 멈추고 한 발에 싣는다
		next_shot = 0.0
		pl.cd.erase("heavy")
		_fire(true)
		ult = 0.0
		next_ult = now + 18.0
		hud.fired("ult", 1.2)
		hud.say(L.t("LB_AIMED"), Color(1.0, 0.86, 0.53), 1.2)
		return
	if not hero.ultimate(): return
	hero.rank = rank
	ult = 0.0
	next_ult = now + 18.0
	skill = "ult"
	skill_at = now + 99.0
	pl.safe = maxf(pl.safe, now + 0.4)
	hud.fired("ult", 1.6)
	hud.say(L.t("LB_ULT"), Color(1.0, 0.86, 0.53), 1.4)
	Sfx.play("bell", -2.0, 0.7)


func _wish() -> Vector3:   # 화면 기준 방향
	var s: Vector2 = hud.stick if not bot else Vector2.ZERO
	var f := Vector3(-sin(yaw), 0, -cos(yaw)) * -1.0
	return f * s.y + f.cross(Vector3.UP) * s.x


func _aim() -> void:
	var best := {}
	var bd := 99.0
	for e in foes:
		if e.ac.dead: continue
		var d := _gap(e) - (0.8 if e == target else 0.0)
		if d < bd:
			bd = d
			best = e
	target = best
	if not best.is_empty() and bd < (float(wpn[2]) * U if wpn[1] else 7.0): face = _yaw_to(hero.position, best.man.position)
var face := PI


func _lunge(d: float) -> void:   # 파고들기: 멀면 더 깊이, 붙어 있으면 제자리
	var k := d
	if not target.is_empty(): k = clampf(_gap(target) - 1.5, 0.0, 1.5)
	push += hero.global_basis.z.normalized() * k * 5.5


## 공격 동작의 발걸음만큼 나아간다. 멀면 더 성큼, 상대 코앞이면 멈춘다
func _glide(m: Node3D, z: float, foe: Dictionary) -> void:
	var k := 1.0
	if not foe.is_empty() and not foe.ac.dead:
		var to: Vector3 = foe.man.position - m.position
		to.y = 0.0
		var room: float = to.length() - (1.60 + (0.62 * (float(Ogre.info(foe.man.kind).height) * foe.man.scale.x - 1.7) if foe.man is Ogre else 0.0))
		k = clampf(room / 0.5, 0.0, 3.0) if z > 0.0 else 1.0
	_move(m, m.global_basis.z.normalized() * z * k)


# ---------- 때리기 ----------
func _on_beat(beat: int, _last: bool) -> void:
	basic = beat
	var r := R.try_move(pl, "rush", now)
	var m: float = r[1]
	if beat >= 3 and streak >= beat - 1 and now - streak_t <= 1.1: m *= 1.0 + minf(0.12, (beat - 2) * 0.015)
	var third: bool = pl.combo >= 3
	_strike(m, float(wpn[2]) if not wpn[1] else 5.0, 120.0, 6.0 if third else 2.5, third or wpn[0] == "blunt", beat, true)
	Sfx.play("swing", 1.0, 0.95 + 0.04 * beat)


func _area(kind: String) -> void:   # 강타·회전 베기·필살기
	var id := kind
	var m := 1.0
	if kind == "ult":
		var near := foes.filter(func(e): return not e.ac.dead and _gap(e) < 12.0 * U).size()
		id = "sweep" if rank >= 4 and near >= 2 else "heavy"
		m = R.ult_mult(rank)
		skill = ""
		shake = 0.5
		_dust(hero.position + hero.global_basis.z, 30, 3.8)
		if ex.wild: ex.wild.blast(hero.position)
	var mv: Dictionary = R.MOVES[id]
	_strike(float(mv.mult) * m, maxf(float(mv.range), float(wpn[2])), float(mv.arc), 5.0, mv.has("stagger") or kind == "ult", 9, false)
	Sfx.play("slash", 4.0, 0.8)
	Sfx.play("spell" if kind == "ult" else "swing", 2.0, 0.8)


func _strike(mult: float, reach: float, arc: float, knock: float, stag: bool, beat: int, plain: bool) -> void:
	var got := 0
	for e in foes:
		if e.ac.dead: continue
		var to: Vector3 = e.man.position - hero.position
		to.y = 0.0
		var ang := rad_to_deg(absf(wrapf(_yaw_to(hero.position, e.man.position) - hero.rotation.y, -PI, PI)))
		if to.length() / U > reach + (1.0 if e.boss else 0.0) or (arc < 360.0 and ang > arc * 0.5): continue
		if _hurt(e, mult, knock, stag, beat, true, float(wpn[3])): got += 1
	for k in kegs.duplicate():
		var kt: Vector3 = k.n.position - hero.position
		kt.y = 0.0
		if kt.length() / U <= reach + 0.6 and (arc >= 360.0 or rad_to_deg(absf(wrapf(_yaw_to(hero.position, k.n.position) - hero.rotation.y, -PI, PI))) <= arc * 0.5): _tap_keg(k, 1 if plain else 3)
	if got == 0: return
	shake = maxf(shake, 0.05 + 0.02 * minf(beat, 6))
	Sfx.play({"blade": "blade", "dagger": "blade", "axe": "slash", "spear": "slash", "blunt": "hit"}.get(str(wpn[0]), "hit"), 4.0, randf_range(0.9, 1.08))
	Sfx.play("hit", 0.0, randf_range(0.75, 0.9))
	if plain:
		streak = streak + 1 if now - streak_t < 3.0 else 1
		streak_t = now
		hits += 1
		_gain(7.0)
		if streak % 5 == 0: hud.say(L.t("LB_STREAK", {"n": streak}), Color(1.0, 0.73, 0.36) if streak < 10 else Color(1.0, 0.49, 0.41), 0.9)
		if not wpn[1] and now - last_auto >= 4.0 and rng.randf() < R.skill_chance(rank):   # 숙련 기술은 저절로 나간다(원본)
			last_auto = now
			var near := foes.filter(func(e): return not e.ac.dead and _gap(e) < 14.0 * STUD).size()
			var id := "sweep" if rank >= 4 and near >= 2 and rng.randf() < 0.5 else "heavy"
			if R.try_move(pl, id, now)[0]:
				skill = id
				skill_at = now + 0.40
				hero.play_mastery_skill(id, "%s_%d" % [Human.FAMILY[arms], 3 if id == "sweep" else 1], 0.08)
				hud.say(L.t("LB_" + id.to_upper()), Color(0.62, 0.90, 1.0), 0.9)


func _gain(g: float) -> void:
	if not mate.is_empty(): gauge = minf(100.0, gauge + g)
	ult = minf(100.0, ult + g)


func _hurt(e: Dictionary, mult: float, knock: float, stag: bool, beat: int, mine: bool, power: float) -> bool:
	var ac: Dictionary = e.ac
	var m: Node3D = e.man
	var from: Vector3 = hero.position if mine else (mate.man as Node3D).position
	var away: Vector3 = m.position - from
	away.y = 0.0
	away = away.normalized()
	var ready: bool = ac.state in ["chase", "recover"]
	if mine and not stag and ready and e.kind in ["archer", "grunt", "boss"] and now - e.dodge >= (5.2 if e.kind == "archer" else 7.0) and rng.randf() < (0.10 if e.boss else (0.22 if e.kind == "archer" else 0.14)):
		e.dodge = now
		e.react = now + 0.5
		m.play("dodge", 0.05)
		e.kb = (away if e.kind == "archer" else away.cross(Vector3.UP) * e.side) * 6.0
		_pop(e, L.t("LB_MISS"), Color(0.8, 0.85, 0.9))
		return false
	var fr := _front(e, from)
	var block: bool = ac.def.has("front") and fr and not stag and ac.state != "stagger"
	var par: bool = mine and not stag and not block and not wpn[1] and e.kind in ["grunt", "charger", "boss"] and fr and ready and now >= e.disarmed and now >= e.parry and rng.randf() < (0.16 if e.boss else (0.20 if e.kind == "charger" else 0.13))
	var wk := R.weakness(ac, fr, _gap(e) / U)
	if e.boss and now < e.weak and wk[0] < 1.8: wk = [1.8, "LB_W_SLAM"]
	if block or par: wk = [1.0, ""]
	var cnt: bool = mine and now < pl.counter
	if cnt: pl.counter = -1.0
	var out := R.damage(ac, mult, {"power": power, "buffed": now < pl.buff, "parried": par, "weak": wk[0], "counter": cnt, "armored": e.boss and now < e.armor, "blocked": block, "stagger": stag})
	var c := Color(1.0, 0.95, 0.80)
	if wk[1] != "": c = Color(1.0, 0.76, 0.35)
	if cnt: c = Color(0.48, 0.94, 0.96)
	_pop(e, str(out[0]) + ("!" if wk[1] != "" or cnt else ""), c)
	if wk[1] != "" and mine and not aim.is_empty(): aim.weak = int(aim.weak) + 1
	if wk[1] != "" and rng.randf() < 0.5: hud.say(L.t(wk[1]), Color(1.0, 0.76, 0.35), 0.9)
	var fam: String = Human.FAMILY.get(arms if mine else mate.man.look.arms, "blade")
	if out[1]:
		_fall(e, away, knock >= 5.0 and rng.randf() < 0.5 or skill == "ult")
		return true
	if par:
		e.parry = now + (6.0 if e.boss else 4.5)
		e.react = now + 0.37
		e.counter = now + 2.2
		m.play("parry", 0.04)
		hero._sparks(m.position + Vector3(0, 1.3, 0) - away * 0.4, Vector3.UP, 18, Color(1.0, 0.82, 0.45), 3.0, "shield")
		Sfx.play("clash", 3.0, 1.1)
		return true
	if block:
		e.react = now + 0.37
		m.play("block", 0.04)
		hero._sparks(m.position + Vector3(0, 1.2, 0) - away * 0.4, Vector3.UP, 14, Color(1.0, 0.82, 0.45), 2.6, "shield")
		Sfx.play("armor", 3.0)
		return true
	if stag and not e.boss and knock >= 4.0 and now - e.fall >= 3.5:   # 넘어졌다 일어난다: 0.78 + 0.79초
		e.fall = now
		e.rise = now + 1.57
		ac.stagger = maxf(ac.stagger, 1.57)
		e.react = now + 1.57
		m.play("knock_down", 0.04)
		m.pace = 1.5
		get_tree().create_timer(0.28).timeout.connect(func(): if is_instance_valid(m): _dust(m.position, 16))
		m.hit_mark(Human.links().weapons.get(fam, {}))
		e.kb = away * 5.0
	elif stag:
		e.react = now + (0.42 if e.boss else 0.8)
		m.play("kneel" if e.boss else "stagger", 0.04)
		m.hit_mark(Human.links().weapons.get(fam, {}))
		if e.boss: e.act = now + 0.42
		else:
			e.disarm += 1
			if e.disarm >= 2 and e.kind != "archer":
				e.disarm = 0
				e.disarmed = now + 3.0
				_pop(e, L.t("LB_DISARM"), Color(0.57, 0.88, 0.96))
	else:
		m.hit_mark(Human.links().weapons.get(fam, {}))
		if ac.state in ["chase", "recover", "idle"] and not e.boss:   # 치려는 중엔 예고 동작을 끊지 않는다
			e.react = now + 0.25
			m.play("hit", 0.04)
	if e.has("wake"):   # 맞으면 모두 깬다
		for x in foes: if x.has("wake"): x.wake = now
	if m.body and m is Beast: m.body.hurt = clampf(1.15 - float(ac.hp) / float(ac.max) * 1.6, 0.0, 1.0)   # 다칠수록 절뚝인다(겉모습만)
	if m.body: m.body.hit(away, 0.45 if e.boss else clampf(0.7 + knock * 0.12, 0.7, 1.5))
	if not e.boss: e.kb += away * knock * 0.55
	if e.boss:
		for k in R.boss_grow(ac):
			hud.say(L.t(k), Color(1.0, 0.43, 0.31), 1.4)
			m._ring(m.position + Vector3(0, 0.05, 0), 4.0, _tint(e), 0.8)
	return true


func _fall(e: Dictionary, away: Vector3, big: bool) -> void:
	var m: Node3D = e.man
	m.die("die_launch" if big else "")
	m.rotation.y = _yaw_to(Vector3.ZERO, -away)
	e.kb = away * (5.0 if big else 2.0)
	e.cast = {}
	Sfx.play("flop", -4.0, 0.9)
	get_tree().create_timer(0.5).timeout.connect(func(): if is_instance_valid(m): _dust(m.position, 18))
	get_tree().create_timer(2.2).timeout.connect(func(): if is_instance_valid(m): m.fade("dust"))
	_drop(e)
	Sfx.play("chain", 0.0)
	if e.boss: aim["boss_first"] = foes.any(func(x): return not x.ac.dead)
	if coming == 0 and foes.all(func(x): return x.ac.dead) and not resting:
		if wave < waves:
			resting = true
			hud.say(L.t("LB_CLEAR", {"n": wave, "all": waves}), Color(0.74, 0.95, 0.70), 1.6)
			get_tree().create_timer(2.4).timeout.connect(_next_wave)
		else: _finish(true)


func _finish(win: bool) -> void:
	if over: return
	over = true
	held = false
	_learn()
	hud.say(L.t("LB_WIN" if win else "LB_LOSE"), Color(1.0, 0.86, 0.5) if win else Color(0.9, 0.5, 0.42), 3.0)
	for b in hud.buttons.values(): b.show = false
	if win:
		Sfx.play("win", -4.0)
		get_tree().create_timer(0.7).timeout.connect(func(): if is_instance_valid(hero): hero.play("victory", 0.2))
		var st := _stars()
		get_tree().create_timer(1.3).timeout.connect(func():
			if not is_instance_valid(hud): return
			hud.say("★".repeat(st[0]) + "☆".repeat(3 - st[0]) + "   " + L.t("LB_AIM_OK" if st[1] else "LB_AIM_NO", {"t": L.t("LB_AIM_" + str(aim.kind).to_upper(), {"n": aim.limit})}), Color(1.0, 0.84, 0.36) if st[1] else Color(0.86, 0.82, 0.74), 3.4)
			Sfx.play("fanfare" if st[1] else "chain", -2.0))
	else:
		hero.die()
		Sfx.play("lose", -4.0)
	get_tree().create_timer(4.8 if win else 3.2).timeout.connect(func(): ended.emit(win))


## 사람들을 치우고 카메라를 돌려준다
func close() -> void:
	fill.queue_free()
	if is_instance_valid(glow): glow.queue_free()
	for q in _spots.values(): q.queue_free()
	_spots.clear()
	hero.queue_free()
	if not mate.is_empty(): mate.man.queue_free()
	if not pet.is_empty(): pet.man.queue_free()
	for e in foes: e.man.queue_free()
	for k in kegs: k.n.queue_free()
	for p in potions: p.n.queue_free()
	queue_free()


# ---------- 매 장면 ----------
## 서로를 바라보고(큰 괴물은 올려다보고), 지치면 숨이 가빠진다
var glow: OmniLight3D
func _eye_of(m: Node3D) -> Vector3:
	return m.position + Vector3(0, (float(Ogre.info(m.kind).height) * 0.86 if m is Ogre else (0.8 if m is Beast else 1.55)) * m.scale.y, 0)

func _eyes() -> void:
	var near: Node3D = null
	var best := 1e9
	for e in foes:
		if e.ac.dead: continue
		var q: float = e.man.position.distance_to(hero.position)
		if q < best:
			best = q
			near = e.man
		if e.man is Human and e.man.body: e.man.body.gaze = _eye_of(hero)
	if hero.body:
		hero.body.gaze = _eye_of(near) if near else Vector3.INF
		hero.body.tired = 1.0 - clampf(float(pl.stamina) / R.STAMINA_MAX, 0.0, 1.0)
	if mate.has("man") and mate.man.body: mate.man.body.gaze = _eye_of(near) if near else _eye_of(hero)
	if low: return
	if glow == null:   # 역광에서도 주인공 팔다리가 또렷하게
		glow = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.93, 0.82)
		glow.light_energy = 1.5
		glow.omni_range = 5.5
		glow.omni_attenuation = 0.8
		glow.shadow_enabled = false
		world.add_child(glow)
	var to := (cam.global_position - hero.position)
	to.y = 0.0
	glow.position = hero.position + to.normalized() * 1.9 + Vector3(0, 2.3, 0)

var detail_at := 0.0

func _process(d: float) -> void:
	if hero == null or hud == null: return
	d = minf(d, 0.05)
	now += d
	var ed := d * (0.24 if now < slow_until else 1.0)
	if bot: _auto()
	if not over: _hero(d)
	for e in foes: _foe(e, ed)
	if not over:
		_ally(d)
		_dog(d)
		_things(d)
		if hud.is_visible_in_tree(): _watch()
	_apart()
	# 시선·발밑 풀·먼지만 저빈도 갱신, 판정과 카메라는 매 프레임 유지.
	if not low or now >= detail_at:
		detail_at = now + 0.08
		_eyes()
		_ground_life()
	_place_cam(1.0 - exp(-d * 6.0))
	_panel()


func _hero(d: float) -> void:
	R.regen(pl, d)
	if pl.guard:
		if holding:
			guard_end = maxf(guard_end, now + 0.10)
			if hero._state in ["idle", "guard", "walk"]: hero.play("block", 0.10)
		elif now >= guard_end:
			pl.guard = false
			hero.guard()
	if poison > now and now >= poison_next:   # 두목 독: 4초 동안 1초마다 2
		poison_next += 1.0
		pl.hp = maxf(0.0, pl.hp - 2)
		hud.pop_text(_screen(hero, 1.9), "2", Color(0.55, 0.9, 0.35))
	if skill != "" and now >= skill_at:
		var s := skill
		skill = ""
		if s in ["heavy", "sweep"]: _area(s)
		elif s in ["riposte", "behind"]:
			_lunge(0.3)
			_strike(1.0, 6.0, 140.0, 2.5, false, 5, true)
			hud.say(L.t("LB_" + s.to_upper()), Color(0.48, 0.94, 0.96), 0.9)
	elif skill == "ult" and not hero._state.begins_with("ult_"): skill = ""
	for b in bolts.duplicate():
		if now >= float(b[0]):
			bolts.erase(b)
			_loose(b)
	if held and wpn[1]: _swing()
	elif held and not _busy() and not hero._state.ends_with("_chain"): _swing()
	elif held and hero._state.ends_with("_chain") and hero.beat_i >= hero.chain_to: hero.chain_to = next_chain_hit(hero.chain_to, rank)
	var w := _wish()
	var acting: bool = hero.is_act(hero._state) and hero.anim.is_playing()
	var speed := 18.0 * STUD * (0.65 if now < slowed else 1.0) * (0.45 if pl.guard else 1.0)
	var goal := w * speed if not acting else Vector3.ZERO
	vel = vel.lerp(goal, 1.0 - exp(-d * 12.0))
	push *= exp(-d * 6.5)
	var from: Vector3 = hero.position
	_move(hero, (vel + push) * d)
	if not acting:
		if vel.length() > 0.4:
			face = atan2(vel.x, vel.z)
			GaitSync.travel(hero, hero.position - from, d, vel.length(), true)
		elif hero._state in ["walk", "run", "idle"]: hero.guard()
	hero.rotation.y = lerp_angle(hero.rotation.y, face, 1.0 - exp(-d * (18.0 if acting else 11.0)))
	if pl.hp <= 0.0: _finish(false)


func _foe(e: Dictionary, d: float) -> void:
	var m: Node3D = e.man
	var ac: Dictionary = e.ac
	e.kb *= exp(-d * 7.0)
	_move(m, e.kb * d)
	if ac.dead or over:
		if not ac.dead and m._state in ["walk", "run"]: m.guard()
		return
	if _asleep(e): return
	var to: Vector3 = hero.position - m.position
	to.y = 0.0
	var dist := to.length() / U
	if e.boss: _boss(e, dist)
	_tread(e)
	if m is Beast:   # 노릴 때는 낮게, 칠 때는 성난 몸짓으로
		m.body.low = 0.55 if ac.state == "windup" else (0.3 if ac.state == "chase" and dist < 9.0 and m._state in ["walk", "guard", "idle"] else 0.0)
		m.body.mood = "angry"
	if not (e.cast as Dictionary).is_empty(): return
	var may: bool = now >= next_turn and now >= e.turn and now >= e.react and now >= e.act and _melee_slot()
	_chain(e)
	var ev := R.step(ac, d, dist, may and (e.get("chain", []) as Array).is_empty())
	if ev[0] == "telegraph":
		next_turn = now + clampf(ac.def.windup + 0.2, 0.8, 1.3)
		e.turn = now + maxf(2.2, ac.def.windup + ac.def.active + ac.def.recover + 0.3)
		e.warn = now + ac.def.windup
		_act(e, ac.def.windup)
		if ac.def.has("aoe"): m._ring(m.position + Vector3(0, 0.05, 0), ac.def.range * U, Color(1.0, 0.3, 0.2), ac.def.windup)
	elif ev[0] == "strike": _pattern(e, ev[1])
	if now >= e.react and ac.state != "stagger":
		var ang := _yaw_to(m.position, hero.position)
		if ac.state in ["chase", "idle", "windup"]: m.rotation.y = lerp_angle(m.rotation.y, ang, 1.0 - exp(-d * (4.0 if ac.state == "windup" else 8.0)))
		var want := _tactic(e, dist)
		if want.length() > 0.05 and ac.state == "chase":
			var from: Vector3 = m.position
			_move(m, want * d)
			if not m.is_act(m._state) or not m.anim.is_playing(): GaitSync.travel(m, m.position - from, d, want.length(), true)
		elif m._state in ["walk", "run", "idle"]: m.guard()


## 같은 순서로 현재 공격 수만 확인하고, 이미 한도에 닿으면 배열을 더 만들지 않는다.
func _melee_slot() -> bool:
	var live := 0
	for x in foes:
		if x.ac.state == "windup" or x.ac.state == "active" or not (x.cast as Dictionary).is_empty():
			live += 1
			if live >= R.MELEE_TOKENS: return false
	return true


## 자리 잡기: 방패는 앞을 막고, 칼잡이는 좌우로 돌고, 돌격병은 바깥에서, 사수는 거리를 둔다. 같은 편끼리 겹치지 않는다
func _near(m: Node3D) -> Dictionary:
	var best := {}
	var bd := 1e9
	for e in foes:
		if e.ac.dead: continue
		var x: float = e.man.position.distance_to(m.position)
		if x < bd:
			bd = x
			best = e
	return best

func _tactic(e: Dictionary, dist: float) -> Vector3:
	var m: Node3D = e.man
	var sp: float = float(e.ac.def.speed) * STUD
	var wish := R.wish(e.ac, dist)
	if now >= e.think:
		e.think = now + 0.65 + rng.randf() * 0.25
		var f: Vector3 = hero.global_basis.z.normalized()
		var side: Vector3 = f.cross(Vector3.UP) * e.side
		var r: float = e.ac.def.range * U * 0.85
		match e.kind:
			"shield": e.goal = hero.position + f * r
			"grunt": e.goal = hero.position + (side * 0.85 - f * 0.35).normalized() * r
			"charger": e.goal = hero.position + (side * 0.9 + f * 0.6).normalized() * r
			"archer": e.goal = hero.position + (f * 0.8 + side * 0.6).normalized() * 9.0
			_: e.goal = hero.position + (m.position - hero.position).normalized() * r
	var v := Vector3.ZERO
	var g: Vector3 = e.goal - m.position
	g.y = 0.0
	if wish < 0: v = (m.position - hero.position).normalized() * sp
	elif g.length() > 0.5: v = g.normalized() * (sp if dist > 7.0 or wish > 0 else 1.3)
	for x in foes:
		if x == e or x.ac.dead: continue
		var a: Vector3 = m.position - x.man.position
		a.y = 0.0
		var gap := a.length()
		if gap < 1.5: v += a.normalized() * (1.5 - gap) * 2.5
	var h: Vector3 = m.position - hero.position
	h.y = 0.0
	if h.length() < 1.3: v += h.normalized() * 2.0
	return v


## 싸움 전 모습: 불을 쬐고, 이야기하고, 순찰하고, 짐승은 기지개를 켠다 → 우리를 알아채면 차례로 일어선다
var calm_until := 2.4
func _at_home(e: Dictionary, i: int) -> void:
	var m: Node3D = e.man
	e["wake"] = calm_until + 0.18 * i
	m.rotation.y = rng.randf_range(-1.2, 1.2) if not e.boss else 0.0
	if m is Beast:
		m.play("idle", 0.0)
		m.body.act(["stretch", "yawn", "scan", "shake", "groom"][i % 5])
	elif not m is Ogre: m.play(["talk", "idle_fold", "drink", "idle_b", "talk"][i % 5], 0.0)
	else: m.play("idle", 0.0)

func _asleep(e: Dictionary) -> bool:   # 아직 모르고 있나
	if not e.has("wake"): return false
	if now < e.wake and not over: return true
	e.erase("wake")
	e.man.guard()
	Sfx.play("whoosh", -14.0, 1.3)
	return false


## 덩치가 걸으면 발마다 땅이 울린다
func _tread(e: Dictionary) -> void:
	var m: Node3D = e.man
	if not (m is Ogre or (e.boss and m is Beast)) or not m._state in ["walk", "run", "trot"]: return
	var half := int(m.anim.current_animation_position / maxf(0.01, m.anim.current_animation_length) * 2.0)
	if half == int(e.get("half", -1)): return
	e["half"] = half
	var near := clampf(1.0 - m.position.distance_to(hero.position) / 14.0, 0.0, 1.0)
	shake = maxf(shake, 0.10 * near)
	Sfx.play("flop", -16.0 + 8.0 * near, 0.45)
	_dust(m.position, 4)


func _act(e: Dictionary, secs: float) -> void:   # 예고 시간에 맞춰 휘두르기 속도를 조절한다
	var m: Node3D = e.man
	m.attack(rng.randi() % 3)
	m.hit_in(secs)
	e.act_end = now + secs


## 적의 연속기(오너 2026-12-27 23:03 "몹 연속 공격 패턴도 없는 거 같은데"). [이름, [[다음 타까지 초, 피해 몫]…]].
## 한 벌의 피해 합은 원판 한 대와 같다. 첫 타를 패링하면 나머지가 끊기고, 막고 있으면 끝까지 버틴다. 마지막 타는 늦게 들어와 서두르면 당한다
const CHAINS := {
	"grunt": [["", [[0.0, 1.0]]], ["LB_C_TWO", [[0.0, 0.4], [0.42, 0.6]]], ["LB_C_THREE", [[0.0, 0.3], [0.36, 0.3], [0.72, 0.4]]]],
	"shield": [["", [[0.0, 1.0]]], ["LB_C_BASH", [[0.0, 0.3], [0.62, 0.7]]]],
	"charger": [["", [[0.0, 1.0]]], ["LB_C_SPIN", [[0.0, 0.6], [0.50, 0.4]]]],
	"archer": [["", [[0.0, 1.0]]], ["LB_C_SHOTS", [[0.0, 0.5], [0.40, 0.5]]]],
	"boss": [["", [[0.0, 1.0]]], ["LB_C_THREE", [[0.0, 0.3], [0.45, 0.3], [0.85, 0.4]]]]}

func _pattern(e: Dictionary, hit: bool) -> void:
	var l: Array = CHAINS[e.kind]
	var n := 0 if rng.randf() < 0.35 else 1 + rng.randi() % (l.size() - 1)
	if n == int(e.get("last_chain", -1)): n = (n + 1) % l.size()
	if n == 2 and danger < 2: n = 1
	e["last_chain"] = n
	var c: Array = l[n][1]
	e["chain"] = []
	_foe_hit(e, hit, float(c[0][1]))
	if c.size() < 2 or e.ac.state == "stagger" or e.ac.dead: return
	var at := now
	for q in c.slice(1):
		at += float(q[0]) if e.chain.is_empty() else float(q[0]) - float(c[1][0])
		e.chain.append({"at": at, "k": float(q[1]), "from": now if e.chain.is_empty() else float(e.chain[-1].at)})
	e.act = at + 0.5
	e.turn = maxf(e.turn, at + 1.0)
	next_turn = maxf(next_turn, at + 0.25)
	_pop(e, L.t(l[n][0]), Color(1.0, 0.70, 0.35))
	_swing_on(e)

func _swing_on(e: Dictionary) -> void:
	var secs: float = maxf(0.12, float(e.chain[0].at) - now)
	e.man.attack(1 + rng.randi() % 2)
	e.man.hit_in(secs)
	e.ac.t = minf(e.ac.t, 0.0)   # 이어 치는 동안은 물러나지 않는다

func _chain(e: Dictionary) -> void:
	var l: Array = e.get("chain", [])
	if l.is_empty(): return
	if e.ac.dead or e.ac.stagger > 0.0 or e.ac.state == "stagger":   # 패링·기절이면 끊긴다
		e.chain = []
		return
	e.man.rotation.y = lerp_angle(e.man.rotation.y, _yaw_to(e.man.position, hero.position), 0.10)
	if now < float(l[0].at): return
	var q: Dictionary = l.pop_front()
	var reach: float = float(e.ac.def.range) + 0.6
	var ang := absf(wrapf(_yaw_to(e.man.position, hero.position) - e.man.rotation.y, -PI, PI))
	Sfx.play("swing", -2.0, 0.9)
	_foe_hit(e, _gap(e) / U <= reach and ang < 1.1, float(q.k))
	if not e.chain.is_empty() and e.ac.stagger <= 0.0: _swing_on(e)


func _foe_hit(e: Dictionary, hit: bool, part := 1.0) -> void:
	var m: Node3D = e.man
	m.pace = 1.0
	if e.ac.def.has("charge"): e.kb += m.global_basis.z.normalized() * clampf(_gap(e) - 1.2, 0.0, 6.0) * 6.8
	if e.kind == "archer" and not e.wild: _shot(m.position + Vector3(0, 1.4, 0), hero.position + Vector3(0, 1.2, 0), m.look.arms)
	if not hit: return
	_take(maxf(1.0, float(e.ac.def.dmg) * part), e)


func _take(dmg: float, e: Dictionary) -> bool:
	if now < pl.safe:   # 무적 회피 중 맞을 뻔 = 완벽 회피
		if now > slow_until:
			slow_until = now + 0.72
			pl.counter = now + 1.6
			_gain(18.0)
			hud.say(L.t("LB_PERFECT"), Color(0.48, 0.94, 0.96), 1.2)
			Sfx.play("coin", -4.0, 1.4)
		return false
	if pl.ward:
		pl.ward = false
		hud.say(L.t("LB_WARD"), Color(0.6, 0.8, 1.0), 1.0)
		hero._ring(hero.position + Vector3(0, 0.9, 0), 1.6, Color(0.5, 0.75, 1.0), 0.5)
		return false
	var r := R.take_hit(pl, dmg, now)
	if hero.body: hero.body.hit(hero.position - e.man.position, 1.2 if e.boss else 0.8)
	if r[1]:
		_gain(18.0)
		pl.stamina = minf(R.STAMINA_MAX, pl.stamina + 25.0)
		e.ac.stagger = 1.4
		e.ac.state = "stagger"
		e.react = now + 1.4
		if e.boss: e.man.play("kneel", 0.05)
		else:
			e.man.play("guard_break", 0.05)
			get_tree().create_timer(0.55).timeout.connect(func(): if is_instance_valid(e.man) and not e.ac.dead and e.ac.stagger > 0.3: e.man.status("stun", e.ac.stagger))
		hero.parry_ok()
		slow_until = now + 0.25
		hud.say(L.t("LB_PARRY"), Color(1.0, 0.86, 0.5), 1.1)
		Sfx.play("ring", 4.0)
		return false
	if r[0] <= 0: return false
	streak = 0
	hud.hurt = 1.0
	shake = maxf(shake, 0.12)
	hud.pop_text(_screen(hero, 1.9), str(r[0]), Color(1.0, 0.45, 0.36))
	Sfx.play("hit", 3.0, 0.8)
	if not pl.guard and skill == "" and not hero._state.ends_with("_chain"):
		hero.play("knock_down" if dmg >= 20.0 and pl.hp > 0.0 else "hit", 0.04)
		push = (hero.position - e.man.position).normalized() * 3.0
	elif pl.guard:
		hero.play("block", 0.04)
		hero._sparks(hero.position + Vector3(0, 1.25, 0) + hero.global_basis.z * 0.4, Vector3.UP, 16, Color(1.0, 0.82, 0.45), 2.8, "shield")
		Sfx.play("armor", 4.0)
		hud.say(L.t("LB_BLOCKED"), Color(0.75, 0.88, 1.0), 0.7)
	if not pl.guard and e.elite and now >= e.slow:
		e.slow = now + 8.0
		slowed = now + 3.0
		hero.status("slow", 3.0)
		hud.say(L.t("LB_SLOW"), Color(0.55, 0.75, 1.0), 1.0)
	elif not pl.guard and e.boss and now >= e.venom and now >= poison:
		e.venom = now + 10.0
		poison = now + 4.0
		poison_next = now + 1.0
		hero.status("poison", 4.0)
		hud.say(L.t("LB_POISON"), Color(0.55, 0.9, 0.35), 1.0)
	return true


# ---------- 두목 기술 ----------
func _tint(e: Dictionary) -> Color:
	return BOSS_TINT.get(e.role, Color(1.0, 0.43, 0.28))

func _boss(e: Dictionary, dist: float) -> void:
	var ac: Dictionary = e.ac
	var m: Node3D = e.man
	var ph := R.phase(ac)
	if not e.get("intro") and dist <= 18.0:
		e.intro = true
		e.act = now + 1.0
		m.play("taunt", 0.1)
		m._ring(m.position + Vector3(0, 0.05, 0), 6.0, _tint(e), 0.9)
		hud.say(L.t("LB_BOSS"), _tint(e), 1.8)
		Sfx.play("bell", 0.0, 0.5)
	if ph > e.phase:
		e.phase = ph
		m._ring(m.position + Vector3(0, 0.05, 0), 5.0, _tint(e), 0.7)
		if ph >= 4:
			e.armor = now + 6.0
			hud.say(L.t("LB_LAST"), Color(1.0, 0.3, 0.25), 1.4)
	var c: Dictionary = e.cast
	if not c.is_empty():
		if c.id == "charge" and now < c.at: m.rotation.y = lerp_angle(m.rotation.y, _yaw_to(Vector3.ZERO, c.dir), 0.2)
		if now >= c.at: _boss_go(e, c)
		return
	if not ac.state in ["chase", "idle"] or now < e.weak or now < next_turn or now < e.act or dist > 28.0 or now < e.next: return
	var l: Array = (R.BOSS[e.role] as Array).filter(func(s): return s[1] <= ph and now >= float(e.ready.get(s[0], 0.0)))
	if l.is_empty(): return
	var s: Array = l[rng.randi() % l.size()]
	for x in l:
		if x[0] != e.last_skill: s = x
	for x in l:
		if x[1] == ph and not e.ready.has(x[0]): s = x
	e.last_skill = s[0]
	e.ready[s[0]] = now + float(s[3])
	e.next = now + [8.0, 8.0, 6.5, 5.0, 3.5][ph]
	c = {"id": s[0], "at": now + float(s[2]), "from": now, "o": m.position, "points": [], "r": 0.0, "dir": (hero.position - m.position).normalized()}
	match s[0]:
		"wave", "sweep": c.r = 9.0 * U
		"roar": c.r = 6.0 * U
		"charge": c.len = clampf(_gap(e) + 6.0 * STUD, 12.0 * STUD, 34.0 * STUD)
		"ambush", "volley", "rupture", "crossfire", "snare":
			c.r = (5.0 if s[0] == "ambush" else 3.5) * U
			var a: Vector3 = hero.position
			var f: Vector3 = c.dir
			var sd := f.cross(Vector3.UP)
			c.points = [a]
			if s[0] == "volley": c.points += [a + sd * c.r * 1.5, a - sd * c.r * 1.5]
			elif s[0] == "rupture": c.points += [a + f * c.r * 1.5, a - f * c.r * 1.5]
			elif s[0] == "crossfire": c.points += [a + sd * c.r * 1.8, a - sd * c.r * 1.8, a + f * c.r * 1.8, a - f * c.r * 1.8]
	e.cast = c
	_mark(c, float(s[2]))
	if s[0] in ["rally", "frenzy"] and m is Human:
		m.play_skill_gesture("boss_" + str(s[0]), 0.12)
	else: m.play(BOSS_ACT.get(s[0], "heavy_1"), 0.12)
	m.hit_in(float(s[2]))
	hud.say(L.t("LB_S_" + str(s[0]).to_upper()), _tint(e), float(s[2]))


func _mark(c: Dictionary, secs: float) -> void:   # 바닥 예고: 차오르는 붉은 원
	var pts: Array = c.points if not (c.points as Array).is_empty() else [c.o]
	if c.id == "charge":
		pts = []
		for i in 6: pts.append(c.o + c.dir * c.len * (i + 1) / 6.0)
	if c.id in ["frenzy", "guard", "rally"]: return
	for p in pts:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		var r: float = c.r if c.r > 0.0 else 1.5
		pm.size = Vector2.ONE * r * 2.0
		pm.subdivide_width = 12
		pm.subdivide_depth = 12
		mi.mesh = pm
		var mt := ShaderMaterial.new()
		mt.shader = load("res://shaders/ground_warn.gdshader")
		mt.set_shader_parameter("inner", 3.0 / 9.0 if c.id == "sweep" else 0.0)
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		mi.position = Vector3(p.x, ex.ground(p.x, p.z) + 0.10, p.z)
		var tw := mi.create_tween()
		tw.tween_method(func(k: float): mt.set_shader_parameter("k", k), 0.0, 1.0, secs)
		tw.tween_callback(mi.queue_free)


func _boss_go(e: Dictionary, c: Dictionary) -> void:
	e.cast = {}
	var m: Node3D = e.man
	m.pace = 1.0
	if e.ac.stagger > 0.0: return
	e.weak = now + (1.9 if c.id == "charge" else 1.3)
	e.ac.state = "recover"
	e.ac.t = 0.0
	e.next = maxf(e.next, e.weak)
	var dmg: float = e.ac.def.dmg * float(R.BOSS_DMG.get(c.id, 0.0))
	var flat := hero.position - (c.o as Vector3)
	flat.y = 0.0
	shake = maxf(shake, 0.3)
	Sfx.play("shot", -3.0, 0.5)
	_dust(m.position, 26, 3.4)
	if ex.wild: ex.wild.blast(m.position)
	match c.id:
		"wave", "sweep", "roar":
			m._ring(c.o + Vector3(0, 0.06, 0), c.r, _tint(e), 0.5)
			if c.id == "wave": m._crack(c.o, _tint(e))
			var hit: bool = flat.length() <= c.r and (c.id != "sweep" or flat.length() >= 3.0 * U)
			if hit and _take(dmg, e) and c.id == "roar": slowed = now + 2.5
		"ambush", "volley", "rupture", "crossfire", "snare":
			var hit := false
			for p in c.points:
				m._ring(p + Vector3(0, 0.06, 0), c.r, _tint(e), 0.45)
				m._sparks(p + Vector3(0, 0.2, 0), Vector3.UP, 16, _tint(e), 4.0, "heavy")
				if Vector2(hero.position.x - p.x, hero.position.z - p.z).length() <= c.r: hit = true
			if c.id == "ambush":   # 뛰어들어 덮친다
				var q: Vector3 = c.points[0]
				e.kb = (q - m.position).limit_length(8.0) * 6.8
			if hit and _take(dmg, e) and c.id == "snare": slowed = now + 2.0
		"charge":
			e.kb = c.dir * c.len * 6.8
			var side: float = absf(flat.dot((c.dir as Vector3).cross(Vector3.UP)))
			if side < 1.5 and flat.dot(c.dir) > -0.5 and flat.dot(c.dir) < c.len + 1.0: _take(dmg, e)
		"guard": e.armor = maxf(e.armor, now + 0.65)
		"rally":
			for x in foes:
				x.side *= -1.0
				x.think = 0.0
		"frenzy":
			var w: float = e.ac.def.windup
			var rc: float = e.ac.def.recover
			e.ac.def.windup = w * 0.55
			e.ac.def.recover = rc * 0.6
			m.status("burn", 5.0)
			get_tree().create_timer(5.0).timeout.connect(func():
				e.ac.def.windup = w
				e.ac.def.recover = rc)


# ---------- 동료 ----------
func _ally(d: float) -> void:
	if mate.is_empty(): return
	var m: Node3D = mate.man
	var foe := {}
	var bd := 99.0
	for e in foes:
		if e.ac.dead: continue
		var x: float = (e.man.position - m.position).length()
		if x < bd:
			bd = x
			foe = e
	var c := {"hp": pl.hp / pl.max, "stamina": pl.stamina, "ward": pl.ward, "buffed": now < pl.buff, "streak": streak if now - streak_t < 3.0 else 0, "near": 0, "far": 0, "regular": 0, "warn": false, "weak": false}
	for e in foes:
		if e.ac.dead: continue
		var g := _gap(e) / U
		if g <= 30.0: c.far += 1
		if g <= 12.0: c.near += 1
		if g <= 14.0 and not e.boss: c.regular += 1
		if g <= 28.0 and (e.ac.state == "windup" or not (e.cast as Dictionary).is_empty()): c.warn = true
		if e.boss and (now < e.weak or e.ac.state == "recover"): c.weak = true
	if gauge >= 35.0 and now >= next_help and c.far > 0 and now >= mate.act:
		var id := R.pick_skill(mate.role, mate.ready, now, c)
		if id != "" and _help(id, foe): return
	if now < mate.act: return
	# 곁에서 함께 싸운다: 자리를 잡고 가끔 칼을 맞댄다(이 견제는 피해 없음 — 원본에 동료 평타 수치가 없다)
	var ranged: bool = not Human.FAMILY.has(m.look.arms)
	var spot: Vector3 = hero.position + hero.global_basis.x.normalized() * 1.7 - hero.global_basis.z.normalized() * 0.9
	if not foe.is_empty() and not ranged and bd < 7.0:
		var ln: Vector3 = (foe.man.position - hero.position)
		ln.y = 0.0
		ln = ln.normalized() if ln.length() > 0.1 else Vector3.FORWARD
		var sd := ln.cross(Vector3.UP) * (1.0 if (m.position - hero.position).dot(ln.cross(Vector3.UP)) >= 0.0 else -1.0)
		spot = foe.man.position + (sd + ln * 0.35).normalized() * 1.7
	var g2 := spot - m.position
	g2.y = 0.0
	if not foe.is_empty(): m.rotation.y = lerp_angle(m.rotation.y, _yaw_to(m.position, foe.man.position), 1.0 - exp(-d * 7.0))
	if m.is_act(m._state) and m.anim.is_playing(): return
	if g2.length() > 0.6:
		var v := g2.normalized() * minf(4.4, 1.2 + g2.length())
		var from: Vector3 = m.position
		_move(m, v * d)
		GaitSync.travel(m, m.position - from, d, v.length(), true)
	else:
		if m._state in ["walk", "run", "idle"]: m.guard()
		if now >= mate.spar and bd < 2.4 and not ranged:
			mate.spar = now + rng.randf_range(1.6, 3.0)
			m.combo(rng.randi_range(2, 5))


func _help(id: String, foe: Dictionary) -> bool:
	var m: Node3D = mate.man
	var c: Color = Human.DODGE_TINT.get(mate.role, Color.WHITE)
	var list := foes.filter(func(e): return not e.ac.dead and _gap(e) <= 30.0 * U)
	list.sort_custom(func(a, b): return _gap(a) < _gap(b))
	match id:
		"heal": pl.hp = minf(pl.max, pl.hp + pl.max * 0.25)
		"armor": pl.ward = true
		"rally": pl.buff = now + 8.0
		"luck":
			pl.stamina = R.STAMINA_MAX
			pl.hp = minf(pl.max, pl.hp + pl.max * 0.1)
		"read":
			for e in foes:
				if not e.ac.dead and not e.boss and _gap(e) <= 14.0 * U:
					e.ac.stagger = 1.5
					e.react = now + 1.5
					e.man.status("stun", 1.5)
		"volley", "snipe":
			for e in list.slice(0, 1 if id == "snipe" else 3):
				_shot(m.position + Vector3(0, 1.4, 0), e.man.position + Vector3(0, 1.2, 0), m.look.arms)
				_hurt(e, 3.0 if id == "snipe" else 1.2, 1.5, id == "snipe", 0, false, 1.0)
		"bash":
			var near := list.filter(func(e): return _gap(e) < 12.0 * U)
			if near.is_empty(): return false
			foe = near[0]
			m.position = foe.man.position + (m.position - foe.man.position).normalized() * 1.5
			m.rotation.y = _yaw_to(m.position, foe.man.position)
			_hurt(foe, 1.8, 5.0, true, 0, false, 1.0)
	gauge -= 35.0
	next_help = now + 12.0
	mate.ready[id] = now + float(R.SKILLS[id])
	mate.act = now + 1.1
	mate.line = L.t("LB_K_" + id.to_upper())
	mate.line_t = now + 2.4
	if id in ["volley", "snipe"]: m.attack(0)
	elif id == "bash": m.play("%s_1" % Human.FAMILY.get(m.look.arms, "blade"), 0.06)
	else:
		if m is Human: m.play_skill_gesture(id, 0.1)
		else: m.play("taunt", 0.1)
		hero._pillar(c, 1.0)
	m._ring(m.position + Vector3(0, 0.05, 0), 1.6, c, 0.6)
	Sfx.play("coin", -8.0, 0.8)
	return true


func _shot(a: Vector3, b: Vector3, w: String) -> void:   # 화살·총알 한 발
	var gun := _is_gun(w)
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.02, 0.02, 0.35 if gun else 0.75)
	mi.mesh = bx
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(1.0, 0.8, 0.45) if gun else Color(0.42, 0.30, 0.18)
	mt.emission_enabled = gun
	mt.emission = Color(1.0, 0.7, 0.3)
	mi.material_override = mt
	world.add_child(mi)
	mi.look_at_from_position(a, b)
	var tw := mi.create_tween()
	tw.tween_property(mi, "position", b, a.distance_to(b) / (60.0 if gun else 32.0))
	tw.tween_callback(mi.queue_free)
	Sfx.play("shot" if gun else "loose", 1.0, 1.1)


# ---------- 자잘한 것 ----------
func _gap(e: Dictionary) -> float:
	return Vector2(e.man.position.x - hero.position.x, e.man.position.z - hero.position.z).length()

func _yaw_to(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)

func _front(e: Dictionary, from := Vector3.INF) -> bool:   # 그 적이 이쪽을 보고 있나
	var f: Vector3 = (from if from != Vector3.INF else hero.position) - e.man.position
	f.y = 0.0
	return e.man.global_basis.z.normalized().dot(f.normalized()) > 0.35

func _move(m: Node3D, v: Vector3) -> void:
	var p := m.position + v
	var o := Vector2(p.x - mid.x, p.z - mid.z).limit_length(ARENA)
	p.x = mid.x + o.x
	p.z = mid.z + o.y
	p.y = lerpf(m.position.y, ex.ground(p.x, p.z), 0.35)
	m.position = p

## 발밑 그늘: 그림자를 끈 폰에서도 몸이 땅에 붙어 보이게
var _spots := {}
static var _shade_mesh: PlaneMesh
static var _shade_mat: ShaderMaterial
static func _shade_assets() -> void:
	if _shade_mesh != null: return
	_shade_mesh = PlaneMesh.new()
	_shade_mesh.size = Vector2.ONE
	_shade_mat = ShaderMaterial.new()
	_shade_mat.shader = load("res://shaders/foot_shade.gdshader")

func _spot(m: Node3D, r: float) -> void:
	var q: MeshInstance3D = _spots.get(m)
	if q == null:
		q = MeshInstance3D.new()
		_shade_assets()
		q.mesh = _shade_mesh
		q.material_override = _shade_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(q)
		_spots[m] = q
	q.visible = m.visible
	var p := m.position
	var s := r * 2.0 * m.scale.x
	var n := Vector3(ex.ground(p.x - 0.4, p.z) - ex.ground(p.x + 0.4, p.z), 0.8, ex.ground(p.x, p.z - 0.4) - ex.ground(p.x, p.z + 0.4)).normalized()
	var f := m.global_basis.z.normalized()
	var x := n.cross(f).normalized()
	q.global_transform = Transform3D(Basis(x * s, n, x.cross(n) * s * (1.5 if m is Beast else 1.0)), Vector3(p.x, ex.ground(p.x, p.z) + 0.05, p.z))

func _dust(at: Vector3, n: int, v := 1.6) -> void:   # 발밑에서 이는 흙먼지
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.9
	c.amount = n if not low else maxi(4, n / 2)
	c.lifetime = 0.9
	c.direction = Vector3.UP
	c.spread = 78.0
	c.initial_velocity_min = v * 0.4
	c.initial_velocity_max = v
	c.gravity = Vector3(0.3, -0.5, 0.2)
	c.damping_min = 1.2
	c.damping_max = 2.4
	c.scale_amount_min = 0.25
	c.scale_amount_max = 0.7
	_dust_assets()
	c.scale_amount_curve = _dust_curve
	c.color_ramp = _dust_ramp
	c.mesh = _dust_mesh
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(c)
	c.position = at + Vector3(0, 0.12, 0)
	c.emitting = true
	get_tree().create_timer(1.6).timeout.connect(c.queue_free)

static var _dust_curve: Curve
static var _dust_ramp: Gradient
static var _dust_mesh: QuadMesh
static func _dust_assets() -> void:
	if _dust_mesh != null: return
	_dust_curve = Curve.new()
	_dust_curve.add_point(Vector2(0, 0.35))
	_dust_curve.add_point(Vector2(1, 1.0))
	_dust_ramp = Gradient.new()
	_dust_ramp.colors = PackedColorArray([Color(0.52, 0.42, 0.30, 0.42), Color(0.55, 0.46, 0.34, 0.0)])
	_dust_mesh = QuadMesh.new()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _soft()
	_dust_mesh.material = mt

static var _puff: GradientTexture2D
static func _soft() -> Texture2D:
	if _puff == null:
		_puff = GradientTexture2D.new()
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(0.5, 0.02)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_puff.gradient = g
		_puff.width = 64
		_puff.height = 64
	return _puff

func _ground_life() -> void:   # 풀이 사람을 피해 눕고, 뛰면 먼지가 인다
	_spot(hero, 0.42)
	var i := 0
	var l: Array = [hero]
	if not mate.is_empty(): l.append(mate.man)
	if not pet.is_empty(): l.append(pet.man)
	for e in foes: l.append(e.man)
	for m in l:
		if m != hero: _spot(m, 0.42 if not m is Beast else 0.36)
		if i < 7 and ex.wild: ex.wild.part(i, m.position, 1.0, 0.8)
		i += 1
	if vel.length() > 3.5 and now >= step_at:
		step_at = now + 0.28
		_dust(hero.position, 4, 0.8)
var step_at := 0.0

func _apart() -> void:   # 몸끼리 겹치지 않게 조금씩 밀어낸다(주인공은 덜 밀린다)
	var l: Array = [[hero, 0.25]]
	if not mate.is_empty(): l.append([mate.man, 1.0])
	if not pet.is_empty() and not pet.man.busy(): l.append([pet.man, 1.2])
	for e in foes:
		if not e.ac.dead and now >= e.rise: l.append([e.man, 0.55 if e.boss else 1.0])
	for i in l.size():
		for j in range(i + 1, l.size()):
			var a: Node3D = l[i][0]
			var b: Node3D = l[j][0]
			var v := a.position - b.position
			v.y = 0.0
			var want := 0.55 * (_girth(a) + _girth(b))
			var n := v.length()
			if n >= want: continue
			var u := v / n if n > 0.01 else Vector3.RIGHT
			var w: float = l[i][1] + l[j][1]
			_move(a, u * (want - n) * 0.35 * l[i][1] / w)
			_move(b, -u * (want - n) * 0.35 * l[j][1] / w)

func _girth(m: Node3D) -> float:
	return m.scale.x * (2.3 if m is Ogre else 1.0)

func _screen(m: Node3D, h: float) -> Vector2:
	var vp := cam.get_viewport() as SubViewport
	if m is Ogre: h *= float(Ogre.info(m.kind).height) / 1.75
	return cam.unproject_position(m.position + Vector3(0, h * m.scale.y, 0)) * size / Vector2(vp.size)

func _pop(e: Dictionary, s: String, c: Color) -> void:
	if not cam.is_position_behind(e.man.position): hud.pop_text(_screen(e.man, 1.9), s, c)

func _place_cam(k: float) -> void:
	var look := hero.position
	var n := 1.0
	for e in foes:
		if not e.ac.dead:
			look += e.man.position * 0.35
			n += 0.35
	look /= n
	var to := look - hero.position
	if to.length() > 0.8: yaw = lerp_angle(yaw, atan2(to.x, to.z), k * 0.6)
	var dt := get_process_delta_time()
	eye.tick(dt)
	var orbit: Vector2 = eye.orbit
	var zoom: float = eye.zoom
	var view: int = eye.view
	var v: Array = VIEWS[view]
	var f := Vector3(sin(yaw + orbit.x), 0, cos(yaw + orbit.x))
	var at := hero.position.lerp(look, 0.42 if view != 3 else 0.0) + Vector3(0, 1.0, 0)
	if view == 3:   # 내 눈
		var h := Vector3(sin(hero.rotation.y), 0, cos(hero.rotation.y))
		cam.position = cam.position.lerp(hero.position + Vector3(0, float(v[1]) * hero.scale.y, 0) + h * 0.10, 1.0 - exp(-dt * 24.0))
		var see: Vector3 = (target.man.position + Vector3(0, 1.1, 0)) if not target.is_empty() and is_instance_valid(target.man) and not target.ac.dead and eye.free_t <= 0.0 else hero.position + f * 6.0 + Vector3(0, 1.4 - orbit.y * 4.0, 0)
		if see.distance_to(cam.position) > 0.6: cam.quaternion = cam.quaternion.slerp(Basis.looking_at(see - cam.position).get_rotation_quaternion(), 1.0 - exp(-dt * 9.0))
	else:
		var back: float = float(v[0]) * zoom * (1.13 if not hud_boss.is_empty() and not hud_boss.ac.dead else 1.0) * (0.86 if skill == "ult" else 1.0)
		var p := hero.position - f * back * cos(orbit.y * 0.8) + f.cross(Vector3.UP) * float(v[2]) + Vector3(0, float(v[1]) * lerpf(1.0, zoom, 0.6) + orbit.y * back * 0.8, 0)
		p.y = maxf(p.y, ex.ground(p.x, p.z) + 0.6)
		cam.position = cam.position.lerp(p, k)
		if eye.free_t > 0.0: at = hero.position + Vector3(0, 1.1, 0)
		cam.look_at(at)
	fill.global_basis = Basis.from_euler(Vector3(-0.6, cam.global_rotation.y + 0.5, 0))
	shake = maxf(0.0, shake - get_process_delta_time() * 0.9)
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake * 0.25
		cam.v_offset = randf_range(-1, 1) * shake * 0.25
	cam.fov = lerpf(cam.fov, float(v[3]) - (6.0 if skill == "ult" else 0.0), k)


func _panel() -> void:
	hud.sides[0] = {"name": str(GameState.saga.captain), "tex": Faces.hero(), "tag": L.t("LB_COMBO", {"n": rank}), "bars": [[pl.hp, pl.max, Color(0.78, 0.20, 0.14), "%d" % int(ceil(pl.hp))], [pl.stamina, R.STAMINA_MAX, Color(0.30, 0.62, 0.36), "", 7.0]]}
	var t: Dictionary = hud_boss if not hud_boss.is_empty() and not hud_boss.ac.dead else target
	if t.is_empty() or t.ac.dead: hud.sides[1] = {}
	else: hud.sides[1] = {"name": (L.t("LB_ALPHA", {"name": L.t("LB_" + str(t.sp).to_upper())}) if t.boss else L.t("LB_" + str(t.sp).to_upper())) if t.wild else L.t("LB_N_" + str(t.kind).to_upper()), "tag": "", "bars": [[t.ac.hp, t.ac.max, Color(0.80, 0.34, 0.14), "%d" % int(t.ac.hp)]]}
	hud.buttons.ult.on = ult >= 100.0 and now >= next_ult
	hud.buttons.ult.num = "" if ult >= 100.0 else "%d" % int(ult)


func _cue(h: Control, p: Vector2, left: float) -> void:   # 지금 막으면 패링: 하늘빛 고리가 좁혀 든다
	if left > 0.45 or left < 0.0: return
	var ok := left <= 0.25
	h.draw_arc(p - Vector2(0, 16), 12.0 + left * 44.0, 0, TAU, 32, Color(0.45, 0.95, 1.0, 1.0 if ok else 0.5), 4.0 if ok else 2.0, true)

func _marks(h: Control) -> void:   # 적 머리 위 예고, 동료·동물 초상
	for e in foes:
		if e.ac.dead or cam.is_position_behind(e.man.position): continue
		var p := _screen(e.man, 2.05)
		var w := 34.0 if low else 48.0
		if not e.boss:
			h.draw_rect(Rect2(p.x - w * 0.5, p.y, w, 4), Color(0.05, 0.05, 0.08, 0.75))
			h.draw_rect(Rect2(p.x - w * 0.5, p.y, w * e.ac.hp / e.ac.max, 4), Color(0.86, 0.30, 0.16) if not e.elite else Color(0.92, 0.66, 0.22))
		if e.ac.state == "windup":
			var k: float = clampf(e.ac.t / e.ac.def.windup, 0, 1)
			var c := Color(1.0, 0.85, 0.3).lerp(Color(1.0, 0.2, 0.12), k)
			h.draw_arc(p - Vector2(0, 16), 9, -PI * 0.5, -PI * 0.5 + TAU * k, 24, c, 3.5, true)
			h._text(p - Vector2(12, 10), "!", 17, c, HORIZONTAL_ALIGNMENT_CENTER, 24, true)
			if not e.wild or e.kind != "archer": _cue(h, p, float(e.ac.def.windup) - float(e.ac.t))
		elif not (e.get("chain", []) as Array).is_empty():   # 다음 타가 들어오는 때
			var nx: Dictionary = e.chain[0]
			var k2: float = clampf(1.0 - (float(nx.at) - now) / maxf(0.05, float(nx.at) - float(nx.from)), 0, 1)
			h.draw_arc(p - Vector2(0, 16), 9, -PI * 0.5, -PI * 0.5 + TAU * k2, 24, Color(1.0, 0.35, 0.15), 3.5, true)
			h._text(p - Vector2(20, 10), "×%d" % e.chain.size(), 13, Color(1.0, 0.6, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 40, true)
			_cue(h, p, float(nx.at) - now)
	var s := 40.0 if low else 58.0
	var y := 70.0 if low else 108.0
	for i in 2:
		var r := Rect2(12 + i * (s + 8), y, s, s)
		h.draw_rect(r, Color(0.06, 0.07, 0.10, 0.72))
		if i == 0 and not mate.is_empty():
			var tex: Texture2D = mate.tex
			if tex:
				var ts := tex.get_size()
				var q := minf(ts.x, ts.y)
				h.draw_texture_rect_region(tex, r, Rect2((ts.x - q) * 0.5, 0, q, q))
			h.draw_rect(Rect2(r.position + Vector2(0, s + 2), Vector2(s * gauge / 100.0, 4)), Color(0.45, 0.85, 0.80))
			if now < float(mate.get("line_t", -1.0)): h._text(r.position + Vector2(s * 2 + 20, s * 0.6), str(mate.line), 13 if low else 18, Color(0.66, 0.95, 0.88))
		elif i == 1 and not pet.is_empty():
			if pet.tex: h.draw_texture_rect(pet.tex, r, false)
			if now < pet.line_t:
				h.draw_rect(r.grow(2), Color(1.0, 0.78, 0.4), false, 3.0)
				h._text(r.position + Vector2(s + 12, s * 0.98), str(pet.get("line", "")), 13 if low else 18, Color(1.0, 0.86, 0.56))
		else:
			h._text(r.position + Vector2(0, s * 0.62), L.t("LB_PET" if i == 1 else "LB_NOBODY"), 10 if low else 13, Color(0.75, 0.72, 0.65), HORIZONTAL_ALIGNMENT_CENTER, s)
		h.draw_rect(r, Color(0.90, 0.72, 0.36, 1.0 if (not mate.is_empty() if i == 0 else not pet.is_empty()) else 0.45), false, 2.0)


## 시험·촬영용 손: 예고가 끝나 갈 때 막거나 피하고, 틈이 나면 친다
func _auto() -> void:
	if over: return
	holding = false
	_aim()
	var hot := false
	for e in foes:
		if not e.ac.dead and e.ac.state == "windup" and _gap(e) < e.ac.def.range * U * 1.2 and e.ac.t > e.ac.def.windup - 0.18: hot = true
		if not (e.cast as Dictionary).is_empty() and now > e.cast.at - 0.2: hot = true
	if hot and R.can(pl, "parry", now) and not _busy() and rng.randf() < 0.6: _down("guard")
	elif hot and R.can(pl, "dodge", now): _down("dodge")
	elif ult >= 100.0: _down("ult")
	elif not target.is_empty():
		var g := _gap(target)
		if g > 7.5 and not wpn[1] and foes.size() > 1 and now > swap_at + 3.0: _down("swap")   # 멀면 활, 붙으면 칼
		elif g < 3.0 and wpn[1] and now > swap_at + 1.0: _down("swap")
		elif wpn[1]:
			held = false
			_swing()
		elif g > 2.6 and not hero.is_act(hero._state):
			held = false
			var dt := get_process_delta_time()
			var from: Vector3 = hero.position
			_move(hero, (target.man.position - hero.position).normalized() * 4.5 * dt)
			GaitSync.travel(hero, hero.position - from, dt, 4.5, true)
			face = _yaw_to(hero.position, target.man.position)
		elif g <= 3.0:
			if not hero._state.ends_with("_chain") or hero.beat_i >= hero.chain_to: _down("hit")
