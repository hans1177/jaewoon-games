extends Control
## S3 세계 지도·항해(Claude·GPT 설계안 보드 8057270319). 바탕은 ChartView: 원화 event_chart_world 의 그림체를 실제 해안선 선그림으로
## 다시 그린 해도라 끝까지 확대해도 또렷하다. 항구는 실제 경위도에 놓인다. 바다는 원판 SeaAreas 의 해역 27조각으로 나뉜다.
## 아는 해역만 보이고 나머지는 안개. 항구를 누르면 거리·예상 일수·보급·마지막 시세(보장 아님)를 보여 주고 출항한다.
## 항해는 하루씩 지도 위를 움직이며, 사건은 로블록스판 Voyage 규칙으로 한 번 판정해 장부에 적는다.

signal arrived(port_id: String)
signal closed

var view: ChartView
var view_center := Vector2(0.5, 0.38)   # 해도 위 자리(메르카토르, 가로 0~1)
var view_span := 60.0                   # 화면 가로에 들어가는 경도 폭(확대 정도)
var zone := -1                          # 고른 해역 조각
var zone_box: ScrollContainer
var _glide: Tween
var selected := ""
var info: Label
var sail_btn: Button
var fast_btn: Button          # 자동 항해 빨리 감기: 1 → 3 → 8배(고른 빠르기는 다음 항해에도 남는다)
static var fast := 1
var read_t := 0.0             # 사건이 생기면 읽을 동안 제 빠르기로 늦춘다
var close_btn: Button
var log_label: Label
var fog: ColorRect
var voyage := {}                         # 항해 중 상태
var dragging := false
var drag_from := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var naval: Control                       # S4 해전 화면(해적 조우 때)

const SEA := Color(0.80, 0.83, 0.77)
const LAND := Color(0.70, 0.58, 0.39)
const COAST := Color(0.36, 0.25, 0.14)
const INK := Color(0.20, 0.12, 0.05)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	view = ChartView.new()
	add_child(view)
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
	panel.add_theme_stylebox_override("panel", UISkin.card(true) if UISkin.small() else UISkin.box("ui_parchment.png", 40, 46))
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
	facts = VBoxContainer.new()
	facts.add_theme_constant_override("separation", 6)
	col.add_child(facts)
	sail_btn = UISkin.button("", "gold", Vector2(200, 64))
	sail_btn.pressed.connect(_start_voyage)
	col.add_child(sail_btn)
	helm_btn = UISkin.button("", "ink", Vector2(200, 52))
	helm_btn.icon = UISkin.icon("compass")
	helm_btn.expand_icon = true
	helm_btn.add_theme_constant_override("icon_max_width", 30)
	helm_btn.pressed.connect(func():
		by_hand = true
		_start_voyage()
		by_hand = false)
	col.add_child(helm_btn)
	sail_btn.visibility_changed.connect(func(): helm_btn.visible = sail_btn.visible)
	fast_btn = UISkin.button("", "ink", Vector2(200, 64))
	fast_btn.visible = false
	fast_btn.pressed.connect(func():
		fast = {1: 3, 3: 8, 8: 1}[fast]
		_fast_text())
	col.add_child(fast_btn)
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
	next_port = UISkin.button(L.t("MAP_NEXT_PORT"), "gold", Vector2(148, 48))
	next_port.position = Vector2(90, 14)
	next_port.pressed.connect(_next_port)
	add_child(next_port)
	var icons := VBoxContainer.new()
	icons.anchor_left = 0.0
	icons.anchor_right = 0.0
	icons.offset_left = 14
	icons.offset_top = 14
	icons.add_theme_constant_override("separation", 6)
	add_child(icons)
	for spec in [["chart_zoom_in", func(): _zoom(0.8)], ["chart_zoom_out", func(): _zoom(1.25)], ["chart_compass", func(): _go(_port_frac(GameState.port_id), 26.0)], ["chart_folded_map", _toggle_zones]]:
		var tb := TextureButton.new()
		tb.texture_normal = load("res://assets/ui/chart/%s.png" % spec[0])
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.custom_minimum_size = Vector2(64, 64)
		tb.pressed.connect(spec[1])
		icons.add_child(tb)
	_build_zone_box()
	sail_btn.icon = UISkin.icon("ship")
	sail_btn.expand_icon = true
	sail_btn.add_theme_constant_override("icon_max_width", 40)
	naval = load("res://scripts/sea_battle_view.gd").new()   # 직접 조종하는 3D 해전
	get_parent().add_child.call_deferred(naval)
	naval.finished.connect(func(): voyage.erase("paused"); queue_redraw())
	L.changed.connect(_refresh_text)
	rng.seed = int(Time.get_unix_time_from_system())

