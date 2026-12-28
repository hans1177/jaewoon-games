extends SceneTree
## Opt-in developer capture only: play the existing Godot game in an isolated data profile.
## No new model, placement, registration, runtime substitution or save write.
## --script res://tools/vibe_active_capture.gd -- --active-use-receipt=/tmp/observed.json --source-commit=<40 hex>
var receipt_path := ""
var source_commit := ""
var fixture := false
var scenario_capture := false
var duration_ms := 0
var finish_reason := "running"
var observed := {}
var elapsed_ms := 0
var last_sample := 0
var samples := 0
var unknown := 0
var main_path := ""
var hash_cache := {}

func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--active-use-receipt="): receipt_path = arg.trim_prefix("--active-use-receipt=")
		elif arg.begins_with("--source-commit="): source_commit = arg.trim_prefix("--source-commit=")
		elif arg == "--active-use-fixture": fixture = true
		elif arg.begins_with("--active-use-seconds="):
			var seconds := arg.trim_prefix("--active-use-seconds=")
			if not seconds.is_valid_int() or int(seconds) < 1 or int(seconds) > 900:
				push_error("VIBE_ACTIVE_USE duration must be 1..900 seconds")
				quit(2)
				return
			duration_ms = int(seconds) * 1000
		elif arg.begins_with("--shot") or arg.begins_with("--port=") or arg.begins_with("--gallery") or arg.begins_with("--test") or arg == "--playtest":
			scenario_capture = true
	var rx := RegEx.new()
	rx.compile("^[0-9a-f]{40}$")
	if receipt_path == "" or receipt_path.begins_with("res://") or not receipt_path.is_absolute_path() or rx.search(source_commit) == null:
		push_error("VIBE_ACTIVE_USE requires an absolute external receipt path and a full source commit")
		quit(2)
		return
	receipt_path = ProjectSettings.globalize_path(receipt_path).simplify_path()
	var project_dir := ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if receipt_path == project_dir or receipt_path.begins_with(project_dir + "/") or FileAccess.file_exists(receipt_path):
		push_error("VIBE_ACTIVE_USE requires a new receipt outside the project")
		quit(2)
		return
	main_path = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if not fixture and (main_path != "res://scenes/main.tscn" or DisplayServer.get_name() == "headless" or not str(Engine.get_version_info().string).begins_with("4.3")):
		push_error("VIBE_ACTIVE_USE requires the real Sea Ledger main scene")
		quit(2)
		return
	var state := root.get_node_or_null("GameState")
	if not fixture:
		if state == null or not ("no_save" in state):
			push_error("VIBE_ACTIVE_USE requires existing GameState no-save mode")
			quit(2)
			return
		state.set("no_save", true)
	var err := change_scene_to_file(main_path)
	if err != OK:
		push_error("VIBE_ACTIVE_USE main scene could not load")
		quit(2)
		return
	elapsed_ms = Time.get_ticks_msec()
	last_sample = elapsed_ms
	process_frame.connect(_sample_tick)
	_write_receipt()

func _sample_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - last_sample < 1000 or not is_instance_valid(current_scene): return
	last_sample = now
	samples += 1
	_scan()
	if duration_ms > 0 and now - elapsed_ms >= duration_ms:
		finish_reason = "duration_elapsed"
	_write_receipt()
	if finish_reason == "duration_elapsed": quit()

func _visible_canvas(n: Node) -> bool:
	var p := n
	while p:
		if p is CanvasItem and not (p as CanvasItem).is_visible_in_tree(): return false
		p = p.get_parent()
	return true

func _visible_control(n: Variant) -> bool:
	return is_instance_valid(n) and n is CanvasItem and (n as CanvasItem).is_visible_in_tree()

func _live_root_view() -> bool:
	# Existing Quiet.live is the actual declaration that the scene uses the
	# main camera/world (port walking, manual helm, fishing). Never infer from
	# an arbitrary cinema name or an unused resource.
	for q in get_nodes_in_group("quiet"):
		if not is_instance_valid(q) or q.is_queued_for_deletion(): continue
		if q.get("live") == true and q.get("vp") == root and _visible_canvas(q):
			return true
	return false

func _modal_world_hidden(main: Node) -> bool:
	if fixture: return false
	if root.disable_3d: return true
	# Preserve explicit UI blockers before consulting a visible live gameplay view.
	for name in ["title_ui", "wardrobe_router", "map_ui", "choice_ui", "graphics_panel"]:
		if _visible_control(main.get(name)): return true
	if is_instance_valid(main.get("_look_room")): return true
	var ledger: Variant = main.get("ledger_ui")
	if _visible_control(ledger) and ledger.get("open") == true: return true
	var market: Variant = main.get("market")
	if _visible_control(market):
		if _visible_control(market.get("panel_box")) or _visible_control(market.get("sub_view")): return true
	# Cinema and market scene flags also describe actual live camera scenes.
	# Do not blanket-hide their root meshes when Quiet confirms the live viewport.
	if _live_root_view(): return false
	if main.has_method("_quay_other_modal") and main.call("_quay_other_modal"): return true
	return false

