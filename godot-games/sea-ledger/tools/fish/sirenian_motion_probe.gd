extends SceneTree
## Reuse actual native vertical tail playback for forked and single-paddle sirenians.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if args.size()!=2 or args[1] not in ["forked","rounded"] or doc.append_from_file(args[0],state)!=OK:
		quit(2);return
	var scene=doc.generate_scene(state)
	root.add_child(scene)
	await process_frame
	var aps=scene.find_children("*","AnimationPlayer",true,false)
	var sks=scene.find_children("*","Skeleton3D",true,false)
	if aps.size()!=1 or sks.size()!=1:
		quit(1);return
	var ap:AnimationPlayer=aps[0]
	var sk:Skeleton3D=sks[0]
	var ids:Array[int]=[]
	var names=["tail","pectoral_l","pectoral_r"]
	names.append_array(["fluke_l","fluke_r"] if args[1]=="forked" else ["fluke_paddle"])
	for bone in names:
		var id=sk.find_bone(bone)
		if id<0:
			quit(1);return
		ids.append(id)
	var rows=[]
	var ends={}
	var failures=0
	if sk.get_bone_count()!=(12 if args[1]=="forked" else 11) or sk.find_bone("dorsal")>=0:failures+=1
	for name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive"]:
		if not ap.has_animation(name):
			failures+=1;continue
		var anim=ap.get_animation(name)
		var loop=name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed"]
		anim.loop_mode=Animation.LOOP_NONE
		ap.play(name,0.,1.)
		ap.advance(0.)
		sk.force_update_all_bone_transforms()
		var start=[]
		var begin_rot=[]
		for id in ids:
			start.append(sk.get_bone_global_pose(id).origin)
			begin_rot.append(sk.get_bone_global_pose(id).basis.get_rotation_quaternion())
		var prev=start.duplicate()
		var prev_rot=begin_rot.duplicate()
		var motion=[]
		for id in ids:motion.append(0.)
		var ylo:float=start[0].y;var yhi:float=ylo;var xlo:float=start[0].x;var xhi:float=xlo
		var max_step=0.
		var max_angle=0.
		var steps=int(ceil(anim.length*120.0))
		for k in range(steps):
			ap.advance(anim.length/steps)
			sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var xf=sk.get_bone_global_pose(ids[i])
				var q=xf.basis.get_rotation_quaternion()
				max_step=maxf(max_step,xf.origin.distance_to(prev[i]))
				max_angle=maxf(max_angle,q.angle_to(prev_rot[i]))
				motion[i]=maxf(motion[i],q.angle_to(begin_rot[i]))
				prev[i]=xf.origin;prev_rot[i]=q
			ylo=minf(ylo,prev[0].y);yhi=maxf(yhi,prev[0].y)
			xlo=minf(xlo,prev[0].x);xhi=maxf(xhi,prev[0].x)
		var endpoint=0.;var rot_endpoint=0.
		for i in range(ids.size()):
			endpoint=maxf(endpoint,prev[i].distance_to(start[i]))
			rot_endpoint=maxf(rot_endpoint,prev_rot[i].angle_to(begin_rot[i]))
		var vertical_primary=(name not in ["Swim_Slow","Swim_Fast"]) or (yhi-ylo>3.0*maxf(.001,xhi-xlo))
		var min_fin=INF
		for i in range(1,ids.size()):min_fin=minf(min_fin,motion[i])
		var ok=vertical_primary and yhi-ylo>.001 and min_fin>.005 and max_step<.04 and max_angle<.15 and (not loop or endpoint<.001 and rot_endpoint<.002)
		if not ok:failures+=1
		rows.append({"clip":name,"tail_vertical_span":yhi-ylo,"tail_horizontal_span":xhi-xlo,"minimum_fin_rotation":min_fin,"max_position_step_120hz":max_step,"max_rotation_step_rad":max_angle,"loop_endpoint":endpoint,"loop_rotation":rot_endpoint,"pass":ok})
		ends[name]={"start":start,"end":prev,"start_rot":begin_rot,"end_rot":prev_rot}
	var joins=[]
	for pair in [["Swim_Start","Swim_Slow"],["Swim_Slow","Swim_Stop"]]:
		var dp=0.;var dr=0.
		for i in range(ids.size()):
			dp=maxf(dp,ends[pair[0]].end[i].distance_to(ends[pair[1]].start[i]))
			dr=maxf(dr,ends[pair[0]].end_rot[i].angle_to(ends[pair[1]].start_rot[i]))
		var ok=dp<.001 and dr<.002
		if not ok:failures+=1
		joins.append({"transition":pair,"position_delta":dp,"rotation_delta":dr,"pass":ok})
	var tris=0
	for mesh in scene.find_children("*","MeshInstance3D",true,false):
		for i in range(mesh.mesh.get_surface_count()):
			tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
	print(JSON.stringify({"engine":Engine.get_version_info().get("string","unknown"),"bone_count":sk.get_bone_count(),"triangles":tris,"clips":rows,"transitions":joins,"failures":failures,"native_render_verified":false,"production_activation":false}))
	scene.queue_free()
	quit(0 if failures==0 else 1)
