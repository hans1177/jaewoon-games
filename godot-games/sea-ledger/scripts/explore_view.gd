extends Control
## 탐험 화면: 떠나기 → 구역마다 더 들어가기(날짜 수만큼, 최대 3) → 마지막에 흔적 조사하기 → 보상 연출.
## 중간에 돌아가면 아무것도 쓰지 않는다(원판: 마지막 구역까지 가야 정산). 증거 소품은 이번 후보 카드의 분야에 맞춘다.
signal finished(result: Dictionary)
const Explore = preload("res://scripts/explore.gd")
const Scene = preload("res://scripts/explore_scene.gd")
const Land = preload("res://scripts/port_land.gd")
var run: Dictionary
var stage := 1
var stages := 1
var ex: Node3D
var cam: Camera3D
var z := 14.0
var goal_z := 8.0
var head: Label
var go: Button
var back_btn: Button
var t := 0.0
var busy := false
var tidal := false
var tide_elapsed := 0.0
var tide_tick := 0.0
var tide_camera_blend := 0.0
var tide_status: Label
var tide_meter: ProgressBar
var tide_art: TextureRect
var fought := false
var war: Control
var lair: Node3D
const FIGHT := {"site": "looter", "min": "mine", "zoo": "wolves", "bot": "bandit", "relic": "looter"}   # 발견 종류 → 길목의 적
const Life = preload("res://scripts/explore_life.gd")
var life: Node3D            # 함께 걷는 주인공·개·동료와 그 땅의 짐승
const BACK := 4.6          # 카메라가 주인공 뒤로 물러난 거리


func open(r: Dictionary) -> void:
	run = r
	tidal = run.get("tidal_oyster", false) == true
	stages = clampi(int(run.site.days), 1, 3)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	var vp := world(self)
	ex = Scene.new()
	vp.add_child(ex)
	var ze := 8.0 - (22.0 / stages) * (stages - 1) - 9.0
	# 같은 항구라도 장소와 발견 대상, 탐험 차례에 따라 다른 길을 걷는다.
	if not tidal:
		ex.route_seed = hash(str(run.site.get("id", run.site.name)) + "/" + str(run.card)) + int(GameState.saga.get("explored", 0))
		ex.trail = posmod(ex.route_seed, 4)
	ex.glade = Vector3(ex.path_x(ze), 0, ze)
	var visual_site: Dictionary = run.site.duplicate()
	if tidal: visual_site["tidal_visual"] = true
	ex.build(visual_site, Land.spec(str(run.site.port)), nar, str(run.card))
	cam = Camera3D.new()
	cam.fov = 60.0
	vp.add_child(cam)
	if int(run.site.get("minLevel", 1)) >= 1:   # 길목을 차지한 적의 자리가 멀리서부터 보인다
		lair = load("res://scripts/lair.gd").new()
		ex.add_child(lair)
		lair.build(ex, Vector3(ex.path_x(ze), 0, ze), FIGHT.get(ex.theme, "giant"), nar)
	life = Life.new()
	ex.add_child(life)
	life.setup(ex, z - BACK, nar, str(run.site.port), visual_site, str(run.card))
	_place()
	_build_controls(nar)


func _build_controls(nar: bool) -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UISkin.plate(nar))
	plate.position = Vector2(14, 12)
	add_child(plate)
	head = Label.new()
	if L.title_font:
		head.add_theme_font_override("font", L.title_font)
	head.add_theme_font_size_override("font_size", 16 if nar else 24)
	head.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
	var pv := VBoxContainer.new()   # 무엇을 하러 왔나 · 몇 걸음 남았나 · 무엇을 얻나를 그림으로(오너 2026-12-27 22:49)
	pv.add_theme_constant_override("separation", 4)
	plate.add_child(pv)
	pv.add_child(head)
	steps = Control.new()
	steps.custom_minimum_size = Vector2((stages + 1 + int(_guarded())) * (34.0 if nar else 48.0), 26 if nar else 38)
	steps.draw.connect(_draw_steps)
	pv.add_child(steps)
	pv.add_child(UISkin.facts(_gains(), true))
	if tidal: _build_tide_ui(pv)
	var col := VBoxContainer.new()   # 오른쪽 가운데(화면 아래 고정 버튼 없음)
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 0.40
	col.anchor_bottom = 0.40
	col.offset_left = -(190 if nar else 270)
	col.offset_right = -(14 if nar else 26)
	var ratio := UISkin.menu_touch_ratio() if tidal else 1.0
	if tidal:
		col.offset_left = -188 * ratio
		col.offset_right = -12 * ratio
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	go = UISkin.button("", "gold", Vector2(0, 48 * ratio if tidal else (48 if nar else 70)))
	if tidal: go.add_theme_font_size_override("font_size", ceili(15 * ratio))
	go.pressed.connect(_go)
	col.add_child(go)
	back_btn = UISkin.button(L.t("EX_BACK"), "paper", Vector2(0, 44 * ratio if tidal else (42 if nar else 56)))
	if tidal: back_btn.add_theme_font_size_override("font_size", ceili(15 * ratio))
	back_btn.pressed.connect(func(): finished.emit({}); queue_free())
	col.add_child(back_btn)
	_labels()

