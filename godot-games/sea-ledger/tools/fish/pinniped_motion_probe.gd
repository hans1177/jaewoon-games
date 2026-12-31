extends SceneTree
func _initialize():
	var args=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var otariid=args.size()==2 and args[1]=="otariid"
	if (args.size()!=1 and not otariid) or doc.append_from_file(args[0],state)!=OK:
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
	for b in ["hind_tip","hind_l","hind_r","fore_l","fore_r","body"]:
		var id=sk.find_bone(b)
		if id<0:quit(2);return
		ids.append(id)
	var failures=0
	if sk.get_bone_count()!=12:failures+=1
	var rows=[]
	var ends={}
	var names=["Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive"]
	if not otariid:names.append_array(["Haul_Out","Prone_Scoot"])
	for name in names:
		if not ap.has_animation(name):failures+=1;continue
		var anim=ap.get_animation(name)
		var loop=name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed","Prone_Scoot"]
		anim.loop_mode=Animation.LOOP_NONE
		ap.play(name,0.,1.)
		ap.advance(0.)
		sk.force_update_all_bone_transforms()
		var start=[]
		var begin_rot=[]
		var begin_local=[]
		for id in ids:
			start.append(sk.get_bone_global_pose(id).origin)
			begin_rot.append(sk.get_bone_global_pose(id).basis.get_rotation_quaternion())
			begin_local.append(sk.get_bone_pose_rotation(id))
		var prev=start.duplicate()
		var prev_rot=begin_rot.duplicate()
		var motion=[]
		for id in ids:motion.append(0.)
		var xlo:float=start[0].x;var xhi:float=xlo;var ylo:float=start[0].y;var yhi:float=ylo
		var max_step=0.;var max_angle=0.
		var steps=int(ceil(anim.length*120.))
		for k in range(steps):
			ap.advance(anim.length/steps)
			sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var xf=sk.get_bone_global_pose(ids[i]);var q=xf.basis.get_rotation_quaternion()
				max_step=maxf(max_step,xf.origin.distance_to(prev[i]))
				max_angle=maxf(max_angle,q.angle_to(prev_rot[i]))
				motion[i]=maxf(motion[i],sk.get_bone_pose_rotation(ids[i]).angle_to(begin_local[i]))
				prev[i]=xf.origin;prev_rot[i]=q
			xlo=minf(xlo,prev[0].x);xhi=maxf(xhi,prev[0].x)
			ylo=minf(ylo,prev[0].y);yhi=maxf(yhi,prev[0].y)
		var endpoint=0.;var rot_endpoint=0.
		for i in range(ids.size()):
			endpoint=maxf(endpoint,prev[i].distance_to(start[i]))
			rot_endpoint=maxf(rot_endpoint,prev_rot[i].angle_to(begin_rot[i]))
		var swim_ok=name not in ["Swim_Slow","Swim_Fast"] or (xhi-xlo>3.*maxf(.001,yhi-ylo) and minf(motion[1],motion[2])>.08)
		if otariid and name in ["Swim_Slow","Swim_Fast"]:
			swim_ok=minf(motion[3],motion[4])>.2 and minf(motion[3],motion[4])>3.*maxf(motion[1],motion[2])
		var haul_ok=name not in ["Haul_Out","Prone_Scoot"] or (minf(motion[3],motion[4])>.08 and maxf(motion[1],motion[2])<.08 and motion[5]>.02)
		var ok=swim_ok and haul_ok and minf(motion[3],motion[4])>.005 and max_step<.04 and max_angle<.15 and (not loop or endpoint<.001 and rot_endpoint<.002)
		if not ok:failures+=1
		rows.append({"clip":name,"hind_tip_lateral_span":xhi-xlo,"hind_tip_vertical_span":yhi-ylo,"hind_l_local_rotation":motion[1],"hind_r_local_rotation":motion[2],"fore_l_local_rotation":motion[3],"fore_r_local_rotation":motion[4],"body_local_rotation":motion[5],"max_position_step_120hz":max_step,"max_rotation_step_rad":max_angle,"loop_endpoint":endpoint,"loop_rotation":rot_endpoint,"pass":ok})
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
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bone_count":sk.get_bone_count(),"triangles":tris,"clips":rows,"transitions":joins,"failures":failures,"native_render_verified":false,"production_activation":false}))
	scene.queue_free()
	quit(0 if failures==0 else 1)
