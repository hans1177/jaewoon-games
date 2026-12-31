extends Control
## Fictional trap-fishing board: choose a moving in-game shoal, deploy, wait, and retrieve.
## All cargo and knowledge go through the existing fishing settlement once.
signal finished(result: Dictionary)
const Feedback = preload("res://scripts/net_haul_feedback.gd")
const Fishing = preload("res://scripts/fishing_view.gd")
const WORD := {
	"title": ["통발 조업", "Trap fishing", "かご漁", "笼捕"],
	"intro": ["물고기 떼를 보고 구역을 골라 통발을 내립니다.", "Choose a shoal zone, then deploy.", "魚群の区画を選んで投入", "选择鱼群水域，再投放"],
	"deploy": ["통발 내리기", "Deploy", "投入", "投放"],
	"retrieve": ["통발 올리기", "Retrieve", "引き上げ", "收笼"],
	"wait": ["물고기가 들어올 때까지 기다리세요.", "Wait for fish to enter.", "魚が入るまで待つ", "等待鱼群进入"],
	"partial": ["조금 모였습니다. 더 기다려도 좋아요.", "Some fish entered. You can wait.", "魚が入りました。もう少し待てます", "已有鱼进入，还可再等"],
	"full": ["가득 찼습니다! 지금 올리세요.", "Full! Retrieve now.", "満杯！引き上げよう", "已满！现在收笼"],
	"empty": ["빈 통발입니다. 다시 시도하세요.", "Empty. Try again.", "空でした。再挑戦", "空笼，再试一次"],
	"recovered": ["회수 완료", "Retrieved", "回収完了", "已收笼"],
	"done": ["조업 종료", "End fishing", "漁を終了", "结束捕鱼"],
	"lost": ["미회수 통발은 정산되지 않습니다.", "Unretrieved traps earn nothing.", "未回収のかごは精算されません", "未收回的笼不计入结算"],
	"none": ["어획물 없음", "No catch", "漁獲なし", "没有渔获"],
	"used": ["회수 완료", "Retrieved", "回収済み", "已收取"],
	"zone": ["구역", "Zone", "区画", "水域"],
	"count": ["회수", "Retrieved", "回収", "收取"],
	"shared": ["기존 조업 횟수 공유 · 구역 선택 → 통발 내리기 → 회수", "Shares fishing allowance · choose, deploy, retrieve", "漁業回数共用・区画選択・投入・回収", "共用捕鱼次数 · 选择、投放、收笼"],
}
var run: Dictionary
var day := -1
var elapsed := 0.0
var duration := 80.0
var selected := 0
var slots: Array[int] = []
var hauls: Array = []
var deployed := -1
var soak := 0.0
var charge := 0.0
var miss := 0
var ended := false
var haul_result: PanelContainer
var haul_shield: ColorRect
var haul_final := false
var board: Control
var zones: Array[Button] = []
var status: Label
var timer: Label
var meter: ProgressBar
var action: Button
var stop: Button
var col: VBoxContainer
var result := {}
var ui_tick := 0.0

static func word(id: String) -> String:
	var i := ["ko", "en", "ja", "zh_CN"].find(L.lang)
	return str(WORD.get(id, [id,id,id,id])[i if i >= 0 else 1])

func open(r: Dictionary) -> void:
	run = r
	day = int(r.get("trap_day", GameState.day))
	r["trap_day"] = day
	duration = float(r.get("duration", 80))
	for i in mini(3, r.get("schools", []).size()): slots.append(i)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("133b50")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	col = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 12
	col.offset_right = -12
	col.offset_top = 10
	col.offset_bottom = -10
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var ratio := UISkin.menu_touch_ratio()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var title := _label(word("title"), ceili(25 * ratio))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	timer = _label("", ceili(18 * ratio))
	head.add_child(timer)
	stop = UISkin.button(word("done"), "paper", Vector2(132, 48) * ratio)
	stop.add_theme_font_size_override("font_size", ceili(17 * ratio))
	head.add_child(stop)
	stop.pressed.connect(_finish)
	board = Control.new()
	board.custom_minimum_size.y = 90 * ratio
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.mouse_filter = MOUSE_FILTER_STOP
	board.draw.connect(_paint)
	board.gui_input.connect(_board_input)
	col.add_child(board)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for i in slots.size():
		var b := UISkin.button("", "paper", Vector2(92, 48) * ratio)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", ceili(15 * ratio))
		row.add_child(b)
		zones.append(b)
		b.pressed.connect(func(): _select(i))
	status = _label(word("intro"), ceili(16 * ratio))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(status)
	meter = ProgressBar.new()
	meter.max_value = 2.4
	meter.show_percentage = false
	meter.custom_minimum_size.y = 10 * ratio
	col.add_child(meter)
	action = UISkin.button(word("deploy"), "gold", Vector2(180, 48) * ratio)
	action.add_theme_font_size_override("font_size", ceili(19 * ratio))
	action.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(action)
	action.pressed.connect(_act)
	_update()

