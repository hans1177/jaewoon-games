class_name Voyage
## 로블록스판 Voyage.luau 이식(거리·일수·보급·날씨·항해 사건). 숫자는 원판 그대로.
const SEA_ROUTE_FACTOR := 1.25
const KM_PER_KNOT_DAY := 1.852 * 24 * 0.5
const WEATHERS := [[18, "tail", 1.2], [50, "clear", 1.0], [68, "head", 0.85], [80, "calm", 0.7], [92, "rain", 0.95], [100, "storm", 0.9]]
# Voyage.luau EVENT_WEIGHTS 전체(kraken은 북해 장거리 전용이라 S3에서는 0).
# 원판 Voyage.luau EVENT_WEIGHTS 그대로(크라켄 3 = 확인된 북해 장거리 전용, roll_event 에서 조건 처리)
const EVENT_WEIGHTS := [["calm", 20],["tailwind", 15],["storm", 20],["pirates", 25],["drift", 10],["fever", 8],["school", 9],["merchant", 10],["fog", 8],["reef", 6],["rescue", 6],["island", 5],["ghost", 3],["blockade", 5],["dolphins", 7],["whale", 4],["current", 4],["wreck", 4],["rainbow", 4],["mermaid", 2],["pigeon", 4],["bottle", 3],["rats", 5],["vortex", 4],["fire", 4],["mutiny", 4],["shark", 4],["cursed", 3],["phantom", 2],["kraken", 3],["volcano", 2],["meteor", 3],["rival", 4]]

static func distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	var p1 := deg_to_rad(lat1)
	var p2 := deg_to_rad(lat2)
	var dp := deg_to_rad(lat2 - lat1)
	var dl := deg_to_rad(lon2 - lon1)
	var a := pow(sin(dp / 2), 2) + cos(p1) * cos(p2) * pow(sin(dl / 2), 2)
	return 2 * 6371.0 * asin(min(1.0, sqrt(a))) * SEA_ROUTE_FACTOR

static func supplies_per_day(crew: int) -> int:
	return max(1, int(ceil(crew / 10.0)))

static func plan(speed_knots: float, crew: int, dist_km: float, wind_mult: float, supply_factor := 1.0) -> Dictionary:
	var km_day := speed_knots * KM_PER_KNOT_DAY
	var days: int = max(1, int(ceil(dist_km / (km_day * wind_mult))))
	return {"distance": dist_km, "days": days, "supplies": maxi(1, ceili(supplies_per_day(crew) * days * supply_factor))}

# Shared sailing-only trait plan. Existing route band remains an explicit input.
static func ship_plan(base_speed: float, crew: int, dist_km: float, weather_wind: float, band: float, ship_traits := {}) -> Dictionary:
	var wind := weather_wind + absf(weather_wind - 1.0) * float(ship_traits.get("wind", 0.0))
	var speed_bonus := float(ship_traits.get("sail", 0.0)) + (float(ship_traits.get("long", 0.0)) if dist_km >= 2000.0 else 0.0)
	return plan(base_speed * (1.0 + speed_bonus), crew, dist_km, wind * band, 1.0 + float(ship_traits.get("supplies", 0.0)))

static func weather(day: int, port_id: String) -> Dictionary:
	var h := day * 131 + 7
	for i in port_id.length():
		h = (h * 31 + port_id.unicode_at(i)) % 100003
	h = (h * 7919 + day * 17) % 100
	for w in WEATHERS:
		if h < int(w[0]):
			return {"id": w[1], "wind": float(w[2])}
	return {"id": "clear", "wind": 1.0}

## [바람 띠 단순화 S3 초안] 위도대별 우세 풍향(다년 평균 경향, 특정 날짜 재현 아님). GPT 고증표가 오면 교체.
static func band_wind(lat: float) -> Vector2:
	var a := absf(lat)
	if a < 5.0:
		return Vector2.ZERO                       # 적도 무풍대
	if a < 30.0:
		return Vector2(-1, -0.3 if lat > 0 else 0.3).normalized()   # 무역풍(동→서)
	if a < 60.0:
		return Vector2(1, 0.2 if lat > 0 else -0.2).normalized()    # 편서풍(서→동)
	return Vector2(-1, 0)

