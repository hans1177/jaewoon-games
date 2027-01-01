extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_file("res://fixture.glb",state)
	if err!=OK:
		print("IMPORT_FAIL ",err)
		quit(2)
		return
	var model=doc.generate_scene(state)
	root.add_child(model)
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	var skeletons=model.find_children("*","Skeleton3D",true,false)
	var players=model.find_children("*","AnimationPlayer",true,false)
	var head:MeshInstance3D
	var nonhead=0
	for m in meshes:
		if m.mesh.get_blend_shape_count()==6:
			head=m
		elif m.mesh.get_blend_shape_count()==0:
			nonhead+=1
	var ok=head!=null and meshes.size()==31 and nonhead==30 and skeletons.size()==1 and skeletons[0].get_bone_count()==17 and players.size()==1
	if not ok:
		print("STRUCTURE_FAIL ",meshes.size()," ",nonhead," ",skeletons.size()," ",players.size())
		quit(3)
		return
	var clips={}
	for key in players[0].get_animation_list():
		clips[key]=players[0].get_animation(key).get_track_count()
	ok=ok and clips=={"attack":7,"death":6,"hit":6,"idle":6,"walk":8}
	var imported:ImporterMesh
	for mi in state.get_meshes():
		if mi.mesh.get_blend_shape_count()==6:
			imported=mi.mesh
	var result={}
	var expected=["review_eye_left_closure","review_eye_right_closure","review_eyebrows_left_down","review_eyebrows_right_down","review_mouth_corner_puller","review_mouth_open"]
	if imported==null:
		quit(4)
		return
	var base:PackedVector3Array=imported.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(6):
		var name=String(head.mesh.get_blend_shape_name(i))
		var v:PackedVector3Array=imported.get_surface_blend_shape_arrays(0,i)[Mesh.ARRAY_VERTEX]
		var maxdelta=0.0
		var changed=0
		var finite=true
		ok=ok and v.size()==base.size() and name==expected[i]
		for k in range(v.size()):
			finite=finite and v[k].is_finite()
			var d=v[k].distance_to(base[k]) if imported.get_blend_shape_mode()==Mesh.BLEND_SHAPE_MODE_NORMALIZED else v[k].length()
			maxdelta=maxf(d,maxdelta)
			if d>0.0000005:changed+=1
		head.set_blend_shape_value(i,1.0)
		var set_ok=absf(head.get_blend_shape_value(i)-1.0)<0.00001
		head.set_blend_shape_value(i,0.0)
		ok=ok and finite and maxdelta>0.001 and set_ok and head.get_blend_shape_value(i)==0
		result[name]={"vertices":v.size(),"changed":changed,"max_native_movement_m":maxdelta,"set_reset":set_ok}
	print("NATIVE_EXPRESSION_RESULT "+JSON.stringify({"ok":ok,"mesh_count":meshes.size(),"unchanged_nonhead_count":nonhead,"joint_count":skeletons[0].get_bone_count(),"body_clip_tracks":clips,"shapes":result,"raster":false}))
	model.queue_free()
	quit(0 if ok else 5)