var next_port: Button
var suggestions: Array = []

func open_map() -> void:
	suggestions.clear()
	var p := GameState.port(GameState.port_id)
	view_center = _port_frac(GameState.port_id) + Vector2(0.012, 0.006)
	zone = -1
	zone_box.visible = false
	var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
	view_span = 46.0 if narrow else 60.0
	selected = ""
	log_label.text = ""
	_refresh_text()
	queue_redraw()

# ---------- 좌표 ----------
func _scale() -> float:
	return size.x / view_span

func _px_per_frac() -> float:
	return size.x * 360.0 / view_span

func frac_to_px(f: Vector2) -> Vector2:
	return size * 0.5 + (f - view_center) * _px_per_frac()

func geo_frac(lon: float, lat: float) -> Vector2:
	return ChartView.merc(lon, lat)

func ll_to_px(lon: float, lat: float) -> Vector2:
	return frac_to_px(geo_frac(lon, lat))

func _port_frac(pid: String) -> Vector2:
	var p := GameState.port(pid)
	return geo_frac(float(p.get("lon", 0)), float(p.get("lat", 0)))

func _clamp_view() -> void:
	view_span = clampf(view_span, 3.0, 300.0)
	var half := size * 0.5 / maxf(_px_per_frac(), 1.0)
	view_center.x = clampf(view_center.x, minf(half.x, 0.5), maxf(1.0 - half.x, 0.5))
	var mid := (ChartView.Y0 + ChartView.Y1) * 0.5
	view_center.y = clampf(view_center.y, minf(ChartView.Y0 + half.y, mid), maxf(ChartView.Y1 - half.y, mid))

