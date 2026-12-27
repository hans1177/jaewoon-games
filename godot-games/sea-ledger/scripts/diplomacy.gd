extends RefCounted
## 나라 사이 — 호감·동맹·전쟁·선물·통행 증서. 원판 Services/Diplomacy.luau 숫자 그대로(선물 200 → +12, 증서 400·60일, 적국 입항세 6%·최대 400, 호감 60이면 명예 시민 명성 +20).
## 전쟁은 원판 표(Specialties.Wars)의 해에 저절로 일어나고 끝난다. 아직 없는 것: 전쟁 물자 값 오름, 군수·중재·용병, 떠도는 항해자.
const GIFT := 200
const PASS := 400
const PASS_DAYS := 60
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_sim.json"))
	return _d

static func st() -> Dictionary:
	if (GameState.saga.get("diplo", {}) as Dictionary).is_empty(): GameState.saga["diplo"] = {"rep": {}, "honor": {}, "pass": 0}
	return GameState.saga.diplo

static func power_of(pid: String) -> String: return str(data().power.get(str(GameState.port(pid).get("country", "")), ""))
static func power_nation(nid: String) -> String: return str(data().nation_power.get(nid, nid))
static func mine() -> String: return power_nation(GameState.nation_id)
static func rep_of(nid: String) -> int: return int(st().rep.get(power_nation(nid), 0))
static func power_name(p: String) -> String:
	return L.t("DP_HANSE") if p == "hanse" else GameState.nation_name(p)

static func wars(y: float) -> Array:
	return (data().wars as Array).filter(func(w): return y >= float(w["from"]) and y < float(w.to))

static func relation(a: String, b: String) -> String:   # war · ally · ""
	if a == b: return ""
	var ally := false
	var N: Dictionary = GameState.Race.data().nations
	if N.has(a) and N.has(b):   # 나라들이 스스로 벌인 전쟁·동맹(nation_ties)
		if GameState.Ties.at_war(a, b): return "war"
		ally = GameState.Ties.allied(a, b)
	for w in wars(1517.0 + GameState.day / 365.0):
		if (a in w.a and b in w.b) or (a in w.b and b in w.a): return "war"
		if (a in w.a and b in w.a) or (a in w.b and b in w.b): ally = true
	return "ally" if ally else ""

static func status(p: String) -> String:
	if p == mine(): return "own"
	var r := relation(mine(), p)
	if r != "": return r
	var n := int(st().rep.get(p, 0))
	return "friend" if n >= 25 else ("hostile" if n <= -25 else "neutral")

static func _add(p: String, n: int) -> void: st().rep[p] = clampi(int(st().rep.get(p, 0)) + n, -100, 100)

static func arrive(pid: String, out: Array) -> void:
	if not GameState.Race.live: return
	var p := power_of(pid)
	if p == "" or p == mine(): return
	var r := relation(mine(), p)
	if r == "war":
		if int(st()["pass"]) > GameState.day: out.append(["DP_PASSED", {}])
		else:
			var toll := mini(int(floor(GameState.coins * 0.06)), 400)
			GameState.coins -= toll
			_add(p, -2)
			out.append(["DP_TOLL", {"nation": power_name(p), "n": toll}])
		return
	_add(p, 2 if r == "ally" else 1)
	if int(st().rep[p]) >= 60 and not st().honor.has(p):
		st().honor[p] = true
		GameState.fame += 20
		out.append(["DP_HONOR", {"nation": power_name(p)}])

static func gift_block() -> Array:
	var p := power_of(GameState.port_id)
	if p == "" or p == mine() or relation(mine(), p) == "war": return ["DP_NO_GIFT", {}]
	return ["DP_COINS", {"n": GIFT}] if GameState.coins < GIFT else []

static func gift() -> Array:
	var b := gift_block()
	if not b.is_empty(): return [b]
	var p := power_of(GameState.port_id)
	GameState.coins -= GIFT
	_add(p, 12)
	if GameState.Race.data().nations.has(p): GameState.Ties.add(mine(), p, 4)   # 선물은 두 나라 사이도 조금 녹인다
	GameState.save_game()
	return [["DP_GIFT_OK", {"nation": power_name(p), "n": int(st().rep[p])}]]

static func pass_block() -> Array:
	if int(st()["pass"]) >= GameState.day + PASS_DAYS - 5: return ["DP_PASS_HAS", {}]
	return ["DP_COINS", {"n": PASS}] if GameState.coins < PASS else []

static func buy_pass() -> Array:
	var b := pass_block()
	if not b.is_empty(): return [b]
	GameState.coins -= PASS
	st()["pass"] = GameState.day + PASS_DAYS
	GameState.save_game()
	return [["DP_PASS_OK", {"d": PASS_DAYS}]]
