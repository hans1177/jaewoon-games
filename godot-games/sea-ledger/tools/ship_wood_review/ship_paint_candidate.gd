extends RefCounted
## 배 겉모습 끌어올리기: 모형의 원래 색을 읽어 널빤지·돛천·젖은 띠 재질(ship_skin)로 바꾸고, 종류에 맞는 대포·등불·깃발을 단다. 모든 배에 한 번에 걸린다.
const Kit = preload("res://scripts/sea_kit.gd")
const Feel = preload("res://scripts/ship_feel.gd")
static var _sh: Shader
static var _grain_detail: Texture2D
static var _grain_detail_n: Texture2D
# Exact active Godot cloth profiles produced from the reviewed mesh winding.
const CLOTH_PROFILES := {
	"res://assets/ships/carrack.glb": {
		"carrack_sails_sail": {"material": "sail", "axes": [Vector3(0.99999998, 0.00020403, 0), Vector3(0.99999997, 0.00023342, 0), Vector3(0.99999999, -0.00015704, 0), Vector3(0.99999998, -0.00017961, 0), Vector3(0.24652075, 0.01091145, -0.96907609)]},
		"carrack_sails_sailbright": {"material": "sailbright", "axes": [Vector3(0.24647376, -0.02236421, 0.96889139)]}
	},
	"res://assets/ships/nau.glb": {
		"nau_mizzen_lateen_cloth": {"material": "portuguese nau lateen linen", "axes": [Vector3(-0.99449543, 0.09574909, -0.04255515)]}
	},
	"res://assets/ships/dhow.glb": {
		"dhow_sails_sail": {"material": "sail", "axes": [Vector3(0.23717937, 0.01262485, -0.97138384), Vector3(0.23718704, -0.00973197, 0.97141525)]}
	}
}

