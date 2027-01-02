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
	if t == "hair.png": m.set_shader_parameter("cut", 1.0)
	if cap != "soft": m.set_shader_parameter("detail", img("detail.png")); m.set_shader_parameter("metal", 1.0 if cap == "steel" else 0.5)
	m.set_shader_parameter("grain", grain); m.set_shader_parameter("capk", capk); m.set_shader_parameter("gain", gain); m.set_shader_parameter("two", two); m.set_shader_parameter("back", 2.0 if t == "hair.png" else back)
	if STYLE in ["toon", "chibi", "anime", "pixel"] and back < 0.5 and t != "eye.png":
		var o := ShaderMaterial.new(); o.shader = load("res://taw/outline.gdshader"); o.set_shader_parameter("width", {"toon": 0.0055, "chibi": 0.0065, "pixel": 0.004}.get(STYLE, 0.0022)); o.set_shader_parameter("ink", Color(0.04, 0.025, 0.05) if STYLE != "anime" else Color(0.22, 0.10, 0.12)); m.next_pass = o
	return m
static func c8(r: int, g: int, b: int) -> Color: return Color8(r, g, b)
static func pal(k: String) -> Color:
	var p: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).pal[k]; return Color8(int(p[0]), int(p[1]), int(p[2]))
static func hgain() -> float: return float(JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("hair_gain", 1.0))
static func mats() -> Dictionary:
	return {"cuirass": mat("soft", Color.WHITE, "cuirass.png", 0.5, 1.0, 0.95), "sh_front": mat("soft", Color.WHITE, "sh_front.png", 0.3, 0.5), "sh_back": mat("soft", Color.WHITE, "sh_back.png", 0.3, 0.5),
		"steel": mat("steel", Color.WHITE, "", 0.45, 1.0, 0.95), "cape": mat("soft", pal("cape"), "", 0.35, 1.0, 1.0, 0.0, 1.0), "plume": mat("soft", pal("plume")), "wood": mat("soft", pal("wood")), "slit": mat("soft", c8(12, 12, 18)), "flag": mat("soft", Color.WHITE, "flag.png", 0.3, 1.0, 1.0, 0.0, 1.0), "sword": mat("soft", Color.WHITE, "sword.png", 0.0, 0.45, 0.80), "braid": mat("soft", Color.WHITE, "braid.png", 0.0, 0.45, 0.95), "trim": mat("soft", pal("trim"), "", 0.2, 0.8, 1.0), "bow": mat("soft", Color.WHITE, "bow.png", 0.0, 0.45, 0.95), "quiver": mat("soft", Color.WHITE, "quiver.png", 0.0, 0.45, 0.95), "arrow": mat("soft", Color.WHITE, "arrow.png", 0.0, 0.45, 0.95), "blade": mat("steel", Color.WHITE, "", 0.6, 1.0, 1.25), "gold": mat("gold", Color.WHITE, "", 0.4, 1.0, 0.92),
		"blue": mat("soft", pal("cloth")), "tabard": mat("soft", pal("cloth"), "", 0.35, 1.0, 1.0, 0.0, 1.0), "cloth": mat("soft", pal("under"), "", 0.25), "leather": mat("soft", c8(104, 66, 52)), "leather2": mat("soft", c8(74, 46, 38)), "grip": mat("soft", c8(50, 58, 124)),
		"boot": mat("soft", c8(122, 82, 66)), "sole": mat("soft", c8(74, 48, 40)), "skin": mat("soft", c8(222, 146, 104), "", 0.3, 1.0, 0.9), "hand": mat("soft", Color.WHITE, "hand.png", 0.0, 0.5, 0.92), "face": mat("soft", Color.WHITE, "face.png", 0.0, 0.18, 0.88, 1.0, 2.0), "eye": mat("soft", Color.WHITE, "eye.png", 0.0, 0.0), "brow": mat("soft", Color.WHITE, "brow.png", 0.0, 0.3),
		"hair": mat("soft", pal("hair"), "hair.png", 0.0, 0.38, 0.98 * hgain()), "lock": mat("soft", pal("hair"), "strand.png", 0.0, 0.8, 1.2 * hgain())}
static func lining(M: Dictionary) -> Material:
	var m: Material = M["cloth"].duplicate(); var cc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).get("cast", {})
	if m is ShaderMaterial:
		m.set_shader_parameter("back", 1.0)
		if cc.has("blue"): m.set_shader_parameter("tint", Color8(int(cc.blue[0] * 0.8), int(cc.blue[1] * 0.8), int(cc.blue[2] * 0.8)))
	return m
