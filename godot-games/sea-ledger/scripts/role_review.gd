extends RefCounted
## Existing asset catalog review-only resident preview. The base Human is
## instantiated exclusively inside the model viewer world; no save or live
## outfit routes/material caches are modified.
const HUMAN = preload("res://scripts/human.gd")
const SNAPSHOT = "res://data/native_role_review.generated.json"
const ROLES = {"m_farmer": ["m", "farmer", ["doublet", "doublet_in"]],
	"f_fishwife": ["f", "fishwife", ["shawl"]]}

static func sha_ok(s: Variant) -> bool:
	return s is String and s.length() == 64 and s.is_valid_hex_number()

static func available() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(SNAPSHOT): return result
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNAPSHOT))
	if not doc is Dictionary or doc.get("schema") != "sea-ledger-native-role-review-snapshot-v1" or not doc.get("rows") is Array: return result
	var seen := {}
	for row in doc.rows:
		if not row is Dictionary or not valid(row): continue
		var id: String = row.kind + ":" + row.role
		if seen.has(id): continue
		seen[id] = true
		result.append(row)
	return result

static func valid(row: Dictionary) -> bool:
	if row.get("status") != "REVIEW_HOLD" or row.get("visual_approval") != false or row.get("production_activation") != false: return false
	for key in ["runtime_sha256", "source_sha256", "terminal_sha256", "profile_receipt_sha256", "slot_scope_sha256"]:
		if not sha_ok(row.get(key)): return false
	var role: String = str(row.get("role", ""))
	if not ROLES.has(role): return false
	var info: Array = ROLES[role]
	var body := "res://assets/people/human_" + str(info[0]) + ".glb"
	if row.get("runtime_path") != body or not ResourceLoader.exists(body, "PackedScene"): return false
	if FileAccess.file_exists(body) and FileAccess.get_sha256(body) != row.runtime_sha256: return false
	if row.get("kind") == "compact_role_uv":
		return role == "f_fishwife" and row.get("preview_available") == false and row.get("partial_label") == "compact_apron" and row.get("retained_maps") == 3 and row.get("parts") == [] and sha_ok(row.get("retained_patch_sha256"))
	if row.get("kind") != "role_outfit_profile" or row.get("preview_available") != true or row.get("partial_label") != "wool_partial": return false
	if row.get("sex") != info[0] or row.get("outfit") != info[1] or not row.get("parts") is Array: return false
	if row.parts.size() != info[2].size() or row.get("retained_maps") != 3 * info[2].size(): return false
	var seen := {}
	for part in row.parts:
		if not part is Dictionary or not info[2].has(part.get("piece")) or seen.has(part.piece): return false
		seen[part.piece] = true
		var t: Variant = part.get("transform")
		if not t is Array or t.size() != 4: return false
		for v in t:
			if (not v is int and not v is float) or not is_finite(float(v)): return false
		if t[2] <= 0 or t[3] <= 0 or not part.get("maps") is Dictionary or part.maps.size() != 3: return false
		for q in ["dif", "nor", "rou"]:
			var f: Variant = part.maps.get(q)
			var path: String = "res://assets/vibe_role_review/" + role + "/" + str(part.piece) + "_" + q + ".jpg"
			if not f is Dictionary or f.get("path") != path or not sha_ok(f.get("sha256")) or not ResourceLoader.exists(path, "Texture2D"): return false
			if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != f.sha256: return false
	return true

static func create_actor(holder: Node3D, row: Dictionary) -> Node3D:
	if not valid(row) or row.get("preview_available") != true: return null
	var actor = HUMAN.new()
	holder.add_child(actor)
	if actor.build({"sex": row.sex, "outfit": row.outfit, "hair": HUMAN.HAIRS[row.sex][0], "shoes": "shoes_low", "hat": "", "arms": "", "acc": []}, true) == null:
		actor.free()
		return null
	# Local animation player is controlled by the existing review clip cycle.
	# Disable only this actor's gameplay process and completion callbacks.
	actor.set_process(false)
	actor.anim.stop()
	actor.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	for link in actor.anim.animation_finished.get_connections():
		actor.anim.animation_finished.disconnect(link.callable)
	for part in row.parts:
		var mi: MeshInstance3D = actor.parts.get(part.piece)
		if not is_instance_valid(mi) or not mi.visible or not mi.material_override is ShaderMaterial:
			actor.free()
			return null
		# Clone the instance's actual role material rather than touching a
		# shared resource or Human.ACTIVE_GARMENT_BAKES.
		var mat := mi.material_override.duplicate() as ShaderMaterial
		for q in ["dif", "nor", "rou"]:
			var tex := load(part.maps[q].path) as Texture2D
			if tex == null or tex.get_width() != 512 or tex.get_height() != 512:
				actor.free()
				return null
			mat.set_shader_parameter({"dif": "tex", "nor": "nor", "rou": "rou"}[q], tex)
		var t: Array = part.transform
		mat.set_shader_parameter("bake_uv", Vector4(t[0], t[1], t[2], t[3]))
		mat.set_shader_parameter("own_k", 0.0)
		mi.material_override = mat
	return actor
