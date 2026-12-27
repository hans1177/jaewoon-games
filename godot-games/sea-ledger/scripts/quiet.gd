extends Node
## 다른 화면(사냥·과수·방·카드·꾸미기)이 바다를 다 덮는 동안 뒤 세계를 재운다(오너 2026-12-27 17:51 "프레임 너무 떨어져").
## 전에는 보이지 않는 바다·항구·주민 열아홉이 뒤에서 계속 그려지고 걸어 다녔다. 여러 화면이 겹치면 마지막 하나가 닫힐 때 깨운다.
## 3D 화면(vp)을 넘기면 기기 빠르기에 맞춰 선명함을 저절로 정한다.
const STEPS := [1.0, 0.85, 0.7, 0.58, 0.48]
static var _n := 0
static var _fps := 0
var vp: Viewport
var live := false            # 바다를 그대로 쓰는 화면(조업): 재우지 않고 항구 살림만 쉬게 하고 선명함을 기기에 맞춘다
var _was := 1.0
var step := 0
var _t := -1.2
var _c := 0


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
		if UISkin.small(): Engine.max_fps = 60
		_port(false)
		return
	_n += 1
	if _n > 1: return
	_fps = Engine.max_fps
	if UISkin.small(): Engine.max_fps = 60   # 뒤가 쉬니 손맛 나는 60 을 노린다. 못 버티면 30 으로 고르게
	get_tree().root.disable_3d = true
	_sleep(true)


func _ready() -> void:
	if vp and UISkin.small():
		step = 1
		vp.scaling_3d_scale = minf(vp.scaling_3d_scale, STEPS[step])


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
	if step < STEPS.size() - 1:
		step += 1
		vp.scaling_3d_scale = STEPS[step]
		if step == 3 and not live:
			for n in vp.find_children("*", "GeometryInstance3D", true, false):
				if n.is_in_group("extra_detail"): n.visible = false
	elif Engine.max_fps != 30 and UISkin.small(): Engine.max_fps = 30; step = 2; vp.scaling_3d_scale = STEPS[step]   # 들쭉날쭉한 45 보다 고른 30 이 낫다
