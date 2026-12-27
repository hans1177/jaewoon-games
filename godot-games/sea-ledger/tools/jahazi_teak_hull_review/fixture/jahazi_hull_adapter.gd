extends RefCounted
const PIN:="174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934"
const NODE:="jahazi joined curved outer hull planks"
const PINS:={"wood_Diffuse.jpg":"d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8","wood_Displacement.jpg":"921dc7d6e111df5a25e6d91601858eca0d0996c6af70e69f02bd62a7241bae3a","wood_Rough.jpg":"ef640502cec94bd2b6500e252891a778a7a721be16b5536d4efc9fe4d99b12aa"}
static func apply(model:Node3D,source:String)->bool:
	if not FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=PIN:return false
	for p in PINS:
		if FileAccess.get_sha256("res://"+p)!=PINS[p]:return false
	var hull:=model.find_child(NODE,true,false) as MeshInstance3D
	if hull==null or hull.mesh==null or hull.mesh.get_surface_count()!=1:return false
	var a:=hull.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_VERTEX].size()!=378 or a[Mesh.ARRAY_INDEX].size()!=1872:return false
	var old:=hull.get_active_material(0) as StandardMaterial3D
	if old==null or old.resource_name!="jahazi teak joined plank" or old.albedo_texture!=null:return false
	var m:=ShaderMaterial.new();m.shader=load("res://jahazi_teak.gdshader");m.set_shader_parameter("teak_base",old.albedo_color);m.set_shader_parameter("wood_diff",load("res://wood_Diffuse.jpg"));m.set_shader_parameter("wood_disp",load("res://wood_Displacement.jpg"));m.set_shader_parameter("wood_rough",load("res://wood_Rough.jpg"));hull.set_surface_override_material(0,m);return true
