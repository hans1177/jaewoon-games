extends RefCounted
## 바다 전설(원판 Services/Boss.luau · Shared/Bosses.luau). 항구 수기 읽기 → 그 해역으로 항해 → 조우 → 결전.
## 조건·보상·다시 만나는 날수·패배 처리는 원본 그대로. 저장은 saga.legends[id] = {defeated, last, clue, from, to, sighted}.
## 원판의 '후일담 편찬(배틀 카드 상자)'은 카드배틀이 아직 없어 옮기지 않았다.
const ENC_DAYS := 2
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses.json"))
	return _d

## 글: 번역(data/legends_i18n.json)이 있으면 그것, 없으면 원본 한국어. what = name title region clue lead ending p1~p4
static var _tr := {}
static func tx(id: String, what: String) -> String:
	if _tr.is_empty():
		_tr = {"-": {}}
		if ResourceLoader.exists("res://data/legends_i18n.json") or FileAccess.file_exists("res://data/legends_i18n.json"):
			_tr = JSON.parse_string(FileAccess.get_file_as_string("res://data/legends_i18n.json"))
	var v := str(_tr.get(id, {}).get(what, {}).get(L.lang, "")) if L.lang != "ko" else ""
	if v != "": return v
	if what == "name": return L.t("LG_N_" + id.to_upper())
	if what.begins_with("p") and what.length() == 2: return str(pattern(id, int(what.substr(1))).name)
	return str(story(id).get(what, ""))

static func boss(id: String) -> Dictionary:
	for b in data().bosses:
		if str(b.id) == id: return b
	return {}

static func story(id: String) -> Dictionary:
	return data().stories.get(id, {})

static func rec(id: String) -> Dictionary:
	var l: Dictionary = GameState.saga.legends
	return l.get(id, {})

static func _rec(id: String) -> Dictionary:
	var l: Dictionary = GameState.saga.legends
	if not l.has(id): l[id] = {"defeated": 0, "last": -1000000}
	return l[id]

static func phase(k: float) -> int:   # 원판 Bosses.phase
	return 4 if k <= 0.15 else (3 if k <= 0.40 else (2 if k <= 0.70 else 1))

static func pattern(id: String, ph: int) -> Dictionary:
	var p: Array = data().patterns.get(id, [])
	return p[clampi(ph - 1, 0, p.size() - 1)] if not p.is_empty() else {}

## 원판 Combat.boss(증기선 없음)
static func fighter(id: String) -> Dictionary:
	var b := boss(id)
	return {"name": b.name, "hull": float(b.hull), "maxHull": int(b.hull), "crew": float(b.crew), "maxCrew": int(b.crew), "cannons": int(b.cannons), "speed": 8.0, "steam": false, "fuel": 0, "cannonMult": float(b.cannonMult), "meleeMult": float(b.meleeMult), "pumpReduction": 0.0, "skills": (b.skills as Array).duplicate(), "level": 10}

static func kraken_route(a: String, b: String) -> bool:
	return data().kraken.has(a + ">" + b if a < b else b + ">" + a)

## 도전할 수 없는 까닭. 되면 []
static func block(id: String, at_sea := false) -> Array:
	var b := boss(id)
	if not at_sea and not b.portIds.has(GameState.port_id): return ["LG_NOT_HERE", {}]
	if int(GameState.careers.battle.level) < int(b.minBattleLevel): return ["LG_LEVEL", {"n": int(b.minBattleLevel)}]
	var r := rec(id)
	if not r.is_empty():
		var wait := int(r.last) + int(b.cooldownDays) - GameState.day
		if wait > 0: return ["LG_WAIT", {"n": wait}]
	if GameState.hull < int(GameState.ship_def().get("hull", 100)) * 0.5: return ["LG_REPAIR", {}]
	return []

static func stage(id: String) -> String:
	var r := rec(id)
	if int(r.get("defeated", 0)) > 0: return "complete"
	if r.has("to"): return "tracked"
	return "clue" if r.has("clue") else "unread"