func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color("fff0ce"))
	return l

func _select(i: int) -> void:
	if ended or is_instance_valid(haul_result) or deployed >= 0 or i < 0 or i >= slots.size() or slots[i] < 0: return
	selected = i
	_update()

func _board_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed or event is InputEventScreenTouch and event.pressed:
		var x: float = event.position.x
		_select(clampi(int(x / maxf(board.size.x, 1.0) * 3.0), 0, 2))

func _near_fish(i: int) -> float:
	return absf(sin(elapsed * 0.68 + float(i) * 1.7))

func _act() -> void:
	if ended or is_instance_valid(haul_result): return
	if deployed < 0:
		if selected >= slots.size() or slots[selected] < 0: return
		deployed = selected
		soak = 0.0
		charge = 0.0
	else:
		if soak < float(GameState.Life.data().fish.min): return
		var i := slots[deployed]
		var recovered_kind := str(run.kinds[i % run.kinds.size()])
		var recovered_count := 0
		var recovery := "miss"
		if charge >= 1.35:
			var q := 1.0 if charge >= 2.4 else 0.5
			hauls.append({"i": i, "q": q})
			recovery = "full" if q == 1.0 else "partial"
			recovered_count = maxi(1, int(floor(int(run.schools[i])*q+0.5)))
			var next := -1
			for j in run.schools.size():
				if slots.has(j) or hauls.any(func(h): return int(h.i) == j): continue
				next = j
				break
			slots[deployed] = next
		else:
			miss += 1
		deployed = -1
		charge = 0.0
		if slots[selected] < 0:
			for j in slots.size():
				if slots[j] >= 0: selected = j; break
		_show_haul(recovery, recovered_kind, recovered_count)
	_update()

func _process(d: float) -> void:
	if ended or is_instance_valid(haul_result) or not is_instance_valid(board): return
	elapsed = minf(duration, elapsed + maxf(0.0, d))
	if deployed >= 0:
		soak += d
		var i := slots[deployed]
		if _near_fish(i) < 0.66: charge = minf(2.4, charge + d * 0.8)
	if elapsed >= duration - 0.00001:
		elapsed = duration
		_finish()
		return
	board.queue_redraw()
	ui_tick += d
	if ui_tick >= 0.09:
		ui_tick = 0.0
		_update()

func _update() -> void:
	if not is_instance_valid(board): return
	timer.text = "%ds  ·  %s %d/%d" % [ceili(duration - elapsed), word("count"), hauls.size(), run.schools.size()]
	for i in zones.size():
		var id := slots[i]
		var b := zones[i]
		b.text = word("zone") + " %d · " % (i + 1) + (Feedback.species(str(run.kinds[id % run.kinds.size()])) if id >= 0 else word("used"))
		b.disabled = ended or is_instance_valid(haul_result) or deployed >= 0 or id < 0
		b.modulate = Color("ffe5a0") if i == selected else Color.WHITE
	action.text = word("retrieve") if deployed >= 0 else word("deploy")
	action.disabled = ended or is_instance_valid(haul_result) or (deployed >= 0 and soak < float(GameState.Life.data().fish.min)) or (deployed < 0 and (selected >= slots.size() or slots[selected] < 0))
	meter.value = charge
	status.text = word("intro") if deployed < 0 else (word("full") if charge >= 2.4 and not action.disabled else (word("partial") if charge >= 1.35 and not action.disabled else word("wait")))
	board.queue_redraw()

