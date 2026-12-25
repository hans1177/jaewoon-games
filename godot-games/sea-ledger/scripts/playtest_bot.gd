extends Node
## 자동 플레이 시험 봇 — 상용 수준 검증(오너 2026-12-26 "바이브 엔진 상용화 수준"). 사람 대신 실제 게임 규칙(GameState·지도 계획)으로
## 시작 국가 서막을 처음부터 끝까지 진행해 본다: 상품을 파는 항구 찾기 → 사기 → 항해(원판 항로 길이·보급) → 납품·완수 → 방문 의뢰.
## 숫자를 바꾸거나 건너뛰지 않는다. 항해 중 무작위 사건은 끈다(같은 결과 재현). 막히면 어디서 왜 막혔는지 기록.
## 결과 한 줄: PLAYTEST {"nation","done":[...],"stuck","days","coins","voyages","supplies_bought"}

const Quests = preload("res://scripts/quests.gd")
var map: Control
var log: Array = []
var voyages := 0


func run(nation: String) -> Dictionary:
	GameState.new_game(nation)
	log = []
	voyages = 0
	map = load("res://scripts/map_ui.gd").new()
	map.visible = false
	add_child(map)
	var done: Array = []
	var stuck := ""
	for step in 12:
		var q := _next_main()
		if q.is_empty():
			break
		var why := _do(q)
		if why != "":
			stuck = str(q.id) + ": " + why
			break
		var r: Array = GameState.quest_claim(str(q.id))
		if r.is_empty() or not r[0] is Array or r[0][0] != "Q_DONE_MSG":
			stuck = str(q.id) + ": claim " + str(r)
			break
		done.append(str(q.id))
	var nq := _next_main()
	if stuck == "" and not nq.is_empty():
		stuck = str(nq.id) + ": " + GameState.quest_visible(nq)
	return {"nation": nation, "done": done, "stuck": stuck, "days": GameState.day, "coins": GameState.coins, "voyages": voyages, "log": log.slice(max(0, log.size() - 6))}


func _next_main() -> Dictionary:
	for q in Quests.all():
		if q.get("strand") == "main" and q.get("nation") == GameState.nation_id and not GameState.quests_done.has(str(q.id)):
			return q
	return {}


func _do(q: Dictionary) -> String:
	var why := GameState.quest_visible(q)
	if why != "":
		return why
	match str(q.kind):
		"deliver":
			var gid := str(q.goodId)
			var need := int(q.amount) - int(GameState.cargo.get(gid, 0))
			if need > 0:
				var src := _nearest_seller(gid)
				if src == "":
					return "no port sells " + gid
				var w := _sail(src)
				if w != "":
					return w
				var lk: Array = GameState.buy_lock(src, gid)
				var cost: int = GameState.buy_price(src, gid) * need + 200
				if not lk.is_empty() or GameState.coins < cost:
					var rg := int(lk[1].get("need", 0)) if not lk.is_empty() and lk[0] == "LOCK_SPECIAL" else 0
					var ew := _earn(src, cost, rg)
					if ew != "":
						return "earning for %s: %s" % [gid, ew]
					w = _sail(src)
					lk = GameState.buy_lock(src, gid)
					if not lk.is_empty():
						return "%s locked at %s: %s %s" % [gid, src, str(lk[0]), JSON.stringify(lk[1])]
				var e: String = GameState.buy(src, gid, need)
				if e != "":
					return "buy " + gid + " at " + src + ": " + e
				log.append("buy %s x%d @%s" % [gid, need, src])
			var w2 := _sail(str(q.portId))
			if w2 != "":
				return w2
			var t: Array = GameState.quest_turn_in(str(q.id))
			if t[0] != "Q_DELIVERED":
				return "turn_in " + str(t)
		"visit":
			var guard := 0
			while GameState.quest_progress(q) < int(q.amount) and guard < 20:
				guard += 1
				var nxt := _nearest_unvisited()
				if nxt == "":
					return "no unvisited port"
				var w3 := _sail(nxt)
				if w3 != "":
					return w3
		_:
			return "kind " + str(q.kind) + " not playable"
	return ""


func _ports() -> Dictionary:
	return GameState.data.get("Ports", {})


