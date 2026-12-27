extends SceneTree
func _initialize()->void:
	var doc:=GLTFDocument.new();var state:=GLTFState.new();assert(doc.append_from_file("res://jahazi.glb",state,64)==OK);var m:=doc.generate_scene(state);root.add_child(m)
	var out:Dictionary={}
	for name in ["jahazi timber gunwale and ribs","jahazi individual teak strakes and outer wooden wales"]:
		var z:=m.find_child(name,true,false) as MeshInstance3D;assert(z!=null);var a:=z.mesh.surface_get_arrays(0);var pp:Array=[];var ii:Array=[];for v in a[Mesh.ARRAY_VERTEX]:pp.append([v.x,v.y,v.z])
		for i in a[Mesh.ARRAY_INDEX]:ii.append(i)
		out[name]={"positions":pp,"indices":ii,"has_uv":a[Mesh.ARRAY_TEX_UV]!=null,"has_normals":a[Mesh.ARRAY_NORMAL]!=null}
	FileAccess.open("res://native_arrays.json",FileAccess.WRITE).store_string(JSON.stringify(out));quit()
