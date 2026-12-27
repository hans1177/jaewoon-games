extends Node
## 자동 플레이 시험 봇 — 상용 수준 검증(오너 2026-12-26 "바이브 엔진 상용화 수준"). 사람 대신 실제 게임 규칙(GameState·지도 계획)으로
## 시작 국가 서막을 처음부터 끝까지 진행해 본다: 상품을 파는 항구 찾기 → 사기 → 항해(원판 항로 길이·보급) → 납품·완수 → 방문 의뢰.
## 숫자를 바꾸거나 건너뛰지 않는다. 항해 중 무작위 사건은 끈다(같은 결과 재현). 막히면 어디서 왜 막혔는지 기록.
## 결과 한 줄: PLAYTEST {"nation","done":[...],"stuck","days","coins","voyages","supplies_bought"}

const Quests = preload("res://scripts/quests.gd")
const Explore = preload("res://scripts/explore.gd")
var map: Control
var log: Array = []
var voyages := 0
var seconds := 0.0   # 사람이 걸릴 시간 어림: 항해 30초+하루 0.6초, 거래 22초, 탐험 75초, 이야기 장면 60초
var rng := RandomNumberGenerator.new()


func run(nation: String) -> Dictionary:
	GameState.new_game(nation)
	log = []
	voyages = 0
	seconds = 0.0
	_earning = false
	rng.seed = 1517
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
		seconds += 120.0
	var nq := _next_main()
	if stuck == "" and not nq.is_empty():
		stuck = str(nq.id) + ": " + GameState.quest_visible(nq)
	return {"nation": nation, "done": done, "stuck": stuck, "days": GameState.day, "coins": GameState.coins, "voyages": voyages, "minutes": int(seconds / 60.0), "log": log.slice(max(0, log.size() - 8))}


func _next_main() -> Dictionary:
	for q in Quests.all():
		if q.get("strand") == "main" and q.get("nation") == GameState.nation_id and not GameState.quests_done.has(str(q.id)):
			return q
	return {}


func _do(q: Dictionary) -> String:
	var why := GameState.quest_visible(q)
	if why == "Q_NEED_PORT" and q.get("portId") != null:
		var w := _sail(str(q.portId))
		if w != "": return w
		why = GameState.quest_visible(q)
	if why != "":
		return why
	match str(q.kind):
		"deliver":
			var gid := str(q.goodId)
			for part in 6:   # 한 번에 다 못 사면 나눠 납품한다(원판도 가진 만큼 받는다)
				var left := int(q.amount) - GameState.quest_progress(q)
				if left <= 0: break
				var need := left - int(GameState.cargo.get(gid, 0))
				if need > 0:
					var ob := _obtain(gid, need, str(q.portId))
					if ob != "":
						var few := int((GameState.coins - 40) / maxi(1, int(GameState.buy_price(GameState.port_id, gid) * 1.1)))
						if few < 1 or not GameState.buy_lock(GameState.port_id, gid).is_empty() or not (_ports()[GameState.port_id].produces as Array).has(gid):
							return ob
						GameState.buy(GameState.port_id, gid, mini(few, need if need < 4 else int(ceil(need / 2.0))))   # 돌아올 밑천은 남긴다
						log.append("buy part %s x%d @%s" % [gid, GameState.last_done, GameState.port_id])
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
		"discover_card":
			return _find_card(str(q.cardId))
		"understand":
			return _understand(q)
		_:
			return "kind " + str(q.kind) + " not playable"
	return ""


