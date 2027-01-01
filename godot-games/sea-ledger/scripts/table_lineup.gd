extends "res://scripts/table_game.gd"
## 줄 세우기 화면. 규칙·상대 머리 = lineup_rules.gd. 놓는 순간 진짜 값이 드러난다.
const R = preload("res://scripts/lineup_rules.gd")
const SZ := Vector2(154, 220)
const TINT := {"year": Color("8a5a2a"), "size": Color("4f7f3e"), "lat": Color("2f6f8f")}
const LINE_Y := 330.0
static var last_theme := ""
var st := {}
var tiles := {}              # 카드 id → Control
var picked := ""             # 고른 카드
var gap := -1
var gaps: Array = []         # 틈 단추
var turn := 0
var tip: Label
var combo := 0
var solo := false            # 이긴 뒤 계속 잇기: 한 번 틀리면 끝
const FULL := 13

func _ready() -> void:
	stage()
	var l := R.THEMES.filter(func(x): return x != last_theme)
	var theme_: String = OS.get_environment("THEME") if OS.has_environment("THEME") else l[rng.randi() % l.size()]
	last_theme = theme_
	st = R.deal(theme_, rng)
	var line := Control.new()   # 줄: 왼쪽이 작은 쪽
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		var c := Color(TINT[st.theme].lightened(0.45), 0.8)
		var a := pt(Vector2(60, LINE_Y))
		var b := pt(Vector2(1220, LINE_Y))
		var art_: String = ART % ("line_%s.png" % st.theme)
		if ResourceLoader.exists(art_): line.draw_texture_rect(UISkin.keep(art_), Rect2(a - Vector2(20, 40) * u, b - a + Vector2(40, 80) * u), false)
		else:
			line.draw_line(a, b, Color(0, 0, 0, 0.4), 12 * u)
			line.draw_line(a, b, c, 5 * u)
			for i in 30: line.draw_circle(a.lerp(b, i / 29.0), 4 * u, c)
			line.draw_colored_polygon(PackedVector2Array([b + Vector2(18, 0) * u, b + Vector2(-8, -14) * u, b + Vector2(-8, 14) * u]), c))
	add_child(line)
	for i in 2:
		var q := text(L.t("TB_L_%s_%d" % [st.theme.to_upper(), i]), 20, Color(1.0, 0.90, 0.62), true)
		add_child(q)
		q.position = pt(Vector2(76 if i == 0 else 1204, 180)) - Vector2(0 if i == 0 else q.get_combined_minimum_size().x, 0)
	var h := text(L.t("TB_L_" + st.theme.to_upper()), 30, Color(1.0, 0.92, 0.66), true)
	h.position = Vector2(0, pt(Vector2(0, 116)).y)
	h.size = Vector2(size.x, 44 * u)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(h)
	tip = text("", 18, CREAM)
	tip.position = Vector2(0, pt(Vector2(0, 462)).y)
	tip.size = Vector2(size.x, 28 * u)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tip)
	_play.call_deferred()

func _tile(id: String, up: bool) -> Control:
	var t := card(id, SZ, {"name": GameState.card_name(id), "tint": TINT[st.theme]})
	add_child(t)
	move_child(top, -1)
	show_face(t, up)
	t.pressed.connect(func():
		if not t.get_meta("held", false): _click(id))
	tiles[id] = t
	return t

func _word(id: String) -> String:   # 진짜 값
	var v := R.value(st.theme, id)
	if st.theme == "year": return L.t("TB_V_BC", {"n": -v}) if v < 0 else L.t("TB_V_YEAR", {"n": v})
	if st.theme == "size": return "%d cm" % v if v < 100 else "%s m" % str(v / 100.0)
	return L.t("TB_V_EQ") if v == 0 else L.t("TB_V_N" if v > 0 else "TB_V_S", {"n": absi(v)})

func _tag(id: String) -> void:   # 값 이름표가 카드 위에 붙는다
	var t: Control = tiles[id]
	var l := text(_word(id), 22, Color.WHITE, true)
	l.add_theme_stylebox_override("normal", plate(Color(TINT[st.theme], 0.97), Color(1, 0.92, 0.72)))
	t.add_child(l)
	l.reset_size()
	l.position = Vector2((t.size.x - l.size.x) * 0.5, -20 * u)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 0.2
	create_tween().tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _step() -> float: return minf(172.0, 1120.0 / maxi(1, st.line.size()))

