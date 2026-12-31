extends SceneTree
# Actual native source-specific otter rig proof: separate axial tail, webbed
# hind-foot paddling, 180-degree body roll and neutral transition endpoints.
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(2);return
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file(args[0],state)!=OK:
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
	for b in ["root","tail_tip","hind_l","hind_r","fore_l","fore_r","body"]:
		var id=sk.find_bone(b)
		if id<0:quit(2);return
		ids.append(id)
	var failures=0
	if sk.get_bone_count()!=12:failures+=1
	var rows=[]
	var ends={}
	var names=["Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive","Supine_Rest","Swim_Back","Roll_To_Back","Roll_To_Belly"]
	for name in names:
		if not ap.has_animation(name):failures+=1;continue
		var anim=ap.get_animation(name)
		var loop=name in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed","Supine_Rest","Swim_Back"]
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
		var roll_start:float=begin_local[0].angle_to(Quaternion.IDENTITY)
		var prev=start.duplicate();var prev_rot=begin_rot.duplicate()
		var motion=[]
		for id in ids:motion.append(0.)
		var max_step=0.;var max_angle=0.
		var roll_min=roll_start;var roll_max=roll_start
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
			var angle=sk.get_bone_pose_rotation(ids[0]).angle_to(Quaternion.IDENTITY)
			roll_min=minf(roll_min,angle);roll_max=maxf(roll_max,angle)
		var endpoint=0.;var rot_endpoint=0.
		for i in range(ids.size()):
			endpoint=maxf(endpoint,prev[i].distance_to(start[i]))
			rot_endpoint=maxf(rot_endpoint,prev_rot[i].angle_to(begin_rot[i]))
		var roll_end=sk.get_bone_pose_rotation(ids[0]).angle_to(Quaternion.IDENTITY)
		var swim_ok=name not in ["Swim_Slow","Swim_Fast","Swim_Back"] or (motion[1]>.12 and minf(motion[2],motion[3])>.12 and minf(motion[4],motion[5])>.02)
		var roll_ok=roll_max<.005
		if name in ["Supine_Rest","Swim_Back"]:roll_ok=roll_min>3.13 and roll_max<=3.15
		elif name=="Roll_To_Back":roll_ok=roll_start<.005 and roll_end>3.13 and motion[0]>3.13
		elif name=="Roll_To_Belly":roll_ok=roll_start>3.13 and roll_end<.005 and motion[0]>3.13
		var ok=swim_ok and roll_ok and max_step<.05 and max_angle<.15 and (not loop or endpoint<.002 and rot_endpoint<.003)
		if not ok:failures+=1
		rows.append({"clip":name,"tail_local_rotation":motion[1],"hind_l_local_rotation":motion[2],"hind_r_local_rotation":motion[3],"fore_l_local_rotation":motion[4],"fore_r_local_rotation":motion[5],"root_roll_start":roll_start,"root_roll_end":roll_end,"root_roll_min":roll_min,"root_roll_max":roll_max,"max_position_step_120hz":max_step,"max_rotation_step_rad":max_angle,"loop_endpoint":endpoint,"loop_rotation":rot_endpoint,"pass":ok})
		ends[name]={"start":start,"end":prev,"start_rot":begin_rot,"end_rot":prev_rot}
	var joins=[]
	for pair in [["Swim_Start","Swim_Slow"],["Swim_Slow","Swim_Stop"],["Roll_To_Back","Supine_Rest"],["Supine_Rest","Roll_To_Belly"]]:
		if not ends.has(pair[0]) or not ends.has(pair[1]):failures+=1;continue
		var dp=0.;var dr=0.
		for i in range(ids.size()):
			dp=maxf(dp,ends[pair[0]].end[i].distance_to(ends[pair[1]].start[i]))
			dr=maxf(dr,ends[pair[0]].end_rot[i].angle_to(ends[pair[1]].start_rot[i]))
		var ok=dp<.002 and dr<.003
		if not ok:failures+=1
		joins.append({"transition":pair,"position_delta":dp,"rotation_delta":dr,"pass":ok})
	var tris=0
	for mesh in scene.find_children("*","MeshInstance3D",true,false):
		for i in range(mesh.mesh.get_surface_count()):
			tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bone_count":sk.get_bone_count(),"triangles":tris,"clips":rows,"transitions":joins,"failures":failures,"native_render_verified":false,"production_activation":false}))
	scene.queue_free()
	quit(0 if failures==0 else 1)
