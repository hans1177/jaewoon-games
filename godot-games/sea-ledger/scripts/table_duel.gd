extends "res://scripts/table_game.gd"
## 두 장 승부 화면. 규칙·상대 머리 = duel_rules.gd. 스무 장이 저마다 다른 원화. 상대의 촛불에 속마음이 비친다(가끔은 거짓말).
const R = preload("res://scripts/duel_rules.gd")
const TINT := [Color("2f6f8f"), Color("4a7f9f"), Color("85492a"), Color("3f7f78"), Color("5f7f3e"), Color("7a5aa8"), Color("3f7f3c"), Color("3f5aa0"), Color("8f6a28"), Color("96713a")]
const SZ := Vector2(209, 298.6)
const STORY := ["wind", "route", "cargo", "discovery", "city", "gold"]
var HANDS := 8
const START := 20
var art := {}
var chips := [START, START]
var pot := 0
var nerve := 0.5
var chip_l: Array = []
var pot_l: Label
var round_l: Label
var bar: HBoxContainer
var on: Array = []           # 판 위의 패 그림
var pressed := ""

func _ready() -> void:
	if lesson: HANDS = 3
	stage()
	nerve = float(TEMPER[temper][1])
	for i in 2:
		var l := text("", 20, Color(1.0, 0.88, 0.55), true)
		l.add_theme_stylebox_override("normal", plate(Color(0.10, 0.06, 0.04, 0.82)))
		l.position = pt(Vector2(66, 650) if i == 0 else Vector2(200, 60))
		add_child(l)
		chip_l.append(l)
	pot_l = text("", 26, Color(1.0, 0.86, 0.45), true)
	pot_l.position = pt(Vector2(880, 336))
	add_child(pot_l)
	round_l = text("", 16, CREAM)
	round_l.position = pt(Vector2(200, 60)) + Vector2(0, 46 * maxf(u, 0.62))
	add_child(round_l)
	_build_ladder()
	bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", int(12 * u))
	top.add_child(bar)
	_play.call_deferred()

func _show() -> void:
	for i in 2: (chip_l[i] as Label).text = L.t("TB_ME" if i == 0 else "TB_FOE") + "  " + L.t("TB_CHIPS", {"n": chips[i]})
	pot_l.text = L.t("TB_POT", {"n": pot}) if pot > 0 else ""

func _strip(c: int, up: bool) -> Control:
	var n := R.num(c)
	var t := card(str(art[c]), SZ, {"corner": "%d  %s" % [n, L.t("FIELD_" + str(R.FIELDS[n - 1]).to_upper())], "corner_px": 20, "tint": TINT[n - 1], "name": GameState.card_name(str(art[c]))})
	add_child(t)
	move_child(top, -1)
	show_face(t, up)
	on.append(t)
	return t

func _deal(c: int, who: int, i: int) -> Control:
	var t := _strip(c, false)
	t.position = pt(Vector2(1180, 60))
	t.rotation = 1.2
	var to := pt(Vector2(528 + i * 224, 540) if who == 0 else Vector2(560 + i * 160, 172))
	var k := 1.0 if who == 0 else 0.7
	var tw := create_tween().set_parallel()
	tw.tween_property(t, "position", to - t.size * 0.5, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "rotation", (-0.06 + 0.12 * i) if who == 0 else 0.05 * (i * 2 - 1), 0.34)
	tw.tween_property(t, "scale", Vector2.ONE * k, 0.34)
	sfx("paper", -3.0)
	return t