static var ART: ImageTexture
static func arted(k: String, M: Dictionary) -> Material:   # 원화 그림을 입힌 재질: 그림이 없는 곳만 원래 색으로
	var m: Material = M.get(k, M["cloth"]).duplicate()
	if m is ShaderMaterial:
		if not ART or ART.get_meta("dir", "") != DIR: ART = img("art.png"); ART.set_meta("dir", DIR)
		m.set_shader_parameter("art", ART); m.set_shader_parameter("arton", 1.0); m.set_shader_parameter("artcut", 1.0 if k == "cuirass" else 0.0); m.set_shader_parameter("tex", null)
		var cc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).get("cast", {})
		if cc.has(k): m.set_shader_parameter("tint", Color8(int(cc[k][0]), int(cc[k][1]), int(cc[k][2]))); m.set_shader_parameter("cap", img("m_soft.png"))
		elif k == "cuirass": m.set_shader_parameter("tint", Color8(138, 131, 146))
		m.set_shader_parameter("back", 1.0)
	return m
static func mesh(p: String, sk: Skeleton3D, M: Dictionary, X := Transform3D()) -> ArrayMesh:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + p)); var out := ArrayMesh.new()
	for k0 in d:
		var k: String = k0
		if OS.has_environment("KEY") and (k.begins_with("quiver") or k.begins_with("arrow")): continue   # 검사 사진: 몸 원화에 없는 소품은 뺀다(따로 그린 원화가 있다)
		if d[k0].v.size() < 9 or d[k0].i.size() < 3: continue   # 빈 조각은 건너뛴다(재질이 한 칸씩 밀리는 것 방지)
		if k.begins_with("cloth#"): 
			k = "under_"
			if not M.has(k): M[k] = lining(M)
		if k.ends_with("@") and not M.has(k): M[k] = arted(k.trim_suffix("@"), M)
		var a := []; a.resize(Mesh.ARRAY_MAX); var q: Dictionary = d[k0]; var n: int = q.v.size() / 3
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var cc := PackedColorArray()
		for i in n: v.append(X * Vector3(q.v[i*3],q.v[i*3+1],q.v[i*3+2])); nn.append((X.basis * Vector3(q.n[i*3],q.n[i*3+1],q.n[i*3+2])).normalized()); uv.append(Vector2(q.u[i*2],q.u[i*2+1])); uv2.append(Vector2(q.u2[i*2],q.u2[i*2+1])); cc.append(Color(q.c[i*3]*0.77,q.c[i*3+1]*0.77,q.c[i*3+2]*0.77))
		a[0] = v; a[1] = nn; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_INDEX] = PackedInt32Array(q.i)
		if sk:
			var b := PackedInt32Array(); for s in q.b: b.append(maxi(0, sk.find_bone(s)))
			a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(q.w)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, M[k])
	return out
