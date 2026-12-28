extends Control
## 스크롤 대신 쪽 넘기기(오너 2026-12-27 22:34 "모바일에서 스크롤 없이"). 넘치는 창마다 저절로 붙는다(main.gd 가 node_added 로 단다).
## 막대를 감추고 아래에 ◀ 1/3 ▶ 를 띄운다. 쪽은 글줄 사이에서만 나뉜다. 글을 눌러도 다음 쪽으로 간다. 손으로 미는 것도 그대로 된다.
var sc: ScrollContainer
var cuts: Array = [0.0]
var seen := Vector2.ZERO
var goal := -1.0
var tail: Control            # 마지막 쪽 아래 빈자리(막대가 글을 가리지 않게)

static func on(s: ScrollContainer) -> void:
	if not is_instance_valid(s) or s.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or s.has_meta("flip") or not s.vertical_scroll_mode in [ScrollContainer.SCROLL_MODE_AUTO, ScrollContainer.SCROLL_MODE_SHOW_ALWAYS]: return
	s.set_meta("flip", true)
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var f: Control = load("res://scripts/flip.gd").new()
	f.sc = s
	f.top_level = true
	f.visible = false
	s.add_child(f, false, Node.INTERNAL_MODE_BACK)

func _bar() -> float: return 30.0 if UISkin.small() else 38.0

func _marks(n: Node, top: float, out: Array) -> void:   # 잘라도 되는 높이들
	for c in n.get_children():
		if not c is Control or not c.visible: continue
		var y: float = c.global_position.y - top
		out.append(y)
		if c is Label:
			var h: float = c.get_line_height() + c.get_theme_constant("line_spacing")
			for i in c.get_line_count(): out.append(y + i * h)
		elif c is RichTextLabel:
			for i in c.get_line_count(): out.append(y + c.get_line_offset(i))
		elif not c is BaseButton: _marks(c, top, out)

func _measure() -> void:
	var body: Control = null
	for c in sc.get_children(): if c is Control: body = c
	cuts = [0.0]
	if body == null: return
	if not is_instance_valid(tail) or tail.get_parent() != body:
		if is_instance_valid(tail): tail.queue_free()
		tail = Control.new()
		tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(tail, false, Node.INTERNAL_MODE_BACK)
	var full := body.size.y - tail.custom_minimum_size.y
	var h := sc.size.y
	if full <= h + 4.0 or h < 60.0:
		tail.custom_minimum_size.y = 0.0
		return
	var m: Array = []
	_marks(body, body.global_position.y, m)
	m.sort()
	var at := 0.0
	while full - at > h - _bar() and cuts.size() < 60:
		var next := at + h - _bar()
		var best := -1.0
		for y in m: if y > at + 24.0 and y <= next: best = y
		at = best if best > 0.0 else next
		cuts.append(at)
	tail.custom_minimum_size.y = ceilf(maxf(0.0, at + h - full))

func _now() -> int:
	var i := 0
	for k in cuts.size(): if sc.scroll_vertical >= cuts[k] - 6.0: i = k
	return i

var hid := false
var chk := 0.0
func _covered() -> bool:   # 앞에 다른 창이 덮였으면 감춘다
	var p := sc.global_position + Vector2(sc.size.x * 0.5, sc.size.y - 10.0)
	var n: Node = sc
	while n and n.get_parent() and not n is CanvasLayer:
		var par := n.get_parent()
		for i in range(n.get_index() + 1, par.get_child_count()):
			var c := par.get_child(i)
			if c is Control and c.visible and c.mouse_filter == Control.MOUSE_FILTER_STOP and c.get_global_rect().has_point(p): return true
		n = par
	return false

func _process(d: float) -> void:
	if not is_instance_valid(sc) or not sc.is_visible_in_tree():
		visible = false
		return
	var body: Control = null
	for c in sc.get_children(): if c is Control: body = c
	var now := Vector2(body.size.y if body else 0.0, sc.size.y)
	if now != seen:
		seen = now
		_measure()
	chk -= d
	if chk <= 0.0:
		chk = 0.15
		hid = _covered()
	visible = cuts.size() > 1 and not hid
	if not visible: return
	size = Vector2(sc.size.x, _bar())
	global_position = sc.global_position + Vector2(0, sc.size.y - _bar())
	if goal >= 0.0:
		var v := lerpf(sc.scroll_vertical, goal, 1.0 - exp(-d * 16.0))
		if absf(v - goal) < 1.5:
			v = goal
			goal = -1.0
		sc.scroll_vertical = int(round(v))
	queue_redraw()

func go(by: int) -> void:
	var i := clampi(_now() + by, 0, cuts.size() - 1)
	if i == _now(): return
	goal = cuts[i]
	Sfx.play("paper", -8.0)

func _draw() -> void:
	var i := _now()
	var n := cuts.size()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.075, 0.035, 0.94))
	draw_line(Vector2.ZERO, Vector2(size.x, 0), Color(0.80, 0.60, 0.30), 1.0)
	var m := size * 0.5
	var f := get_theme_default_font()
	draw_string(f, Vector2(0, m.y + 5), "%d / %d" % [i + 1, n], HORIZONTAL_ALIGNMENT_CENTER, size.x, 13 if UISkin.small() else 16, Color(1.0, 0.90, 0.68))
	for by in [-1, 1]:
		var on_: bool = i > 0 if by < 0 else i < n - 1
		var p := Vector2(m.x + by * minf(size.x * 0.30, 130.0), m.y)
		draw_colored_polygon(PackedVector2Array([p + Vector2(9 * by, 0), p + Vector2(-6 * by, -8), p + Vector2(-6 * by, 8)]), Color(1.0, 0.80, 0.42, 1.0 if on_ else 0.22))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		go(-1 if e.position.x < size.x * 0.5 else 1)
		accept_event()

func _input(e: InputEvent) -> void:   # 바퀴 한 번 = 한 쪽
	if not visible or not e is InputEventMouseButton or not e.pressed or not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
	if sc.get_global_rect().has_point(e.position):
		go(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
