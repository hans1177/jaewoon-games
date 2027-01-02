extends Control
## 동료 배치판(오너 2026-12-27 18:49 "동료배치 로블처럼?" · 18:53 "로블에 쓰던 자산 있을텐데"): 로블판 배 단면 원화(ui_cabin_broadside) 위에 여섯 자리. 자리도 로블판 CabinStations.cutawayPosts 그대로. 얼굴을 끌어다 놓거나, 얼굴을 누르고 자리를 누르면 앉는다.
## 규칙은 Saga.seat·strength 그대로(제자리 1.2배, 아니면 0.6배). 여기는 보여 주기만 한다.
signal closed
const Faces = preload("res://scripts/faces.gd")
const AT := {"helm": Vector2(0.685, 0.405), "mate": Vector2(0.865, 0.527), "boatswain": Vector2(0.43, 0.485), "gunner": Vector2(0.22, 0.535), "surgeon": Vector2(0.667, 0.716), "scholar": Vector2(0.435, 0.735)}
var art: Texture2D = load("res://assets/ui/cabin_broadside.webp")
var Saga = GameState.Saga
var hull := Rect2()
var r := 34.0
var sm := false
var pics := {}
var drag := ""
var from := Vector2.ZERO
var mouse := Vector2.ZERO
var chosen := ""
var t := 0.0
var pop := {}              # 방금 앉은 자리 → 남은 시간
var info: Label
var sum_: Label
var spots := {}            # 동료 → 지금 화면 자리


func _ready() -> void:
	sm = UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport_rect().size
	r = 21.0 if sm else 40.0
	var top := 62.0 if sm else 84.0   # 그림은 오른쪽에 크게, 왼쪽은 명단과 설명
	var h := minf(size.y - top - 10.0, (size.x * 0.70) * 9.0 / 16.0)
	hull = Rect2(size.x - h * 16.0 / 9.0 - 10.0, top + (size.y - top - h) * 0.5, h * 16.0 / 9.0, h)
	for id in GameState.saga.companions: pics[str(id)] = Faces.crew(str(id))
	var tl := _lab(L.t("CB_TITLE"), 20 if sm else 32, Color(1.0, 0.90, 0.64), true)
	tl.position = Vector2(16, 8)
	sum_ = _lab("", 13 if sm else 18, Color(0.96, 0.90, 0.76), false)
	sum_.position = Vector2(16, 66 if sm else 100)
	info = _lab("", 13 if sm else 18, Color(0.98, 0.93, 0.82), false)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.position = Vector2(16, 140 if sm else 210)
	info.size = Vector2(hull.position.x - 30, size.y * 0.4)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(110, 52 if sm else 54))
	x.position = Vector2(size.x - 124, 8)
	x.pressed.connect(go_back)
	add_child(x)
	var auto_b := UISkin.button(L.t("CB_AUTO"), "ink", Vector2(130 if sm else 160, 52 if sm else 54))
	auto_b.pressed.connect(_best)
	add_child(auto_b)
	auto_b.position = Vector2(size.x - 124 - (auto_b.get_combined_minimum_size().x if sm else auto_b.custom_minimum_size.x) - 8, 8)
	_refresh()


func go_back() -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	closed.emit()


func _lab(s: String, z: int, c: Color, head: bool) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", z)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	add_child(l)
	return l


func _pct(v: float) -> String: return ("+" if v >= 0.0 else "") + "%.1f%%" % (v * 100.0)


func _refresh() -> void:
	sum_.text = L.t("CB_SUM", {"a": _pct(Saga.speed_mult() - 1.0), "b": _pct(Saga.cannon_bonus()), "c": _pct(Saga.heal())})
	if chosen == "": info.text = L.t("CB_HINT")
	else:
		var c: Dictionary = Saga.comp(chosen)
		var st: String = Saga.seat_of(chosen)
		var want := str(Saga.data().seat.get(chosen, ""))
		info.text = "%s · %s  (%d%%)\n%s\n%s" % [c.name, Saga.station_name(st) if st != "" else L.t("CB_REST"), roundi(Saga.strength(chosen) * 100.0), c.summary, L.t("CB_FIT") if st == want and st != "" else L.t("CB_WANT", {"seat": Saga.station_name(want)})]
	queue_redraw()


