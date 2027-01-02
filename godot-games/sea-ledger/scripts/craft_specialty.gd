extends RefCounted
## Only actual existing workshop production yields these bounded records.
static func fresh() -> Dictionary:
	return {"products": [], "network": {}}

static func _int(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and floor(float(v)) == float(v) and v >= 0

static func _receipt(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	for k in ["recipe","good","group","port"]:
		if not value.get(k) is String or str(value[k]).is_empty(): return {}
	for k in ["day","quantity","before","after","xp"]:
		if not _int(value.get(k)): return {}
	if int(value.quantity) < 1 or int(value.quantity) > 5 or value.day > GameState.day or value.after != value.before + value.quantity: return {}
	var r := GameState.Life.shop_recipe(value.recipe)
	if r.is_empty() or str(r.output) != value.good or str(r.group) != value.group or not GameState.data.get("Goods", {}).has(value.good) or not GameState.data.get("Ports", {}).has(value.port): return {}
	return {"recipe":value.recipe,"good":value.good,"group":value.group,"port":value.port,"day":int(value.day),"quantity":int(value.quantity),"before":int(value.before),"after":int(value.after),"xp":int(value.xp)}

static func restore(value: Variant) -> Dictionary:
	var out := fresh()
	if not value is Dictionary: return out
	var rows: Variant = value.get("products")
	if rows is Array:
		for raw in rows:
			if out.products.size() >= 2: break
			var r := _receipt(raw)
			if r.is_empty(): continue
			if not out.products.is_empty():
				var previous: Dictionary = out.products.back()
				if r.day < previous.day or r.xp <= previous.xp or r.good == previous.good or r.group == previous.group: continue
			out.products.append(r)
	if out.products.size() == 2:
		var net := _receipt(value.get("network"))
		if not net.is_empty() and net.port != out.products[0].port and net.day >= out.products[1].day and net.xp > out.products[1].xp:
			out.network = net
	return out

static func st() -> Dictionary:
	if not GameState.saga.has("craft_specialty"): GameState.saga.craft_specialty = fresh()
	return GameState.saga.craft_specialty

static func enabled() -> bool:
	return GameState.career_path().experienced.get("engineering_crafting") == true

static func produced(eligible_before: bool, recipe: String, output: String, batch: int, before_output: int, before_count: int, overflow: int) -> bool:
	if not eligible_before or not enabled() or overflow != 0 or batch <= 0 or batch > 5 or before_output < 0 or before_count < 0: return false
	var r := GameState.Life.shop_recipe(recipe)
	if r.is_empty() or str(r.output) != output or not GameState.discovered.has(str(r.cardId)): return false
	if str(GameState.Life.shop().get("stage","")) != "licensed" or not GameState.Life.shop_here() or not GameState.Life.shop_knows(recipe): return false
	if int(GameState.cargo.get(output,0)) != before_output + batch or GameState.Life.count("craft",output) != before_count + batch: return false
	var s := st()
	var row := _receipt({"recipe":recipe,"good":output,"group":str(r.group),"port":GameState.port_id,"day":GameState.day,"quantity":batch,"before":before_count,"after":GameState.Life.count("craft",output),"xp":int(GameState.Life.shop().get("xp",0))})
	if row.is_empty(): return false
	var count: int = s.products.size()
	if count < 2:
		var entry: Dictionary = GameState.career_path().craft_trial.get("result",{})
		if output == str(entry.get("good","")): return false
		if count == 1:
			var first: Dictionary = s.products[0]
			if output == first.good or row.group == first.group or row.xp <= first.xp: return false
		s.products.append(row)
		return true
	if s.network.is_empty() and row.port != s.products[0].port and row.xp > s.products[1].xp:
		s.network = row
		return true
	return false
