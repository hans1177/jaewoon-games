extends Node3D
const Adapter=preload("res://jahazi_hull_adapter.gd")
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var doc:=GLTFDocument.new(); var state:=GLTFState.new()
	assert(doc.append_from_file("res://jahazi.glb",state,64)==OK)
	var model:=doc.generate_scene(state)
	add_child(model)
	var originals: Dictionary={}
	var total:=0
	for m in model.find_children("*","MeshInstance3D",true,false):
		var arrs: Array=[]
		for k in m.mesh.get_surface_count():
			arrs.append(m.mesh.surface_get_arrays(k)); total+=m.mesh.surface_get_arrays(k)[Mesh.ARRAY_INDEX].size()/3
		originals[m.get_path()]=[m.mesh,m.transform,m.material_override,arrs]
	var sail:=model.find_child(Adapter.NODE,true,false) as MeshInstance3D
	assert(sail!=null)
	assert(not Adapter.apply(model,"res://missing.glb"))
	if "after" in args:
		assert(Adapter.apply(model,"res://jahazi.glb"))
	var changed:=0
	for k in originals:
		var m:=get_node(k)
		assert(m.mesh==originals[k][0] and m.transform==originals[k][1] and m.material_override==originals[k][2])
		for i in m.mesh.get_surface_count():assert(m.mesh.surface_get_arrays(i)==originals[k][3][i])
		for i in m.mesh.get_surface_count():
			if m.get_surface_override_material(i)!=null:changed+=1;assert(m==sail or m.name=="jahazi timber gunwale and ribs" or m.name=="jahazi individual teak strakes and outer wooden wales")
	assert(changed==(3 if "after" in args else 0))
	print("JAH_AUDIT meshes=",originals.size()," tris=",total," changed_surfaces=",changed," arrays_exact=true")
	if "qa" in args:get_tree().quit();return
	var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;add_child(world)
	var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
	var cam:=Camera3D.new(); add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=140
	var side:= -1. if "back" in args else 1.
	if "detail" in args:
		cam.size=1.5;cam.position=Vector3(-.9,1.6,side*12.0);cam.look_at(Vector3(-1.0,.8,0.0))
	elif "close" in args:
		cam.size=3.5;cam.position=Vector3(1.2,3.0,side*19.0);cam.look_at(Vector3(.0,1.0,0.0))
	else:
		cam.size=12.0;cam.position=Vector3(7.0,7.5,side*20.0);cam.look_at(Vector3(0.0,4.6,0.0))
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag:= ("after" if "after" in args else "before")+("_back" if "back" in args else "_front")+("_detail" if "detail" in args else ("_close" if "close" in args else "_full"))
	var img:=get_viewport().get_texture().get_image();assert(img.save_png("user://jahazi_hull_v3_"+tag+".png")==OK);print("SAVED ",tag," ",img.get_size());get_tree().quit()
