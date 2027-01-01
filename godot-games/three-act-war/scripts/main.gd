# main.gd — 가로형 15장 덱 편성 및 오프라인 삼막 연구 화면
extends Control

const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const Models = preload("res://scripts/models.gd")
const CardTile = preload("res://scripts/card_tile.gd")
const GOLD := Color("#d9b678")
const INK := Color("#0d1622")
const PANEL := Color("#17222f")
const CARD_ART_ROOT := "res://assets/card_art/"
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
var deck_page: Control
var battle_page: Control
var selected_tile: Button
var art_cache: Dictionary = {}
var card_role: Label
var card_stats: Label
var card_effect: Label
var deck_status: Label
var battle_back: Button

func _ready() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font = load("res://assets/fonts/NotoSansKR-Medium-sub.otf") as Font
	ui_theme.default_font_size = 16
	theme=ui_theme
	_build()
	_refresh_deck()
	if "--smoke" in OS.get_cmdline_user_args(): call_deferred("_smoke")

func _panel(bg: Color, edge: Color = Color("#786044")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _label(parent: Node, value: String, size: int = 20, tint: Color = Color("#e8e3d5")) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", tint)
	parent.add_child(l)
	return l

func _button(parent: Node, value: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _panel(Color("#20354e")))
	b.add_theme_stylebox_override("hover", _panel(Color("#2c4964"),GOLD))
	b.add_theme_stylebox_override("pressed", _panel(Color("#263c52"),GOLD))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _panel(Color("#755728"), GOLD))
	b.add_theme_stylebox_override("hover", _panel(Color("#947038"), Color("#f4d69a")))