func _line_x(i: float) -> float: return 640 + (i - (st.line.size() - 1) * 0.5) * _step()

func _lay() -> void:
	var k := minf(1.0, (_step() - 8.0) / SZ.x)
	for i in st.line.size(): go(tiles[st.line[i]], pt(Vector2(_line_x(i), LINE_Y)), 0.32, k)
	var n: int = st.hand[0].size()
	for i in n: go(tiles[st.hand[0][i]], pt(Vector2(640 + (i - (n - 1) * 0.5) * 176, 602 if picked != st.hand[0][i] else 572)), 0.28, 1.0, (i - (n - 1) * 0.5) * 0.02)
	var m: int = st.hand[1].size()
	for i in m: go(tiles[st.hand[1][i]], pt(Vector2(640 + (i - (m - 1) * 0.5) * 72, 54)), 0.28, 0.38)

func _click(id: String) -> void:
	if turn != 0 or over or not st.hand[0].has(id): return
	picked = id
	sfx("paper", -8.0)
	for x in st.hand[0]: glow(tiles[x], x == id)
	_lay()
	_gaps()

func _gaps() -> void:   # 끼울 틈: 이미 아는 카드면 정답이 든 두 곳만 빛난다
	for g in gaps: g.queue_free()
	gaps.clear()
	if picked == "": return
	var know: bool = GameState.discovered.has(picked) and st.line.size() >= 2
	var hot: Array = []
	if know:
		if not has_meta("h_" + picked) or int(get_meta("n_" + picked)) != st.line.size():
			set_meta("h_" + picked, R.hint(st, picked, rng))
			set_meta("n_" + picked, st.line.size())
		hot = get_meta("h_" + picked)
	tip.text = L.t("TB_L_KNOW" if know else "TB_L_PUT")
	for i in st.line.size() + 1:
		var b := Button.new()
		b.text = "▼"
		b.focus_mode = Control.FOCUS_NONE
		var on := not know or hot.has(i)
		for q in ["normal", "hover", "pressed"]:
			var s := plate(Color(1.0, 0.80, 0.34, (0.92 if q == "normal" else 1.0)) if on else Color(0.2, 0.2, 0.2, 0.6), Color(1, 0.95, 0.8))
			s.content_margin_left = 0
			s.content_margin_right = 0
			b.add_theme_stylebox_override(q, s)
		b.add_theme_color_override("font_color", Color(0.25, 0.12, 0.02))
		b.add_theme_font_size_override("font_size", int(22 * maxf(u, 0.7)))
		b.size = Vector2(minf(56.0, _step() * 0.6), 60) * u
		b.pivot_offset = b.size * 0.5
		b.position = pt(Vector2(_line_x(i - 0.5), LINE_Y)) - b.size * 0.5
		b.pressed.connect(func(): gap = i)
		add_child(b)
		gaps.append(b)
		if on:
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2.ONE * 1.12, 0.4).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_SINE)
	move_child(top, -1)

