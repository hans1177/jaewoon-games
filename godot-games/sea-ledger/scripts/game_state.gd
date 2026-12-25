extends Node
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
	for i in n:
		var have := int(cargo.get(gid, 0))
		if have <= 0:
			save_game()
			return "팔 물건이 없어요"
		var p := sell_price(pid, gid)
		cargo[gid] = have - 1
		if cargo[gid] <= 0:
			cargo.erase(gid)
			basis.erase(gid)
		coins += p
		stock[pid + ":" + gid] = TradeMath.next_stock_mult(stock_mult(pid, gid), 1, false)
		ledger.append({"d": day, "port": pid, "good": gid, "q": -1, "p": p})
		last_done += 1
	save_game()
	return ""

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "nation": nation_id, "coins": coins, "ship": ship_id, "cargo": cargo, "basis": basis,
			"stock": stock, "day": day, "ledger": ledger.slice(max(0, ledger.size() - 200))}))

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
	return true
