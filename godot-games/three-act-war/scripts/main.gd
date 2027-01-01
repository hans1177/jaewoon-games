# main.gd — 가로형 15장 덱 편성 및 오프라인 삼막 연구 화면
extends Control

const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const Models = preload("res://scripts/models.gd")
const ROLE := {"tank":"방어", "spear":"창병", "ranged":"원거리", "melee":"근접", "heal":"치유", "command":"지휘", "charge":"돌격", "plague":"역병", "soul":"영혼", "raise":"소환", "shield":"보호막", "boost":"강화", "blast":"광역 피해", "poison":"독", "cleanse":"정화", "revive":"부활"}
const SIDE_COLOR := [Color("#85adff"), Color("#6cdcc4")]
var decks: Array = [Cards.HUMAN_DECK.duplicate(), Cards.UNDEAD_DECK.duplicate()]
var battle := Battle.new()
var side := 0
var selected := 0
var running := false
var paused := false
var speed := 1
var accumulator := 0.0
var event_cursor := 0
var recent: Array[String] = []
var slots: Array[Button] = []
var side_buttons: Array[Button] = []
var status: Label
var model_status: Label
var detail: Label
var picker: OptionButton
var start_button: Button
var pause_button: Button
var speed_button: Button
var clock: Label
var human_score: Label
var undead_score: Label
var stage_stats: Array[Label] = []
var log_text: Label
var progress: ProgressBar
var result_label: Label
var swap_button: Button
var reset_deck_button: Button
var swap_from := -1

func _ready() -> void:
	_build()
	_refresh_deck()
	if "--smoke" in OS.get_cmdline_user_args(): call_deferred("_smoke")