func _seat_at(p: Vector2) -> Vector2: return hull.position + p * hull.size


## 모두 제자리로: 빈 자리·엉뚱한 사람부터 하나씩 옮긴다
func _best() -> void:
	for id in GameState.saga.companions:
		var want := str(Saga.data().seat.get(str(id), ""))
		if want == "" or Saga.seat_of(str(id)) == want: continue
		var who: Variant = GameState.saga.stations.get(want)
		if who == null or str(Saga.data().seat.get(str(who), "")) != want: _sit(str(id), want)
	Sfx.play("win", -8.0)
	_refresh()


func _sit(id: String, st: String) -> void:
	Saga.seat(id, st)
	pop[st] = 0.6
	Sfx.play("wear", -6.0)
	if str(Saga.data().seat.get(id, "")) == st: Sfx.play("coin", -10.0, 1.2)


func _hit_man(p: Vector2) -> String:
	for id in spots:
		if (spots[id] as Vector2).distance_to(p) < r * 1.25: return id
	return ""

func _hit_seat(p: Vector2) -> String:
	for st in AT:
		if _seat_at(AT[st]).distance_to(p) < r * 1.6: return st
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse = e.position
		if drag != "": queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = e.position
		if e.pressed:
			var id := _hit_man(mouse)
			if id != "":
				if chosen != "" and chosen != id and _hit_seat(mouse) != "":   # 고른 사람을 이 자리로(앉은 사람과 맞바꿈)
					_sit(chosen, _hit_seat(mouse))
					chosen = ""
				else:
					drag = id
					from = mouse
					Sfx.play("click", -8.0)
			elif chosen != "" and _hit_seat(mouse) != "":
				_sit(chosen, _hit_seat(mouse))
		elif drag != "":
			var st := _hit_seat(mouse)
			if mouse.distance_to(from) > r * 0.8:
				if st != "": _sit(drag, st)
				chosen = drag
			else: chosen = "" if chosen == drag else drag
			drag = ""
		_refresh()
	accept_event()


func _process(d: float) -> void:
	t += d
	for k in pop.keys():
		pop[k] -= d
		if pop[k] <= 0.0: pop.erase(k)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.075, 0.10, 0.97))
	draw_rect(hull.grow(4), Color("7a5a30"))
	draw_texture_rect(art, hull, false)
	draw_rect(hull.grow(4), Color("d8b36a"), false, 2.0)
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var fs := 13 if sm else 18
	var active := drag if drag != "" else chosen
	var want := str(Saga.data().seat.get(active, "")) if active != "" else ""
	for st in AT:
		var c := _seat_at(AT[st])
		var who: Variant = GameState.saga.stations.get(st)
		var good: bool = who != null and str(Saga.data().seat.get(str(who), "")) == st
		draw_circle(c, r * 1.22, Color(0.06, 0.04, 0.03, 0.72))
		draw_arc(c, r * 1.22, 0, TAU, 40, Color(1.0, 0.80, 0.34) if good else (Color(0.62, 0.55, 0.44) if who != null else Color(0.80, 0.62, 0.34, 0.6)), 3.0 if good else 2.0, true)
		if st == want: draw_arc(c, r * (1.40 + 0.10 * sin(t * 5.0)), 0, TAU, 44, Color(1.0, 0.86, 0.42, 0.95), 4.0, true)
		elif active != "" and c.distance_to(mouse) < r * 1.6: draw_arc(c, r * 1.4, 0, TAU, 44, Color(1, 1, 1, 0.5), 2.0, true)
		if pop.has(st): draw_arc(c, r * (1.3 + (0.6 - pop[st]) * 1.6), 0, TAU, 44, Color(1.0, 0.86, 0.42, pop[st] * 1.5), 4.0, true)
		_icon(st, c, 0.55 if who == null else 0.0)
		var nm: String = Saga.station_name(st)
		var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := c + Vector2(-w * 0.5, r * 1.22 + fs + 1)
		draw_string_outline(f, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.05, 0.03, 0.02, 0.95))
		draw_string(f, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.92, 0.72))
	# 사람들
	spots.clear()
	var rest: Array = []
	for id in GameState.saga.companions:
		var st: String = Saga.seat_of(str(id))
		if st != "" and AT.has(st): spots[str(id)] = _seat_at(AT[st])
		else: rest.append(str(id))
	var base := Vector2(16 + r, size.y - r - 12)
	if not rest.is_empty(): draw_string(f, base + Vector2(-r, -r * 1.35 - floorf((rest.size() - 1) / 4.0) * r * 2.3), L.t("CB_REST"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.84, 0.66))
	for i in rest.size(): spots[rest[i]] = base + Vector2((i % 4) * r * 2.3, -floorf(i / 4.0) * r * 2.3)
	for id in spots:
		if id == drag: continue
		_man(id, spots[id], str(Saga.data().seat.get(id, "")) == Saga.seat_of(id))
	if drag != "": _man(drag, mouse, true, 1.15)


