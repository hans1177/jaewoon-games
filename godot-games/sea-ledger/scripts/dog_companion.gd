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

## Skill cue is rendered only by callers after an actual accepted event.
## No world particle nodes or new gameplay query; small angular trail follows ground projection.
static func draw_scent_cue(hud: Control, cam: Camera3D, vp_size: Vector2, at: Vector3, dir: Vector2, ground: Callable, remain: float, role: String, low: bool, reduced: bool) -> int:
	if remain <= 0.0 or dir.length_squared() < 0.01 or vp_size.x <= 0 or vp_size.y <= 0 or not ground.is_valid(): return 0
	var a := clampf(remain * 1.4, 0.0, 1.0) * 0.82
	if not reduced: a *= 0.88 + 0.12 * sin(remain * 6.0)
	var warm := Color(0.96, 0.80, 0.48, a)
	if role == "BIRD": warm = Color(0.65, 0.90, 0.76, a)
	var n := 2 if low else 3
	var count := 0
	var side := Vector2(-dir.y, dir.x)
	var fit := hud.size / vp_size
	for i in n:
		var c := Vector2(at.x, at.z) + dir * (0.82 + float(i) * 0.52)
		var p2 := [c - dir * 0.11 + side * 0.12, c + dir * 0.10, c - dir * 0.11 - side * 0.12]
		var points := PackedVector2Array()
		for q: Vector2 in p2:
			var world := Vector3(q.x, float(ground.call(q.x, q.y)) + 0.07, q.y)
			if cam.is_position_behind(world): break
			points.append(cam.unproject_position(world) * fit)
		if points.size() != 3: continue
		# Only show nearby visible cues; the message already covers off-camera direction.
		if not Rect2(Vector2.ZERO, hud.size).grow(-8).has_point(points[1]): continue
		hud.draw_polyline(points, Color(0.12,0.08,0.03,a*0.8), 3.5 if low else 4.5, true)
		hud.draw_polyline(points, warm, 1.5 if low else 2.0, true)
		count += 1
	return count

## A compact bronze shield beside the existing portrait after the actual boss warning.
## Nothing flashes or circles the battlefield; reduced motion leaves it steady.
static func draw_alert_cue(hud: Control, port_rect: Rect2, remain: float, reduced: bool) -> void:
	if remain <= 0.0: return
	var a := clampf(remain * 2.0, 0.0, 1.0)
	if not reduced: a *= 0.92 + 0.08 * sin(remain * 6.0)
	var s := clampf(port_rect.size.x * 0.38, 15.0, 24.0)
	var p := port_rect.position + Vector2(port_rect.size.x - s * 0.54, s * 0.54)
	var path := PackedVector2Array([p + Vector2(-s*0.43,-s*0.30),p + Vector2(s*0.43,-s*0.30),p + Vector2(s*0.34,s*0.18),p + Vector2(0,s*0.48),p + Vector2(-s*0.34,s*0.18)])
	hud.draw_colored_polygon(path, Color(0.28,0.15,0.07,a))
	path.append(path[0])
	hud.draw_polyline(path, Color(1.0,0.78,0.39,a), 1.8, true)
	hud.draw_line(p + Vector2(0,-s*0.21), p + Vector2(0,s*0.12), Color(1.0,0.92,0.66,a), 2.0, true)
	hud.draw_rect(Rect2(p + Vector2(-1.2,s*0.20), Vector2(2.4,2.4)), Color(1.0,0.92,0.66,a))
