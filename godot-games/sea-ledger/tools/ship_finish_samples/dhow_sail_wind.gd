extends RefCounted
## Opt-in review: only derived source-hash-locked Dhow COLOR_0 contract.
const SHADER = preload("res://tools/ship_finish_samples/dhow_sail_wind.gdshader")
const CLOTH = preload("res://assets/env/one_cloth.webp")
const CLOTH_NORMAL = preload("res://assets/env/one_cloth_n.webp")
const SOURCE_NAME = "dhow_sails_sail"
static func apply(ship: Node3D, raw_path: String, wear := 0.86) -> ShaderMaterial:
    if not FileAccess.file_exists(raw_path) or FileAccess.get_sha256(raw_path)!="5387d75200ef7cb95309aec118ba45a64542647f4698dde231f24f81ae886242":
        return null
    var matches := ship.find_children(SOURCE_NAME,"MeshInstance3D",true,false)
    if matches.size()!=1:return null
    var mi := matches[0] as MeshInstance3D
    if mi.mesh==null or mi.mesh.get_surface_count()!=1:return null
    var arr := mi.mesh.surface_get_arrays(0)
    var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR]
    var bounds := mi.mesh.get_aabb()
    if colors.size()!=mi.mesh.surface_get_array_len(0) or mi.mesh.surface_get_array_index_len(0)!=2166 or (bounds.position-Vector3(-18.4,5.815,-0.246016)).length()>0.02:
        return null
    var src := mi.get_active_material(0) as StandardMaterial3D
    if src==null or src.albedo_texture!=null or src.normal_enabled or absf(src.roughness-0.88)>0.001:return null
    var n:=ShaderMaterial.new()
    n.shader=SHADER
    n.set_shader_parameter("source_tint",src.albedo_color)
    n.set_shader_parameter("source_roughness",src.roughness)
    n.set_shader_parameter("source_metallic",src.metallic)
    n.set_shader_parameter("source_specular",src.metallic_specular)
    n.set_shader_parameter("cloth_map",CLOTH)
    n.set_shader_parameter("cloth_normal",CLOTH_NORMAL)
    n.set_shader_parameter("wear_amount",clampf(wear,0.0,1.0))
    mi.set_surface_override_material(0,n)
    return n
