extends SubViewportContainer
## 교역품 3D 돌려 보기(턴테이블) — 팝업용. 원판 Cargo 3D 모델(빌드 때 assets/shared/cargo 로 동기화)을 천천히 돌린다.
## 끌면 직접 돌리고, 손을 떼면 다시 천천히 돈다. 모델이 없으면 false 를 돌려준다(그때는 원화만).

var vp: SubViewport
var holder: Node3D
var cam: Camera3D
var spin := 0.6          # 초당 회전(라디안)
var dragging := false
var yaw := 0.6
var sway := false        # 교역품 3D: 원화가 그려진 정면을 중심으로 좌우로 흔들며 보여 줌(뒷면은 AI 추정이라 흐림)
var sway_c := 0.0
var sway_t := 0.0


func show_model(path: String, px: int, goods_lighting := false, goods_board := false) -> bool:
	# 교역품 3D 제작부 모델은 원화 정면이 +x → 처음에 정면이 카메라(+z)를 보게 돌려 둔다
	if path.contains("goods3d_glb"):
		sway = true
		sway_c = -PI / 2
		yaw = sway_c
	if not ResourceLoader.exists(path):
		return false
	var ps := load(path) as PackedScene
	if ps == null:
		return false
	stretch = true
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(px, px)
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.60 if goods_lighting else 0.75
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.light_energy = 0.45 if goods_lighting else 0.85
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.20 if goods_lighting else 0.35
	vp.add_child(fill)
	holder = Node3D.new()
	vp.add_child(holder)
	var n := ps.instantiate()
	holder.add_child(n)
	# 모델 크기에 맞춰 가운데 놓고 카메라 거리 맞추기
	var box := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		for c in x.get_children():
			stack.append(c)
		if x is MeshInstance3D and (x as MeshInstance3D).mesh:
			var mi := x as MeshInstance3D
			var b := mi.transform * mi.get_aabb()
			var p := mi.get_parent()
			while p and p != holder:
				if p is Node3D:
					b = (p as Node3D).transform * b
				p = p.get_parent()
			box = b if first else box.merge(b)
			first = false
	if first:
		return false
	(n as Node3D).position = -box.get_center()
	var r := maxf(box.size.length() * 0.5, 0.01)
	if goods_board:
		_goods_display_board(box, r)
	else:
		# 둥근 나무 진열대(상품은 돌고 받침은 그대로)
		var rad := maxf(box.size.x, box.size.z) * 0.62
		for part in [[rad, r * 0.10, 0.0, Color(0.24, 0.13, 0.07)], [rad * 1.03, r * 0.035, r * 0.10, Color(0.52, 0.36, 0.14)]]:
			var disc := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = part[0]
			cm.bottom_radius = part[0]
			cm.height = part[1]
			cm.radial_segments = 48
			var dm := StandardMaterial3D.new()
			dm.albedo_color = part[3]
			dm.roughness = 0.6
			cm.material = dm
			disc.mesh = cm
			disc.position.y = -box.size.y * 0.5 - float(part[2]) - float(part[1]) * 0.5
			vp.add_child(disc)
	cam = Camera3D.new()
	cam.fov = 35
	cam.near = r * 0.01
	cam.far = r * 50
	vp.add_child(cam)
	# 아직 트리 밖이라 look_at 대신 변환을 직접 만든다(look_at 은 트리 안에서만 동작)
	cam.transform = Transform3D(Basis(), Vector3(0, r * 0.75, r * 2.95)).looking_at(Vector3(0, -r * 0.08, 0), Vector3.UP)
	return true

## Low, bevelled timber shop board; top plane is exactly the model AABB bottom.
## The texture is an existing Poly Haven CC0-derived game resource; no new art.
func _goods_display_board(box: AABB, r: float) -> void:
	var span := maxf(box.size.x, box.size.z)
	var w := span * 1.14
	var d := span * 1.08
	var h := r * 0.075
	var bevel := minf(span * 0.018, h * 0.24)
	var rings: Array = []
	for spec in [[-h, bevel], [-h + bevel, 0.0], [-bevel, 0.0], [0.0, bevel]]:
		var y := float(spec[0])
		var inset := float(spec[1])
		rings.append([
			Vector3(-w * 0.5 + inset, y, -d * 0.5 + inset),
			Vector3(w * 0.5 - inset, y, -d * 0.5 + inset),
			Vector3(w * 0.5 - inset, y, d * 0.5 - inset),
			Vector3(-w * 0.5 + inset, y, d * 0.5 - inset)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(rings.size() - 1):
		for i in range(4):
			var j := (i + 1) % 4
			_board_quad(st, [rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]])
	_board_quad(st, rings[3])
	_board_quad(st, [rings[0][3], rings[0][2], rings[0][1], rings[0][0]])
	st.generate_tangents()
	var board := MeshInstance3D.new()
	board.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.67, 0.53, 0.38)
	mat.roughness = 0.88
	mat.metallic = 0.0
	if ResourceLoader.exists("res://assets/env/one_wood.webp"):
		mat.albedo_texture = load("res://assets/env/one_wood.webp")
	if ResourceLoader.exists("res://assets/env/one_wood_n.webp"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/env/one_wood_n.webp")
		mat.normal_scale = 0.65
	# Lengthwise grain, projected from local coordinates on upper plane and edge faces.
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(1.65, 1.65, 1.65) / maxf(span, 0.01)
	board.material_override = mat
	board.position.y = -box.size.y * 0.5
	vp.add_child(board)

func _board_quad(st: SurfaceTool, q: Array) -> void:
	# Godot clockwise front-face winding. Explicit face normals retain the bevel.
	var ab: Vector3 = q[1] - q[0]
	var ac: Vector3 = q[2] - q[0]
	var n := -ab.cross(ac).normalized()
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(q[i])


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		dragging = (ev as InputEventMouseButton).pressed
	elif ev is InputEventScreenTouch:
		dragging = (ev as InputEventScreenTouch).pressed
	elif ev is InputEventMouseMotion and dragging:
		yaw += (ev as InputEventMouseMotion).relative.x * 0.012
	elif ev is InputEventScreenDrag:
		yaw += (ev as InputEventScreenDrag).relative.x * 0.012


func _process(d: float) -> void:
	if holder == null:
		return
	if not dragging:
		if sway:
			sway_t += d
			yaw = lerp_angle(yaw, sway_c + sin(sway_t * 0.7) * 0.75, minf(1.0, d * 2.5))   # 직접 돌린 뒤 손을 떼면 정면으로 돌아옴
		else:
			yaw += spin * d
	holder.rotation.y = yaw
