extends RefCounted
## Review-only metadata adapter, not a runtime animation remapper.
## Godot 4.3 SkeletonProfileHumanoid / BoneMap semantics. Does not mutate input.
const SHIELD := {
	"Root":"root", "Hips":"hips", "Spine":"spine", "Neck":"neck", "Head":"head",
	"LeftUpperArm":"upper_arm.L", "LeftLowerArm":"forearm.L", "LeftHand":"hand.L",
	"RightUpperArm":"upper_arm.R", "RightLowerArm":"forearm.R", "RightHand":"hand.R",
	"LeftUpperLeg":"thigh.L", "LeftLowerLeg":"shin.L", "LeftFoot":"foot.L",
	"RightUpperLeg":"thigh.R", "RightLowerLeg":"shin.R", "RightFoot":"foot.R"}
# This source rig has _R on +X and _L on -X. Both models face +Z.
# Bind physical sides, not the imported label; keep authored names unchanged.
const BONES := {
	"Root":"root", "Hips":"pelvis", "Spine":"spine", "Chest":"chest", "Neck":"neck", "Head":"head",
	"LeftUpperArm":"upper_R", "LeftLowerArm":"fore_R", "LeftHand":"hand_R",
	"RightUpperArm":"upper_L", "RightLowerArm":"fore_L", "RightHand":"hand_L",
	"LeftUpperLeg":"thigh_R", "LeftLowerLeg":"shin_R", "LeftFoot":"foot_R",
	"RightUpperLeg":"thigh_L", "RightLowerLeg":"shin_L", "RightFoot":"foot_L"}
const LINKS := {
	"Hips":"Root", "Spine":"Hips", "Chest":"Spine", "Head":"Neck",
	"LeftLowerArm":"LeftUpperArm", "LeftHand":"LeftLowerArm",
	"RightLowerArm":"RightUpperArm", "RightHand":"RightLowerArm",
	"LeftUpperLeg":"Hips", "LeftLowerLeg":"LeftUpperLeg", "LeftFoot":"LeftLowerLeg",
	"RightUpperLeg":"Hips", "RightLowerLeg":"RightUpperLeg", "RightFoot":"RightLowerLeg"}
static func describe(skeleton: Skeleton3D, rig: String) -> Dictionary:
	if skeleton == null or not ["shield_v10", "bones_stocky_mobile"].has(rig):
		return {"status":"HOLD_UNKNOWN_RIG"}
	var map_names: Dictionary = SHIELD if rig == "shield_v10" else BONES
	var expected := 17 if rig == "shield_v10" else 19
	if skeleton.get_bone_count() != expected:
		return {"status":"HOLD_BONE_COUNT"}
	var used := {}
	for key in map_names:
		var index := skeleton.find_bone(String(map_names[key]))
		if index < 0 or used.has(index):
			return {"status":"HOLD_BONE_MISSING_OR_DUPLICATE", "bone":key}
		used[index] = true
	if rig == "bones_stocky_mobile" and skeleton.find_bone("tabard") < 0:
		return {"status":"HOLD_ACCESSORY_MISSING"}
	var links := LINKS.duplicate()
	if rig == "shield_v10":
		links.erase("Chest")
	links["Neck"] = "Spine" if rig == "shield_v10" else "Chest"
	links["LeftUpperArm"] = links["Neck"]
	links["RightUpperArm"] = links["Neck"]
	for child in links:
		var child_id := skeleton.find_bone(String(map_names[child]))
		var parent_id := skeleton.find_bone(String(map_names[links[child]]))
		if skeleton.get_bone_parent(child_id) != parent_id:
			return {"status":"HOLD_HIERARCHY", "bone":child}
	if skeleton.get_bone_parent(skeleton.find_bone(String(map_names["Root"]))) != -1:
		return {"status":"HOLD_ROOT_PARENT"}
	for role in ["UpperArm", "UpperLeg", "Hand", "Foot"]:
		var left_id := skeleton.find_bone(String(map_names["Left" + role]))
		var right_id := skeleton.find_bone(String(map_names["Right" + role]))
		if skeleton.get_bone_global_rest(left_id).origin.x <= 0.0 or skeleton.get_bone_global_rest(right_id).origin.x >= 0.0:
			return {"status":"HOLD_LATERAL_REST", "bone":role}
	for role in ["LeftFoot", "RightFoot"]:
		var foot_id := skeleton.find_bone(String(map_names[role]))
		if skeleton.get_bone_global_rest(foot_id).basis.y.z <= 0.0:
			return {"status":"HOLD_FORWARD_REST", "bone":role}
	var profile := SkeletonProfileHumanoid.new()
	var bone_map := BoneMap.new()
	bone_map.profile = profile
	for role in map_names:
		bone_map.set_skeleton_bone_name(StringName(role), StringName(map_names[role]))
	var missing_required: Array[String] = []
	for i in profile.bone_size:
		var role := profile.get_bone_name(i)
		if profile.is_required(i) and bone_map.get_skeleton_bone_name(role).is_empty():
			missing_required.append(String(role))
	return {"status":"REVIEW_PARTIAL_HUMANOID_NOT_RETARGET_READY",
		"bone_map":bone_map, "mapped":map_names.size(), "missing_required":missing_required,
		"unmapped_accessories":["tabard"] if rig == "bones_stocky_mobile" else []}
