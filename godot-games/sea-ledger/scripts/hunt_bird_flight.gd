extends RefCounted
## Hunting flight only: exact live models or separately approved exact review activation.
## Review registration alone never opens hunting; empty manifest deliberately dormant.
const IDS := ["pheasant", "quail", "duck", "wildduck", "goose", "guineafowl", "peafowl", "turkey",
	"pigeon", "pelican", "flamingo", "cflamingo", "seaeagle", "macaw", "toucan"]
const PHASES := {"flap": ["fly_flap", "flyflap"], "takeoff": ["fly_takeoff", "flytakeoff"], "glide": ["fly_glide", "flyglide"], "land": ["fly_land", "flyland"]}
const ACTIVATIONS := "res://data/native_hunting_activations.json"
const REGISTRY := "res://data/native_knowledge_models.json"
const VISUAL_FOLDER := "res://data/native_hunting_visual/"
const VISUAL_SCHEMA := "sea-ledger-vibe-native-visual-terminal-v1"
static var _live_clip: Dictionary = {}

static func clip_name(names: PackedStringArray, phase := "flap") -> String:
	for wanted in PHASES.get(phase, []):
		for n in names:
			if n.to_lower().ends_with(wanted): return n
	return ""

static func _sha(value: Variant) -> bool:
	var s := str(value)
	return s.length() == 64 and s.is_valid_hex_number()

