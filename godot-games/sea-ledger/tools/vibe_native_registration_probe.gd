extends Node
func _ready():
	call_deferred("run")
func run():
	var a=OS.get_cmdline_user_args()
	if a.size()!=1 and (a.size()!=2 or a[1]!="asset_only"):
		get_tree().quit(2);return
	var id=a[0]
	var asset_only=a.size()==2
	var view=load("res://scripts/model_view.gd")
	var expected=("res://assets/vibe_review/"+id+"_review.glb") if asset_only else ("res://assets/animals/"+id+"_original.glb")
	GameState.discovered.clear()
	var undiscovered=view.marine_specimen_path(id)==""
	GameState.discovered[id]=true
	var registered=view.marine_specimen_path(id)==expected
	var inactive=asset_only and view.marine_specimen_path(id)==""
	var ps=load(expected) as PackedScene
	var instance=ps.instantiate() if ps!=null else null
	var actual_load=instance is Node3D
	var alias_required=asset_only and id=="zoo_leopard"
	var alias_verified=false
	if alias_required and instance!=null:
		for player in instance.find_children("*","AnimationPlayer",true,false):
			if player.has_animation("sit") and player.has_animation("sit_rest"):
				var looped=player.get_animation("sit_rest")
				alias_verified=looped!=null and looped.loop_mode!=Animation.LOOP_NONE
				if alias_verified:break
	if instance!=null:instance.free()
	GameState.discovered["zoo_herring"]=true
	var existing=view.marine_specimen_path("zoo_herring")=="res://assets/animals/zoo_herring_original.glb"
	GameState.discovered["zoo_unregistered_fixture"]=true
	var unregistered=view.marine_specimen_path("zoo_unregistered_fixture")==""
	print(JSON.stringify({"engine":Engine.get_version_info().string,"engine_hash":Engine.get_version_info().hash,"id":id,"actual_godot_load":actual_load,"quadruped_import_alias_verified":alias_verified,"actual_consumer_route":registered,"asset_review_inactive":inactive,"discovered_gate":undiscovered,"existing_fishing_preserved":existing,"unsupported_registration_refused":unregistered}))
	get_tree().quit(0 if actual_load and ((inactive and not registered) if asset_only else registered) and (not alias_required or alias_verified) and undiscovered and existing and unregistered else 1)