## 쪼기: 카드를 아래에서 위로 밀어 천천히 연다. 원화가 먼저, 숫자는 맨 끝에 보인다. 톡 누르면 저절로 열린다
func _peel(t: Control) -> void:
	var ghost: Control = t.get_node("Face").duplicate(0)
	for q in ["Name", "Stars"]:   # 이름은 다 열릴 때까지 숨긴다
		var h := ghost.get_node_or_null(q)
		if h: h.visible = false
	ghost.visible = true
	var sz := t.size
	t.rotation = 0.0
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(ghost)
	t.add_child(clip)
	var fold := TextureRect.new()   # 말려 올라간 자락
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.45), Color(0.98, 0.92, 0.76), Color(0.72, 0.62, 0.44), Color(0, 0, 0, 0.0)])
	g.gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.45, 0.80, 0.82])
	g.fill_to = Vector2(0, 1)
	g.width = 4
	g.height = 64
	fold.texture = g
	fold.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(fold)
	var k := [0.0]
	var put := func(v: float) -> void:
		k[0] = v
		clip.position = Vector2(0, sz.y * (1.0 - v))
		clip.size = Vector2(sz.x, sz.y * v)
		ghost.position = Vector2(0, -clip.position.y)
		fold.position = Vector2(0, clip.position.y - 30 * u)
		fold.size = Vector2(sz.x, 44 * u)
		fold.visible = v > 0.01 and v < 0.99
	put.call(0.0)
	var st := {"on": false, "from": 0.0, "at": 0.0, "auto": auto}
	var pad := Control.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pad)
	move_child(top, -1)
	pad.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				st.on = true
				st.from = e.position.y
				st.at = k[0]
			else:
				if absf(e.position.y - float(st.from)) < 6.0: st.auto = true
				st.on = false
		elif e is InputEventMouseMotion and st.on:
			var v := clampf(float(st.at) + (float(st.from) - e.position.y) / (sz.y * 1.15), 0.0, 1.0)
			if int(v * 9) != int(k[0] * 9): sfx("paper", -16.0)
			put.call(v))
	var tip := text(L.t("TB_PEEL"), 20, Color(1.0, 0.90, 0.60), true)
	add_child(tip)
	tip.reset_size()
	tip.position = Vector2(t.position.x + sz.x + 22 * u, t.position.y + sz.y * 0.72)
	glow(t, true)
	var wait_ := 0.0
	while k[0] < 0.86:
		await get_tree().process_frame
		var d := get_process_delta_time()
		wait_ += d
		if st.auto: put.call(minf(1.0, k[0] + d * (0.75 if k[0] < 0.55 else 0.42)))
		elif not st.on:
			put.call(maxf(0.0, k[0] - d * 0.35))   # 손을 떼면 살며시 덮인다
			if wait_ > 9.0: st.auto = true
	tip.queue_free()
	pad.queue_free()
	var tw := create_tween()
	tw.tween_method(put, float(k[0]), 1.0, 0.10)
	await tw.finished
	glow(t, false)
	clip.queue_free()
	fold.queue_free()
	show_face(t, true)
	sfx("stamp", -4.0)
	burst(t.position + sz * 0.5, 14)
	create_tween().tween_property(t, "rotation", 0.06, 0.15)