## 물건 구하기: 살 곳 고르기 → 모자란 돈 벌기 → 잠긴 특산이면 길드 허가 의뢰(원판) 먼저 → 사기
func _obtain(gid: String, need: int, dest: String, depth := 0) -> String:
	var src := _nearest_seller(gid)
	if src == "":
		return "no port sells " + gid
	var lk: Array = GameState.buy_lock(src, gid)
	if not lk.is_empty():
		var pq: Dictionary = GameState.permit_quest(src)
		if pq.is_empty() or depth > 1:
			return "%s locked at %s: %s %s" % [gid, src, str(lk[0]), JSON.stringify(lk[1])]
		var miss := int(pq.amount) - int(GameState.cargo.get(str(pq.goodId), 0))
		# 먼 길이면 떠나기 전에 허가 의뢰 물건 + 오가는 보급 + 살 물건 값까지 모은다
		var all := int(GameState.buy_price(src, gid) * need * 1.2 + GameState.buy_price(GameState.port_id, str(pq.goodId)) * maxi(0, miss) * 1.3 + _fare(GameState.port_id, src) + _fare(src, dest))
		if GameState.coins < all:
			var pe := _earn(GameState.port_id, all, 0)
			if pe != "": return "earning for %s trip: %s" % [gid, pe]
		if miss > 0:
			var o := _obtain(str(pq.goodId), miss, src, depth + 1)
			if o != "": return "permit %s: %s" % [src, o]
		var w0 := _sail(src)
		if w0 != "": return w0
		GameState.permit_turn_in()
		GameState.permit_claim()
		log.append("permit @%s" % src)
		if not GameState.buy_lock(src, gid).is_empty(): return "still locked at " + src
	var cost := int(GameState.buy_price(src, gid) * need * 1.15 + _fare(src, dest) + (_fare(GameState.port_id, src) if src != GameState.port_id else 0) + 100)
	var bare := int(GameState.buy_price(src, gid) * need * 1.12) + maxi(0, int(_plan(src, dest).supplies) - GameState.supplies) * GameState.svc_cost(GameState.SUPPLY_COST)
	if GameState.coins < cost and not (src == GameState.port_id and GameState.coins >= bare):   # 여기서 바로 사서 떠날 수 있으면 여윳돈은 따지지 않는다
		var ew := _earn(src, cost, 0)
		if ew != "": return "earning for %s: %s" % [gid, ew]
	var w := _sail(src)
	if w != "": return w
	var e: String = GameState.buy(src, gid, need)
	if e != "": return "buy " + gid + " at " + src + ": " + e
	log.append("buy %s x%d @%s" % [gid, need, src])
	return ""


func _ports() -> Dictionary:
	return GameState.data.get("Ports", {})


func _dist(a: String, b: String) -> float:
	var pa: Dictionary = _ports()[a]
	var pb: Dictionary = _ports()[b]
	return Voyage.distance_km(float(pa.lat), float(pa.lon), float(pb.lat), float(pb.lon))


## 살 수 있는 산지 중 뱃길로 가장 가까운 곳(잠긴 곳은 평판을 쌓아야 하니 멀게 친다)
func _nearest_seller(gid: String) -> String:
	var best := ""
	var bd := INF
	for pid in _ports():
		if not GameState.Saga.is_open(pid, GameState.year()) or not ((_ports()[pid].get("produces", []) as Array).has(gid) or (_ports()[pid].get("demands", []) as Array).has(gid)):
			continue   # 교역소 진열대에 없는 물건은 살 수 없다
		# 산지가 아니어도 제값에 살 수 있다(원판 규칙). 산지는 싸니 1200km 만큼 가깝게 친다
		var d := _road(GameState.port_id, pid) + (0.0 if GameState.buy_lock(pid, gid).is_empty() else 4500.0) + (0.0 if (_ports()[pid].get("produces", []) as Array).has(gid) else 1200.0)
		if d < bd:
			bd = d
			best = pid
	return best

## 원판 항로 길이(지구 반대편으로 돌아가는 태평양 항구 등은 직선거리와 전혀 다르다)
var _roads := {}
func _road(a: String, b: String) -> float:
	if a == b: return 0.0
	var key := a + ">" + b
	if not _roads.has(key):
		var d := SeaRoutes.length_km(a, b, _ports())
		_roads[key] = d if d > 0.0 else _dist(a, b) * 1.25
	return _roads[key]

