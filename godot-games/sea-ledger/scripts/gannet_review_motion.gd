extends RefCounted
## Inspection-only motions for the exact registered gannet and eider. Never changes
## the imported GLB, its registry, card discoveries, or gameplay animation.
## Flight tuck and water paddle derive from existing imported poses.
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

const EIDER_PATH := "res://assets/vibe_review/zoo_eider_review.glb"
const EIDER_SOURCE := "a311f3cd9f5aa6b0adff23b56eb2d0f5611a706edda6df44d2810bf671a6a85b"
const EIDER_MODEL := "166cc8806eae6ecc4bd61c3641562cb0fb98696e88a03c33062a6189f0cba6bd"
const EIDER_PROOF := "cbdf913b8b7ffbefc2bf78a69fe4dc04ae477506d8d36d7556340508b7d12c6a"
const EIDER_ROOT := "eider/Skeleton3D:"
const EIDER_CLIP := &"Swim_Paddle_Pose_Study"

static func attach(player: AnimationPlayer, path: String) -> bool:
	if path == EIDER_PATH: return _attach_eider(player, path)
	if path != PATH or not _registered_exact(path, "zoo_gannet", SOURCE, MODEL, PROOF): return false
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
	return _install_private(player, CLIP, clip)

static func _envelope(t: float, start: float, full: float, release: float, end: float) -> float:
	if t <= start or t >= end: return 0.0
	if t < full: return smoothstep(start, full, t)
	if t <= release: return 1.0
	return 1.0 - smoothstep(release, end, t)

