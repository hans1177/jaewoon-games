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
	var groups={"Idle":["head"],"Walk":["foot_L","foot_R"],"Run":["foot_L","foot_R"],"Peck":["head"],"Alert":["head"],"Fly_Takeoff":["wing_tip_L","wing_tip_R"],"Fly_Flap":["wing_tip_L","wing_tip_R"],"Fly_Glide":["wing_tip_L","wing_tip_R"],"Fly_Land":["wing_tip_L","wing_tip_R"],"Flee_Start":["wing_tip_L","wing_tip_R"],"Swim_Stroke":["wing_tip_L","wing_tip_R"],"Swim_Glide":["wing_tip_L","wing_tip_R"],"Dive":["wing_tip_L","wing_tip_R"],"Surface":["wing_tip_L","wing_tip_R"]}
	var loops=["Idle","Walk","Run","Fly_Flap","Fly_Glide","Swim_Stroke","Swim_Glide"]
	var rows=[]
	var failed=0
	var deployed=0.0
	var tilts={}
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
		ap.stop();ap.play(clip);ap.seek(0.0,true);ap.advance(0.0)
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
		var pelvis=sk.find_bone("pelvis")
		tilts[clip]=rad_to_deg(sk.get_bone_global_pose(pelvis).basis.orthonormalized().get_rotation_quaternion().angle_to(Quaternion.IDENTITY))
		var ok=(least>.00005 or clip in ["Fly_Glide","Swim_Glide"]) and max_step<.035 and (clip not in loops or seam<.001)
		if not ok:failed+=1
		rows.append({"clip":clip,"driven_bones":ids.size(),"minimum_motion":least,"max_step_m":max_step,"seam_m":seam,"pass":ok})
	if deployed<.48 or deployed>.62 or not (tilts.get("Dive",-1)>50 and tilts.get("Surface",999)<1 and tilts.get("Swim_Stroke",-1)>50 and tilts.get("Walk",999)<1):
		failed+=1
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bones":sk.get_bone_count(),"rows":rows,"deployed_wing_span_m":deployed,"pelvis_tilt_degrees":tilts,"failures":failed}))
	quit(0 if failed==0 else 1)
