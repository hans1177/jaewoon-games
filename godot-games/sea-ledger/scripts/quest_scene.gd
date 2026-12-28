extends Control
## 의뢰 장면 연출 — 원판 Quest 서비스 sceneMeta(분위기 mood·길이 long)와 storyOf(사연 hook·결말 ending) 그대로의 내용을
## 화면 장면으로: 분위기별 배경(상업·전쟁·학자·항해), 장 제목 카드, 사연을 한 글자씩, 끝날 때 결과·결말·보상 도장·다음 이야기 안내.
## 누르면 글자 바로 다 보이기 → 한 번 더 누르면 닫기. 하단 고정 버튼 없음.

const MOOD_BG := {"commerce": "res://assets/ui/strip_trade.jpg", "war": "res://assets/ui/battle_dawn.jpg",
	"scholar": "res://assets/ui/ency_bg_book.jpg", "voyage": "res://assets/ui/choice_sea.jpg"}
# 원판 MOOD 표(Quest.luau) 중 고도판 종류
const MOOD := {"win": "war", "order_patrol": "war", "discover": "scholar", "deliver": "commerce"}
const INK := Color(0.96, 0.91, 0.80)
const GOLD := Color(0.95, 0.78, 0.36)

signal continued
var body: RichTextLabel
var shown := 0.0
var full := false
var speed := 38.0


## mode = "start" | "end"; rewards = quest_claim 결과 메시지(끝 장면에서 도장으로)
func play(q: Dictionary, mode: String, rewards: Array = []) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := get_viewport_rect().size.x < 1000
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var mood: String = MOOD.get(str(q.kind), "voyage")
	if ResourceLoader.exists(MOOD_BG[mood]):
		bg.texture = load(MOOD_BG[mood])
	bg.modulate = Color(0.55, 0.55, 0.6)
	add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.06, 0.55)
	add_child(shade)
	# 아래쪽 이야기 판
	var panel := PanelContainer.new()
	panel.anchor_left = 0.05 if not nar else 0.02
	panel.anchor_right = 0.95 if not nar else 0.98
	panel.anchor_top = 0.50 if not nar else 0.36
	panel.anchor_bottom = 0.95
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.86)
	sb.border_color = GOLD.darkened(0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14 if nar else 22)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	# 장 제목 카드(위쪽 가운데)
	var chap := Label.new()
	var tag := L.t("QS_MAIN") if q.get("strand") == "main" else L.t("QS_REQUEST")
	chap.text = tag + (" · " + L.t("QS_DONE") if mode == "end" else "")
	chap.add_theme_color_override("font_color", GOLD)
	chap.add_theme_font_size_override("font_size", 14 if nar else 18)
	chap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chap.anchor_left = 0.0
	chap.anchor_right = 1.0
	chap.anchor_top = 0.08 if not nar else 0.04
	add_child(chap)
	var title := Label.new()
	title.text = Quests.text(q, "name")
	if L.title_font:
		title.add_theme_font_override("font", L.title_font)
	title.add_theme_font_size_override("font_size", 30 if nar else 54)
	title.add_theme_color_override("font_color", INK)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.anchor_top = 0.14 if not nar else 0.10
	add_child(title)
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 0.6)
	# 말하는 사람(원판 speaker/guide)
	var who := str(q.get("speaker", "")) if q.get("speaker") != null else (str(q.guide) if q.get("guide") != null else "")
	if who != "":
		var sp := Label.new()
		sp.text = who + (" · " + str(q.speakerRole) if q.get("speakerRole") != null else "")
		sp.add_theme_color_override("font_color", GOLD)
		sp.add_theme_font_size_override("font_size", 15 if nar else 20)
		col.add_child(sp)
	body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = false
	body.scroll_active = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_color_override("default_color", INK)
	body.add_theme_font_size_override("normal_font_size", 16 if nar else 22)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(body)
	var text := ""
	var raw := Quests.text(q, "hook") if mode == "start" else Quests.text(q, "ending")
	var note := ""
	var cut := raw.find("\n관련 백과:")
	if cut >= 0:
		note = raw.substr(cut + 1)
		raw = raw.substr(0, cut)
	if mode == "start":
		text = raw
		if q.get("problem") != null:
			text += "\n\n[color=#e6c27a]" + L.t("QS_PROBLEM") + "[/color] " + str(q.problem)
	else:
		if q.get("result") != null:
			text = str(q.result) + "\n\n"
		text += raw
	if note != "":
		text += "\n[font_size=%d][color=#a99a80]%s[/color][/font_size]" % [13 if nar else 16, note]
	body.text = text
	body.visible_characters = 0
	# 끝 장면: 보상 도장
	if mode == "end" and not rewards.is_empty():
		var st := Label.new()
		st.text = "\n".join(rewards.filter(func(m): return m[0] != "Q_RESULT").map(func(m): return L.t(m[0], m[1])))
		st.add_theme_color_override("font_color", Color(0.85, 0.2, 0.15))
		st.add_theme_font_size_override("font_size", 16 if nar else 22)
		st.rotation_degrees = -4
		col.add_child(st)
		st.scale = Vector2(2.2, 2.2)
		st.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.8)
		tw.tween_property(st, "modulate:a", 1.0, 0.05)
		tw.parallel().tween_property(st, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
		tw.tween_callback(func(): Sfx.play("coin"))
		# 다음 이야기 안내(원판 Followups 중 지금 보이는 것)
		var nexts: Array = []
		for nid in Quests.followups.get(str(q.id), []):
			var nq := Quests.by_id(str(nid))
			if not nq.is_empty() and GameState.quest_visible(nq) == "":
				nexts.append(str(nq.name) + (" · " + GameState.port_name(str(nq.portId)) if nq.get("portId") != null else ""))
		if not nexts.is_empty():
			var nx := Label.new()
			nx.text = L.t("QS_NEXT") + " " + ", ".join(nexts)
			nx.add_theme_color_override("font_color", GOLD)
			nx.add_theme_font_size_override("font_size", 14 if nar else 18)
			nx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(nx)
	var go := UISkin.button(L.t("QS_GO"), "gold", Vector2(170, 52 if nar else 56))   # 눈에 보이는 단추도 하나(폰에서 진행이 막히던 것, 오너 2026-12-27 17:51)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.pressed.connect(_tap)
	var hint := Label.new()
	hint.text = L.t("QS_TAP")
	hint.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65, 0.8))
	hint.add_theme_font_size_override("font_size", 12 if nar else 15)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.visible = false
	col.add_child(hint)
	col.add_child(go)
	for c in find_children("*", "Control", true, false):   # 덮개·판이 누름을 먹지 않게: 어디를 눌러도 넘어간다
		if not c is BaseButton: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.play("paper" if mode == "start" else "win", -3.0)
	_fit.call_deferred(panel, 16 if nar else 22)


