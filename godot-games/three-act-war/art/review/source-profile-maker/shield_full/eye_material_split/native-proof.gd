extends SceneTree
func _initialize():
	call_deferred("run")
func load_model(path:String):
	var doc=GLTFDocument.new()
	var st=GLTFState.new()
	if doc.append_from_file(path,st)!=OK:return {"error":"import"}
	var model=doc.generate_scene(st)
	root.add_child(model)
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	var skeletons=model.find_children("*","Skeleton3D",true,false)
	var player=model.find_children("*","AnimationPlayer",true,false)[0]
	var clips={}
	for n in player.get_animation_list():clips[n]=player.get_animation(n).get_track_count()
	var head=[]
	var headtex:Texture2D
	var same_texture=true
	var others={}
	for m in meshes:
		if String(m.name)=="CC0 fitted head":
			for i in range(m.mesh.get_surface_count()):
				var a=m.mesh.surface_get_arrays(i)
				var mat:StandardMaterial3D=m.mesh.surface_get_material(i)
				if headtex==null:headtex=mat.albedo_texture
				else:same_texture=same_texture and headtex==mat.albedo_texture
				head.append({"triangles":a[Mesh.ARRAY_INDEX].size()/3,"vertices":a[Mesh.ARRAY_VERTEX].size(),"roughness":mat.roughness,"metallic":mat.metallic,"specular":mat.metallic_specular,"texture":[mat.albedo_texture.get_width(),mat.albedo_texture.get_height()]})
		else:
			var t=0
			for i in range(m.mesh.get_surface_count()):t+=m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
			others[String(m.name)]=t
	var result={"head":head,"same_texture_resource":same_texture,"others":others,"meshes":meshes.size(),"bones":skeletons[0].get_bone_count(),"clips":clips}
	model.queue_free()
	return result
func run():
	var a=load_model("res://original.glb")
	var b=load_model("res://fixture.glb")
	var ok=a.meshes==31 and b.meshes==31 and a.bones==17 and b.bones==17 and a.clips==b.clips and a.others==b.others and a.head.size()==1 and b.head.size()==3 and b.same_texture_resource
	var tris=0
	var verts=0
	for i in range(b.head.size()):
		var v=b.head[i]
		tris+=v.triangles
		verts+=v.vertices
		ok=ok and v.texture==[1536,1792] and absf(v.roughness-(.72 if i==0 else .28))<.001 and v.metallic==0
	ok=ok and tris==a.head[0].triangles and verts==a.head[0].vertices and b.head[1].triangles==140 and b.head[2].triangles==140
	print("NATIVE_EYE_MATERIAL_RESULT "+JSON.stringify({"ok":ok,"baseline":a.head,"candidate":b.head,"same_texture":b.same_texture_resource,"unchanged_other_meshes":b.others.size(),"bones":b.bones,"clips":b.clips,"raster":false}))
	quit(0 if ok else 4)
