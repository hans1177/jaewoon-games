extends RefCounted
## Hunting flight only: exact existing live models, never asset-review HOLD resources.
const IDS := ["pheasant", "quail", "duck", "wildduck", "goose", "guineafowl", "peafowl", "turkey",
	"pigeon", "pelican", "flamingo", "cflamingo", "seaeagle", "macaw", "toucan"]
const CLIPS := ["fly_flap", "flyflap"]
static var _live_clip: Dictionary = {}

static func clip_name(names: PackedStringArray) -> String:
	for wanted in CLIPS:
		for n in names:
			if n.to_lower().ends_with(wanted): return n
	return ""

## Read the imported AnimationLibrary without making temporary scene/mesh instances.
static func scene_flight_clip(scene: PackedScene) -> String:
	if scene == null: return ""
	var s := scene.get_state()
	for i in s.get_node_count():
		if s.get_node_type(i) != &"AnimationPlayer": continue
		for j in s.get_node_property_count(i):
			if s.get_node_property_name(i, j) != &"libraries": continue
			var libraries: Variant = s.get_node_property_value(i, j)
			if not libraries is Dictionary: continue
			for k in libraries:
				var lib := libraries[k] as AnimationLibrary
				if lib == null: continue
				var clip := clip_name(lib.get_animation_list())
				if not clip.is_empty(): return (str(k) + "/" if not str(k).is_empty() else "") + clip
	return ""

static func has_live_flight(id: String) -> bool:
	if not IDS.has(id): return false
	if _live_clip.has(id): return bool(_live_clip[id])
	var path := "res://assets/animals/%s.glb" % id
	var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
	var ok := not scene_flight_clip(scene).is_empty()
	_live_clip[id] = ok
	return ok

## Preserve rare encounters and count; move an existing common bird into view
## or reserve one common slot only if a flight-capable regional model is available.
static func first_wave(rolled: Array, flying_common: Array, rare_slot: int, seed_n: int) -> Array:
	var out := rolled.duplicate()
	if out.is_empty() or flying_common.is_empty(): return out
	for i in mini(3, out.size()):
		if flying_common.has(out[i]): return out
	var slot := 1 if out.size() > 1 and rare_slot != 1 else 0
	if slot == rare_slot: return out
	for j in range(3, out.size()):
		if j == rare_slot or not flying_common.has(out[j]): continue
		var old: Variant = out[slot]
		out[slot] = out[j]
		out[j] = old
		return out
	out[slot] = flying_common[posmod(seed_n, flying_common.size())]
	return out

## A visible crossing in front of the player before the normal escape.
## Lower short-flight ground birds, higher coastal birds/raptors.
static func cruise(id: String, player: Vector2, yaw: float, index: int, distance: float) -> Dictionary:
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(cos(yaw), -sin(yaw))
	var sign_x := -1.0 if index % 2 == 0 else 1.0
	var low := id in ["pheasant", "quail", "guineafowl", "peafowl", "turkey"]
	var loft := 1.8 if low else (4.8 if id in ["seaeagle", "macaw", "toucan"] else 3.0)
	var p := player + forward * distance + side * sign_x * minf(5.0, distance * 0.28)
	var direction := side * -sign_x + forward * 0.12
	return {"point": p, "direction": atan2(direction.x, direction.y), "height": loft,
		"duration": 3.6 if low else 5.0, "speed": 4.2 if low else 5.5}

static func altitude(base: float, t: float, phase: float) -> float:
	return maxf(1.0, base + sin(t * 2.0 + phase) * 0.20)
