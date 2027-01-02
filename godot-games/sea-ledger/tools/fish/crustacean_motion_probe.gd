extends SceneTree
func _initialize():
	var args=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if args.size()!=1 or doc.append_from_file(args[0],state)!=OK:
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
	var groups={"Walk":[],"Antenna_Scan":["antenna_L_5","antenna_R_5"],"Claw_Display":["claw_L_finger","claw_R_finger"],"Tail_Flex":["abdomen_6","fan_2"],"Idle":["antenna_L_5","antenna_R_5"],"Alert":["antenna_L_5","antenna_R_5"]}
	for side in ["L","R"]:
		for n in range(1,5):
			groups.Walk.append("leg_%s%d_3"%[side,n])
	var rows=[]
	var failed=0
	for clip in groups:
		if not ap.has_animation(clip):
			failed+=1;continue
		var a=ap.get_animation(clip)
		a.loop_mode=Animation.LOOP_NONE
		var ids=[]
		for n in groups[clip]:
			var id=sk.find_bone(n)
			if id<0:
				quit(2);return
			ids.append(id)
		ap.play(clip);ap.advance(0.)
		sk.force_update_all_bone_transforms()
		var start=[]
		var prev=[]
		var max_dis=[]
		var max_step=0.
		for id in ids:
			var now=sk.get_bone_global_pose(id)
			start.append(now);prev.append(now);max_dis.append(0.)
		var steps=int(ceil(a.length*120))
		for k in range(steps):
			ap.advance(a.length/steps);sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var now=sk.get_bone_global_pose(ids[i])
				var dist=now.origin.distance_to(start[i].origin)
				var angle=now.basis.get_rotation_quaternion().angle_to(start[i].basis.get_rotation_quaternion())
				max_dis[i]=maxf(max_dis[i],maxf(dist,angle*.01))
				max_step=maxf(max_step,now.origin.distance_to(prev[i].origin));prev[i]=now
		var seam=0.
		var least=INF
		for i in range(ids.size()):
			seam=maxf(seam,prev[i].origin.distance_to(start[i].origin))
			least=minf(least,max_dis[i])
		var ok=least>.00005 and max_step<.035 and (clip=="Alert" or seam<.001)
		if not ok:failed+=1
		rows.append({"clip":clip,"driven_bones":ids.size(),"min_motion_combined_m":least,"max_step_m":max_step,"seam_distance_m":seam,"pass":ok})
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bones":sk.get_bone_count(),"rows":rows,"failures":failed}))
	quit(0 if failed==0 else 1)
