extends RefCounted
const SHADER = preload("res://nau_v7m_review.gdshader")
const MODEL_SHA = "4852d26e04c983cf515f42e3b932b31473ba32562e2f40a9022d9d64a744b313"
const MAPS = {
 "source_atlas":"embedded0.jpg", "source_mr":"embedded1.jpg",
 "wood_diffuse":"wood_Diffuse.jpg", "wood_disp":"wood_Displacement.jpg",
 "wood_rough":"wood_Rough.jpg", "linen_ao":"linen_AO.jpg", "linen_rough":"linen_Rough.jpg"
}
const ROLES = {
 "galleon_body":0,"nau_sail_panels":1,"nau mizzen lateen cloth":2,
 "nau_long_hull_band_components":3,"nau_lower_centerline_keel_component":3,"nau_aft_rudder_plate":3,
 "nau_deck_surface_uv_islands":4,"nau_vertical_mast_spars":5,"nau_horizontal_sail_yards":5,
 "nau mizzen oak mast and lateen yard":5,"galleon_window_glow":6
}
var textures: Dictionary={}
func _texture(path: String) -> Texture2D:
 var im=Image.load_from_file("res://"+path)
 assert(im!=null and not im.is_empty())
 im.generate_mipmaps()
 return ImageTexture.create_from_image(im)
func init_maps():
 for k in MAPS:
  textures[k]=_texture(MAPS[k])
func apply(root: Node3D, cloth_back: bool=false) -> Array:
 assert(FileAccess.get_sha256("res://nau_v7m_review.glb")==MODEL_SHA)
 init_maps()
 var result:Array=[]
 var cloth_shader:Shader=null
 if cloth_back:
  cloth_shader=Shader.new();cloth_shader.code=SHADER.code.replace("render_mode cull_disabled,", "render_mode cull_back,")
 for n in root.find_children("*","MeshInstance3D",true,false):
  var node=n as MeshInstance3D
  var src=String(node.name)
  # Godot glTF sanitizes spaces to underscores in Node names; compare normalized name only.
  var found=""
  for k in ROLES:
   if src.replace(" ","_")==String(k).replace(" ","_"): found=k;break
  if found.is_empty(): continue
  var role:int=ROLES[found]
  var tr=root.global_transform.affine_inverse()*node.global_transform
  assert(tr.basis.is_equal_approx(Basis.IDENTITY))
  for surface in node.mesh.get_surface_count():
   var r=role
   if found=="galleon_body":
    assert(node.mesh.get_surface_count()==3)
    r=[0,7,8][surface]
   var m=ShaderMaterial.new();m.shader=cloth_shader if cloth_back and r==1 else SHADER
   m.set_shader_parameter("role",r);m.set_shader_parameter("source_offset",tr.origin)
   var atlas:bool=found!="nau mizzen lateen cloth" and found!="nau mizzen oak mast and lateen yard" and found!="galleon_window_glow"
   m.set_shader_parameter("use_atlas",atlas)
   if found=="nau mizzen lateen cloth":
    m.set_shader_parameter("source_factor",Color(.94,.86,.68,1).linear_to_srgb());m.set_shader_parameter("source_roughness",.92);m.set_shader_parameter("source_metallic",0.0)
   elif found=="nau mizzen oak mast and lateen yard":
    m.set_shader_parameter("source_factor",Color(.48,.28,.12,1).linear_to_srgb());m.set_shader_parameter("source_roughness",.92);m.set_shader_parameter("source_metallic",0.0)
   for k in textures:m.set_shader_parameter(k,textures[k])
   node.set_surface_override_material(surface,m)
   var arr=node.mesh.surface_get_arrays(surface)
   result.append({"name":found,"surface":surface,"role":r,"cloth_cull_back":cloth_back and r==1,"vertices":arr[Mesh.ARRAY_VERTEX].size(),"triangles":arr[Mesh.ARRAY_INDEX].size()/3})
 return result
