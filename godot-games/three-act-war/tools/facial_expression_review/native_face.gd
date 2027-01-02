extends SceneTree
const NAMES := ["blink_left","blink_right","brow_down_left","brow_down_right","smile_corner_pull","mouth_open"]
var fails := 0
func check(ok:bool, msg:String) -> void:
	if not ok:
		fails+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(2)
		return
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	check(doc.append_from_file(args[0],state)==OK,"import")
	var model:=doc.generate_scene(state)
	root.add_child(model)
	var mesh_node: MeshInstance3D
	if model is MeshInstance3D:
		mesh_node=model
	else:
		mesh_node=model.find_children("*","MeshInstance3D",true,false)[0]
	var mesh: ArrayMesh=mesh_node.mesh
	check(mesh.get_blend_shape_count()==6,"shape count")
	var shapes:={}
	for i in mesh.get_blend_shape_count():
		shapes[String(mesh.get_blend_shape_name(i))]=i
	for name in NAMES:
		check(shapes.has(name),"missing shape "+name)
	var imported: ImporterMesh=state.get_meshes()[0].mesh
	var max_mov := {}
	for name in NAMES:max_mov[name]=0.0
	for i in imported.get_surface_count():
		var arrays:=imported.get_surface_arrays(i)
		var base:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		check(imported.get_blend_shape_count()==6,"surface shape count")
		for name in NAMES:
			var vv:PackedVector3Array=imported.get_surface_blend_shape_arrays(i,shapes[name])[Mesh.ARRAY_VERTEX]
			check(vv.size()==base.size(),"native shape vertices length")
			for k in vv.size():
				check(vv[k].is_finite(),"nonfinite native expression")
				# Godot GLTF import stores normalized blend-shape vertices.
				var diff:=vv[k].distance_to(base[k]) if imported.get_blend_shape_mode()==Mesh.BLEND_SHAPE_MODE_NORMALIZED else vv[k].length()
				max_mov[name]=maxf(max_mov[name],diff)
	for name in NAMES:
		check(float(max_mov[name])>0.001,"native vertex delta missing "+name)
	print("NATIVE blendshape movement ", max_mov)
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	check(player.has_animation("face_expression_review"),"animation missing")
	var a:=player.get_animation("face_expression_review")
	var n:=0
	for t in a.get_track_count():
		if a.track_get_type(t)==Animation.TYPE_BLEND_SHAPE:n+=1
	check(n==6,"expected six native blendshape tracks")
	player.play("face_expression_review")
	player.advance(0.0)
	var probes:=[ [0.0,[0,0,0,0,0,0]], [.18,[1,1,0,0,0,0]], [.8,[0,0,0,0,1,0]], [1.4,[0,0,1,1,0,0]], [2.0,[0,0,0,0,0,1]], [2.8,[0,0,0,0,0,0]] ]
	for probe in probes:
		player.seek(probe[0],true)
		var got:=[]
		for name in NAMES:
			got.append(mesh_node.get_blend_shape_value(shapes[name]))
		for i in NAMES.size():
			check(absf(float(got[i])-float(probe[1][i]))<0.0001,"value mismatch "+str(probe[0])+" "+NAMES[i])
		print("NATIVE weights ",probe[0]," ",got)
	print("FACE_EXPRESSION_FAILURES=",fails," native_tracks=",n)
	quit(1 if fails else 0)
