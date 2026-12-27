extends SceneTree
func _initialize():
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file("res://frigate_final_weathered_private.glb",st)==OK);var root=d.generate_scene(st);var result={}
 for mi in root.find_children("*","MeshInstance3D",true,false):
  for k in range(mi.mesh.get_surface_count()):
   var m=mi.mesh.surface_get_material(k)
   if m is StandardMaterial3D and not result.has(m.resource_name):
    var t={}
    for pair in [["albedo",m.albedo_texture],["normal",m.normal_texture],["roughness",m.roughness_texture]]:
     var tex=pair[1]
     if tex!=null:
      var im=tex.get_image();t[pair[0]]={"mipmaps":im.has_mipmaps(),"levels":im.get_mipmap_count(),"size":[im.get_width(),im.get_height()]}
    result[m.resource_name]={"texture_filter":m.texture_filter,"textures":t}
 var f=FileAccess.open("res://native_filter_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close();root.free();quit()
