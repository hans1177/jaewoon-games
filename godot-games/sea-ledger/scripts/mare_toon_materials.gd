extends Node
## Existing imported Godot meshes: reversible one-pass cartoon light response.
## Never mutate a source material/GLB, rig, mesh, or shared override in place.
## Custom shaders (skin, cloth, sea, terrain), sky and effects stay unchanged.
const GROUP := "mare_toon_material_controller"
const CACHE_CAP := 256
var enabled := false
var records := {}
var variants := {}

func _ready() -> void:
	add_to_group(GROUP)
	get_tree().node_added.connect(_added)
	get_tree().node_removed.connect(_removed)

func _exit_tree() -> void:
	if is_instance_valid(get_tree()):
		if get_tree().node_added.is_connected(_added): get_tree().node_added.disconnect(_added)
		if get_tree().node_removed.is_connected(_removed): get_tree().node_removed.disconnect(_removed)
	_restore_all()

func set_cartoon(value: bool) -> void:
	if value == enabled: return
	enabled = value
	if not enabled:
		_restore_all()
		return
	# New scene instances are handled by the tree signal, not a per-frame scan.
	# Only a deliberate art-style change revisits already loaded geometry.
	for node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		_apply(node as MeshInstance3D)

func _added(node: Node) -> void:
	if enabled and node is MeshInstance3D:
		_apply_deferred.call_deferred(weakref(node))

func _apply_deferred(ref: WeakRef) -> void:
	var node := ref.get_ref() as MeshInstance3D
	if enabled and is_instance_valid(node) and node.is_inside_tree():
		_apply(node)

func _removed(node: Node) -> void:
	if node is MeshInstance3D:
		var id := node.get_instance_id()
		if records.has(id):
			_restore(records[id])
			records.erase(id)

static func _asset_path(path: String) -> bool:
	return path.begins_with("res://assets/")

static func _imported(node: MeshInstance3D) -> bool:
	if node.mesh == null: return false
	if _asset_path(node.mesh.resource_path): return true
	# Imported scenes can duplicate their mesh at runtime; their instance root
	# still retains the exact project asset path. No arbitrary primitive scan.
	var p: Node = node
	for i in 12:
		if p == null: break
		if _asset_path(p.scene_file_path): return true
		p = p.get_parent()
	return false

static func _eligible(material: Material) -> bool:
	if not material is BaseMaterial3D: return false
	var m := material as BaseMaterial3D
	return (m.next_pass == null and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED
		and m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]
		and not m.emission_enabled and not m.refraction_enabled)

func _variant(source: BaseMaterial3D) -> BaseMaterial3D:
	var id := source.get_instance_id()
	if variants.has(id):
		var entry: Dictionary = variants[id]
		if entry.source.get_ref() == source: return entry.style
		variants.erase(id)
	# Shallow duplication retains exact texture maps and alpha/vertex color
	# settings; only the material's light response changes.
	var styled := source.duplicate(false) as BaseMaterial3D
	styled.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	styled.specular_mode = BaseMaterial3D.SPECULAR_TOON if source.metallic >= 0.25 else BaseMaterial3D.SPECULAR_DISABLED
	styled.roughness = clampf(lerpf(source.roughness, 0.57, 0.60), 0.34, 0.86)
	styled.normal_scale = source.normal_scale * 0.38
	var c := source.albedo_color
	var lum := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	styled.albedo_color = Color(clampf(lum + (c.r - lum) * 1.22, 0.0, 1.0),
		clampf(lum + (c.g - lum) * 1.22, 0.0, 1.0),
		clampf(lum + (c.b - lum) * 1.22, 0.0, 1.0), c.a)
	# Bound retained variants across repeated port/scene changes. Existing
	# applied instances keep their own resource reference if cache is evicted.
	if variants.size() >= CACHE_CAP:
		variants.erase(variants.keys()[0])
	variants[id] = {"source": weakref(source), "style": styled}
	return styled

func _apply(node: MeshInstance3D) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree(): return
	var id := node.get_instance_id()
	if records.has(id) or not _imported(node) or node.material_overlay != null: return
	var row := {"node": weakref(node), "mesh": weakref(node.mesh), "surfaces": []}
	if node.material_override != null:
		var original := node.material_override
		if not _eligible(original): return
		var styled := _variant(original as BaseMaterial3D)
		row["override_original"] = original
		row["override_style"] = styled
		node.material_override = styled
	else:
		for idx in node.mesh.get_surface_count():
			var old := node.get_surface_override_material(idx)
			var original := old if old != null else node.mesh.surface_get_material(idx)
			if not _eligible(original): continue
			var styled := _variant(original as BaseMaterial3D)
			row["surfaces"].append({"index": idx, "original": old, "style": styled})
			node.set_surface_override_material(idx, styled)
		if row["surfaces"].is_empty(): return
	records[id] = row

func _restore(row: Dictionary) -> void:
	var node := row.node.get_ref() as MeshInstance3D
	if not is_instance_valid(node) or node.mesh != row.mesh.get_ref(): return
	# If gameplay replaced a material after styling, never overwrite it.
	if row.has("override_style"):
		if node.material_override == row.override_style:
			node.material_override = row.override_original
	else:
		for surface in row.surfaces:
			var i := int(surface.index)
			if i < node.get_surface_override_material_count() and node.get_surface_override_material(i) == surface.style:
				node.set_surface_override_material(i, surface.original)

func _restore_all() -> void:
	for row in records.values(): _restore(row)
	records.clear()
	variants.clear()
