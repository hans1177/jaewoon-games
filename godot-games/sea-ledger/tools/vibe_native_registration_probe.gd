extends Node
func _ready():
	call_deferred("run")
func run():
	var a=OS.get_cmdline_user_args()
	if a.size()!=1:
		get_tree().quit(2);return
	var id=a[0]
	var view=load("res://scripts/model_view.gd")
	var expected="res://assets/animals/"+id+"_original.glb"
	GameState.discovered.clear()
	var undiscovered=view.marine_specimen_path(id)==""
	GameState.discovered[id]=true
	var registered=view.marine_specimen_path(id)==expected
	var ps=load(expected) as PackedScene
	var instance=ps.instantiate() if ps!=null else null
	var actual_load=instance is Node3D
	if instance!=null:instance.free()
	GameState.discovered["zoo_herring"]=true
	var existing=view.marine_specimen_path("zoo_herring")=="res://assets/animals/zoo_herring_original.glb"
	GameState.discovered["zoo_unregistered_fixture"]=true
	var unregistered=view.marine_specimen_path("zoo_unregistered_fixture")==""
	print(JSON.stringify({"engine":Engine.get_version_info().string,"engine_hash":Engine.get_version_info().hash,"id":id,"actual_godot_load":actual_load,"actual_consumer_route":registered,"discovered_gate":undiscovered,"existing_fishing_preserved":existing,"unsupported_registration_refused":unregistered}))
	get_tree().quit(0 if actual_load and registered and undiscovered and existing and unregistered else 1)
