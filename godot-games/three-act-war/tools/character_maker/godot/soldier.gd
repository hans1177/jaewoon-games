extends RefCounted
## 삼막전쟁 방패병(반카툰): 바다의 장부 몸·동작은 그대로, 겉모습만 새로 입힌다
static var STYLE := "semi"   # semi toon anime paint real lowpoly chibi pixel
static var DIR := "res://taw/shield/"
static func img(p: String) -> ImageTexture:
	if not FileAccess.file_exists(DIR + p): return null
	var i := Image.load_from_file(DIR + p); i.generate_mipmaps(); return ImageTexture.create_from_image(i)
static func mat(cap: String, tint: Color, t := "", grain := 1.0, capk := 1.0, gain := 1.0, two := 0.0, back := 0.0) -> Material:
	if STYLE == "real" and two < 0.5:   # 실사: 진짜 금속 반사
		var s := StandardMaterial3D.new(); s.albedo_color = tint; if t != "": s.albedo_texture = img(t)
		if cap == "steel": s.albedo_color = Color(0.62, 0.62, 0.66); s.metallic = 0.95; s.roughness = 0.34
		elif cap == "gold": s.albedo_color = Color(0.86, 0.60, 0.25); s.metallic = 0.95; s.roughness = 0.30
		else: s.roughness = 0.82; s.metallic_specular = 0.3
		if cap != "soft": s.roughness_texture = img("detail.png"); s.roughness_texture_channel = 0; s.roughness = 0.62; s.uv1_scale = Vector3.ONE * 0.6
		s.vertex_color_use_as_albedo = false; s.cull_mode = BaseMaterial3D.CULL_DISABLED; return s
	var m := ShaderMaterial.new(); m.shader = load("res://taw/paint.gdshader"); m.set_shader_parameter("style", {"toon": 1, "chibi": 1, "pixel": 1, "anime": 2, "paint": 3, "lowpoly": 5}.get(STYLE, 0))
	m.set_shader_parameter("cap", img("m_%s.png" % cap)); m.set_shader_parameter("brush", img("brush.png")); m.set_shader_parameter("tint", tint)
	if t != "": m.set_shader_parameter("tex", img(t))
	if cap != "soft": m.set_shader_parameter("detail", img("detail.png")); m.set_shader_parameter("metal", 1.0 if cap == "steel" else 0.5)
	m.set_shader_parameter("grain", grain); m.set_shader_parameter("capk", capk); m.set_shader_parameter("gain", gain); m.set_shader_parameter("two", two); m.set_shader_parameter("back", back)
	if STYLE in ["toon", "chibi", "anime", "pixel"] and back < 0.5 and t != "eye.png":
		var o := ShaderMaterial.new(); o.shader = load("res://taw/outline.gdshader"); o.set_shader_parameter("width", {"toon": 0.0055, "chibi": 0.0065, "pixel": 0.004}.get(STYLE, 0.0022)); o.set_shader_parameter("ink", Color(0.04, 0.025, 0.05) if STYLE != "anime" else Color(0.22, 0.10, 0.12)); m.next_pass = o
	return m
static func c8(r: int, g: int, b: int) -> Color: return Color8(r, g, b)
static func pal(k: String) -> Color:
	var p: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).pal[k]; return Color8(int(p[0]), int(p[1]), int(p[2]))
static func hgain() -> float: return float(JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("hair_gain", 1.0))
static func mats() -> Dictionary:
	return {"cuirass": mat("soft", Color.WHITE, "cuirass.png", 0.5, 1.0, 0.95), "sh_front": mat("soft", Color.WHITE, "sh_front.png", 0.3, 0.5), "sh_back": mat("soft", Color.WHITE, "sh_back.png", 0.3, 0.5),
		"steel": mat("steel", Color.WHITE, "", 0.45, 1.0, 0.95), "cape": mat("soft", pal("cape"), "", 0.35, 1.0, 1.0, 0.0, 1.0), "plume": mat("soft", pal("plume")), "wood": mat("soft", pal("wood")), "slit": mat("soft", c8(12, 12, 18)), "flag": mat("soft", Color.WHITE, "flag.png", 0.3, 1.0, 1.0, 0.0, 1.0), "sword": mat("soft", Color.WHITE, "sword.png", 0.0, 0.45, 0.80), "blade": mat("steel", Color.WHITE, "", 0.6, 1.0, 1.25), "gold": mat("gold", Color.WHITE, "", 0.4, 1.0, 0.92),
		"blue": mat("soft", pal("cloth")), "tabard": mat("soft", pal("cloth"), "", 0.35, 1.0, 1.0, 0.0, 1.0), "cloth": mat("soft", pal("under"), "", 0.25), "leather": mat("soft", c8(104, 66, 52)), "leather2": mat("soft", c8(74, 46, 38)), "grip": mat("soft", c8(50, 58, 124)),
		"boot": mat("soft", c8(122, 82, 66)), "sole": mat("soft", c8(74, 48, 40)), "skin": mat("soft", c8(222, 146, 104), "", 0.3, 1.0, 0.9), "face": mat("soft", Color.WHITE, "face.png", 0.0, 0.25, 0.86, 1.0), "eye": mat("soft", Color.WHITE, "eye.png", 0.0, 0.0), "brow": mat("soft", Color.WHITE, "brow.png", 0.0, 0.3),
		"hair": mat("soft", pal("hair"), "hair.png", 0.0, 0.55, 1.1 * hgain()), "lock": mat("soft", pal("hair"), "strand.png", 0.0, 0.8, 1.2 * hgain())}