static func _document(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return doc if doc is Dictionary else {}

# All existing callers share one resolver. Normal active path always wins.
# A review stays absent unless explicit owner decision and independently
# qualified exact native visual receipt are both committed.
static func model_path(id: String) -> String:
	var legacy := "res://assets/animals/%s.glb" % id
	if ResourceLoader.exists(legacy, "PackedScene"): return legacy
	if not IDS.has(id): return ""
	return _approved_path(id)

static func _approved_path(id: String) -> String:
	var approval_doc := _document(ACTIVATIONS)
	if approval_doc.get("schema") != "sea-ledger-native-hunting-activations-v1": return ""
	var entries: Variant = approval_doc.get("entries", {})
	if not entries is Dictionary: return ""
	var approval: Variant = entries.get(id, {})
	if not approval is Dictionary or approval.get("authority") != "OWNER_VISUAL_NATIVE_EXACT" or not approval.get("visual_approval") is bool or not approval.visual_approval or not approval.get("production_activation") is bool or not approval.production_activation: return ""
	if approval.get("species") != id or approval.get("route") != "hunting_only": return ""
	for k in ["candidate_sha256", "source_sha256", "registration_proof_sha256", "visual_receipt_sha256"]:
		if not _sha(approval.get(k)): return ""
	var doc := _document(REGISTRY)
	if doc.get("schema") != "sea-ledger-native-knowledge-model-registry-v1": return ""
	var models: Variant = doc.get("models", {})
	if not models is Dictionary: return ""
	var key := str(approval.get("canonical_review_id", ""))
	if key != "zoo_" + id: return ""
	var original: Variant = models.get(key, {})
	if not original is Dictionary or original.get("asset") != key + "_review" or original.get("route") != "asset_only" or original.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return ""
	if original.get("visual_approval") != false or original.get("production_activation") != false: return ""
	var slot: Variant = original.get("canonical_bird_slot", {})
	if not slot is Dictionary or slot.get("life_species") != id: return ""
	if original.get("source_sha256") != approval.source_sha256: return ""
	var asset := str(approval.get("asset", ""))
	var row: Dictionary = original
	if asset != original.asset:
		# Append-only registered revision of the same exact prior species.
		# Never any similarly named bird or arbitrary review resource.
		var revisions: Variant = doc.get("review_revisions", {})
		if not revisions is Dictionary: return ""
		var revision: Variant = revisions.get(key, {})
		if not revision is Dictionary or revision.get("status") != "REVIEW_REVISION_REGISTERED_HOLD": return ""
		var revision_route := str(revision.get("route", ""))
		if revision_route != "asset_only_revision" and not (id == "wildduck" and revision_route == "asset_only_wildduck_closed_revision"): return ""
		if revision.get("prior_candidate_sha256") != original.get("candidate_sha256") or revision.get("prior_registration_proof_sha256") != original.get("registration_proof_sha256"): return ""
		if revision.get("visual_approval") != false or revision.get("production_activation") != false: return ""
		if not asset.begins_with(key + "_review_"): return ""
		row = revision
	for k in ["asset", "candidate_sha256", "source_sha256", "registration_proof_sha256"]:
		if row.get(k) != approval.get(k): return ""
	var safe := RegEx.new()
	safe.compile("^[a-z][a-z0-9_]{1,79}$")
	if safe.search(asset) == null: return ""
	var visual_path := VISUAL_FOLDER + id + ".json"
	if not FileAccess.file_exists(visual_path) or FileAccess.get_sha256(visual_path) != approval.visual_receipt_sha256: return ""
	var visual := _document(visual_path)
	if visual.get("schema") != VISUAL_SCHEMA or visual.get("species") != id or visual.get("candidate_sha256") != approval.candidate_sha256 or visual.get("source_sha256") != approval.source_sha256: return ""
	if not visual.get("native_renderer_capture") is bool or not visual.native_renderer_capture or not visual.get("native_render_verified") is bool or not visual.native_render_verified: return ""
	# Capture is evidence, not owner approval. Any unresolved repair or
	# missing independent qualification keeps the resource out of hunting.
	if visual.get("visual_approval") != false or visual.get("production_activation") != false or visual.get("repair_reasons") != []: return ""
	var topo: Variant = visual.get("rest_topology", {})
	if not topo is Dictionary: return ""
	for k in ["welded_boundary_edges", "welded_nonmanifold_edges", "degenerate_faces", "invalid_or_missing_normals"]:
		if topo.get(k) != 0: return ""
	var path := "res://assets/vibe_review/" + asset + ".glb"
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != approval.candidate_sha256: return ""
	if not ResourceLoader.exists(path, "PackedScene"): return ""
	return path

# Use the imported authored phase only when present.
static func play_phase(ap: AnimationPlayer, phase: String, speed := 1.0, looping := true) -> float:
	if ap == null: return 0.0
	var clip := clip_name(ap.get_animation_list(), phase)
	if clip.is_empty(): return 0.0
	var anim := ap.get_animation(clip)
	anim.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	if ap.current_animation != clip: ap.play(clip, 0.15, speed)
	return anim.length / maxf(0.01, speed)

static func cruise_phase(id: String, remaining: float) -> String:
	if id in ["wildduck", "duck", "goose", "pelican", "seaeagle", "flamingo", "cflamingo"] and remaining > 0.8 and remaining < 2.1: return "glide"
	return "flap"

## Read the imported AnimationLibrary without making temporary scene/mesh instances.
static func scene_flight_clip(scene: PackedScene) -> String:
	if scene == null: return ""
	var s := scene.get_state()
	for i in s.get_node_count():
		if s.get_node_type(i) != &"AnimationPlayer": continue
		for j in s.get_node_property_count(i):
			# 고도 4.8은 기본 모음도 libraries/ 속성에 개별 저장한다.
			var key := str(s.get_node_property_name(i, j))
			if key != "libraries" and not key.begins_with("libraries/"): continue
			var libraries: Variant = s.get_node_property_value(i, j)
			if key.begins_with("libraries/"):
				libraries = {key.trim_prefix("libraries/"): libraries}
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
	var path := model_path(id)
	var scene: PackedScene = load(path) as PackedScene if not path.is_empty() else null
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

# Readable inspection silhouette from the specimen's existing flight state.
# This changes only holder orientation; no speed, body scale or hit geometry.
static func visual_tilt(current: Vector2, heading_error: float, altitude: float, vertical_rate: float, delta: float) -> Vector2:
	var airborne := smoothstep(0.15, 1.0, maxf(0.0, altitude))
	var pitch := clampf(-vertical_rate * 0.025, deg_to_rad(-8.0), deg_to_rad(8.0)) * airborne
	var bank := clampf(-heading_error * 0.45, deg_to_rad(-11.0), deg_to_rad(11.0)) * airborne
	return current.lerp(Vector2(pitch, bank), 1.0 - exp(-maxf(0.0, delta) * 5.0))

# Finish the actual authored landing before returning to the existing graze
# state. The visual rest never adds a new encounter, reward or game action.
static func landing_settled(height: float, clip_left: float) -> bool:
	return height <= 0.0 and clip_left <= 0.0
