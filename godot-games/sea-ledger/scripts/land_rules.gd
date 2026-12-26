class_name LandRules
extends RefCounted
## 지상전 규칙(원본 ActionCombat.luau · FieldScene.luau 숫자 그대로). 화면과 무관한 계산만 한다.
## 거리 1 = 2스터드. 화면 미터로 바꾸는 값은 land_battle.gd 에 있다.
const COMBO_WINDOW := 0.45
const COMBO_MULT := [1.0, 1.0, 1.6]
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 12.0
const BASE_DMG := 10.0
const MELEE_TOKENS := 2
const MOVES := {
	"rush": {"cd": 0.0, "stamina": 0.0, "mult": 1.0, "range": 5.0, "arc": 120.0},
	"heavy": {"cd": 3.0, "stamina": 0.0, "mult": 2.5, "range": 5.0, "arc": 90.0, "stagger": true},
	"sweep": {"cd": 5.0, "stamina": 0.0, "mult": 1.6, "range": 7.0, "arc": 360.0},
	"parry": {"cd": 4.0, "stamina": 0.0, "mult": 0.0, "range": 0.0, "arc": 0.0},
	"dodge": {"cd": 2.0, "stamina": 10.0, "mult": 0.0, "range": 0.0, "arc": 0.0, "invuln": 0.35}}
const ENEMIES := {
	"grunt": {"hp": 40, "speed": 12.0, "dmg": 6, "windup": 0.7, "active": 0.2, "recover": 0.8, "range": 4.0, "aggro": 45.0},
	"archer": {"hp": 28, "speed": 10.0, "dmg": 7, "windup": 0.9, "active": 0.15, "recover": 1.2, "range": 28.0, "aggro": 55.0, "keep": 14.0},
	"shield": {"hp": 70, "speed": 9.0, "dmg": 8, "windup": 0.8, "active": 0.25, "recover": 1.0, "range": 4.0, "aggro": 40.0, "front": 0.7},
	"charger": {"hp": 50, "speed": 13.0, "dmg": 12, "windup": 1.0, "active": 0.25, "recover": 1.3, "range": 12.0, "aggro": 50.0, "charge": true},
	"boss": {"hp": 720, "speed": 8.0, "dmg": 20, "windup": 1.1, "active": 0.3, "recover": 1.4, "range": 10.0, "aggro": 80.0, "aoe": true, "boss": true}}
const WEAK := {"shield": ["LB_W_BACK", 1.6], "charger": ["LB_W_CHARGE", 2.0], "archer": ["LB_W_CLOSE", 1.6], "grunt": ["LB_W_BREAK", 1.4], "boss": ["LB_W_SLAM", 1.8]}
## 무기 = [계열, 원거리, 사거리, 위력] (Weapons.luau 기본 9종 + 지역 무기는 기본값을 물려받음)
const WEAPON := {"sword": ["blade", false, 5.0, 1.0], "dagger": ["dagger", false, 3.5, 0.7], "axe": ["axe", false, 5.0, 1.35], "spear": ["spear", false, 8.0, 1.0], "mace": ["blunt", false, 4.5, 1.2],
	"crossbow": ["firearm", true, 26.0, 1.25], "bow": ["bow", true, 26.0, 1.25], "gun": ["firearm", true, 22.0, 1.1], "fist": ["fist", false, 3.0, 0.8]}
const BASE_OF := {"rapier": "sword", "cutlass": "sword", "katana": "sword", "hwando": "sword", "dao": "sword", "shamshir": "sword", "talwar": "sword", "dagger": "dagger", "axe": "axe", "doubleaxe": "axe", "mace": "mace", "warhammer": "mace", "spear": "spear", "staff": "spear", "crossbow": "crossbow",
	"english_longbow": "bow", "japanese_yumi": "bow", "korean_gakgung": "bow", "chinese_recurve": "bow", "ottoman_composite": "bow", "indian_composite": "bow", "african_hunting_bow": "bow", "american_hunting_bow": "bow"}