## 그 길에 드는 보급값(징검다리로 가도 거리만큼 든다)
func _fare(a: String, b: String) -> int:
	if a == b: return 20
	var near: String = _near(a, 1)[0]
	return int(float(_plan(a, near).supplies) / maxf(_road(a, near), 1.0) * _road(a, b) * 1.15) * GameState.svc_cost(GameState.SUPPLY_COST) + 60

func _near(a: String, n: int) -> Array:   # 뱃길로 가까운 항구
	if not _roads.has("n:" + a):
		var l: Array = _ports().keys().filter(func(x): return x != a and _dist(a, x) < 6000.0 and GameState.Saga.is_open(x, GameState.year()))
		l.sort_custom(func(x, y): return _dist(a, x) < _dist(a, y))
		l = l.slice(0, 32)
		l.sort_custom(func(x, y): return _road(a, x) < _road(a, y))
		_roads["n:" + a] = l
	return (_roads["n:" + a] as Array).slice(0, n)

func _plan(a: String, b: String) -> Dictionary:   # 다른 항구에서 떠난다고 치고 계획만 본다
	var was := GameState.port_id
	GameState.port_id = a
	var p: Dictionary = map._plan_to(b)
	GameState.port_id = was
	return p

## 사람처럼 장사로 돈·평판 벌기: 가까운 항구들을 견줘 하루 벌이가 가장 큰 거래(필요하면 빈 배로 산지까지)를 고른다.
## 값·관세·평판·보급은 모두 원판 규칙(GameState). 고르는 눈만 봇의 것.
## 조업 한 판: 화면의 고기 떼 가운데 셋을 보통 솜씨로 건진 셈 치고 그 자리에서 판다
func _fish() -> bool:
	var run: Dictionary = GameState.Life.fish_start(voyages + 7)
	if run.is_empty(): return false
	GameState.Life.fish_finish(run, [{"i": 0, "q": 1.0}, {"i": 1, "q": 0.5}, {"i": 2, "q": 1.0}], float(run.duration))
	seconds += float(run.duration) + 15.0
	var n := int(GameState.cargo.get("fish", 0))
	if n > 0: GameState.sell(GameState.port_id, "fish", n)
	log.append("fish x%d @%s" % [n, GameState.port_id])
	return n > 0

var _earning := false
func _earn(home: String, coins_goal: int, rep_goal: int, max_trips := 140) -> String:
	if _earning: return "already earning"
	_earning = true
	var out := _earn_loop(home, coins_goal, rep_goal, max_trips)
	_earning = false
	return out

