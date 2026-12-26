extends RefCounted
## 배 개조 — 원판 Ships.Cannons·Plating·refit, Shipyard.BuyCannon·BuyPlating 그대로. 연구가 필요한 것은 연구 체계가 없어 잠겨 있다.
static func st() -> Dictionary:
	if not GameState.saga.get("refit") is Dictionary:
		GameState.saga["refit"] = {"cannon": "basic", "plating": 0}
	var r: Dictionary = GameState.saga.refit
	if gun_def(str(r.get("cannon", ""))).is_empty():
		r.cannon = "basic"
	r.plating = clampi(int(r.get("plating", 0)), 0, Combat.load_data().get("Plating", []).size())
	return r

static func guns() -> Array:
	return Combat.load_data().get("Cannons", [])

static func gun_def(id: String) -> Dictionary:
	for c in guns():
		if str(c.id) == id:
			return c
	return {}

static func fit(def: Dictionary, gun: String, plate: int) -> Dictionary:
	var c := gun_def(gun)
	var pls: Array = Combat.load_data().get("Plating", [])
	var p: Dictionary = pls[plate - 1] if plate > 0 and plate <= pls.size() else {}
	if (c.is_empty() or gun == "basic") and p.is_empty():
		return def
	var out := def.duplicate()
	out.cargo = int(floor(float(def.cargo) * (1.0 - float(c.get("weight", 0.0)) - float(p.get("weight", 0.0))) + 1e-9))
	if not p.is_empty():
		out.hull = int(floor(float(def.hull) * (1.0 + float(p.hull)) + 1e-9))
		out.speed = float(def.speed) * (1.0 + float(p.speed))
	return out

static func bonus() -> float:
	return float(gun_def(str(st().cannon)).get("mult", 0.0))

static func _over(gun: String, plate: int) -> bool:   # 무거워져 화물이 넘치나
	var base: Dictionary = GameState.data.Ships[GameState.ship_id]
	return GameState.cargo_used() > int(floor(float(fit(base, gun, plate).cargo) * (1.0 + GameState.trait_of("cargo")) + GameState.Fleet.cargo() + 1e-6))

static func gun_block(id: String) -> Array:
	var c := gun_def(id)
	if not bool(GameState.port(GameState.port_id).get("shipyard", false)): return ["FL_YARD", {}]
	if str(st().cannon) == id: return ["RF_ON", {}]
	if c.get("techReq") != null: return ["RF_TECH", {}]
	if c.get("storyReq") != null and not GameState.saga.story.has(str(c.storyReq)): return ["RF_STORY", {}]
	if gun_net(id) > GameState.coins: return ["FL_COINS", {"n": gun_net(id)}]
	return []

static func gun_net(id: String) -> int:
	return int(gun_def(id).price) - int(floor(float(gun_def(str(st().cannon)).price) * 0.5))

static func buy_gun(id: String) -> Array:
	var b := gun_block(id)
	if not b.is_empty(): return b
	if _over(id, int(st().plating)): return ["FL_CARGO", {}]
	var net := maxi(0, gun_net(id))
	GameState.coins -= net
	st().cannon = id
	GameState.save_game()
	return ["RF_GUN_OK", {"name": L.t("RG_" + id.to_upper()), "n": net}]

static func plate_block() -> Array:
	var pls: Array = Combat.load_data().get("Plating", [])
	var lv := int(st().plating) + 1
	if not bool(GameState.port(GameState.port_id).get("shipyard", false)): return ["FL_YARD", {}]
	if lv > pls.size(): return ["RF_MAX", {}]
	if pls[lv - 1].get("techReq") != null: return ["RF_TECH", {}]
	if int(pls[lv - 1].price) > GameState.coins: return ["FL_COINS", {"n": int(pls[lv - 1].price)}]
	return []

static func buy_plate() -> Array:
	var b := plate_block()
	if not b.is_empty(): return b
	var lv := int(st().plating) + 1
	if _over(str(st().cannon), lv): return ["FL_CARGO", {}]
	var was := int(GameState.ship_def().hull)
	GameState.coins -= int(Combat.load_data().Plating[lv - 1].price)
	st().plating = lv
	GameState.hull += int(GameState.ship_def().hull) - was
	GameState.save_game()
	return ["RF_PLATE_OK", {"name": L.t("RP_%d" % lv), "n": int(Combat.load_data().Plating[lv - 1].price)}]
