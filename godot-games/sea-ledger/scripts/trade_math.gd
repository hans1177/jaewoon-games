class_name TradeMath
## 로블록스판 TradeMath.luau를 그대로 옮긴 교역 가격 계산. 상수는 data/ports.json 의 Trade 에서 읽는다(숫자 따로 고치지 않음).

static var T := {}
static var ports := {}
static var goods := {}

static func setup(data: Dictionary) -> void:
	T = data.get("Trade", {})
	ports = data.get("Ports", {})
	goods = data.get("Goods", {})

static func get_price(port_id: String, good_id: String, stock_mult := 1.0, event_mult := 1.0) -> int:
	var port: Dictionary = ports.get(port_id, {})
	var good: Dictionary = goods.get(good_id, {})
	if port.is_empty() or good.is_empty():
		return 0
	var mult := 1.0
	if (port.get("produces", []) as Array).has(good_id):
		mult = float(T.get("PRODUCE_MULT", 0.7))
	elif (port.get("demands", []) as Array).has(good_id):
		mult = float(T.get("DEMAND_MULT", 1.4))
	var stock := clampf(stock_mult, float(T.get("MIN_STOCK_MULT", 0.5)), float(T.get("MAX_STOCK_MULT", 2.0)))
	return max(1, int(floor(float(good.get("basePrice", 1)) * mult * stock * event_mult + 0.5)))

static func sell_rate(bonus: float) -> float:
	var base := float(T.get("BASE_SELL_RATE", 0.88))
	return clampf(base + bonus, base, float(T.get("MAX_SELL_RATE", 0.95)))

static func sell_price(port_id: String, good_id: String, stock_mult: float, rate: float, event_mult := 1.0) -> int:
	return max(1, int(floor(get_price(port_id, good_id, stock_mult, event_mult) * rate)))

static func next_stock_mult(current: float, amount: int, buying: bool) -> float:
	var delta := float(T.get("STEP", 0.02)) * amount
	return clampf(current + delta if buying else current - delta, float(T.get("MIN_STOCK_MULT", 0.5)), float(T.get("MAX_STOCK_MULT", 2.0)))

static func recover(current: float, dt_days: float) -> float:
	var r := 0.01 * dt_days
	return max(1.0, current - r) if current > 1.0 else min(1.0, current + r)
