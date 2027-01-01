extends Node
## 보는 법(오너 2026-12-27 21:53): 단추·V 로 바꾸고, 빈 곳을 끌면 돌려 보고, 두 손가락·휠로 멀고 가깝게. 지상전과 해전이 같이 쓴다.
signal changed
var view := 0
var names: Array = []
var zoom := 1.0
var orbit := Vector2.ZERO
var free_t := 0.0
var hud: Control
var host: Control
var button: Button
var key := ""
var fingers := {}

func open(on: Control, h: Control, save_key: String, labels: Array, top := 0.0) -> void:
	host = on
	hud = h
	key = save_key
	names = labels
	view = clampi(int(L._load_settings().get(key, 0)), 0, names.size() - 1)
	if OS.has_environment("VIEW") and GameState.no_save: view = int(OS.get_environment("VIEW"))   # 촬영
	on.add_child(self)
	var low := UISkin.small()
	if top == 0.0: top = 66.0 if low else 84.0
	button = UISkin.button("", "paper", Vector2(112, 40 if low else 44))
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)   # 오른쪽 위 막대 밑: 가운데 알림을 가리지 않게
	button.offset_left = -124
	button.offset_right = -12
	button.offset_top = top
	button.offset_bottom = top + (40 if low else 44)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(next)
	on.add_child(button)
	button.text = L.t(names[view])

func next() -> void:
	view = (view + 1) % names.size()
	orbit = Vector2.ZERO
	free_t = 0.0
	L._save_settings({key: view})
	button.text = L.t(names[view])
	changed.emit()

func tick(d: float) -> void:   # 손을 떼면 천천히 싸움 쪽으로 돌아온다
	free_t -= d
	if free_t <= 0.0: orbit = orbit.lerp(Vector2.ZERO, 1.0 - exp(-d * 1.4))

func _on_button(p: Vector2) -> bool:
	for id in hud.buttons:
		var b: Dictionary = hud.buttons[id]
		var sp: Array = hud.spot(b.slot)
		if b.show and p.distance_to(sp[0]) <= float(sp[1]) * 0.6: return true
	return false

func _input(e: InputEvent) -> void:
	if not is_instance_valid(host) or not host.is_visible_in_tree() or not is_instance_valid(hud): return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_V: next()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(0.6, zoom - 0.08)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(1.8, zoom + 0.08)
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT): _turn(e.relative)
	elif e is InputEventScreenTouch:
		if not e.pressed: fingers.erase(e.index)
		elif e.position.x > host.size.x * 0.45 and not _on_button(e.position): fingers[e.index] = e.position
	elif e is InputEventScreenDrag and fingers.has(e.index):
		if fingers.size() >= 2:
			for k in fingers:
				if k == e.index: continue
				zoom = clampf(zoom * (fingers[e.index] as Vector2).distance_to(fingers[k]) / maxf(10.0, e.position.distance_to(fingers[k])), 0.6, 1.8)
				break
		else: _turn(e.relative)
		fingers[e.index] = e.position

func _turn(v: Vector2) -> void:
	orbit.x = wrapf(orbit.x - v.x / host.size.y * 3.0, -PI, PI)
	orbit.y = clampf(orbit.y + v.y / host.size.y * 1.8, -0.5, 1.0)
	free_t = 2.6
