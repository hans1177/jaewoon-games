extends Control
## 항해 중 선택(원판 VoyageChoice): 상선 조우·해상 봉쇄. 문구·선택지·결과는 원판 View/Sailing 그대로.
## 원화: 상선 = 로블록스판 menu_harbor_01, 봉쇄 = event_title_sea. 버튼은 오른쪽(하단 고정 금지).

signal finished

var bg: TextureRect
var art: TextureRect
var title: Label
var npc: Label
var body: Label
var result: Label
var btns: Array = []
var cont: Button
var panel: PanelContainer
var scroll: ScrollContainer
var content: VBoxContainer
var _resolved := false
var _finished := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.55, 0.55, 0.6)
	add_child(bg)
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.anchor_left = 0.02
	art.anchor_right = 0.34
	art.anchor_top = 0.04
	art.anchor_bottom = 0.96
	add_child(art)
	# Keep the parchment within the safe right side; content may scroll rather
	# than grow the panel beyond the viewport when the text takes more lines.
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 30, 44))
	add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	panel.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	# Inset only the title from the upper-left parchment leaf; keep choice widths.
	var title_inset := MarginContainer.new()
	title_inset.add_theme_constant_override("margin_left", 20)
	content.add_child(title_inset)
	title = _label(30, Color(0.35, 0.12, 0.04))
	title_inset.add_child(title)
	npc = _label(18, Color(0.45, 0.3, 0.15))
	content.add_child(npc)
	body = _label(19, Color(0.22, 0.12, 0.05))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(body)
	for i in 3:
		var b := UISkin.button("", "paper", Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_pick.bind(i + 1))
		content.add_child(b)
		btns.append(b)
	result = _label(20, Color(0.5, 0.12, 0.05))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(result)
	result.hide()
	cont = UISkin.button("", "gold", Vector2(240, 64))
	cont.size_flags_horizontal = Control.SIZE_SHRINK_END
	cont.visible = false
	cont.pressed.connect(func():
		if not visible or not _resolved or _finished:
			return
		_finished = true
		visible = false
		finished.emit())
	content.add_child(cont)
	visible = false
	resized.connect(_layout)
	_layout()


func _safe_rect(compact: bool) -> Rect2:
	var margin := 12.0 if compact else 24.0
	var safe := Rect2(Vector2.ONE * margin, (size - Vector2.ONE * margin * 2.0).max(Vector2.ZERO))
	if OS.has_feature("mobile"):
		var window_size := Vector2(DisplayServer.window_get_size())
		var display_safe := DisplayServer.get_display_safe_area()
		if window_size.x > 0.0 and window_size.y > 0.0 and display_safe.has_area():
			var ratio := size / window_size
			var mobile_safe := Rect2(Vector2(display_safe.position) * ratio, Vector2(display_safe.size) * ratio)
			var inset := Rect2(mobile_safe.position + Vector2.ONE * margin, mobile_safe.size - Vector2.ONE * margin * 2.0)
			var clipped := safe.intersection(inset)
			if clipped.has_area():
				safe = clipped
	return safe


func _layout() -> void:
	if panel == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var compact := OS.has_feature("mobile") or size.y < 500.0
	var safe := _safe_rect(compact)
	var left := maxf(safe.position.x, size.x * 0.36)
	var right := minf(safe.end.x, size.x * 0.98)
	var top := safe.position.y if compact else maxf(safe.position.y, size.y * 0.06)
	var bottom := safe.end.y if compact else minf(safe.end.y, size.y * 0.94)
	panel.position = Vector2(left, top)
	panel.size = Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	content.add_theme_constant_override("separation", 4 if compact else 10)
	title.add_theme_font_size_override("font_size", 24 if compact else 30)
	npc.add_theme_font_size_override("font_size", 16 if compact else 18)
	body.add_theme_font_size_override("font_size", 17 if compact else 19)
	result.add_theme_font_size_override("font_size", 18 if compact else 20)


func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func open(kind: String) -> void:
	_resolved = false
	_finished = false
	var m := kind == "merchant"
	var p := "VC_M_" if m else "VC_B_"
	bg.texture = load("res://assets/ui/choice_sea.jpg")
	art.texture = load("res://assets/ui/choice_harbor.jpg") if m else null
	title.text = L.t(p + "TITLE")
	npc.text = L.t(p + "NPC")
	body.text = L.t(p + "L1") + "\n" + L.t(p + "L2")
	for i in 3:
		(btns[i] as Button).text = L.t(p + "C%d" % (i + 1))
		(btns[i] as Button).disabled = false
		(btns[i] as Button).visible = true
	result.text = ""
	result.hide()
	cont.text = L.t("BATTLE_CONTINUE")
	cont.visible = false
	visible = true
	_layout()
	scroll.scroll_vertical = 0


func _pick(idx: int) -> void:
	# Only the first displayed selection may call the existing state handler.
	# A stale queued press must not overwrite its result or save again.
	if not visible or _resolved or idx < 1 or idx > btns.size():
		return
	_resolved = true
	for b in btns:
		(b as Button).disabled = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var r: Array = GameState.resolve_voyage_choice(idx, func() -> float: return rng.randf())
	result.text = L.t(r[0], r[1])
	for b in btns:
		(b as Button).visible = false
	result.show()
	cont.visible = true
	scroll.scroll_vertical = 0
	GameState.save_game()
