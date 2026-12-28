extends Control
## 의뢰 장면: 실제 장 제목/목표/직전 기록 → 원문 이야기 → 실제 결과와 다음 의뢰.
## 게임 상태는 이 화면에 오기 전 기존 퀘스트에서 처리한다. 여기서는 읽고 이어 주기만 한다.
const Quests = preload("res://scripts/quests.gd")
const Context = preload("res://scripts/narrative_context.gd")
const StoryScene = preload("res://scripts/story_scene.gd")
const MOOD_BG := {"commerce":"res://assets/ui/strip_trade.jpg","war":"res://assets/ui/battle_dawn.jpg","scholar":"res://assets/ui/ency_bg_book.jpg","voyage":"res://assets/ui/choice_sea.jpg"}
const MOOD := {"win":"war","war_clear":"war","order_patrol":"war","duel_leader":"war","discover":"scholar","discover_card":"scholar","understand":"scholar","present":"scholar","deliver":"commerce"}
const INK := Color(0.96,0.91,0.80)
const GOLD := Color(0.95,0.78,0.36)
signal continued
var body: RichTextLabel
var panel: PanelContainer
var section: Label
var progress: Label
var go: Button
var back: Button
var controls: HBoxContainer
var back_space: Control
var raw_pages: Array = []
var pages: Array = []
var at := 0
var shown := 0.0
var full := false
var speed := 38.0
var _rest := 0.0
var _ready_pages := false
var _shut := false
var _finish_requested := false
var _nar := false
var _reduced := false
var _auto := true
var _coin := false
var _end := false
var _mood := "voyage"
var _who := ""
var _seen: Dictionary = {}
var _read: Dictionary = {}
var _transition: Tween
var _audio: Tween

