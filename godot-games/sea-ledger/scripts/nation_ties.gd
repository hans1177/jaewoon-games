extends RefCounted
## 나라 사이가 스스로 움직인다: 사이(-100~100) → 교역 약조 · 동맹 · 전쟁 · 강화. 오너 2026-12-27 15:22 「ai 스스로 경쟁」 15:23 「동맹 외교 교역 전쟁」
## 출발은 1517년 무렵의 실제 사이(큰 줄기만). 30일마다 한 걸음. 주사위 없이 점수와 사이로만 정한다. 돈·값은 건드리지 않는다.
const START := {"france|spain": -38, "england|france": -22, "denmark|sweden": -42, "ottoman|venice": -18, "ottoman|portugal": -26, "ottoman|spain": -30, "malabar|portugal": -38, "portugal|swahili": -36, "new_spain|spain": -30, "china|korea": 42, "china|japan": -8, "japan|korea": -6, "portugal|spain": 30, "netherlands|spain": 24, "england|netherlands": 22, "denmark|netherlands": 14, "malabar|ottoman": 16, "malabar|swahili": 22, "malabar|china": 8, "france|venice": -10, "england|portugal": 30, "ottoman|swahili": 12, "france|ottoman": 6}
const PACT := 28
const ALLY := 58
const WAR := -55

static func key(a: String, b: String) -> String: return a + "|" + b if a < b else b + "|" + a

static func st() -> Dictionary:
	var s: Dictionary = GameState.Race.st()
	if not s.has("ties"): s["ties"] = {"rel": {}, "pact": {}, "ally": {}, "war": {}, "rest": {}, "step": GameState.day / 30}
	return s.ties

static func rel(a: String, b: String) -> int:
	var k := key(a, b)
	return int(st().rel.get(k, START.get(k, 0)))

static func add(a: String, b: String, n: int) -> void: st().rel[key(a, b)] = clampi(rel(a, b) + n, -100, 100)

static func at_war(a: String, b: String) -> bool: return st().war.has(key(a, b))
static func allied(a: String, b: String) -> bool: return st().ally.has(key(a, b))
static func pact(a: String, b: String) -> bool: return st().pact.has(key(a, b)) or allied(a, b)

static func with_(a: String, what: String) -> Array:   # what = war·ally·pact 인 상대들
	var o: Array = []
	for k in st()[what]:
		var p: PackedStringArray = str(k).split("|")
		if p[0] == a: o.append(p[1])
		elif p[1] == a: o.append(p[0])
	return o

## 힘에 곱할 값: 교역 약조마다 +4%, 동맹마다 +6%, 전쟁 중이면 -15%
static func mult(a: String) -> float:
	return clampf(1.0 + 0.04 * with_(a, "pact").size() + 0.06 * with_(a, "ally").size(), 1.0, 1.25) * (0.85 if not with_(a, "war").is_empty() else 1.0)

static func step(day: int, out: Array) -> bool:
	var s := st()
	var n := day / 30
	if int(s.step) >= n: return false
	s.step = n
	var N: Dictionary = GameState.Race.data().nations
	var moved := false
	var seen := {}
	for a in N:
		var rv: String = GameState.Race.rival(a)
		for b0 in N[a].near:
			var b := str(b0)
			if b == a or seen.has(key(a, b)): continue
			seen[key(a, b)] = true
			var d := 0
			if rv == b or GameState.Race.rival(b) == a: d -= 2   # 순위를 다투는 사이
			else: d += 1
			if with_(a, "war").any(func(x): return with_(b, "war").has(x)): d += 3   # 같은 적
			if with_(a, "ally").any(func(x): return with_(b, "war").has(x)): d -= 3   # 벗의 적
			if GameState.Race.ruler(a).lean == "commerce" or GameState.Race.ruler(b).lean == "commerce": d += 1
			if pact(a, b): d += 1
			var v := rel(a, b)
			if absi(v + d) > 80: d = 0
			add(a, b, d)
	for k in seen.keys(): moved = _turn(k, day, out) or moved
	for k in s.war.keys():
		if day >= int(s.war[k][1]): moved = _peace(k, day, out) or moved
	return moved

static func _turn(k: String, day: int, out: Array) -> bool:
	var s := st()
	var p := k.split("|")
	var v := rel(p[0], p[1])
	if s.war.has(k): return false
	if v <= WAR and int(s.rest.get(k, -9999)) <= day and with_(p[0], "war").is_empty() and with_(p[1], "war").is_empty():
		s.ally.erase(k)
		s.pact.erase(k)
		s.war[k] = [day, day + 360 + absi(hash(k)) % 300]
		_tell("RACE_WAR", p, day, out)
		return true
	if v >= ALLY and not s.ally.has(k):
		s.ally[k] = day
		s.pact.erase(k)
		_tell("RACE_ALLY", p, day, out)
		return true
	if v >= PACT and not s.pact.has(k) and not s.ally.has(k):
		s.pact[k] = day
		_tell("RACE_PACT", p, day, out)
		return true
	if v < PACT - 14 and s.pact.has(k):
		s.pact.erase(k)
		_tell("RACE_BREAK", p, day, out)
		return true
	if v < ALLY - 18 and s.ally.has(k):
		s.ally.erase(k)
		_tell("RACE_BREAK", p, day, out)
		return true
	return false

static func might(a: String, foe: String) -> int:   # 군사 점수 + 함께 싸우는 동맹 절반
	var m: int = GameState.Race.score(a, "army")
	for x in with_(a, "ally"): if x != foe: m += GameState.Race.score(x, "army") / 4
	return m

static func _peace(k: String, day: int, out: Array) -> bool:
	var s := st()
	var p := k.split("|")
	var x := might(p[0], p[1])
	var y := might(p[1], p[0])
	s.war.erase(k)
	s.rest[k] = day + 1500   # 네 해는 다시 싸우지 않는다
	s.rel[k] = -20
	var r: Dictionary = GameState.Race.st()
	if not r.has("mood"): r["mood"] = []
	if absi(x - y) < 6:
		_tell("RACE_DRAW", p, day, out)
		for a in p: r.mood.append([a, 0.95, day + 200])
	else:
		var win: String = p[0] if x > y else p[1]
		var lose: String = p[1] if x > y else p[0]
		r.mood.append([win, 1.08, day + 400])
		r.mood.append([lose, 0.82, day + 400])
		_tell("RACE_WON", [win, lose], day, out)
	return true

static func _tell(what: String, p0: Variant, day: int, out: Array) -> void:
	var p: Array = Array(p0)
	(GameState.Race.st().news as Array).push_front([day, p[0], "=" + what + ":" + p[1], false])
	var here: String = GameState.Race.nation_of(GameState.port_id)
	if GameState.nation_id in p or here in p: out.append([what, {"a": GameState.nation_name(p[0]), "b": GameState.nation_name(p[1])}])