# The existing catalog helper is now also used by the exact registered eider.
# This is a derived swimming pose study, not a water simulation or AI rebake.
static func _attach_eider(player: AnimationPlayer, path: String) -> bool:
	if path != EIDER_PATH or not _registered_exact(path, "zoo_eider", EIDER_SOURCE, EIDER_MODEL, EIDER_PROOF): return false
	if player.has_animation_library(LIBRARY) or not player.has_animation("Walk") or not player.has_animation("Fly_Land") or not player.has_animation("Idle"): return false
	var owner_node := player.get_node_or_null(player.root_node)
	if owner_node == null: return false
	var rig := owner_node.get_node_or_null("eider/Skeleton3D") as Skeleton3D
	if rig == null or rig.get_bone_count() != 39: return false
	var walk := player.get_animation("Walk")
	var land := player.get_animation("Fly_Land")
	var idle := player.get_animation("Idle")
	if absf(walk.length - 1.2) > 0.001: return false
	for name in ["root", "chest", "head", "neck", "tail"]:
		if rig.find_bone(name) < 0: return false
	for side in ["L", "R"]:
		for limb in ["hip_", "knee_", "hock_", "foot_", "wing_shoulder_", "wing_elbow_", "wing_wrist_"]:
			if rig.find_bone(limb + side) < 0: return false
		for limb in ["knee_", "hock_", "foot_"]:
			if walk.find_track(NodePath(EIDER_ROOT + limb + side), Animation.TYPE_ROTATION_3D) < 0: return false
	var clip := Animation.new()
	const LENGTH := 3.2
	const FRAMES := 192
	clip.length = LENGTH
	clip.step = 1.0 / 60.0
	# Exact landing-end folded wings stay folded throughout the study.
	for i in land.get_track_count():
		var target := land.track_get_path(i)
		var kind := land.track_get_type(i)
		if not str(target).begins_with(EIDER_ROOT + "wing_"): continue
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_SCALE_3D: return false
		var tr := clip.add_track(kind)
		clip.track_set_path(tr, target)
		if kind == Animation.TYPE_ROTATION_3D:
			var q := land.rotation_track_interpolate(i, land.length)
			clip.rotation_track_insert_key(tr, 0.0, q)
			clip.rotation_track_insert_key(tr, LENGTH, q)
		else:
			var sc := land.scale_track_interpolate(i, land.length)
			clip.scale_track_insert_key(tr, 0.0, sc)
			clip.scale_track_insert_key(tr, LENGTH, sc)
	var track_by_bone := {}
	for name in ["root", "head", "neck", "tail", "hip_L", "knee_L", "hock_L", "foot_L", "hip_R", "knee_R", "hock_R", "foot_R"]:
		var tr := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tr, NodePath(EIDER_ROOT + name))
		track_by_bone[name] = tr
	var root_position := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(root_position, NodePath(EIDER_ROOT + "root"))
	var root_rest := rig.get_bone_rest(rig.find_bone("root"))
	var pivot := rig.get_bone_global_rest(rig.find_bone("chest")).origin
	var head_track := idle.find_track(NodePath(EIDER_ROOT + "head"), Animation.TYPE_ROTATION_3D)
	if head_track < 0: return false
	for n in range(FRAMES + 1):
		var t := LENGTH * n / FRAMES
		var blend := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(2.8, LENGTH, t))
		# Original left/right lower-leg curves already differ by half a cycle.
		# Preserve that phase and adapt the hips for an aft-directed water stroke.
		var gait_time := fposmod(t - 0.4, walk.length)
		var phase := TAU * gait_time / walk.length
		var bob := 0.004 * sin(2.0 * phase) * blend
		var pitch := Quaternion(Vector3.RIGHT, deg_to_rad((8.0 + 2.0 * sin(phase)) * blend))
		clip.rotation_track_insert_key(track_by_bone.root, t, (root_rest.basis.get_rotation_quaternion() * pitch).normalized())
		clip.position_track_insert_key(root_position, t, root_rest.origin + pivot - pitch * pivot + Vector3.UP * bob)
		clip.rotation_track_insert_key(track_by_bone.head, t, Quaternion.IDENTITY.slerp(idle.rotation_track_interpolate(head_track, fposmod(t, idle.length)), blend * 0.5))
		clip.rotation_track_insert_key(track_by_bone.neck, t, Quaternion(Vector3.RIGHT, deg_to_rad(-2.0 * sin(phase) * blend)))
		clip.rotation_track_insert_key(track_by_bone.tail, t, Quaternion(Vector3.RIGHT, deg_to_rad(3.0 * sin(2.0 * phase) * blend)))
		for side in ["L", "R"]:
			var stroke := sin(phase + (PI if side == "R" else 0.0))
			var hip: String = "hip_" + side
			clip.rotation_track_insert_key(track_by_bone[hip], t, Quaternion(Vector3.RIGHT, deg_to_rad((34.0 + 13.0 * stroke) * blend)))
			for limb in ["knee_", "hock_", "foot_"]:
				var name: String = limb + side
				var src := walk.find_track(NodePath(EIDER_ROOT + name), Animation.TYPE_ROTATION_3D)
				var q := Quaternion.IDENTITY.slerp(walk.rotation_track_interpolate(src, gait_time), 0.85 * blend)
				if limb == "foot_":
					q = (q * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * stroke * blend))).normalized()
				clip.rotation_track_insert_key(track_by_bone[name], t, q)
	return _install_private(player, EIDER_CLIP, clip)

static func _install_private(player: AnimationPlayer, name: StringName, clip: Animation) -> bool:
	var library := AnimationLibrary.new()
	if library.add_animation(name, clip) != OK: return false
	return player.add_animation_library(LIBRARY, library) == OK

# Only fixed species/version constants from the two inspection routes above
# call this common identity check; it never registers or approves an asset.
static func _registered_exact(path: String, id: String, source: String, model: String, proof: String) -> bool:
	if not FileAccess.file_exists(REGISTRY): return false
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	if not doc is Dictionary or doc.get("schema") != "sea-ledger-native-knowledge-model-registry-v1": return false
	var rows: Variant = doc.get("models", {})
	if not rows is Dictionary: return false
	var row: Variant = rows.get(id, {})
	if not row is Dictionary or row.get("asset") != id + "_review" or row.get("route") != "asset_only" or row.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return false
	if row.get("source_sha256") != source or row.get("candidate_sha256") != model or row.get("registration_proof_sha256") != proof: return false
	if not row.get("visual_approval") is bool or row.visual_approval or not row.get("production_activation") is bool or row.production_activation: return false
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != model: return false
	return ResourceLoader.exists(path, "PackedScene")