func _put(who: int, id: String, g: int) -> void:
	var t: Control = tiles[id]
	picked = ""
	_gaps()
	tip.text = ""
	glow(t, false)
	for x in st.hand[0]: glow(tiles[x], false)
	t.move_to_front()
	move_child(top, -1)
	go(t, pt(Vector2(_line_x(g - 0.5), LINE_Y - 26)), 0.34, 1.12)
	await pause(0.36)
	if not t.get_meta("up"): await flip(t, true)
	await pause(0.45)   # 숨 한 번
	_tag(id)
	var had: Array = st.hand[who].duplicate()
	if R.put(st, who, id, g):
		if who == 0:
			combo += 1
			used[id] = true
			if combo >= 2: shout(L.t("TB_COMBO", {"n": combo}), Vector2(640, 176))
			heat(minf(1.0, combo * 0.2))
		sfx("stamp")
		burst(t.position + t.size * 0.5)
		mood("tense" if who == 0 else "smile")
		_lay()
		await pause(0.8)
	else:
		if who == 0:
			combo = 0
			heat(0.0)
		sfx("deny")
		mood("smile" if who == 0 else "tense")
		var x0 := t.position.x
		var tw := create_tween()
		for q in [-14, 12, -8, 0]: tw.tween_property(t, "position:x", x0 + q * u, 0.06)
		var c := text("×", 90, Color(0.95, 0.25, 0.18), true)
		t.add_child(c)
		c.reset_size()
		c.position = (t.size - c.size) * 0.5
		await pause(1.25)   # 진짜 값을 읽을 틈
		var out := create_tween().set_parallel()
		out.tween_property(t, "position:y", size.y + 40, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		out.tween_property(t, "rotation", 0.5, 0.4)
		tiles.erase(id)
		out.chain().tween_callback(t.queue_free)
		for x in st.hand[who]:
			if not had.has(x):
				_tile(x, who == 0).position = Vector2(size.x, size.y * 0.4)
		_lay()
		await pause(0.45)
	mood("calm")

func _play() -> void:
	for w in 2:
		for id in st.hand[w]: _tile(id, false).position = Vector2(size.x, size.y * 0.4)
	_tile(st.line[0], false).position = Vector2(size.x, size.y * 0.4)
	_lay()
	sfx("paper")
	await pause(0.5)
	for id in st.hand[0] + st.line:
		flip(tiles[id], true)
		await pause(0.08)
	await pause(0.3)
	_tag(st.line[0])
	hello(L.t("TB_L_HELLO"), Vector2(190, 54))
	while true:
		if turn == 0:
			await _mine()
			if st.hand[0].is_empty(): break
			turn = 1
		else:
			await pause(0.9)
			var th := R.think(st, 1, rng, float(TEMPER[temper][2]) - 0.08)
			await _put(1, th[0], th[1])
			turn = 0
			if st.hand[1].is_empty(): break
	var win: bool = st.hand[0].is_empty()
	sfx("win" if win else "lose")
	record("lineup", 1 if win else -1, (st.hand[1].size() + 1) * maxi(1, combo), used.keys())
	if win: won.emit()
	await _show_line(L.t("TB_WIN" if win else "TB_LOSE"))
	if win and st.pile.size() > 3 and (auto or await ask(L.t("TB_L_MORE"), L.t("TB_L_MORE_D", {"n": _best()}), [L.t("TB_L_GO"), L.t("TB_STOP")]) == 0): await _solo()
	over = true
	if win: await gift()
	if auto: return
	if await ask(L.t("TB_L_LEN", {"n": st.line.size()}) if solo else L.t("TB_WIN" if win else "TB_LOSE"), L.t("TB_L_END") + "\n\n" + story_end(1 if win else -1), [L.t("TB_AGAIN"), L.t("CLOSE")]) == 1: closed.emit()
	else: again("table_lineup")

func _best() -> int: return int(GameState.saga.get("table", {}).get("line", 0))

func _show_line(title: String) -> void:
	var l: Array = [st.line[0], st.line[st.line.size() / 2], st.line[-1]]
	await banner(l, title, "  →  ".join(l.map(_word)))

func _mine() -> void:
	gap = -1
	tip.text = L.t("TB_L_PICK")
	var t0 := ct
	while gap < 0:
		if auto and ct - t0 > 1.0:
			if picked == "": _click(R.think(st, 0, rng)[0])
			elif ct - t0 > 2.0: gap = R.spot(st, picked) if rng.randf() < 0.8 else (R.spot(st, picked) + 1) % (st.line.size() + 1)
		await get_tree().process_frame
	await _put(0, picked, gap)

## 계속 잇기: 더미에서 한 장씩. 틀리는 순간 끝, 줄 길이가 기록이 된다
func _solo() -> void:
	solo = true
	turn = 0
	for x in st.hand[1]:
		create_tween().tween_property(tiles[x], "position:y", -300.0 * u, 0.3)
	st.hand[1].clear()
	while st.line.size() < FULL and not st.pile.is_empty():
		var id: String = st.pile.pop_back()
		st.hand[0] = [id]
		_tile(id, true).position = Vector2(size.x, size.y * 0.7)
		_lay()
		await pause(0.3)
		var n: int = st.line.size()
		if n >= 6: await hush(0.5)
		var keep: Array = st.pile
		st.pile = []   # 틀려도 새 카드는 없다
		await _mine()
		st.pile = keep
		if st.line.size() == n: break
	var len_: int = st.line.size()
	var rec := len_ > _best()
	if rec:
		var tb: Dictionary = GameState.saga.get("table", {})
		tb["line"] = len_
		GameState.saga["table"] = tb
		GameState.save_game()
	sfx("win" if rec else "paper")
	await _show_line(L.t("TB_L_REC" if rec else "TB_L_LEN", {"n": len_}))
