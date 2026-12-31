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
var career_round := 0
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
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 30, 68))
	panel.anchor_left = 0.04
	panel.anchor_right = 0.76
	panel.anchor_top = 0.36
	panel.anchor_bottom = 0.96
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
	# 오너 규칙: 하단 고정 버튼 금지 → 오른쪽 가운데 안전 영역(GPT A13b P0)
	cont_btn = UISkin.button("", "gold", Vector2(260, 64))
	cont_btn.anchor_left = 1.0
	cont_btn.anchor_right = 1.0
	cont_btn.anchor_top = 0.6
	cont_btn.anchor_bottom = 0.6
	cont_btn.offset_left = -290
	cont_btn.offset_right = -24
	cont_btn.offset_top = -32
	cont_btn.offset_bottom = 32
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
		panel.anchor_top = 0.40
		panel.anchor_bottom = 0.98
		panel.anchor_right = 0.62
		log_box.add_theme_font_size_override("normal_font_size", 15)
		resized.connect(_fit_mobile_continue)
		_fit_mobile_continue()


func _fit_mobile_continue() -> void:
	# Keep a 12px gap from the 62%-width log panel and the existing right inset.
	var width := minf(266.0, maxf(64.0, floorf(size.x * 0.38 - 36.0)))
	cont_btn.custom_minimum_size.x = minf(260.0, width)
	cont_btn.offset_left = -24.0 - width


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
	career_round = GameState.begin_combat_trial_round()
	level = GameState.enemy_level(rng)
	foe = Combat.pirate(level, rng)
	me = GameState.player_fighter()
	result = Combat.run(me, foe, rng, false)
	lines = result.log
	idx = 0
	timer = 0.0
	st = {"mh": float(me.hull), "mc": float(me.crew), "fh": float(foe.hull), "fc": float(foe.crew)}
	banner.text = L.t("BATTLE_BANNER", {"name": _nm(str(foe.name)), "lv": level})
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
		(ui[0] as Label).text = _nm(str(f.name))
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
	log_box.append_text(_show(s) + "\n")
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
		for msg in GameState.battle_settle(result, level, career_round):
			out.append(L.t(msg[0], msg[1]))
		out.append(L.t("BATTLE_REASON_" + str(result.reason).to_upper()))
		result_label.text = "\n".join(out)
		cont_btn.visible = true


# ---------- 전투 기록 표시용 4언어 어댑터(GPT A13b P0) ----------
# 판정·정본 기록(한국어 원본 문장)은 그대로 두고, 화면에 보일 때만 언어별 틀로 다시 쓴다.
const TXT := {"포격": "CB_SHOT", "일제 사격": "CB_BROADSIDE", "사슬탄": "CB_CHAIN", "산탄": "CB_GRAPE", "충각 돌진": "CB_RAM",
	"증기 분사": "CB_STEAM", "응급 수리": "CB_REPAIR", "유물의 가호": "CB_RELIC", "맹수 울음": "CB_DECOY", "해도 항로 차단": "CB_CHART",
	"별자리 조준": "CB_STAR", "압력 밸브 방출": "CB_VALVE", "만유인력 계산": "CB_GRAVITY", "정밀 항로 차단": "CB_CHRONO", "버팀목 보강": "CB_BUTTRESS",
	"피뢰침 신호": "CB_ROD", "망원경 관측": "CB_SCOPE", "백병전": "CB_MELEE", "베기 연타": "CB_CUTLASS", "총병 연사": "CB_PISTOL",
	"사기 고양": "CB_RALLY", "군의관 치료": "CB_SURGEON", "증기 갈고리": "CB_HOOK", "약초 치료": "CB_HERB", "뇌물 공작": "CB_BRIBE"}
const NAMES := {"우리 배": "CB_N_US", "검은 갈매기호": "CB_N_P1", "붉은 파도호": "CB_N_P2", "안개 속의 늑대호": "CB_N_P3", "녹슨 닻호": "CB_N_P4", "북해의 독수리호": "CB_N_P5"}
var _re_r2 := RegEx.create_from_string("^\\[(\\d+)\\] (.+?): (.+?)! 선체 -(\\d+), 선원 -(\\d+)$")
var _re_b2 := RegEx.create_from_string("^\\[(\\d+)\\] (.+?): (.+?)! 적 선원 -(\\d+)$")
var _re_st := RegEx.create_from_string("^\\[(\\d+)\\] (.+?): 붙잡혀서 움직이지 못한다$")
var _re_vs := RegEx.create_from_string("^(.+?) vs (.+?), 해전 시작!$")

func _nm(n: String) -> String:
	return L.t(NAMES[n]) if NAMES.has(n) else n

func _tx(t: String) -> String:
	return L.t(TXT[t]) if TXT.has(t) else t

func _show(s: String) -> String:
	if L.lang == "ko":
		return s
	var m := _re_r2.search(s)
	if m:
		return L.t("CB_LINE_RANGED", {"r": m.get_string(1), "who": _nm(m.get_string(2)), "act": _tx(m.get_string(3)), "h": m.get_string(4), "c": m.get_string(5)})
	m = _re_b2.search(s)
	if m:
		return L.t("CB_LINE_BOARD", {"r": m.get_string(1), "who": _nm(m.get_string(2)), "act": _tx(m.get_string(3)), "c": m.get_string(4)})
	m = _re_st.search(s)
	if m:
		return L.t("CB_LINE_STUN", {"r": m.get_string(1), "who": _nm(m.get_string(2))})
	m = _re_vs.search(s)
	if m:
		return L.t("CB_LINE_VS", {"a": _nm(m.get_string(1)), "b": _nm(m.get_string(2))})
	if s == "두 배가 접현했다! 백병전 돌입":
		return L.t("CB_LINE_BOARDING")
	if s.ends_with(": 항복했다!"):
		return L.t("CB_LINE_SURRENDER", {"who": _nm(s.trim_suffix(": 항복했다!"))})
	if s.ends_with(": 선원이 너무 적다. 전장을 이탈한다"):
		return L.t("CB_LINE_FLEE", {"who": _nm(s.trim_suffix(": 선원이 너무 적다. 전장을 이탈한다"))})
	return s

## 촬영·검사용: 기록을 즉시 끝까지 보여 준다
func skip_to_end() -> void:
	while idx < lines.size():
		timer = 1.0
		_process(0.0)
