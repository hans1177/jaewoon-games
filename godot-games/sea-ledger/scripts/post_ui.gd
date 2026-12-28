extends Control
## 우편함 화면: 왼쪽 봉투 더미, 오른쪽 펼친 편지. 봉투 크기·봉인이 일의 무게를 말해 준다. 규칙은 post.gd.
signal closed
signal scene(spec: Dictionary)        # 집안 이야기 한 장을 맺는 장면
signal go_quests(qid: String)        # 원래 의뢰로
signal go_route(pid: String)          # 기존 해도에서 목적지 선택
const Post = preload("res://scripts/post.gd")
const WAX: Array[Color] = [Color(0.55, 0.42, 0.28), Color(0.62, 0.42, 0.24), Color(0.68, 0.12, 0.10), Color(0.80, 0.58, 0.16), Color(0.16, 0.26, 0.50)]
const ART := "res://assets/post/%s.webp"   # GPT 원화가 들어오면 저절로 쓴다
const INK := Color(0.20, 0.12, 0.05)
var list: VBoxContainer
var sheet: VBoxContainer
var paper: PanelContainer
var sel := {}
var env_art := {}                    # 봉투 원화(그리는 순간에 읽으면 흰 네모가 되므로 붙잡아 둔다)
var focus := {}                      # 도착/장면 복귀 때 읽던 편지
var page_scroll: ScrollContainer
var outcome_reveal := false
var note := ""                       # 방금 답한 결과

func _ready() -> void:
	for i in range(1, 6):
		var ep := "res://assets/post/env_%d.png" % i
		if ResourceLoader.exists(ep): env_art[i] = load(ep)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	var bg := TextureRect.new()
	bg.texture = load(ART % "box") if ResourceLoader.exists(ART % "box") else load("res://assets/ui/ency_bg_book.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.62, 0.58, 0.54)
	add_child(bg)
	var t := _lab(L.t("PO_TITLE", {"port": GameState.port_name(GameState.port_id)}), 20 if nar else 32, Color(1.0, 0.90, 0.66), true)
	t.position = Vector2(16 if nar else 40, 6 if nar else 18)
	add_child(t)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(90, 52) if nar else Vector2(130, 54))
	x.anchor_left = 1.0
	x.anchor_right = 1.0
	x.offset_left = -106 if nar else -160
	x.offset_right = -16 if nar else -30
	x.offset_top = 6 if nar else 16
	x.pressed.connect(func(): closed.emit())
	add_child(x)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.anchor_right = 0.36
	sc.anchor_bottom = 1.0
	sc.offset_left = 12 if nar else 36
	sc.offset_top = 52 if nar else 88
	sc.offset_bottom = -8 if nar else -28
	add_child(sc)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6 if nar else 10)
	sc.add_child(list)
	paper = PanelContainer.new()
	paper.anchor_left = 0.38
	paper.anchor_right = 1.0
	paper.anchor_bottom = 1.0
	paper.offset_right = -12 if nar else -36
	paper.offset_top = 52 if nar else 88
	paper.offset_bottom = -8 if nar else -28
	add_child(paper)
	var ps := ScrollContainer.new()
	page_scroll = ps
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(ps)
	sheet = VBoxContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_constant_override("separation", 6 if nar else 12)
	ps.add_child(sheet)
	var box: Array = Post.st().box
	if not focus.is_empty() and box.has(focus): open(focus)
	elif not box.is_empty(): open(box[0])
	else: _refresh()