static func mesh(p: String, sk: Skeleton3D, M: Dictionary) -> ArrayMesh:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + p)); var out := ArrayMesh.new()
	for k in d:
		var a := []; a.resize(Mesh.ARRAY_MAX); var q: Dictionary = d[k]; var n: int = q.v.size() / 3
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var cc := PackedColorArray()
		for i in n: v.append(Vector3(q.v[i*3],q.v[i*3+1],q.v[i*3+2])); nn.append(Vector3(q.n[i*3],q.n[i*3+1],q.n[i*3+2])); uv.append(Vector2(q.u[i*2],q.u[i*2+1])); uv2.append(Vector2(q.u2[i*2],q.u2[i*2+1])); cc.append(Color(q.c[i*3]*0.77,q.c[i*3+1]*0.77,q.c[i*3+2]*0.77))
		a[0] = v; a[1] = nn; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_INDEX] = PackedInt32Array(q.i)
		if sk:
			var b := PackedInt32Array(); for s in q.b: b.append(maxi(0, sk.find_bone(s)))
			a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(q.w)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, M[k])
	return out
static func dress(H) -> void:
	H.build({"arms": JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("arms", "mace"), "outfit": "soldier", "hair": "", "skin": 1, "strong": 1.0, "build": 0.35, "frame": 1.12, "eye": "blue", "shape": "square", "morph": {"jaw": 0.3, "chin": 0.5, "eye_size": 0.6}, "dye": {"gambeson": Color(0.030,0.036,0.095), "doublet": Color(0.030,0.036,0.095), "hose": Color(0.028,0.032,0.080)}})
	for k in H.parts: H.parts[k].visible = false   # 겉모습은 전부 새것, 뼈대와 동작만 원본
	var sk: Skeleton3D = H.skel; var M := mats(); var ch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "chains.json"))
	for k in ch:   # 천 전용 뼈
		var par := sk.find_bone(ch[k].root)
		for i in ch[k].pts.size():
			var nm := "%s_%d" % [k, i + 1]; if sk.find_bone(nm) < 0: sk.add_bone(nm)
			var b := sk.find_bone(nm); var p: Array = ch[k].pts[i]; sk.set_bone_parent(b, par); sk.set_bone_rest(b, sk.get_bone_global_rest(par).affine_inverse() * Transform3D(Basis(), Vector3(p[0], p[1], p[2]))); sk.reset_bone_pose(b); par = b
	var mi := MeshInstance3D.new(); mi.name = "Armor"; mi.mesh = mesh("armor.json", sk, M)
	var s := Skin.new()
	for i in sk.get_bone_count(): s.add_bind(i, sk.get_bone_global_rest(i).affine_inverse())
	sk.add_child(mi); mi.skin = s; mi.skeleton = NodePath(".."); mi.extra_cull_margin = 1
	for at in sk.get_children():
		if at is BoneAttachment3D: at.visible = false   # 원본 무기는 감춘다
		if at is BoneAttachment3D and at.bone_name in ["hand_r", "lowerarm_l"] and FileAccess.file_exists(DIR + ("sword.json" if at.bone_name == "hand_r" else "shield.json")):
			at.visible = true; var g: Node3D = at.get_child(0)
			for c in g.get_children(): c.visible = false
			var w := MeshInstance3D.new(); w.mesh = mesh("sword.json" if at.bone_name == "hand_r" else "shield.json", null, M); g.add_child(w)
			if at.bone_name == "lowerarm_l": w.rotation = Vector3(0, 0, deg_to_rad(float(OS.get_environment("SR")) if OS.has_environment("SR") else -90.0)); w.position = Vector3(0, 0.06, 0.05)
			else: w.rotation.y = PI * 0.5; w.position.y = 0.0
static func big(H) -> void:   # 손을 키운다. 꼬마 캐릭터는 머리를 키우고 다리를 줄인다
	var L := [["hand_r", 1.34], ["hand_l", 1.34]]
	if STYLE == "chibi": L = [["head", 2.15], ["spine_01", 0.86], ["thigh_l", 0.66], ["thigh_r", 0.66], ["hand_r", 1.5], ["hand_l", 1.5], ["upperarm_l", 0.86], ["upperarm_r", 0.86]]
	for q in L: H.skel.set_bone_pose_scale(H.skel.find_bone(q[0]), Vector3.ONE * q[1])
	if STYLE == "chibi": var b: int = H.skel.find_bone("pelvis"); var p: Vector3 = H.skel.get_bone_pose_position(b); if absf(p.y) > absf(p.z): H.skel.set_bone_pose_position(b, Vector3(p.x, p.y * (0.68 if p.y > 0.75 else 1.0), p.z))
