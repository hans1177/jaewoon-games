extends SceneTree
func _initialize():
	var G=load("res://scripts/good_icon.gd")
	var direct=ResourceLoader.exists("res://assets/goods3d_glb/p_jewelry.glb")
	var fallback=JSON.parse_string(FileAccess.get_file_as_string("res://data/goods3d.json"))["p_jewelry"]
	var path=G.model_path("p_jewelry")
	var ok=direct and path=="res://assets/goods3d_glb/p_jewelry.glb" and fallback=="gem-medium"
	print(JSON.stringify({"direct_resource_exists":direct,"actual_direct_model_path":path,"legacy_fallback_mapping":fallback,"pass":ok}))
	quit(0 if ok else 1)
