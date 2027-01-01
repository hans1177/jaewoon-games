extends RefCounted
# Optional review-only adapter after the original source equipment material assignment.
# Fail closed: exact source variant hash must already have been checked by the loader;
# only native two-surface shield visual node is allowed, never any other prop or mount/body.
const PIN="7be8f3b747f846aeab5bbce6424f6b58a9cc68fe66dfbf9785fc293f06abc2fc"
static func apply(visual:Node3D,verified_sha:String)->bool:
 if verified_sha!=PIN:return false
 var meshes=visual.find_children("*","MeshInstance3D",true,false)
 if meshes.size()!=2:return false
 var expected={"wood":287,"iron":1029};var replacements=[]
 for m in meshes:
  if not expected.has(str(m.name)) or m.mesh.get_surface_count()!=1:return false
  var a=m.mesh.surface_get_arrays(0);var mat=m.mesh.surface_get_material(0)
  if a[Mesh.ARRAY_VERTEX].size()!=expected[str(m.name)] or not mat is StandardMaterial3D or mat.albedo_texture==null:return false
  if mat.albedo_texture.get_width()!=1024 or mat.albedo_texture.get_height()!=1024:return false
  replacements.append([m,mat.duplicate()])
 for row in replacements:row[0].material_override=row[1]
 return true
