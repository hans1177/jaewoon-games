extends Control
## 항구 서재: 이미 처리된 발견 보고의 증거와 실제 다음 학문을 보여 준다.
## 발견·보고·보상·연구 진척을 이 화면에서 부여하지 않는다.

signal closed
signal research_requested
const Explore = preload("res://scripts/explore.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const INK := Color(0.20, 0.13, 0.07)
const NAVY := Color(0.12, 0.19, 0.27)
const GOLD := Color(0.78, 0.57, 0.26)
const CREAM := Color(0.97, 0.91, 0.77)
var cards: Array = []
var results: Array = []
var pid := ""
var at := 0
var nar := false
var revealed := false
var leaving := false
var transition: Tween
var art: TextureRect
var name_label: Label
var page_label: Label
var phase: Label
var report_body: VBoxContainer
var detail: ScrollContainer
var seal: PanelContainer
var previous: Button
var following: Button
var dismiss: Button
var research: Button

func open(new_ids: Array, messages: Array, port: String) -> void:
	cards = new_ids.duplicate()
	results = messages.duplicate(true)
	pid = port
	if cards.is_empty():
		close()
		return
	nar = UISkin.small() or get_viewport_rect().size.x < 1000
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40
	var scene := TextureRect.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.texture = UISkin.keep("res://assets/ui/ency_bg_book.jpg")
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scene)
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.05, 0.07, 0.65)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var folio := PanelContainer.new()
	folio.anchor_left = 0.025 if nar else 0.10
	folio.anchor_right = 0.975 if nar else 0.90
	folio.anchor_top = 0.025 if nar else 0.05
	folio.anchor_bottom = 0.975 if nar else 0.95
	folio.add_theme_stylebox_override("panel", _surface(Color(0.93, 0.84, 0.65), GOLD, 10 if nar else 18))
	add_child(folio)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6 if nar else 10)
	folio.add_child(col)
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _surface(NAVY, GOLD, 4 if nar else 10))
	col.add_child(header)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 1)
	header.add_child(hv)
	var title := _label(L.t("KN_CARD") + " · " + GameState.port_name(pid), 28 if nar else 33, CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if L.title_font: title.add_theme_font_override("font", L.title_font)
	hv.add_child(title)
	phase = _label(L.t("KRP_EXAMINE"), 21 if nar else 19, Color(0.96, 0.77, 0.43))
	phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(phase)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8 if nar else 20)
	col.add_child(content)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.78
	left.add_theme_stylebox_override("panel", _surface(NAVY, GOLD, 7 if nar else 12))
	content.add_child(left)
	var plate := VBoxContainer.new()
	plate.add_theme_constant_override("separation", 4)
	left.add_child(plate)
	page_label = _label("", 20 if nar else 18, CREAM)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(page_label)
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(art)
	name_label = _label("", 23 if nar else 25, CREAM)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	plate.add_child(name_label)

	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.size_flags_stretch_ratio = 1.22
	paper.add_theme_stylebox_override("panel", _surface(Color(0.99, 0.95, 0.84), Color(0.67, 0.50, 0.29), 9 if nar else 17))
	content.add_child(paper)
	detail = ScrollContainer.new()
	detail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	paper.add_child(detail)
	report_body = VBoxContainer.new()
	report_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report_body.add_theme_constant_override("separation", 7 if nar else 10)
	detail.add_child(report_body)

	seal = PanelContainer.new()
	seal.add_theme_stylebox_override("panel", _surface(Color(0.40, 0.17, 0.12), GOLD, 5 if nar else 10))
	col.add_child(seal)
	var reward_text := _label(_reward_text(), 21 if nar else 23, CREAM)
	reward_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.add_child(reward_text)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	col.add_child(footer)
	previous = _button(L.t("KRP_PREV"), "paper", footer, func(): _page(-1))
	following = _button(L.t("KRP_NEXT"), "paper", footer, func(): _page(1))
	research = _button(L.t("GT_TITLE"), "ink", footer, _research)
	dismiss = _button(L.t("KRP_SKIP"), "gold", footer, _advance)
	_show_card()
	if bool(L._load_settings().get("reduced_motion", false)) or bool(L._load_settings().get("reduce_motion", false)):
		_reveal(false)
	else:
		art.modulate.a = 0.18
		report_body.modulate.a = 0.0
		seal.modulate.a = 0.0
		previous.disabled = true
		following.disabled = true
		research.disabled = true
		Sfx.play("paper", -7.0)
		transition = create_tween()
		transition.tween_interval(0.24)
		transition.tween_property(art, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE)
		transition.parallel().tween_property(report_body, "modulate:a", 1.0, 0.30)
		transition.tween_callback(func(): Sfx.play("stamp", -9.0))
		transition.tween_property(seal, "modulate:a", 1.0, 0.18)
		transition.tween_callback(func(): _reveal(true))