const SKILLS := {"bash": 10.0, "rally": 16.0, "volley": 12.0, "snipe": 14.0, "heal": 14.0, "armor": 18.0, "read": 12.0, "luck": 20.0}
const CATS := {"warrior": ["bash", "rally"], "gunner": ["volley", "snipe"], "clergy": ["heal", "armor"], "doctor": ["heal", "read"], "navigator": ["rally", "read"], "merchant": ["luck", "armor"], "scholar": ["read", "snipe"]}
const PRIMARY := {"warrior": "bash", "gunner": "volley", "clergy": "armor", "doctor": "heal", "navigator": "rally", "merchant": "luck", "scholar": "read"}
const JOB_WORDS := [["doctor", ["의사", "군의관", "외과", "치료사", "doctor", "surgeon"]], ["clergy", ["성직", "신부", "수녀", "승려", "비구니", "순례", "수도", "pilgrim", "priest", "monk"]], ["gunner", ["포수", "포술", "포병"]], ["scholar", ["학자", "수석", "조수", "필사", "연구", "지식 여행", "박물"]],
	["navigator", ["항해", "조타", "도선", "선장", "선원", "explorer", "여행자", "관측"]], ["merchant", ["merchant", "상인", "회계", "장부", "농부", "농", "광", "감독"]], ["warrior", ["soldier", "privateer", "pirate", "무사", "수군", "부선장", "귀족", "시종", "갑판장"]]]
## 두목 기술: [이름, 열리는 단계, 예고, 다시 쓰기]
const BOSS := {
	"giant": [["wave", 1, 1.1, 9.0], ["charge", 2, 0.85, 8.0], ["roar", 3, 0.7, 11.0], ["frenzy", 4, 0.5, 14.0]],
	"bandit": [["ambush", 1, 0.85, 8.0], ["charge", 2, 1.0, 9.0], ["rally", 3, 1.1, 12.0], ["frenzy", 4, 0.7, 14.0]],
	"pirate": [["volley", 1, 1.1, 10.0], ["crossfire", 2, 1.1, 10.0], ["roar", 3, 0.9, 11.0], ["frenzy", 4, 0.7, 14.0]],
	"looter": [["wave", 1, 1.1, 9.0], ["rupture", 2, 1.2, 10.0], ["volley", 3, 1.1, 12.0], ["frenzy", 4, 0.7, 14.0]],
	"hunter": [["snare", 1, 1.2, 9.0], ["ambush", 2, 1.2, 10.0], ["crossfire", 3, 1.2, 12.0], ["frenzy", 4, 0.7, 14.0]],
	"caravan": [["sweep", 1, 1.2, 9.0], ["charge", 2, 1.2, 10.0], ["crossfire", 3, 1.2, 12.0], ["frenzy", 4, 0.7, 14.0]],
	"mine": [["rupture", 1, 1.2, 9.0], ["wave", 2, 1.2, 10.0], ["crossfire", 3, 1.2, 12.0], ["sweep", 4, 1.2, 14.0]],
	"mountain": [["volley", 1, 1.2, 9.0], ["charge", 2, 1.2, 10.0], ["snare", 3, 1.2, 12.0], ["sweep", 4, 1.2, 14.0]]}
const BOSS_DMG := {"wave": 0.9, "sweep": 0.95, "roar": 0.4, "charge": 1.2, "rupture": 1.05, "snare": 0.55, "ambush": 0.85, "volley": 0.85, "crossfire": 0.85}

static func kinds(danger: int) -> Array:
	match clampi(danger, 1, 5):
		1: return ["grunt", "grunt", "archer", "grunt"]
		2: return ["grunt", "archer", "grunt", "shield"]
		3: return ["grunt", "archer", "shield", "charger"]
		4: return ["grunt", "archer", "shield", "charger", "archer"]
	return ["archer", "shield", "charger", "grunt", "archer", "charger"]

static func enemy_hp(kind: String) -> int:   # fieldEnemyMaxHp
	return int(floor(float(ENEMIES[kind].hp) * (2.75 if kind == "boss" else (2.55 if kind in ["shield", "charger"] else 2.35)) + 0.5))

