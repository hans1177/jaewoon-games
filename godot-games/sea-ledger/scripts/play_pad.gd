extends Control
## 사냥·조업 조작판(오너 2026-12-27 18:19·18:20): 휴대폰 = 왼손 조이스틱 + 오른손 단추(누른 채 끌면 미세 조준), 게임패드 = 스틱·방아쇠, 마우스·글쇠는 그대로.
## 마지막으로 쓴 기기에 맞춰 화면 단추와 안내 말이 바뀐다.
const NetDial = preload("res://scripts/net_control_visual.gd")
signal down(id: String)
signal up(id: String)

var dev := "mouse"          # mouse · touch · pad
var move := Vector2.ZERO    # x 오른쪽 + · y 앞 +
var look := Vector2.ZERO    # 이번 틀에 고개를 돌린 만큼(화면 점). take_look() 으로 가져간다
var on := {}                # 눌린 단추
var stick := true           # 조이스틱을 쓰는가
var look_drag := true       # 빈 곳을 끌면 둘러보기
var keys: Array = []        # {id, label, icon, at: 오른쪽 아래에서 떨어진 점(배율 1), r, joy: 단추 번호, axis: 방아쇠 축, key: 글쇠, toggle, plate}
var _stick_id := -1
var _look_id := -1
var _o := Vector2.ZERO
var _knob := Vector2.ZERO
var _held := {}             # 손가락 → 단추
var _axis := {}
var glow := ""              # 안내가 가리키는 것("stick" 또는 단추 id)
var t := 0.0
var k := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("mobile") or OS.has_environment("TOUCH"): dev = "touch"
	elif not Input.get_connected_joypads().is_empty(): dev = "pad"
	if OS.has_environment("PAD"): dev = "pad"


func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l


func held(id: String) -> bool: return on.get(id, false)


func center(id: String) -> Vector2:
	if id == "stick": return Vector2(118, size.y / k - 112) * k
	for q in keys:
		if q.id == id: return size - (q.at as Vector2) * k
	return size * 0.5


func _key(q: Dictionary, v: bool) -> void:
	if q.get("toggle", false):
		if not v: return
		on[q.id] = not on.get(q.id, false)
		(down if on[q.id] else up).emit(q.id)
	else:
		if on.get(q.id, false) == v: return
		on[q.id] = v
		(down if v else up).emit(q.id)
	queue_redraw()


func let_go() -> void:   # 놀이가 멈출 때 눌린 것을 모두 놓는다
	_stick_id = -1
	_look_id = -1
	_held.clear()
	move = Vector2.ZERO
	for q in keys:
		if not q.get("toggle", false): on[q.id] = false


func _process(d: float) -> void:
	t += d
	k = 0.80 if UISkin.small() else 1.0
	var m := Vector2.ZERO
	if _stick_id >= 0:   # 조금만 밀어도 바로 걷고, 절반 넘게 밀면 다 민 것과 같다(오너 22:36 "반응이 느려")
		m = (_knob - _o) / (46.0 * k) * Vector2(1, -1)
		var n := m.length()
		m = m / n * pow(clampf((n - 0.10) / 0.90, 0.0, 1.0), 0.7) if n > 0.10 else Vector2.ZERO
	m += Vector2(Input.get_axis("ui_left", "ui_right"), 0) * (0.0 if dev == "pad" else 1.0)
	if Input.is_physical_key_pressed(KEY_W): m.y += 1
	if Input.is_physical_key_pressed(KEY_S): m.y -= 1
	if Input.is_physical_key_pressed(KEY_D): m.x += 1
	if Input.is_physical_key_pressed(KEY_A): m.x -= 1
	for j in Input.get_connected_joypads():
		var l := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), -Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		var r := Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y))
		if l.length() > 0.18:
			m += l
			dev = "pad"
		if r.length() > 0.14:
			look += r * r.length() * d * 620.0
			dev = "pad"
		for q in keys:
			if q.has("axis"):
				var v := Input.get_joy_axis(j, q.axis) > 0.45
				if v != _axis.get(q.id, false):
					_axis[q.id] = v
					if v: dev = "pad"
					_key(q, v)
	move = m.limit_length(1.0)
	queue_redraw()


func _input(e0: InputEvent) -> void:
	if not is_visible_in_tree(): return
	var e := make_input_local(e0)
	if e is InputEventScreenTouch:
		dev = "touch"
		if e.pressed:
			for q in keys:
				if e.position.distance_to(center(q.id)) < float(q.r) * k * 1.25:
					_held[e.index] = q
					_key(q, true)
					get_viewport().set_input_as_handled()
					return
			if stick and _stick_id < 0 and e.position.x < size.x * 0.42 and e.position.y > size.y * 0.30:
				_stick_id = e.index
				_o = e.position
				_knob = e.position
			elif look_drag and _look_id < 0 and e.position.y > size.y * 0.20: _look_id = e.index
		else:
			if _held.has(e.index):
				_key(_held[e.index], false)
				_held.erase(e.index)
			if e.index == _stick_id: _stick_id = -1
			if e.index == _look_id: _look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id:
			_knob = e.position
			if _knob.distance_to(_o) > 70.0 * k: _o = _knob - (_knob - _o).limit_length(70.0 * k)   # 손가락을 따라오는 스틱: 방향을 돌리면 바로 먹는다
		elif e.index == _look_id or _held.has(e.index) and look_drag: look += e.relative * 1.15
	elif e is InputEventJoypadButton:
		dev = "pad"
		for q in keys:
			if q.get("joy", -1) == e.button_index:
				_key(q, e.pressed)
				get_viewport().set_input_as_handled()
	elif e is InputEventKey and not e.echo:
		for q in keys:
			if q.get("key", -1) == e.physical_keycode:
				if dev != "mouse": dev = "mouse"
				_key(q, e.pressed)
				get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.relative.length() > 3.0 and not OS.has_feature("mobile") and not OS.has_environment("TOUCH"): dev = "mouse"


