extends RefCounted
## Inspection-only motion for the exact registered gannet. Never changes
## the imported GLB, its registry, card discoveries, or gameplay animation.
## The wing tuck is derived from the imported glide and landing poses.
const PATH := "res://assets/vibe_review/zoo_gannet_review.glb"
const REGISTRY := "res://data/native_knowledge_models.json"
const SOURCE := "eadce6f8e3e0bfca1b9f074e389828f5dff7a87caf30d1132218a6d4b54f56ff"
const MODEL := "56d438bd8c4979fbb399504d570a9aa519ae72d6139e3f358dab9ba6c9398c2b"
const PROOF := "2fb073045d02438c0851624c60c909e771f9d1f801b457c8809ac6d9e54bebc9"
const LIBRARY := &"review_motion"
const CLIP := &"Plunge_Pose_Study"
const TRACK_ROOT := "gannet/Skeleton3D:"
const DURATION := 2.6
const SAMPLES := 156

static func attach(player: AnimationPlayer, path: String) -> bool:
	if path != PATH or not FileAccess.file_exists(REGISTRY): return false
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	if not doc is Dictionary or doc.get("schema") != "sea-ledger-native-knowledge-model-registry-v1": return false
	var rows: Variant = doc.get("models", {})
	if not rows is Dictionary: return false
	var row: Variant = rows.get("zoo_gannet", {})
	if not row is Dictionary or row.get("asset") != "zoo_gannet_review" or row.get("route") != "asset_only" or row.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return false
	if row.get("source_sha256") != SOURCE or row.get("candidate_sha256") != MODEL or row.get("registration_proof_sha256") != PROOF: return false
	if not row.get("visual_approval") is bool or row.visual_approval or not row.get("production_activation") is bool or row.production_activation: return false
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != MODEL: return false
	if not ResourceLoader.exists(path, "PackedScene"): return false
	if player.has_animation_library(LIBRARY) or not player.has_animation("Fly_Glide") or not player.has_animation("Fly_Land"): return false
	var owner_node := player.get_node_or_null(player.root_node)
	if owner_node == null: return false
	var rig := owner_node.get_node_or_null("gannet/Skeleton3D") as Skeleton3D
	if rig == null or rig.get_bone_count() != 39: return false
	var glide := player.get_animation("Fly_Glide")
	var land := player.get_animation("Fly_Land")
	# Match the exact two shoulder rotations, scale channels, articulated
	# elbow/wrist and root. A different import or incomplete rig fails closed.
	for side in ["L", "R"]:
		for limb in ["wing_shoulder_", "wing_elbow_", "wing_wrist_"]:
			var track := NodePath(TRACK_ROOT + limb + side)
			if rig.find_bone(limb + side) < 0 or glide.find_track(track, Animation.TYPE_ROTATION_3D) < 0 or land.find_track(track, Animation.TYPE_ROTATION_3D) < 0: return false
		var shoulder := NodePath(TRACK_ROOT + "wing_shoulder_" + side)
		if glide.find_track(shoulder, Animation.TYPE_SCALE_3D) < 0 or land.find_track(shoulder, Animation.TYPE_SCALE_3D) < 0: return false
	if rig.find_bone("root") < 0 or rig.find_bone("beak") < 0: return false
	var clip := Animation.new()
	clip.length = DURATION
	clip.step = 1.0 / 60.0
	var tracks: Array[Dictionary] = []
	for i in glide.get_track_count():
		var kind := glide.track_get_type(i)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_SCALE_3D: return false
		var target := glide.track_get_path(i)
		if not str(target).begins_with(TRACK_ROOT): return false
		var bone_name := str(target).trim_prefix(TRACK_ROOT)
		if rig.find_bone(bone_name) < 0: return false
		var is_wing := bone_name.begins_with("wing_")
		var j := land.find_track(target, kind)
		if is_wing and j < 0: return false
		var new_track := clip.add_track(kind)
		clip.track_set_path(new_track, target)
		tracks.append({"i": i, "j": j, "new": new_track, "kind": kind, "wing": is_wing})
	var root_rotation := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(root_rotation, NodePath(TRACK_ROOT + "root"))
	var root_position := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(root_position, NodePath(TRACK_ROOT + "root"))
	# In-place study: pitch around the torso rather than moving the specimen.
	var pivot := rig.get_bone_global_rest(rig.find_bone("chest")).origin
	var root_rest := rig.get_bone_rest(rig.find_bone("root"))
	for n in range(SAMPLES + 1):
		var t := DURATION * n / SAMPLES
		# Wing tuck follows the pitch; hold briefly, then reopen and recover.
		var pitch_mix := _envelope(t, 0.18, 0.95, 1.35, 2.45)
		var tuck := _envelope(t, 0.34, 1.10, 1.43, 2.25)
		var q := Quaternion(Vector3.RIGHT, deg_to_rad(64.0 * pitch_mix))
		clip.rotation_track_insert_key(root_rotation, t, (root_rest.basis.get_rotation_quaternion() * q).normalized())
		clip.position_track_insert_key(root_position, t, root_rest.origin + pivot - q * pivot)
		for tr in tracks:
			var weight: float = tuck if tr.wing else 0.0
			if tr.kind == Animation.TYPE_ROTATION_3D:
				var original := glide.rotation_track_interpolate(tr.i, 0.0)
				var target := land.rotation_track_interpolate(tr.j, land.length) if tr.wing else original
				clip.rotation_track_insert_key(tr.new, t, original.slerp(target, weight).normalized())
			else:
				var original := glide.scale_track_interpolate(tr.i, 0.0)
				var target := land.scale_track_interpolate(tr.j, land.length) if tr.wing else original
				clip.scale_track_insert_key(tr.new, t, original.lerp(target, weight))
	var library := AnimationLibrary.new()
	if library.add_animation(CLIP, clip) != OK: return false
	return player.add_animation_library(LIBRARY, library) == OK

static func _envelope(t: float, start: float, full: float, release: float, end: float) -> float:
	if t <= start or t >= end: return 0.0
	if t < full: return smoothstep(start, full, t)
	if t <= release: return 1.0
	return 1.0 - smoothstep(release, end, t)
