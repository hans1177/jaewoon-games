extends Node3D
const PIN:="bb12019cb3a4bec6eb427451c2e446bc5f3a40de2dfdc9f7b0f177e27b599e7c"
const CAND:="831796c7d37161729ed782b56df5d1af79fd5f132f47e89546434d61e5903217"
const BOW:="jahazi woven details and high prow carvings"
func load_exact(path:String,pin:String)->Node3D:
	assert(FileAccess.get_sha256(path)==pin)
	var doc:=GLTFDocument.new();var state:=GLTFState.new();assert(doc.append_from_file(path,state,64)==OK);return doc.generate_scene(state)
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var original:=load_exact("res://jahazi_bow_join_review.glb",PIN);add_child(original)
	var candidate:=load_exact("res://jahazi_sculpture_review.glb",CAND);add_child(candidate)
	var count:=0
	for a in original.find_children("*","MeshInstance3D",true,false):
		var b:=candidate.find_child(a.name,true,false) as MeshInstance3D;assert(b!=null and a.transform==b.transform and a.global_transform==b.global_transform)
		if a.name==BOW:
			assert(a.mesh.get_surface_count()==2 and b.mesh.get_surface_count()==3)
			for i in 2:assert(a.mesh.surface_get_arrays(i)==b.mesh.surface_get_arrays(i))
			var sculpt:Array=b.mesh.surface_get_arrays(2)
			print("SCULPT_NATIVE ",sculpt[Mesh.ARRAY_INDEX].size()/3,"tri")
			var om:=a.get_active_material(0) as StandardMaterial3D
			var nm:=b.get_active_material(2) as StandardMaterial3D
			assert(nm.resource_name==om.resource_name and nm.albedo_color==om.albedo_color and nm.roughness==om.roughness and nm.metallic==om.metallic and nm.cull_mode==om.cull_mode)
		else:
			assert(a.mesh.get_surface_count()==b.mesh.get_surface_count())
			for i in a.mesh.get_surface_count():assert(a.mesh.surface_get_arrays(i)==b.mesh.surface_get_arrays(i))
			count+=1
	assert(count==17)
	print("SCULPT_PROOF 17 unchanged mesh arrays and all transforms, 2 original bow surfaces exact")
	original.visible=not "after" in args;candidate.visible="after" in args
	var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;add_child(world)
	var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=140
	var view:="full"
	if "bow" in args:view="bow";cam.size=3.4;cam.position=Vector3(8.,4.,13.);cam.look_at(Vector3(3.2,1.3,0.))
	elif "opp" in args:view="opp";cam.size=3.4;cam.position=Vector3(8.,4.,-13.);cam.look_at(Vector3(3.2,1.3,0.))
	else:cam.size=12.;cam.position=Vector3(7.,7.5,20.);cam.look_at(Vector3(0.,4.6,0.))
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag:=("after" if "after" in args else "before")+"_"+view
	var img:=get_viewport().get_texture().get_image();assert(img.save_png("user://sculpture_"+tag+".png")==OK);print("SAVED ",tag," ",img.get_size());get_tree().quit()