func _lab(s: String, px: int, c: Color, head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	return l

func open(b: Dictionary) -> void:
	sel = b
	outcome_reveal = false
	if page_scroll: page_scroll.scroll_vertical = 0
	note = ""
	if int(b.st) == 0:
		b.st = 1
		var s := get_node_or_null("/root/Sfx")
		if s: s.play("stamp" if int(b.tier) >= 3 else "paper")
		GameState.save_game()
	_refresh()
	paper.pivot_offset = paper.size * Vector2(0.5, 0.0)
	paper.scale = Vector2(1.0, 0.25)   # 접힌 종이가 펴진다
	paper.modulate.a = 0.3
	var tw := create_tween().set_parallel()
	tw.tween_property(paper, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(paper, "modulate:a", 1.0, 0.2)

func _info(b: Dictionary) -> Array:   # [보낸 이, 제목]
	match str(b.k):
		"n":
			var l := Post.letter(str(b.id))
			return [Post.tr_(str(l.who)), Post.tr_(str(l.title))]
		"f": return [L.t("PO_FATHER"), Post.tr_(str(Post.father_letter(str(b.id)).title))]
		"h":
			var hc: Dictionary = Post.my_house().get("chapters", [{}, {}, {}, {}, {}])[clampi(int(str(b.id)), 0, 4)]
			return [Post.tr_(str(hc.get("who", ""))), Post.tr_(str(hc.get("title", "")))]
		"m": return [GameState.captain_name(), Post.tr_(str(Post.home().mine.title))]
		"w": return [L.t("PO_COURT", {"nation": GameState.nation_name(str(b.id))}), Post.tr_(str(Post.data().works[str(b.id)].title))]
	var q: Dictionary = GameState.Quests.by_id(str(b.id))
	return [L.t("PO_GUILD" if int(b.tier) == 3 else "PO_FROM", {"port": GameState.port_name(str(b.port))}), GameState.Quests.text(q, "name")]

func _refresh() -> void:
	var nar := UISkin.small()
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var box: Array = Post.st().box
	if box.is_empty(): list.add_child(_lab(L.t("PO_EMPTY"), 16, Color(1, 0.94, 0.82)))
	for b in box: list.add_child(_envelope(b, nar))
	paper.add_theme_stylebox_override("panel", _paper(int(sel.get("tier", 1)), nar))
	if sel.is_empty(): return
	var i := _info(sel)
	var top: String = L.t("PO_TIER_%d" % int(sel.tier)) + " · " + GameState.port_name(str(sel.port))
	match str(sel.k):
		"f": top = L.t("PO_UNSENT") + " · " + Post.tr_(str(Post.father_letter(str(sel.id)).sea))
		"m": top = L.t("PO_UNSENT")
		"h": top = Post.tr_(str(Post.family().name)) + " · " + Post.tr_(str(Post.my_house().get("title", ""))) + "  %d / 5" % (int(str(sel.id)) + 1)
	sheet.add_child(_lab(top, 13 if nar else 16, Color(0.55, 0.30, 0.12)))
	sheet.add_child(_wrap(str(i[1]), 20 if nar else 30, INK, true))
	match str(sel.k):
		"n": _note(nar)
		"w": _work(nar)
		"f": _father(nar)
		"h": _chapter(nar)
		"m":
			sheet.add_child(_wrap(Post.my_letter(), 15 if nar else 21, INK))
			sel.st = 2
		_: _quest(nar)
	var sign_ := _lab("— " + str(i[0]), 14 if nar else 19, Color(0.42, 0.26, 0.12), true)
	sign_.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sheet.add_child(sign_)

func _wrap(s: String, px: int, c: Color, head := false) -> Label:
	var l := _lab(s, px, c, head)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _paper(tier: int, nar: bool) -> StyleBox:
	var p := "res://assets/post/paper_%d.webp" % tier
	if str(sel.get("k", "")) == "f" and ResourceLoader.exists("res://assets/letters/paper.webp"): p = "res://assets/letters/paper.webp"   # 아버지의 편지지
	if ResourceLoader.exists(p):
		var b := StyleBoxTexture.new()
		b.texture = load(p)
		b.set_texture_margin_all(110)
		b.set_content_margin_all(26 if nar else 62)
		return b
	return UISkin.box("ui_parchment.png", 40, 22 if nar else 46, 44)

func _envelope(b: Dictionary, nar: bool) -> Control:
	var i := _info(b)
	var tier := int(b.tier)
	var bt := Button.new()
	bt.custom_minimum_size = Vector2(0, 54 if nar else 84)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var over := b == sel
	for st in ["normal", "hover", "pressed", "focus"]:
		var f := StyleBoxFlat.new()
		f.bg_color = [Color(0.86, 0.78, 0.62), Color(0.93, 0.86, 0.72), Color(0.90, 0.80, 0.62), Color(0.97, 0.91, 0.76), Color(0.90, 0.84, 0.70)][tier - 1]
		if int(b.st) >= 2: f.bg_color = f.bg_color.darkened(0.30)
		elif st == "hover" or over: f.bg_color = f.bg_color.lightened(0.12)
		f.border_color = Color(1.0, 0.80, 0.36) if over else WAX[tier - 1].darkened(0.1)
		f.set_border_width_all(3 if over or tier >= 4 else 1)
		f.set_corner_radius_all(3)
		f.shadow_color = Color(0, 0, 0, 0.45)
		f.shadow_size = 5
		bt.add_theme_stylebox_override(st, f)
	bt.pressed.connect(open.bind(b))
	bt.draw.connect(func(): _seal(bt, tier, int(b.st)))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 62 if nar else 100
	v.offset_right = -8
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt.add_child(v)
	for q in [[str(i[0]), 12 if nar else 15, Color(0.45, 0.28, 0.14), false], [str(i[1]), 14 if nar else 19, INK, true]]:
		var l := _lab(q[0], q[1], q[2], q[3])
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return bt

## 봉투 그림: 원화가 있으면 그 그림, 없으면 접힌 선과 밀랍을 그린다
func _seal(b: Button, tier: int, st: int) -> void:
	var h := b.size.y
	var r := Rect2(6, 6, h * 1.05, h - 12)
	if env_art.has(tier):
		var tx: Texture2D = env_art[tier]
		var k := minf(r.size.x / tx.get_width(), r.size.y / tx.get_height())
		var sz := tx.get_size() * k
		b.draw_texture_rect(tx, Rect2(r.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 0.55 if st >= 2 else 1.0))
	else:
		var c := WAX[tier - 1]
		b.draw_rect(r, Color(1, 1, 1, 0.20))
		b.draw_rect(r, c.darkened(0.2), false, 1.5)
		b.draw_line(r.position, r.get_center(), c.darkened(0.2), 1.5, true)
		b.draw_line(r.position + Vector2(r.size.x, 0), r.get_center(), c.darkened(0.2), 1.5, true)
		var q := r.get_center()
		var s := h * (0.08 + 0.028 * tier)
		if tier >= 4: b.draw_polygon(PackedVector2Array([q + Vector2(-s * 0.7, 0), q + Vector2(-s * 1.1, s * 2.0), q, q + Vector2(s * 1.1, s * 2.0), q + Vector2(s * 0.7, 0)]), PackedColorArray([c.darkened(0.15)]))
		if tier == 5: b.draw_circle(q + Vector2(s * 1.2, 0), s, Color(0.68, 0.12, 0.10))
		b.draw_circle(q + Vector2(1, 2), s, Color(0, 0, 0, 0.3))
		b.draw_circle(q, s, c)
		b.draw_arc(q, s * 0.66, 0, TAU, 24, c.lightened(0.25), 1.5, true)
	if st == 0: b.draw_circle(Vector2(b.size.x - 14, 14), 6, Color(0.90, 0.22, 0.12))

func _btn(s: String, on: bool, f: Callable, kind := "gold") -> Button:
	var b := UISkin.button(s, kind, Vector2(0, 52) if UISkin.small() else Vector2(0, 58))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14 if UISkin.small() else 19)
	b.disabled = not on
	b.pressed.connect(f)
	sheet.add_child(b)
	return b

func _section(key: String, nar: bool) -> void:
	sheet.add_child(HSeparator.new())
	sheet.add_child(_wrap(L.t(key), 14 if nar else 18, Color(0.55, 0.30, 0.12), true))

func _away(pid: String, nar: bool) -> void:
	_section("PO_NEXT", nar)
	sheet.add_child(_wrap(L.t("PO_AWAY", {"port": GameState.port_name(pid)}), 15 if nar else 18, INK))
	var why := Post.travel_block(sel)
	_btn(L.t("PO_GO_ROUTE", {"port": GameState.port_name(pid)}), why == "", func():
		if Post.track_mail(sel): go_route.emit(pid))
	sheet.add_child(_wrap(L.t("PO_ROUTE_HELP" if why == "" else why), 13 if nar else 16, Color(0.55, 0.30, 0.12)))

func _outcome(l: Dictionary, o: Dictionary, nar: bool) -> void:
	_section("PO_OUTCOME", nar)
	sheet.add_child(_wrap(L.t("PO_PICKED", {"choice": Post.tr_(str(o.label))}), 14 if nar else 19, INK, true))
	var outcome := _wrap(Post.tr_(str(o.result)), 15 if nar else 21, Color(0.36, 0.20, 0.06))
	sheet.add_child(outcome)
	if outcome_reveal:
		outcome_reveal = false
		# Quick fade only for a fresh reply; existing manual-story mode keeps it instant.
		if bool(L._load_settings().get("auto_talk", true)):
			outcome.modulate.a = 0.7
			create_tween().tween_property(outcome, "modulate:a", 1.0, 0.16)
	var cost := Post.reply_cost(o.need)
	sheet.add_child(_wrap(L.t("PO_SPENT", {"cost": cost}) if cost != "" else L.t("PO_SPENT_NONE"), 13 if nar else 17, INK))
	sheet.add_child(_wrap(L.t("PO_BOND_GAIN", {"n": int(l.tier)}), 13 if nar else 17, Color(0.30, 0.42, 0.14)))
	var next: Array = Post.data().letters.filter(func(x):
		return str(x.get("need", {}).get("flag", "")) == str(o.flag) and not Post.st().sent.has("n:" + str(x.id)))
	if not next.is_empty():
		sheet.add_child(_wrap(L.t("PO_FOLLOWUP"), 14 if nar else 18, INK, true))

func _letter_scene(l: Dictionary, o: Dictionary) -> Dictionary:
	# 기존 응답 글만 장면으로 펼친다. 선택·재화·친분은 choose에서 이미 한 번 처리되었다.
	return {"title": Post.tr_(str(l.title)), "chapter": GameState.port_name(str(sel.port)), "mood": "warm", "cine": "port",
		"pages": [{"who": Post.tr_(str(l.who)), "face": null, "text": Post.tr_(str(l.text))}, {"who": "", "face": null, "text": Post.tr_(str(o.result))}], "choices": [], "last": L.t("PO_BACK_MAIL")}

func _chapter(nar: bool) -> void:   # 집안 이야기 한 장: 편지 → 해 볼 일 → 맺기
	var h := Post.my_house()
	if h.is_empty(): return
	var c: Dictionary = h.chapters[clampi(int(str(sel.id)), 0, 4)]
	sheet.add_child(_wrap(Post.tr_(str(c.text)), 15 if nar else 21, INK))
	sheet.add_child(HSeparator.new())
	var q := Post.house_st()
	if int(str(sel.id)) != int(q.i) or not q.open:
		sel.st = 2
		sheet.add_child(_wrap(Post.tr_(str(c.end)), 14 if nar else 19, Color(0.36, 0.20, 0.06)))
		return
	sheet.add_child(_wrap(L.t("PO_GOALS"), 15 if nar else 20, INK, true))
	for g in Post.house_goals():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		sheet.add_child(row)
		var good := GameState.good_name(str(g.get("good", ""))) if g.has("good") else ""
		var ok: bool = int(g.n) >= int(g.m)
		var l := _lab(L.t("PO_G_" + str(g.k).to_upper(), {"good": good, "km": int(g.get("km", 0)), "m": int(g.m)}), 14 if nar else 19, Color(0.28, 0.42, 0.14) if ok else INK, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_lab("★" if ok else "%d / %d" % [int(g.n), int(g.m)], 14 if nar else 19, Color(0.70, 0.48, 0.10) if ok else Color(0.5, 0.34, 0.18), true))
		if g.has("good") and not ok:
			var have := int(GameState.cargo.get(str(g.good), 0))
			_btn(L.t("PO_G_SHARE", {"good": good, "n": have}), have > 0, func():
				Post.house_give()
				var s := get_node_or_null("/root/Sfx")
				if s: s.play("coin")
				_refresh(), "ink")
	sheet.add_child(_wrap(L.t("PO_CHAPTER_READY" if Post.house_ready() else "PO_CHAPTER_PENDING"), 13 if nar else 17, INK))
	_btn(L.t("PO_H_END"), Post.house_ready(), func():
		var spec := Post.house_close()
		if not spec.is_empty(): scene.emit(spec))

func _father(nar: bool) -> void:   # 아버지의 편지: 읽고, 고비마다 한 줄로 답한다
	var l := Post.father_letter(str(sel.id))
	var sk := "res://assets/letters/%s.webp" % str(l.id)   # 편지 머리의 옅은 수채
	if ResourceLoader.exists(sk):
		var tr := TextureRect.new()
		tr.texture = load(sk)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 80 if nar else 190)
		sheet.add_child(tr)
	if str(l.id) == "f1":
		sheet.add_child(_wrap(GameState.Saga.fill(Post.tr_(str(Post.home().found))), 13 if nar else 17, Color(0.50, 0.32, 0.16)))
		sheet.add_child(HSeparator.new())
	sheet.add_child(_wrap(Post.father_text(str(l.id)), 15 if nar else 21, INK))
	if l.replies.is_empty():
		sel.st = 2
		return
	sheet.add_child(HSeparator.new())
	var w: Dictionary = Post.father().word
	if w.has(l.id):
		sel.st = 2
		sheet.add_child(_wrap("“" + Post.tr_(str(l.replies[int(w[l.id])].word)) + "”", 15 if nar else 20, Color(0.36, 0.20, 0.06), true))
		return
	sheet.add_child(_wrap(L.t("PO_REPLY"), 13 if nar else 16, Color(0.55, 0.30, 0.12)))
	for i in l.replies.size():
		_btn(Post.tr_(str(l.replies[i].label)), true, func():
			Post.father_reply(str(l.id), i)
			var s := get_node_or_null("/root/Sfx")
			if s: s.play("paper")
			_refresh())

