extends "res://scripts/table_game.gd"
## 그림 짝 맞추기 화면. 규칙·상대 머리 = pairs_rules.gd. 양옆 화첩에 모은 원화가 꽂힌다.
const R = preload("res://scripts/pairs_rules.gd")
const TINT := [Color("5f7f3e"), Color("3f7f78"), Color("3f7f3c"), Color("a8562e"), Color("7a5aa8"), Color("8f6a28"), Color("96713a"), Color("85492a"), Color("3f5aa0"), Color("2f6f8f"), Color("4a7f9f"), Color("8a3f7a")]
const HAND_SZ := Vector2(156, 222.8)
const FLOOR_SZ := Vector2(126, 180)
const FOE_SCALE := 0.60
const PILE_SCALE := 0.64
var st := {}
var tiles := {}              # 카드 번호 → Control
var art := {}                # 카드 번호 → 원화 id
var slot := {}               # 바닥 카드 번호 → 자리
var waiting := ""            # hand · floor
var chosen := -1
var want: Array = []
var peek := 1
var peek_b: Button
var album: Array = [{}, {}]  # 장면 → 화첩 칸
var pile_l: Label
var pile_cards: Array[TextureRect] = []
var totals: Array[Label] = []
var stop_totals: Array[Label] = []
var seen := [{}, {}]

func _ready() -> void:
	stage()
	st = R.deal(rng)
	for k in st.kan:
		for g in [k * 2, k * 2 + 1]:
			var a := art_for(R.GROUPS[g], 4, rng)
			for i in 4: art[g * 4 + i] = str(a[i % a.size()])
	for w in 2:
		_album(w)
		_scoreboard(w)
	peek_b = UISkin.button(L.t("TB_PEEK"), "ink", Vector2(176, 50) * maxf(u, 0.72))
	peek_b.add_theme_font_size_override("font_size", int(16 * maxf(u, 0.75)))
	peek_b.position = Vector2(size.x - peek_b.custom_minimum_size.x - 12, size.y - peek_b.custom_minimum_size.y - (6 if u < 0.7 else 12))
	peek_b.pressed.connect(_peek)
	top.add_child(peek_b)
	_play.call_deferred()

# ---------- 화첩: 왼쪽 = 나, 오른쪽 = 상대 ----------
func _slot_rect(w: int, i: int) -> Rect2:
	return at(Rect2(18 if w == 0 else 1082, (183 if u < 0.7 else 172) + i * 118, 180, 110))

func _album(w: int) -> void:
	for i in 4:
		var k: int = st.kan[i]
		var r := _slot_rect(w, i)
		var p := _panel(r.size, Color(0.05, 0.05, 0.06, 0.55), Color(0.72, 0.55, 0.26, 0.55), 1)
		p.position = r.position
		add_child(p)
		var l := text(L.t("TB_KAN_" + str(R.KAN[k]).to_upper()), 15, CREAM, true)
		l.position = Vector2(8, 1) * u
		p.add_child(l)
		var n := text("", 14, Color(1.0, 0.84, 0.40), true)
		n.name = "Pts"
		n.position = Vector2(8, 1) * u
		n.size = Vector2(r.size.x - 16 * u, 20 * u)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		p.add_child(n)
		for q in 2:   # 두 분류의 빈 칸 네 개씩
			for z in 4:
				var e := _panel(Vector2(18, 24) * u, Color(TINT[k * 2 + q], 0.20 if z >= 2 else 0.42), Color(TINT[k * 2 + q].lightened(0.3), 0.6), 1)
				e.position = Vector2(8 + q * 86 + z * 20, 0) * u + Vector2(0, r.size.y - 0) - Vector2(0, 84 if u > 0.7 else 74) * u
				e.size = Vector2(19, 56 if u > 0.7 else 46) * u
				p.add_child(e)
			var t := text(L.t("FIELD_" + str(R.GROUPS[k * 2 + q]).to_upper()), 12, Color(0.92, 0.88, 0.78))
			t.position = Vector2(8 + q * 86, 86) * u
			p.add_child(t)
		album[w][k] = p
	if w == 0:   # 몇 장이면 몇 점인지 늘 보이게
		var how := text(L.t("TR_SCORE"), 15, Color(1.0, 0.90, 0.66))
		how.position = pt(Vector2(18, (183 if u < 0.7 else 172) + 4 * 118 + 2))
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.size.x = 186 * u if u > 0.7 else 158 * u
		how.add_theme_constant_override("line_spacing", -3)
		add_child(how)