func _go(to: Vector2, span: float) -> void:   # 부드럽게 날아가기
	if _glide: _glide.kill()
	var from := view_center
	var s0 := view_span
	_glide = create_tween()
	_glide.tween_method(func(t: float) -> void:
		view_span = exp(lerpf(log(s0), log(span), t))
		view_center = from.lerp(to, t)
		queue_redraw(), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _zoom_at(p: Vector2, by: float) -> void:   # 손가락·마우스가 가리키는 자리를 붙잡고 확대
	if _glide: _glide.kill()
	var f := view_center + (p - size * 0.5) / _px_per_frac()
	view_span = clampf(view_span * by, 3.0, 300.0)
	view_center = f - (p - size * 0.5) / _px_per_frac()
	queue_redraw()

# ---------- 해역 조각 ----------
const REGIONS := ["europe", "w_africa", "new_world", "indian", "far_east", "pacific"]   # 원판 Regions.luau 차례

## 조각이 얼마나 밝혀졌나: 0 모름, 1 소문, 2 아는 바다, 3 들러 본 바다
func zone_state(i: int) -> int:
	var best := 0
	for pid in view.zones[i].ports:
		best = maxi(best, {"visited": 3, "known": 2, "rumored": 1}.get(GameState.knowledge(pid), 0))
	return best

func _zone_count(i: int) -> Vector2i:   # 들른 항구 / 있는 항구
	var a := 0
	for pid in view.zones[i].ports:
		if GameState.knowledge(pid) == "visited": a += 1
	return Vector2i(a, view.zones[i].ports.size())

func _build_zone_box() -> void:
	zone_box = ScrollContainer.new()
	zone_box.anchor_bottom = 1.0
	zone_box.offset_left = 88
	zone_box.offset_right = 88 + 268
	zone_box.offset_top = 14
	zone_box.offset_bottom = -20
	zone_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	zone_box.visible = false
	add_child(zone_box)

func _toggle_zones() -> void:
	zone_box.visible = not zone_box.visible
	if zone_box.visible: _fill_zones()

func _fill_zones() -> void:
	for c in zone_box.get_children(): c.queue_free()
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", UISkin.card(true))
	zone_box.add_child(pc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	pc.add_child(col)
	for r in REGIONS:
		var ids: Array = range(view.zones.size()).filter(func(i): return view.zones[i].region == r)
		var done := ids.filter(func(i): return zone_state(i) == 3).size()
		var h := Label.new()
		h.text = "%s  %d/%d" % [L.t("REG_" + r.to_upper()), done, ids.size()]
		h.add_theme_font_size_override("font_size", 17)
		h.add_theme_color_override("font_color", Color(0.45, 0.18, 0.08))
		col.add_child(h)
		for i in ids:
			var st := zone_state(i)
			var n := _zone_count(i)
			var b := UISkin.button("%s   %d/%d" % [L.t("SEA_" + str(view.zones[i].id).to_upper()) if st > 0 else L.t("SEA_UNKNOWN"), n.x, n.y], "gold" if i == zone else "paper", Vector2(230, 44))
			b.add_theme_font_size_override("font_size", 16)
			b.modulate.a = [0.55, 0.8, 1.0, 1.0][st]
			b.icon = load("res://assets/ui/chart/chart_anchor.png") if st == 3 else null
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 22)
			b.pressed.connect(_pick_zone.bind(i, true))
			col.add_child(b)

func _pick_zone(i: int, fly := false) -> void:
	zone = i
	selected = ""
	if fly and i >= 0:
		var z: Dictionary = view.zones[i]
		var w: float = maxf(float(z.box[2]) - float(z.box[0]), (float(z.box[3]) - float(z.box[1])) * size.x / maxf(size.y, 1.0))
		_go(Vector2((float(z.box[0]) + float(z.box[2])) * 0.5, (float(z.box[1]) + float(z.box[3])) * 0.5), clampf(w * 360.0 * 1.15, 12.0, 130.0))
	if zone_box.visible: _fill_zones()
	_refresh_text()
	queue_redraw()

# ---------- 그리기 ----------
func _draw() -> void:
	_clamp_view()
	view.picked = zone
	view.look(view_center, _px_per_frac())
	var font := ThemeDB.fallback_font if L.body_font == null else L.body_font
	var used: Array[Rect2] = []   # 이름이 겹치면 덜 중요한 쪽을 접는다(확대하면 나타난다)
	var order: Array = GameState.data.get("Ports", {}).keys()
	var rank := {}
	for pid in order: rank[pid] = (0 if pid == selected else (1 if pid == GameState.port_id else {"visited": 2, "known": 3}.get(GameState.knowledge(pid), 4)))
	order.sort_custom(func(a, b): return rank[a] < rank[b] if rank[a] != rank[b] else str(a) < str(b))
	for pid in order:
		var k: String = GameState.knowledge(pid)
		if k == "unknown":
			continue
		var at := _port_px(pid)
		if at.x < -20 or at.y < -20 or at.x > size.x + 20 or at.y > size.y + 20:
			continue
		var c := Color(0.62, 0.12, 0.08) if pid == GameState.port_id else (INK if k == "visited" else Color(0.35, 0.26, 0.16, 0.7 if k == "known" else 0.35))
		var r := 7.0 if pid == selected else (5.0 if k != "rumored" else 3.5)
		draw_circle(at, r + 2.0, Color(0.96, 0.89, 0.72, 0.9))
		draw_circle(at, r, c)
		if pid == selected:
			draw_arc(at, 13, 0, TAU, 32, Color(0.78, 0.55, 0.12), 3.0)
		if k == "visited" or pid == selected or view_span < 38:
			var nm: String = GameState.port_name(pid)
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			for o in [Vector2(9, -6), Vector2(-w - 9, -6), Vector2(9, 17), Vector2(-w - 9, 17)]:   # 네 자리 중 빈 곳
				var r2 := Rect2(at + o + Vector2(-2, -14), Vector2(w + 4, 18))
				if pid != selected and used.any(func(u: Rect2) -> bool: return u.intersects(r2)): continue
				used.append(r2)
				draw_string_outline(font, at + o, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.97, 0.91, 0.76, 0.85))
				draw_string(font, at + o, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
				break
	# 항로 예정선·항해 중인 배
	if selected != "" and voyage.is_empty():
		_dash_line(_route_px(GameState.port_id, selected), Color(0.62, 0.12, 0.08, 0.85))
	if not voyage.is_empty():
		var pts := _route_px(voyage.from, voyage.to)
		_dash_line(pts, Color(0.62, 0.12, 0.08, 0.6))
		var t: float = float(voyage.day_f) / float(voyage.days)
		var at := _along(pts, clampf(t, 0.0, 1.0))
		draw_circle(at, 9, Color(0.95, 0.90, 0.75))
		draw_circle(at, 6, Color(0.62, 0.12, 0.08))
	_update_fog()

func _port_px(pid: String) -> Vector2:
	return frac_to_px(_port_frac(pid))

# 원판 항로 점들(위도, 경도)을 화면 좌표로. 양 끝은 해도 위 항구 자리에 맞춘다.
func _route_px(from_id: String, to_id: String) -> Array[PackedVector2Array]:
	var segments: Array[PackedVector2Array] = []
	var path := SeaRoutes.path(from_id, to_id, GameState.data.get("Ports", {}))
	var segment := PackedVector2Array([_port_px(from_id)])
	if path.size() < 2:
		segment.append(_port_px(to_id))
		segments.append(segment)
		return segments
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		var a_lon := float(a[1])
		var b_lon := float(b[1])
		var delta_lon := b_lon - a_lon
		if absf(delta_lon) > 180.0:
			var edge := -180.0 if delta_lon > 0.0 else 180.0
			var unwrapped_b := b_lon - 360.0 if delta_lon > 0.0 else b_lon + 360.0
			var span := unwrapped_b - a_lon
			# ±180 자체에서 위도만 달라지는 경우에도 같은 위도에서 연결한다.
			var fraction := clampf((edge - a_lon) / span, 0.0, 1.0) if span != 0.0 else 0.5
			var lat := lerpf(float(a[0]), float(b[0]), fraction)
			segment.append(ll_to_px(edge, lat))
			segments.append(segment)
			segment = PackedVector2Array([ll_to_px(-edge, lat)])
		var at := _port_px(to_id) if i == path.size() - 1 else ll_to_px(b_lon, float(b[0]))
		segment.append(at)
	segments.append(segment)
	return segments

func _along(segments: Array[PackedVector2Array], t: float) -> Vector2:
	if segments.is_empty():
		return Vector2.ZERO
	if t <= 0.0:
		return segments[0][0]
	var last_segment := segments[segments.size() - 1]
	if t >= 1.0:
		return last_segment[last_segment.size() - 1]
	var total := 0.0
	for pts in segments:
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
	var goal := total * t
	for pts in segments:
		for i in range(pts.size() - 1):
			var d := pts[i].distance_to(pts[i + 1])
			if goal <= d and d > 0.0:
				return pts[i].lerp(pts[i + 1], goal / d)
			goal -= d
	return last_segment[last_segment.size() - 1]

func _dash_line(segments: Array[PackedVector2Array], c: Color) -> void:
	for pts in segments:
		for i in range(pts.size() - 1):
			_dash(pts[i], pts[i + 1], c)

func _dash(a: Vector2, b: Vector2, c: Color) -> void:
	var n := maxi(1, int(a.distance_to(b) / 12.0))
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
	var st := PackedFloat32Array()
	for i in 28: st.append([0.0, 0.25, 0.7, 1.0][zone_state(i)] if i < view.zones.size() else 0.0)
	sm.set_shader_parameter("state", st)
	for p in [["center", view_center], ["k", _px_per_frac()], ["px", size], ["zone", load("res://assets/ui/chart/chart_zone.png")]]: sm.set_shader_parameter(p[0], p[1])

func _zoom(k: float) -> void:
	_go(view_center, clampf(view_span * k * k, 3.0, 300.0))

# ---------- 입력: 끌어서 이동, 휠·두 손가락으로 확대, 눌러서 항구 선택 ----------
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(e.position, 0.85)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(e.position, 1.0 / 0.85)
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
		var k := _px_per_frac()
		if _glide: _glide.kill()
		view_center -= m.relative / k
		queue_redraw()
	elif event is InputEventMagnifyGesture:
		_zoom_at((event as InputEventMagnifyGesture).position, 1.0 / (event as InputEventMagnifyGesture).factor)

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
	if best == "":   # 바다를 누르면 그 해역 조각
		var z := view.zone_at(at)
		if z >= 0 and z != zone:
			_pick_zone(z)
			return
		zone = -1
	selected = best
	_refresh_text()
	queue_redraw()

# 항구만 고른다. 보급 구매와 출항은 기존 확인 단추에서 한다.
## 길잡이가 이미 알려진 실제 목적지만 해도에 선택한다. 출항/비용 처리는 건드리지 않는다.
func select_guide_port(pid: String) -> void:
	if not is_visible_in_tree() or not voyage.is_empty() or pid == GameState.port_id or not GameState.data.get("Ports", {}).has(pid): return
	if GameState.knowledge(pid) not in ["visited", "known"] or not GameState.Saga.is_open(pid, GameState.year()): return
	selected = pid
	zone = -1
	zone_box.visible = false
	log_label.text = ""
	_go(_port_frac(selected), minf(view_span, 26.0))
	_refresh_text()
	queue_redraw()


func _next_port() -> void:
	if not voyage.is_empty(): return
	var choices := suggestions
	if choices.is_empty():
		for id in GameState.data.get("Ports", {}):
			if id == GameState.port_id or GameState.knowledge(id) not in ["visited", "known"]: continue
			if not GameState.Saga.is_open(id, GameState.year()): continue
			var plan := _plan_to(id)
			var need := maxi(0, int(plan.supplies) - GameState.supplies)
			if int(plan.supplies) > GameState.MAX_SUPPLIES or need * GameState.svc_cost(GameState.SUPPLY_COST) > GameState.coins: continue
			choices.append([id, need > 0, float(plan.distance)])
		choices.sort_custom(func(a,b): return not a[1] if a[1] != b[1] else a[2] < b[2])
	if choices.is_empty():
		log_label.text = L.t("MAP_NO_NEXT")
		return
	var i := -1
	for index in choices.size():
		if choices[index][0] == selected:
			i = index
			break
	selected = choices[(i + 1) % choices.size()][0]
	zone = -1
	zone_box.visible = false
	log_label.text = ""
	_go(_port_frac(selected), minf(view_span, 26.0))
	_refresh_text()
	queue_redraw()

func _plan_to(pid: String) -> Dictionary:
	var a := GameState.port(GameState.port_id)
	var b := GameState.port(pid)
	# 로블록스판 Sailing.luau 와 같이 원판 항로 길이(SeaRoutes.lengthKm, GPT #21850 디코더)를 쓴다. 항로가 없으면 직선×1.25.
	var dist := SeaRoutes.length_km(GameState.port_id, pid, GameState.data.get("Ports", {}))
	if dist <= 0.0:
		dist = Voyage.distance_km(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var w := Voyage.weather(GameState.day, GameState.port_id)
	var band := Voyage.route_wind_mult(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var sd := GameState.ship_def()
	# 원판 Sailing: 배 속도 × 나라 보정 × 동료 보정
	var speed: float = GameState.Fleet.speed(float(sd.get("speed", 7))) * float(GameState.data.get("Nations", {}).get(GameState.nation_id, {}).get("speedMult", 1.0)) * GameState.Saga.speed_mult()
	speed *= 1.0 + GameState.Academy.speed()   # 천문대
	var p: Dictionary
	# Rowed wind clamp and steam fuel are later parity stages; retain their existing plan.
	if bool(sd.get("rowed", false)) or bool(sd.get("steam", false)):
		p = Voyage.plan(speed, GameState.crew + GameState.Fleet.crew(), dist, float(w.wind) * band)
	else:
		p = Voyage.ship_plan(speed, GameState.crew + GameState.Fleet.crew(), dist, float(w.wind), band, sd.get("trait", {}))
	p["weather"] = w
	p["band"] = band
	return p

var facts: VBoxContainer
var helm_btn: Button
func _refresh_text() -> void:
	next_port.text = L.t("MAP_NEXT_PORT")
	next_port.visible = voyage.is_empty()
	close_btn.text = L.t("CLOSE")
	helm_btn.visible = false
	for c in facts.get_children(): c.queue_free()
	if selected == "" and zone >= 0:
		var z: Dictionary = view.zones[zone]
		var n := _zone_count(zone)
		var st := zone_state(zone)
		var t := [L.t("SEA_" + str(z.id).to_upper()) if st > 0 else L.t("SEA_UNKNOWN"), L.t("REG_" + str(z.region).to_upper()) + " · " + L.t("SEA_STATE_%d" % st), L.t("SEA_PORTS", {"a": n.x, "b": n.y})]
		if st > 0 and L.lang == "ko": t.append(str(z.story))
		info.text = "\n".join(t)
		sail_btn.visible = false
		return
	if selected == "":
		info.text = L.t("MAP_PICK", {"port": GameState.port_name(GameState.port_id)})
		facts.add_child(UISkin.facts([["food", str(GameState.supplies), GameState.supplies < 20], ["hull", str(GameState.hull)], ["crew", str(GameState.crew)], ["coin", str(GameState.coins)]]))
		sail_btn.visible = false
		return
	var p := _plan_to(selected)
	# 글 대신 그림 + 숫자(오너 2026-12-27 22:49 "해도에서도 글씨만 많고 눈에 안 들어옴")
	var lines := [L.t("MAP_DEST", {"port": GameState.port_name(selected)})]
	var wid := str(p.weather.id)
	facts.add_child(UISkin.facts([["map", "%d km" % int(p.distance)], ["day", str(p.days)], ["food", "%d / %d" % [int(p.supplies), GameState.supplies], int(p.supplies) > GameState.supplies],
		[{"clear": "day", "fair": "day"}.get(wid, "cloud"), L.t("W_" + wid.to_upper())], ["wind", ("+" if p.band >= 1.0 else "") + str(int(round((p.band - 1.0) * 100))) + "%", p.band < 0.95]]))
	var kn: String = GameState.knowledge(selected)
	if kn == "visited" or kn == "known":   # 아는 항구: 싸게 사는 것(초록)과 잘 팔리는 것(금)을 그림으로
		var pd := GameState.port(selected)
		var seen: Dictionary = GameState.price_seen.get(selected, {})
		for q in [["produces", "MAP_BUY_HERE", Color(0.24, 0.46, 0.20)], ["demands", "MAP_SELL_HERE", Color(0.70, 0.42, 0.08)]]:
			var ids: Array = (pd.get(q[0], []) as Array).filter(func(g): return not str(g).begins_with("p_") and not str(g).begins_with("b_")).slice(0, 4)
			if q[0] == "demands":   # 지금 싣고 있는 것부터
				for g in GameState.cargo: if seen.get("goods", {}).has(g) and not ids.has(g): ids.push_front(g)
				ids = ids.slice(0, 4)
			if ids.is_empty(): continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var tag := Label.new()
			tag.text = L.t(q[1])
			tag.add_theme_font_size_override("font_size", 13 if UISkin.small() else 16)
			tag.add_theme_color_override("font_color", q[2])
			row.add_child(tag)
			for g in ids:
				var v := VBoxContainer.new()
				v.add_theme_constant_override("separation", -2)
				var im := TextureRect.new()
				im.texture = GoodIcon.texture3d(str(g), selected, false)
				im.tooltip_text = GameState.good_name(str(g))
				im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				im.custom_minimum_size = Vector2.ONE * (34.0 if UISkin.small() else 46.0)
				v.add_child(im)
				var pr: Array = seen.get("goods", {}).get(g, [])
				var t := Label.new()   # 본 적 있으면 값, 없으면 이름
				t.text = str(pr[1 if q[0] == "demands" else 0]) if pr.size() > 1 else GameState.good_name(str(g)).left(4)
				t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				t.add_theme_font_size_override("font_size", 11 if UISkin.small() else 14)
				t.add_theme_color_override("font_color", INK)
				v.add_child(t)
				row.add_child(v)
			facts.add_child(row)
	info.text = "\n".join(lines)
	sail_btn.visible = true
	# 모자라면 이번 항해만큼만 사서 떠난다. 통째로 채우다 빈털터리가 되지 않게
	var lack := maxi(0, int(p.supplies) - GameState.supplies)
	var bill: int = lack * GameState.svc_cost(GameState.SUPPLY_COST)
	sail_btn.disabled = lack > 0 and (int(p.supplies) > GameState.MAX_SUPPLIES or bill > GameState.coins)
	sail_btn.text = L.t("MAP_NEED_SUP") if sail_btn.disabled else (L.t("MAP_SAIL_BUY", {"n": lack, "cost": bill}) if lack > 0 else L.t("MAP_SAIL"))
	helm_btn.visible = true
	helm_btn.disabled = sail_btn.disabled
	helm_btn.text = L.t("HM2_BTN")
	if int(p.supplies) > GameState.MAX_SUPPLIES: info.text += "\n" + L.t("MAP_TOO_FAR")

func _start_voyage() -> void:
	if selected == "" or not voyage.is_empty():
		return
	var p := _plan_to(selected)
	if GameState.supplies < int(p.supplies):
		GameState.resupply_to(int(p.supplies))
	if GameState.supplies < int(p.supplies):
		return
	var ev := Voyage.roll_event(func() -> float: return rng.randf(), int(p.days), str(p.weather.id), GameState.Legends.kraken_route(GameState.port_id, selected))
	voyage = {"from": GameState.port_id, "to": selected, "days": int(p.days), "day_f": 0.0, "event": ev,
		"event_day": rng.randi_range(1, max(1, int(p.days))), "applied": false, "supplies": int(p.supplies)}
	log_label.text = ""
	var dep: Array = []
	Sfx.play("bell")
	next_port.visible = false
	GameState.voyage_depart(int(p.days), int(p.supplies), dep)
	for m in dep:
		log_label.text += L.t(m[0], m[1]) + "\n"
	sail_btn.visible = false
	helm_btn.visible = false
	if by_hand:
		by_hand = false
		_take_helm()

var by_hand := false
func _take_helm() -> void:   # 직접 몰기: 다섯 부표를 모두 지나면 순풍 사건과 같은 하루 단축
	voyage["paused"] = true
	visible = false
	var h = load("res://scripts/helm_view.gd").new()
	get_parent().add_child(h)
	h.open()
	h.finished.connect(func(all: bool):
		visible = true
		if all: voyage.days = maxi(1, int(voyage.days) - 1)
		voyage.event_day = mini(int(voyage.event_day), int(voyage.days))
		log_label.text = L.t("HM2_ALL" if all else "HM2_LOG")
		voyage.erase("paused"))

func _fast_text() -> void:
	fast_btn.text = L.t("MAP_FAST", {"n": fast})
	UISkin.restyle(fast_btn, "gold" if fast > 1 else "ink")

func _process(delta: float) -> void:
	var sailing := visible and not voyage.is_empty() and not voyage.has("paused")
	if fast_btn.visible != sailing:
		fast_btn.visible = sailing
		_fast_text()
	if voyage.is_empty() or not visible or voyage.has("paused"):
		return
	# A resolved last-day battle must arrive without adding another voyage day.
	if float(voyage.day_f) >= float(voyage.days):
		_arrive()
		queue_redraw()
		return
	# 하루 = 0.6초. 느린 프레임의 여러 날도 사건/입항 경계를 지킨다.
	var before := int(voyage.day_f)
	read_t = maxf(0.0, read_t - delta)
	var k := 1.0 if read_t > 0.0 else (8.0 if Input.is_key_pressed(KEY_SPACE) else float(fast))
	var target := float(voyage.day_f) + maxf(delta, 0.0) / 0.6 * k
	var capped := minf(target, float(voyage.days))
	if not voyage.applied and int(capped) >= int(voyage.event_day):
		# Apply the existing event exactly once, on its own day before moving ahead.
		var event_at := maxf(float(voyage.day_f), float(voyage.event_day))
		GameState.day += maxi(0, int(event_at) - before)
		voyage.day_f = event_at
		voyage.applied = true
		if str(voyage.event.kind) != "calm": read_t = 1.6
		_apply_event(voyage.event)
		if voyage.has("paused"):
			queue_redraw()
			return
		if float(voyage.day_f) >= float(voyage.days):
			_arrive()
			queue_redraw()
			return
		before = int(voyage.day_f)
	# Day-changing events may shorten or lengthen the route. Never overshoot arrival.
	voyage.day_f = maxf(float(voyage.day_f), minf(target, float(voyage.days)))
	GameState.day += maxi(0, int(voyage.day_f) - before)
	if float(voyage.day_f) >= float(voyage.days):
		_arrive()
	queue_redraw()

func _apply_event(ev: Dictionary) -> void:
	var k := str(ev.kind)
	# 항해 일수 변화(고도판 진행 표시용): 순풍·해류 -1, 안개·소용돌이 +1
	match k:
		"tailwind", "current":
			voyage.days = max(1, int(voyage.days) - 1)
		"fog", "vortex":
			voyage.days = int(voyage.days) + 1
		"pirates":
			# 원판 Sailing.luau: 해적 사건 → 기존 해전(Battle.encounter). 항해를 멈추고 해전 화면을 띄운다.
			var ev_: float = GameState.trait_of("evade")   # 원판: 소형 기동선은 해적을 먼저 보고 피한다
			if ev_ > 0.0 and rng.randf() < ev_:
				log_label.text = L.t("VE_PIRATES_EVADED")
				return
			voyage["paused"] = true
			naval.start(func() -> float: return rng.randf())
			return
		"kraken", "ghost":   # 원판 Sailing.luau: 싸울 형편이 되면 바다 전설과 실제로 싸운다
			var LG = GameState.Legends
			var id := "kraken" if k == "kraken" else "ghost_ship"
			var fight: bool = LG.block(id, true).is_empty() and (k == "kraken" or rng.randf() < 0.5)
			var out: Array = []
			if k == "ghost" or not fight:
				out = GameState.apply_voyage_event(ev, func() -> float: return rng.randf())
			else:
				GameState.morale = clampi(GameState.morale - 4, 0, 100)
			LG.sight(id, str(voyage.from), str(voyage.to), out)
			log_label.text = "\n".join(out.map(func(m): return L.t(m[0], m[1])))
			if fight:
				voyage["paused"] = true
				naval.start_legend(id, true, func() -> float: return rng.randf())
			return
	# 나머지 사건 효과는 원판 Sailing 분기 그대로(GameState.apply_voyage_event)
	var lines: Array = []
	for m in GameState.apply_voyage_event(ev, func() -> float: return rng.randf()):
		lines.append(L.t(m[0], m[1]))
	if not lines.is_empty():
		log_label.text = "\n".join(lines)

func _arrive() -> void:
	var to: String = voyage.to
	# 보급 소모·사기 하락(출항 시점 규칙, 원판 Sailing 순서)은 출발 때 이미 처리. 도착 때는 괴혈병만.
	var arr: Array = []
	GameState.voyage_scurvy(int(voyage.days), str(voyage.event.kind), arr)
	GameState.voyage_discoveries(str(voyage.from), str(voyage.to), int(voyage.days), str(voyage.event.kind), func() -> float: return rng.randf(), arr)
	GameState.Fleet.upkeep(int(voyage.days), arr)
	GameState.Legends.arrive(str(voyage.from), str(voyage.to), arr)
	for m in arr:
		log_label.text += "\n" + L.t(m[0], m[1])
	for k in GameState.stock.keys():
		GameState.stock[k] = TradeMath.recover(float(GameState.stock[k]), float(voyage.days))
	GameState.port_id = to
	# 원판 Core: 행동 뒤 Harbor.grow — 고도판은 입항 순간 한 번(같은 항구에선 다시 안 돎)
	for m in GameState.harbor_grow():
		log_label.text += "\n" + L.t(m[0], m[1])
	GameState.mark_visit(to)
	var heard: Array = []
	GameState.Tongues.arrive(to, heard)   # 그 나라 말이 귀에 익는다
	GameState.Diplo.arrive(to, heard)   # 호감·동맹, 싸우는 나라 항구의 입항세(원본 규칙)
	GameState.Race.arrive(heard)   # 그사이 나라마다 익힌 기술(발전 나무). 돈·값은 건드리지 않는다
	var mail: int = GameState.Post.arrive(to)   # 의뢰가 먼저 찾아온다
	if GameState.Post.house_ready(): heard.append(["PO_H_READY", {}])
	if mail > 0: heard.append(["PO_NEW", {"n": mail}])
	for m in heard:
		log_label.text += "\n" + L.t(m[0], m[1])
	voyage = {}
	selected = ""
	arrived.emit(to)
