extends SceneTree
## Explicit native CPU/scene-tree review; never run game, never claims GPU FPS.
const EXPECTED := {
	"bones": {"sha256":"36b7fefd6fe319acaec347b6e8714833b8bdd8fca45087354d1a9086b902412c", "joints":19, "triangles":14463},
	"shield": {"sha256":"cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8", "joints":17}
}
const CLIPS := ["idle","walk","attack","hit","death"]
const DT := 1.0 / 60.0
const STEPS := 120

func _initialize() -> void:
	call_deferred("run")

func reject(reason: String) -> void:
	push_error("CROWD_REVIEW_HOLD: " + reason)
	quit(2)

func peak_rss_kib() -> int:
	if not FileAccess.file_exists("/proc/self/status"): return -1
	var status := FileAccess.get_file_as_string("/proc/self/status")
	for line in status.split("\n"):
		if line.begins_with("VmHWM:"):
			return int(line.trim_prefix("VmHWM:").strip_edges().split(" ")[0])
	return -1

func pose(skel: Skeleton3D) -> Array:
	var values: Array = []
	for i in skel.get_bone_count():
		values.append([skel.get_bone_pose_position(i), skel.get_bone_pose_rotation(i), skel.get_bone_pose_scale(i)])
	return values

func describe(model: Node) -> Dictionary:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	var anims := model.find_children("*", "AnimationPlayer", true, false)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if skels.size()!=1 or anims.size()!=1 or meshes.is_empty(): return {}
	var skel: Skeleton3D = skels[0]
	var player: AnimationPlayer = anims[0]
	var names := {}
	for name in player.get_animation_list():
		names[String(name).to_lower()] = name
	for clip in CLIPS:
		if not names.has(clip): return {}
	var ids: Array = []
	var triangles := 0
	var surfaces := 0
	for node in meshes:
		var mesh: Mesh = node.mesh
		if not mesh is ArrayMesh: return {}
		ids.append(mesh.get_instance_id())
		for surface in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: return {}
			var index_count: int = mesh.surface_get_array_index_len(surface)
			triangles += (index_count if index_count>0 else mesh.surface_get_array_len(surface))/3
			surfaces += 1
	return {"skeleton":skel,"player":player,"mesh_ids":ids,"triangles":triangles,"surfaces":surfaces,"names":names}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or not args[2] in ["60","80"]:
		reject("pass exact bones and shield GLBs followed by 60 or 80")
		return
	var count := int(args[2])
	var start := Time.get_ticks_usec()
	var templates := []
	var metadata := []
	var shared_mesh_ids := {}
	for i in 2:
		var label: String = ["bones","shield"][i]
		if FileAccess.get_sha256(args[i])!=EXPECTED[label].sha256:
			reject("source hash mismatch: "+label)
			return
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[i],state)!=OK:
			reject("import failed: "+label)
			return
		var model := doc.generate_scene(state)
		if model==null:
			reject("scene generation failed: "+label)
			return
		var d := describe(model)
		if d.is_empty() or d.skeleton.get_bone_count()!=EXPECTED[label].joints or d.names.size()!=5 or (EXPECTED[label].has("triangles") and d.triangles!=EXPECTED[label].triangles):
			reject("source rig or topology mismatch: "+label)
			return
		templates.append(model)
		for mesh_id in d.mesh_ids: shared_mesh_ids[mesh_id]=true
		metadata.append({"asset":label,"sha256":EXPECTED[label].sha256,"instances":count/2,
			"mesh_nodes":d.mesh_ids.size(),"surfaces":d.surfaces,"triangles":d.triangles,"joints":d.skeleton.get_bone_count(),"clips":d.names.keys()})
	var import_usec := Time.get_ticks_usec()-start
	var actors: Array = []
	var original_poses: Array = []
	var unique_skeletons := {}
	var unique_players := {}
	var actual_mesh_ids := {}
	var mesh_nodes := 0
	var total_triangles := 0
	var total_joints := 0
	var init_start := Time.get_ticks_usec()
	for i in count:
		var model: Node3D = templates[i%2].duplicate()
		root.add_child(model)
		model.position = Vector3(float(i%10)*2.5,0,float(i/10)*2.5)
		var d := describe(model)
		if d.is_empty():
			reject("duplicated instance missing rig")
			return
		var skel: Skeleton3D = d.skeleton
		var player: AnimationPlayer = d.player
		unique_skeletons[skel.get_instance_id()]=true
		unique_players[player.get_instance_id()]=true
		for mesh_id in d.mesh_ids: actual_mesh_ids[mesh_id]=true
		mesh_nodes+=d.mesh_ids.size()
		total_triangles+=d.triangles
		total_joints+=skel.get_bone_count()
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var clip: String = CLIPS[i%CLIPS.size()]
		player.play(d.names[clip])
		player.advance(0.0)
		original_poses.append(pose(skel))
		actors.append({"skeleton":skel,"player":player,"model":model,"clip":clip,"name":d.names[clip]})
	var init_usec := Time.get_ticks_usec()-init_start
	if unique_skeletons.size()!=count or unique_players.size()!=count or actual_mesh_ids.size()!=shared_mesh_ids.size():
		reject("instances do not have independent players/skeletons or shared mesh resource count differs")
		return
	for id in actual_mesh_ids:
		if not shared_mesh_ids.has(id):
			reject("mesh resource was unexpectedly duplicated")
			return
	for model in templates: model.free()
	var changed := {}
	var ticks := 0
	var tick_start := Time.get_ticks_usec()
	for step in STEPS:
		for i in count:
			var player: AnimationPlayer = actors[i].player
			if not player.is_playing():
				player.play(actors[i].name)
			player.advance(DT)
			ticks+=1
			# Sample once at step 10 and 60 rather than adding per-frame measurement overhead.
			if step==9 or step==59:
				if pose(actors[i].skeleton)!=original_poses[i]:
					changed[i]=true
	var tick_usec := Time.get_ticks_usec()-tick_start
	if changed.size()!=count or ticks!=count*STEPS:
		reject("actual sampled authored bone pose changes not demonstrated for every unit")
		return
	var result := {"status":"REVIEW_CPU_SCENE_TREE_ONLY","engine":Engine.get_version_info().string,
		"units":count,"source_assets":metadata,"scene_import_usec":import_usec,"instance_init_usec":init_usec,
		"animation_tick_usec":tick_usec,"fixed_dt":DT,"steps":STEPS,"actual_player_advances":ticks,
		"unique_skeletons":unique_skeletons.size(),"unique_animation_players":unique_players.size(),
		"unique_shared_mesh_resources":actual_mesh_ids.size(),"mesh_nodes":mesh_nodes,"instance_triangles":total_triangles,
		"instance_joints":total_joints,"actors_with_changed_authored_pose":changed.size(),
		"peak_process_rss_kib":peak_rss_kib(),"gpu_raster":false,"mobile_fps_measured":false,"visual_approval":false,
		"game_registration":false,"production_activation":false}
	print("CROWD_REVIEW_JSON ",JSON.stringify(result))
	# Explicitly free scene-owned instances before quitting; no writes to model resources.
	for a in actors: a.model.free()
	quit(0)
