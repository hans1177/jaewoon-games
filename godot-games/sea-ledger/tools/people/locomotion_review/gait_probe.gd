extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void: call_deferred("run")
func run()->void:
	var out={"_meta":{"engine":Engine.get_version_info().string,"rig_m_sha256":FileAccess.get_sha256("res://assets/people/human_m.glb"),"rig_f_sha256":FileAccess.get_sha256("res://assets/people/human_f.glb")}}
	for sex in ["m","f"]:
		var h:=Human.new()
		root.add_child(h)
		var look=Human.for_nation("portugal")
		look.sex=sex
		h.build(look)
		h.set_process(false)
		out._meta[sex+"_bone_count"]=h.skel.get_bone_count()
		out._meta[sex+"_clip_count"]=h.anim.get_animation_list().size()
		for clip in ["idle","walk","run"]:
			h.anim.play(clip,0)
			var dur:float=h.anim.get_animation(clip).length
			var rows=[]
			for k in 121:
				h.anim.seek(dur*float(k)/120.0,true)
				h.skel.force_update_all_bone_transforms()
				var r={"phase":float(k)/120.0}
				for n in ["pelvis","foot_l","foot_r","ball_l","ball_r","thigh_l","thigh_r","calf_l","calf_r"]:
					var b=h.skel.find_bone(n)
					if b<0:
						push_error("HOLD required original locomotion bone missing")
						quit(2)
						return
					var v=h.skel.get_bone_global_pose(b).origin
					r[n]=[v.x,v.y,v.z]
				rows.append(r)
			out[sex+"_"+clip]={"dur":dur,"speed":h.gait[clip].speed,"rows":rows}
		h.queue_free()
		await process_frame
	var f=FileAccess.open("res://gait_raw.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("GAIT_RAW ",out.keys())
	quit()
