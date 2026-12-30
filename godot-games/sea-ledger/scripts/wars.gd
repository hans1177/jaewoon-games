extends RefCounted
## 함대전(여러 파도를 잇는 해전) — 원판 Battle.luau 의 WARS·warBlock·WarStart·WarNext·정산 그대로. 표 = data/wars.json(tools/wars.py).
## 이야기 카드 대결(duel_leader)은 원판의 카드 배틀 대신 이 게임의 종이패 승부로 겨룬다(이긴 횟수를 같은 방식으로 센다).
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty():
		for w in JSON.parse_string(FileAccess.get_file_as_string("res://data/wars.json")).wars: _d[w.id] = w
	return _d

static func st() -> Dictionary:
	var s: Dictionary = GameState.saga.wars
	for k in ["clears", "cool", "duels", "run"]:
		if not s.get(k) is Dictionary: s[k] = {}
	return s

static func region(pid: String) -> String:
	return str(GameState.Saga.data().regions.get(pid, ""))

## 지금 이 항구에서 받을 수 있는 함대전(이야기 전용은 의뢰판에서)
static func here() -> Array:
	return data().values().filter(func(w): return w.get("questOnly") == null and (w.get("region") == null or str(w.region) == region(GameState.port_id)) and (w.get("portId") == null or str(w.portId) == GameState.port_id))

## 나설 수 없는 까닭([] = 됨)
static func block(id: String) -> Array:
	var w: Dictionary = data()[id]
	if int(GameState.careers.battle.level) < int(w.minLevel): return ["WR_LEVEL", {"n": int(w.minLevel)}]
	if st().cool.has(id) and GameState.day - int(st().cool[id]) < int(w.cooldown): return ["WR_COOL", {"n": int(w.cooldown) - (GameState.day - int(st().cool[id]))}]
	if GameState.hull < int(GameState.ship_def().get("hull", 100)) * 0.6: return ["WR_HULL", {}]
	if w.get("questOnly") != null and GameState.quest_visible(GameState.Quests.by_id(str(w.questOnly))) != "": return ["WR_STORY", {}]
	if w.get("portId") != null and str(w.portId) != GameState.port_id: return ["Q_NEED_PORT", {"port": GameState.port_name(str(w.portId))}]
	if w.get("region") != null and str(w.region) != region(GameState.port_id): return ["WR_REGION", {}]
	return []

static func begin(id: String) -> bool:
	if not block(id).is_empty(): return false
	st().run = {"id": id, "wave": 0}
	GameState.day += 1
	return true

static func now() -> Dictionary:   # 지금 맞설 파도 {name, lvOffset, shipId}
	var r: Dictionary = st().run
	return data()[r.id].waves[int(r.wave)] if r.has("id") and data().has(str(r.id)) else {}

## 한 파도가 끝났다 → [알림, 이어지는가]
static func settle(result: Dictionary) -> Array:
	var r: Dictionary = st().run
	if not r.has("id"): return [[], false]
	var w: Dictionary = data()[r.id]
	var v: Dictionary = now()
	var out: Array = []
	if result.winner != "a":
		st().run = {}
		return [[["WR_FAIL", {"name": str(w.name)}]], false]
	if v.get("captureRequired") == true and not str(result.reason) in ["boarded", "surrender"]:
		st().run = {}
		return [[["WR_NO_CAPTURE", {}]], false]
	r.wave = int(r.wave) + 1
	if int(r.wave) < (w.waves as Array).size():
		out.append(["WR_WAVE", {"n": int(r.wave), "m": (w.waves as Array).size()}])
		if GameState.hull < int(GameState.ship_def().get("hull", 100)) * 0.25:
			st().run = {}
			out.append(["WR_RETREAT", {}])
			return [out, false]
		return [out, true]
	st().run = {}
	GameState.coins += int(w.coins)
	GameState.fame += int(w.fame)
	GameState._xp_msgs(out, "battle", int(w.xp))
	for k in [str(w.id), str(w.get("region", ""))]:
		if k != "": st().clears[k] = int(st().clears.get(k, 0)) + 1
	st().cool[str(w.id)] = GameState.day
	out.push_front(["WR_WIN", {"name": str(w.name), "coins": int(w.coins), "fame": int(w.fame)}])
	GameState.save_game()
	return [out, false]

static func progress(q: Dictionary) -> int:
	if str(q.kind) == "duel_leader": return int(st().duels.get(str(q.get("leaderId", "")), 0))
	if q.get("warId") != null: return int(st().clears.get(str(q.warId), 0))
	if q.get("regionId") != null: return int(st().clears.get(str(q.regionId), 0))
	var n := 0
	for k in st().clears:
		if not data().has(k): n += int(st().clears[k])
	return n

static func duel_won(leader: String) -> void:
	st().duels[leader] = int(st().duels.get(leader, 0)) + 1
	GameState.save_game()
