extends Node3D
## 나라 사업 공사장: 땅 다지기 → 비계 속에서 벽이 올라감 → 완성. 진행(0~1)은 post.gd 의 work_part.
## 건물은 port_arch 가 짓는 그 문화권 건물이고, 아직 못 지은 높이에서 잘라 보여 준다.
const Arch = preload("res://scripts/port_arch.gd")
const City = preload("res://scripts/port_city.gd")
const LOOK := {"korea": "icon", "portugal": "shipyard", "venice": "shipyard", "ottoman": "icon", "china": "warehouse", "new_spain": "icon", "spain": "icon", "england": "warehouse", "france": "icon",
	"netherlands": "icon", "denmark": "fort", "sweden": "warehouse", "swahili": "icon", "malabar": "warehouse", "japan": "warehouse"}
const WOOD := "9c7444"

func build(nid: String, pid: String, country: String, region: String, part: float) -> void:
	for c in get_children(): c.queue_free()
	var style: String = Arch.style_of(pid, country, region)
	var kind: String = LOOK.get(nid, "warehouse")
	var full: ArrayMesh = Arch.icon(style) if kind == "icon" else Arch.facility(kind, style)
	var bb := full.get_aabb()
	var k := minf(30.0 / maxf(bb.size.x, bb.size.z), 30.0 / maxf(1.0, bb.end.y))
	var h := bb.end.y * clampf((part - 0.10) / 0.86, 0.0, 1.0)
	if part > 0.10:
		var mi := MeshInstance3D.new()
		mi.mesh = full if part >= 1.0 else _cut(full, h)
		mi.material_override = City._arch_mat()
		mi.scale = Vector3.ONE * k
		add_child(mi)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := Vector3(bb.position.x * k - 1.6, 0, bb.position.z * k - 1.6)
	var hi := Vector3(bb.end.x * k + 1.6, 0, bb.end.z * k + 1.6)
	if part < 1.0:
		_scaffold(s, lo, hi, maxf(3.0, h * k + 2.4) if part > 0.10 else 2.2, part)
		_yard(s, lo, hi, part)
	else: _stone(s, lo, hi)
	s.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = s.commit()
	m.material_override = City._arch_mat()
	add_child(m)

## 짓다 만 모습: 정해진 높이 위의 점을 그 높이로 내려 벽 윗면을 판판하게 만든다
static func _cut(src: ArrayMesh, h: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		for q in v.size():
			if v[q].y > h:
				v[q].y = h
				if not n.is_empty(): n[q] = n[q].lerp(Vector3.UP, 0.5).normalized()
		a[Mesh.ARRAY_VERTEX] = v
		if not n.is_empty(): a[Mesh.ARRAY_NORMAL] = n
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

func _scaffold(s: SurfaceTool, lo: Vector3, hi: Vector3, top: float, part: float) -> void:
	var c := Arch.M(WOOD, 4)
	var plank := Arch.M("b08a58", 8)
	var nx := maxi(2, int((hi.x - lo.x) / 4.0))
	var nz := maxi(2, int((hi.z - lo.z) / 4.0))
	var pts: Array = []
	for i in nx + 1:
		var x := lerpf(lo.x, hi.x, float(i) / nx)
		pts.append(Vector3(x, 0, lo.z))
		pts.append(Vector3(x, 0, hi.z))
	for i in range(1, nz):
		var z := lerpf(lo.z, hi.z, float(i) / nz)
		pts.append(Vector3(lo.x, 0, z))
		pts.append(Vector3(hi.x, 0, z))
	for p in pts: Arch.cyl(s, p, 0.14, 0.11, top + 0.7, c, 6)
	var y := 2.6
	while y < top + 0.3 and part > 0.10:
		for z in [lo.z, hi.z]:
			Arch.box(s, Vector3(lo.x - 0.3, y, z - 0.5), Vector3(hi.x + 0.3, y + 0.12, z + 0.5), plank)
			Arch.beam(s, Vector3(lo.x, y + 1.1, z), Vector3(hi.x, y + 1.1, z), 0.1, 0.1, c)
		for x in [lo.x, hi.x]: Arch.box(s, Vector3(x - 0.5, y, lo.z), Vector3(x + 0.5, y + 0.12, hi.z), plank)
		var w := (hi.x - lo.x) / nx   # 엇갈린 버팀목
		for i in nx: Arch.beam(s, Vector3(lo.x + w * i, y - 2.5, hi.z + 0.1), Vector3(lo.x + w * (i + 1), y, hi.z + 0.1), 0.1, 0.1, c)
		Arch.beam(s, Vector3(lo.x + 1.0, y - 2.6, hi.z + 0.9), Vector3(lo.x + 2.6, y + 0.1, hi.z + 0.9), 0.5, 0.08, plank)   # 사다리판
		y += 2.8

## 마당: 다진 땅, 돌무더기, 목재, 모래, 도르래
func _yard(s: SurfaceTool, lo: Vector3, hi: Vector3, part: float) -> void:
	Arch.box(s, Vector3(lo.x - 1.0, 0.0, lo.z - 1.0), Vector3(hi.x + 1.0, 0.22, hi.z + 1.0), Arch.M("8a7657", 5))
	var left := 1.0 - part
	for i in int(4 + 14 * left):
		var a := Vector3(hi.x + 2.2 + (i % 4) * 0.62, 0.05 + int(i / 4.0) * 0.42, lo.z + 1.0)
		Arch.box(s, a, a + Vector3(0.52, 0.38, 6.5), Arch.M("a77c4b", 2))
	for i in int(5 + 12 * left):
		var a := Vector3(lo.x + 1.0 + (i % 6) * 1.15, 0.05 + int(i / 6.0) * 0.72, hi.z + 2.4)
		Arch.box(s, a, a + Vector3(1.0, 0.66, 0.9), Arch.M("c9bfa8", 5))
	Arch.cyl(s, Vector3(hi.x - 1.5, 0, hi.z + 3.4), 1.7, 0.1, 1.2, Arch.M("d2bd90", 5), 12)
	var base := Vector3(hi.x + 1.2, 0, hi.z + 1.6)
	var c := Arch.M(WOOD, 4)
	for p in [Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0), Vector3(0, 0, -1.4)]: Arch.beam(s, base + p, base + Vector3(0, 8.0, 0), 0.22, 0.2, c)
	Arch.beam(s, base + Vector3(0, 7.8, 0), base + Vector3(-4.2, 9.4, -1.0), 0.24, 0.22, c)
	Arch.box(s, base + Vector3(-4.24, 5.2, -1.04), base + Vector3(-4.16, 9.4, -0.96), Arch.M("c9b07a", 4))
	Arch.box(s, base + Vector3(-4.8, 4.4, -1.6), base + Vector3(-3.6, 5.2, -0.4), Arch.M("c9bfa8", 5))

## 완성: 이름을 새긴 돌
func _stone(s: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var p := Vector3(lo.x + 1.0, 0, hi.z + 3.0)
	Arch.box(s, p + Vector3(-1.4, 0, -0.8), p + Vector3(1.4, 0.4, 0.8), Arch.M("a59c88", 5))
	Arch.box(s, p + Vector3(-1.0, 0.4, -0.25), p + Vector3(1.0, 2.7, 0.25), Arch.M("d8d0bd", 5))
	for i in 5: Arch.box(s, p + Vector3(-0.7, 0.9 + i * 0.32, 0.25), p + Vector3(0.7 - (i % 2) * 0.3, 0.98 + i * 0.32, 0.28), Arch.M("6d6454", 5))
