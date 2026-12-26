extends RefCounted
## 선단 — 원판 State.fleet*·Shipyard(BuyFleetShip·SellFleetShip·SetFlagship·BuyEscort·payUpkeep)·Battle.applyHullDamage 그대로.
## 기함 밖에 배 3척 + 호위함 3척. 화물칸은 더해지고, 속도는 가장 느린 배에 맞고, 해전에서는 포 60%·선체 50% 가 보태진다. 유지비 하루 25/척, 호위함 15/척.
## 진형(종대·쐐기·학익진)은 배가 서는 자리만 바꾼다: 보너스 수치는 없고, 포탄이 날아오는 방향·거리가 실제로 달라진다.
const MAX := 3
const UPKEEP := 25
const ESCORT_PRICE := 1200
const ESCORT_UPKEEP := 15
const FORMS := ["line", "wedge", "crane"]

static func st() -> Dictionary:
	var s: Dictionary = GameState.saga
	if not s.get("fleet") is Dictionary:
		s["fleet"] = {}
	var f: Dictionary = s.fleet
	var ok: Array = []
	for x in (f.get("ships") if f.get("ships") is Array else []):
		if x is Dictionary and ships().has(str(x.get("id", ""))) and ok.size() < MAX:
			x.id = str(x.id)
			x.hull = clampi(int(x.get("hull", 1)), 1, int(ships()[x.id].hull))
			ok.append(x)
	f.ships = ok
	f.escorts = clampi(int(f.get("escorts", 0)), 0, 3)
	f.form = str(f.get("form", "wedge")) if str(f.get("form", "wedge")) in FORMS else "wedge"
	return f

static func ships() -> Dictionary:
	return GameState.data.get("Ships", {})

static func _sum(key: String, k := 1.0) -> int:
	var n := 0
	for f in st().ships:
		n += int(floor(float(ships()[f.id].get(key, 0)) * k))
	return n

static func size() -> int:
	return st().ships.size()
static func cargo() -> int:
	return _sum("cargo")
static func crew() -> int:
	return _sum("crew", 0.6)
static func cannons() -> int:   # 선단 포 60% + 호위함(브리간틴) 포 60%
	return int(floor(_sum("cannons") * 0.6)) + int(floor(int(st().escorts) * float(ships().get("brigantine", {}).get("cannons", 0)) * 0.6))
static func hull() -> int:
	var n := 0
	for f in st().ships:
		n += int(floor(int(f.hull) * 0.5))
	return n
static func speed(v: float) -> float:
	for f in st().ships:
		if not ships()[f.id].get("steam", false):
			v = minf(v, float(ships()[f.id].speed))
	return v
static func daily() -> int:
	return int(st().escorts) * ESCORT_UPKEEP + size() * UPKEEP

static func _yard() -> bool:
	return bool(GameState.port(GameState.port_id).get("shipyard", false))
static func fame_need() -> int:
	return 20 + size() * 30

static func nm(id: String) -> String:
	return L.name_of("ship", id, str(ships()[id].get("name", id)))

## 살 수 없으면 까닭, 살 수 있으면 []
static func block(id: String) -> Array:
	if not _yard(): return ["FL_YARD", {}]
	var b: Array = GameState.ship_block(id, true)
	if not b.is_empty(): return b
	if size() >= MAX: return ["FL_FULL", {"n": MAX}]
	if GameState.fame < fame_need(): return ["FL_FAME", {"n": fame_need()}]
	if GameState.coins < int(ships()[id].price): return ["FL_COINS", {"n": int(ships()[id].price)}]
	return []

static func buy(id: String) -> Array:
	var b := block(id)
	if not b.is_empty(): return b
	GameState.coins -= int(ships()[id].price)
	st().ships.append({"id": id, "hull": int(ships()[id].hull)})
	GameState.save_game()
	return ["FL_BOUGHT", {"name": nm(id), "n": size()}]

static func sell(i: int) -> Array:
	var l: Array = st().ships
	if i < 0 or i >= l.size(): return ["FL_NONE", {}]
	var f: Dictionary = l.pop_at(i)
	if GameState.cargo_used() > GameState.cargo_cap():
		l.insert(i, f)
		return ["FL_CARGO", {}]
	var back := int(floor(int(ships()[f.id].price) * GameState.TRADE_IN_RATE))
	GameState.coins += back
	GameState.save_game()
	return ["FL_SOLD", {"name": nm(f.id), "n": back}]

