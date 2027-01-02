# Optional import/preview helper, not connected to game runtime.
# Godot4.3 GLTF importer reads UV2 but ignores emissive texCoord:1.
# StandardMaterial3D explicitly supports emission_on_uv2; use same embedded
# atlas and UV2 black mask outside iris. Never call on another model.
extends RefCounted
static func apply(root: Node) -> void:
 if root is MeshInstance3D:
  for i in range(root.mesh.get_surface_count()):
   var m=root.mesh.surface_get_material(i)
   assert(m is StandardMaterial3D)
   assert(m.albedo_texture!=null)
   m.emission_enabled=true
   m.emission_on_uv2=true
   m.emission_texture=m.albedo_texture
   m.emission=Color(0,0,0)
   m.emission_energy_multiplier=1.0
 for c in root.get_children():apply(c)
