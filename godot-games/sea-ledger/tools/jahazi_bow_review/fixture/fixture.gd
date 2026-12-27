extends Node3D
const Adapter=preload("res://jahazi_hull_adapter.gd")
const PIN:="174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934"
const CAND:="51f7143d21239a7cc94a9b3fe3c2a4e6274047e007916e72e4a5c0abb7e388db"
const BOW:="jahazi woven details and high prow carvings"
func load_exact(path:String,pin:String)->Node3D:
	assert(FileAccess.get_sha256(path)==pin)
	var doc:=GLTFDocument.new();var state:=GLTFState.new();assert(doc.append_from_file(path,state,64)==OK);return doc.generate_scene(state)
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var original:=load_exact("res://jahazi.glb",PIN);add_child(original)
	var candidate:=load_exact("res://jahazi_bow_review.glb",CAND);add_child(candidate)
	var count:=0
	for a in original.find_children("*","MeshInstance3D",true,false):
		var b:=candidate.find_child(a.name,true,false) as MeshInstance3D;assert(b!=null and a.transform==b.transform and a.global_transform==b.global_transform)
		if a.name==BOW:
			assert(a.mesh.get_surface_count()==1 and b.mesh.get_surface_count()==2)
			var old: Array=a.mesh.surface_get_arrays(0);var rear: Array=b.mesh.surface_get_arrays(0);var front: Array=b.mesh.surface_get_arrays(1)
			assert(old[Mesh.ARRAY_INDEX].size()==108 and rear[Mesh.ARRAY_INDEX].size()==54 and front[Mesh.ARRAY_INDEX].size()==135)
			for k in 54:assert(old[Mesh.ARRAY_VERTEX][old[Mesh.ARRAY_INDEX][k+54]]==rear[Mesh.ARRAY_VERTEX][rear[Mesh.ARRAY_INDEX][k]])
			for k in 9:assert(old[Mesh.ARRAY_VERTEX][k]==front[Mesh.ARRAY_VERTEX][k])
		else:
			assert(a.mesh.get_surface_count()==b.mesh.get_surface_count())
			for i in a.mesh.get_surface_count():assert(a.mesh.surface_get_arrays(i)==b.mesh.surface_get_arrays(i))
			count+=1
	assert(count==17)
	# V3 hull material applied identically to common unchanged roles. Original source pin
	# provides provenance; candidate exact hash and all 17 native arrays above verify derivative.
	assert(Adapter.apply(original,"res://jahazi.glb"));assert(Adapter.apply(candidate,"res://jahazi.glb"))
	var bow:=candidate.find_child(BOW,true,false) as MeshInstance3D;var oldmat:=bow.get_active_material(1) as StandardMaterial3D;assert(oldmat.resource_name=="Jahazi tapered aged prow visual candidate")
	var sh:=ShaderMaterial.new();sh.shader=load("res://prow_aged.gdshader");sh.set_shader_parameter("stem_base",oldmat.albedo_color);sh.set_shader_parameter("wood_diff",load("res://wood_Diffuse.jpg"));sh.set_shader_parameter("wood_disp",load("res://wood_Displacement.jpg"));sh.set_shader_parameter("wood_rough",load("res://wood_Rough.jpg"));bow.set_surface_override_material(1,sh)
	print("BOW_PROOF native unchanged meshes=",count," stern18tri exact, lower9pos exact, refined45tri, V3 hull identical")
	if "qa" in args:get_tree().quit();return
	original.visible=not ("after" in args);candidate.visible="after" in args
	var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;add_child(world)
	var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=140
	if "bow" in args:cam.size=3.4;cam.position=Vector3(8.0,4.0,13.0);cam.look_at(Vector3(3.2,1.3,0.0))
	elif "stern" in args:cam.size=3.8;cam.position=Vector3(-7.0,4.0,13.0);cam.look_at(Vector3(-2.5,1.2,0.0))
	else:cam.size=12.;cam.position=Vector3(7.,7.5,20.);cam.look_at(Vector3(0.,4.6,0.))
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag:=("after" if "after" in args else "before")+("_bow" if "bow" in args else ("_stern" if "stern" in args else "_full"));var img:=get_viewport().get_texture().get_image();assert(img.save_png("user://jahazi_bow_"+tag+".png")==OK);print("SAVED ",tag," ",img.get_size());get_tree().quit()
