extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func _mapping()->Dictionary:
	var m={"Root":"Root","Hips":"pelvis","Spine":"spine_01","Chest":"spine_02","UpperChest":"spine_03","Neck":"neck_01","Head":"head"}
	for pair in [["Left","l"],["Right","r"]]:
		var p:String=pair[0]
		var side:String=pair[1]
		for entry in [["Shoulder","clavicle"],["UpperArm","upperarm"],["LowerArm","lowerarm"],["Hand","hand"],["UpperLeg","thigh"],["LowerLeg","calf"],["Foot","foot"],["Toes","ball"]]:
			m[p+entry[0]]=entry[1]+"_"+side
		for finger in [["Thumb","thumb"],["Index","index"],["Middle","middle"],["Ring","ring"],["Little","pinky"]]:
			var segs=["Metacarpal","Proximal","Distal"] if finger[0]=="Thumb" else ["Proximal","Intermediate","Distal"]
			for j in 3:m[p+finger[0]+segs[j]]="%s_%02d_%s"%[finger[1],j+1,side]
	return m
func run()->void:
	var profile:=SkeletonProfileHumanoid.new()
	var mapping:=_mapping()
	var receipt={"engine":Engine.get_version_info().string,"map":mapping,"rigs":{},"activation":false,"status":"SOURCE_MAPPING_REVIEW_ONLY"}
	for sex in ["m","f"]:
		seed(42)
		var h=Human.new()
		root.add_child(h)
		var look=Human.for_nation("portugal")
		look.sex=sex
		look.arms=""
		h.build(look)
		h.set_process(false)
		var bone_map:=BoneMap.new()
		bone_map.profile=profile
		var missing:Array[String]=[]
		var mismatched=[]
		var unmapped=[]
		for i in profile.bone_size:
			var key:=str(profile.get_bone_name(i))
			if not mapping.has(key):
				unmapped.append(key)
				continue
			var name:String=mapping[key]
			var bone:int=h.skel.find_bone(name)
			if bone<0:
				missing.append(name)
				continue
			bone_map.set_skeleton_bone_name(key,name)
			var parent_key:=str(profile.get_bone_parent(i))
			if mapping.has(parent_key):
				var parent:int=h.skel.get_bone_parent(bone)
				if parent<0 or h.skel.get_bone_name(parent)!=mapping[parent_key]:
					mismatched.append({"bone":name,"profile_parent":parent_key,"actual_parent":str(h.skel.get_bone_name(parent)) if parent>=0 else ""})
		var preserved=[]
		for i in h.skel.get_bone_count():
			var name:String=h.skel.get_bone_name(i)
			if not mapping.values().has(name):preserved.append(name)
		receipt.rigs[sex]={"mapped":mapping.size()-missing.size(),"missing":missing,"parent_mismatch":mismatched,"profile_unmapped":unmapped,"preserve_helper_bones":preserved,"native_clip_count":h.anim.get_animation_list().size(),"native_joint_count":h.skel.get_bone_count(),"motion_scale":h.skel.motion_scale}
		h.queue_free()
		await process_frame
	var f=FileAccess.open("res://retarget_mapping_review.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(receipt,"  "))
	print("RETARGET_MAPPING_ACTUAL ",JSON.stringify(receipt))
	quit()
