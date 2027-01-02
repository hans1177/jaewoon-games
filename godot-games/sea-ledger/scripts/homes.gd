extends RefCounted
## 내 집(원본 Homes.luau + Perk.BuyHome·InstallHomeFacility·ToggleHomeDecor 그대로): 집 세 채, 시설 아홉 × 세 단계, 진열품 53.
## 저장: saga.homes[항구] = {type, facilities, decor, plot}. 아버지 집은 실제 고향 의뢰의 보상으로 획득한다.
static var _d := {}
const FATHER := {"id": "father", "name": "", "price": 0, "minFame": 0, "slots": 0, "summary": ""}
const FACILITY_CAP := 6


static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/homes.json"))
	return _d


static func all() -> Dictionary:
	if not GameState.saga.get("homes") is Dictionary: GameState.saga["homes"] = {}
	return GameState.saga.homes


static func here(pid: String) -> Dictionary:   # 없으면 {}
	var h: Variant = all().get(pid, {})
	return h if h is Dictionary else {}


## Legacy saves may contain a previously purchased/decorated home. Keep them.
## An empty father placeholder created by the old lazy getter is not ownership
## in a new debt story; it remains intact until the canonical reward is claimed.
static func owned(pid: String) -> bool:
	var h := here(pid)
	if h.is_empty() or type(str(h.get("type", ""))).is_empty(): return false
	if str(h.type) != "father": return true
	return GameState.quests_done.has("hm_noble_1") or GameState.saga.get("drama", {}).is_empty() or not h.get("facilities", {}).is_empty() or not h.get("decor", []).is_empty()


static func reclaim_family(pid: String) -> bool:
	if pid != GameState.start_port(GameState.nation_id) or not GameState.quests_done.has("hm_noble_1"): return false
	var h := here(pid)
	if h.is_empty():
		h = {"type": "father", "facilities": {}, "decor": []}
		all()[pid] = h
	# Preserve upgrades and existing decorations. Save exact stable ordinary lot.
	if not h.get("plot") is Array or h.plot.is_empty():
		h["plot"] = load("res://scripts/port_city.gd").home_plot(pid)
	return true


static func exterior_key(pid: String) -> String:
	return str(here(pid).get("type", "")) if owned(pid) else ""


static func type(id: String) -> Dictionary:
	for t in data().types: if str(t.id) == id: return t
	return FATHER if id == "father" else {}


static func label(id: String, region: String) -> String:   # 고장마다 부르는 이름
	if id == "father": return L.t("HM_FATHER")
	return str(data().culture.get(region, {}).get("names", {}).get(id, type(id).get("name", id)))


static func decor_slots(h: Dictionary) -> int: return int(data().slots.get(str(h.get("type", "")), 6))


static func field_count(field: String) -> int:
	var n := 0
	for id in GameState.discovered:
		if str(GameState.card_def(str(id)).get("field", "")) == field: n += 1
	return n


## 살 수 없는 까닭([] = 가능)
static func buy_block(pid: String, id: String) -> Array:
	var t := type(id)
	if t.is_empty(): return ["HM_NONE", {}]
	if pid == GameState.start_port(GameState.nation_id) and not owned(pid): return ["HM_NONE", {}]
	var cur := type(str(here(pid).get("type", "")))
	if not cur.is_empty() and int(cur.price) >= int(t.price): return ["HM_HAVE", {}]
	if GameState.fame < int(t.minFame): return ["HM_FAME", {"n": int(t.minFame)}]
	if GameState.coins < cost(pid, id): return ["HM_COINS", {"n": cost(pid, id)}]
	return []


static func cost(pid: String, id: String) -> int:   # 살던 집 값의 절반을 쳐 준다
	return int(type(id).price) - int(floor(float(type(str(here(pid).get("type", ""))).get("price", 0)) * 0.5))


static func buy(pid: String, id: String) -> Array:
	var why := buy_block(pid, id)
	if not why.is_empty(): return why
	var c := cost(pid, id)
	var cur := here(pid)
	GameState.coins -= c
	var replacement := cur.duplicate(true)
	replacement.merge({"type": id, "facilities": cur.get("facilities", {}), "decor": cur.get("decor", [])}, true)
	if not replacement.get("plot") is Array or replacement.plot.is_empty():
		replacement["plot"] = load("res://scripts/port_city.gd").home_plot(pid)
	all()[pid] = replacement
	GameState.save_game()
	return ["HM_BOUGHT", {"n": c}]