func _label(value: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _beat(kind: String, text: String) -> void:
	if not text.strip_edges().is_empty(): raw_pages.append({"kind":kind,"text":text.strip_edges()})

## 원문은 번역부가 있을 때만 바뀐다. 사전 주석도 버리지 않는다.
func _story(raw: String) -> void:
	var cut := -1
	for marker in ["\n관련 백과:","\nRelated Glossary:","\n関連用語集","\n相关词汇","\n相关百科"]:
		var i := raw.find(marker)
		if i >= 0 and (cut < 0 or i < cut): cut = i
	_beat("story",raw if cut < 0 else raw.substr(0,cut))
	if cut >= 0: _beat("reference",raw.substr(cut+1))

func _collect(q: Dictionary, mode: String, rewards: Array) -> void:
	var goal := Context.goal(q)
	if goal != "":
		var intro: Array = []
		if mode == "start":
			var prior := Context.previous(q)
			if not prior.is_empty(): intro.append(L.t("NAR_PREVIOUS") + "\n" + " · ".join(prior))
		intro.append(L.t("NAR_OBJECTIVE") + "\n" + goal)
		if mode == "start":
			for pair in [["problem","NAR_STAKES"],["cause","NAR_WHY"]]:
				if q.get(pair[0]) != null:
					var value := Quests.text(q,pair[0])
					# 원문에 없는 번역은 임의로 만들지 않는다. 기존 문제 항목은 보존하고 새 이유 항목은 번역 있는 언어만.
					if value != "" and (pair[0] == "problem" or L.lang == "ko" or value != str(q[pair[0]])):
						intro.append(L.t(pair[1]) + "\n" + value)
			_beat("brief","\n\n".join(intro))
	var raw := Quests.text(q,"hook" if mode == "start" else "ending")
	_story(raw)
	if mode == "end":
		if q.get("result") != null: _beat("result",Quests.text(q,"result"))
		var got: Array = []
		for m in rewards:
			if m is Array and m.size() >= 2 and m[0] != "Q_RESULT":
				got.append(L.t(m[0],m[1]))
				if m[0] == "Q_DONE_MSG" and int(m[1].get("coins",0)) > 0: _coin = true
		if not got.is_empty(): _beat("reward","\n".join(got))
		var next := Context.next_lines(q)
		if not next.is_empty(): _beat("next","\n\n".join(next))
	if raw_pages.is_empty(): _beat("brief",goal if goal != "" else Quests.text(q,"name"))

## mode = start | end. 기존 호출/continued 신호/finish_now 계약은 유지한다.
func play(q: Dictionary, mode: String, rewards: Array = []) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_nar = get_viewport_rect().size.x < 1000 or get_viewport_rect().size.y < 480
	_reduced = bool(L._load_settings().get("reduced_motion",false)) or bool(L._load_settings().get("reduce_motion",false))
	_auto = bool(L._load_settings().get("auto_talk",true))
	_end = mode == "end"
	_mood = MOOD.get(str(q.kind),"voyage")
	_who = str(q.speaker) if q.get("speaker") != null else (str(q.guide) if q.get("guide") != null else "")
	_collect(q,mode,rewards)
	# 분위기별 기존 원화. 새로운 그림이나 문장, 보상은 만들어 넣지 않는다.
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MOOD_BG[_mood]): bg.texture=load(MOOD_BG[_mood])
	bg.modulate = Color(0.72,0.72,0.75)
	add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color(0.03,0.03,0.06,0.36)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	# 실제 장 이름 및 단계를 한눈에. 긴 이름도 영역 안에서 줄 바꿈된다.
	var head := VBoxContainer.new()
	head.anchor_left=0.04
	head.anchor_right=0.96
	head.anchor_top=0.035
	head.add_theme_constant_override("separation",3 if _nar else 5)
	head.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(head)
	var stage := Context.stage(q)
	var label := Context.theme(q)
	if stage > 0: label += "  ·  " + L.t("NAR_STAGE",{"n":stage})
	if _end: label += "  ·  " + L.t("QS_DONE")
	head.add_child(_label(label,15 if _nar else 21,GOLD))
	var title := _label(Quests.text(q,"name"),24 if _nar else 42,INK)
	if L.title_font: title.add_theme_font_override("font",L.title_font)
	title.add_theme_color_override("font_outline_color",Color(0,0,0,0.8))
	title.add_theme_constant_override("outline_size",5)
	head.add_child(title)
	if not _reduced:
		head.modulate.a=0.0
		create_tween().tween_property(head,"modulate:a",1.0,0.45)
	panel=PanelContainer.new()
	panel.anchor_left=0.025 if _nar else 0.07
	panel.anchor_right=0.975 if _nar else 0.93
	panel.anchor_top=0.31 if _nar else 0.43
	panel.anchor_bottom=0.965
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sb:=StyleBoxFlat.new()
	sb.bg_color=Color(0.075,0.063,0.050,0.94)
	sb.border_color=GOLD.darkened(0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(11 if _nar else 18)
	panel.add_theme_stylebox_override("panel",sb)
	add_child(panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",4 if _nar else 8)
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	section=_label("",16 if _nar else 21,GOLD)
	section.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(section)
	body=RichTextLabel.new()
	body.bbcode_enabled=false
	body.fit_content=false
	body.scroll_active=false
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_color_override("default_color",INK)
	body.add_theme_font_size_override("normal_font_size",17 if _nar else 23)
	body.add_theme_constant_override("line_separation",2 if _nar else 4)
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	col.add_child(body)
	body.get_v_scroll_bar().mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls=HBoxContainer.new()
	controls.add_theme_constant_override("separation",8)
	controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	col.add_child(controls)
	# 첫 읽기에는 돌아갈 페이지가 없다. 빈 자리를 남겨 중앙 진행 표시가 움직이지 않게 한다.
	back_space=Control.new()
	back_space.custom_minimum_size=Vector2(108 if _nar else 140,52 if _nar else 56)
	back_space.mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls.add_child(back_space)
	progress=_label("",14 if _nar else 18,GOLD)
	progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	controls.add_child(progress)
	go=UISkin.button(L.t("NAR_REVEAL"),"gold",Vector2(156 if _nar else 192,52 if _nar else 56))
	go.pressed.connect(_tap)
	controls.add_child(go)
	Sfx.play("paper",-8.0)
	_paginate.call_deferred()

## 폰에서 글씨를 12px까지 줄이는 대신 실제 글꼴과 남은 면적을 재서 페이지를 나눈다.
static func split_text(text: String, font: Font, width: float, height: float, fs: int, sep: float) -> Array:
	var rest := text.strip_edges()
	var out: Array = []
	while not rest.is_empty():
		var lo := 1
		var hi := rest.length()
		var limit := 1
		while lo <= hi:
			var mid := int((lo+hi)/2.0)
			var part := rest.substr(0,mid)
			var tall := font.get_multiline_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,width,fs,-1,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
			var rows := maxf(1.0,ceilf(tall/maxf(1.0,font.get_height(fs))))
			if tall+(rows-1.0)*sep <= height:
				limit=mid
				lo=mid+1
			else: hi=mid-1
		if limit >= rest.length():
			out.append(rest)
			break
		var cut := limit
		for i in range(limit-1,maxi(0,int(limit*0.55))-1,-1):
			if rest[i] in [".","?","!","。","？","！","\n","”","」","』"]:
				cut=i+1
				break
		if cut == limit:
			for i in range(limit-1,maxi(0,int(limit*0.55))-1,-1):
				if rest[i] in [" ","\t","\n"]:
					cut=i+1
					break
		out.append(rest.substr(0,cut).strip_edges())
		rest=rest.substr(cut).strip_edges()
	return out

func _paginate() -> void:
	await get_tree().process_frame
	if _shut or not is_instance_valid(body): return
	var font := body.get_theme_font("normal_font")
	var fs := body.get_theme_font_size("normal_font_size")
	var sep := float(body.get_theme_constant("line_separation"))
	# 최소 한 줄은 보이도록 한다. 실제 오버플로는 마지막에 스크롤로 남겨 글을 잃지 않는다.
	var width := maxf(100.0,body.size.x-6.0)
	var height := maxf(float(font.get_height(fs))+4.0,body.size.y-(26.0 if _who.length()>28 else 10.0))
	pages.clear()
	for raw in raw_pages:
		for chunk in split_text(str(raw.text),font,width,height,fs,sep):
			pages.append({"kind":raw.kind,"text":chunk})
	if pages.is_empty(): pages.append({"kind":"brief","text":""})
	_ready_pages=true
	_show_page(0)
	if _finish_requested: finish_now()

func _show_page(i: int) -> void:
	at=i
	var p: Dictionary=pages[i]
	var kind := str(p.kind)
	var label: String = {"brief":"NAR_BRIEF","story":"NAR_STORY","reference":"NAR_REFERENCE","result":"NAR_RESULT","reward":"NAR_REWARD","next":"NAR_NEXT"}.get(kind,"NAR_STORY")
	section.text=L.t(label) + ("  ·  " + _who if kind=="story" and _who!="" else "")
	if not _seen.has(kind):
		_seen[kind]=true
		if kind=="story" and _mood in ["war","voyage"]: Sfx.play("bell",-13.0)
		if kind in ["result","reward"] and not _seen.has("stamp"):
			_seen["stamp"]=true
			Sfx.play("stamp",-10.0)
	StoryScene._write_emphasis(body,str(p.text),{"who":_who if kind=="story" else ""})
	body.scroll_active=false
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.get_v_scroll_bar().mouse_filter=Control.MOUSE_FILTER_IGNORE
	shown=0.0
	full=false
	_rest=0.0
	body.visible_characters=0
	_previous_control(i>0)
	progress.text=L.t("NAR_PROGRESS",{"n":i+1,"all":pages.size()})
	go.text=L.t("NAR_REVEAL")
	if _transition and _transition.is_valid(): _transition.kill()
	if not _reduced:
		body.modulate.a=0.25
		_transition=create_tween()
		_transition.tween_property(body,"modulate:a",1.0,0.22)
	else: body.modulate.a=1.0
	_check_overflow.call_deferred(i)
	if _read.has(i): _reveal()

func _check_overflow(i: int) -> void:
	await get_tree().process_frame
	if _shut or at!=i or not is_instance_valid(body): return
	if body.get_content_height()>body.size.y+3.0:
		body.scroll_active=true
		body.mouse_filter=Control.MOUSE_FILTER_STOP
		body.get_v_scroll_bar().mouse_filter=Control.MOUSE_FILTER_STOP

func _reveal() -> void:
	if full or not _ready_pages: return
	full=true
	_read[at]=true
	body.visible_characters=-1
	go.text=L.t("CLOSE") if at==pages.size()-1 else L.t("QS_GO")
	if str(pages[at].kind)=="reward" and _coin and not _seen.has("coin"):
		_seen["coin"]=true
		_audio=create_tween()
		_audio.tween_interval(0.18)
		_audio.tween_callback(func(): Sfx.play("coin",-7.0))

func _previous_control(on: bool) -> void:
	if on and not is_instance_valid(back):
		back=UISkin.button(L.t("NAR_PREV"),"paper",back_space.custom_minimum_size)
		back.pressed.connect(_previous)
		controls.add_child(back)
		controls.move_child(back,0)
	if is_instance_valid(back): back.visible=on
	back_space.visible=not on

func _previous() -> void:
	if _ready_pages and at>0: _show_page(at-1)

func _process(d: float) -> void:
	if not _ready_pages or _shut: return
	if full:
		# 요약/보상/다음 경로는 직접 읽고 결정할 때까지 남겨 둔다.
		if _auto and at<pages.size()-1 and str(pages[at].kind)=="story" and not body.scroll_active:
			_rest+=d
			if _rest>clampf(2.0+body.get_total_character_count()*0.055,3.5,18.0): _show_page(at+1)
		return
	shown+=speed*d
	body.visible_characters=int(shown)
	if body.visible_characters>=body.get_total_character_count(): _reveal()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		_tap()
		accept_event()

func _tap() -> void:
	if not _ready_pages or _shut: return
	if not full: _reveal()
	elif at<pages.size()-1: _show_page(at+1)
	else: _continue()

func _continue() -> void:
	if _shut or is_queued_for_deletion(): return
	_shut=true
	continued.emit()
	queue_free()

func finish_now() -> void:
	if not _ready_pages:
		_finish_requested=true
		return
	_reveal()
