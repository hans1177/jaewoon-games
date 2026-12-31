extends SceneTree
func _initialize(): call_deferred("run")
func vv(v: Vector3)->Array: return [v.x,v.y,v.z]
func tt(t: Transform3D)->Array: return [vv(t.basis.x),vv(t.basis.y),vv(t.basis.z),vv(t.origin)]
func load_gltf(path:String)->Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file(path,state)==OK)
	return doc.generate_scene(state)
func run():
	var args := OS.get_cmdline_user_args()
	var body_path := args[0] if args.size()>0 else "res://assets/people/human_m.glb"
	var garment_path := args[1] if args.size()>1 else "res://assets/people/dockhand_concept_m.glb"
	var result_path := args[2] if args.size()>2 else "user://dockhand_fit_poses.json"
	assert(FileAccess.get_sha256(body_path)=="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661")
	var base := load_gltf(body_path)
	root.add_child(base)
	var design := load_gltf(garment_path)
	var sk := base.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var anim := base.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	assert(sk.get_bone_count()==69)
	var body := base.find_child("body",true,false) as MeshInstance3D
	var mapping := {"dockhand_shirt":"shirt","dockhand_vest":"jerkin","dockhand_trousers":"wide","dockhand_hem_skirt":"jerkin_skirt","dockhand_sash":"sash"}
	var parts := {"body":body,"hose":base.find_child("hose",true,false)}
	for k in mapping:
		var source := base.find_child(mapping[k],true,false) as MeshInstance3D
		var actual := design.find_child(k,true,false) as MeshInstance3D
		assert(source != null and actual != null)
		assert(source.mesh.get_blend_shape_count()==actual.mesh.get_blend_shape_count())
		for i in source.mesh.get_blend_shape_count():
			assert(source.mesh.get_blend_shape_name(i)==actual.mesh.get_blend_shape_name(i))
		var garment := source.duplicate() as MeshInstance3D
		garment.mesh=actual.mesh
		garment.name=k
		source.get_parent().add_child(garment)
		parts[k]=garment
	design.free()
	var all:= []
	for shape in ["normal","thin","heavy"]:
		var values := {"age":0.0,"thin":0.75 if shape=="thin" else 0.0,"heavy":0.8 if shape=="heavy" else 0.0,"strong":1.0 if shape=="heavy" else 0.0}
		# Human._weights() med/oval base: these face-only terms do not select cloth silhouette.
		values["nose_long"]=0.4*tanh(0.35/0.4)
		values["nose_bridge"]=0.5*tanh(0.45/0.5)
		values["brow"]=0.5*tanh(-0.15/0.5)
		values["lips"]=0.5*tanh(0.1/0.5)
		var morph := {}
		for name in parts:
			var m:MeshInstance3D=parts[name]
			var w:Dictionary={}
			for i in m.get_blend_shape_count():
				var b:=str(m.mesh.get_blend_shape_name(i))
				var v:float=0.0
				if b.ends_with("+"): v=maxf(0.0,float(values.get(b.trim_suffix("+"),0)))
				elif b.ends_with("-"): v=maxf(0.0,-float(values.get(b.trim_suffix("-"),0)))
				else: v=float(values.get(b,0.0))
				m.set_blend_shape_value(i,clampf(v,0.0,1.2))
				w[b]=m.get_blend_shape_value(i)
			morph[name]=w
		for clip in ["idle","walk","run","hammer"]:
			assert(anim.has_animation(clip))
			for phase in [.12,.35,.60,.85]:
				anim.play(clip)
				anim.seek(anim.get_animation(clip).length*phase,true)
				anim.pause()
				sk.force_update_all_bone_transforms()
				var mats := []
				for i in body.skin.get_bind_count():
					var index:=sk.find_bone(body.skin.get_bind_name(i))
					if index<0: index=body.skin.get_bind_bone(i)
					assert(index>=0)
					mats.append(tt(sk.get_bone_global_pose(index)*body.skin.get_bind_pose(i)))
				assert(mats.size()==69)
				all.append({"sex":"m","kind":shape,"clip":clip,"phase":phase,"morph":morph,"matrices":mats})
	var f:=FileAccess.open(result_path,FileAccess.WRITE)
	f.store_string(JSON.stringify(all));f.close()
	print("DOCKHAND_NATIVE_RIG_POSES ",all.size()," bones ",sk.get_bone_count()," parts ",parts.size())
	base.free()
	quit()