var steps: Control
func _guarded() -> bool: return int(run.site.get("minLevel", 1)) >= 1 and not GameState.no_fight

func _gains() -> Array:   # 얻을 수 있는 것: 지식카드(찾을 확률)와 이 탐험지를 부탁한 의뢰의 보상
	var out: Array = [["gem", L.t("EX_CARD") + " %d%%" % int(round(GameState.explore_chance(str(run.card)) * 100.0))]]
	for row in GameState.quest_board():
		var q: Dictionary = row.q
		if row.active and str(q.get("exploreSite", "")) == str(run.site.get("id", "-")):
			out.append(["quest", GameState.Quests.text(q, "name")])
			if int(q.rewardCoins) > 0: out.append(["coin", "+%d" % int(q.rewardCoins)])
			if int(q.rewardFame) > 0: out.append(["star", "+%d" % int(q.rewardFame)])
			break
	return out

func _draw_steps() -> void:   # 깃발 = 걷기, 칼 = 싸움, 돋보기 = 조사. 지난 것은 금빛, 지금은 고리
	var h := steps.size.y
	var w := 34.0 if UISkin.small() else 48.0
	var l: Array = []
	for i in stages: l.append("flag")
	if _guarded(): l.append("swords")
	l.append("find")
	var at := stage - 1
	if stage >= stages: at = stages - 1 + (1 if war != null or fought else 0) + (1 if fought and war == null and _guarded() else 0)
	for i in l.size():
		var c := Vector2(w * (i + 0.5), h * 0.5)
		if i > 0: steps.draw_line(c - Vector2(w * 0.72, 0), c - Vector2(w * 0.32, 0), Color(1.0, 0.80, 0.40) if i <= at else Color(0.55, 0.48, 0.38, 0.8), 2.0)
		if i == at: steps.draw_circle(c, h * 0.50, Color(1.0, 0.76, 0.30, 0.34 + 0.12 * sin(t * 4.0)))
		steps.draw_texture_rect(UISkin.icon(l[i]), Rect2(c - Vector2.ONE * h * 0.38, Vector2.ONE * h * 0.76), false, Color.WHITE if i <= at else Color(0.55, 0.52, 0.50, 0.75))


func _labels() -> void:
	head.text = GameState.Life.tidal_word("title") if tidal else str(run.site.name)
	go.text = L.t("EX_SEARCH") if stage >= stages else L.t("EX_NEXT")
	go.icon = UISkin.icon("find" if stage >= stages else "flag")
	if tidal: _update_tide()


func _place() -> void:
	var x: float = ex.path_x(z)
	var y: float = maxf(ex.ground(x, z), ex.ground(x, z - 1.0))
	cam.position = Vector3(x + 0.95, y + 2.15 + sin(t * 7.0) * 0.020 * clampf(absf(goal_z - z), 0.0, 1.0), z)
	var look := Vector3(ex.path_x(z - 16.0) - (4.0 if stage >= stages else 1.2), y + 1.55, z - 16.0)
	if tidal:
		look = look.lerp(Vector3(ex.path_x(z - 9.0) - 7.5, y + 0.2, z - 9.0), tide_camera_blend)
	cam.look_at(look)
	cam.rotation.z += sin(t * 0.7) * 0.004