func _note(nar: bool) -> void:
	var l := Post.letter(str(sel.id))
	if l.is_empty(): return
	var opts := Post.options(l)
	sheet.add_child(_wrap(Post.tr_(str(l.text)), 15 if nar else 21, INK))
	if int(sel.st) == 2:
		var pick := int(sel.get("pick", -1))
		if pick >= 0 and pick < opts.size():
			_outcome(l, opts[pick], nar)
			if int(l.tier) >= 3: _btn(L.t("PO_REPLAY"), true, func(): scene.emit(_letter_scene(l, opts[pick])), "paper")
		else: sheet.add_child(_wrap(L.t("PO_DONE"), 14 if nar else 18, INK))
		return
	if int(sel.st) == 3:
		_section("PO_OUTCOME", nar)
		sheet.add_child(_wrap(L.t("PO_REFUSED"), 15 if nar else 18, Color(0.5, 0.3, 0.2)))
		return
	if str(sel.port) != GameState.port_id:
		_away(str(sel.port), nar)
		return
	_section("PO_DECIDE", nar)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var no := Post.lack(o.need)
		var cost := Post.reply_cost(o.need)
		_btn(Post.tr_(str(o.label)), no.is_empty(), func():
			if Post.choose(sel, i) != "":
				var s := get_node_or_null("/root/Sfx")
				if s: s.play("stamp" if int(l.tier) >= 3 else "paper")
				outcome_reveal = true
				if page_scroll: page_scroll.scroll_vertical = 0
				if int(l.tier) >= 3: scene.emit(_letter_scene(l, o))
				else: _refresh(), "ink" if o.get("own", false) else "gold")
		if cost != "": sheet.add_child(_wrap(L.t("PO_COST", {"cost": cost}), 13 if nar else 16, INK))
		if not no.is_empty(): sheet.add_child(_wrap(L.t(no[0], no[1]), 13 if nar else 16, Color(0.58, 0.24, 0.14)))
	_btn(L.t("PO_REFUSE"), true, func():
		Post.refuse(sel)
		_refresh(), "paper")

