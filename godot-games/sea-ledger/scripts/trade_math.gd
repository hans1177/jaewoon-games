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


# ---------- 흥정 회전판 — 원판 TradeMath.reelPosition·reelGrade 그대로(parity reel 구역) ----------
const REEL_DURATION := 3.65
const REEL_INPUT_START := 2.35
const REEL_TARGET := 3.0

static func reel_position(elapsed: float) -> float:
	if elapsed <= REEL_TARGET:
		var t := clampf(elapsed / REEL_TARGET, 0.0, 1.0)
		return 24.0 * (1.0 - pow(1.0 - t, 3)) + 6.0 * t * t * (t - 1.0)
	return 24.0 + minf(elapsed - REEL_TARGET, REEL_DURATION - REEL_TARGET) * 2.0

static func reel_grade(elapsed: float) -> int:
	if elapsed < REEL_INPUT_START or elapsed > REEL_DURATION:
		return 0
	var err := absf(reel_position(elapsed) - 24.0)
	return 12 if err <= 0.23 else (8 if err <= 0.47 else (4 if err <= 0.78 else 0))