func _paint() -> void:
	var s := board.size
	if s.x <= 0 or s.y <= 0: return
	board.draw_rect(Rect2(Vector2.ZERO, s), Color("216c8a"))
	for k in range(5):
		var line := PackedVector2Array()
		for j in range(20):
			var u := float(j) / 19.0
			line.append(Vector2(u * s.x, s.y * (0.12 + k * 0.18) + sin(u * 19.0 + elapsed * 0.8 + k) * 3.0))
		board.draw_polyline(line, Color(0.56, 0.8, 0.84, 0.22), 2.0, true)
	for i in slots.size():
		var c := Vector2(s.x * (float(i) + 0.5) / 3.0, s.y * 0.54)
		var rad := minf(s.x / 12.0, s.y * 0.31)
		var tint := Color("ffde88") if selected == i else Color("acd9da")
		board.draw_circle(c, rad, Color(0.05, 0.2, 0.28, 0.3))
		board.draw_arc(c, rad, 0, TAU, 48, tint, 2.5 if selected == i else 1.2, true)
		if slots[i] < 0: continue
		var sh := float(slots[i]) * 1.7
		var fish_at := c + Vector2(sin(elapsed * 0.68 + sh) * rad * 1.45, cos(elapsed * 0.5 + sh) * rad * 0.25)
		for j in mini(5, int(run.schools[slots[i]])):
			var f := fish_at + Vector2((float(j % 3) - 1.0) * 12.0, (float(j / 3) - 0.5) * 10.0)
			var turn := 1.0 if cos(elapsed * 0.68 + sh) > 0.0 else -1.0
			board.draw_colored_polygon(PackedVector2Array([f + Vector2(turn * 7,0), f + Vector2(-turn * 2,-4), f + Vector2(-turn * 6,0), f + Vector2(-turn * 2,4)]), Color("d5edf0"))
			board.draw_colored_polygon(PackedVector2Array([f + Vector2(-turn * 5,0), f + Vector2(-turn * 10,-3), f + Vector2(-turn * 10,3)]), Color("a5c9d1"))
		if deployed == i:
			var r := rad * (0.40 + 0.06 * sin(elapsed * 2.0))
			board.draw_circle(c, r, Color("b89755"))
			board.draw_arc(c, r, 0, TAU, 32, Color("f5dfaa"), 2.5, true)
			for j in 6:
				var a := TAU * float(j) / 6.0
				board.draw_line(c, c + Vector2.from_angle(a) * r, Color("715737"), 1.5, true)
			board.draw_arc(c, rad * 0.79, -PI * 0.5, -PI * 0.5 + TAU * charge / 2.4, 36, Color("8ce2a3"), 4.0, true)

func _result_model(kind: String) -> Node3D:
	var helper := Fishing.new()
	var n := helper._model(kind, 1.6)
	helper.free()
	return n

func _show_haul(recovery: String, kind: String, count_: int) -> void:
	haul_final = hauls.size() >= run.schools.size() or elapsed >= duration
	haul_shield = ColorRect.new()
	haul_shield.color = Color(0.02, 0.035, 0.05, 0.55)
	haul_shield.mouse_filter = MOUSE_FILTER_STOP
	haul_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(haul_shield)
	haul_result = Feedback.new()
	add_child(haul_result)
	var reason := "FV_TRAP_PARTIAL" if recovery == "partial" else ""
	haul_result.present(recovery, kind, count_, reason, bool(run.get("lesson", false)), size, false, haul_final, "trap")
	haul_result.continued.connect(func(): _ack_haul(false))
	haul_result.finish_requested.connect(func(): _ack_haul(true))

func _ack_haul(finish_now: bool) -> void:
	if not is_instance_valid(haul_result): return
	var final := haul_final or finish_now
	haul_result.hide()
	haul_result.queue_free()
	haul_result = null
	haul_shield.hide()
	haul_shield.queue_free()
	haul_shield = null
	haul_final = false
	if final: _finish()
	else: _update()

func go_back() -> void:
	if is_instance_valid(haul_result): _ack_haul(false)
	elif not ended: _finish()

func _finish() -> void:
	if ended or is_instance_valid(haul_result): return
	ended = true
	var unfinished := deployed >= 0
	deployed = -1
	var out := {"n": 0, "goods": {}, "lost": 0}
	var already: bool = bool(run.get("trap_finished", false))
	run["trap_finished"] = true
	if not already and not run.get("lesson", false) and day == GameState.day and str(run.get("port", "")) == GameState.port_id and run.get("kinds") == GameState.Life.here().kinds and run.get("schools") == GameState.Life.schools(int(run.seed)):
		out = GameState.Life.fish_finish(run, hauls, elapsed)
	out["display_success"] = not out.goods.is_empty()
	result = out
	var stars: Array = []
	var left := int(out.goods.get("fish", 0))
	for h in out.get("fish_hauls", []):
		var k := str(run.kinds[int(h.i) % run.kinds.size()])
		var n := mini(left, int(h.count))
		left -= n
		if n <= 0: continue
		var path := "res://assets/animals/%s.glb" % str(Fishing.MODEL.get(k, ""))
		if not ResourceLoader.exists(path, "PackedScene"): continue
		var had := stars.filter(func(x): return x.kind == k)
		if had.is_empty(): stars.append({"kind": k, "name": Feedback.species(k), "sub": "", "n": n, "node": func(): return _result_model(k)})
		else: had[0].n += n
	var reasons: Array = []
	var species_line := Feedback.settled_species(run, out.get("fish_hauls", []), int(out.goods.get("fish", 0)))
	if not species_line.is_empty(): reasons.append(species_line)
	if unfinished: reasons.append(word("lost"))
	if miss > 0: reasons.append(word("empty") + " ×%d" % miss)
	col.hide()
	load("res://scripts/catch_result.gd").show_on(self, L.t("FV_NET_STORED", {"n":int(out.goods.get("fish",0))}) if out.display_success else L.t("FV_NET_NOT_STORED"), reasons, out, func(): finished.emit(out); queue_free(), stars)