static var _pics := {}
static var _plate_styles := {}
static func _plate_style(kind: String) -> StyleBoxTexture:
	if not _plate_styles.has(kind): _plate_styles[kind] = UISkin.kit(kind, true)
	return _plate_styles[kind]
static func _pic(p: String) -> Texture2D:   # 그리는 동안 놓치면 흰 네모가 된다: 붙들어 둔다
	if not _pics.has(p): _pics[p] = load(p)
	return _pics[p]


const JOY := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}
func _draw() -> void:
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var brass := Color(0.90, 0.72, 0.38)
	if dev == "touch" and stick:
		var c := _o if _stick_id >= 0 else center("stick")
		var a := 1.0 if _stick_id >= 0 else 0.55
		var kn := _knob if _stick_id >= 0 else c
		var bp := "res://assets/ui/pad/stick_base.webp"
		if ResourceLoader.exists(bp):
			draw_texture_rect(_pic(bp), Rect2(c - Vector2.ONE * 74 * k, Vector2.ONE * 148 * k), false, Color(1, 1, 1, 0.80 * a))
			draw_texture_rect(_pic("res://assets/ui/pad/stick_knob.webp"), Rect2(kn - Vector2.ONE * 32 * k, Vector2.ONE * 64 * k), false, Color(1, 1, 1, 0.55 + 0.45 * a))
		else:
			draw_circle(c, 70 * k, Color(0.07, 0.05, 0.03, 0.34 * a + 0.05))
			draw_arc(c, 70 * k, 0, TAU, 48, Color(brass, 0.75 * a), 3.0, true)
			draw_circle(kn, 29 * k, Color(brass, 0.80 * a))
		if glow == "stick": draw_arc(c, (80 + 6 * sin(t * 6.0)) * k, 0, TAU, 48, Color(1, 0.9, 0.5), 4.0, true)
	if dev == "mouse": return
	for q in keys:
		var c := center(q.id)
		var r := float(q.r) * k * (0.92 if held(q.id) else 1.0)
		if q.get("plate", false):
			_plate_key(q, c, r, f)
			continue
		var ip := "res://assets/ui/pad/%s.webp" % q.icon
		var net_dial: Variant = q.get("net_dial")
		var has := net_dial is Dictionary or ResourceLoader.exists(ip)
		var fs := int((16 if r > 40 * k else 14) * maxf(k, 0.9))
		if net_dial is Dictionary: NetDial.paint(self, c, r, net_dial)
		elif has: draw_texture_rect(_pic(ip), Rect2(c - Vector2(r, r) * 1.06, Vector2(r, r) * 2.12), false, Color(1.25, 1.2, 1.1) if held(q.id) else Color(1, 1, 1, 0.94))   # 그림에 황동 테가 함께 있다
		else:
			draw_circle(c, r, Color(0.30, 0.20, 0.09, 0.80) if held(q.id) else Color(0.07, 0.05, 0.03, 0.52))
			draw_arc(c, r, 0, TAU, 48, Color(brass, 0.95), 3.0, true)
		var s := L.t(q.label)
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := c.y + (r + fs * 0.85 if has else fs * 0.36)
		draw_string_outline(f, Vector2(c.x - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.05, 0.03, 0.02, 0.9))
		draw_string(f, Vector2(c.x - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.84))
		if dev == "pad":
			var b: String = JOY.get(q.get("joy", -1), "RT" if q.get("axis", -1) == JOY_AXIS_TRIGGER_RIGHT else "LT")
			var p := c + Vector2(-r * 0.75, -r * 0.75)
			draw_circle(p, 13, Color(0.05, 0.04, 0.03, 0.95))
			draw_arc(p, 13, 0, TAU, 24, brass, 2.0, true)
			draw_string(ThemeDB.fallback_font, p + Vector2(-5 * b.length(), 5), b, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		if glow == q.id: draw_arc(c, r + (10 + 6 * sin(t * 6.0)) * k, 0, TAU, 48, Color(1, 0.9, 0.5), 4.0, true)


## 사냥 회피만 기존 남색 버튼판+지상전 청동 부조를 재사용. 누르는 원래 히트박스는 그대로다.
func _plate_key(q: Dictionary, c: Vector2, r: float, f: Font) -> void:
	var rect := Rect2(c - Vector2(r * 1.11, r * 0.90), Vector2(r * 2.22, r * 1.80))
	draw_style_box(_plate_style("ink_down" if held(q.id) else "ink"), rect)
	var path := "res://assets/ui/frame/icon/%s.png" % q.icon
	var icon_r := r * 1.04
	if ResourceLoader.exists(path):
		draw_texture_rect(_pic(path), Rect2(c - Vector2(icon_r * 0.5, r * 0.78), Vector2.ONE * icon_r), false)
	var fs := int(14 * maxf(k, 0.9))
	var label := L.t(q.label)
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(f, c + Vector2(-w * 0.5, r * 0.61), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.05, 0.03, 0.02, 0.9))
	draw_string(f, c + Vector2(-w * 0.5, r * 0.61), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.84))
	if dev == "pad":
		var b: String = JOY.get(q.get("joy", -1), "")
		var badge := Rect2(rect.position + Vector2(-4, -4), Vector2(19, 19))
		draw_style_box(_plate_style("plate"), badge)
		draw_string(ThemeDB.fallback_font, badge.position + Vector2(5, 14), b, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if glow == q.id:
		draw_rect(rect.grow(3.0 + (1.0 + sin(t * 6.0)) * 2.0), Color(1, 0.9, 0.5), false, 2.0)
