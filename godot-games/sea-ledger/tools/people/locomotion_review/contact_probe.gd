extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var out={}
	for sex in ["m","f"]:
		for enabled in [false,true]:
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
			var rows=[]
			var dt=1.0/60.0
			for k in 660:
				var t=float(k)*dt
				var speed=0.0
				if t>=1.0 and t<2.0:speed=lerpf(0.0,float(h.gait.walk.speed),t-1.0)
				elif t>=2.0 and t<4.5:speed=float(h.gait.walk.speed)
				elif t>=4.5 and t<5.5:speed=lerpf(float(h.gait.walk.speed),float(h.gait.run.speed),t-4.5)
				elif t>=5.5 and t<8.0:speed=float(h.gait.run.speed)
				elif t>=8.0 and t<9.5:speed=lerpf(float(h.gait.run.speed),0.0,(t-8.0)/1.5)
				h.global_position.z+=speed*dt
				h.move(speed)
				h._process(dt)
				h.skel.force_update_all_bone_transforms()
				var s:String=h._state
				var p:=fposmod(h.anim.current_animation_position/maxf(.01,h.anim.current_animation_length),1.0)
				var r={"t":t,"state":s,"phase":p,"speed":speed,"root_z":h.global_position.z}
				for side in ["l","r"]:
					for n in ["foot_","ball_","pelvis"]:
						var bn=n+side if n!="pelvis" else n
						var b=h.skel.find_bone(bn)
						var v:Vector3=h.skel.global_transform*h.skel.get_bone_global_pose(b).origin
						r[bn]=[v.x,v.y,v.z]
				rows.append(r)
			out[sex+("_after" if enabled else "_before")]=rows
			h.queue_free()
			await process_frame
	var f=FileAccess.open("res://contact_probe.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("CONTACT_PROBE keys ",out.keys())
	quit()
