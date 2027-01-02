extends RefCounted
## Separate specialization evidence, never changes the economy or unlocks.
static func fresh() -> Dictionary:
	return {"lot": {}, "routes": [], "upgrade": {}}

static func _int(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and floor(float(v)) == float(v) and float(v) >= 0

static func _key(v: Variant) -> bool:
	return v is String and not v.is_empty() and v.length() <= 80

static func _route_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func restore(v: Variant) -> Dictionary:
	var out := fresh()
	if not v is Dictionary: return out
	var routes: Variant = v.get("routes")
	if routes is Array:
		var seen := {}
		for r in routes:
			if out.routes.size() >= 2: break
			if not r is Dictionary: continue
			if not _key(r.get("from")) or not _key(r.get("to")) or not _key(r.get("good")) or r.from == r.to: continue
			if not _int(r.get("day")) or not _int(r.get("quantity")) or not _int(r.get("profit")) or r.quantity <= 0 or r.profit <= 0: continue
			if r.day > GameState.day or not GameState.data.get("Ports", {}).has(r.from) or not GameState.data.get("Ports", {}).has(r.to) or not GameState.data.get("Goods", {}).has(r.good): continue
			if not out.routes.is_empty() and r.day < int(out.routes[-1].day): continue
			var k := _route_key(r.from, r.to)
			if seen.has(k): continue
			seen[k] = true
			out.routes.append({"from":r.from, "to":r.to, "good":r.good, "day":int(r.day), "quantity":int(r.quantity), "profit":int(r.profit)})
	var lot: Variant = v.get("lot")
	if lot is Dictionary and not lot.is_empty() and out.routes.size() < 2:
		if _key(lot.get("good")) and _key(lot.get("from")) and _int(lot.get("day")) and _int(lot.get("quantity")) and lot.quantity > 0:
			var cost: Variant = lot.get("basis")
			if (cost is int or cost is float) and is_finite(float(cost)) and cost > 0:
				var to := str(lot.get("to", ""))
				var arrival: Variant = lot.get("arrival")
				if not _key(to) or to == lot.from or not _int(arrival) or arrival <= lot.day:
					to = ""
					arrival = -1
				out.lot = {"good":lot.good, "from":lot.from, "day":int(lot.day), "quantity":int(lot.quantity), "basis":float(cost), "to":to, "arrival":int(arrival)}
	var u: Variant = v.get("upgrade")
	if out.routes.size() == 2 and u is Dictionary and _key(u.get("from")) and _key(u.get("to")) and _key(u.get("port")) and u.from != u.to and _int(u.get("day")) and _int(u.get("net")) and u.net > 0 and u.day >= int(out.routes[-1].day) and u.day <= GameState.day and improved(u.from, u.to) and bool(GameState.port(u.port).get("shipyard", false)):
		out.upgrade = {"from":u.from, "to":u.to, "port":u.port, "day":int(u.day), "net":int(u.net)}
	return out

static func st() -> Dictionary:
	if not GameState.saga.has("trade_specialty"): GameState.saga.trade_specialty = fresh()
	return GameState.saga.trade_specialty

static func enabled() -> bool:
	return GameState.career_path().experienced.get("seafaring_trade") == true

static func valid(lot: Dictionary) -> bool:
	if lot.is_empty() or not GameState.data.get("Ports", {}).has(lot.from) or not GameState.data.get("Goods", {}).has(lot.good): return false
	var cost: Variant = GameState.basis.get(lot.good)
	return GameState.day >= int(lot.day) and int(GameState.cargo.get(lot.good, 0)) == int(lot.quantity) and (cost is float or cost is int) and absf(float(cost) - float(lot.basis)) < 0.000001

static func sync() -> void:
	if not valid(st().lot): st().lot = {}

static func purchase(pid: String, gid: String, before: int, got: int, spent: int) -> void:
	if not enabled() or st().routes.size() >= 2 or not st().lot.is_empty() or pid != GameState.port_id or before != 0 or got <= 0 or spent <= 0 or int(GameState.cargo.get(gid, 0)) != got: return
	var cost: Variant = GameState.basis.get(gid)
	if not (cost is float or cost is int) or not is_finite(float(cost)) or cost <= 0: return
	var port := GameState.port(pid)
	if not ((port.get("produces", []) as Array) + (port.get("demands", []) as Array)).has(gid): return
	st().lot = {"good":gid, "from":pid, "day":GameState.day, "quantity":got, "basis":float(cost), "to":"", "arrival":-1}

static func depart(from: String, to: String, days: int) -> Dictionary:
	sync()
	var lot: Dictionary = st().lot
	if not enabled() or not valid(lot) or from != GameState.port_id or from == to or days <= 0 or not GameState.data.get("Ports", {}).has(to) or not GameState.Saga.is_open(to, GameState.year()): return {}
	if not from in [lot.from, lot.to]: return {}
	return {"from":from, "to":to, "day":GameState.day, "lot":lot.duplicate(true)}

static func arrive(pending: Dictionary, from: String, to: String, days: int, complete: bool) -> void:
	sync()
	var lot: Dictionary = st().lot
	if not complete or pending.is_empty() or not valid(lot) or pending.get("lot") != lot or pending.get("from") != from or pending.get("to") != to or to != GameState.port_id or days <= 0 or GameState.day < int(pending.day) + days: return
	lot.to = to if to != lot.from else ""
	lot.arrival = GameState.day if not lot.to.is_empty() else -1

static func witness(pid: String, gid: String, pending: Dictionary) -> Dictionary:
	sync()
	var lot: Dictionary = st().lot
	if not pending.is_empty() or not valid(lot) or pid != GameState.port_id or gid != lot.good or pid != lot.to or pid == lot.from or int(lot.arrival) <= int(lot.day) or GameState.day < int(lot.arrival): return {}
	return lot.duplicate(true)

static func sold(w: Dictionary, sold_qty: int, net: int) -> bool:
	if w.is_empty() or st().lot != w or sold_qty <= 0 or sold_qty > int(w.quantity) or int(GameState.cargo.get(w.good, 0)) != int(w.quantity) - sold_qty: return false
	st().lot = {}
	if net <= 0 or st().routes.size() >= 2: return false
	var key := _route_key(w.from, w.to)
	if st().routes.any(func(r): return _route_key(r.from, r.to) == key): return false
	st().routes.append({"from":w.from, "to":w.to, "good":w.good, "day":GameState.day, "quantity":sold_qty, "profit":net})
	return true

static func improved(from: String, to: String) -> bool:
	var a: Dictionary = GameState.data.get("Ships", {}).get(from, {})
	var b: Dictionary = GameState.data.get("Ships", {}).get(to, {})
	if a.is_empty() or b.is_empty(): return false
	return float(b.get("cargo", 0)) > float(a.get("cargo", 0)) or float(b.get("speed", 0)) > float(a.get("speed", 0))

static func upgraded(from: String, to: String, net: int) -> bool:
	if not enabled() or st().routes.size() < 2 or not st().upgrade.is_empty() or net <= 0 or from == to or to != GameState.ship_id or not improved(from, to): return false
	st().upgrade = {"from":from, "to":to, "port":GameState.port_id, "day":GameState.day, "net":net}
	return true
