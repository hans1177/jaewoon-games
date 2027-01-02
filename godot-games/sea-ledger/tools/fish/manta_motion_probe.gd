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
	var names=["wing_l_0_outer","wing_l_1_outer","wing_l_2_outer","wing_r_0_outer","wing_r_1_outer","wing_r_2_outer","tail","cephalic_l","cephalic_r"]
	var ids:Array[int]=[]
	for n in names:
		var idx=sk.find_bone(n)
		if idx<0:
			quit(1);return
		ids.append(idx)
	var rows=[]
	if sk.get_bone_count()!=20:
		quit(1);return
	var failed=0
	var endpoints={}
	for clip in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Swim_Start","Swim_Stop","Turn_L","Turn_R","Feed","Alert","Flee_Start","Surface","Dive"]:
		if not ap.has_animation(clip):
			failed+=1;continue
		var a=ap.get_animation(clip)
		var loop=clip in ["Idle","Idle_Look","Swim_Slow","Swim_Fast","Feed"]
		a.loop_mode=Animation.LOOP_NONE
		ap.play(clip,0.0,1.0)
		ap.advance(0.)
		sk.force_update_all_bone_transforms()
		var start=[]
		for id in ids:start.append(sk.get_bone_global_pose(id).origin)
		var prev=start.duplicate()
		var start_rot=[]
		for id in ids:start_rot.append(sk.get_bone_global_pose(id).basis.get_rotation_quaternion())
		var lobe_motion=[0.,0.]
		var max_step=0.0
		var max_spans=[]
		for id in ids:max_spans.append(0.0)
		var steps=int(ceil(a.length*120))
		for k in range(steps):
			ap.advance(a.length/steps)
			sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var v=sk.get_bone_global_pose(ids[i]).origin
				max_step=maxf(max_step,v.distance_to(prev[i]))
				max_spans[i]=maxf(max_spans[i],v.distance_to(start[i]))
				prev[i]=v
				if i>=7:lobe_motion[i-7]=maxf(lobe_motion[i-7],sk.get_bone_global_pose(ids[i]).basis.get_rotation_quaternion().angle_to(start_rot[i]))
		var seam=0.
		for i in range(ids.size()):seam=maxf(seam,prev[i].distance_to(start[i]))
		var min_wing=INF
		for i in range(6):min_wing=minf(min_wing,max_spans[i])
		var ok=lobe_motion.min()>.005 and min_wing>.0005 and max_step<.035 and (not loop or seam<.001)
		if not ok:failed+=1
		rows.append({"clip":clip,"cephalic_min_rotation":lobe_motion.min(),"max_step_120hz":max_step,"all_six_wing_min_motion":min_wing,"seam_distance":seam,"pass":ok})
		endpoints[clip]={"begin":start,"end":prev}
	var joins=[]
	for pair in [["Swim_Start","Swim_Slow"],["Swim_Slow","Swim_Stop"]]:
		var seam=0.
		for i in range(ids.size()):seam=maxf(seam,endpoints[pair[0]].end[i].distance_to(endpoints[pair[1]].begin[i]))
		joins.append({"transition":pair,"distance":seam,"pass":seam<.001})
		if seam>=.001:failed+=1
	print(JSON.stringify({"engine":"Godot 4.3 native","clip_rows":rows,"transition_rows":joins,"failures":failed}))
	scene.queue_free()
	quit(0 if failed==0 else 1)