func _quest(nar: bool) -> void:   # 원판 의뢰: 사연을 전하고 의뢰판으로 이어 준다(조건·보상은 의뢰판이 정본)
	var q: Dictionary = GameState.Quests.by_id(str(sel.id))
	if q.is_empty(): return
	sheet.add_child(_wrap(GameState.Quests.text(q, "hook") if GameState.Quests.text(q, "hook") != "" else GameState.Quests.text(q, "summary"), 15 if nar else 20, INK))
	sheet.add_child(_wrap(L.t("Q_REWARD", {"coins": int(q.get("rewardCoins", 0)), "fame": int(q.get("rewardFame", 0))}), 14 if nar else 18, Color(0.50, 0.32, 0.08), true))
	if GameState.quests_done.has(str(q.id)):
		sel.st = 2
		sheet.add_child(_wrap(L.t("PO_DONE"), 14 if nar else 18, Color(0.30, 0.42, 0.14)))
	elif str(sel.port) != GameState.port_id: _away(str(sel.port), nar)
	else:
		_section("PO_GOALS", nar)
		sheet.add_child(_wrap(GameState.Quests.text(q, "summary"), 14 if nar else 18, INK))
		var can := GameState.quest_visible(q) == "" or GameState.quests_active.has(str(q.id))
		_btn(L.t("PO_BOARD"), can, func(): go_quests.emit(str(q.id)))
		if not can: sheet.add_child(_wrap(L.t("PO_QUEST_LOCKED"), 13 if nar else 16, INK))