func _man(id: String, c: Vector2, good: bool, k := 1.0) -> void:
	var q := r * k
	var pic: Texture2D = pics.get(id)
	if pic:
		var pts := PackedVector2Array()
		var uv := PackedVector2Array()
		var a := pic.get_size().x / pic.get_size().y
		for i in 36:
			var v := Vector2.from_angle(TAU * i / 36.0)
			pts.append(c + v * q)
			uv.append(Vector2(0.5 + v.x * 0.5, 0.5 * minf(1.0, a) + v.y * 0.5 * minf(1.0, a)))
		draw_polygon(pts, PackedColorArray([Color.WHITE if good else Color(0.74, 0.72, 0.70)]), uv, pic)
	else: draw_circle(c, q, Color(0.45, 0.32, 0.20))
	draw_arc(c, q, 0, TAU, 40, Color(1.0, 0.95, 0.7) if id == chosen else Color(0.30, 0.18, 0.08), 3.0 if id == chosen else 2.0, true)


func _icon(st: String, c: Vector2, a: float) -> void:   # 빈 자리: 하는 일을 그림으로
	if a <= 0.0: return
	var g := Color(0.92, 0.78, 0.50, a)
	var q := r * 0.62
	match st:
		"helm":
			draw_arc(c, q * 0.72, 0, TAU, 28, g, 3.0, true)
			for i in 8: draw_line(c, c + Vector2.from_angle(TAU * i / 8.0) * q, g, 2.5, true)
		"mate":
			draw_rect(Rect2(c - Vector2(q * 0.6, q * 0.75), Vector2(q * 1.2, q * 1.5)), g, false, 2.5)
			for i in 3: draw_line(c + Vector2(-q * 0.35, (i - 1) * q * 0.4), c + Vector2(q * 0.35, (i - 1) * q * 0.4), g, 2.0, true)
		"boatswain":
			draw_arc(c, q * 0.7, 0.4, TAU - 0.4, 24, g, 4.0, true)
			draw_arc(c, q * 0.35, 0.8, TAU - 0.2, 18, g, 4.0, true)
		"gunner":
			draw_line(c + Vector2(-q * 0.7, q * 0.2), c + Vector2(q * 0.7, -q * 0.25), g, q * 0.42, true)
			draw_circle(c + Vector2(-q * 0.2, q * 0.45), q * 0.28, g)
		"surgeon":
			draw_line(c - Vector2(0, q * 0.7), c + Vector2(0, q * 0.7), g, q * 0.34, true)
			draw_line(c - Vector2(q * 0.7, 0), c + Vector2(q * 0.7, 0), g, q * 0.34, true)
		"scholar":
			draw_line(c + Vector2(-q * 0.7, q * 0.55), c + Vector2(q * 0.55, -q * 0.6), g, 4.0, true)
			draw_arc(c + Vector2(0, q * 0.1), q * 0.72, PI * 0.05, PI * 0.95, 20, g, 2.5, true)
