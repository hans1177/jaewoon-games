extends RefCounted
## Godot-only personal equipment. Maritime gear values/slots/awards come from the original Gear/Quests.
## Weapon shop prices are NEW fictional economy values, never changes to existing combat rules.
const SLOTS := 3
# Independent left hand. Reserve remains a separate weapon-swap slot.
const ONE_HAND := ["rapier", "cutlass", "hwando", "dao", "shamshir", "talwar", "dagger", "axe", "mace"]
const WEAPON_PRICES := {
	"dagger":100, "rapier":160, "cutlass":160, "hwando":160, "katana":160, "dao":160, "shamshir":160, "talwar":160,
	"staff":100, "spear":140, "axe":180, "mace":180, "doubleaxe":220, "warhammer":220, "shield":100,
	"english_longbow":160, "ottoman_composite":160, "chinese_recurve":160, "korean_gakgung":160, "japanese_yumi":160,
	"crossbow":260, "matchlock_musket":400, "wheellock_pistol":420, "tanegashima":400, "ottoman_kubur":420, "flintlock_musket":400, "flintlock_pistol":420}
static var _catalog: Dictionary = {}
static var _by_id: Dictionary = {}

static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var f := FileAccess.open("res://data/personal_gear.json", FileAccess.READ)
		var value: Variant = JSON.parse_string(f.get_as_text()) if f else {}
		if value is Dictionary:
			_catalog = value
			for g in value.get("items", []):
				_by_id[str(g.id)] = g
	return _catalog

static func gear_def(id: String) -> Dictionary:
	catalog()
	return _by_id.get(id, {})

static func gear_name(id: String) -> String:
	return L.t("EQ_G_" + id.to_upper())

static func weapon_name(id: String) -> String:
	return L.t("EQ_SHIELD") if id == "shield" else L.t("HR_W_" + id.to_upper()) if id != "" else L.t("HR_HAT_NONE")

static func weapon_valid(id: String, year_: int) -> bool:
	if not WEAPON_PRICES.has(id): return false
	if id == "shield": return ResourceLoader.exists("res://assets/people/arm_shield.glb")
	var h = load("res://scripts/human.gd")
	if not h.ARMS.has(id) or int(h.ARMS[id][4]) > year_: return false
	for part in h.ARMS[id].slice(0, 3):
		if str(part) != "" and not ResourceLoader.exists("res://assets/people/arm_%s.glb" % part): return false
	return true

static func ranged(id: String) -> bool:
	return id not in ["", "shield"] and bool(load("res://scripts/land_rules.gd").weapon(id)[1])

static func offhand_item(id: String) -> bool:
	return id == "shield" or ONE_HAND.has(id)

static func offhand_compatible(active: String, item: String) -> bool:
	return ONE_HAND.has(active) and offhand_item(item) and active != item

## Exact prior combat fallbacks plus authored origin visuals. Fist cannot attack in the current Godot rig;
## preserve its existing sword fallback rather than leave clergy stranded.
static func initial_pair(saga: Dictionary, nation: String, year_: int, include_legacy_look: bool) -> Array:
	var h = load("res://scripts/human.gd")
	var origin = load("res://scripts/origin.gd")
	var sword: String = h.NATION_SWORD.get(nation, "rapier")
	var far_arm: String = h.NATION_BOW.get(nation, "crossbow")
	var pair: Array = origin.gear(str(saga.get("origin", "")), year_)
	var active := sword
	var look: Dictionary = saga.get("look", {}) if include_legacy_look and saga.get("look") is Dictionary else {}
	var primary := ""
	var secondary := ""
	if not pair.is_empty():
		primary = origin.visual(str(pair[0]), nation, year_)
		secondary = origin.visual(str(pair[1]), nation, year_)
		if look.is_empty() and weapon_valid(primary, year_): active = primary
	if not look.is_empty() and str(look.get("arms", "")) != "shield" and weapon_valid(str(look.get("arms", "")), year_):
		active = str(look.arms)
	var reserve := sword if ranged(active) else far_arm
	if not pair.is_empty():
		var candidate := primary if secondary == active else secondary
		if candidate != active and weapon_valid(candidate, year_): reserve = candidate
	if not weapon_valid(active, year_):
		active = ""
		for id0 in WEAPON_PRICES:
			if str(id0) != "shield" and weapon_valid(str(id0), year_): active = str(id0); break
	if active == reserve or not weapon_valid(reserve, year_): reserve = ""
	return [active, reserve]

