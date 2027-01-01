extends SceneTree
func scan(root: Node, out: Dictionary):
	if root is MeshInstance3D:
		var mesh = root.mesh
		out.meshes += 1
		for i in range(mesh.get_surface_count()):
			var mat = mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var tex = mat.albedo_texture
				if tex != null:
					var size = tex.get_size()
					if size == Vector2(1024,256):
						out.detail += 1
					elif size == Vector2(1536,1792):
						out.original += 1
	if root is Skeleton3D:
		out.bones = root.get_bone_count()
	if root is AnimationPlayer:
		for key in root.get_animation_list():
			out.clips[key] = root.get_animation(key).get_track_count()
	for child in root.get_children():
		scan(child, out)
func read_gltf(path: String):
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_file(path,state)
	if err != OK:
		return {"error":err}
	var root = doc.generate_scene(state)
	var out = {"meshes":0,"detail":0,"original":0,"bones":0,"clips":{}}
	scan(root,out)
	root.free()
	return out
func _initialize():
	var a=read_gltf("res://original.glb")
	var b=read_gltf("res://fixture.glb")
	var ok=a.get("meshes")==31 and b.get("meshes")==31 and a.get("original")==31 and b.get("original")==28 and b.get("detail")==3 and a.get("bones")==17 and b.get("bones")==17 and a.get("clips")==b.get("clips") and a.get("clips").size()==5
	print("SCOPED_NATIVE_RESULT "+JSON.stringify({"ok":ok,"baseline":a,"fixture":b,"raster":false}))
	quit(0 if ok else 4)
