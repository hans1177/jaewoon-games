extends Node3D
## 바다의 장부 S1 첫 장면: 바다·하늘·항구·배 조종·입항.
## 데이터는 로블록스판 Luau에서 뽑은 data/ports.json 을 읽는다(숫자를 여기서 고치지 않는다).

const WAVES := [Vector4(1.0, 0.4, 0.16, 46.0), Vector4(-0.6, 1.0, 0.12, 27.0), Vector4(0.3, -0.9, 0.08, 13.0)]
# S2: 두 항구 사이 왕복 교역(세계 지도·항로는 S3). 위치는 장면 좌표(m).
const PORTS := [
	{"id": "lisbon", "center": Vector3(0, 0, -260), "houses": ["amsterdam_house_2", "veracruz_house_merchant", "amsterdam_house_3", "veracruz_house_villa", "amsterdam_house_2", "veracruz_house_merchant"]},
	{"id": "london", "center": Vector3(520, 0, -900), "houses": ["amsterdam_house_3", "amsterdam_house_2", "amsterdam_house_3", "amsterdam_house_2", "amsterdam_house_3", "amsterdam_house_2"]},
]

var ports_data: Dictionary = {}
var ship: Node3D
var ship_speed := 0.0
var ship_heading := 0.0
var ship_length := 20.0
var ship_draft := 0.0
var cam: Camera3D
var cam_yaw := 0.0
var hud_title: Label
var hud_info: Label
var hud_prompt: Label
var port_center := Vector3(0, 0, -260)
var near_port := ""
var last_port := "lisbon"
var market: Control
var shot_market := false
var shot_ledger := false
var ledger_ui: Control
var shot_path := ""
var shot_frames := 0
var docked := false
var touch: Control
var quality := "high"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		if a.begins_with("--lang="):
			L.set_lang(a.substr(7))
		if a == "--shot-ledger":
			shot_ledger = true
			GameState.new_game("portugal")
		if a == "--shot-market":
			shot_market = true
			GameState.new_game("portugal")  # 촬영은 늘 새 게임 상태로
	ports_data = _load_json("res://data/ports.json")
	_build_environment()
	_build_ocean()
	for P in PORTS:
		_build_port(P.center, P.houses)
	_build_ship()
	_build_camera()
	_build_hud()
	_apply_quality()

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("데이터 없음: " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}

# ---------- 환경 ----------
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.30, 0.48, 0.72)
	mat.sky_horizon_color = Color(0.93, 0.80, 0.62)
	mat.ground_horizon_color = Color(0.70, 0.66, 0.60)
	mat.ground_bottom_color = Color(0.12, 0.20, 0.26)
	mat.sun_angle_max = 30.0
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.80, 0.72)
	env.fog_density = 0.0009
	env.fog_aerial_perspective = 0.4
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, 35, 0)
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300.0
	add_child(sun)

func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	plane.subdivide_width = 220
	plane.subdivide_depth = 220
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ocean.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = sm
	mi.name = "Ocean"
	add_child(mi)

# ---------- 항구 ----------
func _place(path: String, pos: Vector3, yaw_deg: float, target_size: float) -> Node3D:
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("모델 없음: " + path)
		return null
	var n: Node3D = scene.instantiate()
	add_child(n)
	var aabb := _aabb(n)
	var biggest: float = max(aabb.size.x, max(aabb.size.y, aabb.size.z))
	if target_size > 0.0 and biggest > 0.001:
		n.scale = Vector3.ONE * (target_size / biggest)
	n.rotation_degrees.y = yaw_deg
	aabb = _aabb(n)
	n.position = pos - Vector3(0, aabb.position.y - n.position.y, 0)
	return n

# 로블록스용으로 만든 원본은 색을 sRGB 값 그대로 glTF 선형 색칸에 적었다. 고도에서 원래 색으로 보이게 되돌린다.
func _fix_roblox_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
				dup.albedo_color = dup.albedo_color.srgb_to_linear()
				dup.roughness = max(dup.roughness, 0.7)
				mi.set_surface_override_material(i, dup)

func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out

func _build_port(port_center: Vector3, houses: Array) -> void:
	# 부두와 창고 거리. 바다 위로 2m 올린 석조 부두 위에 건물을 줄 세운다.
	var quay := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(220, 4, 70)
	quay.mesh = box
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.56, 0.47)
	stone.roughness = 0.95
	quay.material_override = stone
	quay.position = port_center + Vector3(0, 0.5, -20)
	quay.name = "Quay"
	add_child(quay)
	var top := port_center.y + 2.5
	for i in houses.size():
		_place("res://assets/town/%s.glb" % houses[i], port_center + Vector3(-80 + i * 32, top, -38), 180.0, 22.0)
	_place("res://assets/town/veracruz_bld_market_stalls.glb", port_center + Vector3(-20, top, -8), 0.0, 18.0)
	_place("res://assets/town/london_bld_lighthouse.glb", port_center + Vector3(118, top, 4), 0.0, 40.0)
	for i in 5:
		_place("res://assets/town/dock-side.glb", port_center + Vector3(-60 + i * 30, top - 1.8, 18), 0.0, 14.0)
	for i in 6:
		_place("res://assets/town/crate.glb", port_center + Vector3(-40 + i * 5.5, top, 6), float(i) * 23.0, 2.2)
	_place("res://assets/town/buoy.glb", port_center + Vector3(-30, 0, 70), 0.0, 4.0)
	_place("res://assets/town/buoy.glb", port_center + Vector3(40, 0, 70), 0.0, 4.0)

