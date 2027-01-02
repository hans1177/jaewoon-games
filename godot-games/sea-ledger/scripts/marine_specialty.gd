extends RefCounted
## Marine career specialization is evidence from the existing catch, observation,
## scholar report and joint paper systems. No XP, currency or access invented.
const Fish = preload("res://scripts/fish_knowledge.gd")
const REQUIRED := 3

static func field_cards(reported_only := true) -> Array:
	var out: Array = []
	for cid in Fish.FISH_CARD.values():
		var id := str(cid)
		if GameState.discovered.get(id) != true or (reported_only and GameState.reported.get(id) != true): continue
		if str(GameState.Knowledge.node(id).get("disc", "")) != "zoology": continue
		var o: Variant = GameState.card_origins.get(id)
		if not o is Dictionary or not o.get("method") in ["fishery", "fish_observation"]: continue
		var d: Variant = o.get("day")
		if not (d is int or d is float) or not is_finite(float(d)) or floor(float(d)) != float(d) or d < 0 or d > GameState.day: continue
		var p := str(o.get("portId", ""))
		if not GameState.data.get("Ports", {}).has(p): continue
		var coast: Dictionary = GameState.Life.data().ports.get(p, {})
		if not (coast.get("kinds", []) as Array).any(func(k): return Fish.card_for(str(k), coast) == id): continue
		out.append(id)
	out.sort()
	return out

static func paper_receipt() -> Dictionary:
	var s := GameState.Academy.st()
	var r: Variant = s.get("marine_specialty")
	if not r is Dictionary: return {}
	var index: Variant = r.get("index")
	var after: Variant = r.get("points")
	var before: Variant = r.get("before")
	var day: Variant = r.get("day")
	for x in [index, after, before, day]:
		if not (x is int or x is float) or not is_finite(float(x)) or floor(float(x)) != float(x) or x < 0: return {}
	if index >= s.papers.size() or day > GameState.day or after < int(GameState.Academy.STEPS[0]) or after <= before: return {}
	var pid := str(r.get("port", ""))
	if not GameState.data.get("Ports", {}).has(pid) or s.papers[int(index)] != [int(day), pid, "zoology"]: return {}
	if GameState.Academy.points(pid, "zoology") < int(after): return {}
	var cards: Variant = r.get("cards")
	var known := field_cards()
	if not cards is Array or cards.size() < REQUIRED or cards.size() > known.size(): return {}
	var used := {}
	for id in cards:
		if not known.has(id) or used.has(id) or int(GameState.card_origins[id].day) > int(day): return {}
		used[id] = true
	return r

## Called inside the original Academy.present successful settlement. A historic
## publication from before field specialization cannot be backdated as a new one.
static func record_paper(pid: String, disc: String, before: int, prior_papers: int, technology: Dictionary) -> bool:
	if disc != "zoology" or not GameState.Race.live or not paper_receipt().is_empty(): return false
	var cards := field_cards()
	if cards.size() < REQUIRED: return false
	var s := GameState.Academy.st()
	var after := GameState.Academy.points(pid, disc)
	if s.papers.size() != prior_papers + 1 or s.papers.back() != [GameState.day, pid, disc] or after < int(GameState.Academy.STEPS[0]) or after <= before: return false
	s["marine_specialty"] = {"index": prior_papers, "day": GameState.day, "port": pid, "before": before, "points": after, "cards": cards, "technology": technology}
	return true

static func report_milestones(before: int) -> Array:
	var out: Array = []
	var after := field_cards().size()
	if before < 1 and after >= 1: out.append(["MARINE_MILESTONE_BASIC", {}])
	if before < REQUIRED and after >= REQUIRED: out.append(["MARINE_MILESTONE_SPECIALIST", {}])
	return out

static func paper_technology(r: Dictionary) -> Dictionary:
	var t: Variant = r.get("technology")
	if not t is Dictionary: return {}
	var id := str(t.get("id", ""))
	var nid := GameState.Race.nation_of(str(r.get("port", "")))
	if nid == "" or not t.get("kind") in ["known", "seed"]: return {}
	var tech: Dictionary = GameState.Race.tech(id)
	if tech.is_empty() or not (tech.needs as Array).any(func(d): return GameState.Academy.under("zoology", str(d))): return {}
	if GameState.Race.knows(nid, id): return {"id": id, "kind": "known"}
	if (GameState.Race.st().seed.get(nid, {}) as Dictionary).has(id): return {"id": id, "kind": "seed"}
	return {}

static func nearby_academy() -> String:
	var best := ""
	var distance := INF
	var origin := GameState.port(GameState.port_id)
	for p in GameState.Knowledge.data().get("scholar", {}):
		var pid := str(p)
		if not GameState.Saga.is_open(pid, GameState.year()) or not GameState.has_scholar(pid): continue
		if not GameState.Academy.scholars(pid).any(func(s): return (s.disc as Array).has("zoology")): continue
		var q := GameState.port(pid)
		if q.is_empty(): continue
		var km: float = Voyage.distance_km(float(origin.get("lat", 0)), float(origin.get("lon", 0)), float(q.get("lat", 0)), float(q.get("lon", 0)))
		if km < distance:
			distance = km
			best = pid
	return best

static func task() -> Dictionary:
	var cards := field_cards()
	var pending := field_cards(false).filter(func(id): return not cards.has(id))
	var receipt := paper_receipt()
	var action := "fish"
	var hint := "find"
	var port := ""
	if cards.size() >= REQUIRED:
		if not receipt.is_empty():
			return {"cards": cards, "pending": pending, "paper": receipt, "phase": "complete", "action": "tree", "hint": "complete", "port": ""}
		if not GameState.Race.live:
			action = "tree"
			hint = "prologue"
		elif GameState.Academy.scholars(GameState.port_id).any(func(s): return (s.disc as Array).has("zoology")):
			action = "academy"
			hint = "academy" if GameState.Academy.block(GameState.port_id, "zoology").is_empty() else "wait"
		else:
			action = ""
			hint = "other_academy"
			port = nearby_academy()
	elif pending.any(func(id): return GameState.Knowledge.status(GameState.reported, GameState.discovered, str(id)) == "ready"):
		port = GameState._research_scholar_port()
		action = "report" if GameState.has_scholar(GameState.port_id) else ""
		hint = "report" if action == "report" else "other_report"
	elif not pending.is_empty():
		action = "tree"
		hint = "prerequisite"
	return {"cards": cards, "pending": pending, "paper": receipt, "phase": "basic" if cards.is_empty() else ("specialist" if cards.size() < REQUIRED else "advanced"), "action": action, "hint": hint, "port": port}