func _panel(bg: Color, edge: Color = Color("#3d4c63")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _label(parent: Node, value: String, size: int = 20, tint: Color = Color("#e5edf5")) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", tint)
	parent.add_child(l)
	return l

func _button(parent: Node, value: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0, 45)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#101824")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: outer.add_theme_constant_override("margin_"+edge, 18)
	add_child(outer)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	outer.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	var title := _label(header, "삼막전쟁", 32, Color("#e5c58c"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(header, "오프라인 전투 연구소", 22, Color("#95a7bf"))
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	root.add_child(columns)
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.65
	left_panel.add_theme_stylebox_override("panel", _panel(Color("#172333")))
	columns.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 9)
	left_panel.add_child(left)
	var tabs := HBoxContainer.new()
	left.add_child(tabs)
	for s in range(2):
		var b := _button(tabs, ["인간 덱","언데드 덱"][s], _switch_side.bind(s))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side_buttons.append(b)
	status = _label(left, "", 19)
	for act in range(3):
		_label(left, "%s막 · %s" % [act+1, ["전열 구축","전력 증강","결전"][act]], 16, Color("#b9c9dc"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		left.add_child(row)
		for j in range(5):
			var slot := _button(row, "", _select_slot.bind(act*5+j))
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.custom_minimum_size = Vector2(105,68)
			slot.add_theme_font_size_override("font_size", 15)
			slots.append(slot)
	detail = _label(left, "", 17)
	var edit := HBoxContainer.new()
	left.add_child(edit)
	picker = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size.y = 45
	picker.add_theme_font_size_override("font_size", 18)
	picker.item_selected.connect(_replace)
	edit.add_child(picker)
	swap_button = _button(edit, "순서 교환", _begin_swap)
	reset_deck_button = _button(edit, "기본 덱", _reset_deck)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.add_theme_stylebox_override("panel", _panel(Color("#172333")))
	columns.add_child(right_panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 9)
	right_panel.add_child(right)
	clock = _label(right, "대기 · 90초", 28, Color("#e5c58c"))
	progress = ProgressBar.new()
	progress.max_value = 90
	progress.show_percentage = false
	progress.custom_minimum_size.y = 8
	right.add_child(progress)
	human_score = _label(right, "인간  0  |  0명", 22, SIDE_COLOR[0])
	undead_score = _label(right, "언데드  0  |  0명", 22, SIDE_COLOR[1])
	_label(right, "막별 전력", 17, Color("#b9c9dc"))
	for i in range(3):
		stage_stats.append(_label(right, "%d막  —" % (i+1), 19))
	result_label = _label(right, "전투 시작을 누르면 자동 계산", 18, Color("#e5c58c"))
	_label(right, "최근 전투 기록", 17, Color("#b9c9dc"))
	log_text = _label(right, "아직 기록 없음", 16)
	log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	model_status = _label(root, "", 16, Color("#a9b8ce"))
	var actions := HBoxContainer.new()
	root.add_child(actions)
	start_button = _button(actions, "전투 연구 시작", _start)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_button = _button(actions, "일시정지", _toggle_pause)
	pause_button.disabled = true
	speed_button = _button(actions, "속도 1배", _toggle_speed)
	_button(actions, "초기화", _reset_battle)

func _switch_side(s: int) -> void:
	if running: return
	side = s; selected = 0; swap_from = -1
	_refresh_deck()

func _select_slot(i: int) -> void:
	if running: return
	if swap_from >= 0 and swap_from != i:
		var old = decks[side][swap_from]
		decks[side][swap_from] = decks[side][i]
		decks[side][i] = old
		swap_from = -1
	selected = i
	_refresh_deck()

func _begin_swap() -> void:
	if running: return
	swap_from = selected if swap_from == -1 else -1
	_refresh_deck()

func _replace(index: int) -> void:
	if running or index < 0: return
	decks[side][selected] = picker.get_item_metadata(index)
	swap_from = -1
	_refresh_deck()

func _reset_deck() -> void:
	if running: return
	decks[side] = (Cards.HUMAN_DECK if side == 0 else Cards.UNDEAD_DECK).duplicate()
	swap_from = -1
	_refresh_deck()

func _refresh_deck() -> void:
	var total := 0
	var neutral := 0
	for i in range(15):
		var id: String = decks[side][i]
		var c: Array = Cards.CARDS[id]
		total += int(c[2])
		if c[0] == Cards.NEUTRAL: neutral += 1
		slots[i].text = "%s\n%s · %s" % [c[1], c[2], "주문" if c[4] == 0 else ROLE.get(c[3],c[3])]
		slots[i].disabled = running
		slots[i].add_theme_stylebox_override("normal", _panel(Color("#253448") if i != selected else Color("#3a4863"), SIDE_COLOR[side] if i == selected else Color("#3d4c63")))
	for i in range(2):
		side_buttons[i].disabled = running
		side_buttons[i].modulate = SIDE_COLOR[i] if i == side else Color.WHITE
	var error := Cards.validate(decks[side], side)
	status.text = "비용 %d/90   중립 %d/5   ·   %s" % [total,neutral,"편성 가능" if error.is_empty() else error]
	status.modulate = Color.WHITE if error.is_empty() else Color("#ff9b8e")
	var card: Array = Cards.CARDS[decks[side][selected]]
	detail.text = "%s  |  %s" % [card[1], "자동 발동 · "+str(ROLE.get(card[3],card[3])) if card[4] == 0 else "병력 %d · 체력 %.0f · 공격 %.0f" % [card[4],card[5],card[6]]]
	picker.clear()
	for id in Cards.CARDS:
		var c: Array = Cards.CARDS[id]
		if c[0] != side and c[0] != Cards.NEUTRAL: continue
		picker.add_item("%s · %d" % [c[1],c[2]])
		picker.set_item_metadata(picker.item_count-1,id)
		if id == decks[side][selected]: picker.select(picker.item_count-1)
	picker.disabled = running
	swap_button.text = "교환할 슬롯 선택" if swap_from >= 0 else "순서 교환"
	swap_button.disabled = running
	reset_deck_button.disabled = running
	var model_report := Models.deck_report(decks)
	model_status.text = "실제 3차원 모델 구조 확인 %d/%d · %s" % [model_report.ready, model_report.total, "연구 화면 — 모델 미입고, 전투 시각화 보류" if model_report.ready != model_report.total else "모델 구조 확인 · 시각/실기기 검수 별도"]
	start_button.disabled = running or Cards.validate(decks[0],0) != "" or Cards.validate(decks[1],1) != ""

func _start() -> void:
	if running: return
	var error := battle.begin(decks[0], decks[1])
	if error != "": result_label.text = error; return
	running = true; paused = false; accumulator = 0; event_cursor = 0; recent.clear()
	for i in range(3): stage_stats[i].text = "%d막  —" % (i+1)
	log_text.text = "전투 시작"
	result_label.text = "전투 진행 중"
	pause_button.disabled = false
	pause_button.text = "일시정지"
	_refresh_deck()
	_update_battle()

func _process(delta: float) -> void:
	if not running or paused: return
	accumulator += delta * speed
	var stepped := 0
	while accumulator >= Battle.STEP and not battle.finished and stepped < 32:
		accumulator -= Battle.STEP
		battle.step()
		stepped += 1
	if stepped > 0: _update_battle()

func _update_battle() -> void:
	var sec: float = battle.tick * Battle.STEP
	clock.text = "%d막 · %02d초 / 90" % [mini(3, int(sec/30)+1),int(sec)]
	progress.value = sec
	human_score.text = "인간  %.0f  |  %d명" % [battle.score(0),battle.alive(0).size()]
	undead_score.text = "언데드  %.0f  |  %d명" % [battle.score(1),battle.alive(1).size()]
	for i in range(battle.stages.size()):
		var s: Dictionary = battle.stages[i]
		stage_stats[i].text = "%d막  %.0f : %.0f" % [i+1,s.human,s.undead]
	while event_cursor < battle.events.size():
		var e: Dictionary = battle.events[event_cursor]
		event_cursor += 1
		var action: String = {"deploy":"투입","spell":"발동","revive":"부활","expire":"만료"}.get(e.kind,"")
		if action == "": continue
		recent.append("%02d초  %s %s" % [int(e.tick*Battle.STEP),Cards.CARDS[e.card][1],action])
		while recent.size() > 5: recent.pop_front()
	log_text.text = "\n".join(recent)
	if battle.finished and running:
		running = false
		pause_button.disabled = true
		result_label.text = "%s 승리" % battle.result().winner if battle.result().winner != "무승부" else "무승부"
		_refresh_deck()

func _toggle_pause() -> void:
	if not running: return
	paused = not paused
	pause_button.text = "계속" if paused else "일시정지"

func _toggle_speed() -> void:
	speed = 2 if speed == 1 else (4 if speed == 2 else 1)
	speed_button.text = "속도 %d배" % speed

func _reset_battle() -> void:
	running = false; paused = false; accumulator = 0; event_cursor = 0; recent.clear()
	battle = Battle.new()
	clock.text = "대기 · 90초"
	progress.value = 0
	human_score.text = "인간  0  |  0명"
	undead_score.text = "언데드  0  |  0명"
	for i in range(3): stage_stats[i].text = "%d막  —" % (i+1)
	result_label.text = "전투 시작을 누르면 자동 계산"
	log_text.text = "아직 기록 없음"
	pause_button.disabled = true
	_refresh_deck()

func _smoke() -> void:
	await get_tree().process_frame
	var valid := slots.size() == 15 and not start_button.disabled
	var viewport_rect := get_viewport_rect()
	for b in slots: valid = valid and viewport_rect.encloses(b.get_global_rect())
	valid = valid and viewport_rect.encloses(start_button.get_global_rect())
	var old: String = decks[0][0]
	_select_slot(0); _begin_swap(); _select_slot(1)
	valid = valid and decks[0][1] == old
	_reset_deck()
	_select_slot(0)
	for i in range(picker.item_count):
		if picker.get_item_metadata(i) == "leon": _replace(i); break
	valid = valid and start_button.disabled and Cards.validate(decks[0],0) != ""
	_reset_deck()
	valid = valid and not start_button.disabled
	_switch_side(1)
	_select_slot(0)
	_start()
	_toggle_pause()
	valid = valid and paused
	_toggle_pause()
	speed = 4
	for i in range(30):
		if not running: break
		_process(1.0)
	valid = valid and battle.finished
	valid = valid and battle.stages.size() == 3 and battle.result().seconds == 90.0 and not running
	var model_report := Models.deck_report(decks)
	valid = valid and model_report.total > 0 and model_report.ready + model_report.missing.size() == model_report.total
	print("삼막 UI 확인: 슬롯=",slots.size()," 막=",battle.stages.size()," 결과=",battle.result().winner," 모델=",model_report.ready,"/",model_report.total," 검증=",valid)
	get_tree().quit(0 if valid else 1)
