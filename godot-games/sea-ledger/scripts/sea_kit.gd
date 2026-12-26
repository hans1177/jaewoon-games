extends RefCounted
## 해전 소품을 깎아 만든다(외부 모형 없음): 대포 네 종류와 개조포, 나무통, 물병, 기뢰, 등불. 돌려 깎기(선반) + 나무·쇠 질감.
static var _mats: Dictionary = {}


static func mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	match kind:
		"iron":
			m.albedo_color = Color(0.13, 0.13, 0.14)
			m.metallic = 0.75
			m.roughness = 0.46
		"bronze":
			m.albedo_color = Color(0.56, 0.38, 0.17)
			m.metallic = 0.9
			m.roughness = 0.34
		"wood", "red":
			m.albedo_texture = load("res://assets/env/one_wood.webp")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/env/one_wood_n.webp")
			m.albedo_color = Color(0.62, 0.42, 0.26) if kind == "wood" else Color(0.55, 0.16, 0.10)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.6
			m.roughness = 0.85
		"rope":
			m.albedo_color = Color(0.58, 0.46, 0.30)
			m.roughness = 1.0
		"glass":
			m.albedo_color = Color(0.45, 0.86, 0.92, 0.72)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.08
			m.emission_enabled = true
			m.emission = Color(0.10, 0.42, 0.48)
		"cork":
			m.albedo_color = Color(0.62, 0.46, 0.30)
			m.roughness = 1.0
		"bore":
			m.albedo_color = Color(0.01, 0.01, 0.01)
			m.roughness = 1.0
		"glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.8, 1.15, 0.5)
	_mats[kind] = m
	return m


