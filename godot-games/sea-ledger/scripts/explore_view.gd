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
var fought := false
var war: Control
var lair: Node3D
const FIGHT := {"site": "looter", "min": "mine", "zoo": "wolves", "bot": "bandit", "relic": "looter"}   # 발견 종류 → 길목의 적
const Life = preload("res://scripts/explore_life.gd")
var life: Node3D            # 함께 걷는 주인공·개·동료와 그 땅의 짐승
const BACK := 4.6          # 카메라가 주인공 뒤로 물러난 거리


func open(r: Dictionary) -> void:
	run = r
	stages = clampi(int(run.site.days), 1, 3)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var nar := UISkin.small()
	var vp := world(self)
	ex = Scene.new()
	vp.add_child(ex)
	var ze := 8.0 - (22.0 / stages) * (stages - 1) - 9.0
	ex.glade = Vector3(ex.path_x(ze), 0, ze)
	ex.build(run.site, Land.spec(str(run.site.port)), true if nar else false, str(run.card))
	cam = Camera3D.new()
	cam.fov = 60.0
	vp.add_child(cam)
	if int(run.site.get("minLevel", 1)) >= 1:   # 길목을 차지한 적의 자리가 멀리서부터 보인다
		lair = load("res://scripts/lair.gd").new()
		ex.add_child(lair)
		lair.build(ex, Vector3(ex.path_x(ze), 0, ze), FIGHT.get(ex.theme, "giant"), nar)
	life = Life.new()
	ex.add_child(life)
	life.setup(ex, z - BACK, nar, str(run.site.port))
	_place()
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UISkin.plate(nar))
	plate.position = Vector2(14, 12)
	add_child(plate)
	head = Label.new()
	if L.title_font:
		head.add_theme_font_override("font", L.title_font)
	head.add_theme_font_size_override("font_size", 16 if nar else 24)
	head.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
	plate.add_child(head)
	var col := VBoxContainer.new()   # 오른쪽 가운데(화면 아래 고정 버튼 없음)
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 0.40
	col.anchor_bottom = 0.40
	col.offset_left = -(190 if nar else 270)
	col.offset_right = -(14 if nar else 26)
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	go = UISkin.button("", "gold", Vector2(0, 48 if nar else 70))
	go.pressed.connect(_go)
	col.add_child(go)
	back_btn = UISkin.button(L.t("EX_BACK"), "paper", Vector2(0, 42 if nar else 56))
	back_btn.pressed.connect(func(): finished.emit({}); queue_free())
	col.add_child(back_btn)
	_labels()


func _labels() -> void:
	head.text = L.t("EX_STAGE", {"name": str(run.site.name), "a": stage, "b": stages})
	go.text = L.t("EX_SEARCH") if stage >= stages else L.t("EX_NEXT")
	go.icon = UISkin.icon("find" if stage >= stages else "flag")


func _place() -> void:
	var x: float = ex.path_x(z)
	var y: float = maxf(ex.ground(x, z), ex.ground(x, z - 1.0))
	cam.position = Vector3(x + 0.95, y + 2.15 + sin(t * 7.0) * 0.020 * clampf(absf(goal_z - z), 0.0, 1.0), z)
	var look := Vector3(ex.path_x(z - 16.0) - (4.0 if stage >= stages else 1.2), y + 1.55, z - 16.0)
	cam.look_at(look)
	cam.rotation.z += sin(t * 0.7) * 0.004


func _process(delta: float) -> void:
	t += delta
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
	busy = true
	go.disabled = true
	back_btn.disabled = true
	await get_tree().create_timer(life.search()).timeout   # 숙여 살피고 주워 든다
	if not is_inside_tree(): return
	life.rest()
	var out: Dictionary = GameState.explore_finish(run, func(): return randf())
	go.disabled = true
	back_btn.disabled = true
	var rw = load("res://scripts/reward_scene.gd").new()
	add_child(rw)
	if out.card != "":
		var c: Dictionary = GameState.card_def(out.card)
		rw.play({"title": L.t("RW_FOUND"), "name": GameState.card_name(out.card), "rarity": str(c.rarity), "field": str(c.get("field", "")), "rarity_name": GameState.rarity_name(str(c.rarity)), "desc": GameState.card_desc(out.card),
			"icon": Explore.art(out.card), "why": Explore.why_at(out.card, str(run.site.name)), "coins": out.coins, "fame": out.fame, "xp": out.xp})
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
	parent.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if nar else Viewport.MSAA_2X
	box.add_child(vp)
	var oil := ColorRect.new()   # 실사 마감: 붓결은 거의 없이 색·명암만 정리(오너 2026-12-26 "너무 유화야·과해")
	oil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var om := ShaderMaterial.new()
	om.shader = load("res://shaders/grade.gdshader")
	om.set_shader_parameter("paint", 0.0 if nar else 0.10)
	om.set_shader_parameter("reach", 2)
	om.set_shader_parameter("contrast", 1.05)
	om.set_shader_parameter("saturation", 0.86)
	oil.material = om
	parent.add_child(oil)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_clouds.gdshader")
	sm.set_shader_parameter("fair", load("res://assets/env/sky_sunny.webp"))
	sm.set_shader_parameter("rain", load("res://assets/env/sky_rain.webp"))
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.74, 0.80)
	env.fog_density = 0.0042
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 130, 0)
	sun.light_color = Color(1.0, 0.86, 0.64)
	sun.light_energy = 2.1
	sun.shadow_enabled = not nar
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	vp.add_child(sun)
	load("res://scripts/quiet.gd").hush(parent, vp)
	return vp
