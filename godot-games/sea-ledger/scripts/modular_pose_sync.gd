extends RefCounted
class_name ModularPoseSync
## Same-rest modular clothing/body skeletons only. Copies animation pose, NEVER
## edits rest, Skin resources, inverse binds, meshes, visibility, or body coverage.
## This is NOT a retargeter. Different rest axes/lengths must be repaired separately.

const TOLERANCE: float = 0.00001
const ROLE_NAMES := {
	"root": "root", "hips": "pelvis", "spine": "spine_01", "chest": "spine_03",
	"neck": "neck_01", "head": "Head",
	"left_shoulder": "clavicle_l", "left_upper_arm": "upperarm_l",
	"left_lower_arm": "lowerarm_l", "left_hand": "hand_l",
	"left_upper_leg": "thigh_l", "left_lower_leg": "calf_l",
	"left_foot": "foot_l", "left_toes": "ball_l",
	"right_shoulder": "clavicle_r", "right_upper_arm": "upperarm_r",
	"right_lower_arm": "lowerarm_r", "right_hand": "hand_r",
	"right_upper_leg": "thigh_r", "right_lower_leg": "calf_r",
	"right_foot": "foot_r", "right_toes": "ball_r",
}

var _driver: Skeleton3D
var _followers: Array[Skeleton3D] = []
var _maps: Array[PackedInt32Array] = []
var _rest: Array[Transform3D] = []

static func _live(n: Variant) -> bool:
	return is_instance_valid(n) and n is Skeleton3D and n.is_inside_tree() and not n.is_queued_for_deletion()

static func _near(a: Transform3D, b: Transform3D) -> bool:
	return (a.is_finite() and b.is_finite()
		and a.origin.distance_to(b.origin) <= TOLERANCE
		and a.basis.x.distance_to(b.basis.x) <= TOLERANCE
		and a.basis.y.distance_to(b.basis.y) <= TOLERANCE
		and a.basis.z.distance_to(b.basis.z) <= TOLERANCE)

static func compare(driver: Skeleton3D, follower: Skeleton3D) -> Dictionary:
	if not _live(driver) or not _live(follower) or driver == follower:
		return {"ok": false, "reason": "invalid_skeleton"}
	if driver.get_bone_count() != follower.get_bone_count():
		return {"ok": false, "reason": "different_bone_count"}
	for role: String in ROLE_NAMES:
		if driver.find_bone(ROLE_NAMES[role]) < 0 or follower.find_bone(ROLE_NAMES[role]) < 0:
			return {"ok": false, "reason": "missing_role", "role": role}
	if not _near(driver.global_transform, follower.global_transform):
		return {"ok": false, "reason": "different_skeleton_frame"}
	var map := PackedInt32Array()
	var mismatch := PackedStringArray()
	var count := driver.get_bone_count()
	for i in count:
		var name := driver.get_bone_name(i)
		var j := follower.find_bone(name)
		if j < 0:
			return {"ok": false, "reason": "missing_bone", "bone": name}
		map.append(j)
		var p := driver.get_bone_parent(i)
		var q := follower.get_bone_parent(j)
		if ((p == -1) != (q == -1)
				or (p != -1 and q != -1 and driver.get_bone_name(p) != follower.get_bone_name(q))):
			return {"ok": false, "reason": "different_hierarchy", "bone": name}
		if not _near(driver.get_bone_rest(i), follower.get_bone_rest(j)):
			mismatch.append(name)
	if not mismatch.is_empty():
		return {"ok": false, "reason": "different_rest", "bones": mismatch}
	return {"ok": true, "map": map, "bone_count": count, "role_count": ROLE_NAMES.size()}

## Atomic configure: any incompatible follower invalidates the whole new set.
func configure(driver: Skeleton3D, followers: Array[Skeleton3D]) -> Dictionary:
	clear()
	if followers.is_empty():
		return {"ok": false, "reason": "no_followers"}
	var maps: Array[PackedInt32Array] = []
	var seen := {}
	for f in followers:
		if not _live(f) or seen.has(f.get_instance_id()):
			return {"ok": false, "reason": "invalid_or_duplicate_follower"}
		seen[f.get_instance_id()] = true
		var result := compare(driver, f)
		if not result.ok:
			return result
		maps.append(result.map)
	_driver = driver
	_followers = followers.duplicate()
	_maps = maps
	for i in driver.get_bone_count():
		_rest.append(driver.get_bone_rest(i))
	return {"ok": true, "followers": followers.size(), "bones": _rest.size()}

func clear() -> void:
	_driver = null
	_followers.clear()
	_maps.clear()
	_rest.clear()

## Call after the authoritative AnimationPlayer/AnimationTree update and before
## render. Controller owns order; followers must not animate independently.
## Production integrator must prevent adding unapproved/floating parts and verify
## actual complete clothing deformation separately. No bind table is copied.
func sync_pose() -> bool:
	if not _live(_driver) or _driver.get_bone_count() != _rest.size():
		return false
	# Validate complete set before mutating a follower; never half-copy a pose.
	for f_idx in _followers.size():
		var f := _followers[f_idx]
		if not _live(f) or f.get_bone_count() != _rest.size() or not _near(_driver.global_transform, f.global_transform):
			return false
		for i in _rest.size():
			var j := _maps[f_idx][i]
			if (_driver.get_bone_name(i) != f.get_bone_name(j)
					or not _near(_driver.get_bone_rest(i), _rest[i])
					or not _near(f.get_bone_rest(j), _rest[i])):
				return false
			var a := _driver.get_bone_parent(i)
			var b := f.get_bone_parent(j)
			if (a == -1) != (b == -1) or (a != -1 and b != _maps[f_idx][a]):
				return false
	var positions := PackedVector3Array()
	var rotations: Array[Quaternion] = []
	var scales := PackedVector3Array()
	for i in _rest.size():
		var p := _driver.get_bone_pose_position(i)
		var r := _driver.get_bone_pose_rotation(i)
		var s := _driver.get_bone_pose_scale(i)
		if (not p.is_finite() or not r.is_finite() or not s.is_finite()
				or absf(r.length() - 1.0) > 0.001
				or minf(absf(s.x), minf(absf(s.y), absf(s.z))) < 0.00001):
			return false
		positions.append(p)
		rotations.append(r)
		scales.append(s)
	for f_idx in _followers.size():
		var f := _followers[f_idx]
		for i in _rest.size():
			var j := _maps[f_idx][i]
			f.set_bone_pose_position(j, positions[i])
			f.set_bone_pose_rotation(j, rotations[i])
			f.set_bone_pose_scale(j, scales[i])
		f.force_update_all_bone_transforms()
	return true
