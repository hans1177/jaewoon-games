extends SceneTree
func _initialize():call_deferred("run")
func walk(n):
 if n is MeshInstance3D:
  for i in range(n.mesh.get_surface_count()):
   var m=n.mesh.surface_get_material(i)
   var uv=n.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]
   var p={}
   for d in m.get_property_list():
    if "emission" in d.name or "uv2" in d.name:
     var v=m.get(d.name)
     p[d.name]=str(v)
   print(n.name," uv2 ",str(uv.size()) if uv!=null else "NONE"," ",p)
 for c in n.get_children():walk(c)
func run():
 var d=GLTFDocument.new()
 var s=GLTFState.new()
 assert(d.append_from_file(ProjectSettings.globalize_path("res://output/knight_mount.glb"),s)==OK)
 var n=d.generate_scene(s)
 root.add_child(n)
 walk(n)
 quit()
