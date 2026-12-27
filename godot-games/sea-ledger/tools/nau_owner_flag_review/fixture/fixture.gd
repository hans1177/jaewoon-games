extends Node3D
const Adapter := preload("res://nau_owner_flag.gd")
const Catalog := preload("res://tools/ship_flag_samples/owner_symbol_catalog.gd")
class ReviewState extends RefCounted:
	var nation_id: String = ""
	var data: Dictionary = {}
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file("res://nau.glb",state,64)==OK)
	var model := doc.generate_scene(state)
	add_child(model)
	var owner_state := ReviewState.new()
	owner_state.data={"Nations":{}}
	# Exact ID set from source data/ports.json; synthetic state, no save.
	for id in ["china","denmark","england","france","japan","korea","malabar","netherlands","new_spain","ottoman","portugal","spain","swahili","sweden","venice"]:
		owner_state.data.Nations[id]={}
	var originals: Dictionary = {}
	for m in model.find_children("*","MeshInstance3D",true,false):
		originals[m.get_path()] = [m.mesh,m.transform,m.material_override]
	var flags_checked := 0
	var expected_arrays: Array = []
	for id in owner_state.data.Nations:
		owner_state.nation_id=id
		assert(Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,false)==null)
		var z := Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,true)
		assert(z!=null and z.get_meta("owner_region")==id)
		var t := (z.material_override as StandardMaterial3D).albedo_texture
		assert(t.resource_path=="res://assets/ui/flags/%s.png"%id and t.get_size()==Vector2(480,320))
		assert(z.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==768)
		if expected_arrays.is_empty():expected_arrays=z.mesh.surface_get_arrays(0)
		else:assert(z.mesh.surface_get_arrays(0)==expected_arrays)
		assert(Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,true)==null)
		for k in originals:
			var m := get_node(k)
			assert(m.mesh==originals[k][0] and m.transform==originals[k][1] and m.material_override==originals[k][2])
		flags_checked+=1
		print("NAU_OWNER ",id," texture=",t.resource_path," triangles=256 original_mesh_refs_unchanged=",originals.size())
		z.free()
	for id in ["","neutral","pirate","unknown","Portugal","../portugal","portugal "]:
		owner_state.nation_id=id
		assert(Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,true)==null)
		assert(Adapter.apply_verified_player(model,"res://nau.glb",id,true)==null)
	owner_state.nation_id="portugal"
	owner_state.data.Nations.erase("portugal")
	assert(Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,true)==null)
	owner_state.data.Nations["portugal"]={}
	assert(Adapter.apply_verified_player_state(model,"res://nau.glb",null,true)==null)
	assert(Adapter.apply_verified_player_state(model,"res://nau.glb",RefCounted.new(),true)==null)
	assert(Adapter.apply_verified_player_state(model,"res://missing.glb",owner_state,true)==null)
	assert(flags_checked==15)
	print("NAU_ALL15_PASS geometry_arrays_exact_per_owner=15 original_mesh_refs=",originals.size()," negatives=48")
	if "qa" in args:
		get_tree().quit()
		return
	var owner := "korea" if "korea" in args else ("denmark" if "denmark" in args else "portugal")
	owner_state.nation_id=owner
	if "flag" in args:
		var flag := Adapter.apply_verified_player_state(model,"res://nau.glb",owner_state,true)
		assert(flag!=null)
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
	var img := get_viewport().get_texture().get_image()
	if "phone" in args:name=name.replace(".png","_phone.png")
	else:name=name.replace(".png","_pc.png")
	var err:=img.save_png("user://"+name)
	print("SIZE ",img.get_size())
	assert(err==OK)
	print("SAVED ",name)
	get_tree().quit()