static func _new_record() -> Dictionary:
	return {"v":1, "gear_owned":[], "gear_equipped":[], "weapons":[], "primary":"", "reserve":"", "offhand":"", "offhand_configured":false, "crew":{}, "receipts":[]}

static func _list(raw: Variant) -> Array:
	return raw if raw is Array else []

static func _role(id: String) -> String:
	var c: Dictionary = GameState.Saga.comp(id)
	return str(load("res://scripts/land_rules.gd").category(str(c.get("role", ""))))

static func _compatible_crew(id: String, arm: String) -> bool:
	return arm != "shield" and ranged(arm) == (_role(id) == "gunner")

## Restore only known IDs, unique ownership and unique equipped weapon slots.
## For old saves, retain the previous actual combat loadout, not every wardrobe preview.
## Genuine story relic entitlement is recovered only from the exact completed quest.
static func restore(raw: Variant, saga: Dictionary, nation: String, year_: int, done: Dictionary) -> Dictionary:
	var out := _new_record()
	var old: Dictionary = raw if raw is Dictionary else {}
	var legacy: bool = old.get("v") != 1
	var rewards: Dictionary = catalog().get("storyAwards", {})
	var earned: Array = []
	for qid in rewards:
		if done.get(qid) == true: earned.append(str(rewards[qid]))
	if not legacy:
		for p in _list(old.get("gear_owned")):
			if not p is String: continue
			var g := gear_def(p)
			if not g.is_empty() and (not bool(g.rewardOnly) or earned.has(p)) and not out.gear_owned.has(p):
				out.gear_owned.append(p)
		for p in _list(old.get("gear_equipped")):
			if p is String and out.gear_owned.has(p) and not out.gear_equipped.has(p) and out.gear_equipped.size() < SLOTS:
				out.gear_equipped.append(p)
		for w in _list(old.get("weapons")):
			if w is String and WEAPON_PRICES.has(w) and not out.weapons.has(w): out.weapons.append(w)
		for slot in ["primary", "reserve"]:
			var w: Variant = old.get(slot)
			if w is String and w != "shield" and out.weapons.has(w) and weapon_valid(w, year_) and w != out.primary: out[slot] = w
		var seen_receipts := {}
		for receipt in _list(old.get("receipts")):
			if not receipt is Dictionary: continue
			var kind := str(receipt.get("kind", ""))
			var id0 := str(receipt.get("id", ""))
			var price := int(gear_def(id0).get("price", 0)) if kind == "gear" else int(WEAPON_PRICES.get(id0, 0)) if kind == "weapon" else 0
			var key := kind + ":" + id0
			if price <= 0 or seen_receipts.has(key) or (kind=="gear" and not out.gear_owned.has(id0)) or (kind=="weapon" and not out.weapons.has(id0)): continue
			var amount: Variant = receipt.get("coins")
			var day_: Variant = receipt.get("day")
			if not (amount is int or amount is float) or not is_finite(float(amount)) or float(amount) != floor(float(amount)) or float(amount) <= 0 or float(amount) > 100000 or not (day_ is int or day_ is float) or not is_finite(float(day_)) or float(day_) < 0 or float(day_) > 10000000: continue
			seen_receipts[key] = true
			out.receipts.append({"kind":kind,"id":id0,"coins":int(amount),"day":int(day_)})
		var previous: Variant = old.get("crew")
		if previous is Dictionary:
			for id0 in previous:
				if not id0 is String or not _list(saga.get("companions")).has(id0): continue
				var w: Variant = previous[id0]
				if w is String and out.weapons.has(w) and weapon_valid(w, year_) and w != out.primary and w != out.reserve and not out.crew.values().has(w) and _compatible_crew(id0, w):
					out.crew[id0] = w
	# Repair a missing active slot without minting shop weapons; only the original free combat baseline is recoverable.
	if out.primary == "":
		if out.reserve != "":
			out.primary = out.reserve; out.reserve = ""
		else:
			for w in out.weapons:
				if str(w) != "shield" and weapon_valid(str(w), year_) and not out.crew.values().has(w):
					out.primary = str(w)
					break
	if out.primary == "":
		var pair := initial_pair(saga, nation, year_, legacy)
		for w in pair:
			if w != "" and not out.weapons.has(w): out.weapons.append(w)
		out.primary = str(pair[0])
		out.reserve = str(pair[1])
		for id0 in out.crew.keys():
			if out.crew[id0] in [out.primary, out.reserve]: out.crew.erase(id0)
	# Existing v1 saves without the optional boolean retain authored legacy visuals.
	# A malformed/conflicting explicit item is cleared, never copied or minted.
	if not legacy and old.get("offhand_configured") == true:
		out.offhand_configured = true
		var left: Variant = old.get("offhand")
		if left is String and offhand_item(left) and out.weapons.has(left) and weapon_valid(left, year_) and left not in [out.primary, out.reserve] and not out.crew.values().has(left):
			out.offhand = left
	for id0 in earned:
		if not out.gear_owned.has(id0): _grant(out, id0)
	return out

