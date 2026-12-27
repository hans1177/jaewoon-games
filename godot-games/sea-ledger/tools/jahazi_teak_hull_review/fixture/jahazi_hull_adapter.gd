extends RefCounted
const PIN:="174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934"
const WALS:={4:{"node":"jahazi timber gunwale and ribs","count":1440,"indices":4320,"position_sha":"4ff5a009ec244ee68475f6f478fb455366a30ad7d0f36899a662f2234e5a55f0","index_sha":"f5a4f64ed2a331ca26a63bd4287d1a3592b97570d87782cf977fb934ab094a14","lookup_sha":"ab19c968b6a66e7018c1293ed8aaef50f510fc1780abea54154dc7cbe9233b04","height":2},11:{"node":"jahazi individual teak strakes and outer wooden wales","count":4608,"indices":13824,"position_sha":"9b4d937cb7755fa6cfed71bde3a4433c41f266d799bb0d314cff3af0a970ae07","index_sha":"39cdd5c3f93c190f7dbc8e7c54fd1eab00c618fc58384e7636bdf64ca027df2a","lookup_sha":"da955ca746e769928a93cb77c37c6a809d43e9b8b4e86c05665093fc48e3a114","height":5}}
const NODE:="jahazi joined curved outer hull planks"
const PINS:={"wood_Diffuse.jpg":"d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8","wood_Displacement.jpg":"921dc7d6e111df5a25e6d91601858eca0d0996c6af70e69f02bd62a7241bae3a","wood_Rough.jpg":"ef640502cec94bd2b6500e252891a778a7a721be16b5536d4efc9fe4d99b12aa"}
static func apply(model:Node3D,source:String)->bool:
	if not _preflight(model,source):return false
	return _apply_hull(model) and _apply_wale(model,4) and _apply_wale(model,11)

static func _preflight(model:Node3D,source:String)->bool:
	if not FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=PIN:return false
	for p in PINS:
		if FileAccess.get_sha256("res://"+p)!=PINS[p]:return false
	for id in WALS:
		if not _check_wale(model,id):return false
	return true

static func _apply_hull(model:Node3D)->bool:
	var hull:=model.find_child(NODE,true,false) as MeshInstance3D
	if hull==null or hull.mesh==null or hull.mesh.get_surface_count()!=1:return false
	var a:=hull.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_VERTEX].size()!=378 or a[Mesh.ARRAY_INDEX].size()!=1872:return false
	var old:=hull.get_active_material(0) as StandardMaterial3D
	if old==null or old.resource_name!="jahazi teak joined plank" or old.albedo_texture!=null:return false
	var m:=ShaderMaterial.new();m.shader=load("res://jahazi_teak.gdshader");m.set_shader_parameter("teak_base",old.albedo_color);m.set_shader_parameter("wood_diff",load("res://wood_Diffuse.jpg"));m.set_shader_parameter("wood_disp",load("res://wood_Displacement.jpg"));m.set_shader_parameter("wood_rough",load("res://wood_Rough.jpg"));hull.set_surface_override_material(0,m);return true

static func _sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func _check_wale(model:Node3D,id:int)->bool:
	var z:Dictionary=WALS[id];var m:=model.find_child(z.node,true,false) as MeshInstance3D
	if m==null or m.mesh==null or m.mesh.get_surface_count()!=1:return false
	var a:=m.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_VERTEX].size()!=z.count or a[Mesh.ARRAY_INDEX].size()!=z.indices:return false
	if a[Mesh.ARRAY_TEX_UV]!=null or a[Mesh.ARRAY_NORMAL]!=null:return false
	if _sha(a[Mesh.ARRAY_VERTEX].to_byte_array())!=z.position_sha or _sha(a[Mesh.ARRAY_INDEX].to_byte_array())!=z.index_sha:return false
	var old:=m.get_active_material(0) as StandardMaterial3D
	if old==null or old.resource_name!="jahazi gunwale oak" or old.albedo_texture!=null:return false
	return FileAccess.get_sha256("res://wood_profile_%d.bin"%id)==z.lookup_sha
static func _apply_wale(model:Node3D,id:int)->bool:
	var z:Dictionary=WALS[id];var m:=model.find_child(z.node,true,false) as MeshInstance3D
	var data:=FileAccess.get_file_as_bytes("res://wood_profile_%d.bin"%id)
	var tex:=ImageTexture.create_from_image(Image.create_from_data(1024,z.height,false,Image.FORMAT_RGBAF,data))
	var old:=m.get_active_material(0) as StandardMaterial3D
	var mat:=ShaderMaterial.new();mat.shader=load("res://jahazi_wale_grain.gdshader");mat.set_shader_parameter("timber_base",old.albedo_color);mat.set_shader_parameter("grain_profile",tex);mat.set_shader_parameter("wood_diff",load("res://wood_Diffuse.jpg"));mat.set_shader_parameter("wood_disp",load("res://wood_Displacement.jpg"));mat.set_shader_parameter("wood_rough",load("res://wood_Rough.jpg"));m.set_surface_override_material(0,mat);return true
