class_name Combat
## 자동 해전 규칙 — 로블록스판 Combat.luau 를 한 줄씩 옮겼다(포격 5라운드 → 접현 백병전 12라운드).
## 숫자·순서·난수 호출 순서까지 원본과 같아야 한다. tools/parity 가 같은 시드로 원본과 비교한다.
## 스킬 표는 data/combat.json(원본 Skills.luau 추출).

const RANGED_ROUNDS := 5
const BOARDING_ROUNDS := 12
const MAX_LOG := 60
const PIRATE_NAMES := ["검은 갈매기호", "붉은 파도호", "안개 속의 늑대호", "녹슨 닻호", "북해의 독수리호"]

static var skills := {}

static func load_data() -> Dictionary:
	if skills.is_empty():
		var f := FileAccess.open("res://data/combat.json", FileAccess.READ)
		skills = JSON.parse_string(f.get_as_text()) if f else {}
	return skills

static func _rt(f: Dictionary) -> Dictionary:
	var c := f.duplicate(true)
	return {"f": c, "cd": {}, "speedDebuff": 0.0, "rally": 0, "stunned": 0, "luck": 1.0}

static func _tick(r: Dictionary) -> void:
	for id in r.cd.keys():
		if r.cd[id] > 0:
			r.cd[id] = r.cd[id] - 1

static func _pick(rt: Dictionary, phase: String) -> String:
	var S: Dictionary = load_data().get("Skills", {})
	for id in rt.f.skills:
		var s: Dictionary = S.get(id, {})
		if not s.is_empty() and (s.phase == "any" or s.phase == phase) and int(rt.cd.get(id, 0)) <= 0:
			if not s.steamOnly or (rt.f.steam and rt.f.fuel > 0):
				rt.cd[id] = int(s.cooldown)
				return id
	return ""

static func _down(r: Dictionary) -> bool:
	return r.f.hull <= 0 or r.f.crew <= 0

static func _r(x: float) -> int:
	return int(floor(x + 0.5))

static func _ranged(x: Dictionary, y: Dictionary, rng: Callable, say: Callable, round_n: int) -> void:
	var f: Dictionary = x.f
	var base: float = f.cannons * 1.6 * f.cannonMult * x.luck * (0.8 + 0.4 * rng.call())
	var hull_dmg := base
	var crew_dmg := base * 0.06
	var text := "포격"
	var id := _pick(x, "ranged")
	match id:
		"broadside":
			hull_dmg = base * 1.8; text = "일제 사격"
		"chain_shot":
			hull_dmg = base * 0.6; y.speedDebuff = minf(0.5, y.speedDebuff + 0.2); text = "사슬탄"
		"grapeshot":
			hull_dmg = base * 0.3; crew_dmg = f.cannons * 0.7 * f.cannonMult * (0.8 + 0.4 * rng.call()); text = "산탄"
		"ram":
			var mine: float = f.speed * (1 - x.speedDebuff)
			var theirs: float = maxf(1, y.f.speed * (1 - y.speedDebuff))
			hull_dmg = base * clampf(1.2 + (mine / theirs - 1) * 2, 1.0, 3.0)
			f.hull = maxf(1, f.hull - hull_dmg * 0.1); text = "충각 돌진"
		"steam_burst":
			f.fuel -= 1; hull_dmg = base * 2.5; y.speedDebuff = minf(0.5, y.speedDebuff + 0.1); text = "증기 분사"
		"repair":
			f.hull = minf(f.maxHull, f.hull + f.maxHull * 0.08); hull_dmg = base * 0.5; text = "응급 수리"
		"relic_ward":
			f.hull = minf(f.maxHull, f.hull + f.maxHull * 0.14); hull_dmg = base * 0.5; text = "유물의 가호"
		"predator_decoy":
			hull_dmg = base * 0.4; crew_dmg = base * 0.15; y.luck = maxf(0.7, y.luck - 0.1); text = "맹수 울음"
		"chart_course":
			hull_dmg = base * 1.0; y.speedDebuff = minf(0.5, y.speedDebuff + 0.35); text = "해도 항로 차단"
		"star_fix":
			hull_dmg = base * 2.0; text = "별자리 조준"
		"pressure_valve":
			hull_dmg = base * 2.2; text = "압력 밸브 방출"
		"gravity_calc":
			hull_dmg = base * 2.4; text = "만유인력 계산"
		"chrono_fix":
			hull_dmg = base * 1.0; y.speedDebuff = minf(0.5, y.speedDebuff + 0.3); text = "정밀 항로 차단"
		"buttress":
			f.hull = minf(f.maxHull, f.hull + f.maxHull * 0.12); hull_dmg = base * 0.5; text = "버팀목 보강"
		"lightning_rod":
			hull_dmg = base * 0.5; crew_dmg = base * 0.1; y.luck = maxf(0.7, y.luck - 0.15); text = "피뢰침 신호"
		"telescope_range":
			hull_dmg = base * 1.8; y.speedDebuff = minf(0.5, y.speedDebuff + 0.15); text = "망원경 관측"
	var d := _r(hull_dmg * (1 - y.f.pumpReduction))
	var c := _r(crew_dmg)
	y.f.hull = maxf(0, y.f.hull - d)
	y.f.crew = maxf(0, y.f.crew - c)
	say.call("[%d] %s: %s! 선체 -%d, 선원 -%d" % [round_n, f.name, text, d, c])

