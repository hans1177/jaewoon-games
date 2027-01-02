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
	var n=load_model("res://near.glb")
	var f=load_model("res://far.glb")
	var ok=a.meshes==31 and n.meshes==31 and f.meshes==31 and a.bones==17 and n.bones==17 and f.bones==17 and a.clips==n.clips and a.clips==f.clips and a.shapes==0 and n.shapes==0 and f.shapes==0
	var changes={}
	for label in ["near","far"]:
		var b=n if label=="near" else f
		var diff={}
		for k in a.tris:
			if a.tris[k]!=b.tris.get(k,-1):diff[k]=[a.tris[k],b.tris.get(k,-1)]
		ok=ok and diff.size()==1 and diff.get("CC0 fitted head")==[3621,9056 if label=="near" else 7158]
		changes[label]=diff
	print("SOURCE_LODS_NATIVE_RESULT "+JSON.stringify({"ok":ok,"joint_count":17,"mesh_count":31,"body_clips":a.clips,"changes":changes,"morphs":0,"raster":false}))
	quit(0 if ok else 4)
