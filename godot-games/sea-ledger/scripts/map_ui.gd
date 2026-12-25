extends Control
## S3 세계 지도·항해(Claude·GPT 설계안 보드 8057270319). 양피지 위 정거원통 지도, Natural Earth 110m 육지(퍼블릭 도메인).
## 아는 해역만 보이고 나머지는 안개. 항구를 누르면 거리·예상 일수·보급·마지막 시세(보장 아님)를 보여 주고 출항한다.
## 항해는 하루씩 지도 위를 움직이며, 사건은 로블록스판 Voyage 규칙으로 한 번 판정해 장부에 적는다.

signal arrived(port_id: String)
signal closed

var land: Array = []
var view_center := Vector2(5.0, 30.0)   # 경도, 위도
var view_span := 90.0                   # 화면 가로에 들어가는 경도 폭
var selected := ""
var info: Label
var sail_btn: Button
var close_btn: Button
var log_label: Label
var fog: ColorRect
var voyage := {}                         # 항해 중 상태
var dragging := false
var drag_from := Vector2.ZERO
var rng := RandomNumberGenerator.new()

const SEA := Color(0.80, 0.83, 0.77)
const LAND := Color(0.70, 0.58, 0.39)
const COAST := Color(0.36, 0.25, 0.14)
const INK := Color(0.20, 0.12, 0.05)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var f := FileAccess.open("res://data/land.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			land = d.get("polys", [])
	fog = ColorRect.new()
	fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/map_fog.gdshader")
	fog.material = sm
	add_child(fog)
	var panel := PanelContainer.new()
	var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
	panel.anchor_left = 0.52 if narrow else 0.68
	panel.anchor_right = 0.99
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_top = 90
	panel.offset_bottom = 90
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_parchment.png", 40, 34))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(200, 0)
	info.add_theme_font_size_override("font_size", 18)
	info.add_theme_color_override("font_color", INK)
	col.add_child(info)
	sail_btn = UISkin.button("", "gold", Vector2(200, 64))
	sail_btn.pressed.connect(_start_voyage)
	col.add_child(sail_btn)
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.add_theme_font_size_override("font_size", 16)
	log_label.add_theme_color_override("font_color", Color(0.45, 0.18, 0.08))
	col.add_child(log_label)
	close_btn = UISkin.button("", "paper", Vector2(130, 64))
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.offset_left = -150
	close_btn.offset_right = -16
	close_btn.offset_top = 14
	close_btn.offset_bottom = 78
	close_btn.pressed.connect(func(): if voyage.is_empty(): closed.emit())
	add_child(close_btn)
	L.changed.connect(_refresh_text)
	rng.seed = int(Time.get_unix_time_from_system())

func open_map() -> void:
	var p := GameState.port(GameState.port_id)
	view_center = Vector2(float(p.get("lon", 0)) + 8.0, float(p.get("lat", 30)) - 6.0)
	var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
	view_span = 75.0 if narrow else 90.0
	selected = ""
	log_label.text = ""
	_refresh_text()
	queue_redraw()

# ---------- 좌표 ----------
func _scale() -> float:
	return size.x / view_span

func ll_to_px(lon: float, lat: float) -> Vector2:
	var s := _scale()
	return size * 0.5 + Vector2((lon - view_center.x) * s, -(lat - view_center.y) * s)

func px_to_ll(p: Vector2) -> Vector2:
	var s := _scale()
	var d := (p - size * 0.5) / s
	return Vector2(view_center.x + d.x, view_center.y - d.y)

# ---------- 그리기 ----------
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	# 경위선 15°
	for lon in range(-180, 181, 15):
		var a := ll_to_px(lon, 85)
		var b := ll_to_px(lon, -85)
		draw_line(a, b, Color(0.55, 0.45, 0.30, 0.18), 1.0)
	for lat in range(-75, 76, 15):
		draw_line(ll_to_px(-180, lat), ll_to_px(180, lat), Color(0.55, 0.45, 0.30, 0.18), 1.0)
	for poly in land:
		var pts := PackedVector2Array()
		for q in poly:
			pts.append(ll_to_px(float(q[0]), float(q[1])))
		if pts.size() >= 3:
			var cols := PackedColorArray([LAND])
			if Geometry2D.triangulate_polygon(pts).size() > 0:
				draw_polygon(pts, cols)
			pts.append(pts[0])
			draw_polyline(pts, COAST, 1.5, true)
	var font := ThemeDB.fallback_font if L.body_font == null else L.body_font
	for pid in GameState.data.get("Ports", {}):
		var k: String = GameState.knowledge(pid)
		if k == "unknown":
			continue
		var p := GameState.port(pid)
		var at := ll_to_px(float(p.lat), float(p.lon)) if false else ll_to_px(float(p.lon), float(p.lat))
		if at.x < -20 or at.y < -20 or at.x > size.x + 20 or at.y > size.y + 20:
			continue
		var c := Color(0.62, 0.12, 0.08) if pid == GameState.port_id else (INK if k == "visited" else Color(0.35, 0.26, 0.16, 0.7 if k == "known" else 0.35))
		var r := 7.0 if pid == selected else (5.0 if k != "rumored" else 3.5)
		draw_circle(at, r, c)
		if pid == selected:
			draw_arc(at, 13, 0, TAU, 32, Color(0.78, 0.55, 0.12), 3.0)
		if k == "visited" or pid == selected or view_span < 50:
			draw_string(font, at + Vector2(9, -6), GameState.port_name(pid), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
	# 항로 예정선·항해 중인 배
	if selected != "" and voyage.is_empty():
		var a := _port_px(GameState.port_id)
		var b := _port_px(selected)
		_dash(a, b, Color(0.62, 0.12, 0.08, 0.8))
	if not voyage.is_empty():
		var a := _port_px(voyage.from)
		var b := _port_px(voyage.to)
		_dash(a, b, Color(0.62, 0.12, 0.08, 0.6))
		var t: float = float(voyage.day_f) / float(voyage.days)
		var at := a.lerp(b, clampf(t, 0.0, 1.0))
		draw_circle(at, 9, Color(0.95, 0.90, 0.75))
		draw_circle(at, 6, Color(0.62, 0.12, 0.08))
	_update_fog()

func _port_px(pid: String) -> Vector2:
	var p := GameState.port(pid)
	return ll_to_px(float(p.get("lon", 0)), float(p.get("lat", 0)))

func _dash(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(a.distance_to(b) / 12.0)
	for i in n:
		if i % 2 == 0:
			draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), c, 3.0)

# 안개: 아는 항구·들른 항구 주변만 맑게(셰이더에 최대 96점).
func _update_fog() -> void:
	var pts := PackedVector3Array()
	for pid in GameState.data.get("Ports", {}):
		var k: String = GameState.knowledge(pid)
		if k == "unknown":
			continue
		var at := _port_px(pid)
		var radius := _scale() * (9.0 if k == "visited" else (6.0 if k == "known" else 3.0))
		pts.append(Vector3(at.x / max(size.x, 1.0), at.y / max(size.y, 1.0), radius / max(size.x, 1.0)))
		if pts.size() >= 96:
			break
	var arr: Array = []
	for i in 96:
		arr.append(pts[i] if i < pts.size() else Vector3(-5, -5, 0))
	var sm := fog.material as ShaderMaterial
	sm.set_shader_parameter("reveal", arr)
	sm.set_shader_parameter("aspect", size.y / max(size.x, 1.0))

# ---------- 입력: 끌어서 이동, 휠·두 손가락으로 확대, 눌러서 항구 선택 ----------
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			view_span = clampf(view_span * 0.85, 12.0, 360.0); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			view_span = clampf(view_span / 0.85, 12.0, 360.0); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				dragging = true
				drag_from = e.position
			else:
				if dragging and e.position.distance_to(drag_from) < 8.0:
					_pick(e.position)
				dragging = false
	elif event is InputEventMouseMotion and dragging:
		var m := event as InputEventMouseMotion
		view_center -= Vector2(m.relative.x, -m.relative.y) / _scale()
		queue_redraw()
	elif event is InputEventMagnifyGesture:
		view_span = clampf(view_span / (event as InputEventMagnifyGesture).factor, 12.0, 360.0); queue_redraw()

func _pick(at: Vector2) -> void:
	if not voyage.is_empty():
		return
	var best := ""
	var bd := 28.0
	for pid in GameState.data.get("Ports", {}):
		if GameState.knowledge(pid) == "unknown" or pid == GameState.port_id:
			continue
		var d := _port_px(pid).distance_to(at)
		if d < bd:
			bd = d
			best = pid
	selected = best
	_refresh_text()
	queue_redraw()

func _plan_to(pid: String) -> Dictionary:
	var a := GameState.port(GameState.port_id)
	var b := GameState.port(pid)
	var dist := Voyage.distance_km(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var w := Voyage.weather(GameState.day, GameState.port_id)
	var band := Voyage.route_wind_mult(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var p := Voyage.plan(float(GameState.ship_def().get("speed", 7)), GameState.crew, dist, float(w.wind) * band)
	p["weather"] = w
	p["band"] = band
	return p

func _refresh_text() -> void:
	close_btn.text = L.t("CLOSE")
	if selected == "":
		info.text = L.t("MAP_HINT", {"port": GameState.port_name(GameState.port_id), "sup": GameState.supplies, "hull": GameState.hull})
		sail_btn.visible = false
		return
	var p := _plan_to(selected)
	var lines := [L.t("MAP_DEST", {"port": GameState.port_name(selected)}),
		L.t("MAP_PLAN", {"km": int(p.distance), "days": p.days, "sup": p.supplies, "have": GameState.supplies}),
		L.t("MAP_WEATHER", {"w": L.t("W_" + str(p.weather.id).to_upper()), "band": ("+" if p.band >= 1.0 else "") + str(int(round((p.band - 1.0) * 100))) + "%"})]
	var seen: Dictionary = GameState.price_seen.get(selected, {})
	if seen.is_empty():
		lines.append(L.t("MAP_NO_PRICES"))
	else:
		lines.append(L.t("MAP_PRICES_SEEN", {"day": int(seen.day) + 1}))
		var n := 0
		for gid in seen.goods:
			if GameState.cargo.has(gid) and n < 4:
				var pr: Array = seen.goods[gid]
				lines.append("· " + GameState.good_name(gid) + "  " + L.t("SELL") + " " + str(pr[1]))
				n += 1
	info.text = "\n".join(lines)
	sail_btn.visible = true
	sail_btn.disabled = GameState.supplies < int(p.supplies)
	sail_btn.text = L.t("MAP_SAIL") if not sail_btn.disabled else L.t("MAP_NEED_SUP")

func _start_voyage() -> void:
	if selected == "" or not voyage.is_empty():
		return
	var p := _plan_to(selected)
	if GameState.supplies < int(p.supplies):
		return
	var ev := Voyage.roll_event(rng, int(p.days), str(p.weather.id))
	voyage = {"from": GameState.port_id, "to": selected, "days": int(p.days), "day_f": 0.0, "event": ev,
		"event_day": rng.randi_range(1, max(1, int(p.days))), "applied": false, "supplies": int(p.supplies)}
	log_label.text = ""
	sail_btn.visible = false

func _process(delta: float) -> void:
	if voyage.is_empty() or not visible:
		return
	# 하루 = 0.6초로 진행
	var before := int(voyage.day_f)
	voyage.day_f = float(voyage.day_f) + delta / 0.6
	var now := int(voyage.day_f)
	if now > before:
		GameState.day += 1
		if not voyage.applied and now >= int(voyage.event_day):
			voyage.applied = true
			_apply_event(voyage.event)
	if float(voyage.day_f) >= float(voyage.days):
		_arrive()
	queue_redraw()

func _apply_event(ev: Dictionary) -> void:
	var k := str(ev.kind)
	var a := float(ev.amount)
	var GS = GameState
	match k:
		"storm", "reef":
			GS.hull = max(1, GS.hull - int(round(GS.hull * a)))
		"drift", "merchant", "island":
			GS.coins += int(a)
		"fever":
			GS.crew = max(1, GS.crew - int(a))
		"rescue":
			GS.crew += int(a)
		"school":
			GS.supplies += int(a)
		"tailwind", "current":
			voyage.days = max(1, int(voyage.days) - 1)
		"fog":
			voyage.days = int(voyage.days) + 1
	if k != "none":
		var amt := str(int(a)) if a >= 1.0 else str(int(round(a * 100))) + "%"
		log_label.text = L.t("EV_" + k.to_upper(), {"n": amt})
		GS.ledger.append({"d": GS.day, "port": voyage.to, "event": k, "amount": a})

func _arrive() -> void:
	var to: String = voyage.to
	GameState.supplies = max(0, GameState.supplies - int(voyage.supplies))
	for k in GameState.stock.keys():
		GameState.stock[k] = TradeMath.recover(float(GameState.stock[k]), float(voyage.days))
	GameState.port_id = to
	GameState.mark_visit(to)
	voyage = {}
	selected = ""
	arrived.emit(to)
