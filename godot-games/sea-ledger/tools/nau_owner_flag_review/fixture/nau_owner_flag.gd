extends RefCounted
## Optional private review adapter: owner-selected regional symbol on exact Nau mast.
## Existing source declared no flags. This is a new cosmetic game-design candidate,
## not a historical maritime ensign. Never apply to NPCs, neutral or unknown owners.
const PIN := "81bfe72c9ed7548d1a2389eadff7189534fc9ee2a35118de0d7f1c8b814e11ab"
const Catalog = preload("res://tools/ship_flag_samples/owner_symbol_catalog.gd")
static func apply_verified_player(model: Node3D, source_path: String, owner_nation: String, is_player_owner: bool) -> MeshInstance3D:
	return _attach(model, source_path, owner_nation, Catalog.texture_for_owner(owner_nation,is_player_owner))

static func apply_verified_player_state(model: Node3D, source_path: String, state: Object, is_player_owner: bool) -> MeshInstance3D:
	var tex := Catalog.texture_for_player_state(state,is_player_owner)
	if tex == null:
		return null
	return _attach(model,source_path,str(state.get("nation_id")),tex)

static func _attach(model: Node3D, source_path: String, owner_nation: String, tex: Texture2D) -> MeshInstance3D:
	if tex == null or not FileAccess.file_exists(source_path) or FileAccess.get_sha256(source_path) != PIN:
		return null
	var mast := model.find_child("galleon_body", true, false) as MeshInstance3D
	if mast == null or mast.get_node_or_null("OwnerRegionalBanner") != null:
		return null
	# Source component 139, 52 triangles: tapered wooden mainmast between
	# y=26.1062/r=.210 and y=26.9062/r=.150, centered x=0,z=-.300.
	# Exact source local frame, not whole-model bounds or inferred direction.
	# y26.22..26.88 and length .99m; no other source component overlaps volume.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 16
	var ny := 8
	for y in ny:
		for x in nx:
			for corner in [Vector2i(x,y),Vector2i(x,y+1),Vector2i(x+1,y),Vector2i(x+1,y),Vector2i(x,y+1),Vector2i(x+1,y+1)]:
				var u := float(corner.x)/float(nx)
				var v := float(corner.y)/float(ny)
				var yy := lerpf(26.88,26.22,v)
				var radius := lerpf(.210,.150,clampf((yy-26.1062)/.8,0.,1.))
				var zz := -.300-radius+.025-.99*u # 25 mm inset into polygonal shaft at hoist
				# One smooth cloth layer, anchored at the hoist; mild shape only.
				var xx := .075*u*sin(u*TAU*1.15+v*.6)
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3(xx,yy,zz))
	st.generate_normals()
	st.index()
	var obj := MeshInstance3D.new()
	obj.name = "OwnerRegionalBanner"
	obj.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = .93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	obj.material_override = mat
	obj.set_meta("owner_region",owner_nation)
	mast.add_child(obj)
	return obj
