extends Node
## 다른 화면(사냥·과수·방·카드·꾸미기)이 바다를 다 덮는 동안 뒤 세계를 재운다(오너 2026-12-27 17:51 "프레임 너무 떨어져").
## 전에는 보이지 않는 바다·항구·주민 열아홉이 뒤에서 계속 그려지고 걸어 다녔다. 여러 화면이 겹치면 마지막 하나가 닫힐 때 깨운다.
## 3D 화면(vp)을 넘기면 기기 빠르기에 맞춰 선명함을 저절로 정한다.
## 폰 화질의 바닥을 정해 둔다(오너 2026-12-27 21:42 "화질이 구려"): 전에는 UI 배율 때문에 가로 900 점에서 절반까지 더 줄어 그림이 네모로 깨졌다.
const STEPS := [1.0, 0.88, 0.76, 0.66]
const LIVE := [0.80, 0.70, 0.62, 0.55]   # 바다를 그대로 쓰는 화면은 기기 해상도가 기준
## 그림 설정(오너 2026-12-28 00:03 "렉이 있네, 설정에서 되나"): smooth 부드럽게 · balance 균형(폰 추천) · sharp 선명하게(PC 추천)
## [세로 점 수, 시작 선명함 칸, 계단 현상 줄이기, 먼 풀숲, 목표 프레임]
const GFX := {"minimum": [360.0, 3, false, false, 30], "smooth": [480.0, 1, false, false, 60], "balance": [600.0, 1, false, true, 60], "sharp": [720.0, 0, true, true, 60]}
# Art style is independent of rendering resolution and saved separately.
# Default follows the chosen semi-stylized art direction; "realistic" restores the old material response.
static var _art_style := ""
static func art_style() -> String:
	if _art_style == "":
		var stored := str(L._load_settings().get("art_style", "cartoon"))
		_art_style = stored if stored in ["cartoon", "realistic"] else "cartoon"
	return _art_style

static func apply_art_style() -> void:
	var cartoon := art_style() == "cartoon"
	RenderingServer.global_shader_parameter_set("mare_visual_toon", 1.0 if cartoon else 0.0)
	var tree := Engine.get_main_loop() as SceneTree
	if tree: tree.call_group("mare_toon_material_controller", "set_cartoon", cartoon)

static func set_art_style(k: String) -> void:
	if k not in ["cartoon", "realistic"]: return
	_art_style = k
	L._save_settings({"art_style": k})
	apply_art_style()

static var _gfx := ""
static func gfx() -> String:
	if _gfx == "": _gfx = str(L._load_settings().get("gfx", ""))
	if not GFX.has(_gfx): _gfx = "balance" if UISkin.small() else "sharp"
	return _gfx

static func set_gfx(k: String) -> void:   # 열려 있는 화면에도 바로 먹는다
	_gfx = k
	L._save_settings({"gfx": k})
	Engine.get_main_loop().call_group("sea_graphics", "_apply_sea_graphics")
	Engine.get_main_loop().call_group("quiet", "_apply_gfx")
	for b in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("sharp_box"): b.get_meta("fit").call()

func _apply_gfx() -> void:
	if vp == null: return
	var g: Array = GFX[gfx()]
	if vp is SubViewport: vp.msaa_3d = Viewport.MSAA_2X if g[2] else Viewport.MSAA_DISABLED
	_lean = not g[3]
	for n in vp.find_children("*", "GeometryInstance3D", true, false):
		if n.is_in_group("extra_detail"): n.visible = g[3]
	step = g[1]
	vp.scaling_3d_scale = (LIVE if live else STEPS)[step]
	if UISkin.small(): Engine.max_fps = g[4]
	_t = -1.2
	_c = 0

static var _n := 0
static var _fps := 0
var vp: Viewport
var live := false            # 바다를 그대로 쓰는 화면(조업): 재우지 않고 항구 살림만 쉬게 하고 선명함을 기기에 맞춘다
var _was := 1.0
var step := 0
var _lean := false
var crowd := false: set = _crowd   # 항구를 걸을 때는 주민과 수레가 그대로 산다
func _crowd(v: bool) -> void:
	crowd = v
	if v: _port(true)
var _t := -1.2
var _c := 0


