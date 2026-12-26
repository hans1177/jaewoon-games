extends RefCounted
## Private candidate only. Classify explicit original caravel mesh/material roles;
## do not apply to unknown vessels or change geometry, physics or skin workflow.
enum Role {LEGACY, HULL_PLANK, SAIL_CLOTH, ROPE, TAR_TRIM, FLAG_CLOTH, FITTING, KEEP, MAST_WOOD}
static func classify(node_name: String, material_name: String) -> int:
	var n := node_name.to_lower()
	var m := material_name.to_lower()
	if not n.begins_with("caravel_"): return Role.LEGACY
	if m in ["iron", "bronze", "gold"]: return Role.KEEP
	if n.begins_with("caravel_flags_"):
		return Role.FLAG_CLOTH if m == "red" else Role.FITTING
	if m.begins_with("sail"): return Role.SAIL_CLOTH
	if m in ["rope", "rig"]: return Role.ROPE
	if m == "seam": return Role.TAR_TRIM
	if m in ["window", "black"]: return Role.FITTING
	if n.begins_with("caravel_masts_") and m in ["darkwood", "wood", "pale"]: return Role.MAST_WOOD
	if n.begins_with("caravel_hull_") and m in ["darkwood", "hull", "hull2", "wood", "pale", "decklight", "deck"]:
		return Role.HULL_PLANK
	if m in ["darkwood", "wood", "pale"]: return Role.TAR_TRIM
	return Role.LEGACY
