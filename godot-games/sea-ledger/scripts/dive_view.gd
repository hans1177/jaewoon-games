extends Control
## Small fictional shallow-water activity. No simulation of real diving or weapons.
signal finished(result: Dictionary)
const Feedback = preload("res://scripts/net_haul_feedback.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const Explore = preload("res://scripts/explore.gd")
const Pad = preload("res://scripts/play_pad.gd")
const SITE := "muscat_pearl"
const PORT := "muscat"
const FISH := "res://assets/animals/zoo_mahi_original.glb"
const PEARL := "res://assets/goods3d_glb/pearls.glb"
const LIMIT := 36.0
const WORD := {
	"title": ["진주 어장 잠수", "Pearl-bed dive", "真珠漁場の潜水", "珍珠场潜水"],
	"ready": ["물고기 관찰 · 진주 채집 · 수면 복귀", "Observe fish · collect pearls · return", "魚の観察・真珠採集・浮上", "观察鱼类 · 采集珍珠 · 返回水面"],
	"observe": ["관찰", "Observe", "観察", "观察"],
	"collect": ["채집", "Collect", "採集", "采集"],
	"catch": ["포획", "Catch", "捕獲", "捕获"],
	"surface": ["수면 복귀", "Surface", "浮上", "返回水面"],
	"breath": ["숨 게이지", "Breath", "息ゲージ", "气息"],
	"near": ["가까이 이동하세요", "Move closer", "近づいてください", "靠近目标"],
	"seen": ["관찰 기록 확보", "Observation recorded", "観察記録", "观察已记录"],
	"taken": ["진주 확보", "Pearl collected", "真珠を採集", "珍珠已采集"],
	"caught": ["물고기 포획", "Fish caught", "魚を捕獲", "捕获鱼类"],
	"ended": ["잠수 종료 · 미정산", "Dive ended · no reward", "潜水終了・報酬なし", "潜水结束 · 无奖励"],
	"return": ["수면 복귀 · 정산 완료", "Surfaced · settled", "浮上・精算完了", "返回水面 · 已结算"],
	"no_session": ["잠수할 수 없는 상태입니다.", "Dive unavailable.", "潜水できない状態です。", "当前无法潜水。"],
	"timeout": ["숨 게이지 소진 · 이번 획득분 미정산", "Breath gauge expired · no cargo settled", "息ゲージ切れ・今回の取得分は未精算", "气息耗尽 · 本次收获未结算"],
	"cancelled": ["중도 종료 · 이번 획득분 미정산", "Dive cancelled · no cargo settled", "途中終了・今回の取得分は未精算", "中途退出 · 本次收获未结算"],
	"invalid": ["잠수 장소 또는 날짜 변경 · 미정산", "Dive location or day changed · unsettled", "場所または日付変更・未精算", "潜水地点或日期改变 · 未结算"],
	"none": ["적재한 어획·진주 없음", "No fish or pearl stored", "魚・真珠の積載なし", "没有鱼或珍珠入舱"],
	"report": ["학자 보고 대기", "Awaiting scholar report", "学者への報告待ち", "等待学者报告"],
	"known": ["이미 보고한 관찰 지식", "Observation already reported", "報告済みの観察知識", "已报告的观察知识"],
	"blocked": ["관찰 보고에 선행 지식 필요", "Observation needs prior knowledge", "観察報告に前提知識が必要", "观察报告需要前置知识"],
	"locked": ["무스카트 · 모험 Lv.3 · 조업 기회 공유", "Muscat · Adventure Lv.3 · shares fishing allowance", "マスカット・冒険Lv.3・漁業回数共用", "马斯喀特 · 冒险Lv.3 · 共用捕鱼次数"],
}
var vp: SubViewport
var stage: Node3D
var pad: Control
var gauge: ProgressBar
var hint: Label
var summary: Label
var diver: Node3D
var fish: Node3D
var pearl: Node3D
var elapsed := 0.0
var started_day := -1
var open_session := false
var ended := false
var watching := false
var watch := 0.0
var observed := false
var collected := false
var caught := false
var p := Vector2.ZERO
var t := 0.0
var result_panel: PanelContainer
var result_button: Button
var result_out := {}
var result_sent := false

static func word(id: String) -> String:
	var i := ["ko", "en", "ja", "zh_CN"].find(L.lang)
	return str(WORD.get(id, [id,id,id,id])[i if i >= 0 else 1])

static func available() -> bool:
	return GameState.port_id == PORT and GameState.Life.left_today("catch") > 0 and GameState.data.get("Goods", {}).has("pearls") and GameState.data.get("Goods", {}).has("fish") and GameState.Life.here().get("kinds", []).has("만새기") and ResourceLoader.exists(FISH, "PackedScene") and ResourceLoader.exists(PEARL, "PackedScene") and Explore.at(PORT).any(func(x): return x.id == SITE and x.pool.has("min_pearl_raw") and int(GameState.careers.adventure.level) >= int(x.minLevel) and (x.get("fromYear") == null or GameState.year() >= int(x.fromYear)))

func open() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	if not available() or not GameState.Life._day_use("catch", int(GameState.Life.data().fish.per_day)):
		call_deferred("_finish", false, "no_session")
		return
	started_day = GameState.day
	open_session = true
	GameState.save_game()
	var vc := SubViewportContainer.new()
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vc.stretch = true
	vc.stretch_shrink = 2
	add_child(vc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vc.add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("277f94")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("9bd8d1")
	env.environment.ambient_light_energy = 0.7
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -24, 0)
	sun.light_color = Color("e8ffff")
	sun.light_energy = 1.15
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 13, 12)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 17
	stage.add_child(cam)
	cam.look_at(Vector3.ZERO)
	_box(Vector3(0,-0.35,0), Vector3(24,0.5,18), Color("bba878"))
	# Low mesh decorative rock/sand shapes. Not species assets.
	for i in 12:
		var q := Vector3(cos(float(i)*2.4)*9, -0.05, sin(float(i)*2.4)*6.5)
		_box(q, Vector3(0.8, 0.45 + float(i%3)*0.26, 1.1), Color("647c79"))
	for i in 7:
		_box(Vector3(-9 + i*3, -0.05, -6.8), Vector3(0.12, 0.07, 1.2), Color("d5d7ad"))
	diver = Node3D.new()
	stage.add_child(diver)
	# Explicit player marker: no misleading human swim animation.
	var m := CylinderMesh.new()
	m.top_radius = 0.30
	m.bottom_radius = 0.46
	m.height = 0.20
	var marker := MeshInstance3D.new()
	marker.mesh = m
	marker.material_override = _mat(Color("ffdf8a"))
	diver.add_child(marker)
	fish = _model(FISH, 1.4)
	pearl = _model(PEARL, 0.72)
	if fish == null or pearl == null:
		_finish(false, "no_session")
		return
	stage.add_child(fish)
	stage.add_child(pearl)
	pearl.position = Vector3(-4,0.22,-1.6)
	for a in fish.find_children("*","AnimationPlayer",true,false):
		if a.has_animation("Swim_Slow"):
			a.play("Swim_Slow")
	var top := VBoxContainer.new()
	top.position = Vector2(14,10)
	top.custom_minimum_size.x = 285
	add_child(top)
	var title := Label.new()
	title.text = word("title")
	title.add_theme_font_size_override("font_size", 23)
	top.add_child(title)
	gauge = ProgressBar.new()
	gauge.max_value = LIMIT
	gauge.value = LIMIT
	gauge.show_percentage = false
	gauge.custom_minimum_size = Vector2(240,22)
	top.add_child(gauge)
	summary = Label.new()
	top.add_child(summary)
	hint = Label.new()
	hint.text = word("ready")
	top.add_child(hint)
	if not OS.has_feature("mobile") and not OS.has_environment("TOUCH"):
		var keys := Label.new()
		keys.text = "WASD · E " + word("observe") + " · SPACE " + word("collect") + " · Q " + word("catch")
		top.add_child(keys)
	var quit := UISkin.button(word("surface"), "gold", Vector2(132,46))
	quit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	quit.offset_left = -144
	quit.offset_right = -12
	quit.offset_top = 12
	quit.offset_bottom = 58
	quit.pressed.connect(func(): _finish(true))
	add_child(quit)
	pad = Pad.new()
	pad.look_drag = false
	pad.keys = [
		{"id":"observe","label":word("observe"),"icon":"book","at":Vector2(265,78),"r":35,"joy":JOY_BUTTON_X,"key":KEY_E},
		{"id":"collect","label":word("collect"),"icon":"crate","at":Vector2(163,82),"r":39,"joy":JOY_BUTTON_A,"key":KEY_SPACE},
		{"id":"catch","label":word("catch"),"icon":"food","at":Vector2(68,70),"r":39,"joy":JOY_BUTTON_Y,"key":KEY_Q},
	]
	pad.down.connect(_action)
	add_child(pad)
	_refresh()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func _box(pos: Vector3, dims: Vector3, color: Color) -> void:
	var q := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	q.mesh = mesh
	q.material_override = _mat(color)
	q.position = pos
	stage.add_child(q)

