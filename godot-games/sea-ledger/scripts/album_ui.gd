extends "res://scripts/table_game.gd"
## 대륙 화첩 화면: 책장(일곱 권) → 한 권(종류별 쪽). 카드 = 원화 그대로, 자라는 단계대로 보인다.
const TINTF := {"Zoology": Color("5f7f3e"), "Botany": Color("3f7f3c"), "Mineral": Color("7a5aa8"), "Site": Color("96713a"), "Relic": Color("85492a"), "Geography": Color("3f7f78")}
const PER := 10
var land := ""
var field := ""
var page := 0
var box: Control
var cards: Array = []

func _ready() -> void:
	stage(false)
	over = true
	var h := text(L.t("AL_TITLE"), 32, Color(1.0, 0.90, 0.60), true)
	h.position = pt(Vector2(66, 44))
	add_child(h)
	_shelf()

	_party.call_deferred()

func _party() -> void:   # 새로 다 채운 쪽·권을 축하한다
	for q in Album.fresh():
		var ids: Array = []
		for f in Album.book()[q[0]]:
			if q[1] == "" or q[1] == f: ids.append_array(Album.book()[q[0]][f])
		await banner(ids.slice(0, 6), L.t("AL_DONE" if q[1] == "" else "AL_PAGE_DONE", {"land": L.t("AL_L_" + str(q[0]).to_upper()), "f": L.t("FIELD_" + str(q[1]).to_upper()) if q[1] != "" else ""}), L.t("AL_BACK_GOT") if q[1] == "" else "")
		GameState.save_game()

func _clear() -> Control:
	if box: box.queue_free()
	box = Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	move_child(top, -1)
	cards.clear()
	return box

func _mid(s: String, px: int, c: Color, at_: Rect2, on: Control, head := false) -> Label:
	var l := text(s, px, c, head)
	on.add_child(l)
	l.position = at_.position
	l.size = at_.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ---------- 책장 ----------
func _shelf() -> void:
	land = ""
	var b := _clear()
	var review := UISkin.button(load("res://scripts/asset_review.gd").title_text(), "paper", Vector2(190, 46) * maxf(u, 0.72))
	review.position = pt(Vector2(1000, 46))
	review.add_theme_font_size_override("font_size", maxi(16, int(18 * u)))
	b.add_child(review)
	review.pressed.connect(func():
		if top.get_node_or_null("AssetReview"): return
		var modal = load("res://scripts/asset_review.gd").new()
		modal.name = "AssetReview"
		top.add_child(modal)
		modal.setup(u))
	var all: Array = Album.LANDS + ["lost"]
	var sum := [0, 0]
	for i in all.size():
		var l: String = all[i]
		var lost := l == "lost"
		var n: Array = [0, 0] if lost else Album.count(l)
		sum[0] += n[0]
		sum[1] += n[1]
		var c := Button.new()
		c.flat = true
		c.focus_mode = Control.FOCUS_NONE
		for q in ["normal", "hover", "pressed", "disabled", "focus"]: c.add_theme_stylebox_override(q, StyleBoxEmpty.new())
		c.size = Vector2(150, 215) * u
		c.pivot_offset = c.size * 0.5
		var to := pt(Vector2(122 + i * 173, 330 + (10 if i % 2 else -10))) - c.size * 0.5
		c.position = to + Vector2(0, 60 * u)
		c.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(c, "position", to, 0.35).set_delay(0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(0.05 * i)
		var sh := _panel(c.size, Color(0, 0, 0, 0), Color.TRANSPARENT, 0)
		var sb: StyleBoxFlat = sh.get_theme_stylebox("panel")
		sb.shadow_color = Color(0, 0, 0, 0.6)
		sb.shadow_size = int(12 * u)
		sb.shadow_offset = Vector2(3, 7) * u
		c.add_child(sh)
		var im := _pic(load(ART % ("back_%s.webp" % l)), Rect2(Vector2.ZERO, c.size), TextureRect.STRETCH_SCALE)
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.add_child(im)
		if lost and not Album.whole(): im.modulate = Color(0.30, 0.32, 0.38)
		var k: float = float(n[0]) / maxi(1, n[1])
		var bar := Control.new()   # 채운 만큼 차오르는 금줄
		bar.position = Vector2(8, c.size.y + 10 * u)
		bar.size = Vector2(c.size.x - 16, 8 * u)
		bar.draw.connect(func():
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(0, 0, 0, 0.55))
			bar.draw_rect(Rect2(Vector2(1, 1), Vector2((bar.size.x - 2) * k, bar.size.y - 2)), Color(1.0, 0.80, 0.34)))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(bar)
		_mid(L.t("AL_L_" + l.to_upper()) if not lost or Album.whole() else "? ? ?", 21, Color(1.0, 0.92, 0.70), Rect2(-10 * u, c.size.y + 22 * u, c.size.x + 20 * u, 30 * u), c, true)
		_mid("%d / %d" % n if not lost else L.t("AL_LOST"), 17 if not lost else 14, CREAM, Rect2(-14 * u, c.size.y + 52 * u, c.size.x + 28 * u, 26 * u), c)
		c.pressed.connect(func():
			if lost:
				sfx("deny")
				return
			sfx("paper")
			_open(l))
		c.mouse_entered.connect(func(): create_tween().tween_property(c, "scale", Vector2.ONE * 1.06, 0.12))
		c.mouse_exited.connect(func(): create_tween().tween_property(c, "scale", Vector2.ONE, 0.12))
		b.add_child(c)
	_mid(L.t("AL_SUM", {"n": sum[0], "all": sum[1]}), 22, Color(1.0, 0.86, 0.5), Rect2(0, pt(Vector2(0, 118)).y, size.x, 34 * u), b, true)
	_mid(L.t("AL_HELP"), 17, CREAM, Rect2(0, pt(Vector2(0, 602)).y, size.x, 60 * u), b)

