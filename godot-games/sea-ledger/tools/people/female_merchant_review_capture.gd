extends SceneTree
# Isolated source-bound merchant review, not the live game nor a saved captain.
const Human = preload("res://scripts/human.gd")

func _initialize() -> void:
	call_deferred("run")

func candidate_refusal(reason: String) -> bool:
	print("VIBE_PREVIEW_STOP " + reason)
	return false

func stop(code: int, reason: String) -> void:
	print("VIBE_PREVIEW_STOP " + reason)
	quit(code)

func apply_candidate(h) -> bool:
	var packed := load("res://candidate.glb") as PackedScene
	if packed == null: return candidate_refusal("candidate_scene_missing")
	var scene := packed.instantiate()
	var part := scene.find_child("coat_skirt",true,false) as MeshInstance3D
	var old: MeshInstance3D = h.parts.get("coat_skirt")
	if part == null or old == null:
		scene.free();return candidate_refusal("candidate_mesh_missing")
	if part.mesh.get_surface_count()!=old.mesh.get_surface_count() or part.get_blend_shape_count()!=old.get_blend_shape_count():
		scene.free();return candidate_refusal("candidate_mesh_layout_changed")
	for i in old.get_blend_shape_count():
		if part.mesh.get_blend_shape_name(i)!=old.mesh.get_blend_shape_name(i):
			scene.free();return candidate_refusal("candidate_morph_name_changed")
	for i in old.mesh.get_surface_count():
		var a := old.mesh.surface_get_arrays(i)
		var b := part.mesh.surface_get_arrays(i)
		for k in [Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_COLOR]:
			if a[k]!=b[k]:
				scene.free();return candidate_refusal("candidate_surface_array_changed_%d" % k)
	old.mesh=part.mesh
	scene.free()
	h.apply_shape()
	for n in ["coat","coat_skirt"]:
		var mesh: MeshInstance3D=h.parts[n]
		var source := mesh.material_override as ShaderMaterial
		if source == null or source.get_shader_parameter("tex")==null or source.get_shader_parameter("nor")==null or source.get_shader_parameter("rou")==null:
			return candidate_refusal("source_material_maps_missing")
		var mat := source.duplicate() as ShaderMaterial
		var tex := load("res://female_merchant_review_"+n+"_f_dif.jpg") as Texture2D
		if mat==null or tex==null:return candidate_refusal("retained_color_map_unavailable")
		mat.set_shader_parameter("tex",tex)
		# The retained color map already contains the measured burgundy palette.
		# Do not multiply by the old dark dye a second time. Preview only.
		mat.set_shader_parameter("tint",Color.WHITE)
		mesh.material_override=mat
	return true

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or DisplayServer.get_name()=="headless":
		stop(2,"visible_renderer_or_arguments_missing");return
	root.size=Vector2i(768,768)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color(0.030,0.026,0.024)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(0.66,0.70,0.78)
	e.ambient_light_energy=0.42
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.environment=e;root.add_child(env)
	# Same existing Human-room light and camera for both exact models.
	for q in [[Vector3(-34,40,0),Color(1,.92,.80),1.05],[Vector3(-18,-145,0),Color(.55,.68,1),.55],[Vector3(-5,-60,0),Color(1,.75,.5),.16]]:
		var l:=DirectionalLight3D.new()
		l.rotation_degrees=q[0];l.light_color=q[1];l.light_energy=q[2]
		l.shadow_enabled=float(q[2])>1.0;l.directional_shadow_max_distance=9.0;root.add_child(l)
	var cam:=Camera3D.new()
	cam.fov=30.0;root.add_child(cam);cam.position=Vector3(0,1.12,4.1)
	cam.look_at(Vector3(0,0.90*0.918,0));cam.make_current()
	var base:Dictionary=Human.DEFAULT.duplicate(true)
	base.sex="f";base.hair="bob01";base.arms="";base.beard=""
	var look:Dictionary=Human.nation_look("spain",base)
	look.sex="f";look.outfit="merchant";look.hair="bob01";look.arms="";look.beard=""
	print("VIBE_PREVIEW_STAGE original_build")
	var original:=Human.new();root.add_child(original);original.build(look)
	print("VIBE_PREVIEW_STAGE candidate_build")
	var candidate:=Human.new();root.add_child(candidate);candidate.build(look)
	print("VIBE_PREVIEW_STAGE exact_candidate")
	if original.skel==null or candidate.skel==null or original.skel.get_bone_count()!=69 or candidate.skel.get_bone_count()!=69:
		stop(3,"native_skeleton_mismatch");return
	if not apply_candidate(candidate):
		quit(3);return
	for h in [original,candidate]:
		h.set_process(false)
		if not h.parts["coat"].visible or not h.parts["coat_skirt"].visible or not h.parts["coat_trim"].visible:
			stop(4,"required_visible_coat_part_hidden");return
	print("VIBE_PREVIEW_STAGE exact_pose_capture")
	var rows: Array=[]
	for view in [["front","idle",0.12,0.0],["back","idle",0.12,PI],["walk","walk",0.35,0.0]]:
		for variant in ["original","candidate"]:
			var h=original if variant=="original" else candidate
			original.visible=variant=="original";candidate.visible=variant=="candidate"
			h.rotation.y=view[3]
			h.anim.play(view[1]);h.anim.seek(h.anim.get_animation(view[1]).length*view[2],true);h.anim.pause()
			h.skel.force_update_all_bone_transforms()
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if img==null or img.get_width()!=768 or img.get_height()!=768:
				stop(5,"frame_dimensions_mismatch");return
			var file: String=variant+"_"+str(view[0])+".png"
			if img.save_png(args[0]+"/"+file)!=OK:
				stop(6,"frame_save_failed");return
			rows.append({"variant":variant,"view":view[0],"clip":view[1],"phase":view[2],"yaw":view[3],"file":file})
	var result:=FileAccess.open(args[0]+"/capture.json",FileAccess.WRITE)
	if result==null:
		stop(7,"capture_receipt_open_failed");return
	result.store_string(JSON.stringify({"schema":"sea-ledger-female-merchant-actual-preview-v1","engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"rows":rows,"bones":69,"same_camera":true,"actual_human_route":true,"source_colored_maps_preview_only":true,"visible_trim_unchanged":true,"production_activation":false,"visual_approval":false}))
	result.close();print("VIBE_PREVIEW_STAGE capture_complete");quit(0)
