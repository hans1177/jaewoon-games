extends RefCounted
## Explicitly opt-in one-surface review. Not called by game runtime.
## Only accepts the exact source Dhow deck mesh shape and ordinary source material.
const DECK_NAME = "dhow_deck_darkwood"
const SHADER = preload("res://tools/ship_finish_samples/dhow_deck_finish.gdshader")
const WOOD = preload("res://assets/env/one_wood.webp")
const WOOD_NORMAL = preload("res://assets/env/one_wood_n.webp")

static func apply(ship: Node3D, wear_amount := 0.0) -> Dictionary:
    var matches: Array[MeshInstance3D] = []
    for node in ship.find_children("*", "MeshInstance3D", true, false):
        if node.name == DECK_NAME:
            matches.append(node as MeshInstance3D)
    if matches.size() != 1:
        return {"ok": false, "reason": "source deck name not unique"}
    var mi: MeshInstance3D = matches[0]
    if mi.mesh == null or mi.mesh.get_surface_count() != 1:
        return {"ok": false, "reason": "source surface mismatch"}
    var sz: Vector3 = mi.mesh.get_aabb().size
    var arr: Array = mi.mesh.surface_get_arrays(0)
    var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    if (sz - Vector3(12.0, 0.438, 7.876)).abs().length() > 0.01 or ix.size() != 36:
        return {"ok": false, "reason": "source mesh bounds/index count mismatch", "size": str(sz), "index_count": ix.size(), "vertices": verts.size()}
    var old: Material = mi.get_active_material(0)
    if not old is StandardMaterial3D:
        return {"ok": false, "reason": "source material no longer standard"}
    var src := old as StandardMaterial3D
    if src.albedo_texture != null or src.normal_enabled or src.emission_enabled or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or absf(src.roughness - 0.88) > 0.001 or absf(src.metallic) > 0.001:
        return {"ok": false, "reason": "source material already mapped or changed"}
    var n := ShaderMaterial.new()
    n.shader = SHADER
    n.set_shader_parameter("source_tint", src.albedo_color)
    n.set_shader_parameter("source_roughness", src.roughness)
    n.set_shader_parameter("source_metallic", src.metallic)
    n.set_shader_parameter("source_specular", src.metallic_specular)
    n.set_shader_parameter("wear_amount", clampf(wear_amount, 0.0, 1.0))
    n.set_shader_parameter("wood_map", WOOD)
    n.set_shader_parameter("wood_normal", WOOD_NORMAL)
    mi.set_surface_override_material(0, n)
    return {"ok": true, "mesh": String(mi.name), "surface": 0, "vertices": verts.size(), "index_count": ix.size(), "bounds": str(sz),
        "source_tint": str(src.albedo_color), "roughness": src.roughness, "metallic": src.metallic, "specular": src.metallic_specular, "wear_amount": clampf(wear_amount, 0.0, 1.0)}
