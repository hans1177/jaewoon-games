extends RefCounted
## Optional non-catch record from one watched actual live school, settled with the existing session.
## No extra fish, cargo, catches, daily uses, tech unlocks or new card IDs.
const FishKnowledge = preload("res://scripts/fish_knowledge.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const WATCH := 1.2

static func valid_session(run: Dictionary, day: int, elapsed: float) -> bool:
	if run.get("lesson", false) or day != GameState.day or str(run.get("port", "")) != GameState.port_id: return false
	if not is_finite(elapsed) or elapsed < 0.0 or elapsed > float(run.get("duration", 0.0)) + 0.05: return false
	var coast: Dictionary = GameState.Life.here()
	return run.get("kinds") == coast.get("kinds") and run.get("sea") == coast.get("sea") and run.get("schools") == GameState.Life.schools(int(run.get("seed", 0)))

static func valid_school(run: Dictionary, school: Dictionary) -> bool:
	var i := int(school.get("i", -1))
	var kinds: Array = run.get("kinds", [])
	var schools: Array = run.get("schools", [])
	return not kinds.is_empty() and i >= 0 and i < schools.size() and school.get("live", false) == true and school.get("done", false) != true and int(school.get("n", -1)) == int(schools[i]) and str(school.get("kind", "")) == str(kinds[i % kinds.size()])

## Actual camera-projected school marker; no port roster or invisible/offscreen nodes count.
static func marker_point(node: Variant, cam: Camera3D, view_size: Vector2, viewport_size: Vector2) -> Variant:
	if not is_instance_valid(node) or not node is MeshInstance3D: return null
	var m: MeshInstance3D = node
	if m.mesh == null or not m.is_visible_in_tree() or m.transparency >= 0.65 or not cam.is_position_in_frustum(m.global_position): return null
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0: return null
	var q := cam.unproject_position(m.global_position) * view_size / viewport_size
	return q if Rect2(Vector2.ZERO, view_size).grow(-8).has_point(q) else null

static func pick(run: Dictionary, schools: Array, cam: Camera3D, at: Vector2, view_size: Vector2, viewport_size: Vector2) -> Dictionary:
	var best := {}
	var radius := clampf(view_size.x * 0.05, 28.0, 62.0)
	for school in schools:
		if not valid_school(run, school): continue
		for f in school.get("fish", []):
			if not f is Array or f.is_empty(): continue
			var q: Variant = marker_point(f[0], cam, view_size, viewport_size)
			if q == null: continue
			var dist: float = at.distance_to(q)
			if dist < radius:
				radius = dist
				best = {"i": school.i, "marker": f[0]}
	return best

static func settle(run: Dictionary, observed: Array, day: int, elapsed: float) -> Dictionary:
	if not is_finite(elapsed) or not valid_session(run, day, minf(elapsed, float(run.get("duration", 0.0)))) or run.get("fish_observation_settled", false): return {}
	run["fish_observation_settled"] = true
	var fresh: Array = []
	var pending: Array = []
	var msgs: Array = []
	var seen := {}
	var coast: Dictionary = GameState.Life.here()
	var kinds: Array = run.kinds
	for rec in observed:
		if not rec is Dictionary or kinds.is_empty(): continue
		var i := int(rec.get("i", -1))
		var watch := float(rec.get("watch", 0.0))
		var at := float(rec.get("elapsed", -1.0))
		if i < 0 or i >= run.schools.size() or seen.has(i) or not is_finite(watch) or not is_finite(at): continue
		if watch < WATCH or watch > 2.0 or at < watch or at > minf(elapsed, float(run.duration)) + 0.05: continue
		var kind := str(kinds[i % kinds.size()])
		if str(rec.get("kind", "")) != kind or str(rec.get("port", "")) != str(run.port) or int(rec.get("day", -1)) != day: continue
		var id := FishKnowledge.card_for(kind, coast)
		if id == "" or str(rec.get("model", "")) != id + "_original": continue
		seen[i] = true
		if Knowledge.node(id).is_empty() or not GameState.card_block(id).is_empty(): continue
		if GameState.grant_card(id, "fish_observation", msgs): fresh.append(id)
		if GameState.discovered.has(id) and GameState.reported.get(id) != true and not pending.has(id): pending.append(id)
	# The existing fish_finish saves the result once; no persistent new field.
	return {"fresh": fresh, "pending": pending, "msgs": msgs, "observed": true} if not pending.is_empty() else {}

static func combine(catch_study: Dictionary, observed: Dictionary) -> Dictionary:
	if observed.is_empty(): return catch_study
	var out := catch_study.duplicate(true)
	for key in ["fresh", "pending", "msgs"]:
		if not out.has(key): out[key] = []
		for value in observed.get(key, []):
			if not out[key].has(value): out[key].append(value)
	out["observed"] = true
	return out
