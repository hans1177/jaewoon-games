extends Node
signal changed
## 저장되는 게임 상태(자동 로드 싱글턴 GameState). 시작 자금·배는 로블록스판 State.new 규칙(500 + 나라 보너스, 캐러벨).
const SAVE_PATH := "user://sea_ledger_save.json"

var data: Dictionary = {}
var nation_id := "portugal"
var coins := 0
var ship_id := "caravel"
var cargo: Dictionary = {}       # 상품 id → 개수
var basis: Dictionary = {}       # 상품 id → 평균 매입가(장부)
var stock: Dictionary = {}       # "항구:상품" → 재고 계수
var day := 0
var ledger: Array = []           # 거래 장부 기록
var first_profit := 0            # 처음 낸 실제 이익(장부 기록 기준, 연출용)
var visited: Dictionary = {}     # 들른 항구
var port_id := "lisbon"          # 지금 정박·근처 항구
var hull := 100                  # 선체(로블록스판 State.new: ship.hull)
var crew := 20
var supplies := 30               # 시작 보급 30(원판)
var fame := 0                     # 명성(해전 승리 등, 원판 state.fame)
var battles_won := 0
var battles_lost := 0
var price_seen: Dictionary = {}  # "항구" → {day, goods:{id:[buy,sell]}} 마지막으로 본 시세(B4)