static func weapon(id: String) -> Array:
	return WEAPON[BASE_OF.get(id, "gun" if id != "" else "fist")]

static func category(job: String) -> String:
	for e in JOB_WORDS:
		for w in e[1]:
			if job.contains(w): return e[0]
	return "warrior"

static func skill_chance(rank: int) -> float:
	if rank >= 5: return minf(0.25, 0.17 + (rank - 5) * 0.016)
	return [0.0, 0.0, 0.08, 0.11, 0.14][clampi(rank, 0, 4)]

static func ult_mult(rank: int) -> float:
	return 1.5 if rank >= 10 else (1.35 if rank >= 8 else (1.2 if rank >= 4 else 1.1))

# ---------- 주인공 ----------
static func new_player(hp := 100.0) -> Dictionary:
	return {"hp": hp, "max": hp, "stamina": STAMINA_MAX, "combo": 0, "last": -100.0, "cd": {}, "safe": -1.0, "guard": false, "parry_at": -100.0, "ward": false, "buff": -1.0, "counter": -1.0}

static func regen(p: Dictionary, dt: float) -> void:
	p.stamina = minf(STAMINA_MAX, p.stamina + STAMINA_REGEN * dt)

static func can(p: Dictionary, id: String, now: float) -> bool:
	return float(p.cd.get(id, -100.0)) <= now and p.stamina >= float(MOVES[id].stamina)

## 동작 시도: [되나, 피해 배수]
static func try_move(p: Dictionary, id: String, now: float) -> Array:
	if not can(p, id, now): return [false, 0.0]
	var mv: Dictionary = MOVES[id]
	p.stamina -= mv.stamina
	if mv.cd > 0.0: p.cd[id] = now + mv.cd
	var m: float = mv.mult
	if id == "rush":
		p.combo = p.combo + 1 if now - p.last <= COMBO_WINDOW and p.combo < 3 else 1
		p.last = now
		m = COMBO_MULT[p.combo - 1]
		if p.combo >= 3: p.last = -100.0
	if mv.has("invuln"): p.safe = now + mv.invuln
	return [true, m]

static func take_hit(p: Dictionary, dmg: float, now: float) -> Array:   # [들어온 피해, 패링 성공]
	if now < p.safe: return [0, false]
	if now - p.parry_at <= 0.25: return [0, true]
	var d := int(floor(dmg * 0.3 + 0.5)) if p.guard else int(dmg)
	p.hp = maxf(0.0, p.hp - d)
	return [d, false]

# ---------- 적 ----------
static func new_enemy(kind: String) -> Dictionary:
	return {"kind": kind, "def": (ENEMIES[kind] as Dictionary).duplicate(), "hp": float(enemy_hp(kind)), "max": float(enemy_hp(kind)), "state": "idle", "t": 0.0, "dead": false, "stagger": 0.0}

static func step(e: Dictionary, dt: float, dist: float, may := true) -> Array:   # ["telegraph"|"strike"|"", 닿았나]
	if e.dead: return ["", false]
	if e.stagger > 0.0:
		e.stagger = maxf(0.0, e.stagger - dt)
		e.state = "stagger"
		return ["", false]
	if e.state == "stagger": e.state = "chase"
	e.t += dt
	var d: Dictionary = e.def
	match e.state:
		"idle":
			if dist <= d.aggro:
				e.state = "chase"
				e.t = 0.0
		"chase":
			if dist > d.aggro * 1.5: e.state = "idle"
			elif dist <= d.range and may:
				e.state = "windup"
				e.t = 0.0
				return ["telegraph", false]
		"windup":
			if e.t >= d.windup:
				e.state = "active"
				e.t = 0.0
				return ["strike", dist <= d.range * 1.2]
		"active":
			if e.t >= d.active:
				e.state = "recover"
				e.t = 0.0
		"recover":
			if e.t >= d.recover:
				e.state = "chase"
				e.t = 0.0
	return ["", false]

