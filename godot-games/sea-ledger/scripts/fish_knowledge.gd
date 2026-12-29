extends RefCounted
## Existing fishing school identity → existing zoology card. No new species, prices, conditions or technology unlocks.
const Knowledge = preload("res://scripts/knowledge.gd")
const Explore = preload("res://scripts/explore.gd")
const FISH_CARD := {"대구": "zoo_cod", "청어": "zoo_herring", "고등어": "zoo_mackerel", "연어": "zoo_salmon", "참치": "zoo_tuna", "만새기": "zoo_mahi"}

# Do not call a Pacific/other fish an Atlantic cod/salmon or a North Sea herring.
# The generic tuna card describes Mediterranean fishing; tropical rosters use the generic mahi card instead.
static func card_for(kind: String, coast: Dictionary) -> String:
	if not (coast.get("kinds", []) as Array).has(kind): return ""
	var sea := str(coast.get("sea", ""))
	var culture := str(coast.get("culture", ""))
	if kind in ["대구", "청어", "연어"] and not (culture in ["north_sea", "atlantic_europe"] and sea in ["북대서양 어장", "발트·북해 어장"]): return ""
	if kind == "참치" and sea != "지중해 연안": return ""
	if kind == "만새기" and sea not in ["열대 바다", "인도양 산호초"]: return ""
	return str(FISH_CARD.get(kind, ""))

## Accepted school order is the same as cargo settlement. Never infer from visual fallback mesh or a shop purchase.
static func landed_cards(accepted: Array, loaded: int, kinds: Array, coast: Dictionary) -> Array:
	var ids: Array = []
	if kinds.is_empty(): return ids
	for h in accepted:
		if loaded <= 0: break
		var kept := mini(loaded, int(h.count))
		loaded -= kept
		if kept <= 0 or h.get("eligible", false) != true: continue
		var id := card_for(str(kinds[int(h.i) % kinds.size()]), coast)
		if id != "" and not ids.has(id): ids.append(id)
	return ids

## Use the existing canonical card grant exactly once. Its original reward remains separate from catch goods.
static func register(accepted: Array, loaded: int, kinds: Array, coast: Dictionary) -> Dictionary:
	var fresh: Array = []
	var pending: Array = []
	var msgs: Array = []
	for id in landed_cards(accepted, loaded, kinds, coast):
		if Knowledge.node(id).is_empty() or not GameState.card_block(id).is_empty(): continue
		if GameState.grant_card(id, "fishery", msgs): fresh.append(id)
		if GameState.discovered.has(id) and GameState.reported.get(id) != true: pending.append(id)
	return {"fresh": fresh, "pending": pending, "msgs": msgs}

# Explain real tree prerequisites; do not grant field access or switch on national research.
static func tech_goal() -> String:
	var tech: Dictionary = GameState.Race.tech("fishing")
	if tech.is_empty(): return ""
	var names: Array = (tech.get("needs", []) as Array).map(func(d): return GameState.Academy.disc_name(str(d)))
	var line := L.t("FS_TECH_GOAL", {"tech": GameState.Race.tech_name("fishing"), "need": ", ".join(names)})
	var follow: Dictionary = GameState.Race.tech("diving")
	if not follow.is_empty():
		var fields: Array = (follow.get("needs", []) as Array).map(func(d): return GameState.Academy.disc_name(str(d)))
		var after: Array = (follow.get("after", []) as Array).map(func(t): return GameState.Race.tech_name(str(t)))
		line += "\n" + L.t("FS_TECH_NEXT", {"tech": GameState.Race.tech_name("diving"), "need": ", ".join(fields), "after": ", ".join(after)})
	return line

static func guide(pending: Array, observed := false) -> Dictionary:
	if pending.is_empty(): return {}
	var G = GameState
	if pending.any(func(id): return Knowledge.status(G.reported, G.discovered, str(id)) == "ready"):
		return {"hint": L.t(("FO_REPORT_LOCAL" if G.has_scholar(G.port_id) else "FO_REPORT_OTHER") if observed else ("FS_REPORT_LOCAL" if G.has_scholar(G.port_id) else "FS_REPORT_OTHER")), "action": "report" if G.has_scholar(G.port_id) else "tree"}
	var needed := "zoology"
	var ds: Array = Knowledge.data().disciplines
	var required := 0
	# Follow only closed parents until the next actual open discipline.
	for _i in ds.size():
		if Knowledge.discipline_open(G.reported, needed): break
		var at := ds.filter(func(d): return str(d.id) == needed)
		if at.is_empty() or not at[0].has("parent"): break
		required = int(at[0].get("openAt", 0))
		needed = str(at[0].parent)
	var name_: String = G.Academy.disc_name(needed)
	var have := 0
	for n in Knowledge.data().nodes:
		if str(n.disc) == needed and G.reported.get(str(n.id)) == true: have += 1
	var hint := L.t("FS_PREREQ", {"disc": name_, "have": mini(have, required), "need": required}) if required > 0 else L.t("FS_TREE")
	var choices: Array = G.study_targets(1, needed)
	if not choices.is_empty():
		var q: Dictionary = choices[0]
		hint += "\n" + L.t("KRP_FIND_AT", {"name": G.card_name(str(q.card)), "port": G.port_name(str(q.site.port)), "site": Explore.site_label(q.site)})
	return {"hint": hint, "action": "tree"}