func _surface(bg: Color, edge: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	return s

func _label(t: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	return l

func _button(t: String, style: String, row: HBoxContainer, task: Callable) -> Button:
	var b := UISkin.button(t, style, Vector2(0, _touch_height()))
	b.add_theme_font_size_override("font_size", 16 if nar else 19)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(task)
	row.add_child(b)
	return b

func _touch_height() -> float:
	var vp := get_viewport_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	var ratio := minf(win.x / maxf(vp.x, 1.0), win.y / maxf(vp.y, 1.0))
	return maxf(58.0, ceilf(44.0 / maxf(ratio, 0.4))) if nar else 58.0

func _reward_text() -> String:
	# 실제 보고 결과만 표시. 시대 보상·동료 관계 등 별도 결과는 본문에서 보존한다.
	for m in results:
		if m[0] == "KN_REWARD": return L.t(m[0], m[1])
	return L.t("KN_HEAD")

func _heading(t: String) -> void:
	var l := _label(t, 23 if nar else 24, Color(0.44, 0.24, 0.09))
	if L.title_font: l.add_theme_font_override("font", L.title_font)
	report_body.add_child(l)

func _paragraph(t: String) -> void:
	if t != "": report_body.add_child(_label(t, 21 if nar else 21, INK))

func _show_card() -> void:
	for c in report_body.get_children():
		report_body.remove_child(c)
		c.queue_free()
	var id := str(cards[at])
	var n := Knowledge.node(id)
	var d := str(n.get("disc", ""))
	var disc := GameState.Academy.disc_name(d)
	var display := GameState.card_name(id)
	art.texture = Explore.art(id)
	name_label.text = display
	name_label.tooltip_text = display
	page_label.text = L.t("KRP_PAGE", {"n": at + 1, "all": cards.size()})
	_heading(L.t("KRP_REACTION"))
	_paragraph(L.t("KRP_SCHOLAR", {"name": display, "disc": disc}))
	_paragraph(GameState.card_desc(id))
	if n.get("fx") != null and L.lang == "ko": _paragraph(str(n.fx))
	var origin: Dictionary = GameState.card_origins.get(id, {})
	if not origin.is_empty():
		var where := GameState.port_name(str(origin.get("portId", ""))) if str(origin.get("portId", "")) != "" else ""
		_heading(L.t("KRP_EVIDENCE"))
		_paragraph(where + (" · " + Explore.why(id, origin) if Explore.why(id, origin) != "" else ""))
	_heading(L.t("KRP_NEXT_STUDY"))
	var lines := _next_studies(id)
	if lines.is_empty(): _paragraph(L.t("KRP_NO_NEXT"))
	for line in lines: _paragraph(line)
	if GameState.Race.live:
		_local_research(d, disc)
	# 시대 도래·관계 보상 등 실제 결과 외의 내용은 쓰지 않는다.
	for m in results:
		if m[0] not in ["KN_HEAD", "KN_REPORTED", "KN_REWARD"]:
			_paragraph(L.t(m[0], m[1]))
	detail.scroll_vertical = 0
	previous.disabled = not revealed or at <= 0
	following.disabled = not revealed or at + 1 >= cards.size()

func _next_studies(id: String) -> Array:
	var out: Array = []
	var GS = GameState
	# 지금 보고한 카드를 직접 선행 지식으로 쓰는 실제 노드만.
	for n in Knowledge.data().nodes:
		if not (n.needs as Array).has(id): continue
		var nid := str(n.id)
		var status := Knowledge.status(GS.reported, GS.discovered, nid)
		if status == "done": continue
		var name_ := GS.card_name(nid)
		var needs: Array = (n.needs as Array).filter(func(x): return GS.reported.get(str(x)) != true).map(func(x): return GS.card_name(str(x)))
		if not Knowledge.discipline_open(GS.reported, str(n.disc)):
			out.append(L.t("KN_CLOSED", {"name": name_}))
		elif not needs.is_empty():
			out.append(L.t("KN_BLOCKED", {"name": name_, "need": ", ".join(needs)}))
		elif status == "ready":
			out.append(L.t("KRP_READY", {"name": name_}))
		else:
			var target: Dictionary = Explore.where(nid)
			var blocked: Array = GS.card_block(nid)
			if not target.is_empty() and blocked.is_empty() and GS.Saga.is_open(str(target.port), GS.year()) and target.get("farm") != true and int(target.get("minLevel", 1)) <= int(GS.careers.adventure.level) + 1 and (target.get("fromYear") == null or GS.year() >= int(target.fromYear)):
				out.append(L.t("KRP_FIND_AT", {"name": name_, "port": GS.port_name(str(target.port)), "site": Explore.site_label(target)}))
			else:
				out.append(L.t("KRP_FIND", {"name": name_}))
		if out.size() >= 4: break
	return out

func _local_research(d: String, disc: String) -> void:
	var AC = GameState.Academy
	_heading(L.t("KRP_RESEARCH", {"disc": disc}))
	if not AC.scholars(pid).any(func(s): return (s.disc as Array).has(d)):
		_paragraph(L.t("KRP_FIND_SCHOLAR", {"disc": disc}))
		return
	var why: Array = AC.block(pid, d)
	_paragraph(L.t("KRP_PAPER_READY", {"disc": disc}) if why.is_empty() else L.t(why[0], why[1]))
	# 학회 _use와 같은 갈래의 실제 기술 후보. 논문 단계 상승/선행 기술을 충족해야 하며 지금 해금은 아니다.
	var R = GameState.Race
	var nation: String = R.nation_of(pid)
	if nation == "": return
	var blocked_ := ""
	for t in R.data().techs:
		if R.knows(nation, str(t.id)) or not (t.needs as Array).any(func(x): return AC.under(d, str(x))): continue
		if R.open_for(nation, str(t.id)):
			_paragraph(L.t("KRP_TECH_OPEN", {"tech": R.tech_name(str(t.id))}))
			return
		if blocked_ == "": blocked_ = str(t.id)
	if blocked_ != "":
		_paragraph(L.t("KRP_TECH_BLOCK", {"tech": R.tech_name(blocked_)}))

func _page(by: int) -> void:
	if not revealed: return
	at = clampi(at + by, 0, cards.size() - 1)
	_show_card()
	Sfx.play("paper", -9.0)

func _reveal(sound: bool) -> void:
	if revealed or leaving: return
	revealed = true
	if transition and transition.is_running(): transition.kill()
	art.modulate.a = 1.0
	report_body.modulate.a = 1.0
	seal.modulate.a = 1.0
	phase.text = L.t("KRP_ACCEPTED")
	previous.disabled = at <= 0
	following.disabled = at + 1 >= cards.size()
	research.disabled = false
	dismiss.text = L.t("QS_GO")
	if sound: Sfx.play("win", -5.0)

func _advance() -> void:
	if not revealed: _reveal(false)
	else: close()

func _research() -> void:
	if leaving: return
	leaving = true
	research_requested.emit()
	queue_free()

func go_back() -> void:
	_advance()

func close() -> void:
	if leaving: return
	leaving = true
	closed.emit()
	queue_free()