static func initialize() -> void:
	GameState.saga["equipment"] = restore(GameState.saga.get("equipment"), GameState.saga, GameState.nation_id, GameState.year(), GameState.quests_done)

static func st() -> Dictionary:
	if not GameState.saga.get("equipment") is Dictionary or GameState.saga.equipment.get("v") != 1: initialize()
	return GameState.saga.equipment

static func _grant(s: Dictionary, id: String) -> void:
	if not s.gear_owned.has(id):
		s.gear_owned.append(id)
		if s.gear_equipped.size() < SLOTS: s.gear_equipped.append(id)

static func reward(qid: String, gear_id: String) -> Array:
	if GameState.quests_done.get(qid) != true or str(catalog().get("storyAwards", {}).get(qid, "")) != gear_id: return []
	var s := st()
	if s.gear_owned.has(gear_id): return []
	_grant(s, gear_id)
	# Existing quest payout saves once, together with coins, fame and completed ID.
	return ["EQ_RELIC_EARNED", {"name":gear_name(gear_id)}]

static func perk(key: String, field := "", fields_key := "") -> float:
	var t := 0.0
	var s: Variant = GameState.saga.get("equipment", {})
	if not s is Dictionary: return t
	for id0 in _list(s.get("gear_equipped")):
		if not _list(s.get("gear_owned")).has(id0): continue
		var p: Dictionary = gear_def(str(id0)).get("perk", {})
		if not p.has(key) or (field != "" and not (p.get(fields_key) is Array and p[fields_key].has(field))): continue
		t += float(p[key])
	return t

static func gear_purchase_block(id: String, docked: bool) -> Array:
	var g := gear_def(id)
	if g.is_empty(): return ["EQ_UNKNOWN", {}]
	if bool(g.rewardOnly): return ["EQ_REWARD_ONLY", {}]
	if GameState.year() < int(g.get("sinceYear", 0)): return ["EQ_GEAR_YEAR", {"year":int(g.sinceYear)}]
	if not docked: return ["EQ_DOCK", {}]
	if st().gear_owned.has(id): return ["EQ_OWNED", {}]
	if GameState.fame < int(g.minFame): return ["EQ_FAME", {"n":int(g.minFame)}]
	if GameState.coins < int(g.price): return ["EQ_COINS", {"n":int(g.price)}]
	return []

static func buy_gear(id: String, docked: bool) -> Array:
	var blocked := gear_purchase_block(id, docked)
	if not blocked.is_empty(): return blocked
	var g := gear_def(id)
	GameState.coins -= int(g.price)
	_grant(st(), id)
	st().receipts.append({"kind":"gear","id":id,"coins":int(g.price),"day":GameState.day})
	GameState.save_game()
	return ["EQ_BOUGHT", {"name":gear_name(id),"n":int(g.price)}]

static func toggle_gear(id: String) -> Array:
	var s := st()
	if not s.gear_owned.has(id): return ["EQ_NOT_OWNED", {}]
	if s.gear_equipped.has(id): s.gear_equipped.erase(id)
	elif s.gear_equipped.size() >= SLOTS: return ["EQ_SLOTS", {"n":SLOTS}]
	else: s.gear_equipped.append(id)
	GameState.save_game()
	return ["EQ_CHANGED", {"name":gear_name(id)}]

static func weapon_purchase_block(id: String, docked: bool) -> Array:
	if not WEAPON_PRICES.has(id): return ["EQ_UNKNOWN", {}]
	if not weapon_valid(id, GameState.year()): return ["EQ_NOT_AVAILABLE", {}]
	if not docked: return ["EQ_DOCK", {}]
	if st().weapons.has(id): return ["EQ_OWNED", {}]
	if GameState.coins < int(WEAPON_PRICES[id]): return ["EQ_COINS", {"n":int(WEAPON_PRICES[id])}]
	return []