## Actual rules points: threshold score first; stop value shows bonuses/multipliers separately.
func _scoreboard(w: int) -> void:
	var narrow := u < 0.7
	var r := at(Rect2(18 if w == 0 else 1082, 77 if narrow else 70, 180, 100))
	var panel := _panel(r.size, Color(0.06, 0.10, 0.13, 0.96), Color(0.84, 0.67, 0.34), 2)
	panel.position = r.position
	add_child(panel)
	var who := text(L.t("TB_MY_SCORE" if w == 0 else "TB_RIVAL_SCORE"), 18, CREAM, true)
	who.clip_text = true
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(who)
	var points := text("0", 38, Color(1.0, 0.86, 0.42), true)
	points.add_theme_font_size_override("font_size", maxi(24, int(38 * u)))
	points.clip_text = true
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(points)
	totals.append(points)
	var final := text("", 15, CREAM)
	final.clip_text = true
	final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(final)
	stop_totals.append(final)
	# The native font minimum heights, not scaled nominal y positions, determine the two rows.
	var head_h := who.get_minimum_size().y
	var row_y := head_h + 1.0
	panel.size.y = maxf(r.size.y, row_y + points.get_minimum_size().y)
	who.position = Vector2.ZERO
	who.size = Vector2(r.size.x, head_h)
	var half := r.size.x * 0.46
	points.position = Vector2(0, row_y)
	points.size = Vector2(half, panel.size.y - row_y)
	final.position = Vector2(half, row_y)
	final.size = Vector2(r.size.x - half, panel.size.y - row_y)

func _stop_fit(l: Label) -> void:
	var fs := maxi(12, int(15 * maxf(u, 0.66)))
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > l.size.x - 2.0: fs = maxi(10, int(float(fs) * (l.size.x - 2.0) / w))
	l.add_theme_font_size_override("font_size", fs)

func _score() -> void:
	for w in 2:
		totals[w].text = str(R.points(st.got[w]))
		stop_totals[w].text = L.t("TB_IF_STOP", {"n": R.final(st, w)})
		_stop_fit(stop_totals[w])
		var ks := R.kans(st.got[w])
		for k in album[w]:
			var on := ks.has(k)
			var near: bool = R.nearly(st.got[w], st.kan).has(k)
			var pl: Label = album[w][k].get_node("Pts")
			pl.text = L.t("TB_PTS", {"n": ks[k]}) if on else (L.t("TB_ONE") if near else "")
			var old: Variant = pl.get_meta("tw") if pl.has_meta("tw") else null
			if old and is_instance_valid(old): (old as Tween).kill()
			album[w][k].modulate = Color.WHITE
			if near:   # 한 장만 더! 두근두근
				var tw := create_tween().set_loops()
				tw.tween_property(album[w][k], "modulate", Color(1.55, 1.4, 1.0), 0.32).set_trans(Tween.TRANS_SINE)
				tw.tween_property(album[w][k], "modulate", Color.WHITE, 0.42).set_trans(Tween.TRANS_SINE)
				pl.set_meta("tw", tw)
			var sb: StyleBoxFlat = album[w][k].get_theme_stylebox("panel")
			sb.border_color = Color(1.0, 0.82, 0.36) if on else Color(0.72, 0.55, 0.26, 0.55)
			sb.set_border_width_all(2 if on else 1)

func _album_at(w: int, c: int) -> Vector2:   # 화첩 안의 자리(가운데 점)
	var g := R.group(c)
	var n: int = st.got[w].filter(func(x): return R.group(x) == g).find(c)
	return _slot_rect(w, st.kan.find(g / 2)).position + Vector2(8 + (g % 2) * 86 + n * 20 + 14, 54) * u