static func _boarding(x: Dictionary, y: Dictionary, rng: Callable, say: Callable, round_n: int) -> void:
	var f: Dictionary = x.f
	if x.stunned > 0:
		x.stunned -= 1
		say.call("[%d] %s: 붙잡혀서 움직이지 못한다" % [round_n, f.name])
		return
	var buff := 1.25 if x.rally > 0 else 1.0
	if x.rally > 0:
		x.rally -= 1
	var base: float = f.crew * 0.12 * f.meleeMult * x.luck * (0.8 + 0.4 * rng.call()) * buff
	var dmg := base
	var text := "백병전"
	var id := _pick(x, "boarding")
	match id:
		"cutlass_flurry":
			dmg = base * 1.6; text = "베기 연타"
		"pistol_volley":
			dmg = base * 1.3 + f.crew * 0.02; text = "총병 연사"
		"rally":
			x.rally = 2; dmg = base * 0.8; text = "사기 고양"
		"surgeon":
			f.crew = minf(f.maxCrew, f.crew + floor(f.maxCrew * 0.05 + 0.5)); dmg = base * 0.8; text = "군의관 치료"
		"steam_hook":
			y.stunned = 1; text = "증기 갈고리"
		"repair":
			f.hull = minf(f.maxHull, f.hull + f.maxHull * 0.08); dmg = base * 0.7; text = "응급 수리"
		"relic_ward":
			f.hull = minf(f.maxHull, f.hull + f.maxHull * 0.14); dmg = base * 0.6; text = "유물의 가호"
		"herbal_remedy":
			f.crew = minf(f.maxCrew, f.crew + floor(f.maxCrew * 0.09 + 0.5)); dmg = base * 0.7; text = "약초 치료"
		"bribe_gunners":
			y.stunned = 1; dmg = base * 0.5; text = "뇌물 공작"
	var d := _r(dmg)
	y.f.crew = maxf(0, y.f.crew - d)
	say.call("[%d] %s: %s! 적 선원 -%d" % [round_n, f.name, text, d])

static func _finish(w: String, reason: String, round_n: int, log: Array, ra: Dictionary, rb: Dictionary) -> Dictionary:
	return {"winner": w, "reason": reason, "rounds": round_n, "log": log, "a": ra.f, "b": rb.f}

static func _down_outcome(ra: Dictionary, rb: Dictionary) -> Array:
	var a_down := _down(ra)
	var b_down := _down(rb)
	if not a_down and not b_down:
		return []
	if a_down and b_down:
		return ["draw", "sunk"]
	var loser: Dictionary = ra if a_down else rb
	return ["b" if a_down else "a", "sunk" if loser.f.hull <= 0 else "crew"]