static func buy_weapon(id: String, docked: bool) -> Array:
	var blocked := weapon_purchase_block(id, docked)
	if not blocked.is_empty(): return blocked
	GameState.coins -= int(WEAPON_PRICES[id])
	st().weapons.append(id)
	st().receipts.append({"kind":"weapon","id":id,"coins":int(WEAPON_PRICES[id]),"day":GameState.day})
	GameState.save_game()
	return ["EQ_BOUGHT", {"name":weapon_name(id),"n":int(WEAPON_PRICES[id])}]

static func assigned(id: String) -> String:
	var s := st()
	if id == "": return ""
	if s.primary == id: return "primary"
	if s.reserve == id: return "reserve"
	if str(s.get("offhand", "")) == id: return "offhand"
	for who in s.crew:
		if s.crew[who] == id: return str(who)
	return ""

static func weapon_equip_block(id: String, slot: String) -> Array:
	if not st().weapons.has(id): return ["EQ_NOT_OWNED", {}]
	if not weapon_valid(id, GameState.year()): return ["EQ_NOT_AVAILABLE", {}]
	if slot not in ["primary", "reserve", "offhand"] and not GameState.saga.companions.has(slot): return ["EQ_UNKNOWN", {}]
	if slot == "offhand":
		var s := st()
		if not offhand_item(id) or not (offhand_compatible(str(s.primary), id) or offhand_compatible(str(s.reserve), id)): return ["EQ_OFFHAND_INCOMPATIBLE", {}]
	elif id == "shield": return ["EQ_SHIELD_LEFT_ONLY", {}]
	elif slot not in ["primary", "reserve"] and not _compatible_crew(slot, id): return ["EQ_ROLE", {}]
	if assigned(id) != "" and assigned(id) != slot: return ["EQ_ASSIGNED", {}]
	if assigned(id) == slot: return ["EQ_ALREADY_SLOT", {}]
	return []

static func equip_weapon(id: String, slot: String) -> Array:
	var blocked := weapon_equip_block(id, slot)
	if not blocked.is_empty(): return blocked
	var s := st()
	if slot in ["primary", "reserve"]: s[slot] = id
	elif slot == "offhand":
		s.offhand = id
		s.offhand_configured = true
	else: s.crew[slot] = id
	GameState.save_game()
	return ["EQ_CHANGED", {"name":weapon_name(id)}]

static func unequip_weapon(slot: String) -> Array:
	var s := st()
	var id := ""
	match slot:
		"primary":
			if s.reserve == "": return ["EQ_LAST_WEAPON", {}]
			id = str(s.primary); s.primary = s.reserve; s.reserve = ""
		"reserve":
			id = str(s.reserve); s.reserve = ""
		"offhand":
			id = str(s.get("offhand", ""))
			if id == "" and s.get("offhand_configured", false): return ["EQ_NOT_OWNED", {}]
			s.offhand = ""
			s.offhand_configured = true
			GameState.save_game()
			return ["EQ_OFFHAND_CLEARED", {}]
		_:
			if not GameState.saga.companions.has(slot) or not s.crew.has(slot): return ["EQ_UNKNOWN", {}]
			id = str(s.crew[slot]); s.crew.erase(slot)
	if id == "": return ["EQ_NOT_OWNED", {}]
	GameState.save_game()
	return ["EQ_CHANGED", {"name":weapon_name(id)}]

static func battle_pair() -> Array:
	var s := st()
	return [str(s.primary),str(s.reserve)]

## Battle/controller consumer: resolve against currently selected primary or reserve,
## without copying the item or forcing a ranged/two-handed set to use it.
## "legacy" denotes old authored visuals, NOT independent shield ownership.
static func battle_offhand(active: String) -> String:
	var s := st()
	if not bool(s.get("offhand_configured", false)): return "legacy"
	var item := str(s.get("offhand", ""))
	return item if s.weapons.has(item) and offhand_compatible(active, item) and weapon_valid(item, GameState.year()) else ""

static func companion_weapon(id: String, fallback: String) -> String:
	var s := st()
	var arm := str(s.crew.get(id, ""))
	return arm if s.weapons.has(arm) and weapon_valid(arm, GameState.year()) and _compatible_crew(id, arm) else fallback

static func equipped_gear_count() -> int: return st().gear_equipped.size()

static func spent() -> int:
	var total := 0
	for r in st().receipts: total += int(r.coins)
	return total