func _earn_loop(home: String, coins_goal: int, rep_goal: int, max_trips: int) -> String:
	var gave := {}
	var spare := 0.5   # 가진 돈 가운데 보급에 쓸 수 있는 몫. 갈 데가 없으면 늘린다
	for trip in max_trips:
		var rp := int(GameState.rep_of(home))
		if GameState.coins >= coins_goal and rp >= rep_goal:
			return ""
		var here := GameState.port_id
		var best := {}
		var top := 0.0
		var srcs: Array = [here] + _near(here, 6)
		for v in GameState.visited:   # 근처가 다 잠겨 있으면 물건을 살 수 있던 항구로 돌아간다
			if not srcs.has(v) and _road(here, v) < 6000.0 and (v == GameState.start_port(GameState.nation_id) or srcs.size() < 12): srcs.append(v)
		for src in srcs:
			var d0 := 0.0 if src == here else float(_plan(here, src).days)
			for to in _near(src, 9):
				var pl := _plan(src, to)
				var fare := maxi(0, int(pl.supplies) + (0 if src == here else int(_plan(here, src).supplies)) - GameState.supplies) * GameState.svc_cost(GameState.SUPPLY_COST)
				if fare > GameState.coins * spare or int(pl.supplies) > 280:
					continue
				var purse := int((GameState.coins - fare) * 0.92)
				for g in _ports()[src].get("produces", []):
					if not GameState.buy_lock(src, str(g)).is_empty():
						continue
					var bp: int = GameState.buy_price(src, str(g))
					var n := mini(mini(GameState.cargo_cap() - GameState.cargo_used(), 14), purse / maxi(1, bp))
					if n <= 0:
						continue
					var again := pow(0.8, int(gave.get(src + str(g) + to, 0)))   # 같은 길만 오가면 값이 무너진다
					var gain := again * (GameState.sell_price(to, str(g)) * (1.0 - GameState.tariff_rate(to)) * 0.90 - bp * 1.06) * n - fare
					if rp < rep_goal and str(port_country(to)) == str(port_country(home)): gain *= 1.6   # 평판이 모자라면 그 나라에서 판다
					var rate := gain / (d0 + float(pl.days) + 0.5)
					if rate > top:
						top = rate
						best = {"src": src, "g": str(g), "to": to, "n": n}
		if best.is_empty() and spare < 0.8:
			spare = 0.88
			continue
		if best.is_empty() and _fish(): continue   # 장사 밑천이 없으면 그물을 던진다(사람도 그렇게 다시 일어선다)
		if best.is_empty() and here != GameState.start_port(GameState.nation_id):   # 팔 길이 없으면 빈 배라도 고향으로
			var hw := _sail(GameState.start_port(GameState.nation_id))
			if hw == "": continue
		if best.is_empty():
			return "no profitable trade near %s (coins %d)" % [here, GameState.coins]
		gave[best.src + best.g + best.to] = int(gave.get(best.src + best.g + best.to, 0)) + 1
		var w := _sail(best.src)
		if w != "":
			return w
		var c0 := GameState.coins
		_stock_up(best.to)
		GameState.buy(best.src, best.g, mini(int(best.n), int(GameState.coins / maxi(1, GameState.buy_price(best.src, best.g)))))
		var got: int = GameState.last_done
		if got <= 0:
			return "trade buy failed %s @%s" % [best.g, best.src]
		w = _sail(best.to)
		if w != "":
			return w
		GameState.sell(best.to, best.g, int(GameState.cargo.get(best.g, 0)))
		seconds += 22.0
		log.append("trade %s x%d %s->%s %+d" % [best.g, got, best.src, best.to, GameState.coins - c0])
	return "earn not enough (coins %d/%d rep %d/%d @%s)" % [GameState.coins, coins_goal, int(GameState.rep_of(home)), rep_goal, home]

func port_country(pid: String) -> String:
	return str(_ports()[pid].get("country", ""))

func _stock_up(to: String) -> void:   # 떠나기 전 보급
	if GameState.port_id != to and GameState.supplies < int(map._plan_to(to).supplies):
		GameState.resupply_to(int(map._plan_to(to).supplies) + 6)

## 카드가 나오는 자리를 찾아가 나올 때까지 탐험한다(원판 확률·보급·날짜)
func _find_card(cid: String) -> String:
	if GameState.discovered.has(cid):
		return ""
	var sites: Array = Explore.data().sites.filter(func(x): return (x.pool as Array).has(cid))
	sites.sort_custom(func(a, b): return _road(GameState.port_id, a.port) + int(a.minLevel) * 900 < _road(GameState.port_id, b.port) + int(b.minLevel) * 900)
	if sites.is_empty():
		return "no site for " + cid
	var bl: Array = GameState.card_block(cid)
	if not bl.is_empty():
		return "card %s blocked: %s %s" % [cid, bl[0], JSON.stringify(bl[1])]
	var st: Dictionary = sites[0]
	var w := _sail(st.port)
	if w != "":
		return w
	for i in 60:
		if GameState.discovered.has(cid):
			return ""
		if GameState.supplies < GameState.explore_need(st):
			GameState.resupply_to(GameState.explore_need(st) + 20)
		var b: Array = GameState.site_block(st)
		if not b.is_empty():
			if b[0] == "EX_NEED_LV":   # 레벨이 모자라면 이 항구 쉬운 곳부터
				var easy: Array = Explore.at(GameState.port_id).filter(func(x): return GameState.site_block(x).is_empty())
				if easy.is_empty():
					return "site %s needs level %s" % [st.id, b[1]]
				_explore(easy[0])
				continue
			if b[0] == "EX_NEED_SUP":
				var e := _earn(GameState.port_id, 250, 0)
				if e != "": return e
				w = _sail(st.port)
				if w != "": return w
				continue
			return "site %s: %s" % [st.id, b[0]]
		_explore(st)
	return "" if GameState.discovered.has(cid) else "card %s not found in 60 tries" % cid

