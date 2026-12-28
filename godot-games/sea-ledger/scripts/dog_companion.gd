extends RefCounted
## Godot-only companion training. Canonical kinds in companions.json determine availability,
## not visual geometry or historic certainty. Existing rescued dog stays itself.
static var _rows := {}
const PROFILES := {
	"hound": ["TRACK", 8.0, 9.0], "mastiff": ["GUARD", 8.0, 8.0],
	"greyhound": ["SIGHT", 8.0, 9.0], "bloodhound": ["TRACK", 7.0, 9.0],
	"pointer": ["POINT", 8.0, 9.0], "spaniel": ["BIRD", 8.0, 9.0],
	"saluki": ["SIGHT", 8.0, 9.0], "borzoi": ["SIGHT", 8.0, 9.0],
	"jindo": ["TRACK", 8.0, 8.5], "akita": ["GUARD", 8.0, 8.5]
}
static func rows() -> Dictionary:
	if _rows.is_empty():
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/companions.json"))
		if info is Dictionary:
			for row in info.get("kinds", []):
				if row.get("group") == "dog" and PROFILES.has(str(row.id)): _rows[str(row.id)] = row
	return _rows

static func profile(pet: Dictionary) -> Array:
	var id := str(pet.get("breed", pet.get("training", "")))
	return PROFILES.get(id, ["", 8.0, 9.0])

static func eligible(id: String, region: String, kennel: int, hunts: int) -> bool:
	if id == "": return true
	var r: Dictionary = rows().get(id, {})
	return not r.is_empty() and kennel >= int(r.get("kennel", 1)) and hunts >= int(r.get("hunt", 0)) and (not r.has("region") or r.region.has(region))

static func context(pid: String) -> Dictionary:
	var kennel := int(GameState.saga.get("homes", {}).get(pid, {}).get("facilities", {}).get("kennel", 0))
	var hunts := 0
	for n in GameState.saga.get("hunted", {}).values(): hunts += maxi(0, int(n))
	return {"region": GameState.port_region(pid), "kennel": kennel, "hunts": hunts}

static func options(pid: String) -> Array:
	var c := context(pid)
	var out := [""]
	for id in rows():
		if eligible(id, c.region, c.kennel, c.hunts): out.append(id)
	return out

static func next_unlock(pid: String) -> Dictionary:
	var c := context(pid)
	var answer := {}
	var best := 9999
	for id in rows():
		var r: Dictionary = rows()[id]
		if r.has("region") and not r.region.has(c.region): continue
		if eligible(id, c.region, c.kennel, c.hunts): continue
		var gap := maxi(0, int(r.kennel) - int(c.kennel)) * 10 + maxi(0, int(r.hunt) - int(c.hunts))
		if gap < best:
			best = gap
			answer = r
	return answer

static func label(id: String) -> String:
	return L.t("DOG_NAME_" + id.to_upper()) if PROFILES.has(id) else L.t("DOG_GENERAL")

static func select_training(pid: String, id: String) -> bool:
	var pet: Dictionary = GameState.saga.get("pet", {})
	if pet.is_empty() or not str(pet.get("breed", "")).is_empty() or pid != GameState.port_id or not options(pid).has(id): return false
	if id == "": pet.erase("training")
	else: pet["training"] = id
	GameState.save_game()
	return true

## Existing hint only, with species-specific prioritization (no extra prey or damage).
static func hint_score(role: String, distance: float, bird: bool) -> float:
	if role == "BIRD" and bird: return distance * 0.5
	return distance

## Native dog clips and body actions; caller controls movement, rules and cooldown.
static func signal_motion(b: Node3D, role: String) -> void:
	b.body.mood = "calm"
	b.body.act_n = ""
	match role:
		"POINT":
			b.play("guard", 0.30)
			b.body.act("point")
		"SIGHT", "GUARD":
			b.play("guard", 0.28)
			b.body.act("scan")
		_:
			b.play("sniff", 0.28)

static func affection(b: Node3D) -> void:
	b.body.mood = "happy"
	b.body.act_n = ""
	b.play("idle", 0.36)
	b.body.act("nuzzle")

static func rest_motion(b: Node3D, beat: int) -> void:
	if b.busy() or b.body.act_n != "": return
	match beat % 4:
		0: b.play("sit", 0.36)
		1:
			b.play("idle", 0.36)
			b.body.act("stretch")
		2: b.play("lie", 0.45)
		3:
			b.play("idle", 0.36)
			b.body.act("groom")
