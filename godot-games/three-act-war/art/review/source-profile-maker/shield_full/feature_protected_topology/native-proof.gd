extends SceneTree
func _initialize():
	call_deferred("run")
func load_model(path:String):
	var d=GLTFDocument.new()
	var st=GLTFState.new()
	if d.append_from_file(path,st)!=OK:return {"error":"import"}
	var model=d.generate_scene(st)
	root.add_child(model)
	var tris={}
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	var sk=model.find_children("*","Skeleton3D",true,false)
	var ap=model.find_children("*","AnimationPlayer",true,false)
	var cl={}
	for a in ap[0].get_animation_list():cl[a]=ap[0].get_animation(a).get_track_count()
	var shape_count=0
	for m in meshes:
		var t=0
		for i in range(m.mesh.get_surface_count()):
			var arr=m.mesh.surface_get_arrays(i)
			t+=arr[Mesh.ARRAY_INDEX].size()/3
		tris[String(m.name)]=t
		shape_count+=m.mesh.get_blend_shape_count()
	var result={"tris":tris,"meshes":meshes.size(),"bones":sk[0].get_bone_count(),"clips":cl,"shapes":shape_count}
	model.queue_free()
	return result
func run():
	var a=load_model("res://original.glb")
	var b=load_model("res://fixture.glb")
	var changes={}
	for k in a.tris:
		if a.tris[k]!=b.tris.get(k,-1):changes[k]=[a.tris[k],b.tris.get(k,-1)]
	var ok=a.meshes==31 and b.meshes==31 and a.bones==17 and b.bones==17 and a.clips==b.clips and a.shapes==0 and b.shapes==0 and changes.size()==1
	for k in changes:ok=ok and changes[k]==[3621,3980]
	print("PROTECTED_NATIVE_RESULT "+JSON.stringify({"ok":ok,"mesh_count":b.meshes,"joints":b.bones,"body_clips":b.clips,"changes":changes,"morphs":b.shapes,"raster":false}))
	quit(0 if ok else 4)
