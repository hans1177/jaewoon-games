extends SceneTree
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(2);return
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file(args[0],state)!=OK:
		quit(2);return
	var scene=doc.generate_scene(state)
	if scene==null:
		quit(2);return
	root.add_child(scene)
	await process_frame
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	var triangles=0
	var uv_surfaces=0
	var normal_surfaces=0
	var albedo_surfaces=0
	var materials=0
	var textures=[]
	for instance in meshes:
		var mesh=instance.mesh
		for s in range(mesh.get_surface_count()):
			var arr=mesh.surface_get_arrays(s)
			triangles+=arr[Mesh.ARRAY_INDEX].size()/3
			if arr[Mesh.ARRAY_NORMAL]!=null and arr[Mesh.ARRAY_NORMAL].size()==arr[Mesh.ARRAY_VERTEX].size():
				normal_surfaces+=1
			if arr[Mesh.ARRAY_TEX_UV]!=null and arr[Mesh.ARRAY_TEX_UV].size()==arr[Mesh.ARRAY_VERTEX].size():
				uv_surfaces+=1
			var mat=mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				materials+=1
				if mat.albedo_texture!=null:
					albedo_surfaces+=1
					textures.append([mat.albedo_texture.get_width(),mat.albedo_texture.get_height()])
	var ok=meshes.size()==26 and normal_surfaces==26 and uv_surfaces==6 and materials==26 and albedo_surfaces==6 and triangles>0
	print(JSON.stringify({"engine":Engine.get_version_info().string,"mesh_instances":meshes.size(),"triangles":triangles,"normal_surfaces":normal_surfaces,"uv_surfaces":uv_surfaces,"materials":materials,"albedo_surfaces":albedo_surfaces,"texture_sizes":textures,"pass":ok}))
	quit(0 if ok else 1)