# ---------- 한 권 ----------
func _open(l: String, f := "", p := 0) -> void:
	land = l
	var bk: Dictionary = Album.book()[l]
	field = f if f != "" else str(bk.keys()[0])
	page = p
	var b := _clear()
	var cl: Color = Album.CLOTH[l]
	if felt: felt.material.set_shader_parameter("cloth_c", Vector3(cl.r, cl.g, cl.b))
	# 왼쪽: 표지와 이름, 뒷면 쓰기
	b.add_child(_pic(load(ART % ("back_%s.webp" % l)), at(Rect2(64, 106, 172, 247)), TextureRect.STRETCH_SCALE))
	var n: Array = Album.count(l)
	_mid(L.t("AL_L_" + l.to_upper()), 26, Color(1.0, 0.92, 0.70), at(Rect2(54, 362, 192, 36)), b, true)
	_mid("%d / %d" % n, 20, CREAM, at(Rect2(54, 400, 192, 28)), b)
	var full: bool = Album.st().done.has(l)
	var using: bool = str(Album.st().get("back", "")) == l
	var bb := UISkin.button(L.t("AL_BACK_ON" if using else "AL_BACK_USE"), "gold" if full else "paper", Vector2(186, 48) * maxf(u, 0.72))
	bb.add_theme_font_size_override("font_size", int(16 * maxf(u, 0.75)))
	bb.position = pt(Vector2(57, 440))
	bb.disabled = not full
	bb.pressed.connect(func():
		Album.st()["back"] = "" if using else l
		GameState.save_game()
		sfx("stamp")
		_open(land, field, page))
	b.add_child(bb)
	var bs := UISkin.button(L.t("AL_SHELF"), "ink", Vector2(186, 48) * maxf(u, 0.72))
	bs.add_theme_font_size_override("font_size", int(16 * maxf(u, 0.75)))
	bs.position = pt(Vector2(57, 500))
	bs.pressed.connect(func():
		sfx("paper")
		_shelf())
	b.add_child(bs)
	# 위: 종류 책갈피
	var i := 0
	for q in bk:
		var m: Array = Album.count(l, q)
		var t := UISkin.button("%s %d/%d" % [L.t("FIELD_" + str(q).to_upper()), m[0], m[1]], "gold" if q == field else "paper", Vector2(146, 44) * maxf(u, 0.72))
		t.add_theme_font_size_override("font_size", int(15 * maxf(u, 0.75)))
		t.position = pt(Vector2(262 + i * 152, 62)) if i < 5 else pt(Vector2(262 + i * 152, 62))
		t.pressed.connect(func():
			sfx("paper")
			_open(land, q))
		b.add_child(t)
		i += 1
	# 카드 열 장
	var ids: Array = bk[field]
	var left := ids.filter(func(x): return Album.step(x) < 2)
	var part: Array = ids.slice(page * PER, page * PER + PER)
	for j in part.size():
		var id: String = part[j]
		var s: int = Album.step(id)
		var c := card(id, Vector2(168, 240), {"name": GameState.card_name(id) if s > 0 else "?", "grow": float(mini(s, 2)), "gold": s >= 3, "tint": TINTF[field]})
		var to := pt(Vector2(352 + (j % 5) * 187, 246 + (j / 5) * 264)) - c.size * 0.5
		c.position = to + Vector2(40, 0) * u
		c.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(c, "position", to, 0.25).set_delay(0.03 * j).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(0.03 * j)
		if s < 2 and left.size() == 1: glow(c, true)   # 딱 한 장 남았다
		c.pressed.connect(func(): if not c.get_meta("held", false): _look(id))
		b.add_child(c)
		cards.append(c)
	var pages := ceili(ids.size() / float(PER))
	if pages > 1:
		for d in [-1, 1]:
			var a := UISkin.button("<" if d < 0 else ">", "paper", Vector2(48, 74) * maxf(u, 0.72))
			a.position = pt(Vector2(246 if d < 0 else 1204, 336))
			a.disabled = page + d < 0 or page + d >= pages
			a.pressed.connect(func():
				sfx("paper")
				_open(land, field, page + d))
			b.add_child(a)