func _in_active_view(mi: MeshInstance3D, block_world: bool) -> bool:
	if not mi.is_visible_in_tree() or not _visible_canvas(mi) or mi.mesh == null: return false
	var vp: Viewport = mi.get_viewport()
	if vp == null: return false
	if vp == root and block_world: return false
	if vp is SubViewport:
		# Only an actually visible SubViewportContainer (e.g. model_view.gd), not background texture jobs.
		var container: Node = vp.get_parent()
		if not container is SubViewportContainer or not _visible_canvas(container): return false
		if (vp as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED: return false
		if not (container as Control).get_global_rect().intersects(root.get_visible_rect()): return false
	var cam := vp.get_camera_3d()
	if cam == null or (cam.cull_mask & mi.layers) == 0: return false
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	var bounds := mi.global_transform * mi.get_aabb()
	if cam.is_position_in_frustum(bounds.get_center()): return true
	for i in range(8):
		if cam.is_position_in_frustum(bounds.get_endpoint(i)): return true
	return bounds.has_point(cam.global_position)

func _asset_root(n: Node) -> Node:
	var p := n
	while p:
		var path := p.scene_file_path
		if path.begins_with("res://assets/") and path.ends_with(".glb") and not path.contains(".."): return p
		p = p.get_parent()
	return null

func _record(mi: MeshInstance3D, source: Node) -> void:
	var path := source.scene_file_path
	# An exported/import-only resource without raw bytes cannot establish source identity.
	if not hash_cache.has(path):
		if not FileAccess.file_exists(path): return
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null: return
		var digest := FileAccess.get_sha256(path)
		if digest.length() != 64: return
		hash_cache[path] = {"sha256": digest, "bytes": f.get_length()}
	var meta: Dictionary = hash_cache[path]
	if not observed.has(path):
		observed[path] = {"runtime_path": path, "runtime_sha256": meta.sha256, "bytes": meta.bytes, "sample_count": 0, "meshes": {}}
	var rec: Dictionary = observed[path]
	rec.sample_count = int(rec.sample_count) + 1
	var mesh_key := str(source.get_path_to(mi))
	var active: Array = []
	for i in range(mi.mesh.get_surface_count()):
		if mi.material_override != null or mi.get_surface_override_material(i) != null:
			continue # runtime replacement isn't the original GLB material
		var mat := mi.mesh.surface_get_material(i)
		if mat != null: active.append({"surface": i, "material_name": mat.resource_name})
	if not rec.meshes.has(mesh_key):
		rec.meshes[mesh_key] = {"node_name": str(mi.name), "source_surfaces": [], "observations": 0}
	var mr: Dictionary = rec.meshes[mesh_key]
	mr.observations = int(mr.observations) + 1
	for a in active:
		if not mr.source_surfaces.has(a): mr.source_surfaces.append(a)

func _scan() -> void:
	var block_world := _modal_world_hidden(current_scene)
	var stack: Array[Node] = [current_scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_queued_for_deletion(): continue
		for c in n.get_children(): stack.append(c)
		if not n is MeshInstance3D: continue
		var mi := n as MeshInstance3D
		if not _in_active_view(mi, block_world): continue
		var src := _asset_root(mi)
		if src == null:
			unknown += 1 # procedural/unnamed scene geometry is deliberately not guessed
			continue
		_record(mi, src)

func _write_receipt() -> void:
	var out := {"schema": "sea-ledger-godot-active-use-v1", "capture_mode": "fixture" if fixture else ("native_main_scenario" if scenario_capture else "native_main_play"),
		"capture_context": "developer_fixture" if fixture else ("existing_debug_scene_not_stage_eligible" if scenario_capture else "interactive_main_game"),
		"finish_reason": finish_reason,
		"source_commit": source_commit, "main_scene": main_path, "engine": Engine.get_version_info().string,
		"samples": samples, "unattributed_visible_mesh_samples": unknown,
		"scope": "active camera frustum + visible scene and UI ancestry; occlusion not guaranteed; unobserved assets held",
		"assets": observed.values()}
	var tmp := receipt_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("VIBE_ACTIVE_USE cannot write receipt")
		quit(2)
		return
	f.store_string(JSON.stringify(out, "\t") + "\n")
	f.close()
	var err := DirAccess.rename_absolute(tmp, receipt_path)
	if err != OK:
		push_error("VIBE_ACTIVE_USE receipt rename failed")
		quit(2)