static func dress(H) -> void:
	# castsoft: 원화를 입힌 병사의 강철 부품은 원화처럼 밝고 매끈하게
	H.build({"sex": JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("sex", "m"), "arms": JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("arms", "mace"), "outfit": "soldier", "hair": "", "skin": 1, "strong": 1.0, "build": 0.35, "frame": float(JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("frame", 1.12)), "eye": "blue", "shape": "square", "morph": {"jaw": 0.3, "chin": 0.5, "eye_size": 0.6}, "dye": {"gambeson": Color(0.030,0.036,0.095), "doublet": Color(0.030,0.036,0.095), "hose": Color(0.028,0.032,0.080)}})
	for k in H.parts: H.parts[k].visible = false   # 겉모습은 전부 새것, 뼈대와 동작만 원본
	var ft: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("fit"); if ft: H.scale *= float(ft.get("scale", 1.0))
	var sk: Skeleton3D = H.skel; var M := mats();
	if JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).has("cast") and M["steel"] is ShaderMaterial: M["steel"].set_shader_parameter("metal", 0.3); M["steel"].set_shader_parameter("grain", 0.12); M["steel"].set_shader_parameter("gain", 1.16); M["steel"].set_shader_parameter("tint", Color(0.97, 0.95, 1.0))
	var ch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "chains.json"))
	if FileAccess.file_exists(DIR + "joints.json"):   # 체형에 맞춰 뼈 길이를 바꾼다(회전은 그대로)
		var jt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "joints.json")); var G := {}
		for b in sk.get_bone_count(): G[b] = sk.get_bone_global_rest(b)
		H.set_meta("leg", float(jt.pelvis[1]) / maxf(0.01, (G[sk.find_bone("pelvis")] as Transform3D).origin.y))
		for b in sk.get_bone_count():
			var nm := sk.get_bone_name(b); if jt.has(nm): G[b] = Transform3D((G[b] as Transform3D).basis, Vector3(jt[nm][0], jt[nm][1], jt[nm][2]))
		for b in sk.get_bone_count():
			var p := sk.get_bone_parent(b); sk.set_bone_rest(b, (G[p] as Transform3D).affine_inverse() * G[b] if p >= 0 else G[b]); if sk.get_bone_name(b) != "pelvis": sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin)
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
		if at is BoneAttachment3D and at.bone_name == "hand_l" and FileAccess.file_exists(DIR + "bow.json"):   # 활: 왼손
			var gl: Node3D = at.get_child(0); var hl := sk.find_bone("hand_l"); var sg := float(JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json")).rc.get("bow_string", 0.12)); H.set_meta("bow", [gl.transform, sg])
			for bn: String in ["bow_str", "bow_arrow"]:
				if sk.find_bone(bn) < 0: sk.add_bone(bn)
				var bi := sk.find_bone(bn); sk.set_bone_parent(bi, hl); sk.set_bone_rest(bi, gl.transform * Transform3D(Basis(), Vector3(sg, 0, 0))); sk.reset_bone_pose(bi)
			sk.force_update_all_bone_transforms(); var wb := MeshInstance3D.new(); wb.name = "Bow"; wb.visible = not OS.has_environment("KEY"); wb.mesh = mesh("bow.json", sk, M, sk.get_bone_global_rest(hl) * gl.transform)
			var sb := Skin.new()
			for bi in sk.get_bone_count(): sb.add_bind(bi, sk.get_bone_global_rest(bi).affine_inverse())
			wb.skin = sb; sk.add_child(wb); wb.skeleton = NodePath(".."); wb.extra_cull_margin = 1
			var tag := Node3D.new(); gl.add_child(tag)
		if at is BoneAttachment3D and at.bone_name in ["hand_r", "lowerarm_l"] and FileAccess.file_exists(DIR + ("sword.json" if at.bone_name == "hand_r" else "shield.json")):
			at.visible = true; var g: Node3D = at.get_child(0)
			for c in g.get_children(): c.visible = false
			var w := MeshInstance3D.new(); w.mesh = mesh("sword.json" if at.bone_name == "hand_r" else "shield.json", null, M); g.add_child(w)
			if at.bone_name == "lowerarm_l": w.rotation = Vector3(0, 0, deg_to_rad(float(OS.get_environment("SR")) if OS.has_environment("SR") else -90.0)); w.position = Vector3(0, 0.06, 0.05)
			else: w.rotation.y = PI * 0.5; w.position.y = 0.0; fit_grip(H, g)
static func leg(H) -> void:   # 동작의 골반 높이를 다리 길이에 맞춘다(동작을 옮길 때마다 한 번)
	var k: float = H.get_meta("leg", 1.0); var b: int = H.skel.find_bone("pelvis"); H.skel.set_bone_pose_position(b, H.skel.get_bone_pose_position(b) * k)
static func big(H) -> void:   # 손을 키운다. 꼬마 캐릭터는 머리를 키우고 다리를 줄인다
	var L := [["hand_r", 1.34], ["hand_l", 1.34]]
	if STYLE == "chibi": L = [["head", 2.15], ["spine_01", 0.86], ["thigh_l", 0.66], ["thigh_r", 0.66], ["hand_r", 1.5], ["hand_l", 1.5], ["upperarm_l", 0.86], ["upperarm_r", 0.86]]
	for q in L: H.skel.set_bone_pose_scale(H.skel.find_bone(q[0]), Vector3.ONE * q[1])
	if STYLE == "chibi": var b: int = H.skel.find_bone("pelvis"); var p: Vector3 = H.skel.get_bone_pose_position(b); if absf(p.y) > absf(p.z): H.skel.set_bone_pose_position(b, Vector3(p.x, p.y * (0.68 if p.y > 0.75 else 1.0), p.z))

## 자루 굵기를 무기 모양에서 직접 재서, 무기를 그만큼 손바닥에서 띄우고 손가락·엄지를 닿을 때까지 감는다
static func handle_r() -> float:
	var R := []
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sword.json"))
	for k in q:
		var v: Array = q[k].v
		for i in range(0, v.size(), 3):
			if absf(v[i + 1]) < 0.045: R.append(Vector2(v[i], v[i + 2]).length())
	if R.size() < 4: return 0.013
	R.sort(); return clampf(R[int(R.size() * 0.7)], 0.009, 0.024)
static func palm(H) -> Dictionary:
	var at := func(n: String) -> Vector3: return H.skel.get_bone_global_rest(H.skel.find_bone(n + "_r")).origin
	var hand: Vector3 = at.call("hand"); var out: Vector3 = (at.call("index_01") - at.call("pinky_01")).normalized(); var ax: Vector3 = at.call("middle_01") - hand; ax = (ax - out * ax.dot(out)).normalized()
	return {"hand": hand, "out": out, "ax": ax, "inn": -ax.cross(out)}
const PAD := 0.0035   # 손가락 살 두께만큼 더 띄운다
static func fit_grip(H, g: Node3D) -> void:
	var P := palm(H); var r := handle_r() + PAD; var old: float = H.GRIP_R.get(str(H.ARMS[H.look.arms][0]), 0.0155); g.position += (P.inn as Vector3) * (r - old); H.set_meta("grip_r", r)
static func hold(H) -> void:
	if not H.has_meta("grip_r"): return
	var r: float = H.get_meta("grip_r"); var P := palm(H); var sk: Skeleton3D = H.skel; H._fingers("r", true, true, r, false, false)
	var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n + "_r")).origin
	var c: Vector3 = P.hand + (at.call("middle_01") - P.hand) * 0.82 + P.inn * (r + 0.0115)
	var t: Array = [at.call("thumb_01"), at.call("thumb_02"), at.call("thumb_03")]; t.append(t[2] + (t[2] - t[1]) * 0.9)
	# 엄지: 손가락 반대쪽에서 자루를 넘어와 집게손가락 쪽에 닿는 자세를 찾는다
	var goal: Vector3 = c + P.inn * (r + 0.008) + P.ax * 0.012 + P.out * 0.018; var x := [0.0, 0.0, 0.0, 0.3, 0.3]; var lim := [[-0.9, 0.9], [-0.9, 0.9], [-0.6, 0.6], [0.0, 0.85], [0.0, 1.0]]; var fl: Vector3 = (t[2] - t[1]).cross(P.inn).normalized()
	var cost := func(y: Array) -> float:
		var b: Basis = Basis(P.ax, y[0]) * Basis(P.out, y[1]) * Basis(P.inn, y[2]); var p: Vector3 = t[0]; var e := 0.0
		for j in 3:
			if j > 0: b = b * Basis(fl, y[2 + j])
			for s in [0.5, 1.0]:
				var v: Vector3 = p + b * (t[j + 1] - t[j]) * s - c; var d: float = (v - P.out * v.dot(P.out)).length(); var lack: float = maxf(0.0, r + 0.0065 - d); e += lack * lack * 60.0
			p += b * (t[j + 1] - t[j])
		return e + (p - goal).length_squared() + 0.00001 * (y[0] * y[0] + y[1] * y[1] + y[2] * y[2])
	var best: float = cost.call(x); var st := 0.4
	while st > 0.01:
		var moved := false
		for i in 5:
			for sg in [1.0, -1.0]:
				var y := x.duplicate(); y[i] = clampf(y[i] + sg * st, lim[i][0], lim[i][1]); var e: float = cost.call(y)
				if e < best: best = e; x = y; moved = true
		if not moved: st *= 0.5
	sk.set_bone_pose_rotation(sk.find_bone("thumb_01_r"), (Basis(P.ax, x[0]) * Basis(P.out, x[1]) * Basis(P.inn, x[2])).get_rotation_quaternion()); sk.set_bone_pose_rotation(sk.find_bone("thumb_02_r"), Quaternion(fl, x[3])); sk.set_bone_pose_rotation(sk.find_bone("thumb_03_r"), Quaternion(fl, x[4]))
	# 손끝: 끝마디를 자루에 더 감아 '대고만 있는' 손이 되지 않게 한다. 손가락은 가운뎃손가락 쪽으로 모은다
	var md: Vector3 = (at.call("middle_02") - at.call("middle_01")).normalized()
	for f: String in ["index", "middle", "ring", "pinky"]:
		for j: int in [1, 2, 3]:
			var bi: int = sk.find_bone("%s_0%d_r" % [f, j]); var q: Quaternion = sk.get_bone_pose_rotation(bi); var an: float = q.get_angle()
			if j == 1:
				var fd: Vector3 = (at.call(f + "_02") - at.call(f + "_01")).normalized(); sk.set_bone_pose_rotation(bi, q * Quaternion.IDENTITY.slerp(Quaternion(fd, md), 0.6)); continue
			if an > 0.01 and an < 3.0: sk.set_bone_pose_rotation(bi, Quaternion(q.get_axis(), an + float([0.0, 0.0, 0.10, 0.38][j])))
