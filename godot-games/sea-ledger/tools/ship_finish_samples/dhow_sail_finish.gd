extends RefCounted
## Explicit opt-in, reviewed two triangular lateen sails only; no runtime caller.
const SAIL_NAME = "dhow_sails_sail"
const SHADER = preload("res://tools/ship_finish_samples/dhow_sail_finish.gdshader")
const CLOTH = preload("res://assets/env/one_cloth.webp")
const CLOTH_NORMAL = preload("res://assets/env/one_cloth_n.webp")
static func apply(ship: Node3D, wear_amount := 0.8) -> Dictionary:
    var matches: Array[MeshInstance3D] = []
    for node in ship.find_children("*", "MeshInstance3D", true, false):
        if node.name == SAIL_NAME: matches.append(node as MeshInstance3D)
    if matches.size() != 1: return {"ok":false,"reason":"source sail not unique"}
    var mi := matches[0]
    if mi.mesh == null or mi.mesh.get_surface_count() != 1: return {"ok":false,"reason":"source surface mismatch"}
    var bounds := mi.mesh.get_aabb()
    var arr := mi.mesh.surface_get_arrays(0)
    var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    if (bounds.position-Vector3(-18.4,5.815,-0.246016)).length()>0.02 or (bounds.size-Vector3(37.2,23.496,4.17139)).length()>0.02 or indices.size()!=2166:
        return {"ok":false,"reason":"source topology mismatch","bounds":str(bounds),"indices":indices.size()}
    if arr[Mesh.ARRAY_COLOR] != null or arr[Mesh.ARRAY_TEX_UV] != null: return {"ok":false,"reason":"source UV or vertex color changed"}
    var src := mi.get_active_material(0) as StandardMaterial3D
    if src==null or src.albedo_texture!=null or src.normal_enabled or src.vertex_color_use_as_albedo or src.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or absf(src.roughness-0.88)>0.001 or absf(src.metallic)>0.001:
        return {"ok":false,"reason":"source material changed"}
    var n := ShaderMaterial.new()
    n.shader=SHADER
    n.set_shader_parameter("source_tint",src.albedo_color)
    n.set_shader_parameter("source_roughness",src.roughness)
    n.set_shader_parameter("source_metallic",src.metallic)
    n.set_shader_parameter("source_specular",src.metallic_specular)
    n.set_shader_parameter("cloth_map",CLOTH)
    n.set_shader_parameter("cloth_normal",CLOTH_NORMAL)
    n.set_shader_parameter("wear_amount",clampf(wear_amount,0.0,1.0))
    mi.set_surface_override_material(0,n)
    return {"ok":true,"mesh":String(mi.name),"vertices":verts.size(),"indices":indices.size(),"bounds":str(bounds),"wear":wear_amount}