func _pay(who: int, n: int) -> int:
	n = mini(n, chips[who])
	chips[who] -= n
	pot += n
	_show()
	for i in mini(n, 6):   # 놀이 말이 판으로 굴러간다
		var d := Control.new()
		d.size = Vector2.ONE * 36 * maxf(u, 0.72)
		d.draw.connect(_counter.bind(d, who, i))   # 1517년 주점의 셈말
		d.pivot_offset = d.size * 0.5
		d.rotation = rng.randf() * TAU
		d.position = pt(Vector2(150, 620) if who == 0 else Vector2(300, 90))
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(d)
		move_child(top, -1)
		on.append(d)
		create_tween().tween_property(d, "position", pt(Vector2(890 + rng.randf() * 130, 392 + rng.randf() * 60)), 0.30 + 0.05 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if n > 0: sfx("coin", -4.0)
	return n

## 카지노 칩 대신 그 시절 셈말(오너 2026-12-27 18:33): 유럽 구리 셈돌 · 아프리카와 인도양 조개 · 동아시아 산가지 · 그 밖 말린 콩
static func counter_kind(pid: String) -> String:
	var r: String = str(JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json")).get(pid, ""))
	return {"east_asia": "stick", "southeast_asia": "shell", "south_asia": "shell", "east_africa": "shell", "west_africa": "shell", "americas": "bean"}.get(r, "jeton")

var _kind := ""
func _counter(d: Control, who: int, i: int) -> void:
	if _kind == "": _kind = counter_kind(GameState.port_id)
	var c := d.size * 0.5
	var q := d.size.x * 0.5
	var dark := Color(0.12, 0.07, 0.03)
	match _kind:
		"stick":
			var m := Color("c9a066") if who == 0 else Color("8a5a34")
			d.draw_line(c + Vector2(-q * 1.5, 4), c + Vector2(q * 1.5, 4), Color(0, 0, 0, 0.35), q * 0.36)
			d.draw_line(c - Vector2(q * 1.5, 0), c + Vector2(q * 1.5, 0), m.darkened(0.35), q * 0.36, true)
			d.draw_line(c - Vector2(q * 1.45, q * 0.05), c + Vector2(q * 1.45, -q * 0.05), m, q * 0.22, true)
			for s in [-1.0, 1.0]: d.draw_line(c + Vector2(q * 1.18 * s, 0), c + Vector2(q * 1.45 * s, 0), Color("9c2f22") if who == 0 else Color("2b2a2c"), q * 0.34, true)
		"shell":
			var m := Color("efe3c8") if who == 0 else Color("c8a27a")
			var o := func(k: float, y: float) -> PackedVector2Array:
				var p := PackedVector2Array()
				for z in 26:
					var a := TAU * z / 26.0
					p.append(c + Vector2(cos(a) * q * 0.98 * k, sin(a) * q * (0.70 + 0.07 * cos(a)) * k + y))
				return p
			d.draw_colored_polygon(o.call(1.0, 4.0), Color(0, 0, 0, 0.32))
			d.draw_colored_polygon(o.call(1.0, 0.0), m.darkened(0.30))
			d.draw_colored_polygon(o.call(0.90, -1.0), m)
			d.draw_colored_polygon(o.call(0.55, -q * 0.10), m.lightened(0.35))
			d.draw_line(c - Vector2(q * 0.66, 0), c + Vector2(q * 0.66, 0), dark, q * 0.13, true)
			for z in 9:
				var x := (z - 4) * q * 0.15
				d.draw_line(c + Vector2(x, -q * 0.17), c + Vector2(x, q * 0.17), m.darkened(0.45), 1.2, true)
		"bean":
			var m := Color("7a3b22") if who == 0 else Color("d8c39a")
			for z in [[Vector2(-0.28, 0.0), 0.52], [Vector2(0.28, 0.0), 0.52], [Vector2(0.0, -0.10), 0.50]]: d.draw_circle(c + z[0] * q + Vector2(0, 3), z[1] * q, Color(0, 0, 0, 0.28))
			for z in [[Vector2(-0.28, 0.0), 0.52], [Vector2(0.28, 0.0), 0.52], [Vector2(0.0, -0.10), 0.50]]: d.draw_circle(c + z[0] * q, z[1] * q, m)
			d.draw_circle(c + Vector2(-0.22, -0.20) * q, q * 0.18, m.lightened(0.45))
			d.draw_line(c + Vector2(-0.12, 0.30) * q, c + Vector2(0.12, 0.30) * q, m.lightened(0.6), 2.0, true)
		_:   # 구리 셈돌: 얇고 가장자리가 고르지 않은 두드린 구리, 십자와 둥근 테
			var m := Color("b87a3e") if who == 0 else Color("7d7468")
			var e := PackedVector2Array()
			var h := PackedVector2Array()
			for z in 28:
				var k := 1.0 + 0.035 * sin(z * 2.3 + i) + 0.03 * sin(z * 5.1 + i * 2.0)
				var v := Vector2.from_angle(TAU * z / 28.0) * q * 0.92 * k
				e.append(c + v)
				h.append(c + v + Vector2(1.5, 3.5))
			d.draw_colored_polygon(h, Color(0, 0, 0, 0.35))
			d.draw_colored_polygon(e, m)
			d.draw_arc(c, q * 0.90, PI * 0.95, PI * 1.75, 20, m.lightened(0.45), 1.6, true)
			d.draw_arc(c, q * 0.70, 0, TAU, 28, m.darkened(0.42), 1.5, true)
			for z in 16: d.draw_circle(c + Vector2.from_angle(TAU * z / 16.0) * q * 0.80, 0.9, m.darkened(0.45))
			for z in 4:
				var v := Vector2.from_angle(TAU * z / 4.0 + 0.3)
				d.draw_line(c, c + v * q * 0.52, m.darkened(0.45), 2.4, true)
				d.draw_circle(c + v * q * 0.52, q * 0.10, m.darkened(0.45))

func _act(owe: int, can_raise: bool) -> String:
	for b in bar.get_children(): b.queue_free()
	pressed = ""
	var l: Array = [["call", L.t("TB_CALL" if owe > 0 else "TB_CHECK") + (" %d" % owe if owe > 0 else ""), "gold"]]
	if can_raise: l.append(["raise", L.t("TB_RAISE", {"n": 2}), "ink"])
	if owe > 0: l.append(["fold", L.t("TB_FOLD"), "paper"])
	for q in l:
		var b := UISkin.button(q[1], q[2], Vector2(168, 58) * maxf(u, 0.76))
		b.add_theme_font_size_override("font_size", int(19 * maxf(u, 0.72)))
		b.pressed.connect(func(): pressed = q[0])
		bar.add_child(b)
	bar.reset_size()
	bar.position = Vector2(size.x - (3 * 168 * maxf(u, 0.76) + 44), size.y - 58 * maxf(u, 0.76) - 16)
	while pressed == "":
		if auto: pressed = "call"
		await get_tree().process_frame
	for b in bar.get_children(): b.queue_free()
	return pressed

## 한 차례 걸기 → 접은 쪽(-1 = 없음)
func _bets(first: int, a: Array, b: Array, second: bool) -> int:
	var paid := [0, 0]
	var raises := 0
	var who := first
	var moved := 0
	var p := R.chance(b[0], b[1] if second else -1)
	mood(R.face(p, rng, nerve))
	await pause(0.35)
	while true:
		var owe: int = maxi(0, paid[1 - who] - paid[who])
		owe = mini(owe, chips[who])
		var can: bool = raises < 3 and chips[who] > owe and chips[1 - who] > 0
		var d: String
		if who == 0: d = await _act(owe, can)
		else:
			await pause(0.7 + rng.randf() * 0.7)
			d = R.think(p, owe, pot, rng, nerve)
			if d == "raise" and not can: d = "call"
			if d == "fold" and owe == 0: d = "call"
			say(L.t("TB_F_" + d.to_upper()) if owe > 0 or d == "raise" else L.t("TB_CHECK"), Vector2(200, 160))
		if d == "fold": return who
		paid[who] += _pay(who, owe + (2 if d == "raise" else 0))
		if d == "raise":
			raises += 1
			heat(minf(1.0, pot / 16.0))
		moved += 1
		if moved >= 2 and d != "raise": return -1
		if chips[who] == 0 and paid[0] == paid[1] and moved >= 2: return -1
		who = 1 - who
	return -1

func _play() -> void:
	hello(L.t("TB_ST_HELLO"), Vector2(200, 160))
	_show()
	await pause(1.2)
	for h in HANDS:
		if chips[0] <= 0 or chips[1] <= 0: break
		for x in on: x.queue_free()
		on.clear()
		pot = 0
		hand = []
		ladder.queue_redraw()
		round_l.text = L.t("TB_ROUND", {"n": h + 1, "m": HANDS})
		mood("calm")
		heat(0.0)
		for n in 10:   # 판마다 새 원화
			var l := art_for(R.FIELDS[n], 2, rng)
			for i in 2: art[n * 2 + i] = l[i % l.size()]
		_pay(0, 1)
		_pay(1, 1)
		var deck := range(20)
		for i in range(19, 0, -1):
			var j := rng.randi_range(0, i)
			var x: int = deck[i]
			deck[i] = deck[j]
			deck[j] = x
		var me := [deck[0], deck[2]]
		var he := [deck[1], deck[3]]
		var a1 := _deal(me[0], 0, 0)
		var b1 := _deal(he[0], 1, 0)
		await pause(0.4)
		await flip(a1, true)
		hand = [me[0]]
		ladder.queue_redraw()
		var out: int = await _bets(h % 2, me, he, false)
		var a2: Control
		var b2: Control
		if out < 0:
			a2 = _deal(me[1], 0, 1)
			b2 = _deal(he[1], 1, 1)
			await pause(0.4)
			await _peel(a2)
			hand = me
			ladder.queue_redraw()
			_name(R.rank(me[0], me[1]), pt(Vector2(250, 540)))
			out = await _bets(h % 2, me, he, true)
		var win := 1 - out
		for c in me: used[str(art[c])] = true
		if out < 0:
			if pot >= 8: await hush(1.0)
			await flip(b1, true, 1.4)
			await flip(b2, true, 1.8)
			var ra := R.rank(me[0], me[1])
			var rb := R.rank(he[0], he[1])
			_name(rb, pt(Vector2(900, 172)))
			win = -1 if ra.v == rb.v else (0 if ra.v > rb.v else 1)
			var top_: Dictionary = ra if win == 0 else rb
			if win >= 0 and top_.k in ["legend", "pair", "match"]:
				var cs: Array = me if win == 0 else he
				await banner(cs.map(func(c): return str(art[c])), _word(top_), L.t("TB_ME" if win == 0 else "TB_FOE"), Color(1.0, 0.80, 0.34) if win == 0 else Color(0.95, 0.45, 0.35), "combo_" + ("key" if top_.k == "legend" else (str(STORY[top_.n]) if top_.k == "match" else "pair")))
			else: await pause(1.1)
		if win < 0:
			chips[0] += pot / 2
			chips[1] += pot - pot / 2
		else: chips[win] += pot
		mood("tense" if win == 0 else ("smile" if win == 1 else "calm"))
		sfx("win" if win == 0 else ("lose" if win == 1 else "paper"), -3.0)
		pot = 0
		_show()
		await pause(1.2)
	over = true
	var w := signi(chips[0] - chips[1])
	if lesson:
		await pause(0.6)
		closed.emit()
		return
	record("duel", w, chips[0], used.keys())
	if w > 0: await gift()
	if w > 0: won.emit()
	if auto: return
	var r := await ask(L.t("TB_WIN") if w > 0 else (L.t("TB_LOSE") if w < 0 else L.t("TB_DRAW")), L.t("TB_ST_RESULT", {"n": chips[0]}), [L.t("TB_AGAIN"), L.t("CLOSE")])
	if r == 1: closed.emit()
	else: again("table_duel")

## 옆에 늘 떠 있는 족보(오너 2026-12-27 18:40): 지금 내 패의 줄이 켜지고, 첫 장만 봤을 때는 노려볼 줄이 은은하다
var ladder: Control
var hand: Array = []
func _rows() -> Array:
	var l: Array = [["3·8", "TB_K_LEGEND"], ["=", "TR_PAIR"]]
	for i in R.MATCH.size(): l.append(["%d·%d" % R.MATCH[i], "TB_C_" + str(STORY[i]).to_upper()])
	return l + [["+", "TR_LAST"], ["10", "TB_K_BUST"]]

func _lit(i: int) -> float:   # 1 = 지금 이것 · 0.4 = 될 수 있다 · 0 = 아니다
	if hand.is_empty(): return 0.0
	var a := R.num(hand[0])
	if hand.size() > 1:
		var r := R.rank(hand[0], hand[1])
		return 1.0 if i == {"legend": 0, "pair": 1, "match": 2 + int(r.n), "end": 8, "bust": 9}[r.k] else 0.0
	if i == 0: return 0.4 if a in [3, 8] else 0.0
	if i == 1: return 0.4
	return 0.4 if i < 8 and a in R.MATCH[i - 2] else 0.0

var fold := false
func _fold() -> void:
	ladder.size = Vector2(110, 60) * maxf(u, 0.7) if fold else Vector2(210, 500) * u
	ladder.position = pt(Vector2(1268, 96)) - Vector2(ladder.size.x, 0)
	ladder.queue_redraw()

func _build_ladder() -> void:
	ladder = Control.new()
	ladder.position = pt(Vector2(1058, 96))
	ladder.size = Vector2(210, 500) * u
	fold = bool(L._load_settings().get("ladder_fold", false))
	ladder.gui_input.connect(func(e: InputEvent):   # 누르면 접히고 다시 누르면 펴진다
		if e is InputEventMouseButton and e.pressed:
			fold = not fold
			L._save_settings({"ladder_fold": fold})
			_fold())
	add_child(ladder)
	_fold()
	ladder.draw.connect(func():
		if fold:
			var ff: Font = L.title_font if L.title_font else ThemeDB.fallback_font
			ladder.draw_rect(Rect2(Vector2.ZERO, ladder.size), Color(0.07, 0.045, 0.03, 0.82))
			ladder.draw_rect(Rect2(Vector2.ZERO, ladder.size), Color(0.72, 0.55, 0.26, 0.9), false, 1.5)
			var z := maxi(13, int(18 * u))
			ladder.draw_string(ff, Vector2(0, ladder.size.y * 0.5 + z * 0.36), L.t("TR_RANKS"), HORIZONTAL_ALIGNMENT_CENTER, ladder.size.x, z, Color(1.0, 0.86, 0.5))
			return
		var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
		var l := _rows()
		var rh := ladder.size.y / l.size()
		var fs := maxi(12, int(18 * u))
		ladder.draw_rect(Rect2(Vector2.ZERO, ladder.size), Color(0.07, 0.045, 0.03, 0.78))
		ladder.draw_rect(Rect2(Vector2.ZERO, ladder.size), Color(0.72, 0.55, 0.26, 0.7), false, 1.5)
		for i in l.size():
			var r := Rect2(0, i * rh, ladder.size.x, rh)
			var k := _lit(i)
			if k > 0.0: ladder.draw_rect(r.grow(-1.5), Color(0.95, 0.70, 0.22, 0.88 if k >= 1.0 else 0.20))
			if i > 0: ladder.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(0.72, 0.55, 0.26, 0.25), 1.0)
			var c := Color(0.16, 0.08, 0.02) if k >= 1.0 else Color(0.97, 0.91, 0.78, 1.0 if k > 0.0 or hand.is_empty() else 0.62)
			ladder.draw_string(f, Vector2(7 * u + 2, r.position.y + rh * 0.5 + fs * 0.36), str(l[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("8a3a10") if k >= 1.0 else Color(1.0, 0.82, 0.42))
			var x := 58 * u + 4
			ladder.draw_string(f, Vector2(x, r.position.y + rh * 0.5 + fs * 0.36), L.t(l[i][1]), HORIZONTAL_ALIGNMENT_LEFT, ladder.size.x - x - 3, fs, c))

func _word(r: Dictionary) -> String:
	if r.k == "match": return L.t("TB_C_" + str(STORY[r.n]).to_upper())
	return L.t("TB_K_" + str(r.k).to_upper(), {"n": r.n, "f": L.t("FIELD_" + str(R.FIELDS[r.n - 1]).to_upper()) if r.k == "pair" else ""})

func _name(r: Dictionary, p: Vector2) -> void:
	var l := text(_word(r), 24, Color(1.0, 0.88, 0.55), true)
	l.add_theme_stylebox_override("normal", plate(Color(0.42, 0.10, 0.07, 0.9)))
	add_child(l)
	move_child(top, -1)
	l.reset_size()
	l.position = p - l.size * 0.5
	on.append(l)