func _ready() -> void:
	var f := FileAccess.open("res://data/ports.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text()) if f else {}
	TradeMath.setup(data)
	if not load_game():
		new_game(nation_id)

func new_game(nid: String) -> void:
	nation_id = nid
	var nation: Dictionary = data.get("Nations", {}).get(nid, {})
	coins = int(data.get("Trade", {}).get("START_COINS", 500)) + int(nation.get("startCoins", 0))
	ship_id = str(data.get("Trade", {}).get("START_SHIP", "caravel"))
	cargo = {}
	basis = {}
	stock = {}
	day = 0
	ledger = []
	first_profit = 0
	visited = {"lisbon": true}
	port_id = "lisbon"
	var sd: Dictionary = data.get("Ships", {}).get(ship_id, {})
	hull = int(sd.get("hull", 100))
	crew = int(sd.get("crew", 20))
	supplies = 30
	price_seen = {}
	fame = 0
	battles_won = 0
	battles_lost = 0

func cargo_cap() -> int:
	return int(data.get("Ships", {}).get(ship_id, {}).get("cargo", 20))

func cargo_used() -> int:
	var n := 0
	for k in cargo:
		n += int(cargo[k])
	return n

func good_name(gid: String) -> String:
	return L.name_of("good", gid, str(data.get("Goods", {}).get(gid, {}).get("name", gid)))

func port_name(pid: String) -> String:
	return L.name_of("port", pid, str(data.get("Ports", {}).get(pid, {}).get("name", pid)))

func stock_mult(pid: String, gid: String) -> float:
	return float(stock.get(pid + ":" + gid, 1.0))

func buy_price(pid: String, gid: String) -> int:
	return TradeMath.get_price(pid, gid, stock_mult(pid, gid))

func sell_price(pid: String, gid: String) -> int:
	var bonus := float(data.get("Nations", {}).get(nation_id, {}).get("sellBonus", 0.0))
	return TradeMath.sell_price(pid, gid, stock_mult(pid, gid), TradeMath.sell_rate(bonus))

var last_done := 0  # 직전 거래에서 실제 처리된 개수

func buy(pid: String, gid: String, n: int) -> String:
	last_done = 0
	for i in n:
		var p := buy_price(pid, gid)
		if coins < p:
			save_game()
			return "돈이 모자라요"
		if cargo_used() >= cargo_cap():
			save_game()
			return "화물칸이 가득 찼어요"
		var have := int(cargo.get(gid, 0))
		basis[gid] = (float(basis.get(gid, 0.0)) * have + p) / float(have + 1)
		cargo[gid] = have + 1
		coins -= p
		stock[pid + ":" + gid] = TradeMath.next_stock_mult(stock_mult(pid, gid), 1, true)
		ledger.append({"d": day, "port": pid, "good": gid, "q": 1, "p": -p})
		last_done += 1
	save_game()
	return ""

func sell(pid: String, gid: String, n: int) -> String:
	last_done = 0
	var start := ledger.size()
	for i in n:
		var have := int(cargo.get(gid, 0))
		if have <= 0:
			save_game()
			return "팔 물건이 없어요"
		var p := sell_price(pid, gid)
		var cost := float(basis.get(gid, 0.0))
		cargo[gid] = have - 1
		if cargo[gid] <= 0:
			cargo.erase(gid)
			basis.erase(gid)
		coins += p
		stock[pid + ":" + gid] = TradeMath.next_stock_mult(stock_mult(pid, gid), 1, false)
		ledger.append({"d": day, "port": pid, "good": gid, "q": -1, "p": p, "pl": p - int(round(cost))})
		if first_profit == 0 and p - int(round(cost)) > 0:
			first_profit = -1  # 이번 판매 묶음이 끝나면 합계로 채운다
		last_done += 1
	if first_profit == -1:
		var sum := 0
		for k in range(start, ledger.size()):
			sum += int(ledger[k].get("pl", 0))
		first_profit = max(1, sum)
	save_game()
	return ""

# ---------- 장부 요약·튜토리얼 ----------
func profit_rows(limit: int) -> Array:
	# 같은 날·항구·상품의 판매를 한 줄로 묶는다(실제 기록만).
	var out: Array = []
	for e in ledger:
		if int(e.get("q", 0)) >= 0 or not e.has("pl"):
			continue
		var last: Dictionary = out[-1] if out.size() > 0 else {}
		if not last.is_empty() and last.day == int(e.d) and last.port == e.port and last.good == e.good:
			last.q += 1
			last.profit += int(e.pl)
		else:
			out.append({"day": int(e.d), "port": e.port, "good": e.good, "q": 1, "profit": int(e.pl)})
	return out.slice(max(0, out.size() - limit))

func total_profit() -> int:
	var t := 0
	for e in ledger:
		if e.has("pl"):
			t += int(e.pl)
	return t

func tutorial_goals() -> Array:
	var bought := false
	var sold_profit := false
	for e in ledger:
		if e.get("good") == "pepper" and e.get("port") == "lisbon" and int(e.get("q", 0)) > 0:
			bought = true
		if e.get("good") == "pepper" and e.get("port") == "london" and int(e.get("q", 0)) < 0:
			sold_profit = true
	return [
		{"key": "GOAL_BUY", "args": {"good": good_name("pepper"), "port": port_name("lisbon")}, "done": bought},
		{"key": "GOAL_SAIL", "args": {"port": port_name("london")}, "done": visited.has("london")},
		{"key": "GOAL_SELL", "args": {"good": good_name("pepper")}, "done": sold_profit},
	]

func tutorial_done() -> bool:
	for g in tutorial_goals():
		if not g.done:
			return false
	return true

func mark_visit(pid: String) -> void:
	visited[pid] = true
	save_game()

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "nation": nation_id, "coins": coins, "ship": ship_id, "cargo": cargo, "basis": basis,
			"stock": stock, "day": day, "ledger": ledger.slice(max(0, ledger.size() - 200)), "first_profit": first_profit, "visited": visited,
			"port": port_id, "hull": hull, "crew": crew, "supplies": supplies, "price_seen": price_seen, "fame": fame, "bw": battles_won, "bl": battles_lost}))
	changed.emit()

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if not (d is Dictionary) or int(d.get("v", 0)) != 1:
		return false
	nation_id = str(d.get("nation", "portugal"))
	coins = int(d.get("coins", 500))
	ship_id = str(d.get("ship", "caravel"))
	cargo = d.get("cargo", {})
	basis = d.get("basis", {})
	stock = d.get("stock", {})
	day = int(d.get("day", 0))
	ledger = d.get("ledger", [])
	first_profit = int(d.get("first_profit", 0))
	visited = d.get("visited", {})
	port_id = str(d.get("port", "lisbon"))
	hull = int(d.get("hull", 100))
	crew = int(d.get("crew", 20))
	supplies = int(d.get("supplies", 30))
	price_seen = d.get("price_seen", {})
	fame = int(d.get("fame", 0))
	battles_won = int(d.get("bw", 0))
	battles_lost = int(d.get("bl", 0))
	return true