static func route_wind_mult(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	var dir := Vector2(lon2 - lon1, lat2 - lat1)
	if dir.length() < 0.01:
		return 1.0
	var w := band_wind((lat1 + lat2) * 0.5)
	if w == Vector2.ZERO:
		return 0.85
	return clampf(1.0 + 0.15 * dir.normalized().dot(w), 0.85, 1.15)

## 원판 Voyage.rollEvent 를 그대로(난수 호출 순서·크라켄 조건·사건별 양 포함). rng 는 0~1 을 주는 Callable.
## tools/parity 가 같은 시드로 원본과 비교한다.
static func roll_event(rng: Callable, days: int, weather_id: String, kraken_route := false) -> Dictionary:
	var chance: float = minf(0.85, 0.35 + 0.04 * days)
	if rng.call() > chance:
		return {"kind": "none", "amount": 0}
	var boost := {}
	match weather_id:
		"storm": boost = {"storm": 4.0, "pirates": 0.6}
		"rain": boost = {"fog": 2.5, "reef": 1.8, "storm": 1.5}
		"tail": boost = {"tailwind": 2.0, "calm": 0.5}
		"calm": boost = {"calm": 2.0, "fever": 1.5}
	var w_of := func(e: Array) -> float:
		if e[0] == "kraken" and (not kraken_route or days < 10):
			return 0.0
		return float(e[1]) * float(boost.get(e[0], 1.0))
	var total := 0.0
	for e in EVENT_WEIGHTS:
		total += w_of.call(e)
	var roll: float = rng.call() * total
	var picked := "calm"
	for e in EVENT_WEIGHTS:
		roll -= w_of.call(e)
		if roll <= 0:
			picked = e[0]
			break
	var amount := 0.0
	match picked:
		"storm": amount = 0.05 + 0.10 * rng.call()
		"drift": amount = floor(20 + 60 * rng.call())
		"fever": amount = 1 + floor(2 * rng.call())
		"tailwind": amount = 1
		"school": amount = 10 + floor(15 * rng.call())
		"merchant": amount = floor(40 + 90 * rng.call())
		"fog": amount = 1
		"reef": amount = 0.03 + 0.05 * rng.call()
		"rescue": amount = 1 + floor(3 * rng.call())
		"island": amount = floor(60 + 140 * rng.call())
		"ghost": amount = 2
		"blockade": amount = 0.05 + 0.05 * rng.call()
		"dolphins": amount = 5
		"whale": amount = 4
	return {"kind": picked, "amount": amount}


## 해상 도감 — 원판 SeaCards.roll 그대로(항로 가운데 지점이 구역 안인 후보 중 하나 → 확률×거리 배율). 없으면 "".
static var _sea := {}
static func sea_data() -> Dictionary:
	if _sea.is_empty():
		var f := FileAccess.open("res://data/sea_cards.json", FileAccess.READ)
		_sea = JSON.parse_string(f.get_as_text()) if f else {"rows": [], "cards": {}}
	return _sea

static func sea_card_roll(from_lat: float, from_lon: float, to_lat: float, to_lon: float, event_kind: String, days: int, rng: Callable, discovered: Dictionary) -> String:
	var lat := (from_lat + to_lat) / 2.0
	var lon := (from_lon + to_lon) / 2.0
	if absf(from_lon - to_lon) > 180.0:
		lon = (from_lon + to_lon + 360.0) / 2.0
		if lon > 180.0:
			lon -= 360.0
	var pool: Array = []
	for row in sea_data().get("rows", []):
		var box: Variant = row.get("box")
		var ev: Variant = row.get("event")
		if discovered.has(row.id) or not (ev == null or ev == event_kind) or box == null:
			continue
		if lat >= box[0] and lat <= box[1] and lon >= box[2] and lon <= box[3]:
			pool.append(row)
	if pool.is_empty():
		return ""
	var pick: Dictionary = pool[int(floor(rng.call() * pool.size())) % pool.size()]
	var scale := 1.5 if days >= 10 else (1.0 if days >= 5 else 0.6)
	if rng.call() < float(pick.chance) * scale:
		return str(pick.id)
	return ""