func _page() -> VBoxContainer:
	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: page.add_theme_constant_override("margin_"+edge, 12)
	add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	page.add_child(v)
	return v

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var root := _page()
	deck_page = root.get_parent()
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 48
	header.add_theme_constant_override("separation",10)
	root.add_child(header)
	_label(header,"삼막전쟁",24,GOLD)
	_label(header,"덱 편성",20)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	for s in range(2):
		var b := _button(header, ["인간","언데드"][s],_switch_side.bind(s))
		b.custom_minimum_size.x=104
		side_buttons.append(b)
	status=_label(header,"",16,GOLD)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",10)
	root.add_child(columns)
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio=2.75
	left_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	columns.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation",7)
	left_panel.add_child(left)
	for act in range(3):
		var row:=HBoxContainer.new()
		row.size_flags_vertical=Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation",7)
		left.add_child(row)
		var act_box:=PanelContainer.new()
		act_box.custom_minimum_size.x=110
		act_box.add_theme_stylebox_override("panel",_panel(Color("#213049"),Color("#957447")))
		row.add_child(act_box)
		var act_label:=_label(act_box,"%d막
%s"%[act+1,["전열 구축","전력 증강","결전"][act]],18,GOLD)
		act_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		act_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		for k in range(5):
			var slot := CardTile.new()
			slot.custom_minimum_size=Vector2(102,120)
			slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical=Control.SIZE_EXPAND_FILL
			slot.pressed.connect(_select_slot.bind(act*5+k))
			row.add_child(slot)
			slot.build()
			slots.append(slot)
	var right_panel:=PanelContainer.new()
	right_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio=1.0
	right_panel.custom_minimum_size.x=312
	right_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	columns.add_child(right_panel)
	var right:=VBoxContainer.new()
	right.add_theme_constant_override("separation",5)
	right_panel.add_child(right)
	_label(right,"카드 정보",16,GOLD)
	selected_tile=CardTile.new()
	selected_tile.custom_minimum_size=Vector2(0,138)
	selected_tile.size_flags_vertical=Control.SIZE_EXPAND_FILL
	selected_tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	selected_tile.add_theme_stylebox_override("normal",_panel(Color("#18283d"),GOLD))
	right.add_child(selected_tile)
	selected_tile.build()
	card_role=_label(right,"",14,GOLD)
	card_role.hide()
	card_stats=_label(right,"",15)
	card_effect=_label(right,"",14)
	card_effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_effect.custom_minimum_size.y=42
	detail=_label(right,"",14,Color("#a8b5c6"))
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_label(right,"선택 슬롯 카드 교체",13,GOLD)
	picker=OptionButton.new()
	picker.custom_minimum_size.y=38
	picker.add_theme_font_size_override("font_size",14)
	picker.item_selected.connect(_replace)
	right.add_child(picker)
	var edit:=HBoxContainer.new()
	right.add_child(edit)
	swap_button=_button(edit,"순서 교환",_begin_swap)
	swap_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	reset_deck_button=_button(edit,"기본 덱",_reset_deck)
	reset_deck_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var footer:=HBoxContainer.new()
	root.add_child(footer)
	model_status=_label(footer,"",14,Color("#a8b5c6"))
	model_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	start_button=_button(footer,"전투 시작",_start)
	start_button.custom_minimum_size.x=240
	_primary(start_button)
	_build_battle()

func _build_battle() -> void:
	var root := _page()
	battle_page=root.get_parent()
	var header:=HBoxContainer.new()
	root.add_child(header)
	_label(header,"삼막전쟁  ·  자동전투 연구",28,GOLD)
	var gap:=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	battle_back=_button(header,"덱 편성",_reset_battle)
	clock=_label(root,"대기 · 90초",30,GOLD)
	clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	progress=ProgressBar.new()
	progress.max_value=90
	progress.show_percentage=false
	progress.custom_minimum_size.y=8
	root.add_child(progress)
	var scores:=HBoxContainer.new()
	root.add_child(scores)
	human_score=_label(scores,"인간  0  |  0명",24,SIDE_COLOR[0])
	human_score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	undead_score=_label(scores,"언데드  0  |  0명",24,SIDE_COLOR[1])
	undead_score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	undead_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var stages:=HBoxContainer.new()
	root.add_child(stages)
	for i in range(3):
		var p:=PanelContainer.new()
		p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
		stages.add_child(p)
		var l:=_label(p,"%d막  —"%(i+1),20,GOLD)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stage_stats.append(l)
	var info:=PanelContainer.new()
	info.size_flags_vertical=Control.SIZE_EXPAND_FILL
	info.add_theme_stylebox_override("panel",_panel(PANEL))
	root.add_child(info)
	var box:=VBoxContainer.new()
	info.add_child(box)
	result_label=_label(box,"전투 시작을 누르면 자동 계산",24,GOLD)
	_label(box,"실제 3D 전장·캐릭터 미연결 — 계산 기록 표시",16,Color("#a8b5c6"))
	_label(box,"최근 전투 기록",18)
	log_text=_label(box,"아직 기록 없음",17)
	log_text.size_flags_vertical=Control.SIZE_EXPAND_FILL
	log_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var actions:=HBoxContainer.new()
	root.add_child(actions)
	var gap2:=Control.new()
	gap2.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(gap2)
	pause_button=_button(actions,"일시정지",_toggle_pause)
	pause_button.disabled=true
	speed_button=_button(actions,"속도 1배",_toggle_speed)
	_button(actions,"초기화",_reset_battle)
	battle_page.hide()

func _card_art(id:String) -> Texture2D:
	if art_cache.has(id):return art_cache[id]
	var path:=CARD_ART_ROOT+id+".webp"
	var tex:Texture2D=null
	if ResourceLoader.exists(path,"Texture2D"):tex=load(path) as Texture2D
	art_cache[id]=tex
	return tex

func _role_text(card:Array)->String:
	var race: String = ["인간","언데드"][int(card[0])] if int(card[0])>=0 else "중립"
	return race+" · "+("주문" if card[4]==0 else str(ROLE.get(card[3],card[3])))

func _effect(c:Array)->String:
	match c[3]:
		"tank":return "받는 피해 22% 감소."
		"spear":return "돌격 병과 우선 공격, 돌격 대상 피해 40% 증가."
		"command":return "5m 내 인간 아군 공격력 15% 증가." if int(c[0])==Cards.HUMAN else "지휘 병과. 고유 지휘 효과는 추가 구현 예정."
		"charge":return "원거리·치유·소환 병과 우선 공격."
		"heal":return "범위 내 생명력이 낮은 아군 치유."
		"plague":return "공격 적중 시 4초 동안 독 피해."
		"raise":return "영혼 2개로 쓰러진 언데드 1명 부활."
		"shield":return "아군 보호막 부여. 최대 60."
		"boost":return "아군 3명 이상일 때 8초 동안 공격력 20% 증가."
		"blast":return "적 2명 이상일 때 범위 피해."
		"poison":return "적에게 6초 동안 독 부여."
		"cleanse":return "아군의 독 상태 제거."
		"revive":return "영혼을 사용해 쓰러진 언데드 최대 3명 부활."
		"soul":return "영혼 병과. 개별 고유 효과는 추가 구현 예정."
		_:return "사거리 내 적을 자동으로 공격."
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
		slots[i].set_card(c,_role_text(c),_card_art(id),SIDE_COLOR[side])
		slots[i].disabled = running
		slots[i].add_theme_stylebox_override("normal", _panel(Color("#1d2a3d") if i != selected else Color("#314563"), GOLD if i == selected else Color("#786044")))
		slots[i].add_theme_stylebox_override("hover",_panel(Color("#293f57"),GOLD))
	for i in range(2):
		side_buttons[i].disabled = running
		side_buttons[i].modulate = SIDE_COLOR[i] if i == side else Color.WHITE
	var error := Cards.validate(decks[side], side)
	status.text = "15/15  ·  비용 %d/90" % total
	status.modulate = Color.WHITE if error.is_empty() else Color("#ff9b8e")
	var card: Array = Cards.CARDS[decks[side][selected]]
	selected_tile.set_card(card,_role_text(card),_card_art(decks[side][selected]),SIDE_COLOR[side])
	card_role.text = _role_text(card)
	card_stats.text = "비용 %d · 주문" % card[2] if card[4]==0 else "체력 %.0f · 공격 %.0f · 병력 %d" % [card[5],card[6],card[4]]
	card_effect.text = _effect(card)
	detail.text = "중립 %d/5 · %s" % [neutral,"편성 가능" if error.is_empty() else error]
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
	model_status.text = "3D 모델 %d/%d · %s" % [model_report.ready, model_report.total, "미입고 모델 있음" if model_report.ready != model_report.total else "구조 확인"]
	start_button.disabled = running or Cards.validate(decks[0],0) != "" or Cards.validate(decks[1],1) != ""

func _start() -> void:
	if running: return
	var error := battle.begin(decks[0], decks[1])
	if error != "": result_label.text = error; return
	running = true; paused = false; accumulator = 0; event_cursor = 0; recent.clear()
	deck_page.hide();battle_page.show()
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
	battle_page.hide();deck_page.show()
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
	valid = valid and viewport_rect.encloses(selected_tile.get_global_rect()) and viewport_rect.encloses(picker.get_global_rect())
	var card_set_count:=0
	for faction in range(2):
		_switch_side(faction)
		for i in range(15):
			_select_slot(i)
			await get_tree().process_frame
			valid = valid and viewport_rect.encloses(selected_tile.get_global_rect()) and viewport_rect.encloses(picker.get_global_rect()) and viewport_rect.encloses(start_button.get_global_rect())
			for b in slots: valid = valid and viewport_rect.encloses(b.get_global_rect())
			card_set_count += 1
	_switch_side(0)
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
	await get_tree().process_frame
	valid = valid and battle_page.visible and not deck_page.visible and viewport_rect.encloses(pause_button.get_global_rect()) and viewport_rect.encloses(speed_button.get_global_rect())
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
	print("삼막 UI 확인: 카드 선택=",card_set_count," 슬롯=",slots.size()," 막=",battle.stages.size()," 결과=",battle.result().winner," 모델=",model_report.ready,"/",model_report.total," 검증=",valid)
	_reset_battle()
	await get_tree().process_frame
	valid = valid and deck_page.visible and not battle_page.visible
	print("RETURN_TO_DECK=", valid)
	get_tree().quit(0 if valid else 1)
