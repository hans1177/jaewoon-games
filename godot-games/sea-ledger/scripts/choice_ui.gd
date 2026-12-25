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
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 30, 44))
	panel.anchor_left = 0.36
	panel.anchor_right = 0.98
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.94
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	title = _label(30, Color(0.35, 0.12, 0.04))
	v.add_child(title)
	npc = _label(18, Color(0.45, 0.3, 0.15))
	v.add_child(npc)
	body = _label(19, Color(0.22, 0.12, 0.05))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	for i in 3:
		var b := UISkin.button("", "paper", Vector2(0, 58))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_pick.bind(i + 1))
		v.add_child(b)
		btns.append(b)
	result = _label(20, Color(0.5, 0.12, 0.05))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(result)
	cont = UISkin.button("", "gold", Vector2(240, 60))
	cont.size_flags_horizontal = Control.SIZE_SHRINK_END
	cont.visible = false
	cont.pressed.connect(func():
		visible = false
		finished.emit())
	v.add_child(cont)
	visible = false


func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func open(kind: String) -> void:
	var m := kind == "merchant"
	var p := "VC_M_" if m else "VC_B_"
	bg.texture = load("res://assets/ui/choice_sea.jpg")
	art.texture = load("res://assets/ui/choice_harbor.jpg") if m else null
	title.text = L.t(p + "TITLE")
	npc.text = L.t(p + "NPC")
	body.text = L.t(p + "L1") + "\n" + L.t(p + "L2")
	for i in 3:
		(btns[i] as Button).text = L.t(p + "C%d" % (i + 1))
		(btns[i] as Button).visible = true
	result.text = ""
	cont.text = L.t("BATTLE_CONTINUE")
	cont.visible = false
	visible = true


func _pick(idx: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var r: Array = GameState.resolve_voyage_choice(idx, func() -> float: return rng.randf())
	result.text = L.t(r[0], r[1])
	for b in btns:
		(b as Button).visible = false
	cont.visible = true
	GameState.save_game()