func _build_tide_ui(pv: VBoxContainer) -> void:
	var ratio := UISkin.menu_touch_ratio()
	var tide_row := HBoxContainer.new()
	tide_row.add_theme_constant_override("separation", ceili(6 * ratio))
	pv.add_child(tide_row)
	tide_art = TextureRect.new()
	tide_art.name = "TidalOysterArt"
	tide_art.texture = Explore.art(GameState.Life.TIDAL_CARD)
	tide_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tide_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tide_art.custom_minimum_size = Vector2(44, 54) * ratio
	tide_row.add_child(tide_art)
	var tide_col := VBoxContainer.new()
	tide_row.add_child(tide_col)
	tide_status = Label.new()
	tide_status.name = "TidalStatus"
	tide_status.add_theme_font_size_override("font_size", ceili(16 * ratio))
	tide_status.add_theme_color_override("font_color", Color("fff0ce"))
	tide_col.add_child(tide_status)
	tide_meter = ProgressBar.new()
	tide_meter.name = "TidalWaterMeter"
	tide_meter.max_value = 1.0
	tide_meter.show_percentage = false
	tide_meter.custom_minimum_size = Vector2(96, 10) * ratio
	tide_col.add_child(tide_meter)

func _tidal_at_shore() -> bool:
	return tidal and stage >= stages and (fought or not _guarded()) and war == null and is_instance_valid(life) and is_instance_valid(life.hero) and life.hero.position.z <= goal_z - BACK + 0.85

func _update_tide() -> void:
	if not is_instance_valid(tide_status): return
	var shore := _tidal_at_shore()
	var phase: Dictionary = GameState.Life.tidal_phase(tide_elapsed)
	var available: bool = shore and phase.can_search
	if shore:
		var mz: float = life.hero.position.z - 1.0
		ex.move_tidal_marker(mz)
	ex.set_tidal(float(phase.height), available)
	tide_meter.value = float(phase.height)
	tide_art.modulate.a = 1.0 if available else 0.38
	tide_status.text = GameState.Life.tidal_word(str(phase.key)) + (" · %ds" % ceili(phase.wait) if shore else "")
	if busy: return
	if not fought and _guarded():
		go.disabled = false
		return
	go.disabled = not available
	go.text = GameState.Life.tidal_word("search" if available else ("wait" if shore else "near"))

func _process(delta: float) -> void:
	t += delta
	if tidal:
		var shore := _tidal_at_shore()
		tide_camera_blend = lerpf(tide_camera_blend, 1.0 if shore else 0.0, 1.0-exp(-3.8*delta))
		if shore: tide_elapsed += maxf(delta, 0.0)
		tide_tick += delta
		if tide_tick >= 0.1:
			tide_tick = 0.0
			_update_tide()
	if war == null and steps and steps.is_visible_in_tree(): steps.queue_redraw()
	if ex and war == null:
		life.goal = goal_z - BACK
		z = lerpf(z, life.hero.position.z + BACK, 1.0 - exp(-4.0 * delta))   # 주인공을 부드럽게 따라간다
		_place()
		ex.wild.part(0, life.hero.position, 0.9, clampf(absf(goal_z - z), 0.35, 1.0))
		if life.dog: ex.wild.part(1, life.dog.position, 0.6, 0.7)