## 글이 넘치면 판을 위로 키우고, 그래도 넘치면 글자를 줄인다(스크롤 없이)
func _fit(panel: PanelContainer, fs: int) -> void:
	await get_tree().process_frame
	for i in 14:
		if body.get_content_height() <= body.size.y + 2.0: return
		if panel.anchor_top > 0.24: panel.anchor_top -= 0.05
		elif fs > 12:
			fs -= 1
			body.add_theme_font_size_override("normal_font_size", fs)
		else: return
		await get_tree().process_frame


const Quests = preload("res://scripts/quests.gd")


var _rest := 0.0
func _process(d: float) -> void:
	if body == null: return
	if full:   # 다 읽을 만큼 기다렸다가 스스로 넘어간다
		_rest += d
		if _rest > clampf(2.0 + body.get_total_character_count() * 0.055, 3.0, 10.0) and bool(L._load_settings().get("auto_talk", true)): _continue()
		return
	shown += speed * d
	body.visible_characters = int(shown)
	if body.visible_characters >= body.get_total_character_count():
		full = true


func _gui_input(ev: InputEvent) -> void:   # 손가락도 마우스 누름으로 들어온다(둘 다 받으면 한 번 눌러 두 번 넘어간다)
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_tap()
		accept_event()


func _tap() -> void:
	if not full:
		full = true
		body.visible_characters = -1
	else: _continue()

func _continue() -> void:
	if is_queued_for_deletion(): return
	continued.emit()
	queue_free()


## 테스트·촬영용: 글자 다 보이게
func finish_now() -> void:
	full = true
	if body:
		body.visible_characters = -1