static func facility(id: String) -> Dictionary:
	for f in data().facilities: if str(f.id) == id: return f
	return {}


static func install_block(pid: String, id: String) -> Array:
	var h := here(pid)
	if not owned(pid): return ["HM_NONE", {}]
	var f := facility(id)
	if h.is_empty() or f.is_empty(): return ["HM_NONE", {}]
	var lv := int(h.facilities.get(id, 0))
	if lv >= 3: return ["HM_MAX", {}]
	if lv == 0 and (h.facilities as Dictionary).size() >= int(type(str(h.type)).slots): return ["HM_SLOTS", {"n": int(type(str(h.type)).slots)}]
	var need := int(f.need[lv])
	if str(f.get("field", "")) != "" and need > 0 and field_count(str(f.field)) < need: return ["HM_CARDS", {"n": need, "have": field_count(str(f.field))}]
	if GameState.coins < int(f.price) * (lv + 1): return ["HM_COINS", {"n": int(f.price) * (lv + 1)}]
	return []


static func install(pid: String, id: String) -> Array:
	var why := install_block(pid, id)
	if not why.is_empty(): return why
	var h := here(pid)
	var lv := int(h.facilities.get(id, 0))
	var c := int(facility(id).price) * (lv + 1)
	GameState.coins -= c
	h.facilities[id] = lv + 1
	GameState.save_game()
	return ["HM_BUILT", {"name": str(facility(id).tiers[lv]), "n": c}]


static func decor(id: String) -> Dictionary:
	for d in data().decor: if str(d.id) == id: return d
	return {}


static func unlocked(d: Dictionary) -> bool:   # 직접 얻은 카드·물리친 바다 괴물·마친 이야기로만 열린다
	var n: Dictionary = d.get("need", {})
	if n.has("field"): return field_count(str(n.field)) >= int(n.get("count", 1))
	if n.has("card"): return GameState.discovered.has(str(n.card))
	if n.has("boss"): return int((GameState.saga.get("legends", {}).get(str(n.boss), {}) as Dictionary).get("defeated", 0)) >= 1
	if n.has("quest"): return GameState.quests_done.get(str(n.quest), false) == true
	return false


static func toggle(pid: String, id: String) -> Array:
	var h := here(pid)
	if not owned(pid): return ["HM_NONE", {}]
	var d := decor(id)
	if h.is_empty() or d.is_empty(): return ["HM_NONE", {}]
	if (h.decor as Array).has(id):
		h.decor.erase(id)
		GameState.save_game()
		return ["HM_OFF", {"name": str(d.name)}]
	if not unlocked(d): return ["HM_LOCKED", {}]
	if (h.decor as Array).size() >= decor_slots(h): return ["HM_FULL", {"n": decor_slots(h)}]
	h.decor.append(id)
	GameState.save_game()
	return ["HM_ON", {"name": str(d.name)}]


static func full_sets(h: Dictionary) -> Array:   # 다 모은 한 벌의 이름
	var o: Array = []
	for s in data().sets:
		var l: Array = data().decor.filter(func(d): return str(d.set) == str(s))
		if not l.is_empty() and l.all(func(d): return (h.get("decor", []) as Array).has(str(d.id))): o.append(str(data().sets[s]))
	return o


## 시설 효과(원본 FacilityPerk): 모든 집의 단계를 더하되 시설마다 여섯 단계까지
static func perk(key: String, field := "", fields_key := "") -> float:
	if not GameState.saga.get("homes") is Dictionary: return 0.0
	var lv := {}
	for p in GameState.saga.homes:
		for f in GameState.saga.homes[p].get("facilities", {}): lv[f] = mini(FACILITY_CAP, int(lv.get(f, 0)) + int(GameState.saga.homes[p].facilities[f]))
	var t := 0.0
	for f in lv:
		var q: Dictionary = data().perk.get(f, {})
		if q.get(key) == null or (field != "" and not (q.get(fields_key) is Array and q[fields_key].has(field))): continue
		t += float(q[key]) * lv[f]
	return t
