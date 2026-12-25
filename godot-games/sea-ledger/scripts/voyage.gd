class_name Voyage
## 로블록스판 Voyage.luau 이식(거리·일수·보급·날씨·항해 사건). 숫자는 원판 그대로.
const SEA_ROUTE_FACTOR := 1.25
const KM_PER_KNOT_DAY := 1.852 * 24 * 0.5
const WEATHERS := [[18, "tail", 1.2], [50, "clear", 1.0], [68, "head", 0.85], [80, "calm", 0.7], [92, "rain", 0.95], [100, "storm", 0.9]]
# Voyage.luau EVENT_WEIGHTS 전체(kraken은 북해 장거리 전용이라 S3에서는 0).
const EVENT_WEIGHTS := [["calm", 20], ["tailwind", 15], ["storm", 20], ["pirates", 25], ["drift", 10], ["fever", 8], ["school", 9],
	["merchant", 10], ["fog", 8], ["reef", 6], ["rescue", 6], ["island", 5], ["ghost", 3], ["blockade", 5], ["dolphins", 7], ["whale", 4],
	["current", 4], ["wreck", 4], ["rainbow", 4], ["mermaid", 2], ["pigeon", 4], ["bottle", 3], ["rats", 5], ["vortex", 4], ["fire", 4],
	["mutiny", 4], ["shark", 4], ["cursed", 3], ["phantom", 2], ["kraken", 0], ["volcano", 2], ["meteor", 3], ["rival", 4]]

static func distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	var p1 := deg_to_rad(lat1)
	var p2 := deg_to_rad(lat2)
	var dp := deg_to_rad(lat2 - lat1)
	var dl := deg_to_rad(lon2 - lon1)
	var a := pow(sin(dp / 2), 2) + cos(p1) * cos(p2) * pow(sin(dl / 2), 2)
	return 2 * 6371.0 * asin(min(1.0, sqrt(a))) * SEA_ROUTE_FACTOR

static func supplies_per_day(crew: int) -> int:
	return max(1, int(ceil(crew / 10.0)))

static func plan(speed_knots: float, crew: int, dist_km: float, wind_mult: float) -> Dictionary:
	var km_day := speed_knots * KM_PER_KNOT_DAY
	var days: int = max(1, int(ceil(dist_km / (km_day * wind_mult))))
	return {"distance": dist_km, "days": days, "supplies": max(1, supplies_per_day(crew) * days)}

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

static func roll_event(rng: RandomNumberGenerator, days: int, weather_id: String) -> Dictionary:
	var chance: float = min(0.85, 0.35 + 0.04 * days)
	if rng.randf() > chance:
		return {"kind": "none", "amount": 0}
	var boost := {}
	match weather_id:
		"storm": boost = {"storm": 4.0, "pirates": 0.6}
		"rain": boost = {"fog": 2.5, "reef": 1.8, "storm": 1.5}
		"tail": boost = {"tailwind": 2.0, "calm": 0.5}
		"calm": boost = {"calm": 2.0, "fever": 1.5}
	var total := 0.0
	for e in EVENT_WEIGHTS:
		total += float(e[1]) * float(boost.get(e[0], 1.0))
	var roll := rng.randf() * total
	var picked := "calm"
	for e in EVENT_WEIGHTS:
		roll -= float(e[1]) * float(boost.get(e[0], 1.0))
		if roll <= 0:
			picked = e[0]
			break
	var amount := 0.0
	match picked:
		"storm": amount = 0.05 + 0.10 * rng.randf()
		"drift": amount = floor(20 + 60 * rng.randf())
		"fever": amount = 1 + floor(2 * rng.randf())
		"tailwind", "current": amount = 1
		"school": amount = 10 + floor(15 * rng.randf())
		"merchant": amount = floor(40 + 90 * rng.randf())
		"fog": amount = 1
		"reef": amount = 0.03 + 0.05 * rng.randf()
		"rescue": amount = 1 + floor(3 * rng.randf())
		"island": amount = floor(60 + 140 * rng.randf())
	return {"kind": picked, "amount": amount}