func _go() -> void:
	if busy:
		return
	if stage < stages:
		stage += 1
		goal_z = 8.0 - (22.0 / stages) * (stage - 1)
		_labels()
		life.stage(goal_z - BACK)
		ex.wild.startle(Vector3(ex.path_x(z - 16.0) + 5.0, 0, z - 16.0))   # 발소리에 새가 날아오른다
		return
	if not fought and int(run.site.get("minLevel", 1)) >= 1 and not GameState.no_fight:   # 원본: 탐험지 위험도 = minLevel
		_fight()
		return
	if tidal and (not _tidal_at_shore() or not GameState.Life.tidal_phase(tide_elapsed).can_search): return
	var tide_started := tide_elapsed
	busy = true
	go.disabled = true
	back_btn.disabled = true
	await get_tree().create_timer(life.search()).timeout   # 숙여 살피고 주워 든다
	if not is_inside_tree(): return
	life.rest()
	var out: Dictionary = GameState.Life.tidal_finish(run, tide_started, tide_elapsed, func(): return randf()) if tidal else GameState.explore_finish(run, func(): return randf())
	if out.is_empty():
		busy = false
		back_btn.disabled = false
		_update_tide()
		return
	go.disabled = true
	back_btn.disabled = true
	var rw = load("res://scripts/reward_scene.gd").new()
	add_child(rw)
	if out.card != "":
		var c: Dictionary = GameState.card_def(out.card)
		var why := Explore.why_at(out.card, str(run.site.name))
		if tidal:
			var guide: Dictionary = GameState.Life.FishKnowledge.guide([str(out.card)], true)
			if not guide.is_empty(): why += "\n" + str(guide.get("hint", ""))
		rw.play({"title": L.t("RW_FOUND"), "name": GameState.card_name(out.card), "rarity": str(c.rarity), "field": str(c.get("field", "")), "rarity_name": GameState.rarity_name(str(c.rarity)), "desc": GameState.card_desc(out.card),
			"icon": Explore.art(out.card), "why": why, "coins": out.coins, "fame": out.fame, "xp": out.xp})
	else:
		rw.play({"title": L.t("EX_FAIL"), "xp": out.xp, "button": L.t("EX_DONE")})
	rw.closed.connect(func(): finished.emit(out); queue_free())


## 마지막 구역의 길목: 이기면 조사로, 지면 빈손으로 돌아간다(원본: 졌을 때 정산·소모 없음)
func _fight() -> void:
	busy = true
	fought = true
	go.get_parent().visible = false
	head.get_parent().visible = false
	var zc := z - 9.0
	life.alarm(life.hero.position)
	var from: Dictionary = life.places()
	life.hand_over(true)
	war = load("res://scripts/land_battle.gd").new()
	war.beast = str(run.get("beast", ""))
	add_child(war)
	war.open(ex, cam, Vector3(ex.path_x(zc), 0, zc), int(run.site.get("minLevel", 1)), str(run.site.port), FIGHT.get(ex.theme, "giant"))
	war.start_from(from)
	war.ended.connect(func(win: bool):
		life.back_from(war)
		if tidal: goal_z = minf(goal_z, life.hero.position.z + BACK)
		war.close()
		war = null
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		cam.fov = 60.0
		if not win:
			finished.emit({})
			queue_free()
			return
		busy = false
		go.get_parent().visible = true
		head.get_parent().visible = true
		_labels())


## 야외 장면 하나(하늘·해·안개)를 담는 화면. 탐험·사냥이 같이 쓴다.
static func world(parent: Control) -> SubViewport:
	var nar := UISkin.small()
	var box := SubViewportContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.stretch_shrink = 1
	box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # 폰에서 네모 점으로 깨져 보이던 것
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load("res://scripts/quiet.gd").sharp(box, true)
	parent.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	if DisplayServer.get_name() != "headless" and OS.has_environment("DRAFT"): vp.msaa_3d = Viewport.MSAA_DISABLED   # 촬영 초벌
	else: vp.msaa_3d = Viewport.MSAA_2X   # 풀·나뭇잎 가장자리가 톱니로 깨지지 않게
	box.add_child(vp)
	var oil := ColorRect.new()   # 실사 마감: 붓결은 거의 없이 색·명암만 정리(오너 2026-12-26 "너무 유화야·과해")
	oil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var om := ShaderMaterial.new()
	om.shader = load("res://shaders/grade.gdshader")
	om.set_shader_parameter("outdoor_soft", true)
	om.set_shader_parameter("paint", 0.0 if nar else 0.10)
	om.set_shader_parameter("reach", 2)
	om.set_shader_parameter("contrast", 1.05)
	om.set_shader_parameter("saturation", 0.86)
	oil.material = om
	oil.visible = load("res://scripts/quiet.gd").gfx() != "minimum"
	parent.add_child(oil)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_clouds.gdshader")
	sm.set_shader_parameter("outdoor_soft", true)
	sm.set_shader_parameter("fair", load("res://assets/env/sky_sunny.webp"))
	sm.set_shader_parameter("rain", load("res://assets/env/sky_rain.webp"))
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.77, 0.84)
	env.fog_density = 0.0028
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 130, 0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 1.55
	sun.shadow_enabled = not nar
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	vp.add_child(sun)
	load("res://scripts/quiet.gd").hush(parent, vp)
	return vp