func _dist(a: String, b: String) -> float:
	var pa: Dictionary = _ports()[a]
	var pb: Dictionary = _ports()[b]
	return Voyage.distance_km(float(pa.lat), float(pa.lon), float(pb.lat), float(pb.lon))


func _nearest_seller(gid: String) -> String:
	# 살 수 있는(잠기지 않은) 산지 중 가장 가까운 곳, 없으면 잠긴 곳 중 가장 가까운 곳(평판을 쌓을 대상)
	var best := ""
	var bd := INF
	var lbest := ""
	var lbd := INF
	for pid in _ports():
		if (_ports()[pid].get("produces", []) as Array).has(gid):
			var d := 0.0 if pid == GameState.port_id else _dist(GameState.port_id, pid)
			if GameState.buy_lock(pid, gid).is_empty():
				if d < bd:
					bd = d
					best = pid
			elif d < lbd:
				lbd = d
				lbest = pid
	return best if best != "" else lbest


## 사람처럼 장사로 돈·평판 벌기: 여기서 잠기지 않은 산물 중 이웃 항구(가까운 6곳)에서 가장 남는 것을 사서 팔고 돌아오기.
## 원판 매매 규칙(가격·관세·평판) 그대로 GameState.buy/sell. 이익이 없으면 멈춤.
func _earn(home: String, coins_goal: int, rep_goal: int, max_trips := 12) -> String:
	for trip in max_trips:
		if GameState.coins >= coins_goal and int(GameState.rep.get(home, 0)) >= rep_goal:
			return ""
		var w := _sail(home)
		if w != "":
			return w
		var best_g := ""
		var best_to := ""
		var best_gain := 0
		var near: Array = _ports().keys().filter(func(x): return x != home)
		near.sort_custom(func(a, b): return _dist(home, a) < _dist(home, b))
		for g in _ports()[home].get("produces", []):
			if not GameState.buy_lock(home, str(g)).is_empty():
				continue
			var bp: int = GameState.buy_price(home, str(g))
			for to in near.slice(0, 6):
				var gain: int = GameState.sell_price(to, str(g)) - bp
				if gain > best_gain:
					best_gain = gain
					best_g = str(g)
					best_to = to
		if best_g == "":
			return "no profitable trade from " + home
		var room: int = GameState.cargo_cap() - GameState.cargo_used()
		var n := mini(room, int(GameState.coins * 0.8) / maxi(1, GameState.buy_price(home, best_g)))
		if n <= 0:
			return "no coins/room to trade at " + home
		if GameState.buy(home, best_g, n) != "":
			return "trade buy failed " + best_g
		w = _sail(best_to)
		if w != "":
			return w
		GameState.sell(best_to, best_g, int(GameState.cargo.get(best_g, 0)))
		log.append("trade %s x%d %s->%s" % [best_g, n, home, best_to])
	return "" if GameState.coins >= coins_goal and int(GameState.rep.get(home, 0)) >= rep_goal else "earn not enough (coins %d rep %d @%s)" % [GameState.coins, int(GameState.rep.get(home, 0)), home]


func _nearest_unvisited() -> String:
	var best := ""
	var bd := INF
	for pid in _ports():
		if not GameState.visited.has(pid):
			var d := _dist(GameState.port_id, pid)
			if d < bd:
				bd = d
				best = pid
	return best


## 지도와 같은 계획(_plan_to)·출항(_start_voyage)·도착(_arrive). 보급이 모자라면 항구에서 원판 보급 구매.
func _sail(to: String) -> String:
	if to == GameState.port_id:
		return ""
	var p: Dictionary = map._plan_to(to)
	if GameState.supplies < int(p.supplies):
		GameState.resupply("supplies")
	if GameState.supplies < int(p.supplies):
		return "supplies %d < %d to %s (coins %d)" % [GameState.supplies, int(p.supplies), to, GameState.coins]
	map.selected = to
	map.rng.seed = 1517 + voyages
	map._start_voyage()
	if map.voyage.is_empty():
		return "voyage did not start to " + to
	map.voyage.event = {"kind": "calm"}
	map.voyage.applied = true
	GameState.day += int(map.voyage.days)
	map._arrive()
	voyages += 1
	log.append("sail -> %s (%dd)" % [to, int(p.days)])
	return ""