static func wish(e: Dictionary, dist: float) -> int:
	if e.dead or e.state != "chase": return 0
	if e.def.has("keep") and dist < e.def.keep: return -1
	return 1 if dist > e.def.range * 0.9 else 0

static func weakness(e: Dictionary, front: bool, dist: float) -> Array:   # [배수, 이름 열쇠]
	if e.dead: return [1.0, ""]
	var k: String = e.kind
	if (k == "shield" and not front) or (k in ["charger", "boss"] and e.state == "recover") or (k == "archer" and dist <= 6.0) or (k == "grunt" and e.state == "windup"):
		return [WEAK[k][1], WEAK[k][0]]
	return [1.0, ""]

## o: power·buffed·parried·weak·counter·armored·blocked·stagger → [피해, 쓰러짐]
static func damage(e: Dictionary, mult: float, o := {}) -> Array:
	if e.dead: return [0, false]
	var b: float = BASE_DMG * float(o.get("power", 1.0)) * (1.3 if o.get("buffed") else 1.0) * (0.52 if o.get("parried") else 1.0) * float(o.get("weak", 1.0)) * (2.0 if o.get("counter") else 1.0) * (0.6 if o.get("armored") else 1.0) * mult
	if o.get("blocked") and e.def.has("front"): b *= 1.0 - float(e.def.front)
	var d := maxi(1, int(floor(b + 0.5)))
	e.hp = maxf(0.0, e.hp - d)
	if e.hp <= 0.0:
		e.dead = true
		e.state = "dead"
		return [d, true]
	if o.get("stagger") and not e.def.has("boss"):
		e.stagger = 0.8
		e.state = "stagger"
	return [d, false]

static func phase(e: Dictionary) -> int:
	var r: float = e.hp / maxf(1.0, e.max)
	return 4 if r < 0.15 else (3 if r < 0.4 else (2 if r < 0.7 else 1))

static func boss_grow(e: Dictionary) -> Array:   # advanceBossAbilities → 이번에 열린 변화 이름들
	var out := []
	if e.dead or not e.def.has("boss"): return out
	var r: float = e.hp / maxf(1.0, e.max)
	if r < 0.66 and not e.get("p2"):
		e.p2 = true
		e.def.speed *= 1.25
		e.def.windup *= 0.85
		out.append("LB_FAST")
	if r < 0.33 and not e.get("p3"):
		e.p3 = true
		e.def.range *= 1.2
		e.def.recover *= 1.6
		out.append("LB_REACH")
	if r <= 0.5 and not e.get("rage"):
		e.rage = true
		e.def.windup *= 0.7
		e.def.recover *= 0.7
		e.def.speed *= 1.3
		out.append("LB_RAGE")
	return out

## 동료가 지금 쓸 기술 고르기(원본 score·choose). c: hp 비율·stamina·near(12)·far(30)·regular(14)·warn·weak·streak·ward·buffed
static func pick_skill(role: String, ready: Dictionary, now: float, c: Dictionary) -> String:
	var best := ""
	var top := 44.9
	for id in CATS.get(role, CATS.warrior):
		var n := 0.0
		match id:
			"heal": n = 100 if c.hp <= 0.45 else (55 if c.hp <= 0.75 else 0)
			"armor": n = 95 if not c.ward and c.warn else (45 if not c.ward and c.near >= 2 else 0)
			"read": n = 80 if c.regular >= 2 else (45 if c.regular > 0 else 0)
			"rally": n = (85 if c.streak >= 4 or c.weak else 35) if not c.buffed and c.far > 0 else 0
			"luck": n = 80 if c.stamina < STAMINA_MAX * 0.4 or c.hp < 0.65 else 0
			"volley": n = 90 if c.far >= 3 else (30 if c.far > 0 else 0)
			"snipe": n = (90 if c.weak or c.warn else 45) if c.far > 0 else 0
			"bash": n = (85 if c.weak or c.streak >= 3 else 45) if c.near > 0 else 0
		if n > 0 and id == PRIMARY.get(role, ""): n += 8
		if float(ready.get(id, 0.0)) <= now and n > top:
			best = id
			top = n
	return best