func ship_def() -> Dictionary:
	return data.get("Ships", {}).get(ship_id, {})

func port(pid: String) -> Dictionary:
	return data.get("Ports", {}).get(pid, {})

## 시세 기억(B4): 교역소를 열 때 그 항구의 실제 가격을 기록한다.
func remember_prices(pid: String) -> void:
	var g := {}
	var p := port(pid)
	for gid in (p.get("produces", []) as Array) + (p.get("demands", []) as Array):
		if data.get("Goods", {}).has(gid):
			g[gid] = [buy_price(pid, gid), sell_price(pid, gid)]
	price_seen[pid] = {"day": day, "goods": g}

## 1517 포르투갈 선장이 아는 항구(S3 초안: 들른 곳 + 리스본 기준 대서양·지중해·서아프리카 범위).
## GPT의 known/rumored/unknown 고증표가 오면 그 표로 바꾼다.
func knowledge(pid: String) -> String:
	if visited.has(pid):
		return "visited"
	var p := port(pid)
	var lat := float(p.get("lat", 0))
	var lon := float(p.get("lon", 0))
	if lon > -32 and lon < 42 and lat > -36 and lat < 62:
		return "known"
	if lon >= 42 and lon < 80 and lat > -36 and lat < 30:
		return "rumored"
	return "unknown"


# ---------- 해전(S4) — 원판 Services/Battle.luau 의 playerFighter·enemyLevel·settle 중 데모에 있는 부분만 그대로 ----------
# 선단·기술·카드 지원·동료 임무·보험·경험치는 아직 고도판에 없어서 0/없음으로 둔다(원판 기본값과 같음).
func player_fighter() -> Dictionary:
	var def := ship_def()
	var cdata := Combat.load_data()
	var slots := int(cdata.get("slotsLv1", 3))
	var skills: Array = []
	for id in cdata.get("DefaultLoadout", []):
		if skills.size() < slots:
			skills.append(id)
	return {"name": "우리 배", "hull": hull, "maxHull": int(def.get("hull", 100)), "crew": crew, "maxCrew": int(def.get("crew", 20)),
		"cannons": int(def.get("cannons", 4)), "speed": float(def.get("speed", 7)), "steam": false, "fuel": 0,
		"cannonMult": 1.0, "meleeMult": 1.0, "pumpReduction": 0.0, "skills": skills, "level": 1}

func enemy_level(rng: Callable) -> int:
	var def := ship_def()
	var base := Combat.equivalent_level(float(def.get("cannons", 4)), float(def.get("hull", 100)), float(def.get("crew", 20)))
	return maxi(1, base + int(floor(rng.call() * 3)) - 1)

# 결과 반영. 돌려주는 값: 화면에 띄울 문장들
func battle_settle(result: Dictionary, level: int) -> Array:
	var msgs: Array = []
	hull = maxi(1, int(floor(result.a.hull)))
	crew = maxi(1, int(floor(result.a.crew)))
	var reward := Combat.pirate_reward(level)
	if result.winner == "a":
		var got: int = int(floor(reward.coins * 1.5)) if result.reason in ["boarded", "surrender"] else int(reward.coins)
		coins += got
		fame += int(reward.fame)
		battles_won += 1
		msgs.append(["BATTLE_WIN", {"coins": got, "fame": reward.fame}])
	elif result.winner == "b":
		var lost := int(floor(coins * 0.1))
		coins -= lost
		for gid in cargo.keys():
			var q := int(cargo[gid])
			var take := q / 2
			cargo[gid] = q - take
			if cargo[gid] <= 0:
				cargo.erase(gid)
				basis.erase(gid)
		hull = maxi(1, int(floor(int(ship_def().get("hull", 100)) * 0.2)))
		battles_lost += 1
		msgs.append(["BATTLE_LOSE", {"coins": lost}])
	else:
		msgs.append(["BATTLE_DRAW", {}])
	ledger.append({"d": day, "port": port_id, "event": "battle", "winner": result.winner, "reason": result.reason, "lv": level})
	save_game()
	return msgs
