extends SceneTree
## Isolated producer entrypoint. No game scene, save, rewards, or placement.
const Interior = preload("res://interior_producer.gd")

func _initialize() -> void:
	call_deferred("run")

func _fail(reason: String) -> void:
	printerr("VIBE_INTERIOR_HOLD ", reason)
	quit(1)

func _owners(parent: Node, owner_root: Node) -> void:
	for child in parent.get_children():
		child.owner = owner_root
		_owners(child, owner_root)

func _measure_visit(node: Node, hashes: HashingContext, stats: Dictionary) -> void:
	hashes.update(var_to_bytes(node.get_class()))
	if node is Node3D:
		hashes.update(var_to_bytes(node.transform))
	if node is MeshInstance3D and node.mesh != null:
		stats.meshes += 1
		for i in node.mesh.get_surface_count():
			var ar: Array = node.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			stats.triangles += (indices.size() if indices.size() else vertices.size()) / 3
			hashes.update(var_to_bytes(ar))
			var mat: Material = node.get_active_material(i)
			if mat is StandardMaterial3D:
				stats.standard_materials += 1
				hashes.update(var_to_bytes([mat.albedo_color, mat.roughness, mat.metallic, mat.normal_enabled, mat.normal_scale, mat.emission_enabled, mat.emission, mat.emission_energy_multiplier, mat.vertex_color_use_as_albedo, mat.diffuse_mode, mat.specular_mode]))
				for tex: Texture2D in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture, mat.emission_texture]:
					if tex == null:
						hashes.update(var_to_bytes(false))
						continue
					stats.texture_slots += 1
					hashes.update(var_to_bytes([tex.get_width(), tex.get_height()]))
					var img: Image = tex.get_image()
					if img != null and not img.is_empty():
						stats.readable_texture_slots += 1
						hashes.update(var_to_bytes(img.get_format()))
						hashes.update(img.get_data())
	if node is CollisionShape3D and node.shape is BoxShape3D:
		stats.boxes += 1
		hashes.update(var_to_bytes(node.shape.size))
	for child in node.get_children():
		_measure_visit(child, hashes, stats)

func _measure(scene: Node3D) -> Dictionary:
	var hashes := HashingContext.new()
	hashes.start(HashingContext.HASH_SHA256)
	var stats := {"meshes": 0, "triangles": 0, "boxes": 0, "standard_materials": 0, "texture_slots": 0, "readable_texture_slots": 0}
	_measure_visit(scene, hashes, stats)
	stats["geometry_collision_material_sha256"] = hashes.finish().hex_encode()
	return stats

func _physics(scene: Node3D, width: float) -> Dictionary:
	await physics_frame
	await physics_frame
	var state := scene.get_world_3d().direct_space_state
	var wall := PhysicsRayQueryParameters3D.create(Vector3(0, 1.2, -.8), Vector3(width * .5 + 1, 1.2, -.8))
	var floor_ray := PhysicsRayQueryParameters3D.create(Vector3(0, 1, -1.2), Vector3(0, -.5, -1.2))
	var door := PhysicsRayQueryParameters3D.create(Vector3(0, 1.2, .35), Vector3(0, 1.2, -1))
	return {"wall": not state.intersect_ray(wall).is_empty(), "floor": not state.intersect_ray(floor_ray).is_empty(), "door_clear": state.intersect_ray(door).is_empty()}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var style := "cartoon" if args.size()>0 and args[-1]=="--cartoon" else "realistic"
	if style=="cartoon": args.resize(args.size()-1)
	if args.size() not in [4, 6] or args[2] not in ["pc", "mobile"]:
		_fail("bad isolated arguments")
		return
	var r := Interior.new()
	root.add_child(r)
	if not r.configure_art_style(style):
		_fail("bad art style")
		return
	if args.size() == 6 and not r.configure_existing_atlas(args[4], args[5]):
		_fail("exact existing atlas not available")
		return
	if not r.build({"id": args[0], "port": args[1]}, args[2] == "mobile"):
		_fail("producer refused canonical site or measured checks")
		return
	var receipt: Dictionary = r.receipt.duplicate(true)
	var width := float(r.profile.width)
	var before := _measure(r)
	var phys_before := await _physics(r, width)
	if not (phys_before.wall and phys_before.floor and phys_before.door_clear):
		_fail("source collision check")
		return
	_owners(r, r)
	r.set_script(null)
	var packed := PackedScene.new()
	if packed.pack(r) != OK or ResourceSaver.save(packed, args[3], ResourceSaver.FLAG_COMPRESS) != OK:
		_fail("candidate scene pack/save failed")
		return
	root.remove_child(r)
	r.free()
	var dependencies := ResourceLoader.get_dependencies(args[3])
	var cached := ResourceLoader.load(args[3], "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if cached == null or not dependencies.is_empty():
		_fail("candidate depends on external fixture resources or reload failed")
		return
	var reloaded := cached.instantiate() as Node3D
	if reloaded == null or reloaded.get_script() != null:
		_fail("unexpected candidate root or script dependency")
		return
	root.add_child(reloaded)
	var after := _measure(reloaded)
	var phys_after := await _physics(reloaded, width)
	if before != after or before.triangles != receipt.native_triangle_count or before.boxes != receipt.collision_boxes or phys_before != phys_after:
		_fail("packed candidate changed measured geometry, collision or material scalars")
		return
	print("VIBE_INTERIOR_RECEIPT ", JSON.stringify({"producer": receipt, "before": before, "after": after, "collision_before": phys_before, "collision_after": phys_after, "external_dependencies": dependencies.size(), "engine": Engine.get_version_info().string, "native_render_verified": false, "production_activation": false, "visual_approval": false}))
	root.remove_child(reloaded)
	reloaded.free()
	quit()