# ---------- 카드 ----------
func _tile(c: int, up: bool) -> Control:
	var g := R.group(c)
	var t := card(art[c], HAND_SZ, {"corner": L.t("FIELD_" + str(R.GROUPS[g]).to_upper()), "tint": TINT[g], "name": GameState.card_name(art[c])})
	add_child(t)
	move_child(top, -1)
	t.pressed.connect(func():
		if not t.get_meta("held", false): _click(c))
	tiles[c] = t
	show_face(t, up)
	return t

func _hand_at(i: int, n: int) -> Vector2:
	return pt(Vector2(640 + (i - (n - 1) * 0.5) * 134, 600))

func _floor_slot(c: int) -> int:
	if not slot.has(c):
		var i := 0
		while slot.values().has(i): i += 1
		slot[c] = i
	return int(slot[c])

func _floor_rows() -> int:
	return maxi(2, 1 + int(slot.values().max()) / 5) if not slot.is_empty() else 2

func _floor_scale() -> float:
	return minf(FLOOR_SZ.x / HAND_SZ.x, 315.0 / float(_floor_rows()) / HAND_SZ.y)

func _floor_at(c: int) -> Vector2:
	var s := _floor_slot(c)
	var h := 315.0 / float(_floor_rows())
	return pt(Vector2(282 + (s % 5) * 140, 155 + (float(s / 5) + 0.5) * h))

func _lay() -> void:
	# Allocate all visible floor slots before computing row size, including a rare crowded board.
	for c in st.floor: _floor_slot(c)
	var fk := _floor_scale()
	var n: int = st.hand[0].size()
	for i in n:
		var c: int = st.hand[0][i]
		var o := i - (n - 1) * 0.5
		go(tiles[c], _hand_at(i, n) - Vector2(0, (12.0 if not R.same(st.floor, c).is_empty() else 0.0) - absf(o) * absf(o) * 0.4) * u, 0.32, 1.0, o * 0.012)
	for c in st.floor: go(tiles[c], _floor_at(c), 0.32, fk)
	var m: int = st.hand[1].size()
	for i in m: go(tiles[st.hand[1][i]], pt(Vector2(640 + (i - (m - 1) * 0.5) * 92, 76)), 0.3, FOE_SCALE)
	_refresh_pile()

func _glow(l: Array) -> void:
	for c in tiles:
		if is_instance_valid(tiles[c]): glow(tiles[c], l.has(c))

func _click(c: int) -> void:
	if waiting == "": return
	if want.has(c):
		waiting = ""
		chosen = c
	else: sfx("deny", -8.0)

func _pick(from: Array, kind: String) -> int:
	want = from
	waiting = kind
	chosen = -1
	var t0 := ct
	while chosen < 0:
		if auto and ct - t0 > 0.7: chosen = R.think(st, 0, rng)[0] if kind == "hand" else from[0]
		await get_tree().process_frame
	waiting = ""
	return chosen

# ---------- 한 판 ----------
# The actual remaining deck. Four visual layers are only the top of the same pile.
const PILE := Vector2(997, 300)

func _pile_top_center() -> Vector2:
	var n := mini(4, st.pile.size())
	return pt(PILE + Vector2(maxi(0, n - 1) * 2, -maxi(0, n - 1) * 3))

func _make_pile() -> void:
	var tx: Texture2D = load(ART % ("back_%s.webp" % Album.back()))
	for i in 4:
		var d := _pic(tx, Rect2(Vector2.ZERO, HAND_SZ * PILE_SCALE * u), TextureRect.STRETCH_SCALE)
		d.position = pt(PILE + Vector2(i * 2, -i * 3)) - d.size * 0.5
		d.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(d)
		pile_cards.append(d)
	pile_l = text("", 22, CREAM, true)
	pile_l.position = pt(Vector2(935, 385))
	pile_l.size = Vector2(124, 38) * u
	pile_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(pile_l)
	_refresh_pile()

func _refresh_pile() -> void:
	if not is_instance_valid(pile_l): return
	for i in pile_cards.size(): pile_cards[i].visible = i < mini(4, st.pile.size())
	pile_l.text = L.t("TB_DRAW_STACK", {"n": st.pile.size()})