# ---------- 배 ----------
func _build_ship() -> void:
	ship = Node3D.new()
	ship.name = "PlayerShip"
	add_child(ship)
	var scene: PackedScene = load("res://assets/ships/carrack-v5.glb")
	var model: Node3D = scene.instantiate()
	ship.add_child(model)
	_fix_roblox_colors(model)
	var aabb := _aabb(model)
	var length: float = max(aabb.size.x, aabb.size.z)
	var s: float = 34.0 / max(length, 0.001)
	model.scale = Vector3.ONE * s
	aabb = _aabb(model)
	# 원본은 X축이 길면 90도 돌려 뱃머리가 -Z(앞)를 보게 한다.
	if aabb.size.x > aabb.size.z:
		model.rotation_degrees.y = 90.0
		aabb = _aabb(model)
	ship_length = max(aabb.size.x, aabb.size.z)
	model.position -= Vector3(aabb.get_center().x, 0, aabb.get_center().z)
	ship_draft = aabb.position.y + aabb.size.y * 0.18
	model.position.y -= ship_draft
	ship.position = Vector3(0, 0, 60)

func _wave_height(p: Vector2, t: float) -> Dictionary:
	# 셰이더와 같은 게르스트너 식(배가 파도를 탄다).
	var h := 0.0
	var nx := 0.0
	var nz := 0.0
	for w in WAVES:
		var k: float = TAU / w.w
		var c: float = sqrt(9.8 / k)
		var d := Vector2(w.x, w.y).normalized()
		var f: float = k * (d.dot(p) - c * t)
		var a: float = w.z / k
		h += a * sin(f)
		nx += d.x * w.z * cos(f)
		nz += d.y * w.z * cos(f)
	return {"h": h, "nx": nx, "nz": nz}

# ---------- 카메라 ----------
func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 2500.0
	add_child(cam)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_title = Label.new()
	hud_title.text = L.t("GAME_TITLE") + " · SEA LEDGER 1517"
	hud_title.position = Vector2(24, 18)
	hud_title.add_theme_font_size_override("font_size", 22)
	hud_title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	hud_title.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	hud_title.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_title)
	hud_info = Label.new()
	hud_info.position = Vector2(24, 52)
	hud_info.add_theme_font_size_override("font_size", 16)
	hud_info.add_theme_color_override("font_color", Color(0.96, 0.90, 0.78))
	hud_info.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	hud_info.add_theme_constant_override("outline_size", 5)
	layer.add_child(hud_info)
	# [모바일 대비] 터치 조작 + 마우스 겸용. 터치 기기에서 마우스 흉내 입력을 켠다.
	touch = load("res://scripts/touch_controls.gd").new()
	layer.add_child(touch)
	touch.dock_pressed.connect(_toggle_dock)
	market = load("res://scripts/market_ui.gd").new()
	market.visible = false
	layer.add_child(market)
	market.closed.connect(_toggle_dock)
	ledger_ui = load("res://scripts/ledger_ui.gd").new()
	layer.add_child(ledger_ui)
	hud_prompt = Label.new()
	hud_prompt.anchor_left = 0.5
	hud_prompt.anchor_right = 0.5
	hud_prompt.anchor_top = 0.3
	hud_prompt.position = Vector2(-200, 0)
	hud_prompt.size = Vector2(400, 40)
	hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_prompt.add_theme_font_size_override("font_size", 20)
	hud_prompt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	hud_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	hud_prompt.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_prompt)

func _toggle_dock() -> void:
	docked = not docked
	ship_speed = 0.0
	if docked:
		# 다른 항구에 닿으면 항해한 날만큼 날짜가 흐르고 시세가 기준으로 돌아간다(로블록스판 recover 규칙).
		if near_port != last_port:
			GameState.day += 3
			for k in GameState.stock.keys():
				GameState.stock[k] = TradeMath.recover(float(GameState.stock[k]), 3.0)
			last_port = near_port
			GameState.save_game()
		GameState.mark_visit(near_port)
		market.open(near_port)
	market.visible = docked

