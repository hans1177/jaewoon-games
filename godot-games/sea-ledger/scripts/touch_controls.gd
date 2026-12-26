extends Control
## 모바일 터치 조작(PC에서도 마우스로 동작). 고정 하단 버튼 없음(시야 보호):
## 화면 왼쪽 절반 아무 곳이나 누르면 그 자리에 떠오르는 조이스틱(위아래=속도, 좌우=키).
## 입항 버튼은 오른쪽 가운데 높이에 둔다. 손가락 터치 영역은 최소 64px.

signal dock_pressed

var stick := Vector2.ZERO          # x: 키(-1 왼쪽~1 오른쪽), y: 속도(-1 뒤~1 앞)
var _touch_id := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
const RADIUS := 90.0
var dock_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	dock_button = UISkin.button("입항", "gold", Vector2(150, 74))
	dock_button.anchor_left = 1.0
	dock_button.anchor_right = 1.0
	dock_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dock_button.anchor_top = 0.45
	dock_button.anchor_bottom = 0.45
	dock_button.offset_left = -180
	dock_button.offset_right = -30
	dock_button.add_theme_font_size_override("font_size", 24)
	dock_button.icon = UISkin.icon("port")
	dock_button.visible = false
	dock_button.pressed.connect(func(): dock_pressed.emit())
	add_child(dock_button)

func set_dock_visible(v: bool, label: String) -> void:
	dock_button.visible = v
	dock_button.text = label

func _input(event: InputEvent) -> void:
	var w := get_viewport_rect().size.x
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed and _touch_id == -1 and e.position.x < w * 0.5:
			_touch_id = e.index
			_origin = e.position
			_knob = e.position
		elif not e.pressed and e.index == _touch_id:
			_touch_id = -1
			stick = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			var off := (d.position - _origin).limit_length(RADIUS)
			_knob = _origin + off
			stick = Vector2(off.x / RADIUS, -off.y / RADIUS)
			queue_redraw()

func _draw() -> void:
	if _touch_id == -1:
		return
	draw_circle(_origin, RADIUS, Color(0.1, 0.08, 0.05, 0.35))
	draw_arc(_origin, RADIUS, 0, TAU, 48, Color(0.95, 0.82, 0.5, 0.8), 3.0)
	draw_circle(_knob, 34, Color(0.95, 0.82, 0.5, 0.85))
