extends SceneTree
## Optional standalone actual native playback report. No gameplay/CI/build gate.
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2:
		print("Usage: -- <absolute GLB path> <expected bone count>")
		quit(2); return
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_file(args[0],state)
	if err!=OK:
		print("GLTF import failed: ",err);quit(1);return
	var scene=doc.generate_scene(state)
	root.add_child(scene)
	await process_frame
	var aps=scene.find_children("*","AnimationPlayer",true,false)
	var sks=scene.find_children("*","Skeleton3D",true,false)
	if aps.size()!=1 or sks.size()!=1:
		quit(1);return
	var ap:AnimationPlayer=aps[0]
	var sk:Skeleton3D=sks[0]
	var tail=sk.find_bone("tail")
	var fails=0
	var rows=[]
	if tail<0 or sk.get_bone_count()!=int(args[1]):fails+=1
	for name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive"]:
		if not ap.has_animation(name):
			fails+=1; continue
		var anim=ap.get_animation(name)
		var loop=name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed"]
		anim.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		ap.play(name,0.0,1.0)
		ap.advance(0.0)
		sk.force_update_all_bone_transforms()
		var start=sk.get_bone_global_pose(tail).origin
		var lo=start.x
		var hi=start.x
		var max_delta=0.0
		for k in range(20):
			ap.advance(anim.length/20.0)
			sk.force_update_all_bone_transforms()
			var p=sk.get_bone_global_pose(tail).origin
			lo=minf(lo,p.x);hi=maxf(hi,p.x);max_delta=maxf(max_delta,p.distance_to(start))
		var ending=sk.get_bone_global_pose(tail).origin.distance_to(start)
		var ok=hi-lo>0.001 and max_delta>0.001 and (not loop or ending<0.001)
		if not ok:fails+=1
		rows.append({"clip":name,"nativeAdvanceSteps":20,"lateralSpanMeters":hi-lo,"maxTailDisplacementMeters":max_delta,"loopEndpointMeters":ending,"pass":ok})
	var tris=0;var mesh_count=0;var surfaces=0
	for mesh in scene.find_children("*","MeshInstance3D",true,false):
		mesh_count+=1
		for i in range(mesh.mesh.get_surface_count()):
			surfaces+=1;tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
	print(JSON.stringify({"model":args[0],"bones":sk.get_bone_count(),"meshCount":mesh_count,"surfaces":surfaces,"triangles":tris,"clips":rows,"failures":fails,"method":"actual AnimationPlayer.advance and bone global poses; not scene displacement or APK proof"}))
	scene.queue_free()
	quit(0 if fails==0 and rows.size()==13 else 1)
