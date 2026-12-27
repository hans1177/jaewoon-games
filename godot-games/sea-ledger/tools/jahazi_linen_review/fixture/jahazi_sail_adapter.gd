extends RefCounted
## Private exact-source cloth-only review, no live or runtime integration.
const PIN := "174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934"
const NODE := "jahazi large Swahili jahazi billowed lateen sail cloth"
const AO_PIN := "05076a86deb0d7e60e722f746339a2598c3449e4fc013ac4ad63edebf1f16420"
const RO_PIN := "734ad6718841a6e296aacaa6e9ee2e1686eed5f62bb8d71c915c5605e162bcb4"
static func apply(model: Node3D, source: String) -> bool:
	if not FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=PIN:return false
	if FileAccess.get_sha256("res://linen_AO.jpg")!=AO_PIN or FileAccess.get_sha256("res://linen_Rough.jpg")!=RO_PIN:return false
	var sail: MeshInstance3D=model.find_child(NODE,true,false) as MeshInstance3D
	if sail==null or sail.mesh==null or sail.mesh.get_surface_count()!=1:return false
	var arr:=sail.mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_VERTEX].size()!=528 or arr[Mesh.ARRAY_INDEX].size()!=2883:return false
	var old:=sail.get_active_material(0) as StandardMaterial3D
	if old==null or old.resource_name!="jahazi woven linen" or old.albedo_texture!=null:return false
	var mat:=ShaderMaterial.new()
	mat.shader=load("res://jahazi_linen.gdshader")
	mat.set_shader_parameter("linen_base",old.albedo_color)
	mat.set_shader_parameter("linen_ao",load("res://linen_AO.jpg"))
	mat.set_shader_parameter("linen_rough",load("res://linen_Rough.jpg"))
	sail.set_surface_override_material(0,mat)
	return true
