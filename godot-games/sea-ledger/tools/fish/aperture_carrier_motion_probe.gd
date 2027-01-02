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
	var a=scene.find_children("*","AnimationPlayer",true,false)
	var s=scene.find_children("*","Skeleton3D",true,false)
	if a.size()!=1 or s.size()!=1:
		quit(2);return
	var ap:AnimationPlayer=a[0]
	var sk:Skeleton3D=s[0]
	var groups={"Idle":["root","shell","body"],"Walk":["leg_left_outer_tip","leg_left_inner_tip","leg_right_outer_tip","leg_right_inner_tip"],"Run":["leg_left_outer_tip","leg_left_inner_tip","leg_right_outer_tip","leg_right_inner_tip"],"Turn_L":["leg_left_outer_tip","leg_right_inner_tip"],"Turn_R":["leg_right_outer_tip","leg_left_inner_tip"],"Claw_Display":["claw_left_jaw0","claw_right_jaw1"],"Probe":["antenna_left","antenna_right","eye_left","eye_right"],"Feed":["claw_left_jaw1","claw_right_jaw0"],"Retreat":["leg_left_inner_tip","leg_right_outer_tip"]}
	var loops=["Idle","Walk","Run","Claw_Display","Probe","Feed"]
	var rows=[]
	var failed=0
	for clip in groups:
		if not ap.has_animation(clip):
			failed+=1;continue
		var anim=ap.get_animation(clip)
		anim.loop_mode=Animation.LOOP_NONE
		var ids=[]
		for n in groups[clip]:
			var i=sk.find_bone(n)
			if i<0:
				quit(2);return
			ids.append(i)
		ap.play(clip);ap.advance(0.0);sk.force_update_all_bone_transforms()
		var first=[];var prev=[];var moves=[];var peak=0.0;var seam=0.0;var angle_seam=0.0
		for i in ids:
			var p=sk.get_bone_global_pose(i)
			first.append(p);prev.append(p);moves.append(0.)
		var count=int(ceil(anim.length*120))
		for j in range(count):
			ap.advance(anim.length/count);sk.force_update_all_bone_transforms()
			for k in range(ids.size()):
				var p=sk.get_bone_global_pose(ids[k])
				var angle=p.basis.orthonormalized().get_rotation_quaternion().angle_to(first[k].basis.orthonormalized().get_rotation_quaternion())
				moves[k]=maxf(moves[k],maxf(p.origin.distance_to(first[k].origin),angle*.01))
				peak=maxf(peak,p.origin.distance_to(prev[k].origin));prev[k]=p
		var least=INF
		for k in range(ids.size()):
			seam=maxf(seam,prev[k].origin.distance_to(first[k].origin))
			angle_seam=maxf(angle_seam,prev[k].basis.orthonormalized().get_rotation_quaternion().angle_to(first[k].basis.orthonormalized().get_rotation_quaternion()))
			least=minf(least,moves[k])
		var ok=least>.00003 and peak<.035 and (clip not in loops or (seam<.001 and angle_seam<.003))
		if not ok:failed+=1
		rows.append({"clip":clip,"pass":ok,"max_step_m":peak,"minimum_motion":least,"loop_seam_m":seam,"loop_angle_rad":angle_seam})
	var joins=[]
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bones":sk.get_bone_count(),"rows":rows,"transitions":joins,"failures":failed}))
	for child in scene.find_children("*","MeshInstance3D",true,false):child.mesh=null
	root.remove_child(scene);scene.free()
	await process_frame
	quit(0 if failed==0 else 1)