func _model(path: String, width: float) -> Node3D:
	var packed := load(path) as PackedScene
	if packed == null: return null
	var node: Node3D = packed.instantiate()
	var wrapper := Node3D.new()
	wrapper.add_child(node)
	var bb: AABB = load("res://scripts/hunt_view.gd")._bounds_of(node)
	if bb.size.length() < 0.01:
		wrapper.free()
		return null
	var factor := width / maxf(0.01, maxf(bb.size.x, maxf(bb.size.y, bb.size.z)))
	node.scale = Vector3.ONE * factor
	node.position = -bb.get_center() * factor
	return wrapper

func _process(d: float) -> void:
	if not open_session or not is_instance_valid(pad): return
	if GameState.day != started_day or GameState.port_id != PORT:
		_finish(false, "invalid")
		return
	elapsed += d
	t += d
	if elapsed >= LIMIT:
		_finish(false, "timeout")
		return
	p += Vector2(pad.move.x,-pad.move.y) * d * 4.0
	p = p.clamp(Vector2(-10,-7),Vector2(10,7))
	diver.position = Vector3(p.x,0.2,p.y)
	if not caught:
		fish.position = Vector3(3.2+cos(t*0.8)*2.0,0.85,sin(t*0.8)*2.0)
		fish.rotation.y = -t*0.8
	gauge.value = LIMIT-elapsed
	if watching:
		if caught or diver.position.distance_to(fish.position) >= 2.6:
			watching = false
			watch = 0.0
		else:
			watch += d
			if watch >= 1.2:
				observed = true
				watching = false
				hint.text = word("seen") + " · " + Feedback.species("만새기")
				_refresh()