## 선반 깎기: prof = [[길이 자리, 반지름], ...]. 축은 -Z(앞)
static func lathe(on: Node3D, prof: Array, m: Material, n := 18, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in prof.size():
		for i in n + 1:
			var a := TAU * i / n
			s.set_uv(Vector2(float(i) / n * 2.0, float(prof[j][0])))
			s.add_vertex(Vector3(cos(a) * float(prof[j][1]), sin(a) * float(prof[j][1]), -float(prof[j][0])))
	for j in prof.size() - 1:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
				s.add_index(k)
	s.generate_normals()
	s.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	on.add_child(mi)
	return mi


static func box(on: Node3D, size: Vector3, at: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	on.add_child(mi)


## 대포 한 문(앞 = -Z, 미터). "tube" 자식이 쏠 때 뒤로 밀린다
## swivel 선회포(가느다란 청동, 받침쇠) · demi 중포 · culverin 장포(길고 가늘다) · mortar 구포(짧고 굵게 하늘로) · carronade · steam_gun
static func gun(kind: String) -> Node3D:
	var n := Node3D.new()
	var t := Node3D.new()
	t.name = "tube"
	n.add_child(t)
	var spec: Dictionary = {"swivel": [1.15, 0.085, "bronze"], "demi": [2.0, 0.20, "iron"], "culverin": [2.9, 0.155, "bronze"], "mortar": [1.05, 0.34, "iron"], "carronade": [1.25, 0.27, "iron"], "steam_gun": [2.1, 0.19, "bronze"]}
	var q: Array = spec.get(kind, spec.demi)
	var ln: float = q[0]
	var r: float = q[1]
	var m := mat(q[2])
	var pr: Array = [[-ln * 0.10, 0.0], [-ln * 0.10, r * 0.34], [-ln * 0.05, r * 0.42], [-ln * 0.03, r * 0.30], [0.0, r * 1.18], [ln * 0.04, r * 1.30], [ln * 0.07, r * 1.14]]
	for k in ([0.30, 0.52] if kind != "culverin" else [0.22, 0.40, 0.60, 0.78]):   # 포신 띠
		var w: float = r * lerpf(1.12, 0.86, k)
		pr.append_array([[ln * (k - 0.02), w], [ln * (k - 0.012), w * 1.13], [ln * (k + 0.012), w * 1.13], [ln * (k + 0.02), w]])
	pr.append_array([[ln * 0.92, r * 0.80], [ln * 0.955, r * 1.12], [ln, r * 1.08], [ln, r * 0.56], [ln * 0.94, r * 0.52]])
	lathe(t, pr, m)
	lathe(t, [[ln * 0.93, 0.0], [ln * 0.93, r * 0.54]], mat("bore"), 14)
	lathe(t, [[-r * 1.5, r * 0.26], [r * 1.5, r * 0.26]], m, 8, Vector3(0, 0, -ln * 0.42), Vector3(0, PI * 0.5, 0))   # 포이(회전축)
	if kind == "steam_gun":
		lathe(t, [[-0.35, 0.0], [-0.35, r * 1.5], [0.18, r * 1.5], [0.18, 0.0]], mat("iron"), 16)
	if kind == "swivel":
		box(n, Vector3(0.05, 0.42, 0.05), Vector3(0, -0.24, -ln * 0.42), mat("iron"))
	elif kind == "mortar":
		t.rotation.x = 0.92
		box(n, Vector3(1.0, 0.26, 1.2), Vector3(0, -0.34, -0.2), mat("wood"))
	else:
		for sd in [-1.0, 1.0]:
			box(n, Vector3(r * 0.7, r * 1.9, ln * 0.62), Vector3(sd * r * 1.55, -r * 1.25, -ln * 0.26), mat("red"))
			for z in [0.0, -ln * 0.50]:
				lathe(n, [[-0.05, 0.0], [-0.05, r * 0.95], [0.05, r * 0.95], [0.05, 0.0]], mat("wood"), 12, Vector3(sd * r * 2.15, -r * 2.2, z), Vector3(0, PI * 0.5, 0))
	n.set_meta("len", ln)
	return n


static func barrel(burn := true) -> Node3D:
	var n := Node3D.new()
	var up := Vector3(PI * 0.5, 0, 0)
	lathe(n, [[-1.0, 0.0], [-1.0, 0.60], [-0.95, 0.63], [-0.5, 0.76], [0.0, 0.81], [0.5, 0.76], [0.95, 0.63], [1.0, 0.60], [0.94, 0.57], [0.94, 0.0]], mat("wood"), 26, Vector3.ZERO, up)
	for z in [-0.78, -0.38, 0.38, 0.78]:
		var w: float = 0.815 - 0.19 * z * z
		lathe(n, [[z - 0.07, w - 0.01], [z - 0.07, w + 0.022], [z + 0.07, w + 0.022], [z + 0.07, w - 0.01]], mat("iron"), 26, Vector3.ZERO, up)
	if burn:   # 심지
		lathe(n, [[0.9, 0.035], [1.35, 0.03]], mat("rope"), 6, Vector3(0.2, 0, 0), up + Vector3(0.25, 0, 0))
	return n


static func bottle() -> Node3D:
	var n := Node3D.new()
	var up := Vector3(PI * 0.5, 0, 0)
	lathe(n, [[-0.9, 0.0], [-0.9, 0.50], [-0.82, 0.58], [0.15, 0.58], [0.42, 0.46], [0.62, 0.22], [0.72, 0.17], [1.12, 0.16], [1.14, 0.21], [1.22, 0.21], [1.22, 0.14]], mat("glass"), 24, Vector3.ZERO, up)
	lathe(n, [[1.12, 0.0], [1.12, 0.14], [1.42, 0.17], [1.42, 0.0]], mat("cork"), 12, Vector3.ZERO, up)
	for z in [-0.55, -0.1]:
		lathe(n, [[z - 0.035, 0.575], [z - 0.035, 0.625], [z + 0.035, 0.625], [z + 0.035, 0.575]], mat("rope"), 20, Vector3.ZERO, up)
	return n


static func mine() -> Node3D:
	var n := Node3D.new()
	var pr: Array = []
	for i in 13:
		var a := -PI * 0.5 + PI * i / 12.0
		pr.append([sin(a) * 0.85, cos(a) * 0.85])
	lathe(n, pr, mat("iron"), 24)
	lathe(n, [[-0.07, 0.86], [-0.07, 0.92], [0.07, 0.92], [0.07, 0.86]], mat("iron"), 24, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	for i in 9:   # 뿔 신관
		var d := Vector3.UP.rotated(Vector3.RIGHT, 0.85 if i > 0 else 0.0).rotated(Vector3.UP, TAU * i / 8.0)
		var h := lathe(n, [[0.78, 0.11], [1.02, 0.08], [1.08, 0.0]], mat("bronze"), 8)
		h.basis = Basis.looking_at(d, Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP)
	return n


static func lantern() -> Node3D:
	var n := Node3D.new()
	var up := Vector3(PI * 0.5, 0, 0)
	lathe(n, [[-0.26, 0.0], [-0.26, 0.17], [0.22, 0.20], [0.22, 0.0]], mat("glow"), 8, Vector3.ZERO, up)
	lathe(n, [[0.22, 0.27], [0.30, 0.24], [0.50, 0.05], [0.58, 0.0]], mat("bronze"), 8, Vector3.ZERO, up)
	lathe(n, [[-0.34, 0.0], [-0.34, 0.22], [-0.26, 0.24], [-0.26, 0.0]], mat("bronze"), 8, Vector3.ZERO, up)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		box(n, Vector3(0.03, 0.5, 0.03), Vector3(cos(a) * 0.2, 0, sin(a) * 0.2), mat("bronze"))
	return n


## 뱃전 재기: 앞뒤 자리마다 바깥 너비와 갑판 높이(모형 꼭짓점에서 직접 잰다)
static func hull_shape(ship: Node3D, ln: float) -> Array:
	var bins := 14
	var out: Array = []
	for i in bins:
		out.append(0.0)
	var inv := ship.global_transform.affine_inverse()
	for m in ship.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.is_in_group("dress"):
			continue
		var x := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var vs: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for k in range(0, vs.size(), maxi(1, vs.size() / 6000)):
				var v := x * vs[k]
				if v.y > ln * 0.035 and v.y < ln * 0.105:
					var b := int((v.z / ln + 0.5) * bins)
					if b >= 0 and b < bins and absf(v.x) < ln * 0.24:
						out[b] = maxf(out[b], absf(v.x))
	return out
