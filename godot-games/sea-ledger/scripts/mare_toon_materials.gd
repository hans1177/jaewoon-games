extends Node
## Existing imported Godot meshes: reversible one-pass painted palette and light response.
## Never mutate a source material/GLB, rig, mesh, or shared override in place.
## Custom shaders (skin, cloth, sea, terrain), sky and effects stay unchanged.
const GROUP := "mare_toon_material_controller"
const CACHE_CAP := 256
const PAINT_SHADER = preload("res://shaders/mare_imported_toon.gdshader")
# Shared clean cartoon material profile for all existing imported assets.
# Exact textures and geometry remain authoritative. Custom shader families
# (cloth, skin, water, terrain) retain their own existing art-style controls.
const STYLE_PROFILE := {
	"default": [0.46, 1.16, 0.59, 0.25],
	"animal": [0.32, 1.17, 0.63, 0.32],
	"people": [0.34, 1.12, 0.61, 0.25],
	"goods": [0.40, 1.20, 0.52, 0.20],
	"ship": [0.37, 1.12, 0.62, 0.26],
	"architecture": [0.28, 1.13, 0.66, 0.32],
	"environment": [0.25, 1.14, 0.66, 0.32],
}
var enabled := false
var records := {}
var variants := {}
var shaders := {}   # at most 3 culls x 3 linear filters x 2 repeat modes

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

static func _source_path(node: MeshInstance3D) -> String:
	if node.mesh == null: return ""
	if _asset_path(node.mesh.resource_path): return node.mesh.resource_path
	var p: Node = node
	for i in 12:
		if p == null: break
		if _asset_path(p.scene_file_path): return p.scene_file_path
		p = p.get_parent()
	return ""

static func style_profile(path: String) -> String:
	if path.begins_with("res://assets/people/"): return "people"
	if path.begins_with("res://assets/animals/") or path.begins_with("res://assets/beasts/") or path.begins_with("res://assets/ogres/") or path.begins_with("res://assets/seabeasts/"): return "animal"
	if path.begins_with("res://assets/vibe_review/"):
		var file := path.get_file()
		if file.begins_with("good_"): return "goods"
		if file.begins_with("zoo_") or file.begins_with("am_") or file.begins_with("cr_"): return "animal"
	if path.begins_with("res://assets/goods3d") or path.begins_with("res://assets/goods/"): return "goods"
	if path.begins_with("res://assets/ships/") or path.begins_with("res://assets/ship/"): return "ship"
	if path.begins_with("res://assets/city/") or path.begins_with("res://assets/ports/") or path.begins_with("res://assets/buildings/") or path.begins_with("res://assets/interiors/"): return "architecture"
	if path.begins_with("res://assets/env/") or path.begins_with("res://assets/terrain/") or path.begins_with("res://assets/wild/"): return "environment"
	return "default"

static func _eligible(material: Material) -> bool:
	if not material is BaseMaterial3D: return false
	var m := material as BaseMaterial3D
	return (m.next_pass == null and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED
		and m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]
		and not m.emission_enabled and not m.refraction_enabled)

# The custom shader represents the simple, opaque GLTF material path only.
# Everything else keeps the previous safe local BaseMaterial3D duplicate.
# In particular no alpha-scissor/hash, triplanar, packed ORM, special depth,
# emission, roughness/AO texture, or custom ShaderMaterial is replaced.
static func _paintable(m: BaseMaterial3D) -> bool:
	return (m is StandardMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
		and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and m.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		and not m.no_depth_test and not m.disable_ambient_light and not m.disable_fog
		and not m.disable_receive_shadows and not m.shadow_to_opacity
		and not m.albedo_texture_force_srgb and not m.albedo_texture_msdf
		and m.metallic <= 0.05 and m.metallic_texture == null and m.roughness_texture == null
		and not m.emission_enabled and (not m.normal_enabled or m.normal_texture != null)
		and not m.rim_enabled and not m.clearcoat_enabled and not m.anisotropy_enabled
		and not m.ao_enabled and not m.heightmap_enabled and not m.subsurf_scatter_enabled
		and not m.subsurf_scatter_transmittance_enabled and not m.backlight_enabled and not m.refraction_enabled
		and not m.detail_enabled and not m.uv1_triplanar and not m.uv2_triplanar
		and not m.grow and not m.fixed_size and not m.use_point_size and not m.use_particle_trails
		and not m.proximity_fade_enabled and m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED
		and m.texture_filter in [BaseMaterial3D.TEXTURE_FILTER_LINEAR, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC])