## 3D 화면을 UI 배율과 상관없이 제 해상도로 그린다(폰 세로 720, PC 세로 1080 까지)
static func sharp(box: SubViewportContainer, scaled_view := false) -> void:
	var fit := func():
		if not is_instance_valid(box) or not box.is_inside_tree(): return
		var par := box.get_parent_control()
		var s: Vector2 = par.size if par else box.get_viewport_rect().size
		if s.x < 2.0: return
		var want := minf(float(DisplayServer.window_get_size().y), GFX[gfx()][0] if UISkin.small() else {"minimum": 480.0, "smooth": 720.0, "balance": 900.0, "sharp": 1080.0}[gfx()])
		var k := clampf(want / box.get_viewport_rect().size.y, 1.0, 3.0)
		# 최저 화질에서는 UI 논리 해상도보다 작은 3D 화면도 허용한다.
		# 기존 3D 배율(STEPS)까지 고려해 실제 3D 높이가 설정 목표를 초과하지 않도록.
		if scaled_view and gfx() == "minimum":
			k = minf(k, clampf(want / maxf(1.0, s.y * float(STEPS[GFX["minimum"][1]])), 0.5, 3.0))
		box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		box.position = Vector2.ZERO
		box.size = s * k
		box.scale = Vector2.ONE / k
	box.add_to_group("sharp_box")
	box.set_meta("fit", fit)
	box.ready.connect(func():
		fit.call()
		if box.get_parent_control(): box.get_parent_control().resized.connect(fit))


static func hush(view: Node, sub: Viewport = null, on_sea := false) -> Node:
	var q = load("res://scripts/quiet.gd").new()
	q.vp = sub
	q.live = on_sea
	view.add_child(q)
	return q


func _enter_tree() -> void:
	if live:
		_was = vp.scaling_3d_scale
		_fps = Engine.max_fps
		if UISkin.small():
			Engine.max_fps = GFX[gfx()][4]
			vp.scaling_3d_scale = minf(_was, LIVE[0])
		_port(false)
		return
	_n += 1
	if _n > 1: return
	_fps = Engine.max_fps
	if UISkin.small(): Engine.max_fps = GFX[gfx()][4]   # 뒤가 쉬니 손맛 나는 60 을 노린다. 못 버티면 30 으로 고르게
	get_tree().root.disable_3d = true
	_sleep(true)


func _ready() -> void:
	add_to_group("quiet")
	if vp and (UISkin.small() or gfx() != "sharp"): _apply_gfx.call_deferred()


func _port(on: bool) -> void:   # 멀리 있는 항구의 주민·수레는 보이지 않으니 쉰다
	var m := get_tree().current_scene
	if m == null or not is_instance_valid(m.get("port_root")): return
	for c in m.port_root.get_children():
		if str(c.name) in ["PortFolk", "PortTraffic"]:
			c.visible = on
			c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _exit_tree() -> void:
	if live:
		vp.scaling_3d_scale = _was
		Engine.max_fps = _fps
		_port(true)
		return
	_n -= 1
	if _n > 0: return
	Engine.max_fps = _fps
	get_tree().root.disable_3d = false
	_sleep(false)


func _sleep(on: bool) -> void:   # 바다 장면의 3D 갈래만 재운다(화면 UI·소리는 그대로)
	var m := get_tree().current_scene
	if m == null: return
	for c in m.get_children():
		if c is Node3D and not c.is_in_group("awake"): c.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _process(d: float) -> void:
	if vp == null: return
	_t += d
	if _t < 0.0: return
	_c += 1
	if _t < 1.5: return
	var fps := _c / _t
	_t = -0.6
	_c = 0
	var goal := 52.0 if Engine.max_fps == 60 or Engine.max_fps == 0 else 27.0
	if fps >= goal * (0.96 if UISkin.small() else 0.55): return
	var l: Array = LIVE if live else STEPS
	if step == 1 and not live and not _lean:   # 흐리게 하기 전에 먼 풀숲부터 덜어 낸다
		_lean = true
		for n in vp.find_children("*", "GeometryInstance3D", true, false):
			if n.is_in_group("extra_detail"): n.visible = false
	elif step < l.size() - 1:
		step += 1
		vp.scaling_3d_scale = l[step]
	elif Engine.max_fps != 30 and UISkin.small():   # 들쭉날쭉한 45 보다 고른 30 이 낫다. 30 이면 여유가 생기니 선명함을 되돌린다
		Engine.max_fps = 30
		step = 1
		vp.scaling_3d_scale = l[step]