# [모바일 대비] 품질 단계: 폰(안드로이드·iOS)이나 --quality=low 면 그림자·파도 격자·안개를 낮춘다.
func _apply_quality() -> void:
	if OS.has_feature("mobile"):
		quality = "low"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = a.substr(10)
	# 작은 화면(폰)에서는 글자·버튼이 반으로 줄지 않게 UI 배율을 올린다.
	var vs := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") or vs.y < 500.0:
		get_tree().root.content_scale_factor = 1.7
	if quality != "low":
		return
	for n in find_children("*", "DirectionalLight3D", true, false):
		(n as DirectionalLight3D).directional_shadow_max_distance = 120.0
	var ocean := get_node_or_null("Ocean") as MeshInstance3D
	if ocean:
		var pm := ocean.mesh as PlaneMesh
		pm.subdivide_width = 110
		pm.subdivide_depth = 110
	Engine.max_fps = 30

func _port_name(pid := "") -> String:
	return GameState.port_name(pid if pid != "" else near_port)

func _physics_process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var throttle := Input.get_axis("throttle_down", "throttle_up")
	var rudder := Input.get_axis("rudder_right", "rudder_left")
	if touch and touch.stick != Vector2.ZERO:
		throttle = touch.stick.y
		rudder = -touch.stick.x
	if shot_path != "" and not shot_market and not shot_ledger:
		throttle = 0.6
		rudder = 0.15
	if not docked:
		ship_speed = move_toward(ship_speed, throttle * 14.0, delta * 4.0)
		ship_heading += rudder * delta * 0.5 * clamp(abs(ship_speed) / 6.0, 0.2, 1.0)
	var fwd := Vector3(-sin(ship_heading), 0, -cos(ship_heading))
	ship.position += fwd * ship_speed * delta
	# 바다 판은 배를 따라 움직인다(셰이더가 세계 좌표로 파도를 그려서 이음매가 없다).
	var ocean := get_node_or_null("Ocean") as Node3D
	if ocean:
		ocean.position = Vector3(snappedf(ship.position.x, 8.0), 0, snappedf(ship.position.z, 8.0))
	var w := _wave_height(Vector2(ship.position.x, ship.position.z), t)
	ship.position.y = lerp(ship.position.y, float(w.h) * 0.85, 0.2)
	var pitch: float = clamp(-float(w.nz) * 0.25, -0.12, 0.12)
	var roll: float = clamp(float(w.nx) * 0.25 - rudder * ship_speed * 0.004, -0.15, 0.15)
	ship.rotation = Vector3(pitch, ship_heading, roll)
	# 카메라: 배 뒤 비스듬히 위에서 부드럽게 따라간다.
	cam_yaw = lerp_angle(cam_yaw, ship_heading, delta * 1.5)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var want := ship.position + back * ship_length * 1.6 + Vector3(0, ship_length * 0.55, 0) + back.cross(Vector3.UP) * ship_length * 0.35
	cam.position = cam.position.lerp(want, clamp(delta * 3.0, 0.0, 1.0)) if cam.position.length() > 1.0 else want
	cam.look_at(ship.position + Vector3(0, ship_length * 0.12, 0) - back * ship_length * 0.4, Vector3.UP)
	var dist := 1e9
	var near := false
	for P in PORTS:
		var d := Vector2(ship.position.x - P.center.x, ship.position.z - P.center.z - 60).length()
		if d < dist:
			dist = d
			near_port = P.id
	near = dist < 90.0
	hud_info.text = L.t("HUD_SAIL", {"kn": "%.1f" % (abs(ship_speed) * 1.94), "hdg": "%03d" % int(fposmod(-rad_to_deg(ship_heading), 360.0)), "port": _port_name(), "dist": int(dist)}) + "\n" + L.t("HUD_FUNDS", {"coins": GameState.coins, "used": GameState.cargo_used(), "cap": GameState.cargo_cap()})
	hud_prompt.text = L.t("DOCK_PROMPT", {"port": _port_name()}) if near and not docked else (L.t("DOCKED_PROMPT", {"port": _port_name()}) if docked else "")
	if market and market.visible:
		hud_prompt.text = ""
	hud_title.visible = not (market and market.visible) and not (ledger_ui and ledger_ui.open)
	hud_info.visible = hud_title.visible
	if touch:
		touch.set_dock_visible((near or docked) and not (market and market.visible), L.t("UNDOCK") if docked else L.t("DOCK"))
	if Input.is_action_just_pressed("dock") and (near or docked):
		_toggle_dock()
	if shot_path != "":
		shot_frames += 1
		if shot_market and shot_frames == 20 and not docked:
			ship.position = Vector3(0, 0, -200)
			near_port = "lisbon"
			GameState.buy("lisbon", "salt", 3)
			_toggle_dock()
		if shot_market and shot_frames == 25 and ledger_ui:
			ledger_ui.set_open(false)
		if shot_ledger and shot_frames == 20:
			# 튜토리얼 한 바퀴를 실제 규칙으로 실행: 리스본 후추 5개 → 런던 입항 → 판매
			GameState.buy("lisbon", "pepper", 5)
			GameState.day += 3
			GameState.mark_visit("london")
			GameState.sell("london", "pepper", 5)
			ledger_ui.set_open(true)
		if shot_frames == 150:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shot_path)
			get_tree().quit()
