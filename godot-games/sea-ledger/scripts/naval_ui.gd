extends Control
## S4 해전 화면. 판정은 원판 Combat.luau 이식본(combat.gd)이 한 번에 끝내고, 이 화면은 전투 기록을 한 줄씩 보여 준다.
## 원화: 로블록스판 ui_battle_dawn(바다 새벽)·ui_strip_battle(띠)·battle 양피지 — 그대로 사용.

signal finished

var bg: TextureRect
var banner: Label
var me_bar: Array = []
var foe_bar: Array = []
var log_box: RichTextLabel
var result_label: Label
var cont_btn: Button
var flash: ColorRect
var lines: Array = []
var idx := 0
var timer := 0.0
var me: Dictionary
var foe: Dictionary
var result: Dictionary
var level := 1
var st := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.texture = load("res://assets/ui/battle_dawn.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var strip := TextureRect.new()
	strip.texture = load("res://assets/ui/strip_battle.jpg")
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	strip.anchor_right = 1.0
	strip.offset_bottom = 96
	add_child(strip)
	banner = _label(28, Color(1.0, 0.9, 0.6), 8)
	banner.anchor_right = 1.0
	banner.offset_top = 22
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(banner)
	me_bar = _side(0.04, 0.46)
	foe_bar = _side(0.54, 0.96)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 30))
	panel.anchor_left = 0.08
	panel.anchor_right = 0.92
	panel.anchor_top = 0.36
	panel.anchor_bottom = 0.86
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	log_box = RichTextLabel.new()
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.scroll_following = true
	log_box.add_theme_color_override("default_color", Color(0.22, 0.12, 0.05))
	log_box.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(log_box)
	result_label = _label(22, Color(0.45, 0.12, 0.05), 0)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(result_label)
	cont_btn = UISkin.button("", "gold", Vector2(260, 60))
	cont_btn.anchor_left = 0.5
	cont_btn.anchor_right = 0.5
	cont_btn.anchor_top = 0.88
	cont_btn.offset_left = -130
	cont_btn.offset_right = 130
	cont_btn.visible = false
	cont_btn.pressed.connect(func():
		visible = false
		finished.emit())
	add_child(cont_btn)
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.85, 0.5, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	visible = false
	# 폰(실제 창 높이 기준): 띠·이름표를 줄이고 기록판을 아래로
	if OS.has_feature("mobile") or DisplayServer.window_get_size().y < 500:
		strip.offset_bottom = 60
		banner.offset_top = 10
		banner.add_theme_font_size_override("font_size", 22)
		for side in [me_bar, foe_bar]:
			var box := (side[0] as Label).get_parent() as Control
			box.anchor_top = 0.15
			box.anchor_bottom = 0.40
		panel.anchor_top = 0.42
		panel.anchor_bottom = 0.84


func _label(size: int, c: Color, outline: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", outline)
	return l


# 한쪽 정보: 이름, 선체 막대, 선원 막대
func _side(l: float, r: float) -> Array:
	var box := VBoxContainer.new()
	box.anchor_left = l
	box.anchor_right = r
	box.anchor_top = 0.16
	box.anchor_bottom = 0.34
	add_child(box)
	var name_l := _label(22, Color(1, 0.95, 0.85), 6)
	box.add_child(name_l)
	var hull := ProgressBar.new()
	hull.show_percentage = false
	hull.custom_minimum_size = Vector2(0, 20)
	_bar_style(hull, Color(0.75, 0.25, 0.15))
	box.add_child(hull)
	var crew := ProgressBar.new()
	crew.show_percentage = false
	crew.custom_minimum_size = Vector2(0, 14)
	_bar_style(crew, Color(0.25, 0.45, 0.75))
	box.add_child(crew)
	var nums := _label(16, Color(1, 0.95, 0.85), 5)
	box.add_child(nums)
	return [name_l, hull, crew, nums]


func _bar_style(b: ProgressBar, c: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.07, 0.05, 0.7)
	back.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)


## 조우 시작: 판정은 여기서 한 번. rng 는 RandomNumberGenerator 를 감싼 Callable.
func start(rng: Callable) -> void:
	level = GameState.enemy_level(rng)
	foe = Combat.pirate(level, rng)
	me = GameState.player_fighter()
	result = Combat.run(me, foe, rng, false)
	lines = result.log
	idx = 0
	timer = 0.0
	st = {"mh": float(me.hull), "mc": float(me.crew), "fh": float(foe.hull), "fc": float(foe.crew)}
	banner.text = L.t("BATTLE_BANNER", {"name": foe.name, "lv": level})
	log_box.text = ""
	result_label.text = ""
	cont_btn.visible = false
	cont_btn.text = L.t("BATTLE_CONTINUE")
	_refresh_bars()
	visible = true


func _refresh_bars() -> void:
	for pair in [[me_bar, me, "mh", "mc"], [foe_bar, foe, "fh", "fc"]]:
		var ui: Array = pair[0]
		var f: Dictionary = pair[1]
		(ui[0] as Label).text = str(f.name)
		(ui[1] as ProgressBar).max_value = float(f.maxHull)
		(ui[1] as ProgressBar).value = st[pair[2]]
		(ui[2] as ProgressBar).max_value = float(f.maxCrew)
		(ui[2] as ProgressBar).value = st[pair[3]]
		(ui[3] as Label).text = L.t("BATTLE_STATS", {"hull": int(st[pair[2]]), "maxh": int(f.maxHull), "crew": int(st[pair[3]]), "maxc": int(f.maxCrew)})


var _re_ranged := RegEx.create_from_string("^\\[\\d+\\] (.+?): .+! 선체 -(\\d+), 선원 -(\\d+)")
var _re_board := RegEx.create_from_string("^\\[\\d+\\] (.+?): .+! 적 선원 -(\\d+)")


func _process(delta: float) -> void:
	if not visible or lines.is_empty():
		return
	flash.color.a = maxf(0.0, flash.color.a - delta * 2.5)
	if idx >= lines.size():
		return
	timer += delta
	if timer < 0.45:
		return
	timer = 0.0
	var s: String = lines[idx]
	idx += 1
	log_box.append_text(s + "\n")
	# 기록의 피해 숫자로 막대를 줄인다(판정은 이미 끝났고 표시만)
	var m := _re_ranged.search(s)
	if m:
		var mine := m.get_string(1) == str(me.name)
		var k := "f" if mine else "m"
		st[k + "h"] = maxf(0.0, st[k + "h"] - float(m.get_string(2)))
		st[k + "c"] = maxf(0.0, st[k + "c"] - float(m.get_string(3)))
		flash.color.a = 0.35
	else:
		m = _re_board.search(s)
		if m:
			var k2 := "f" if m.get_string(1) == str(me.name) else "m"
			st[k2 + "c"] = maxf(0.0, st[k2 + "c"] - float(m.get_string(2)))
	_refresh_bars()
	if idx >= lines.size():
		# 마지막 줄 뒤: 실제 결과 값으로 맞추고 정산
		st = {"mh": float(result.a.hull), "mc": float(result.a.crew), "fh": float(result.b.hull), "fc": float(result.b.crew)}
		_refresh_bars()
		var out: Array = []
		for msg in GameState.battle_settle(result, level):
			out.append(L.t(msg[0], msg[1]))
		out.append(L.t("BATTLE_REASON_" + str(result.reason).to_upper()))
		result_label.text = "\n".join(out)
		cont_btn.visible = true


## 촬영·검사용: 기록을 즉시 끝까지 보여 준다
func skip_to_end() -> void:
	while idx < lines.size():
		timer = 1.0
		_process(0.0)
