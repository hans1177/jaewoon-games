extends SceneTree
func _initialize():
	call_deferred("run")
func read_model(path:String):
	var d=GLTFDocument.new();var st=GLTFState.new()
	assert(d.append_from_file(path,st)==OK)
	var model=d.generate_scene(st);root.add_child(model)
	var data={}
	for m in model.find_children("*","MeshInstance3D",true,false):
		var arrays=[]
		for i in m.mesh.get_surface_count():arrays.append(m.mesh.surface_get_arrays(i))
		data[m.name]=arrays
	var sk=model.find_children("*","Skeleton3D",true,false)[0]
	var ap=model.find_children("*","AnimationPlayer",true,false)[0]
	var clips={}
	for clip in ap.get_animation_list():clips[clip]=[ap.get_animation(clip).get_track_count(),ap.get_animation(clip).length]
	var result={"meshes":data,"bones":sk.get_bone_count(),"clips":clips};model.queue_free();return result
func run():
	var a=read_model("res://before.glb");var b=read_model("res://after.glb")
	var ok=a.bones==17 and b.bones==17 and a.clips==b.clips and a.meshes.size()==31 and b.meshes.size()==31
	var normals=0;var maxang=0.0
	for k in a.meshes:
		var A=a.meshes[k];var B=b.meshes[k]
		ok=ok and A.size()==B.size()
		for s in A.size():
			for i in Mesh.ARRAY_MAX:
				if k=="CC0 fitted head" and i==Mesh.ARRAY_NORMAL:
					for v in A[s][i].size():
						if A[s][i][v].distance_to(B[s][i][v])>0.00001:
							normals+=1;maxang=max(maxang,rad_to_deg(A[s][i][v].angle_to(B[s][i][v])))
				elif k=="CC0 fitted head" and i==Mesh.ARRAY_TANGENT:
					# Importer-derived tangents may follow changed normals; not source geometry.
					pass
				else:ok=ok and A[s][i]==B[s][i]
	ok=ok and normals==59 and maxang<7.1
	print("NORMAL_NATIVE_RESULT "+JSON.stringify({"ok":ok,"native_edited_normals":normals,"max_angle_deg":maxang,"bones":a.bones,"clips":a.clips,"meshes":a.meshes.size(),"unchanged_other_surface_arrays":ok,"raster":false}))
	quit(0 if ok else 4)
