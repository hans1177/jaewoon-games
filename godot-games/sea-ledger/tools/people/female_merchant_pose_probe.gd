extends SceneTree
# Exact isolated original and proposed body GLB, not a live outfit route.
func _initialize() -> void:
	call_deferred("run")

func vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func transform(t: Transform3D) -> Array:
	return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var packed := load("res://human_f.glb") as PackedScene
	if packed == null:
		quit(2)
		return
	var person := packed.instantiate()
	root.add_child(person)
	var skeletons := person.find_children("*","Skeleton3D",true,false)
	var anims := person.find_children("*","AnimationPlayer",true,false)
	if skeletons.size()!=1 or anims.size()!=1:
		quit(3)
		return
	var sk: Skeleton3D = skeletons[0]
	var anim: AnimationPlayer = anims[0]
	if sk.get_bone_count()!=69:
		quit(4)
		return
	var parts := {}
	var meshes := {}
	for name in ["coat_skirt","hose","coat","coat_trim","doublet","belt"]:
		var m := person.find_child(name,true,false) as MeshInstance3D
		if m == null or m.skin == null or m.skin.get_bind_count()!=69:
			quit(5)
			return
		parts[name]=m
		var morph_names := []
		for n in m.get_blend_shape_count():
			morph_names.append(str(m.mesh.get_blend_shape_name(n)))
		var binds := []
		for n in m.skin.get_bind_count():
			binds.append([str(m.skin.get_bind_name(n)),transform(m.skin.get_bind_pose(n))])
		meshes[name]={"morphs":morph_names,"binds":binds,"surfaces":m.mesh.get_surface_count()}
	var poses := []
	for body in ["normal","heavy","thin"]:
		var weights := {"heavy":0.8 if body=="heavy" else 0.0,"thin":0.75 if body=="thin" else 0.0,"strong":1.0 if body=="heavy" else 0.0}
		var morph := {}
		for name in parts:
			var m: MeshInstance3D=parts[name]
			var w := {}
			for n in m.get_blend_shape_count():
				var key:=str(m.mesh.get_blend_shape_name(n))
				var value:=float(weights.get(key,0.0))
				m.set_blend_shape_value(n,value)
				w[key]=value
			morph[name]=w
		for clip in ["idle","walk","run"]:
			if not anim.has_animation(clip):
				quit(6)
				return
			for phase in [0.12,0.35,0.60,0.85]:
				anim.play(clip)
				anim.seek(anim.get_animation(clip).length*phase,true)
				anim.pause()
				sk.force_update_all_bone_transforms()
				var matrices := []
				var skin: Skin=parts["coat_skirt"].skin
				for n in skin.get_bind_count():
					var bone := sk.find_bone(skin.get_bind_name(n))
					if bone < 0:
						quit(7)
						return
					matrices.append(transform(sk.get_bone_global_pose(bone)*skin.get_bind_pose(n)))
				poses.append({"sex":"f","kind":body,"clip":clip,"phase":phase,"morph":morph,"matrices":matrices})
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if not out:
		quit(8)
		return
	out.store_string(JSON.stringify({"bones":69,"meshes":meshes,"poses":poses}))
	out.close()
	person.queue_free()
	quit(0)