static func flagship(i: int) -> Array:
	var l: Array = st().ships
	if i < 0 or i >= l.size(): return ["FL_NONE", {}]
	var f: Dictionary = l[i]
	var old := {"id": GameState.ship_id, "hull": GameState.hull}
	l[i] = old
	GameState.ship_id = f.id
	if GameState.Saga.slots() < GameState.saga.companions.size() or GameState.cargo_used() > GameState.cargo_cap():
		var why := "FL_SEATS" if GameState.Saga.slots() < GameState.saga.companions.size() else "FL_CARGO"
		l[i] = f
		GameState.ship_id = old.id
		return [why, {}]
	GameState.hull = mini(int(f.hull), int(ships()[f.id].hull))
	GameState.crew = mini(GameState.crew, int(ships()[f.id].crew))
	GameState.save_game()
	return ["FL_FLAG", {"name": nm(f.id)}]

static func escort_buy() -> Array:
	var n := int(st().escorts)
	if not _yard(): return ["FL_YARD", {}]
	if n >= 3: return ["FL_FULL", {"n": 3}]
	if GameState.fame < 30 + n * 30: return ["FL_FAME", {"n": 30 + n * 30}]
	if GameState.coins < ESCORT_PRICE: return ["FL_COINS", {"n": ESCORT_PRICE}]
	GameState.coins -= ESCORT_PRICE
	st().escorts = n + 1
	GameState.save_game()
	return ["FL_ESC_BOUGHT", {"n": n + 1}]

static func escort_leave() -> Array:
	if int(st().escorts) <= 0: return ["FL_NONE", {}]
	st().escorts -= 1
	GameState.save_game()
	return ["FL_ESC_LEFT", {"n": int(st().escorts)}]

## 항해 뒤 유지비(원판 payUpkeep): 모자라면 호위함·배가 떠난다
static func upkeep(days: int, msgs: Array) -> void:
	var f := st()
	if int(f.escorts) <= 0 and size() == 0:
		return
	var cost := daily() * days
	if int(f.escorts) <= 0 and GameState.coins < cost:
		GameState.coins = 0
		var gone: Dictionary = f.ships.pop_back()
		msgs.append(["FL_GONE", {"name": nm(gone.id)}])
	elif GameState.coins >= cost:
		GameState.coins -= cost
		msgs.append(["FL_UPKEEP", {"n": cost}])
	else:
		GameState.coins = 0
		f.escorts -= 1
		msgs.append(["FL_ESC_GONE", {}])

## 해전 피해를 기함 60% · 나머지는 선단이 나눠 입는다. 돌려주는 값 = 기함에 남는 선체
static func share_damage(before: int, after: float) -> int:
	var bonus := hull()
	var dmg := maxi(0, before + bonus - int(floor(after)))
	var mine := int(floor(dmg * 0.6)) if bonus > 0 else dmg
	var rest := dmg - mine
	for f in st().ships:
		var take := mini(rest, int(floor(int(f.hull) * 0.5)))
		f.hull = maxi(1, int(f.hull) - take)
		rest -= take
	return maxi(1, before - mine)

## 해전에 나란히 서는 배들: [배 id, 포 몫]
static func line_up() -> Array:
	var out: Array = []
	for f in st().ships:
		out.append([str(f.id), int(floor(int(ships()[f.id].cannons) * 0.6))])
	for i in int(st().escorts):
		out.append(["brigantine", int(floor(float(ships().get("brigantine", {}).get("cannons", 0)) * 0.6))])
	return out

## i 번째 배의 자리: x 오른쪽(+)·y 앞(+), 미터. 적이 있는 쪽 sd(+1 오른쪽)
static func place(form: String, i: int, sd: float) -> Vector2:
	var r := i / 2 + 1
	var s := 1.0 if i % 2 == 0 else -1.0
	match form:
		"line": return Vector2(0, -40.0 * (i + 1))                 # 종대: 한 줄로 뒤따라 옆면을 모두 적에게
		"crane": return Vector2(sd * 15.0 * r, s * 34.0 * r)       # 학익진: 앞뒤 날개가 적 쪽으로 휘어 감싼다
	return Vector2(s * 24.0 * 0.95 * r, -30.0 * 0.95 * r)            # 쐐기: 원판 자리