func _explore(st: Dictionary) -> void:
	var run: Dictionary = GameState.explore_begin(st, rng.randf)
	GameState.explore_finish(run, rng.randf)
	seconds += 75.0

## 지식 n 가지 이해: 학자가 있는 가까운 항구를 거점으로 근처를 탐험하고 보고한다
func _understand(q: Dictionary) -> String:
	for round in 60:
		if GameState.has_scholar(GameState.port_id):
			GameState.report_knowledge()
			seconds += 20.0
		if GameState.quest_progress(q) >= int(q.amount):
			return ""
		if not GameState.knowledge_ready().is_empty():   # 학자 있는 가까운 항구로
			var sch: Array = _near(GameState.port_id, 14).filter(func(x): return GameState.has_scholar(x))
			if sch.is_empty(): return "no scholar near " + GameState.port_id
			var w0 := _sail(sch[0])
			if w0 != "": return w0
			continue
		var tg: Array = GameState.study_targets(1)
		if tg.is_empty(): return "nothing understandable left (reported %d)" % GameState.reported.size()
		var w := _sail(str(tg[0].site.port))
		if w != "": return w
		if GameState.supplies < GameState.explore_need(tg[0].site): GameState.resupply_to(GameState.explore_need(tg[0].site) + 20)
		var bl: Array = GameState.site_block(tg[0].site)
		if not bl.is_empty():
			if bl[0] != "EX_NEED_LV": return "site %s: %s" % [tg[0].site.id, bl[0]]
			var easy: Array = Explore.at(GameState.port_id).filter(func(x): return GameState.site_block(x).is_empty())
			if easy.is_empty(): return "site %s needs level" % tg[0].site.id
			_explore(easy[0])
			continue
		_explore(tg[0].site)
	return "understand %d/%d" % [GameState.quest_progress(q), int(q.amount)]


func _nearest_unvisited() -> String:
	var best := ""
	var bd := INF
	for pid in _ports():
		if not GameState.visited.has(pid):
			if not GameState.Saga.is_open(pid, GameState.year()) or _dist(GameState.port_id, pid) > 9000.0: continue
			var d := _road(GameState.port_id, pid)
			if d < bd:
				bd = d
				best = pid
	return best


## 지도와 같은 계획(_plan_to)·출항(_start_voyage)·도착(_arrive). 보급이 모자라면 항구에서 원판 보급 구매.
## 한 번에 못 가면 가까운 항구를 징검다리로 나눠 간다(사람도 그렇게 한다).
func _sail(to: String, depth := 0) -> String:
	if to == GameState.port_id:
		return ""
	var p: Dictionary = map._plan_to(to)
	if GameState.supplies < int(p.supplies):
		GameState.resupply_to(int(p.supplies) + 6)
	if GameState.supplies < int(p.supplies):
		if depth < 14:
			var from := GameState.port_id
			var best := ""
			var bd := _road(from, to)
			for m in _near(from, 16):
				var a := _plan(from, m)
				if int(a.supplies) <= GameState.supplies and _road(m, to) < bd * 0.97:
					bd = _road(m, to)
					best = m
			if best != "":
				var w := _sail(best, depth + 1)
				return w if w != "" else _sail(to, depth + 1)
			if depth < 3 and int(p.supplies) <= GameState.MAX_SUPPLIES:
				var e := _earn(from, int(p.supplies) * GameState.svc_cost(GameState.SUPPLY_COST) + 150, 0)
				return e if e != "" else _sail(to, depth + 5)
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
	seconds += 30.0 + float(p.days) * 0.6
	log.append("sail -> %s (%dd)" % [to, int(p.days)])
	return ""