func _refresh() -> void:
	summary.text = "%s %s · %s %s · %s %s" % [word("observe"),"1/1" if observed else "0/1",word("collect"),"1/1" if collected else "0/1",word("catch"),"1/1" if caught else "0/1"]

func _action(id: String) -> void:
	if not open_session or GameState.day != started_day or GameState.port_id != PORT or elapsed >= LIMIT: return
	if id == "observe" and not observed and not caught and diver.position.distance_to(fish.position) < 2.6:
		watching = true
		watch = 0.0
		hint.text = word("observe")
	elif id == "collect" and not collected and diver.position.distance_to(pearl.position) < 1.6:
		collected = true
		pearl.hide()
		hint.text = word("taken")
	elif id == "catch" and not caught and diver.position.distance_to(fish.position) < 2.0:
		# Abstract game-only proximity target, no weapon mechanics.
		caught = true
		fish.hide()
		hint.text = word("caught") + " · " + Feedback.species("만새기")
	else:
		hint.text = word("near")
	_refresh()

func _finish(surfaced: bool, reason := "") -> void:
	if ended: return
	ended = true
	var out := {"goods": {}, "lost": 0, "fresh": [], "pending": [], "n": 0}
	if open_session:
		open_session = false
		if surfaced and GameState.port_id == PORT and GameState.day == started_day and elapsed < LIMIT:
			var msgs: Array = []
			if observed:
				var id := "zoo_mahi"
				if GameState.Life.FishKnowledge.card_for("만새기",GameState.Life.here()) == id and not Knowledge.node(id).is_empty() and GameState.card_block(id).is_empty():
					if GameState.grant_card(id,"fish_observation",msgs): out.fresh.append(id)
					if GameState.discovered.has(id) and GameState.reported.get(id) != true: out.pending.append(id)
					out["dive_observation"] = "known" if GameState.reported.get(id) == true else ("report" if out.pending.has(id) else "blocked")
				else:
					out["dive_observation"] = "blocked"
			for item in [["pearls",collected],["fish",caught]]:
				if not item[1]: continue
				var good: String = item[0]
				var lost: int = GameState.Life.put(good,1)
				out.lost += lost
				if lost == 0:
					GameState.Life.record("harvest" if good == "pearls" else "catch",good,1)
					out.goods[good] = 1
					out.n += 1
					if good == "pearls" and GameState.card_block("min_pearl_raw").is_empty():
						if GameState.grant_card("min_pearl_raw","explore",msgs,SITE): out.fresh.append("min_pearl_raw")
						if GameState.discovered.has("min_pearl_raw") and GameState.reported.get("min_pearl_raw") != true: out.pending.append("min_pearl_raw")
			GameState.save_game()
			out["msgs"] = msgs
			out["dive_summary"] = word("return") + " · " + GameState.good_name("pearls") + " ×" + str(out.goods.get("pearls",0)) + " · " + Feedback.species("만새기") + " ×" + str(out.goods.get("fish",0))

			out["dive_settled"] = true
		else:
			if reason.is_empty(): reason = "invalid" if GameState.port_id != PORT or GameState.day != started_day else ("timeout" if elapsed >= LIMIT else "cancelled")
	if not out.get("dive_settled", false):
		out["dive_summary"] = word("ended")
		out["dive_reason"] = reason if not reason.is_empty() else "no_session"
	if is_instance_valid(vp): vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(pad): pad.hide()
	_show_dive_result(out)