static func run(a: Dictionary, b: Dictionary, rng: Callable, fort := false) -> Dictionary:
	var ra := _rt(a)
	var rb := _rt(b)
	var log: Array = []
	var say := func(s: String) -> void:
		if log.size() < MAX_LOG:
			log.append(s)
	var round_n := 0
	ra.luck = 0.85 + 0.3 * rng.call()
	rb.luck = 0.85 + 0.3 * rng.call()
	say.call("%s vs %s, 해전 시작!" % [a.name, b.name])
	for _i in (20 if fort else RANGED_ROUNDS):
		round_n += 1
		_tick(ra); _tick(rb)
		_ranged(ra, rb, rng, say, round_n)
		_ranged(rb, ra, rng, say, round_n)
		if _down(ra) or _down(rb):
			break
	var wr := _down_outcome(ra, rb)
	if fort:
		if not wr.is_empty() and wr[0] == "a" and rb.f.hull <= 0:
			return _finish("a", "sunk", round_n, log, ra, rb)
		if not wr.is_empty() and wr[0] == "b":
			return _finish("b", wr[1], round_n, log, ra, rb)
		return _finish("draw", "stalemate", round_n, log, ra, rb)
	if not wr.is_empty():
		return _finish(wr[0], wr[1], round_n, log, ra, rb)
	if ra.f.crew < rb.f.crew * 0.3:
		say.call("%s: 선원이 너무 적다. 전장을 이탈한다" % a.name)
		return _finish("draw", "fled", round_n, log, ra, rb)
	if rb.f.crew < ra.f.crew * 0.3:
		say.call("%s: 항복했다!" % b.name)
		return _finish("a", "surrender", round_n, log, ra, rb)
	return boarding_phase(ra, rb, rng, say, round_n, log)

static func boarding_phase(ra: Dictionary, rb: Dictionary, rng: Callable, say: Callable, round_n: int, log: Array) -> Dictionary:
	say.call("두 배가 접현했다! 백병전 돌입")
	for _i in BOARDING_ROUNDS:
		round_n += 1
		_tick(ra); _tick(rb)
		_boarding(ra, rb, rng, say, round_n)
		_boarding(rb, ra, rng, say, round_n)
		if ra.f.crew <= 0 or rb.f.crew <= 0:
			break
	if ra.f.crew <= 0 and rb.f.crew <= 0:
		return _finish("draw", "boarded", round_n, log, ra, rb)
	elif rb.f.crew <= 0:
		return _finish("a", "boarded", round_n, log, ra, rb)
	elif ra.f.crew <= 0:
		return _finish("b", "boarded", round_n, log, ra, rb)
	if ra.f.crew > rb.f.crew * 1.1:
		return _finish("a", "stalemate", round_n, log, ra, rb)
	elif rb.f.crew > ra.f.crew * 1.1:
		return _finish("b", "stalemate", round_n, log, ra, rb)
	return _finish("draw", "stalemate", round_n, log, ra, rb)

static func pirate(level: int, rng: Callable) -> Dictionary:
	var lv: int = maxi(1, level)
	var hull := int(floor(70 + 14 * lv + 15 * rng.call()))
	var crew := int(floor(12 + 2.5 * lv + 4 * rng.call()))
	var name_i := int(floor(rng.call() * PIRATE_NAMES.size())) % PIRATE_NAMES.size()
	return {"name": PIRATE_NAMES[name_i], "hull": hull, "maxHull": hull, "crew": crew, "maxCrew": crew,
		"cannons": 3 + int(floor(lv * 0.9)), "speed": 7, "steam": false, "fuel": 0, "cannonMult": 1, "meleeMult": 1,
		"pumpReduction": 0, "skills": ["broadside", "grapeshot", "cutlass_flurry", "pistol_volley"], "level": lv}

static func equivalent_level(cannons: float, hull: float, crew: float) -> int:
	var by_c := (cannons - 3) / 0.9
	var by_h := (hull - 70) / 14
	var by_cr := (crew - 12) / 2.5
	return maxi(1, int(floor((3 * by_c + 3 * by_cr + by_h) / 7)))

static func pirate_reward(level: int) -> Dictionary:
	var lv: int = maxi(1, level)
	return {"coins": 80 + 40 * lv, "xp": 40 + 15 * lv, "fame": 2 + int(floor(lv / 3.0))}

# 원본 Combat.board 와 같은 결정적 난수(48271 곱셈 합동). 검사·재현용.
static func lcg(seed: int) -> Callable:
	var st := {"x": seed % 2147483647}
	if st.x <= 0:
		st.x += 2147483646
	return func() -> float:
		st.x = (st.x * 48271) % 2147483647
		return float(st.x) / 2147483647.0