func _paint_shader(source: BaseMaterial3D) -> Shader:
	# Compile a bounded set of literal shader variants preserving the source's
	# cull, filter and wrap settings. No per-object shader compilation or
	# shader-string generation from asset data.
	var key := "%s:%s:%s" % [source.cull_mode, source.texture_filter, source.texture_repeat]
	if not shaders.has(key):
		var cull: String = ["cull_back", "cull_front", "cull_disabled"][source.cull_mode]
		var filter: String = {
			BaseMaterial3D.TEXTURE_FILTER_LINEAR: "filter_linear",
			BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: "filter_linear_mipmap",
			BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: "filter_linear_mipmap_anisotropic",
		}[source.texture_filter]
		var repeat := "repeat_enable" if source.texture_repeat else "repeat_disable"
		var shader := Shader.new()
		shader.code = PAINT_SHADER.code.replace("cull_back", cull).replace("filter_linear_mipmap", filter).replace("repeat_disable", repeat)
		shaders[key] = shader
	return shaders[key]

func _paint_variant(source: BaseMaterial3D, profile: String, params: Array) -> ShaderMaterial:
	var styled := ShaderMaterial.new()
	styled.shader = _paint_shader(source)
	styled.render_priority = source.render_priority
	styled.set_shader_parameter("source_albedo", source.albedo_texture)
	styled.set_shader_parameter("source_tint", source.albedo_color)
	styled.set_shader_parameter("use_vertex_color", source.vertex_color_use_as_albedo)
	styled.set_shader_parameter("srgb_vertex_color", source.vertex_color_is_srgb)
	styled.set_shader_parameter("uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
	styled.set_shader_parameter("uv_offset", Vector2(source.uv1_offset.x, source.uv1_offset.y))
	styled.set_shader_parameter("has_normal", source.normal_enabled)
	styled.set_shader_parameter("source_normal", source.normal_texture)
	styled.set_shader_parameter("normal_strength", source.normal_scale * float(params[0]))
	styled.set_shader_parameter("surface_roughness", clampf(lerpf(source.roughness, float(params[2]), 0.60), 0.34, 0.86))
	styled.set_shader_parameter("surface_metallic", source.metallic)
	styled.set_shader_parameter("paint_chroma", float(params[1]) * 1.18)
	styled.set_shader_parameter("paint_strength", 0.78 if profile == "animal" else 0.72)
	return styled

func _variant(source: BaseMaterial3D, profile: String, allow_paint := true) -> Material:
	# ShipPaint and Human can subsequently reskin those asset families and
	# still need a BaseMaterial3D. The original custom ship/character shaders
	# already implement the corresponding cartoon style. An existing override
	# may also belong to a game system that mutates BaseMaterial properties.
	var paint := allow_paint and profile not in ["ship", "people"] and _paintable(source)
	var id := str(source.get_instance_id()) + ":" + profile + (":paint" if paint else ":base")
	var params: Array = STYLE_PROFILE.get(profile, STYLE_PROFILE.default)
	if variants.has(id):
		var entry: Dictionary = variants[id]
		if entry.source.get_ref() == source: return entry.style
		variants.erase(id)
	if paint:
		var painted := _paint_variant(source, profile, params)
		_remember(id, source, painted)
		return painted
	# Unsupported families keep the prior non-destructive built-in diffuse toon
	# response, with their exact texture/alpha/vertex settings unchanged.
	var styled := source.duplicate(false) as BaseMaterial3D
	styled.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	styled.specular_mode = BaseMaterial3D.SPECULAR_TOON if source.metallic >= float(params[3]) else BaseMaterial3D.SPECULAR_DISABLED
	styled.roughness = clampf(lerpf(source.roughness, float(params[2]), 0.60), 0.34, 0.86)
	styled.normal_scale = source.normal_scale * float(params[0])
	var c := source.albedo_color
	var lum := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	styled.albedo_color = Color(clampf(lum + (c.r - lum) * float(params[1]), 0.0, 1.0),
		clampf(lum + (c.g - lum) * float(params[1]), 0.0, 1.0),
		clampf(lum + (c.b - lum) * float(params[1]), 0.0, 1.0), c.a)
	_remember(id, source, styled)
	return styled

func _remember(id: String, source: BaseMaterial3D, styled: Material) -> void:
	# Bound retained variants across repeated port/scene changes. Existing
	# applied instances keep their own resource reference if cache is evicted.
	if variants.size() >= CACHE_CAP:
		variants.erase(variants.keys()[0])
	variants[id] = {"source": weakref(source), "style": styled}

func _apply(node: MeshInstance3D) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree(): return
	var id := node.get_instance_id()
	var source_path := _source_path(node)
	if records.has(id) or source_path.is_empty() or node.material_overlay != null: return
	var profile := style_profile(source_path)
	var row := {"node": weakref(node), "mesh": weakref(node.mesh), "surfaces": []}
	if node.material_override != null:
		var original := node.material_override
		if not _eligible(original): return
		var styled := _variant(original as BaseMaterial3D, profile, false)
		row["override_original"] = original
		row["override_style"] = styled
		node.material_override = styled
	else:
		for idx in node.mesh.get_surface_count():
			var old := node.get_surface_override_material(idx)
			var original := old if old != null else node.mesh.surface_get_material(idx)
			if not _eligible(original): continue
			var styled := _variant(original as BaseMaterial3D, profile, old == null)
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

