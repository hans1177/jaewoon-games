extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var profile:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/human_contact_profile.json")).sexes
	var chosen:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/selected_profile.json")).settings
	var out=[]
	for sex in ["m","f"]:
		for enabled in [false,true]:
			for initial in [0.0,.09,.17,.29,.41,.57,.73,.88]:
				seed(42)
				var h:=Human.new()
				root.add_child(h)
				var look=Human.for_nation("portugal")
				look.sex=sex
				look.arms=""
				h.build(look)
				h.set_process(false)
				h.alive()
				h.body.contact_enabled=enabled
				h.body.phase_enabled=false # measured guard failed held-out transitions; preserve authored transition
				var dt:=1.0/60.0
				var rows=[]
				var switched=[]
				var costs=[]
				var prev=[Vector3.INF,Vector3.INF]
				var prev_pelvis:=Vector3.INF
				var began_walk=false
				for k in 660:
					var t=float(k)*dt
					var speed=0.0
					if t>=1.0 and t<2.0:speed=lerpf(0.0,float(h.gait.walk.speed),t-1.0)
					elif t>=2.0 and t<4.5:speed=float(h.gait.walk.speed)
					elif t>=4.5 and t<5.5:speed=lerpf(float(h.gait.walk.speed),float(h.gait.run.speed),t-4.5)
					elif t>=5.5 and t<8.0:speed=float(h.gait.run.speed)
					elif t>=8.0 and t<9.5:speed=lerpf(float(h.gait.run.speed),0.0,(t-8.0)/1.5)
					h.global_position.z+=speed*dt
					var old:String=h._state
					var started:=Time.get_ticks_usec()
					h.move(speed)
					if not began_walk and h._state=="walk":
						began_walk=true
						h.anim.seek(initial*h.anim.current_animation_length,true)
					var tune:Dictionary=chosen[sex].get(h._state,{})
					h.body.contact.review_cap=float(tune.get("cap",0))
					h.body.contact.review_rate=float(tune.get("rate",0))
					h.body.contact.review_pelvis_cap=float(tune.get("pelvis_cap",0))
					h._process(dt)
					if k>30:costs.append(float(Time.get_ticks_usec()-started))
					h.skel.force_update_all_bone_transforms()
					var state:String=h._state
					var phase:=fposmod(h.anim.current_animation_position/maxf(.01,h.anim.current_animation_length),1.0)
					var p:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(h.skel.find_bone("pelvis")).origin
					var r={"t":t,"state":state,"phase":phase,"speed":speed,"root_z":h.global_position.z}
					var vels=[]
					for i in 2:
						var side:String="lr"[i]
						var v:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(h.skel.find_bone("foot_"+side)).origin
						r["foot_"+side]=[v.x,v.y,v.z]
						vels.append(0.0 if prev[i]==Vector3.INF else v.distance_to(prev[i])/dt)
						prev[i]=v
					if old!=state and old in ["walk","run"] and state in ["walk","run"]:
						switched.append({"from":old,"to":state,"t":t,"foot3d_mps":vels,"pelvis3d_mps":p.distance_to(prev_pelvis)/dt})
					prev_pelvis=p
					rows.append(r)
				costs.sort()
				var total:=0.0
				for a in costs:total+=a
				out.append({"sex":sex,"enabled":enabled,"initial":initial,"switches":switched,"rows":rows,"cpu_us_mean":total/maxi(1,costs.size()),"cpu_us_p95":costs[mini(costs.size()-1,int(.95*costs.size()))]})
				h.queue_free()
				await process_frame
	var f=FileAccess.open("res://transition_steady_only.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("TRANSITION_SWEEP ",out.size()," actual native cases")
	quit()
