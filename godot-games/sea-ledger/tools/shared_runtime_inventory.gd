extends SceneTree
# Read-only build diagnostic. Never changes export filters, assets, or approvals.
const Icon = preload("res://scripts/good_icon.gd")

func _initialize() -> void:
	call_deferred("_run")

func _read_dict(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var value: Variant = JSON.parse_string(file.get_as_text()) if file else null
	return value if value is Dictionary else {}

func _files(group: String) -> Array[String]:
	var result: Array[String] = []
	var folder := "res://assets/shared/" + group
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".glb"):
			result.append(folder + "/" + name)
	return result

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var kits: Dictionary = _read_dict("res://data/port_kits.json").get("kits", {})
	var goods := _read_dict("res://data/goods3d.json")
	var keep := {}
	var errors: Array[String] = []
	var native_count := 0
	var cargo_count := 0
	if kits.is_empty() or goods.is_empty():
		errors.append("missing data dictionaries")
	for pid in kits:
		for field in ["plaza", "landmark"]:
			var name: Variant = kits[pid].get(field)
			if name is String and not name.is_empty():
				keep["res://assets/shared/town/" + name + ".glb"] = true
	keep["res://assets/shared/town/london_bld_lighthouse.glb"] = true
	for name in ["dock-side", "crate", "buoy"]:
		keep["res://assets/shared/naval/" + name + ".glb"] = true
	for gid in goods:
		var chosen := Icon.model_path(str(gid))
		if chosen.begins_with("res://assets/goods3d_glb/"):
			native_count += 1
		elif chosen.begins_with("res://assets/shared/cargo/"):
			cargo_count += 1
		else:
			errors.append("unrecognized goods path: " + str(gid))
			continue
		keep[chosen] = true
	# Walk actual import dependencies as well as direct runtime route choices.
	var pending: Array = keep.keys()
	var seen := {}
	while not pending.is_empty():
		var path: String = pending.pop_back()
		if seen.has(path):
			continue
		seen[path] = true
		if not ResourceLoader.exists(path):
			errors.append("unresolved resource: " + path)
			continue
		if path.ends_with(".glb") and not ResourceLoader.exists(path, "PackedScene"):
			errors.append("not a PackedScene: " + path)
			continue
		for dep in ResourceLoader.get_dependencies(path):
			var target := ""
			for part in dep.split("::"):
				if part.begins_with("res://"):
					target = part
			if not target.is_empty():
				if target.begins_with("res://assets/shared/") and target.ends_with(".glb"):
					keep[target] = true
				pending.append(target)
	var town := _files("town")
	var cargo := _files("cargo")
	var candidates: Array[String] = []
	if town.is_empty() or cargo.is_empty():
		errors.append("shared generated folders empty")
	for path in town + cargo:
		if not ResourceLoader.exists(path, "PackedScene"):
			errors.append("shared model not imported: " + path)
		elif not keep.has(path):
			candidates.append(path)
	if not errors.is_empty():
		candidates.clear()
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if not out:
		quit(1)
		return
	out.store_string(JSON.stringify({"schema": 1, "ready": errors.is_empty(),
		"port_kit_count": kits.size(), "goods_mapping_count": goods.size(),
		"native_goods_count": native_count, "shared_goods_count": cargo_count,
		"town_count": town.size(), "cargo_count": cargo.size(),
		"candidate_paths": candidates, "errors": errors}))
	out.close()
	quit(0)
