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
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	if aps.size()!=1 or sks.size()!=1 or meshes.size()!=4:
		print("missing native instances ",aps.size()," ",sks.size()," ",meshes.size());quit(1);return
	var ap:AnimationPlayer=aps[0]
	var sk:Skeleton3D=sks[0]
	var upper=sk.find_bone("upper_valve_hinge")
	var lower=sk.find_bone("lower_valve_hinge")
	if upper<0 or lower<0:
		quit(1);return
	var rows=[]
	var failures=0
	var ends={}
	for clip in ["Idle","Open","Inspect_Open","Close","Alert_Close"]:
		if not ap.has_animation(clip):
			failures+=1;continue
		var anim=ap.get_animation(clip)
		anim.loop_mode=Animation.LOOP_NONE
		ap.play(clip);ap.advance(0.)
		var prev=0.
		var start=0.
		var maximum=0.
		var minimum=INF
		var maxstep=0.
		var hinge_drift=0.
		var lower_drift=0.
		var steps=int(ceil(anim.length*120))
		for k in range(steps+1):
			if k>0:ap.advance(anim.length/steps)
			sk.force_update_all_bone_transforms()
			var q=sk.get_bone_pose_rotation(upper)
			var angle=rad_to_deg(q.get_angle())
			if angle>180.:angle=360.-angle
			if k==0:start=angle
			else:maxstep=maxf(maxstep,absf(angle-prev))
			maximum=maxf(maximum,angle);minimum=minf(minimum,angle);prev=angle
			hinge_drift=maxf(hinge_drift,sk.get_bone_global_pose(upper).origin.length())
			lower_drift=maxf(lower_drift,sk.get_bone_pose_rotation(lower).get_angle())
		var expected={"Idle":[4,4,6],"Open":[4,26,26],"Inspect_Open":[26,26,28],"Close":[26,4,26],"Alert_Close":[26,4,26]}[clip]
		var ok=absf(start-expected[0])<.15 and absf(prev-expected[1])<.15 and absf(maximum-expected[2])<.15 and minimum>=3.8 and maxstep<2 and hinge_drift<.00001 and lower_drift<.00001
		if not ok:failures+=1
		rows.append({"clip":clip,"start_deg":start,"end_deg":prev,"min_deg":minimum,"max_deg":maximum,"max_step_120hz_deg":maxstep,"hinge_drift_m":hinge_drift,"lower_rotation_rad":lower_drift,"pass":ok})
		ends[clip]=[start,prev]
	for pair in [["Idle","Open"],["Open","Inspect_Open"],["Inspect_Open","Close"],["Close","Idle"]]:
		if absf(ends[pair[0]][1]-ends[pair[1]][0])>.15:failures+=1
	print(JSON.stringify({"engine":Engine.get_version_info().string,"meshes":meshes.size(),"bones":sk.get_bone_count(),"rows":rows,"failures":failures}))
	quit(0 if failures==0 else 1)