static func follow_block(id: String) -> Array:
	var s := story(id)
	if s.get("atSeaOnly", false): return ["LG_SEA_ONLY", {}]
	if stage(id) in ["unread", "clue"]: return ["LG_NEED_CLUE", {}]
	return block(id)

static func can_read(id: String) -> bool:
	return stage(id) == "unread" and (story(id).get("atSeaOnly", false) == true or boss(id).portIds.has(GameState.port_id))

static func read(id: String) -> Array:
	if not can_read(id): return ["LG_NOT_HERE", {}]
	_rec(id).clue = "" if story(id).get("atSeaOnly", false) else GameState.port_id
	GameState.save_game()
	return ["LG_CLUE", {"title": tx(id, "title"), "text": tx(id, "clue")}]

## 입항: 수기에 적힌 해역에 실제로 닿으면 항적을 적는다
static func arrive(from: String, to: String, msgs: Array) -> void:
	for b in data().bosses:
		var id := str(b.id)
		if stage(id) == "clue" and not story(id).get("atSeaOnly", false) and b.portIds.has(to):
			_rec(id).merge({"from": from, "to": to}, true)
			msgs.append(["LG_TRACKED", {"title": tx(id, "title")}])

## 바다에서 눈으로 봄(크라켄·유령선)
static func sight(id: String, from: String, to: String, msgs: Array) -> void:
	var r := _rec(id)
	if not r.has("clue"):
		r.clue = ""
		if int(r.defeated) == 0: msgs.append(["LG_SIGHT", {"title": tx(id, "title")}])
	r.merge({"from": from, "to": to, "sighted": true}, true)

## 결전 시작: 항구에서 이어가면 이틀이 지난다. 다시 만나는 날수는 싸운 날부터
static func begin(id: String, at_sea: bool) -> bool:
	if not (block(id, true).is_empty() if at_sea else follow_block(id).is_empty()): return false
	if not at_sea: GameState.day += ENC_DAYS
	_rec(id).last = GameState.day
	return true

static func settle(id: String, result: Dictionary) -> Array:
	var b := boss(id)
	var r := _rec(id)
	var msgs: Array = []
	GameState.hull = GameState.Fleet.share_damage(GameState.hull, float(result.a.hull))
	GameState.crew = maxi(1, int(floor(result.a.crew)))
	if result.winner == "a":
		var first := int(r.defeated) == 0
		r.defeated = int(r.defeated) + 1
		GameState.coins += int(b.rewardCoins)
		GameState.fame += int(b.rewardFame)
		GameState.battles_won += 1
		msgs.append(["LG_WIN", {"name": name(id), "coins": int(b.rewardCoins), "fame": int(b.rewardFame)}])
		if first: msgs.append(["LG_END", {"text": tx(id, "ending")}])
		GameState.grant_card(str(b.cardId), "voyage", msgs)
		GameState._xp_msgs(msgs, "battle", int(b.rewardXp))
		GameState.Saga.add_affinity(5, msgs)
	elif result.winner == "b":
		var lost := int(floor(GameState.coins * 0.05))
		GameState.coins -= lost
		GameState.hull = maxi(1, int(floor(int(GameState.ship_def().get("hull", 100)) * 0.2)))
		GameState.battles_lost += 1
		msgs.append(["LG_LOSE", {"coins": lost}])
		GameState._xp_msgs(msgs, "battle", int(floor(int(b.rewardXp) / 8.0)))
	else:
		msgs.append(["LG_DRAW", {}])
		GameState._xp_msgs(msgs, "battle", int(floor(int(b.rewardXp) / 10.0)))
	GameState.ledger.append({"d": GameState.day, "port": GameState.port_id, "event": "legend", "id": id, "winner": result.winner})
	GameState.save_game()
	return msgs

static func name(id: String) -> String:
	return tx(id, "name")

## 이 항구에서 읽거나 이어갈 수 있는 것 먼저, 그다음 진행 중인 것
static func here() -> Array:
	var out: Array = []
	for b in data().bosses:
		var id := str(b.id)
		var near: bool = b.portIds.has(GameState.port_id)
		if near or stage(id) in ["clue", "tracked"]:
			out.append([0 if near else 1, id])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out.map(func(x): return x[1])