func _show_dive_result(out: Dictionary) -> void:
	result_out = out
	var settled: bool = out.get("dive_settled", false)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.06, 0.70)
	shade.mouse_filter = MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var ratio := maxf(1.0, UISkin.menu_touch_ratio())
	var width := minf(size.x * 0.78, 520.0 * ratio)
	result_panel = PanelContainer.new()
	result_panel.name = "DiveResult"
	result_panel.mouse_filter = MOUSE_FILTER_STOP
	result_panel.custom_minimum_size.x = width
	result_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 10, 8))
	center.add_child(result_panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = maxf(1.0, width - 16.0 * ratio)
	col.add_theme_constant_override("separation", ceili(4.0 * ratio))
	result_panel.add_child(col)
	var rows: Array = [[word("return") if settled else word("ended"), 20, Color("286c46") if settled else Color("9e4b36")]]
	if settled:
		var counts := GameState.good_name("pearls") + " ×%d   ·   " % int(out.goods.get("pearls",0)) + Feedback.species("만새기") + " ×%d" % int(out.goods.get("fish",0))
		rows.append([counts, 17, UISkin.MENU_INK])
		if out.goods.is_empty(): rows.append([word("none"), 13, UISkin.MENU_INK])
		if str(out.get("dive_observation","")) in ["known","blocked"]: rows.append([Feedback.species("만새기") + " · " + word(str(out.dive_observation)), 13, UISkin.MENU_INK])
		if not out.pending.is_empty(): rows.append([word("report") + " · " + ", ".join((out.pending as Array).map(func(id): return GameState.card_name(str(id)))), 13, UISkin.MENU_INK])
		if int(out.lost) > 0: rows.append([L.t("LF_LOST", {"n":int(out.lost)}), 13, Color("9e4b36")])
	else:
		rows.append([word(str(out.dive_reason)), 15, UISkin.MENU_INK])
	for row in rows:
		var l := Label.new()
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.text = str(row[0])
		l.add_theme_font_size_override("font_size", ceili(float(row[1])*ratio))
		l.add_theme_color_override("font_color", row[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = col.custom_minimum_size.x
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	result_button = UISkin.button(L.t("EX_DONE"), "gold", Vector2(0,44.0 * ratio))
	result_button.name = "DiveResultDone"
	result_button.add_theme_font_size_override("font_size", ceili(15.0 * ratio))
	UISkin.menu_button_skin(result_button,"gold",8,4)
	col.add_child(result_button)
	result_button.pressed.connect(_ack_dive_result)
	result_button.grab_focus.call_deferred()

func _ack_dive_result() -> void:
	if result_sent or not is_instance_valid(result_panel): return
	result_sent = true
	finished.emit(result_out)
	queue_free()

func go_back() -> void:
	if is_instance_valid(result_panel): _ack_dive_result()
	elif not ended: _finish(false, "cancelled")