static func _weighted_ship_axes(mi: MeshInstance3D, surface: int) -> Array:
	if not mi.mesh is ArrayMesh or ((mi.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2) == 0:
		return []
	var source: Material = mi.mesh.surface_get_material(surface)
	if not source is StandardMaterial3D:
		return []
	var node: Node = mi
	while node:
		if CLOTH_PROFILES.has(node.scene_file_path):
			var profile: Dictionary = CLOTH_PROFILES[node.scene_file_path].get(str(mi.name).replace(" ", "_").to_lower(), {})
			if str(profile.get("material", "")) == str(source.resource_name).to_lower():
				return profile.get("axes", [])
			return []
		node = node.get_parent()
	return []



# Only the reviewed active Godot asset opts in; no color/height guesses for new motion.
# Only structural shell and existing physical caulking of the exact active caravel.
# No role is inferred from generic brown color; mast, rigging, fittings and weapon meshes untouched.
const HULL_WOOD_ROLES := {
	"caravel_hull_darkwood": ["darkwood", 1],
	"caravel_hull_hull": ["hull", 1],
	"caravel_hull_hull2": ["hull2", 1],
	"caravel_hull_seam": ["seam", 2],
	"caravel_hull_wood": ["wood", 3],
	"caravel_hull_pale": ["pale", 3]
}
static func _caravel_hull_wood_role(mi: MeshInstance3D, surface: int) -> int:
	var role: Array = HULL_WOOD_ROLES.get(str(mi.name), [])
	if role.is_empty(): return 0
	var source: Material = mi.mesh.surface_get_material(surface)
	if not source is StandardMaterial3D or str(source.resource_name).to_lower() != str(role[0]): return 0
	var node: Node = mi
	while node:
		if node.scene_file_path == "res://assets/ships/caravel.glb": return int(role[1])
		node = node.get_parent()
	return 0


static func _weighted_caravel_sail(mi: MeshInstance3D, surface: int) -> bool:
	if str(mi.name) != "caravel_sails_sail" or not mi.mesh is ArrayMesh:
		return false
	if ((mi.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2) == 0:
		return false
	var source: Material = mi.mesh.surface_get_material(surface)
	if not source is StandardMaterial3D or str(source.resource_name).to_lower() != "sail":
		return false
	var node: Node = mi
	while node:
		if node.scene_file_path == "res://assets/ships/caravel.glb": return true
		node = node.get_parent()
	return false


static func skin(ship: Node3D, worn := 0.0, dye := Color.WHITE) -> void:
	if _sh == null:
		_sh = load("res://shaders/ship_skin.gdshader")
		_grain_detail = load("res://assets/env/ship_grain.webp")
		_grain_detail_n = load("res://assets/env/ship_grain_n.webp")
	var inv := ship.global_transform.orthonormalized().affine_inverse()
	var tall := 0.0   # 배 높이로 갑판·돛 자리를 어림한다
	for m in ship.find_children("*", "MeshInstance3D", true, false): tall = maxf(tall, (inv * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()).end.y)
	var mats := false
	for k in ["junk", "treasure_ship", "javanese_jong", "prau", "coracora"]: mats = mats or ship.scene_file_path.contains("/%s." % k)
	for m in ship.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.is_in_group("dress"):
			continue
		var to := inv * mi.global_transform
		for i in mi.mesh.get_surface_count():
			var old: Material = mi.get_active_material(i)
			if not old is StandardMaterial3D or (old as StandardMaterial3D).metallic > 0.5 and (old as StandardMaterial3D).metallic_texture == null or (old as StandardMaterial3D).emission_enabled:
				continue
			var o := old as StandardMaterial3D
			var n := ShaderMaterial.new()
			n.shader = _sh
			var hull_role := _caravel_hull_wood_role(mi, i)
			# Bind safe shared maps on every shader instance; some GL drivers fail with unbound samplers even in unused branches.
			n.set_shader_parameter("hull_grain", _grain_detail)
			n.set_shader_parameter("hull_grain_n", _grain_detail_n)
			if hull_role > 0: n.set_shader_parameter("own_hull_wood", hull_role)
			var axes: Array = _weighted_ship_axes(mi, i)
			var weighted_cloth := _weighted_caravel_sail(mi, i) or not axes.is_empty()
			if weighted_cloth:
				n.set_shader_parameter("own_cloth", true)
				if not axes.is_empty():
					n.set_shader_parameter("cloth_panel_count", axes.size())
					for a in axes.size(): n.set_shader_parameter("cloth_axis_%d" % a, axes[a])
				var reduced := bool(L._load_settings().get("reduce_motion", false))
				var mobile := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
				n.set_shader_parameter("cloth_flutter", 0.0 if reduced else (0.55 if mobile else 1.0))
			n.set_shader_parameter("tint", o.albedo_color)
			if o.albedo_texture:
				# _fix_roblox_colors adds triplanar texture to untextured source meshes.
				# Our skin shader already uses object-space grain; do not sample this generated map with missing UV.
				var source := mi.mesh.surface_get_material(i)
				var missing_uv := mi.mesh is ArrayMesh and ((mi.mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV) == 0
				var injected := source is StandardMaterial3D and source != o and (source as StandardMaterial3D).albedo_texture == null and o.uv1_triplanar and (missing_uv or weighted_cloth) and o.albedo_texture.resource_path in ["res://assets/env/one_wood.webp", "res://assets/env/one_cloth.webp", "res://assets/env/one_stone.webp", "res://assets/env/one_plaster.webp"]
				if not injected:
					n.set_shader_parameter("skin", o.albedo_texture)
			n.set_shader_parameter("vcol", o.vertex_color_use_as_albedo)
			n.set_shader_parameter("srgb_v", o.vertex_color_is_srgb)
			for k in ["wood", "cloth"]:
				n.set_shader_parameter(k, load("res://assets/env/one_%s.webp" % k))
				n.set_shader_parameter(k + "_n", load("res://assets/env/one_%s_n.webp" % k))
			n.set_shader_parameter("to_ship", Projection(to))
			n.set_shader_parameter("worn", worn)
			n.set_shader_parameter("mat_sail", 1.0 if mats else 0.0)
			n.set_shader_parameter("high", Vector2(tall * 0.27, tall))
			n.set_shader_parameter("sail_dye", dye)
			mi.set_surface_override_material(i, n)


## 뱃전 대포. 돌려주는 값: [{n 대포, side ±1, z}]
static func guns(ship: Node3D, id: String, ln: float, count: int, fitted := "basic") -> Array:
	var kind := fitted if fitted in ["culverin", "demi", "carronade", "steam_gun"] else Feel.gun(id)
	var wide := Kit.hull_shape(ship, ln)
	var side := clampi(ceili(count / 2.0), 1, 9)
	var out: Array = []
	var k := clampf(ln / 34.0, 0.75, 1.25) * 1.15
	for sd in [-1.0, 1.0]:
		for i in side:
			var z := (float(i) / maxf(1.0, side - 1) - 0.5) * ln * 0.50 if side > 1 else 0.0
			var b := clampi(int((z / ln + 0.5) * wide.size()), 0, wide.size() - 1)
			var hw: float = wide[b] if wide[b] > 0.6 else ln * 0.10
			var g := Kit.gun(kind)
			ship.add_child(g)
			for m in g.find_children("*", "MeshInstance3D", true, false):
				m.add_to_group("dress")
			g.scale = Vector3.ONE * k
			g.rotation.y = -PI * 0.5 * sd
			var reach: float = float(g.get_meta("len")) * k
			g.position = Vector3(sd * (hw - reach * (0.42 if kind != "mortar" else 0.9)), ln * 0.078, z)
			g.set_meta("home", g.position)
			out.append({"n": g, "side": sd, "z": z, "kick": 0.0, "mouth": Vector3(sd * (hw + reach * 0.55), ln * 0.078 + (0.8 if kind == "mortar" else 0.0), z)})
	return out


static func lamps(ship: Node3D, ln: float, bm: float, lit: bool) -> void:
	if lit:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.66, 0.32)
		o.light_energy = 3.0
		o.omni_range = 20.0
		o.position = Vector3(0, ln * 0.20, ln * 0.40)
		ship.add_child(o)


## 유령선: 비치는 푸른 잿빛 몸, 가장자리만 빛난다
static func ghost(ship: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ghost_ship.gdshader")
	for n in ship.find_children("*", "MeshInstance3D", true, false): (n as MeshInstance3D).material_overlay = m