# ---------- 한 장 들여다보기 ----------
func go_back() -> void:
	var review := top.get_node_or_null("AssetReview")
	if review:
		review.queue_free()
		return
	var detail := top.get_node_or_null("Detail")
	if detail: detail.queue_free()
	elif land != "": _shelf()
	else: closed.emit()

func _look(id: String) -> void:
	var s: int = Album.step(id)
	sfx("paper")
	var sh := ColorRect.new()
	sh.color = Color(0.02, 0.02, 0.04, 0.84)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.name = "Detail"
	top.add_child(sh)
	var LA = load("res://scripts/live_art.gd")
	var c: Control
	if s >= 4 and LA.has(id):
		c = LA.new()
		sh.add_child(c)
		c.setup(id, Vector2(448, 640) * u)
	else:
		c = card(id, Vector2(448, 640), {"grow": float(mini(s, 2)), "gold": s >= 3, "tint": TINTF[field]})
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.add_child(c)
	c.position = pt(Vector2(400, 360)) - c.size * 0.5
	c.scale = Vector2.ONE * 0.86
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Artwork remains the default. A model only loads after the player explicitly asks for it.
	if s >= 2:
		var mv_script = load("res://scripts/model_view.gd")
		var model_path: String = mv_script.marine_specimen_path(id)
		if model_path != "":
			var slot := [null]
			var art_processing := c.is_processing()
			var h := maxf(44.0, 48.0 * u)
			var toggle := UISkin.button("3D", "paper", Vector2(maxf(110.0, 150.0 * u), h))
			toggle.add_theme_font_size_override("font_size", maxi(16, int(20 * u)))
			toggle.position = pt(Vector2(400, 360)) + Vector2(-toggle.custom_minimum_size.x * 0.5, 320 * u - h - 8 * u)
			toggle.tooltip_text = "3D · " + GameState.card_name(id)
			sh.add_child(toggle)
			toggle.pressed.connect(func():
				if is_instance_valid(slot[0]):
					slot[0].queue_free()
					slot[0] = null
					c.show()
					c.set_process(art_processing)
					toggle.text = "3D"
					toggle.tooltip_text = "3D · " + GameState.card_name(id)
					return
				# Size matches the existing left image area; no second permanent viewport.
				var px := maxi(1, int(448 * u))
				var view = mv_script.new()
				sh.add_child(view)
				view.size = Vector2(px, px)
				view.position = pt(Vector2(400, 360)) - view.size * 0.5
				if not view.show_model(model_path, px, false, true):
					view.queue_free()
					toggle.disabled = true
					return
				slot[0] = view
				c.hide()
				c.set_process(false)
				toggle.text = "2D"
				toggle.tooltip_text = "2D · " + GameState.card_name(id)
				sh.move_child(toggle, -1))
	var v := VBoxContainer.new()
	v.position = pt(Vector2(660, 130))
	v.custom_minimum_size.x = 520 * u
	v.add_theme_constant_override("separation", int(12 * u))
	sh.add_child(v)
	v.add_child(text(GameState.card_name(id) if s > 0 else "?", 36, Color(1.0, 0.92, 0.66), true))
	v.add_child(text(L.t("FIELD_" + field.to_upper()) + "  ·  " + L.t("AL_L_" + land.to_upper()), 19, Color(0.92, 0.80, 0.55)))
	for k in 5:   # 자라는 다섯 단계
		v.add_child(text(("◆  " if s >= k else "◇  ") + L.t("AL_S%d" % k), 19, Color(1.0, 0.84, 0.40) if s == k else (CREAM if s > k else Color(0.62, 0.60, 0.56))))
	var more := text(GameState.card_desc(id) if s >= 2 else (Album.hint(id) if s == 1 else L.t("AL_NEED")), 19, CREAM)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size.x = 520 * u
	v.add_child(more)
	sh.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed: sh.queue_free())
