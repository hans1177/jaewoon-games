extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func _tree(h:Human)->AnimationTree:
	var t:=AnimationTree.new()
	h.add_child(t)
	t.anim_player=t.get_path_to(h.anim)
	t.root_node=h.get_path_to(h.anim.get_node(h.anim.root_node))
	# root_node must be relative to AnimationTree, not Human.
	t.root_node=t.get_path_to(h.anim.get_node(h.anim.root_node))
	var b:=AnimationNodeBlendSpace1D.new()
	b.min_space=0.0
	b.max_space=float(h.gait.run.speed)
	b.sync=true
	for clip in ["idle","walk","run"]:
		var a:=AnimationNodeAnimation.new()
		a.animation=clip
		b.add_blend_point(a,0.0 if clip=="idle" else float(h.gait[clip].speed))
	t.tree_root=b
	t.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	t.active=true
	return t
func run()->void:
	var results=[]
	for sex in ["m","f"]:
		for mode in ["authored_clip_only","blendspace_clip_only"]:
			for initial in [0.0,.17,.41,.73]:
				seed(42)
				var h:=Human.new()
				root.add_child(h)
				var look=Human.for_nation("portugal")
				look.sex=sex
				look.arms=""
				h.build(look)
				h.set_process(false)
				h.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var tree:AnimationTree=null
				if mode=="blendspace_clip_only":tree=_tree(h)
				var dt:=1.0/60.0
				var prev:=[Vector3.INF,Vector3.INF]
				var pelvis_prev:=Vector3.INF
				var switch_foot=[]
				var switch_pelvis=[]
				var transition_foot=[]
				var transition_pelvis=[]
				var finite:=true
				var last:=""
				var cost=[]
				var began:=false
				for k in 660:
					var t=float(k)*dt
					var speed=0.0
					var w:float=h.gait.walk.speed
					var r:float=h.gait.run.speed
					if t>=1.0 and t<2.0:speed=lerpf(0.0,w,t-1.0)
					elif t>=2.0 and t<4.5:speed=w
					elif t>=4.5 and t<5.5:speed=lerpf(w,r,t-4.5)
					elif t>=5.5 and t<8.0:speed=r
					elif t>=8.0 and t<9.5:speed=lerpf(r,0.0,(t-8.0)/1.5)
					h.global_position.z+=speed*dt
					var st:="idle" if speed<.12 else ("walk" if speed<(w+r)*.5 else "run")
					var at:=Time.get_ticks_usec()
					if tree==null:
						h.move(speed)
						if not began and st=="walk":
							began=true
							h.anim.seek(initial*h.anim.current_animation_length,true)
						h.anim.advance(dt)
					else:
						tree.set("parameters/blend_position",speed)
						if not began and st=="walk":
							began=true
							tree.advance(initial*float(h.anim.get_animation("walk").length))
						tree.advance(dt)
					cost.append(Time.get_ticks_usec()-at)
					h.skel.force_update_all_bone_transforms()
					var pe:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(h.skel.find_bone("pelvis")).origin
					var vel=[]
					for i in 2:
						var foot:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(h.skel.find_bone("foot_"+"lr"[i])).origin
						finite=finite and foot.is_finite()
						vel.append(0.0 if prev[i]==Vector3.INF else foot.distance_to(prev[i])/dt)
						prev[i]=foot
					var pv:=0.0 if pelvis_prev==Vector3.INF else pe.distance_to(pelvis_prev)/dt
					if last in ["walk","run"] and st in ["walk","run"] and last!=st:
						switch_foot.append(maxf(vel[0],vel[1]))
						switch_pelvis.append(pv)
					if (t>=4.5 and t<5.5) or (t>=8.0 and t<9.5):
						transition_foot.append(maxf(vel[0],vel[1]))
						transition_pelvis.append(pv)
					pelvis_prev=pe
					last=st
				cost.sort()
				results.append({"sex":sex,"mode":mode,"initial":initial,"finite":finite,"switch_peak_foot":switch_foot.max(),"switch_peak_pelvis":switch_pelvis.max(),"ramp_peak_foot":transition_foot.max(),"ramp_peak_pelvis":transition_pelvis.max(),"cpu_us_p95":cost[int(.95*cost.size())]})
				h.queue_free()
				await process_frame
	var f=FileAccess.open("res://blendspace_review.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(results,"  "))
	print("NATIVE_BLENDSPACE ",results.size()," cases; clip playback only, no BodyLayer")
	quit()