func _play() -> void:
	_make_pile()
	var turn := 0
	for w in 2:
		for c in st.hand[w]: _tile(c, false).position = pt(Vector2(640, 380)) - HAND_SZ * 0.5 * u
	for c in st.floor: _tile(c, false).position = pt(Vector2(640, 380)) - HAND_SZ * 0.5 * u
	await pause(0.3)
	sfx("paper")
	_lay()
	await pause(0.45)
	for c in st.floor + st.hand[0]:   # 차르르 뒤집힌다
		flip(tiles[c], true)
		await pause(0.05)
	_score()
	hello(L.t("TB_SH_HELLO"), Vector2(372, 154))
	await pause(0.5)
	while not over and not (st.hand[0].is_empty() and st.hand[1].is_empty()):
		if await _turn(turn): return
		turn = 1 - turn
	if not over:
		var a := R.points(st.got[0])
		var b := R.points(st.got[1])
		await _end(0 if a > b else (1 if b > a else -1))

func _turn(w: int) -> bool:
	var c: int
	var pick := -1
	if w == 0:
		_glow(st.hand[0].filter(func(x): return not R.same(st.floor, x).is_empty()))
		c = await _pick(st.hand[0], "hand")
		var m := R.same(st.floor, c)
		_glow([])
		if m.size() == 2:
			_glow(m)
			(tiles[c] as Control).position.y -= 24 * u
			pick = await _pick(m, "floor")
			_glow([])
	else:
		await pause(0.8)
		var th := R.think(st, 1, rng, float(TEMPER[temper][2]))
		c = th[0]
		pick = th[1]
	st.hand[w].erase(c)
	var hits := 1 if await _drop(w, c, pick) else 0
	if not st.pile.is_empty():
		var origin := _pile_top_center()
		var p: int = st.pile.pop_back()
		_refresh_pile()
		var t := _tile(p, false)
		t.position = origin - t.size * 0.5
		t.scale = Vector2.ONE * PILE_SCALE
		if light_motion():
			t.position = pt(Vector2(640, 330)) - t.size * 0.5
			t.scale = Vector2.ONE
			show_face(t, true)
			sfx("paper", -5.0)
		else:
			go(t, pt(Vector2(640, 330)), 0.26, 1.0)
			await pause(0.28)
			await flip(t, true)
			await pause(0.18)
		if await _drop(w, p, -1): hits += 1
	if hits == 2: _extra(w, "TB_CHAIN")   # 한 차례에 두 번 맞았다
	if hits > 0 and st.floor.is_empty(): _extra(w, "TB_SWEEP")
	_lay()
	_score()
	return await _kan(w)

func _extra(w: int, k: String) -> void:
	st.extra[w] = int(st.extra[w]) + 1
	shout(L.t(k), Vector2(640, 330 if k == "TB_CHAIN" else 400), Color(1.0, 0.84, 0.34) if w == 0 else Color(1.0, 0.50, 0.40))
	sfx("coin")

func _drop(w: int, c: int, pick: int) -> bool:   # 짝이 맞았나
	var t: Control = tiles[c]
	var m := R.same(st.floor, c)
	t.move_to_front()
	move_child(top, -1)
	if not t.get_meta("up"):
		go(t, pt(Vector2(640, 400)), 0.24, 1.0)
		await pause(0.2)
		await flip(t, true)
	if m.is_empty():
		var dest := _floor_at(c)
		go(t, dest, 0.26, _floor_scale())
		await pause(0.24)
		sfx("flop", -4.0)
		R.drop(st, w, c, pick)
		return false
	var got := R.drop(st, w, c, pick)
	# 두 원화가 가운데에서 나란히 붙는다
	var n := got.size()
	for i in n:
		var q: Control = tiles[got[i]]
		slot.erase(got[i])
		q.move_to_front()
		go(q, pt(Vector2(640 + (i - (n - 1) * 0.5) * 226, 352)), 0.26, 1.5)
	move_child(top, -1)
	await pause(0.27)
	sfx("stamp", -2.0)
	burst(pt(Vector2(640, 352)), 22, TINT[R.group(c)].lightened(0.45))
	mood("tense" if w == 0 else "smile")
	await pause(0.5)
	for x in got: go(tiles[x], _album_at(w, x), 0.34, 0.233)
	await pause(0.3)
	mood("calm")
	return true

