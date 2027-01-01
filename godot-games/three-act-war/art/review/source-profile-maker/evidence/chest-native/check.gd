extends SceneTree
func _initialize()->void:
 var bad=false
 for a in OS.get_cmdline_user_args():
  var doc=GLTFDocument.new()
  var st=GLTFState.new()
  if doc.append_from_file(a,st)!=OK:
   bad=true
   continue
  var root=doc.generate_scene(st)
  var meshes=root.find_children("*","MeshInstance3D",true,false)
  var bones=root.find_children("*","Skeleton3D",true,false)
  var tris=0
  var textured=false
  var skin_count=0
  for mesh in meshes:
   if mesh.skin!=null:skin_count+=1
   for i in range(mesh.mesh.get_surface_count()):
    tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
    var m=mesh.mesh.surface_get_material(i)
    if m is BaseMaterial3D and m.albedo_texture!=null:textured=true
  print("IMPORT ",a," meshes=",meshes.size()," joints=",bones[0].get_bone_count() if bones.size()==1 else -1," skins=",skin_count," tris=",tris," textured=",textured)
  if meshes.size()!=1 or bones.size()!=1 or bones[0].get_bone_count()!=1 or skin_count!=1 or not textured:bad=true
  root.free()
 quit(1 if bad else 0)
