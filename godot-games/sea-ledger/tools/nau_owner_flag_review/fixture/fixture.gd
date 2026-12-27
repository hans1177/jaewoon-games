extends Node3D
const Adapter := preload("res://nau_owner_flag.gd")
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file("res://nau.glb",state,64)==OK)
	var model := doc.generate_scene(state)
	add_child(model)
	var flag := Adapter.apply_verified_player(model,"res://nau.glb","portugal",false)
	assert(flag==null)
	assert(Adapter.apply_verified_player(model,"res://nau.glb","unknown",true)==null)
	assert(Adapter.apply_verified_player(model,"res://nau.glb","korea",true)==null) # blank current kit HOLD
	var owner := "denmark" if "denmark" in args else "portugal"
	if "flag" in args:
		flag=Adapter.apply_verified_player(model,"res://nau.glb",owner,true)
		assert(flag!=null and flag.get_meta("owner_region")==owner)
		assert(flag.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==768)
		assert(Adapter.apply_verified_player(model,"res://nau.glb",owner,true)==null)
		print("FLAG_NATIVE owner=",owner," parent=",flag.get_parent().name," tris=",flag.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
	if "qa" in args:
		print("FLAG_QA_PASS")
		get_tree().quit()
		return
	var world := WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color(.42,.51,.60)
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color(.78,.83,.90)
	world.environment.ambient_light_energy=.8
	add_child(world)
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-42,-35,0)
	sun.light_energy=1.6
	sun.shadow_enabled=true
	var cam:=Camera3D.new()
	add_child(cam)
	cam.current=true
	cam.fov=38
	var side := -1. if "back" in args else 1.
	if "close" in args:
		cam.position=Vector3(side*5.5,27.12,-3.9)
		cam.look_at(Vector3(0,26.5,-3.25),Vector3.UP)
	else:
		cam.position=Vector3(side*41.,27.,18.)
		cam.look_at(Vector3(0,14.0,-2.0),Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var name := "flag_%s_%s_%s.png" % [owner,"back" if "back" in args else "front","close" if "close" in args else "full"] if "flag" in args else "base_%s_%s.png" % ["back" if "back" in args else "front","close" if "close" in args else "full"]
	var err:=get_viewport().get_texture().get_image().save_png("user://"+name)
	assert(err==OK)
	print("SAVED ",name)
	get_tree().quit()