func _kan(w: int) -> bool:
	var ks := R.kans(st.got[w])
	for k in ks:
		if int(seen[w].get(k, 0)) < int(ks[k]):
			seen[w][k] = ks[k]
			mood("tense" if w == 0 else "smile")
			var ids: Array = st.got[w].filter(func(c): return R.group(c) / 2 == k)
			ids.sort()
			await banner(ids.map(func(c): return art[c]), L.t("TB_KAN_" + str(R.KAN[k]).to_upper()), L.t("TB_PTS", {"n": ks[k]}) + "  ·  " + L.t("TB_ME" if w == 0 else "TB_FOE"), Color(1.0, 0.80, 0.34) if w == 0 else Color(0.95, 0.45, 0.35), "scene_" + str(R.KAN[k]))
	var s := R.points(st.got[w])
	if s <= int(st.last[w]) or s < R.ENOUGH: return false
	st.last[w] = s
	var on := false
	if not st.hand[w].is_empty():
		if w == 0: on = await ask(L.t("TB_MORE_Q"), L.t("TB_MORE_D", {"n": R.final(st, 0), "x": 2 + int(st.go[0])}), [L.t("TB_STOP"), L.t("TB_GO")]) == 1
		else: on = R.goes_on(st, 1, rng)
	if on:
		st.go[w] = int(st.go[w]) + 1
		_score()
		heat(minf(1.0, 0.45 * (int(st.go[0]) + int(st.go[1]))))
		say(L.t("TB_GO_ME" if w == 0 else "TB_GO_FOE"), Vector2(500, 112))
		sfx("whoosh")
		await pause(0.7)
		return false
	await _end(w)
	return true

func _end(w: int) -> void:
	over = true
	var pts := R.final(st, w) if w >= 0 else 0
	mood("smile" if w == 1 else ("tense" if w == 0 else "calm"))
	sfx("win" if w == 0 else ("lose" if w == 1 else "paper"))
	if w == 0: won.emit()
	record("pairs", 1 if w == 0 else (-1 if w == 1 else 0), pts, st.got[0].map(func(x): return art[x]))
	if w == 0: await gift()
	if auto: return
	var r := await ask(L.t(["TB_WIN", "TB_LOSE"][w]) if w >= 0 else L.t("TB_DRAW"), L.t("TB_RESULT", {"n": pts, "all": int(GameState.saga.table.pairs.get("pts", 0))}) + "\n\n" + story_end(1 if w == 0 else (-1 if w == 1 else 0)), [L.t("TB_AGAIN"), L.t("CLOSE")])
	if r == 1: closed.emit()
	else: again("table_pairs")

## 지식으로 엿보기(한 판에 한 번): 그림의 이름을 맞히면 상대 손에 든 분류를 잠깐 본다
func _peek() -> void:
	if peek <= 0 or waiting != "hand" or over: return
	peek = 0
	peek_b.disabled = true
	var pool: Array = art.values().filter(func(x): return x != "")
	var id: String = pool[rng.randi() % pool.size()]
	var names := [GameState.card_name(id)]
	while names.size() < 3:
		var o := GameState.card_name(pool[rng.randi() % pool.size()])
		if not names.has(o): names.append(o)
	var order: Array = [[0, 1, 2], [1, 0, 2], [2, 1, 0]][rng.randi() % 3]
	waiting = ""
	var i := await ask(L.t("TB_PEEK_Q"), "", order.map(func(x): return names[x]), GameState.Explore.art(id))
	waiting = "hand"
	if order[i] != 0:
		sfx("deny")
		say(L.t("TB_PEEK_NO", {"name": names[0]}), Vector2(500, 112))
		return
	sfx("win")
	for c in st.hand[1]: flip(tiles[c], true)   # 상대 손이 잠깐 뒤집혀 보인다
	say(L.t("TB_PEEK_OK"), Vector2(500, 112))
	for j in st.hand[1].size(): go(tiles[st.hand[1][j]], pt(Vector2(640 + (j - (st.hand[1].size() - 1) * 0.5) * 104, 84)), 0.25, 0.66)
	await pause(2.6)
	for c in st.hand[1]: flip(tiles[c], false)
	if waiting == "hand": _lay()
