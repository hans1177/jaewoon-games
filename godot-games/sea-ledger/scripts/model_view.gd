extends SubViewportContainer
## 교역품 3D 돌려 보기(턴테이블) — 팝업용. 원판 Cargo 3D 모델(빌드 때 assets/shared/cargo 로 동기화)을 천천히 돌린다.
## 끌면 직접 돌리고, 손을 떼면 다시 천천히 돈다. 모델이 없으면 false 를 돌려준다(그때는 원화만).

const ROLE_REVIEW = preload("res://scripts/role_review.gd")

var vp: SubViewport
var holder: Node3D
var cam: Camera3D
var spin := 0.6          # 초당 회전(라디안)
var dragging := false
var yaw := 0.6
var sway := false        # 교역품 3D: 원화가 그려진 정면을 중심으로 좌우로 흔들며 보여 줌(뒷면은 AI 추정이라 흐림)
var sway_c := 0.0
var sway_t := 0.0


## Existing discovered zoology IDs with exact live fishing or approved knowledge-only registration.
## No fallback, surrogate, candidate folder scan, or fishing placement from the knowledge registry.
static func marine_specimen_path(id: String) -> String:
	if not GameState.discovered.has(id) or not id.begins_with("zoo_"): return ""
	var k: Dictionary = load("res://scripts/knowledge.gd").node(id)
	if str(k.get("disc", "")) != "zoology": return ""
	var exact := id + "_original"
	var active: Dictionary = load("res://scripts/fishing_view.gd").MODEL
	if not active.values().has(exact) and not _registered_knowledge_model(id, exact): return ""
	var path := "res://assets/animals/%s.glb" % exact
	return path if ResourceLoader.exists(path, "PackedScene") else ""

static func _registered_knowledge_model(id: String, exact: String) -> bool:
	var path := "res://data/native_knowledge_models.json"
	if not FileAccess.file_exists(path): return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or parsed.get("schema") != "sea-ledger-native-knowledge-model-registry-v1": return false
	var models: Variant = parsed.get("models", {})
	if not models is Dictionary: return false
	var row: Variant = models.get(id, {})
	if not row is Dictionary: return false
	return row.get("asset") == exact and row.get("route") == "knowledge_only" and row.get("status") == "REGISTERED_EXACT" and str(row.get("candidate_sha256", "")).length() == 64 and str(row.get("registration_proof_sha256", "")).length() == 64

func show_model(path: String, px: int, fit_round_popup := false, marine_specimen := false, review_mode := false, review_role: Dictionary = {}) -> bool:
	var still := false
	if marine_specimen:
		var settings: Dictionary = L._load_settings()
		still = bool(settings.get("reduce_motion", false)) or bool(settings.get("reduced_motion", false))
		spin = 0.0 if still else 0.28
		yaw = 0.0
		mouse_exited.connect(func(): dragging = false)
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
	vp.msaa_3d = Viewport.MSAA_2X if marine_specimen and px < 300 else Viewport.MSAA_4X
	vp.size = Vector2i(px, px)
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC   # 흰 소금·설탕이 날아가지 않게
	e.tonemap_white = 4.0
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.35
	vp.add_child(fill)
	holder = Node3D.new()
	vp.add_child(holder)
	var n: Node
	if not review_role.is_empty():
		if not review_mode or path != review_role.get("runtime_path"): return false
		n = ROLE_REVIEW.create_actor(holder, review_role)
		if n == null: return false
	else:
		n = ps.instantiate()
		if not n is Node3D:
			n.free()
			return false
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
			if not review_role.is_empty() and not mi.is_visible_in_tree(): continue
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
	# 둥근 나무 진열대(상품은 돌고 받침은 그대로)
	var rad := maxf(box.size.x, box.size.z) * 0.62
	if not marine_specimen:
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
	cam.transform = Transform3D(Basis(), Vector3(0, r * (0.18 if marine_specimen else 0.75), r * 2.95)).looking_at(Vector3(0, 0.0 if marine_specimen else -r * 0.08, 0), Vector3.UP)
	if fit_round_popup and not marine_specimen:
		# Move the camera in its up plane only; distance/FOV/stand stay unchanged.
		var inv := cam.transform.affine_inverse()
		var limit := tan(deg_to_rad(cam.fov * 0.5)) * 0.94
		var offset := 0.0
		for part in [[rad, 0.10 * r], [rad * 1.03, 0.135 * r]]:
			var front := inv * Vector3(0, -box.size.y * 0.5 - float(part[1]), float(part[0]))
			offset = minf(offset, front.y - front.z * limit)
		cam.v_offset = offset
	if marine_specimen and not review_mode:
		# Keep the actual rig/clip. Never rewrite animation resources shared with fishing.
		for node in n.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			if still:
				player.stop()
				continue
			for clip in ["Swim_Slow", "Swim_Idle", "Idle", "idle"]:
				if player.has_animation(clip):
					player.play(clip)
					if player.get_animation(clip).loop_mode == Animation.LOOP_NONE:
						player.animation_finished.connect(func(animation):
							if animation == clip: player.play(clip))
					break
	return true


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
