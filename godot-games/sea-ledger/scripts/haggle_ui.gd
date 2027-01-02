extends Control
## 흥정 미니게임 — 원판 Trade.Haggle 회전판(reel) 판정식 그대로(TradeMath.reel_position·reel_grade).
## 오너 2026-12-26 "빠찡꼬는 3개 그림 맞추기": 회전판 3개를 왼쪽부터 하나씩 멈춰 주문품 3개를 판정선에 맞춘다.
## 판정은 원판 그대로 릴마다 12/8/4/0, 결과 할인 = 세 릴 중 가장 낮은 판정(셋 다 맞아야 성공).
## 연출: 원판 원화(흥정 배경·상인 표정 시트·왕관 금화·도장), 레버 당김, 회전 흔들림, 판정선 맥동, 램프,
## 릴 멈춤 번쩍임·흔들림, 금화 터짐, 큰 도장, 실패 흔들림. 디자인 다듬기는 GPT·디자인부 몫.

signal finished(pct: int)

const REELS := 3
const STAGGER := 0.45          # 릴마다 출발 간격(초)
const INK := Color(0.20, 0.12, 0.05)
const GOLD := Color(1.0, 0.82, 0.35)
const HIT := Color(0.55, 0.95, 0.55)
const MISS := Color(0.95, 0.35, 0.25)

# 한 묶음에 세 놀이가 한 번씩 나오며 경계에서도 연속 중복을 피한다.
static var bag: Array = []
static var last_mode := -1
var mode := 0
var marks := [-1.0, -1.0, -1.0]
var gid := ""
var pid := ""
var strip_ids: Array = []      # 주문품 + 이 항구 다른 상품(원판: 최대 5종)
var started_at := -1.0         # 레버 당긴 시각(초, 실제 시간)
var stops: Array = []          # 릴마다 멈춘 경과시간(-1 = 돌아가는 중)
var grades: Array = []
var done := false
var reel_boxes: Array = []
var reel_tiles: Array = []     # [릴][5] = {box, icon}
var lamps: Array = []
var payline: ColorRect
var lever: Button
var handle: Control
var merchant: TextureRect
var bubble: Label
var cabinet: Control
var fx_layer: Control
var t0 := 0.0
var sheet: Texture2D
var debug_freeze := -1.0     # 촬영용: 이 경과시간에 화면을 멈춘다


