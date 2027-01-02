extends SceneTree
func _initialize():
	var args=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	# Exact miniature adapter supplies source-derived L/R pixel calibration and immutable candidate identity.
	if args.size()!=7 or args[1].length()!=64 or args[2].length()!=64 or args[3].length()!=64 or FileAccess.get_sha256(args[0])!=args[1]:
		quit(2);return
	var left_expected=float(args[4])
	var right_expected=float(args[5])
	var source_tolerance=float(args[6])
	if not is_finite(left_expected) or not is_finite(right_expected) or not is_finite(source_tolerance) or minf(left_expected,right_expected)<=0.0 or source_tolerance<=0.0 or source_tolerance>=minf(left_expected,right_expected):
		quit(2);return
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
	var groups={"Idle":["head"],"Walk":["foot_L","foot_R"],"Run":["foot_L","foot_R"],"Peck":["head"],"Alert":["head"],"Fly_Takeoff":["wing_tip_L","wing_tip_R"],"Fly_Flap":["wing_tip_L","wing_tip_R"],"Fly_Glide":["wing_tip_L","wing_tip_R"],"Fly_Land":["wing_tip_L","wing_tip_R"],"Flee_Start":["wing_tip_L","wing_tip_R"]}
	var loops=["Idle","Walk","Run","Fly_Flap","Fly_Glide"]
	var rows=[]
	var failed=0
	var deployed=0.0
	var left_measured=0.0
	var right_measured=0.0
	var shoulder_l=sk.find_bone("wing_shoulder_L")
	var shoulder_r=sk.find_bone("wing_shoulder_R")
	if shoulder_l<0 or shoulder_r<0:quit(2);return
	for clip in groups:
		if not ap.has_animation(clip):
			failed+=1;continue
		var a=ap.get_animation(clip)
		a.loop_mode=Animation.LOOP_NONE
		var ids=[]
		for n in groups[clip]:
			var idx=sk.find_bone(n)
			if idx<0:
				quit(2);return
			ids.append(idx)
		ap.play(clip);ap.advance(0.0)
		sk.force_update_all_bone_transforms()
		var start=[]
		var prev=[]
		var max_move=[]
		var max_step=0.0
		for idx in ids:
			var now=sk.get_bone_global_pose(idx)
			start.append(now);prev.append(now);max_move.append(0.0)
		var steps=int(ceil(a.length*120))
		for k in range(steps):
			ap.advance(a.length/steps);sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var now=sk.get_bone_global_pose(ids[i])
				var pos_move=now.origin.distance_to(start[i].origin)
				var ang=now.basis.orthonormalized().get_rotation_quaternion().angle_to(start[i].basis.orthonormalized().get_rotation_quaternion())
				max_move[i]=maxf(max_move[i],maxf(pos_move,ang*.01))
				max_step=maxf(max_step,now.origin.distance_to(prev[i].origin));prev[i]=now
		var seam=0.0
		var least=INF
		for i in range(ids.size()):
			seam=maxf(seam,prev[i].origin.distance_to(start[i].origin))
			least=minf(least,max_move[i])
		if clip=="Fly_Glide":
			deployed=absf(prev[0].origin.x-prev[1].origin.x)
			left_measured=prev[0].origin.x-sk.get_bone_global_pose(shoulder_l).origin.x
			right_measured=sk.get_bone_global_pose(shoulder_r).origin.x-prev[1].origin.x
		var ok=(least>.00005 or clip=="Fly_Glide") and max_step<.035 and (clip not in loops or seam<.001)
		if not ok:failed+=1
		rows.append({"clip":clip,"driven_bones":ids.size(),"minimum_motion":least,"max_step_m":max_step,"seam_m":seam,"pass":ok})
	var source_fit=(left_measured>0.0 and right_measured>0.0 and absf(left_measured-left_expected)<=source_tolerance and absf(right_measured-right_expected)<=source_tolerance)
	if not source_fit:failed+=1
	print(JSON.stringify({"engine":Engine.get_version_info().string,"engine_hash":Engine.get_version_info().hash,"bones":sk.get_bone_count(),"rows":rows,"deployed_wing_span_m":deployed,"source_span_pass":source_fit,"source_sha256":args[2],"profile_sha256":args[3],"candidate_sha256":FileAccess.get_sha256(args[0]),"left_expected_m":left_expected,"right_expected_m":right_expected,"left_measured_m":left_measured,"right_measured_m":right_measured,"source_tolerance_m":source_tolerance,"failures":failed}))
	# Free imported scene before engine shutdown. No render approval asserted.
	root.remove_child(scene)
	scene.queue_free()
	await process_frame
	state=null
	doc=null
	await process_frame
	quit(0 if failed==0 else 1)
