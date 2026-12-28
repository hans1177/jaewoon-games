extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var profile:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/human_contact_profile.json")).sexes
	var results=[]
	var chosen:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/selected_profile.json")).settings
	for sex in ["m","f"]:
		for gait_name in ["walk","run"]:
			var tune:Dictionary=chosen[sex][gait_name]
			var recipes=[[0.0,0.0,0.0],[float(tune.cap),float(tune.rate),float(tune.pelvis_cap)]]
			for pair in recipes:
				for initial in [0.0,.17,.41,.73]:
					seed(42)
					var h:=Human.new()
					root.add_child(h)
					var look=Human.for_nation("portugal")
					look.sex=sex
					look.arms=""
					h.build(look)
					h.set_process(false)
					h.alive()
					h.body.contact_enabled=pair[0]>0 or pair[2]>0
					h.body.contact.review_cap=pair[0]
					h.body.contact.review_rate=pair[1]
					h.body.contact.review_pelvis_cap=pair[2]
					var speed:float=h.gait[gait_name].speed
					var dur:float=h.anim.get_animation(gait_name).length
					var dt:=1.0/60.0
					h.move(speed)
					h.anim.seek(initial*dur,true)
					var prev=[Vector3.INF,Vector3.INF]
					var prev_w=Vector2.ZERO
					var vals:Array[float]=[]
					var all_finite:=true
					var pelvis_x=[]
					var costs:Array[float]=[]
					var support_gap=[]
					for k in int(ceil((dur*4+.6)/dt)):
						h.global_position.z+=speed*dt
						h.move(speed)
						var started:=Time.get_ticks_usec()
						h._process(dt)
						if k>36:costs.append(float(Time.get_ticks_usec()-started))
						h.skel.force_update_all_bone_transforms()
						var phase:=fposmod(h.anim.current_animation_position/maxf(.01,h.anim.current_animation_length),1.0)
						for i in 2:
							var side:String="lr"[i]
							var w:float=profile[sex][gait_name]["left" if i==0 else "right"]["weight"][int(phase*120)%120]
							var b=h.skel.find_bone("foot_"+side)
							var v:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(b).origin
							all_finite=all_finite and v.is_finite()
							if k>36 and w>=.8 and prev_w[i]>=.8 and prev[i]!=Vector3.INF:
								vals.append(Vector2(v.x-prev[i].x,v.z-prev[i].z).length()/dt)
								var pv:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(h.skel.find_bone("pelvis")).origin
								support_gap.append(absf(pv.x-v.x))
							prev[i]=v
							prev_w[i]=w
						if k>36:pelvis_x.append(h.skel.get_bone_global_pose(h.skel.find_bone("pelvis")).origin.x)
					vals.sort()
					var total:=0.0
					for v in vals:total+=v
					var midx=.95*float(vals.size()-1)
					var p95:=lerpf(vals[int(midx)],vals[mini(int(midx)+1,vals.size()-1)],midx-floor(midx))
					var gap:=0.0
					for v in support_gap:gap+=v
					costs.sort()
					var cost_sum:=0.0
					for c in costs:cost_sum+=c
					results.append({"cpu_us_mean":cost_sum/maxi(1,costs.size()),"cpu_us_p95":costs[mini(costs.size()-1,int(.95*costs.size()))],"cpu_samples":costs.size(),"pelvis_cap":pair[2],"support_gap_mean":gap/maxi(1,support_gap.size()),"sex":sex,"clip":gait_name,"initial":initial,"cap":pair[0],"rate":pair[1],"samples":vals.size(),"mean":total/maxi(1,vals.size()),"p95":p95,"max":vals[-1],"finite":all_finite,"pelvis_x_min":pelvis_x.min(),"pelvis_x_max":pelvis_x.max()})
					h.queue_free()
					await process_frame
	var f=FileAccess.open("res://combined_timing.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(results))
	print("COMBINED_TIMING ",results.size()," actual native cases")
	quit()
