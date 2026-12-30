extends SceneTree
# Exact existing rig clips; standalone native motion only, not gameplay.
func _initialize():
	var a=OS.get_cmdline_user_args()
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if a.size()!=2 or doc.append_from_file(a[0],state)!=OK:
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
	var groups={"idle":["head","tail5"],"walk":["fpaw_l","fpaw_r","hpaw_l","hpaw_r"],"run":["fpaw_l","fpaw_r","hpaw_l","hpaw_r"],"die":["pelvis","head"]}
	var failures=0
	var rows=[]
	if sk.get_bone_count()!=int(a[1]):failures+=1
	for clip in groups:
		if not ap.has_animation(clip):
			failures+=1;continue
		var anim=ap.get_animation(clip)
		anim.loop_mode=Animation.LOOP_NONE
		var ids=[]
		for name in groups[clip]:
			var id=sk.find_bone(name)
			if id<0:quit(2);return
			ids.append(id)
		ap.play(clip);ap.advance(0.0);sk.force_update_all_bone_transforms()
		var starts=[]
		var prev=[]
		var moved=[]
		var step=0.0
		for id in ids:
			var pose=sk.get_bone_global_pose(id)
			starts.append(pose);prev.append(pose);moved.append(0.0)
		var steps=maxi(1,int(ceil(anim.length*120.0)))
		for k in range(steps):
			ap.advance(anim.length/steps);sk.force_update_all_bone_transforms()
			for i in range(ids.size()):
				var pose=sk.get_bone_global_pose(ids[i])
				var angle=pose.basis.get_rotation_quaternion().angle_to(starts[i].basis.get_rotation_quaternion())
				moved[i]=maxf(moved[i],maxf(pose.origin.distance_to(starts[i].origin),angle*.01))
				step=maxf(step,pose.origin.distance_to(prev[i].origin));prev[i]=pose
		var seam=0.0
		for i in range(ids.size()):
			seam=maxf(seam,prev[i].origin.distance_to(starts[i].origin))
		var needed_motion=0
		for x in moved:
			if x>0.00005:needed_motion+=1
		var required_count=ids.size() if clip in ["walk","run"] else 1
		var ok=needed_motion>=required_count and is_finite(step) and step<0.15 and (clip=="die" or seam<0.01)
		if not ok:failures+=1
		rows.append({"clip":clip,"driven_bones":ids.size(),"moving_bones":needed_motion,"max_step_m":step,"seam_distance_m":seam,"pass":ok})
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bones":sk.get_bone_count(),"rows":rows,"failures":failures}))
	quit(0 if failures==0 and rows.size()==4 else 1)