func _work(nar: bool) -> void:
	var nid := str(sel.id)
	var d: Dictionary = Post.data().works[nid]
	var w := Post.work(nid)
	var pic := "res://assets/post/work_%s.webp" % nid
	if ResourceLoader.exists(pic):
		var tr := TextureRect.new()
		tr.texture = load(pic)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(0, 90 if nar else 200)
		tr.clip_contents = true
		sheet.add_child(tr)
	sheet.add_child(_wrap(Post.tr_(str(d.text)), 15 if nar else 20, INK))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	sheet.add_child(row)
	for i in d.stages.size():
		var g: Array = d.stages[i]
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var got := int(g[1]) if i < int(w.stage) else (int(w.got) if i == int(w.stage) else 0)
		v.add_child(_lab("%s · %s" % [L.t("PO_STAGE_%d" % (i + 1)), GameState.good_name(str(g[0]))], 12 if nar else 16, INK))
		var bar := ProgressBar.new()
		bar.max_value = int(g[1])
		bar.value = got
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		v.add_child(bar)
		v.add_child(_lab("%d/%d" % [got, int(g[1])], 12 if nar else 15, Color(0.45, 0.30, 0.15)))
	var need := Post.work_need(nid)
	if need.is_empty():
		sheet.add_child(_wrap(Post.tr_(str(d.done)), 15 if nar else 20, Color(0.36, 0.20, 0.06)))
		if int(w.mine) > 0: sheet.add_child(_wrap(L.t("PO_W_NAME", {"name": GameState.captain_name(), "n": int(w.mine)}), 14 if nar else 18, Color(0.50, 0.32, 0.08), true))
		sel.st = 2
		return
	sheet.add_child(_wrap(L.t("PO_W_SKILL_ON" if Post.work_skill(nid) else "PO_W_SKILL", {"f": GameState.field_name(str(d.field)), "n": Post.fields(str(d.field))}), 13 if nar else 16, Color(0.40, 0.28, 0.14)))
	if note != "": sheet.add_child(_wrap(note, 14 if nar else 18, Color(0.30, 0.42, 0.14)))
	if GameState.start_port(nid) != GameState.port_id:
		_away(GameState.start_port(nid), nar)
		return
	var have := int(GameState.cargo.get(str(need[0]), 0))
	_btn(L.t("PO_W_GIVE", {"good": GameState.good_name(str(need[0])), "n": have}), have > 0, func():
		var r := Post.work_give(nid, 99)
		if not r.is_empty(): note = L.t(r[0], r[1])
		var s := get_node_or_null("/root/Sfx")
		if s: s.play("coin")
		_refresh())
