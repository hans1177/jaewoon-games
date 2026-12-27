extends Node3D
const PIN:="0be21269c18d81b7de740acc4fc95d3e541dfaa7d596732a75a369a3cdf8506e"
const CAND:="536738f619a1af922716860e6f639403cdd0f0bdeb50da4f0cbeb1301d376704"
const TARGET:="caravel_fittings_gold"
func exact(path:String,pin:String)->Node3D:
	assert(FileAccess.get_sha256(path)==pin)
	var doc:=GLTFDocument.new();var state:=GLTFState.new();assert(doc.append_from_file(path,state,64)==OK);return doc.generate_scene(state)
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var original:=exact("res://caravel.glb",PIN);add_child(original)
	var candidate:=exact("res://caravel_finial_review.glb",CAND);add_child(candidate)
	var count:=0
	for a in original.find_children("*","MeshInstance3D",true,false):
		var b:=candidate.find_child(a.name,true,false) as MeshInstance3D;assert(b!=null and a.transform==b.transform and a.global_transform==b.global_transform)
		if a.name==TARGET:
			assert(a.mesh.get_surface_count()==1 and b.mesh.get_surface_count()==2)
			var old:Array=a.mesh.surface_get_arrays(0);var remain:Array=b.mesh.surface_get_arrays(0);var finial:Array=b.mesh.surface_get_arrays(1)
			assert(old[Mesh.ARRAY_INDEX].size()==1716 and remain[Mesh.ARRAY_INDEX].size()==1548 and finial[Mesh.ARRAY_INDEX].size()==456)
			for k in 1548:assert(old[Mesh.ARRAY_VERTEX][old[Mesh.ARRAY_INDEX][k+168]]==remain[Mesh.ARRAY_VERTEX][remain[Mesh.ARRAY_INDEX][k]])
			for side in 2:
				for k in 8:assert(old[Mesh.ARRAY_VERTEX][side*16+k]==finial[Mesh.ARRAY_VERTEX][side*40+k])
			var om:=a.get_active_material(0) as StandardMaterial3D
			for i in 2:
				var nm:=b.get_active_material(i) as StandardMaterial3D;assert(nm.resource_name==om.resource_name and nm.albedo_color==om.albedo_color and nm.roughness==om.roughness and nm.metallic==om.metallic and nm.cull_mode==om.cull_mode)
		else:
			assert(a.mesh.get_surface_count()==b.mesh.get_surface_count())
			for i in a.mesh.get_surface_count():assert(a.mesh.surface_get_arrays(i)==b.mesh.surface_get_arrays(i))
			count+=1
	assert(count==30)
	print("CARAVEL_FINIAL_PROOF native other meshes=",count," original other gold516tri exact, base16 positions exact, material13 unchanged")
	if "qa" in args:get_tree().quit();return
	original.visible=not ("after" in args);candidate.visible="after" in args
	var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;add_child(world)
	var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=220
	var view:="full"
	if "stern" in args:view="stern";cam.size=11.;cam.position=Vector3(-31.,13.,16.);cam.look_at(Vector3(-15.84,6.6,0.))
	elif "close" in args:view="close";cam.size=3.7;cam.position=Vector3(-27.,12.,-12.);cam.look_at(Vector3(-15.84,7.1,-3.63))
	else:cam.size=40.;cam.position=Vector3(-43.,28.,58.);cam.look_at(Vector3(0.,10.,0.))
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag:=("after" if "after" in args else "before")+"_"+view
	var img:=get_viewport().get_texture().get_image();assert(img.save_png("user://caravel_finial_"+tag+".png")==OK);print("SAVED ",tag," ",img.get_size());get_tree().quit()