func setup(good_id: String, port_id: String) -> void:
	if bag.is_empty():
		bag = [0, 1, 2]
		bag.shuffle()
		if bag.back() == last_mode: bag.reverse()
	mode = bag.pop_back()
	last_mode = mode
	gid = good_id
	pid = port_id
	strip_ids = [gid]
	var GS = GameState
	var port: Dictionary = GS.port(pid)
	for g in port.get("produces", []) + port.get("demands", []):
		if GS.data.get("Goods", {}).has(g) and not strip_ids.has(g) and GoodIcon.texture3d(g, pid, false) != GoodIcon.texture3d(gid, pid, false):
			strip_ids.append(g)
		if strip_ids.size() >= 5:
			break
	for i in REELS:
		stops.append(-1.0)
		grades.append(0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sheet = load("res://assets/ui/haggle/merchant_sheet.png") as Texture2D
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/haggle/bg.jpg") as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.01, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var nar := size.x < 1000 or DisplayServer.window_get_size().x < 1000
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 18
	root.offset_right = -18
	root.offset_top = 14
	root.offset_bottom = -14
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	# 왼쪽: 상인(원판 표정 시트) + 말풍선
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(150 if nar else 230, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(left)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UISkin.box("ui_frame_book.png", 40, 10))
	left.add_child(frame)
	merchant = TextureRect.new()
	merchant.custom_minimum_size = Vector2(120, 120) if nar else Vector2(190, 190)
	merchant.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	merchant.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(merchant)
	_face(1, 0)
	bubble = Label.new()
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.add_theme_font_size_override("font_size", 14 if nar else 17)
	bubble.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	bubble.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	bubble.add_theme_constant_override("outline_size", 6)
	var inner: String = GameState.Tongues.mutter(pid)   # 장사 말을 알면 상인의 혼잣말이 들린다
	bubble.text = L.t("HAG_TALK_START") + ("\n" + inner if inner != "" else "")
	left.add_child(bubble)
	# 가운데: 금박 테두리 회전판 상자
	cabinet = PanelContainer.new()
	cabinet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabinet.add_theme_stylebox_override("panel", UISkin.box("ui_frame_book.png", 70, 40))
	root.add_child(cabinet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	cabinet.add_child(col)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var oi := TextureRect.new()
	oi.texture = GoodIcon.texture(gid, pid, false)
	oi.custom_minimum_size = Vector2(40, 40) if nar else Vector2(54, 54)
	oi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	oi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(oi)
	var tl := Label.new()
	tl.text = L.t("HAG_TITLE", {"good": GameState.good_name(gid)})
	tl.add_theme_font_size_override("font_size", 20 if nar else 26)
	tl.add_theme_color_override("font_color", INK)
	if L.title_font:
		tl.add_theme_font_override("font", L.title_font)
	head.add_child(tl)
	# 램프 줄
	var lamp_row := HBoxContainer.new()
	lamp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lamp_row.add_theme_constant_override("separation", 0)
	col.add_child(lamp_row)
	# 릴 창
	var win := Control.new()
	win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.custom_minimum_size = Vector2(0, 90 if nar else 180)
	col.add_child(win)
	var reels := HBoxContainer.new()
	reels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reels.add_theme_constant_override("separation", 10)
	win.add_child(reels)
	for r in REELS:
		var lamp_holder := CenterContainer.new()
		lamp_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lamp_row.add_child(lamp_holder)
		var lamp := Panel.new()
		lamp.custom_minimum_size = Vector2(18, 18)
		lamp.add_theme_stylebox_override("panel", _round(Color(0.35, 0.25, 0.12), 9))
		lamp_holder.add_child(lamp)
		lamps.append(lamp)
		var box := Panel.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.clip_contents = true
		var sb := _round(Color(0.11, 0.08, 0.06), 10)
		sb.border_color = Color(0.72, 0.52, 0.18)
		sb.set_border_width_all(3)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 6
		box.add_theme_stylebox_override("panel", sb)
		reels.add_child(box)
		reel_boxes.append(box)
		if mode != 0:
			box.draw.connect(func(): _draw_game(box, r))
			continue
		var tiles: Array = []
		for i in 5:
			var t := Panel.new()
			t.add_theme_stylebox_override("panel", _round(Color(0.93, 0.86, 0.70), 8))
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(t)
			var ic := TextureRect.new()
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ic.offset_left = 6
			ic.offset_right = -6
			ic.offset_top = 4
			ic.offset_bottom = -4
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.add_child(ic)
			tiles.append({"box": t, "icon": ic})
		reel_tiles.append(tiles)
		# 위·아래 그늘(원통 느낌)
		for top in [true, false]:
			var g := TextureRect.new()
			var grad := GradientTexture2D.new()
			var gr := Gradient.new()
			gr.set_color(0, Color(0, 0, 0, 0.75) if top else Color(0, 0, 0, 0))
			gr.set_color(1, Color(0, 0, 0, 0) if top else Color(0, 0, 0, 0.75))
			grad.gradient = gr
			grad.fill_from = Vector2(0, 0)
			grad.fill_to = Vector2(0, 1)
			g.texture = grad
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.anchor_right = 1.0
			g.anchor_top = 0.0 if top else 0.72
			g.anchor_bottom = 0.28 if top else 1.0
			box.add_child(g)
	payline = ColorRect.new()
	payline.color = GOLD
	payline.anchor_right = 1.0
	payline.anchor_top = 0.5
	payline.anchor_bottom = 0.5
	payline.offset_top = -2
	payline.offset_bottom = 2
	payline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	payline.visible = mode == 0
	win.add_child(payline)
	var hint := Label.new()
	hint.text = L.t(["HAG_HINT", "HAG_SCALE", "HAG_TARGET"][mode])
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13 if nar else 16)
	hint.add_theme_color_override("font_color", Color(0.35, 0.25, 0.12))
	col.add_child(hint)
	# 오른쪽: 레버(손잡이 + 큰 금박 버튼)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(130 if nar else 190, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 10)
	root.add_child(right)
	var mount := Control.new()
	mount.custom_minimum_size = Vector2(0, 110 if nar else 190)
	right.add_child(mount)
	var shaft := ColorRect.new()
	shaft.color = Color(0.62, 0.45, 0.16)
	shaft.anchor_left = 0.5
	shaft.anchor_right = 0.5
	shaft.anchor_top = 0.15
	shaft.anchor_bottom = 0.95
	shaft.offset_left = -5
	shaft.offset_right = 5
	mount.add_child(shaft)
	handle = Panel.new()
	handle.add_theme_stylebox_override("panel", _round(Color(0.85, 0.15, 0.10), 22))
	handle.size = Vector2(44, 44)
	handle.position = Vector2(0, 0)
	mount.add_child(handle)
	mount.resized.connect(func(): if started_at < 0: handle.position = Vector2(mount.size.x * 0.5 - 22, 4))
	lever = UISkin.button(L.t("HAG_PULL"), "gold", Vector2(150, 64))
	lever.add_theme_font_size_override("font_size", 17 if nar else 19)
	lever.pressed.connect(_on_lever)
	right.add_child(lever)
	var giveup := UISkin.button(L.t("HAG_LEAVE"), "paper", Vector2(150, 50))
	giveup.add_theme_font_size_override("font_size", 15)
	giveup.pressed.connect(func(): _finish_now())
	right.add_child(giveup)
	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	t0 = Time.get_ticks_msec() / 1000.0
	_paint_all(0.0)


func _round(c: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	return s


# 상인 표정: 원판 시트 4×3 (0행 웃음, 1행 보통, 2행 언짢음)
func _face(row: int, colx: int) -> void:
	if sheet == null:
		return
	var at := AtlasTexture.new()
	at.atlas = sheet
	var w := sheet.get_width() / 4.0
	var h := sheet.get_height() / 3.0
	at.region = Rect2(colx * w, row * h, w, h)
	merchant.texture = at


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


var late: Array = [randf() * 0.9, randf() * 0.9, randf() * 0.9]   # 릴마다 도는 때가 달라 외울 수 없다(판정식은 원판 그대로)
func _elapsed(r: int) -> float:
	if started_at < 0:
		return 0.0
	if float(stops[r]) >= 0.0:
		return float(stops[r])
	if debug_freeze >= 0.0:
		return maxf(0.0, debug_freeze - r * STAGGER)
	return maxf(0.0, _now() - started_at - r * STAGGER - float(late[r]))


func _on_lever() -> void:
	if done:
		return
	if started_at < 0:
		started_at = _now()
		bubble.text = L.t("HAG_TALK_SPIN")
		_face(1, 2)
		_pull_anim()
		Sfx.play("lever")
		return
	var r := stops.find(-1.0)
	if r < 0:
		return
	var e := _elapsed(r)
	if e < TradeMath.REEL_INPUT_START:
		Sfx.play("deny", -4.0)
		_shake(reel_boxes[r], 4.0)
		bubble.text = L.t("HAG_TOO_EARLY")
		return
	_stop_reel(r, e)


func _pull_anim() -> void:
	var tw := create_tween()
	var p0 := handle.position
	tw.tween_property(handle, "position", p0 + Vector2(0, 70), 0.14).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(handle, "position", p0, 0.32).set_trans(Tween.TRANS_BACK)
	_shake(cabinet, 5.0)


func _stop_reel(r: int, e: float) -> void:
	stops[r] = minf(e, TradeMath.REEL_DURATION)
	grades[r] = TradeMath.reel_grade(e)
	var hit: bool = int(grades[r]) > 0
	(lamps[r] as Panel).add_theme_stylebox_override("panel", _round(HIT if hit else MISS, 9))
	_flash(reel_boxes[r], HIT if hit else MISS)
	Sfx.play("reel_hit" if hit else "reel_miss", 0.0, 1.0 + 0.06 * r)
	_shake(reel_boxes[r], 3.0 if hit else 7.0)
	if hit:
		_coins(reel_boxes[r], 5 if int(grades[r]) >= 12 else 3)
	_pop_text(reel_boxes[r], (L.t("HAG_GRADE", {"n": grades[r]}) if hit else L.t("HAG_MISS")), HIT if hit else MISS)
	if stops.find(-1.0) < 0:
		_settle()


func _settle() -> void:
	done = true
	var pct: int = grades.min()
	lever.disabled = true
	lever.text = L.t("HAG_DONE")
	var won := pct > 0
	_face(0 if won else 2, 1 if won else 0)
	bubble.text = L.t("HAG_TALK_WIN", {"n": pct}) if won else L.t("HAG_TALK_LOSE")
	payline.color = HIT if won else MISS
	Sfx.play("win" if won else "lose")
	if won:
		_coins(cabinet, 14 if pct >= 12 else 8)
	else:
		_shake(cabinet, 9.0)
	_stamp(pct)
	get_tree().create_timer(2.2).timeout.connect(func(): _result(pct))


func _finish_now() -> void:
	# 중간에 그만두면 정가(원판도 판정 전 종료 = 할인 0)
	var pct: int = int(grades.min()) if done else 0
	done = true
	finished.emit(pct)
	queue_free()


## 촬영용: "spin" = 레버 당기고 1.2초 / "win" = 세 릴 모두 판정선(12) / "lose" = 하나 빗나감
func debug_state(kind: String) -> void:
	await get_tree().create_timer(0.3).timeout  # 배치가 끝난 뒤(효과 위치 계산)
	if kind == "spin":
		started_at = _now() - 1.1
		debug_freeze = 1.1
		_face(1, 2)
		bubble.text = L.t("HAG_TALK_SPIN")
	elif kind == "win" or kind == "lose":
		started_at = _now() - 10.0
		_stop_reel(0, 3.0)
		_stop_reel(1, 3.0)
		_stop_reel(2, 3.0 if kind == "win" else 2.5)


func _result(pct: int) -> void:
	var GS = GameState
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.add_child(dim)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UISkin.box("ui_frame_book.png", 70, 26))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -230
	card.offset_right = 230
	card.offset_top = -130
	card.offset_bottom = 130
	fx_layer.add_child(card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var h := Label.new()
	h.text = L.t("HAG_RES_WIN", {"good": GS.good_name(gid), "n": pct}) if pct > 0 else L.t("HAG_RES_LOSE")
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", INK)
	if L.title_font:
		h.add_theme_font_override("font", L.title_font)
	v.add_child(h)
	if pct > 0:
		var bp: int = GS.buy_price(pid, gid)
		var after := maxi(1, int(floor(bp * (1.0 - pct / 100.0))))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var coin := TextureRect.new()
		coin.texture = load("res://assets/ui/haggle/coin_color.png") as Texture2D
		coin.custom_minimum_size = Vector2(40, 40)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(coin)
		var pl := Label.new()
		pl.text = L.t("HAG_RES_PRICE", {"a": bp, "b": after})
		pl.add_theme_font_size_override("font_size", 22)
		pl.add_theme_color_override("font_color", Color(0.18, 0.45, 0.18))
		row.add_child(pl)
	var back := UISkin.button(L.t("HAG_BACK"), "gold", Vector2(240, 60))
	back.pressed.connect(func():
		finished.emit(pct)
		queue_free())
	v.add_child(back)
	card.pivot_offset = Vector2(230, 130)
	card.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _process(_d: float) -> void:
	if started_at >= 0 and not done and debug_freeze < 0.0:
		for r in REELS:
			if float(stops[r]) < 0.0 and _elapsed(r) >= TradeMath.REEL_DURATION:
				_stop_reel(r, TradeMath.REEL_DURATION + 0.001)
		var cur := stops.find(-1.0)
		if cur >= 0:
			var ready := _elapsed(cur) >= TradeMath.REEL_INPUT_START
			lever.text = L.t("HAG_STOP", {"i": cur + 1, "n": REELS}) if ready else L.t("HAG_SPINNING")
			(lamps[cur] as Panel).add_theme_stylebox_override("panel", _round(Color(0.55, 0.95, 0.6) if ready and int(_now() * 6) % 2 == 0 else Color(0.35, 0.25, 0.12), 9))
	# 판정선 맥동
	var pulse := 0.5 + 0.5 * sin(_now() * 7.0)
	if not done:
		payline.color = GOLD.lerp(Color(1, 1, 0.8), pulse * 0.6)
	_paint_all(0.0)


# 저울은 수평, 과녁은 중앙 고리가 기준이다. 할인은 같은 원판 판정식을 쓴다.
func _draw_game(box: Control, r: int) -> void:
	var c := box.size * 0.5
	var radius := minf(c.x, c.y) * 0.82
	var off := clampf(float(marks[r]) / 1.6, -1.0, 1.0)
	var ink := HIT if absf(float(marks[r])) <= 0.78 else GOLD
	if mode == 1:
		box.draw_line(c - Vector2(radius, 0), c + Vector2(radius, 0), HIT, 3)
		box.draw_line(c, c + Vector2(0, radius), GOLD, 4)
		var arm := Vector2(radius * 0.82, 0).rotated(off * 0.94)
		box.draw_line(c - arm, c + arm, ink, 5)
		for side in [-1, 1]:
			var end: Vector2 = c + arm * side
			box.draw_circle(end, radius * 0.13, ink)
	else:
		for s in [1.0, 0.78 / 1.6, 0.47 / 1.6, 0.23 / 1.6]:
			box.draw_arc(c, radius * float(s), 0, TAU, 48, GOLD if s == 1.0 else HIT, 2)
		box.draw_circle(c + Vector2(off * radius, 0), 5, Color.WHITE)

func _paint_all(_x: float) -> void:
	for r in REELS:
		var box: Control = reel_boxes[r]
		var e := _elapsed(r)
		var pos := TradeMath.reel_position(e)
		if mode != 0:
			marks[r] = pos - 24.0
			box.queue_redraw()
			continue
		var spinning := started_at >= 0 and float(stops[r]) < 0.0
		var th := box.size.y * 0.32
		for i in 5:
			var t: Dictionary = reel_tiles[r][i]
			var base := int(floor(pos))
			var index := base + i - 2
			var id := ""
			if index == 24 or index == 0:
				id = gid
			elif strip_ids.size() > 1:
				id = str(strip_ids[1 + posmod(index + r * 2, strip_ids.size() - 1)])
			var tb: Panel = t.box
			tb.size = Vector2(box.size.x * 0.84, th * 0.92)
			tb.position = Vector2(box.size.x * 0.08, box.size.y * 0.5 + (index - pos) * th - tb.size.y * 0.5)
			var tex := GoodIcon.texture3d(id, pid, false) if id != "" else null
			if (t.icon as TextureRect).texture != tex:
				(t.icon as TextureRect).texture = tex
			# 빠를수록 흐릿하고 길쭉하게(회전 잔상)
			var speed := 0.0
			if spinning:
				speed = absf(TradeMath.reel_position(e + 0.05) - pos) / 0.05
			(t.icon as TextureRect).modulate = Color(1, 1, 1, clampf(1.0 - speed / 40.0, 0.35, 1.0))
			(t.icon as TextureRect).scale = Vector2(1.0, 1.0 + minf(speed / 60.0, 0.35))
			(t.icon as TextureRect).pivot_offset = tb.size * 0.5


# ---------- 효과 ----------
func _shake(n: Control, amp: float) -> void:
	var p0 := n.position
	var tw := create_tween()
	for k in 6:
		tw.tween_property(n, "position", p0 + Vector2(randf_range(-amp, amp), randf_range(-amp, amp)), 0.03)
	tw.tween_property(n, "position", p0, 0.04)


func _flash(n: Control, c: Color) -> void:
	var f := ColorRect.new()
	f.color = Color(c.r, c.g, c.b, 0.55)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.45)
	tw.tween_callback(f.queue_free)


func _coins(from: Control, count: int) -> void:
	var tex := load("res://assets/ui/haggle/coin_color.png") as Texture2D
	var c0 := from.global_position + from.size * 0.5 - global_position
	for k in count:
		var s := TextureRect.new()
		s.texture = tex
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.size = Vector2(34, 34)
		s.pivot_offset = Vector2(17, 17)
		s.position = c0 - Vector2(17, 17)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_layer.add_child(s)
		var ang := randf_range(-PI * 0.95, -PI * 0.05)
		var dist := randf_range(90, 220)
		var target := s.position + Vector2(cos(ang), sin(ang)) * dist
		var tw := create_tween().set_parallel(true)
		tw.tween_property(s, "position", target, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "rotation", randf_range(-6.0, 6.0), 0.9)
		tw.tween_property(s, "position:y", target.y + 260, 0.6).set_delay(0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(s, "modulate:a", 0.0, 0.35).set_delay(0.85)
		tw.chain().tween_callback(s.queue_free)


func _pop_text(over: Control, text: String, c: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 8)
	l.position = over.global_position - global_position + Vector2(over.size.x * 0.5 - 50, over.size.y * 0.25)
	fx_layer.add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 50, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _stamp(pct: int) -> void:
	var st := TextureRect.new()
	st.texture = load("res://assets/ui/haggle/coin_stamp.png") as Texture2D
	st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	st.size = Vector2(180, 180)
	st.pivot_offset = Vector2(90, 90)
	st.position = cabinet.global_position - global_position + cabinet.size * 0.5 - Vector2(90, 90)
	st.modulate = Color(1, 1, 1, 1) if pct > 0 else Color(0.75, 0.55, 0.5, 1)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(st)
	var lab := Label.new()
	lab.text = ("-%d%%" % pct) if pct > 0 else L.t("HAG_FULL_PRICE")
	lab.add_theme_font_size_override("font_size", 34)
	lab.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	lab.add_theme_color_override("font_outline_color", Color(0.35, 0.1, 0.02))
	lab.add_theme_constant_override("outline_size", 10)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.add_child(lab)
	st.scale = Vector2(2.4, 2.4)
	st.rotation = -0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(st, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(st, "rotation", -0.12, 0.28)
