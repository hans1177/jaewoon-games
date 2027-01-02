extends Control
## 직접 하는 생활 활동: 농사(심기·돌보기·거두기) · 과수원 · 공방 · 요리. 주인공이 실제로 움직이고, 손맛(박자)은 품질 연출에만 쓴다.
## 값·보상은 끝난 뒤 job.done 이 scripts/life.gd 규칙으로만 처리한다. 도중에 그만두면 아무것도 쓰지 않는다.
signal finished(result: Dictionary)

const View = preload("res://scripts/explore_view.gd")
const Scene = preload("res://scripts/explore_scene.gd")
const Land = preload("res://scripts/port_land.gd")
const Arch = preload("res://scripts/port_arch.gd")
const Human = preload("res://scripts/human.gd")
const Look = preload("res://scripts/captain_look.gd")
const Folk = preload("res://scripts/port_folk.gd")
const Detail = preload("res://scripts/life_detail.gd")
const SkillVfx = preload("res://scripts/skill_vfx.gd")
const VfxQuality = preload("res://scripts/quiet.gd")
const GAP := 1.05          # 포기 사이

var job: Dictionary        # {kind: plant|tend|harvest|orchard|craft|cook, good, title, life: harvest|craft|cook, done: Callable}
var vp: SubViewport
var stage: Node3D
var ex: Node3D
var cam: Camera3D
var man: Node3D
var hud: Control
var beats: Array = []      # {kind: ring|hold|stir, at: Vector3, anim}
var at := -1
var ring := 0.0            # 1 = 딱 맞는 순간
var speed := 1.0
var wait := 0.8
var held := false
var fill := 0.0
var turned := 0.0
var last_a := 0.0
var combo := 0
var best := 0
var score := 0.0
var flash := ""
var flash_t := 0.0
var flash_c := Color.WHITE
var t := 0.0
var over := false
var origin := Vector3.ZERO
var plants: Array = []     # 포기마다 Node3D
var basket: Node3D
var product: Node3D
var pour: CPUParticles3D
var embers: CPUParticles3D
var cam_to := Vector3.ZERO
var cam_look := Vector3.ZERO
var shake := 0.0
var rng := RandomNumberGenerator.new()
var small := false
const Play = preload("res://scripts/work_play.gd")
var play: Play             # 과수원·공방: 손으로 하는 놀이(work_play.gd)
var hang: Array = []       # 나무에 달린 열매
var tree_node: Node3D
var tree_at := Vector3.ZERO
var auto := false          # 촬영·시험: 스스로 한다
static var _mats := {}


func open(j: Dictionary) -> void:
	job = j
	rng.seed = hash(str(j.good) + str(j.kind) + GameState.port_id)
	small = UISkin.small()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = View.world(self)
	stage = Node3D.new()
	vp.add_child(stage)
	cam = Camera3D.new()
	cam.fov = 40.0
	vp.add_child(cam)
	match str(j.kind):
		"craft": _workshop()
		"cook": _kitchen()
		_: _field()
	var l: Dictionary = Look.clean(GameState.saga.get("look", {}))
	if l.is_empty(): l = Human.for_nation(GameState.nation_id)
	l.arms = ""
	man = Human.new()
	stage.add_child(man)
	man.build(l)
	man.play("idle", 0.0)
	if pals: pals.watch = man
	_beats()
	_stand(0, true)
	_lamp(origin + Vector3(1.5, 3.2, -4.5), Color(1.0, 0.93, 0.84), 1.6 if j.kind in ["craft", "cook"] else 0.9, 12.0)
	if j.kind in ["craft", "cook"]: _lamp(Vector3(-0.7, 1.35, -2.4), Color(1.0, 0.90, 0.78), 1.5, 4.5)   # 고개 숙인 얼굴이 어둡지 않게
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var quit := UISkin.button(L.t("LF_STOP"), "paper", Vector2(110, 52 if small else 54))
	quit.anchor_left = 1.0
	quit.anchor_right = 1.0
	quit.offset_left = -126
	quit.offset_right = -14
	quit.offset_top = 12
	quit.pressed.connect(func():
		if over: return
		over = true
		finished.emit({})
		queue_free())
	add_child(quit)
	cam.position = cam_to + Vector3(0.6, 0.5, -1.4)
	cam.look_at(cam_look)


# ---------- 할 일 ----------
func _beats() -> void:
	var k := str(job.kind)
	match k:
		"plant", "harvest":
			for i in 8: beats.append({"kind": "ring", "at": _spot(i) + Vector3(0, 0.1 if k == "plant" else 0.55, 0), "i": i, "anim": "farm_seed" if k == "plant" else ("dig" if str(job.good) == "potato" else "farm_harvest")})
		"tend":
			for i in 8: beats.append({"kind": "hold", "at": _spot(i) + Vector3(0, 0.35, 0), "i": i, "anim": "farm_water"})
		"orchard", "craft":
			at = 0
			play = Play.new()
			play.setup(self, "fruit" if k == "orchard" else Play.kind_of(str(job.good)), str(job.good), int(job.get("lesson", 0)) > 0)
			for i in play.rounds: beats.append({"kind": "play", "at": origin, "i": 0, "anim": ""})
			return
		"cook":
			for i in 8: beats.append({"kind": "stir" if i in [0, 4] else "ring", "at": origin + Vector3(0, 1.0, -0.72), "i": i, "anim": "cook"})
	if int(job.get("lesson", 0)) > 0: beats = beats.slice(0, int(job.lesson))   # 배우는 판은 짧게

func _spot(i: int) -> Vector3:
	var x := origin.x + (i - 3.5) * GAP
	return Vector3(x, _soil_y(x, origin.z), origin.z)

func _stand(i: int, now := false) -> void:
	var p := origin + Vector3(0, 0, 0.55)
	if job.kind in ["plant", "harvest", "tend"]:
		p = _spot(i) + Vector3(0.12, 0, 0.62)
	elif job.kind == "orchard":
		p = Vector3(beats[i].at.x * 0.55 + origin.x * 0.45, 0, origin.z - 0.9)
		p.y = ex.ground(p.x, p.z)
	if now or not job.kind in ["plant", "harvest", "tend", "orchard"]:
		man.position = p
		man.rotation.y = PI if job.kind != "orchard" else PI * 0.72
	else:
		var far := man.position.distance_to(p)
		var go := p - man.position
		man.rotation.y = atan2(go.x, go.z)
		man.play("walk", 0.15)
		var tw := create_tween()
		tw.tween_property(man, "position", p, clampf(far / 1.9, 0.25, 0.75))
		tw.tween_property(man, "rotation:y", PI if job.kind != "orchard" else PI * 0.72, 0.12)
		tw.tween_callback(func(): man.play("idle", 0.2))

func _next() -> void:
	at += 1
	if at >= beats.size():
		_finish()
		return
	var b: Dictionary = beats[at]
	ring = 0.0
	fill = 0.0
	turned = 0.0
	held = false
	speed = 1.0 / lerpf(1.35, 0.95, at / float(beats.size()))
	if at > 0: _stand(int(b.i))

## 놀이(work_play)가 부르는 것들: 한 판 점수 · 이어서 n번 · 말 · 소리 나는 조각
func mark(q: float) -> void:
	score += q
	say("WV_PERFECT" if q >= 0.93 else ("WV_GOOD" if q >= 0.6 else "WV_MISS"), q)
	at += 1
	if at >= beats.size(): _finish()

func streak(q: float) -> void:
	combo = combo + 1 if q >= 0.6 else 0
	best = maxi(best, combo)
	var pr := Detail.praise(combo)
	if pr != "" and combo in [4, 8, 12, 16]:
		flash = pr
		flash_c = Color(1.0, 0.86, 0.42)
		flash_t = 0.9

func say(key: String, q: float) -> void:
	flash = L.t(key)
	flash_c = Color(1.0, 0.86, 0.42) if q >= 0.93 else (Color(0.86, 0.93, 0.80) if q >= 0.6 else Color(0.85, 0.60, 0.48))
	flash_t = 0.9

func leaves(p: Vector3) -> void: _leaves(p)
func dust(p: Vector3, c: Color) -> void: _dust(p, c)
func splash(p: Vector3, c: Color) -> void: _splash(p, c)
func sparks(p: Vector3, q: float) -> void: _sparks(p, q)
func slab(tex: String, c: Color, k: float) -> StandardMaterial3D: return _slab_mat(tex, c, k)
func lamp(p: Vector3, c: Color, e: float, r: float) -> OmniLight3D: return _lamp(p, c, e, r)

func _judge(q: float) -> void:
	if wait > 0.0 or over: return
	var b: Dictionary = beats[at]
	score += q
	if q >= 0.6:
		combo += 1
		best = maxi(best, combo)
	else: combo = 0
	flash_c = Color(1.0, 0.86, 0.42) if q >= 1.0 else (Color(0.86, 0.93, 0.80) if q >= 0.6 else Color(0.85, 0.60, 0.48))
	flash = L.t("WV_PERFECT" if q >= 1.0 else ("WV_GOOD" if q >= 0.6 else "WV_MISS"))
	var pr := Detail.praise(combo)
	if pr != "" and combo in [4, 6, 8]: flash = pr
	flash_t = 0.9
	if b.kind != "hold": man.play(str(b.anim), 0.18)
	if str(b.anim).begins_with("farm") or b.anim == "give": man.pace = 1.7
	var hit := {"farm_seed": 0.62, "farm_harvest": 0.55, "give": 0.42, "plant": 0.40, "dig": 0.42, "pickup": 0.34, "chop": 0.36, "hammer": 0.20, "cook": 0.15}.get(str(b.anim), 0.3) as float
	get_tree().create_timer(hit).timeout.connect(_effect.bind(at, q))
	wait = {"cook": 0.6}.get(str(job.kind), 1.5)

## 손이 닿는 순간 벌어지는 일
func _effect(n: int, q: float) -> void:
	if not is_inside_tree(): return
	var b: Dictionary = beats[n]
	var i := int(b.i)
	match str(job.kind):
		"plant":
			_dust(_spot(i), Color(0.34, 0.23, 0.14))
			Sfx.play("flop", -8.0, 0.8 + rng.randf() * 0.2)
			var c := _crop(str(job.good), 0)
			stage.add_child(c)
			c.position = _spot(i)
			c.scale = Vector3.ONE * 0.05
			c.create_tween().tween_property(c, "scale", Vector3.ONE * (0.85 + 0.35 * q), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_skill_vfx("plant_success", _spot(i) + Vector3(0, 0.10, 0), q, n)
		"tend":
			var c: Node3D = plants[i]
			var tw := c.create_tween()
			tw.tween_property(c, "scale", c.scale * Vector3(0.96, 1.10 + 0.08 * q, 0.96), 0.35)
			tw.tween_property(c, "scale", c.scale * 1.07, 0.5).set_trans(Tween.TRANS_BACK)
			_wet(_spot(i))
			_skill_vfx("watering_success", _spot(i) + Vector3(0, 0.16, 0), q, n)
		"harvest":
			_dust(_spot(i), Color(0.42, 0.33, 0.18))
			Sfx.play("whoosh", -8.0, 1.1 + 0.05 * combo)
			var c: Node3D = plants[i]
			var tw := c.create_tween()
			tw.tween_property(c, "rotation:x", 1.2, 0.22).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(c, "scale", c.scale * 0.35, 0.25)
			tw.tween_callback(c.queue_free)
			for k in (2 if q < 1.0 else 3): _fly(_yield_mesh(), _spot(i) + Vector3(0, 0.3, 0), k * 0.07)
		"cook":
			if b.kind == "ring":
				Sfx.play("splash", -10.0, 1.3)
				_toss(i)
			else: Sfx.play("splash", -14.0, 0.9)

func _skill_vfx(id: String, at_: Vector3, q: float, n: int) -> void:
	var fx_settings := L._load_settings()
	var reduced := bool(fx_settings.get("reduced_motion", false)) or bool(fx_settings.get("reduce_motion", false))
	SkillVfx.spawn(stage, at_, id, q, small, VfxQuality.gfx(), reduced, hash(str(job.good) + ":" + str(n)))

func _finish() -> void:
	if over: return
	over = true
	man.play("idle", 0.3)
	if play and product:
		play.node.visible = false
		product.visible = true
		product.scale = Vector3.ONE * 0.2
		product.create_tween().tween_property(product, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var before: Dictionary = (GameState.Life.log_().get(str(job.life), {}) as Dictionary).duplicate()
	var r: Array = (job.done as Callable).call()
	var ok := score / beats.size()
	var g := 3 if ok >= 0.85 else (2 if ok >= 0.6 else 1)
	if int(GameState.Life.rank(str(job.life)).i) >= 2: g = maxi(g, 2)   # 장인의 손은 보통 아래로 떨어지지 않는다(원판 gradeFloor)
	var lines: Array = [L.t("WV_G%d" % g) + " " + "★".repeat(g) + "☆".repeat(3 - g), L.t("WV_COMBO", {"n": best})]
	var notes: Array = Detail.notes(str(job.life), before)
	Sfx.play("win")
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(small))
	for side in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]: p.set(side, 0.5)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4 if small else 8)
	v.custom_minimum_size.x = 330 if small else 470
	p.add_child(v)
	for q in [[str(job.title), 20 if small else 30, Color(0.45, 0.22, 0.06)], ["  ·  ".join(lines), 15 if small else 20, Color(0.60, 0.38, 0.06)], [L.t(str(r[0]), r[1]) if str(r[0]) != "" else "", 15 if small else 19, Color(0.20, 0.34, 0.18)],
		["\n".join(notes.filter(func(s): return s != "")), 13 if small else 16, Color(0.36, 0.26, 0.15)]]:
		if str(q[0]) == "": continue
		var l := Label.new()
		l.text = str(q[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", q[1])
		l.add_theme_color_override("font_color", q[2])
		if q[1] >= 20 and L.title_font and v.get_child_count() == 0: l.add_theme_font_override("font", L.title_font)
		v.add_child(l)
	var b := UISkin.button(L.t("EX_DONE"), "gold", Vector2(200, 52 if small else 58))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		finished.emit({"r": r, "grade": g})
		queue_free())
	v.add_child(b)
	p.scale = Vector2(0.9, 0.9)
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------- 손맛 ----------
func _process(d: float) -> void:
	t += d
	flash_t = maxf(0.0, flash_t - d)
	shake = move_toward(shake, 0.0, d * 0.12)
	var side := (man.position.x - origin.x) * 0.55 if job.kind in ["plant", "harvest", "tend"] else 0.0
	var goal := cam_to + Vector3(side, 0.05 * sin(t * 0.5), 0)
	cam.position = cam.position.lerp(goal, 1.0 - exp(-2.4 * d)) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * shake
	cam.look_at(cam_look + Vector3(side, 0, 0))
	hud.queue_redraw()
	if pour: pour.emitting = held and at >= 0 and at < beats.size() and beats[at].kind == "hold"
	if over: return
	if play:
		play.step(minf(d, 0.05))
		return
	if wait > 0.0:
		wait -= d
		if wait <= 0.0: _next()
		return
	var b: Dictionary = beats[at]
	match str(b.kind):
		"ring":
			ring += d * speed
			if auto and ring >= 0.99: _press()
			elif ring > 1.45: _judge(0.2)
		"hold":
			if auto: held = true
			if held:
				if man._state != "farm_water": man.play("farm_water", 0.25)
				pour.global_position = Vector3(b.at.x + 0.05, b.at.y + 0.62, b.at.z + 0.22)
				fill += d * 0.72 * (1.0 + 0.05 * at)
				if auto and fill >= 0.82: _release()
				elif fill >= 1.12: _release()
		"stir":
			ring += d
			if man._state != "cook": man.play("cook", 0.2)
			if auto: turned += d * 5.5
			if turned >= TAU * 2.0: _judge(1.0 if ring < 4.5 else 0.6)

func _press() -> void:
	if over or wait > 0.0 or at < 0: return
	var b: Dictionary = beats[at]
	if b.kind == "ring":
		if ring < 0.35: return
		var e := absf(ring - 1.0)
		_judge(1.0 if e < 0.10 else (0.6 if e < 0.26 else 0.2))
	elif b.kind == "hold": held = true

func _release() -> void:
	if not held: return
	held = false
	if over or wait > 0.0 or beats[at].kind != "hold": return
	_judge(1.0 if fill >= 0.70 and fill <= 0.94 else (0.6 if fill >= 0.5 and fill < 1.06 else 0.2))

func _gui_input(e: InputEvent) -> void:
	if play:
		if over: return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: play.press(e.position)
			else: play.release()
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: play.drag(e.position, e.relative)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press()
			last_a = (e.position - _screen_at()).angle()
		else: _release()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and at >= 0 and at < beats.size() and beats[at].kind == "stir" and wait <= 0.0:
		var a: float = (e.position - _screen_at()).angle()
		turned += minf(0.5, absf(angle_difference(last_a, a)))
		last_a = a

func _unhandled_key_input(e: InputEvent) -> void:
	if play:
		if over: return
		if e.keycode == KEY_SPACE and not e.is_echo():
			get_viewport().set_input_as_handled()
			if e.pressed: play.press(play.aim())
			else: play.release()
		elif e.pressed and e.keycode in [KEY_LEFT, KEY_RIGHT] and play.k == "fruit": play.drag(play.finger, Vector2(size.x * 0.12 * (1 if e.keycode == KEY_RIGHT else -1), 0))
		return
	if e.keycode == KEY_SPACE and not e.is_echo():
		get_viewport().set_input_as_handled()
		if e.pressed:
			_press()
			if at >= 0 and at < beats.size() and beats[at].kind == "stir" and wait <= 0.0: turned += 0.9
		else: _release()

func _screen_at() -> Vector2:
	if at < 0 or at >= beats.size(): return size * 0.5
	var p := cam.unproject_position(beats[at].at)
	return p * size / Vector2(vp.size)

func _draw_hud() -> void:
	var f: Font = L.title_font if L.title_font else get_theme_default_font()
	var fs := 20 if small else 30
	var c := Vector2(size.x * 0.5, 0)
	var say := func(s: String, y: float, z: int, col: Color):
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		hud.draw_string_outline(f, Vector2(c.x - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 7, Color(0.05, 0.03, 0.02, 0.75))
		hud.draw_string(f, Vector2(c.x - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, col)
	say.call(str(job.title), 30.0 if small else 46.0, fs, Color(0.98, 0.92, 0.78))
	if over: return
	for i in beats.size():   # 남은 일
		var p := Vector2(c.x + (i - (beats.size() - 1) * 0.5) * (17 if small else 24), 44.0 if small else 68.0)
		hud.draw_circle(p, 4.0 if small else 6.0, Color(0.05, 0.03, 0.02, 0.6))
		hud.draw_circle(p, 2.8 if small else 4.4, Color(0.95, 0.75, 0.32) if i < at else (Color(1, 1, 1) if i == at else Color(0.6, 0.56, 0.5, 0.6)))
	if flash_t > 0.0:
		var a := clampf(flash_t * 2.5, 0.0, 1.0)
		say.call(flash, size.y * 0.30 - (0.9 - flash_t) * 26.0, int(fs * 1.15), Color(flash_c, a))
	if play:
		play.draw(hud)
		if play.tip != "": say.call(L.t(play.tip), size.y - (18.0 if small else 34.0), 15 if small else 21, Color(0.96, 0.92, 0.84))
		return
	if wait > 0.0 or at < 0: return
	var b: Dictionary = beats[at]
	var p := _screen_at()
	var r := 26.0 if small else 40.0
	var tip := "WV_TAP"
	match str(b.kind):
		"ring":
			var near := clampf(1.0 - absf(ring - 1.0) * 3.0, 0.0, 1.0)
			hud.draw_arc(p, r, 0, TAU, 48, Color(0.05, 0.03, 0.02, 0.55), 7.0, true)
			hud.draw_arc(p, r, 0, TAU, 48, Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.80, 0.30), near), 3.5, true)
			hud.draw_circle(p, r - 5.0, Color(1.0, 0.78, 0.28, 0.10 + 0.30 * near))
			hud.draw_arc(p, r + maxf(0.0, 1.0 - ring) * r * 2.4, 0, TAU, 56, Color(1.0, 0.86, 0.48, clampf(ring * 2.0, 0.0, 0.95)), 3.0, true)
		"hold":
			tip = "WV_HOLD"
			hud.draw_arc(p, r, -PI * 0.5, PI * 1.5, 48, Color(0.05, 0.03, 0.02, 0.6), 11.0, true)
			hud.draw_arc(p, r, -PI * 0.5 + TAU * 0.70, -PI * 0.5 + TAU * 0.94, 20, Color(0.45, 0.80, 0.36), 9.0, true)
			if fill > 0.0: hud.draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, fill), 48, Color(0.50, 0.80, 0.98), 5.0, true)
		"stir":
			tip = "WV_STIR"
			hud.draw_arc(p, r * 1.6, 0, TAU, 56, Color(0.05, 0.03, 0.02, 0.5), 9.0, true)
			hud.draw_arc(p, r * 1.6, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, turned / (TAU * 2.0)), 56, Color(1.0, 0.76, 0.32), 5.0, true)
			var an := t * 3.2
			hud.draw_circle(p + Vector2.from_angle(an) * r * 1.6, 6.0 if small else 9.0, Color(1.0, 0.93, 0.76))
	say.call(L.t(tip), size.y - (18.0 if small else 34.0), 15 if small else 21, Color(0.96, 0.92, 0.84))


# ---------- 밭과 과수원 ----------
func _soil_y(x: float, z: float) -> float:
	return ex.ground(x, z) + 0.20

func _field() -> void:
	var spec: Dictionary = Land.spec(GameState.port_id).duplicate()
	ex = Scene.new()
	stage.add_child(ex)
	var orchard: bool = job.kind == "orchard" or bool(job.get("orchard", false))
	ex.build({"name": "field:" + GameState.port_id, "pool": ["bot_apple"], "land": {"form": "flat"}}, spec, small, "bot_apple")
	origin = Vector3(ex.path_x(0.0), 0, 0)
	origin.y = ex.ground(origin.x, 0.0)
	_clear(Rect2(origin.x - 6.2, -4.6, 12.4, 10.4))
	_mow(Rect2(origin.x - 6.4, 5.8, 12.8, 6.0))
	if job.kind == "orchard":
		_orchard()
		return
	# 이랑 다섯 줄: 가운데 줄이 오늘 할 일
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 96
	var nz := 120
	var X := func(i): return origin.x - 5.6 + 11.2 * i / nx
	var Z := func(j2): return -2.2 + 7.2 * j2 / nz
	var H := func(x: float, z: float) -> float:
		var edge := minf(minf(x - (origin.x - 5.6), origin.x + 5.6 - x), minf(z + 2.2, 5.0 - z))
		var lump: float = ex.nz.get_noise_2d(x * 90.0, z * 90.0) * 0.035 + ex.nz.get_noise_2d(x * 260.0, z * 260.0) * 0.020
		return ex.ground(x, z) + 0.12 + 0.085 * (0.5 + 0.5 * cos((z - 0.0) * TAU / 1.2)) * smoothstep(0.0, 0.5, edge) + lump * smoothstep(0.0, 0.3, edge) - 0.30 * (1.0 - smoothstep(0.0, 0.35, edge))
	for i in nx + 1:
		for j2 in nz + 1:
			var x: float = X.call(i)
			var z: float = Z.call(j2)
			var y: float = H.call(x, z)
			var e := 0.05
			s.set_normal(Vector3(H.call(x - e, z) - H.call(x + e, z), 2.0 * e, H.call(x, z - e) - H.call(x, z + e)).normalized())
			var k: float = 0.78 + 0.30 * (0.5 + 0.5 * cos(z * TAU / 1.2)) + 0.25 * ex.nz.get_noise_2d(x * 40.0, z * 40.0)
			s.set_color(Color(0.30 * k, 0.205 * k, 0.135 * k))
			s.set_uv(Vector2(x, z) * 0.6)
			s.add_vertex(Vector3(x, y, z))
	for i in nx:
		for j2 in nz:
			var a := i * (nz + 1) + j2
			for q in [a, a + nz + 1, a + 1, a + 1, a + nz + 1, a + nz + 2]: s.add_index(q)
	var soil := StandardMaterial3D.new()
	soil.vertex_color_use_as_albedo = true
	soil.vertex_color_is_srgb = true
	soil.albedo_texture = load("res://assets/env/one_plaster.webp")
	soil.albedo_color = Color(1.05, 1.0, 0.96)
	soil.normal_enabled = true
	soil.normal_texture = load("res://assets/env/one_stone_n.webp")
	soil.normal_scale = 1.6
	soil.roughness = 0.97
	soil.cull_mode = BaseMaterial3D.CULL_DISABLED
	if str(job.good) == "rice": soil.albedo_color = Color(0.95, 0.95, 0.92)
	s.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = soil
	stage.add_child(mi)
	if str(job.good) == "rice": _paddy()
	var st: int = {"plant": -1, "tend": 1, "harvest": 2}[str(job.kind)]
	for r in range(-1, 5):
		if r < 0 and job.kind != "plant": continue
		for i in 9:
			var x := origin.x + (i - 3.5) * GAP + rng.randf_range(-0.07, 0.07)
			var z := r * 1.2
			if r == 0:
				if st >= 0 and i < 8:
					var c := _crop(str(job.good), st)
					stage.add_child(c)
					c.position = _spot(i)
					plants.append(c)
				continue
			if r < 0 or i > 8 or (job.kind == "plant" and r > 1): continue
			var c2 := _crop(str(job.good), maxi(0, st))
			stage.add_child(c2)
			c2.position = Vector3(x, _soil_y(x, z), z)
			c2.scale *= rng.randf_range(0.88, 1.1)
	_fence(-6.1, 6.1, 5.6)
	_pasture(Rect2(origin.x - 5.5, 6.4, 11.0, 4.6))
	basket = _basket()
	stage.add_child(basket)
	basket.position = Vector3(origin.x + 4.9, _soil_y(origin.x + 4.9, -1.1), -1.1)
	pour = _particles(70, 0.45, Color(0.72, 0.88, 1.0, 0.85), 0.016)
	pour.direction = Vector3(0, -1, -0.15)
	pour.gravity = Vector3(0, -7, 0)
	stage.add_child(pour)
	cam_to = origin + Vector3(-0.9, 2.75, -5.9)
	cam_look = origin + Vector3(0.15, 0.72, 0.5)

## 울타리 너머 목장: 고장에 맞는 가축이 풀을 뜯고, 개나 고양이가 곁을 지킨다
func _pasture(r: Rect2, near := Vector2.INF) -> void:
	var L2 = load("res://scripts/livestock.gd")
	var herd: Node3D = L2.new()
	herd.rng.seed = rng.seed
	herd.pen = r
	herd.ground = ex.ground
	stage.add_child(herd)
	herd.watch = man
	var east := str(GameState.port(GameState.port_id).get("country", "")) in ["korea", "japan", "china"]
	var who: Array = ["cow", "goat", "cow"] if east else ["cow", "sheep", "sheep", "goat", "sheep"]
	if small: who = who.slice(0, 2)
	for i in who.size(): herd.add(who[i], r.position + Vector2(r.size.x * (i + 0.6) / who.size(), r.size.y * rng.randf_range(0.2, 0.8)), 4 if small else 9)
	pals = L2.new()
	pals.rng.seed = rng.seed + 3
	pals.ground = ex.ground
	pals.pen = Rect2(origin.x + 2.6, -2.6, 3.0, 1.4) if near == Vector2.INF else Rect2(near - Vector2(1.6, 1.0), Vector2(3.2, 1.6))
	stage.add_child(pals)
	pals.add("dog" if rng.randf() < 0.5 else "cat", pals.pen.get_center(), 5 if small else 12)

var pals: Node3D

## 밭 자리의 풀·바위를 치운다
func _clear(r: Rect2) -> void:
	for n in ex.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm == null: continue
		var g: Transform3D = (n as Node3D).transform
		for i in mm.instance_count:
			var x := mm.get_instance_transform(i)
			var p := g * x.origin
			if r.has_point(Vector2(p.x, p.z)): mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x.origin - Vector3(0, 50, 0)))

func _mow(r: Rect2) -> void:   # 뜯어 먹어 낮아진 풀밭
	for n in ex.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm == null: continue
		for i in mm.instance_count:
			var x := mm.get_instance_transform(i)
			var p: Vector3 = (n as Node3D).transform * x.origin
			if r.has_point(Vector2(p.x, p.z)): mm.set_instance_transform(i, Transform3D(x.basis * Basis.from_scale(Vector3(0.6, 0.28, 0.6)), x.origin))

func _paddy() -> void:   # 논물
	var q := PlaneMesh.new()
	q.size = Vector2(10.8, 6.8)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.20, 0.16, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.7
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = origin + Vector3(0, 0.165, 1.4)
	stage.add_child(mi)

func _fence(x0: float, x1: float, z: float) -> void:   # 통나무 울타리
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in 9:
		var x := origin.x + lerpf(x0, x1, i / 8.0)
		pts.append(Vector3(x, ex.ground(x, z), z + rng.randf_range(-0.08, 0.08)))
	for p in pts: Folk._tube(s, [p - Vector3(0, 0.2, 0), p + Vector3(rng.randf_range(-0.04, 0.04), 1.05, 0)], 0.06, Color("6d5640"), 8)
	for i in 8:
		for h in [0.45, 0.85]:
			Folk._tube(s, [pts[i] + Vector3(-0.12, h, -0.06), pts[i].lerp(pts[i + 1], 0.5) + Vector3(0, h - 0.03, -0.05), pts[i + 1] + Vector3(0.12, h + rng.randf_range(-0.05, 0.05), -0.06)], 0.045, Color("86694c"), 7)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = Folk._stuff_mat("cask")
	stage.add_child(mi)

static func _cmat() -> ShaderMaterial:
	if not _mats.has("crop"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/crop.gdshader")
		_mats["crop"] = m
	return _mats["crop"]

## 휘어지는 잎 한 장
static func _blade(s: SurfaceTool, o: Vector3, dir: Vector3, ln: float, w: float, droop: float, c0: Color, c1: Color, shape := 0, n := 7) -> Vector3:
	var side := dir.cross(Vector3.UP).normalized()
	if side.length() < 0.5: side = Vector3.RIGHT
	var p := o
	var v := dir.normalized()
	var last: Array = []
	for i in n + 1:
		var f := i / float(n)
		var ww := w * ((1.0 - f) ** 0.6 * minf(1.0, 0.45 + f * 4.0) if shape == 0 else sin(PI * clampf(f * 0.92 + 0.06, 0.0, 1.0)) ** 0.75)
		var nm := side.cross(v).normalized()
		var row := [p - side * ww + nm * ww * 0.35, p, p + side * ww + nm * ww * 0.35]
		if i > 0:
			for k in 2:
				for q in [[last[0][k], k * 0.5, last[1]], [last[0][k + 1], (k + 1) * 0.5, last[1]], [row[k + 1], (k + 1) * 0.5, f], [last[0][k], k * 0.5, last[1]], [row[k + 1], (k + 1) * 0.5, f], [row[k], k * 0.5, f]]:
					s.set_normal((nm + side * (float(q[1]) - 0.5) * 0.9 + Vector3(0, 0.35, 0)).normalized())
					s.set_uv(Vector2(q[1], q[2]))
					s.set_color(c0.lerp(c1, float(q[2])))
					s.add_vertex(q[0])
		last = [row, f]
		p += v * ln / n
		v = (v + Vector3(0, -droop / n, 0)).normalized()
	return p

## 작물 한 포기: 단계 0 싹 · 1 자람 · 2 다 익음
func _crop(good: String, st: int) -> Node3D:
	var key := "%s%d_%d" % [good, st, rng.randi() % 4]
	if not _mats.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := RandomNumberGenerator.new()
		r.seed = hash(key)
		var g0 := Color("4c6a2a")
		var g1 := Color("86a94a")
		match good:
			"rice":
				if st == 2:
					g0 = Color("8f8a3c")
					g1 = Color("d9b65a")
				for i in [9, 26, 44][st]:
					var a := r.randf() * TAU
					var ln: float = [0.24, 0.55, 0.80][st] * r.randf_range(0.75, 1.1)
					var tip := _blade(s, Vector3(cos(a), 0, sin(a)) * r.randf() * 0.07, Vector3(cos(a) * 0.30, 1.0, sin(a) * 0.30), ln, 0.008 + 0.004 * st, 0.8 + 0.5 * st, g0, g1.darkened(r.randf() * 0.15))
					if st == 2 and i % 3 == 0:   # 고개 숙인 이삭
						for k in 16:
							var q := tip + Vector3(cos(a) * 0.012 * k, -0.0011 * k * k, sin(a) * 0.012 * k)
							Arch.cyl(s, q + Vector3(r.randf_range(-0.012, 0.012), 0, r.randf_range(-0.012, 0.012)), 0.0085, 0.003, 0.022, Color("dcae45").darkened(r.randf() * 0.2), 5)
			"maize":
				var h: float = [0.22, 0.95, 1.75][st]
				if st > 0: Folk._tube(s, [Vector3.ZERO, Vector3(0.02, h * 0.5, 0.01), Vector3(-0.01, h, 0)], 0.018 + 0.006 * st, Color("7f9445") if st < 2 else Color("a39a55"), 8)
				for i in [4, 8, 12][st]:
					var a: float = i * 2.6 + r.randf() * 0.4
					var y: float = h * (0.08 + 0.85 * i / [4, 8, 12][st]) if st > 0 else 0.0
					var c1 := Color("93b14c") if st < 2 or i > 4 else Color("c2a75c")
					_blade(s, Vector3(0, y, 0), Vector3(cos(a), 1.25, sin(a)), [0.22, 0.62, 0.86][st] * r.randf_range(0.8, 1.1), 0.020 + 0.016 * st, 2.3, Color("56742d"), c1, 0, 9)
				if st == 2:
					for i in 2:   # 옥수수 이삭: 겉잎 사이로 노란 알
						var a := i * 2.9 + 3.9
						var o := Vector3(cos(a) * 0.05, h * (0.46 + 0.12 * i), sin(a) * 0.05)
						for k in 12: for q in 9:
							var an := TAU * q / 9.0 + (k % 2) * 0.34
							var rr := 0.034 * sin(PI * (0.18 + 0.78 * k / 12.0))
							Arch.dome(s, o + Vector3(cos(a) * 0.05 + cos(an) * rr, 0.05 + k * 0.0155, sin(a) * 0.05 + sin(an) * rr), 0.0095, 0.010, Color("e8b83a").darkened(r.randf() * 0.14))
						for k in 5: _blade(s, o, Vector3(cos(a + k * 1.25) * 0.35 + cos(a) * 0.35, 1.2, sin(a + k * 1.25) * 0.35 + sin(a) * 0.35), 0.20, 0.030, 1.5, Color("7d9445"), Color("c4c483"), 1, 6)
					for k in 9: _blade(s, Vector3(0, h, 0), Vector3(cos(k * 0.7) * 0.5, 1.0, sin(k * 0.7) * 0.5), 0.22, 0.005, 1.3, Color("a98f4e"), Color("d6c07a"))
			_:   # 감자: 넓은 겹잎 덤불
				for i in [5, 20, 26][st]:
					var a: float = i * 2.4 + r.randf() * 0.5
					var up := r.randf_range(0.5, 1.5)
					var ln: float = [0.10, 0.20, 0.25][st] * r.randf_range(0.8, 1.2)
					var stem := _blade(s, Vector3.ZERO, Vector3(cos(a), up, sin(a)), ln, 0.006, 0.6, Color("5f7a35"), Color("6f8b3e"))
					var c1 := Color("6f9640") if st < 2 or r.randf() < 0.55 else Color("b3a24a")
					for k in 5:
						var b: float = a + (k - 2) * 0.85
						_blade(s, stem - Vector3(cos(a), 0, sin(a)) * 0.02 * k, Vector3(cos(b), 0.55, sin(b)), ln * r.randf_range(0.5, 0.75), 0.022 + 0.012 * st, 1.5, Color("41602a"), c1.darkened(r.randf() * 0.18), 1, 5)
					if st == 1 and i % 5 == 0:
						for k in 5: _blade(s, stem + Vector3(0, 0.05, 0), Vector3(cos(k * 1.256), 0.5, sin(k * 1.256)), 0.028, 0.012, 0.6, Color("f2efe6"), Color("e6dcf0"), 1, 3)
		_mats[key] = s.commit()
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mats[key]
	mi.material_override = _cmat()
	n.add_child(mi)
	n.rotation.y = rng.randf() * TAU
	return n

## 거둔 것 한 알·한 단
func _yield_mesh() -> Node3D:
	var good := str(job.good)
	if good == "apple": return _apple()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match good:
		"rice":
			for i in 26: _blade(s, Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)), Vector3(rng.randf_range(-0.25, 0.25), 1, rng.randf_range(-0.25, 0.25)), 0.42, 0.006, 0.5, Color("b59a48"), Color("e6c365"))
			Folk._coil(s, Vector3(0, 0.12, 0), 0.05, 2.5, 0.03, 0.008, Color("8f7a42"))
		"maize":
			for k in 14: for q in 9:
				var an := TAU * q / 9.0 + (k % 2) * 0.34
				var rr := 0.036 * sin(PI * (0.18 + 0.78 * k / 14.0))
				Arch.dome(s, Vector3(cos(an) * rr, k * 0.0165, sin(an) * rr), 0.0105, 0.011, Color("eab93a").darkened(rng.randf() * 0.12))
			for k in 6: _blade(s, Vector3.ZERO, Vector3(cos(k * 1.05), 0.5, sin(k * 1.05)), 0.17, 0.03, 0.5, Color("8ea24f"), Color("cdca8c"), 1, 6)
		_: Folk._lathe(s, Vector3.ZERO, [[0.0, 0.0], [0.008, 0.035], [0.035, 0.055], [0.065, 0.058], [0.10, 0.042], [0.115, 0.0]], Color("b08a58"), 12, 0.10, rng.randf() * 9.0)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = _cmat() if good != "potato" else Folk._stuff_mat("jar")
	var n := Node3D.new()
	n.add_child(mi)
	return n

func _fly(n: Node3D, from: Vector3, late: float) -> void:
	stage.add_child(n)
	n.position = from + Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	var to := basket.position + Vector3(rng.randf_range(-0.15, 0.15), 0.34 + 0.012 * at, rng.randf_range(-0.15, 0.15))
	var tw := n.create_tween()
	tw.tween_interval(late)
	var from2 := n.position
	tw.tween_method(func(k: float): n.position = from2.lerp(to, k) + Vector3(0, sin(PI * k) * 1.1, 0), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(n, "rotation", Vector3(1.3, rng.randf() * 5.0, 0.4), 0.6)

func _basket() -> Node3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:   # 고리버들을 엇갈려 감는다
		var y := 0.02 + i * 0.026
		var rr := 0.23 + 0.075 * i / 13.0
		var pts: Array = []
		for k in 49:
			var a := TAU * k / 48.0
			var w := 0.012 * (1 if (k / 2 + i) % 2 else -1)
			pts.append(Vector3(cos(a) * (rr + w), y, sin(a) * (rr + w)))
		Folk._tube(s, pts, 0.0135, Color("a9814d").darkened(rng.randf() * 0.2), 5)
	for k in 24:
		var a := TAU * (k + 0.5) / 24.0
		Folk._tube(s, [Vector3(cos(a) * 0.23, 0, sin(a) * 0.23), Vector3(cos(a) * 0.305, 0.37, sin(a) * 0.305)], 0.009, Color("8a6638"), 5)
	Folk._coil(s, Vector3(0, 0.375, 0), 0.31, 1.0, 0.004, 0.022, Color("b78e57"))
	Folk._lathe(s, Vector3.ZERO, [[0.015, 0.0], [0.016, 0.24]], Color("5b4326"), 24)
	var h: Array = []
	for k in 17: h.append(Vector3(cos(PI * k / 16.0) * 0.30, 0.36 + sin(PI * k / 16.0) * 0.30, 0))
	Folk._tube(s, h, 0.017, Color("9c7443"), 7)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = Folk._stuff_mat("cask")
	return mi

static func _apple() -> Node3D:
	if not _mats.has("apple"):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 18
		var m := 12
		var P := func(i: int, j: int) -> Vector3:
			var a := TAU * i / n
			var v := PI * j / m
			var rr := 0.043 * (1.0 + 0.10 * cos(v)) * (1.0 + 0.025 * cos(a * 5.0) * smoothstep(1.8, 3.0, v))
			var y := 0.040 * cos(v) - 0.016 * exp(-(v / 0.34) ** 2.0) + 0.010 * exp(-((PI - v) / 0.30) ** 2.0)
			return Vector3(cos(a) * sin(v) * rr, y + 0.04, sin(a) * sin(v) * rr)
		for j in m: for i in n:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var p: Vector3 = P.call(q[0], q[1])
				s.set_smooth_group(1)
				s.set_uv(Vector2(1.5, 0))
				s.set_color(Color("c83a26").lerp(Color("d9b04a"), clampf(0.5 + 0.55 * sin(q[0] * 0.35 * TAU / 6.0) - 0.35 + (0.35 if q[1] < 3 else 0.0), 0.0, 0.8)))
				s.add_vertex(p)
		s.index()
		s.generate_normals()
		var s2 := SurfaceTool.new()
		s2.begin(Mesh.PRIMITIVE_TRIANGLES)
		s2.append_from(s.commit(), 0, Transform3D())
		Folk._tube(s2, [Vector3(0, 0.062, 0), Vector3(0.006, 0.095, 0)], 0.0028, Color("4d3820"), 5)
		_blade(s2, Vector3(0.004, 0.082, 0), Vector3(1, 0.6, 0.2), 0.05, 0.012, 0.8, Color("4e7030"), Color("7d9c45"), 1, 5)
		_mats["apple"] = s2.commit()
		var mt := StandardMaterial3D.new()
		mt.vertex_color_use_as_albedo = true
		mt.vertex_color_is_srgb = true
		mt.roughness = 0.32
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["apple_m"] = mt
	var mi := MeshInstance3D.new()
	mi.mesh = _mats["apple"]
	mi.material_override = _mats["apple_m"]
	return mi

## 사과나무 하나를 손으로 키운다: 굽은 줄기 · 갈라진 가지 · 잎 무더기 · 달린 열매
func _tree(o: Vector3, sz: float, seed_: int, fruit: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color("6b5844")
	var ends: Array = []
	var p0 := Vector3(0, -0.2, 0)
	var p1 := Vector3(0.10, 0.75, 0.04) * sz
	var p2 := Vector3(-0.02, 1.35, 0.0) * sz
	Land.trunk(s, p0, p1, 0.19 * sz, 0.14 * sz, bark, 12)
	Land.trunk(s, p1, p2, 0.14 * sz, 0.12 * sz, bark, 12)
	for i in 6:
		var a := i * TAU / 6.0 + r.randf_range(-0.3, 0.3)
		var q := p2 + Vector3(cos(a) * 0.72, r.randf_range(0.42, 0.75), sin(a) * 0.72) * sz
		Land.trunk(s, p2 - Vector3(0, 0.12 * sz * (i % 3), 0), q, 0.085 * sz, 0.05 * sz, bark, 8)
		for k in 3:
			var b := a + (k - 1) * 0.7
			var e := q + Vector3(cos(b) * 0.62, r.randf_range(0.12, 0.62), sin(b) * 0.62) * sz
			Land.trunk(s, q, e, 0.045 * sz, 0.018 * sz, bark, 6)
			ends.append(e)
	ends.append(p2 + Vector3(0, 1.15, 0) * sz)
	for e in ends: Land.crown(s, e, Vector3(0.62, 0.46, 0.62) * sz, 26 if not small else 15, 0.30 * sz, 0, Color(0.88, 1.0, 0.74), r)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("leaves", load("res://assets/env/leaves.png"))
	m.set_shader_parameter("alive", 1.0)
	m.set_shader_parameter("sway", 0.03)
	mi.material_override = m
	mi.position = o
	stage.add_child(mi)
	tree_node = mi
	var got: Array = []
	for i in fruit:
		var e: Vector3 = ends[i % ends.size()]
		var ap := _apple()
		stage.add_child(ap)
		var out := Vector3(e.x, 0, e.z).normalized()
		ap.position = o + e + out * 0.52 * sz * r.randf_range(0.85, 1.05) + Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.42, 0.10), r.randf_range(-0.3, 0.3)) * sz
		ap.scale = Vector3.ONE * r.randf_range(1.25, 1.6)
		got.append(ap)
	return got

func _orchard() -> void:
	var o := origin + Vector3(0.9, 0, 0.9)
	o.y = ex.ground(o.x, o.z)
	var all := _tree(o, 1.15, 5, 70)
	tree_at = o
	for a in all:   # 열매가 가지와 함께 흔들리게 나무에 매단다
		var g: Vector3 = a.position
		stage.remove_child(a)
		tree_node.add_child(a)
		a.position = g - o
	hang = all
	var mine := tree_node
	for q in [[-4.6, 5.2, 1.0, 9], [5.6, 4.6, 1.05, 14], [0.4, 8.4, 1.1, 21], [-8.4, 9.6, 1.0, 33], [8.8, 10.0, 1.1, 41]]:
		var p := origin + Vector3(q[0], 0, q[1])
		p.y = ex.ground(p.x, p.z)
		_tree(p, q[2], q[3], 26)
	tree_node = mine
	for i in 9:   # 떨어진 열매
		var a := _apple()
		stage.add_child(a)
		var p := o + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.4, 1.0))
		p.y = ex.ground(p.x, p.z) + 0.01
		a.position = p
		a.rotation = Vector3(rng.randf() * 3, rng.randf() * 3, 0)
		a.scale = Vector3.ONE * 1.3
	basket = _basket()
	stage.add_child(basket)
	basket.position = origin + Vector3(-2.5, 0, -0.9)
	basket.position.y = ex.ground(basket.position.x, basket.position.z)
	basket.scale = Vector3.ONE * 1.15
	_pasture(Rect2(origin.x - 6.0, 5.4, 12.0, 4.0), Vector2(origin.x - 2.9, -1.2))
	cam_to = origin + Vector3(-0.6, 1.55, -5.6)
	cam_look = origin + Vector3(0.45, 1.55, 0.6)


# ---------- 공방과 부엌 ----------
func _slab_mat(tex: String, c: Color, k: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/env/one_%s.webp" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/env/one_%s_n.webp" % tex)
	m.normal_scale = 1.3
	m.albedo_color = c
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * k
	return m

func _bx(c: Vector3, d: Vector3, m: Material, yaw := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = d
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	mi.rotation.y = yaw
	stage.add_child(mi)
	return mi

func _put(k: String, p: Vector3, yaw := 0.0, z := 1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Folk._thing(k, "brick")
	mi.material_override = Folk._stuff_mat(k)
	mi.position = p
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * z
	stage.add_child(mi)

func _goods(g: String, p: Vector3, tall: float, yaw := 0.0) -> Node3D:
	var path := GoodIcon.model_path(g)
	if path == "" or not ResourceLoader.exists(path): return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	var h := Node3D.new()
	h.add_child(n)
	stage.add_child(h)
	var bb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var x: AABB = n.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		bb = x if first else bb.merge(x)
		first = false
	var k := tall / maxf(0.01, maxf(bb.size.y, maxf(bb.size.x, bb.size.z) * 0.8))
	n.position = -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * k
	n.scale *= k
	h.position = p
	h.rotation.y = yaw
	return h

func _room(wall: Color) -> void:
	for n in vp.get_children():
		if n is WorldEnvironment:
			var e: Environment = n.environment
			e.background_mode = Environment.BG_COLOR
			e.background_color = Color(0.05, 0.035, 0.025)
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.62, 0.60, 0.62)
			e.ambient_light_energy = 0.36
			e.fog_enabled = false
		elif n is DirectionalLight3D: n.light_energy = 0.0
	var pl := _slab_mat("plaster", wall, 0.45)
	var wd := _slab_mat("wood", Color(0.62, 0.48, 0.35), 0.6)
	var dk := _slab_mat("wood", Color(0.36, 0.26, 0.18), 0.6)
	var stn := _slab_mat("stone", Color(0.72, 0.68, 0.62), 0.5)
	for i in 22: _bx(Vector3(-4.4 + i * 0.42, -0.03, 0.4), Vector3(0.405, 0.06, 7.0), wd if i % 3 else dk)
	_bx(Vector3(0, 1.7, 3.2), Vector3(9.4, 3.6, 0.2), pl)
	_bx(Vector3(-4.6, 1.7, 0), Vector3(0.2, 3.6, 7), pl)
	_bx(Vector3(4.6, 1.7, 0), Vector3(0.2, 3.6, 7), pl)
	_bx(Vector3(0, 0.35, 3.06), Vector3(9.2, 0.75, 0.12), stn)
	for x in [-4.4, -2.2, 0.0, 2.2, 4.4]: _bx(Vector3(x, 1.7, 3.05), Vector3(0.20, 3.4, 0.16), dk)
	_bx(Vector3(0, 3.0, 3.03), Vector3(9.2, 0.22, 0.2), dk)
	for z in [-0.6, 1.4]: _bx(Vector3(0, 3.35, z), Vector3(9.2, 0.26, 0.24), dk)
	# 창: 격자 너머로 드는 빛
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.92, 0.94, 0.92)
	_bx(Vector3(1.1, 2.0, 3.09), Vector3(1.05, 1.1, 0.02), glow)
	for x in [0.56, 0.92, 1.28, 1.64]: _bx(Vector3(x, 2.0, 3.04), Vector3(0.06, 1.16, 0.08), dk)
	for y in [1.42, 1.80, 2.20, 2.58]: _bx(Vector3(1.1, y, 3.04), Vector3(1.14, 0.06, 0.08), dk)
	_lamp(Vector3(1.1, 2.2, 2.2), Color(0.82, 0.90, 1.0), 1.5, 6.0)

func _lamp(p: Vector3, c: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	stage.add_child(l)
	return l

func _hearth(p: Vector3) -> void:   # 돌 화덕 + 불
	var stn := _slab_mat("stone", Color(0.62, 0.56, 0.50), 0.8)
	var soot := _slab_mat("stone", Color(0.16, 0.13, 0.11), 0.8)
	_bx(p + Vector3(0, 0.40, 0.35), Vector3(1.9, 0.80, 0.75), stn)
	for sx in [-1.0, 1.0]: _bx(p + Vector3(sx * 0.80, 1.25, 0.35), Vector3(0.30, 0.95, 0.75), stn)
	_bx(p + Vector3(0, 1.88, 0.32), Vector3(2.05, 0.34, 0.85), stn)
	_bx(p + Vector3(0, 2.75, 0.48), Vector3(1.35, 1.5, 0.55), stn)
	_bx(p + Vector3(0, 1.25, 0.66), Vector3(1.4, 0.95, 0.1), soot)
	embers = _particles(46 if not small else 26, 0.75, Color(1.0, 0.56, 0.16, 0.9), 0.12)
	embers.position = p + Vector3(0, 0.88, 0.32)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.36, 0.02, 0.12)
	embers.direction = Vector3.UP
	embers.gravity = Vector3(0, 1.4, 0)
	embers.emitting = true
	stage.add_child(embers)
	for i in 5: _bx(p + Vector3(-0.3 + 0.15 * i, 0.86, 0.32), Vector3(0.10, 0.10, 0.46), soot, (i - 2) * 0.4)
	var l := _lamp(p + Vector3(0, 1.1, -0.35), Color(1.0, 0.55, 0.24), 3.2, 5.5)
	var tw := l.create_tween().set_loops()
	for i in 6: tw.tween_property(l, "light_energy", rng.randf_range(2.5, 3.7), rng.randf_range(0.08, 0.2))

func _shelf(p: Vector3, items: Array) -> void:
	var wd := _slab_mat("wood", Color(0.46, 0.33, 0.22), 0.7)
	for y in [0.0, 0.62]:
		_bx(p + Vector3(0, y, 0), Vector3(1.9, 0.05, 0.36), wd)
		for sx in [-0.8, 0.8]: _bx(p + Vector3(sx, y - 0.10, 0.1), Vector3(0.05, 0.18, 0.2), wd)
	for i in items.size(): _goods(str(items[i]), p + Vector3(-0.68 + 0.45 * (i % 4), 0.03 + 0.62 * floori(i / 4.0), 0.0), 0.30, 0.5 + i)

func _workshop() -> void:
	_room(Color(0.86, 0.78, 0.66))
	_hearth(Vector3(-2.7, 0, 2.2))
	var wd := _slab_mat("wood", Color(0.66, 0.50, 0.34), 0.9)
	var dk := _slab_mat("wood", Color(0.38, 0.27, 0.18), 0.9)
	_bx(Vector3(0, 0.86, -0.62), Vector3(1.9, 0.10, 0.72), wd)   # 작업대
	_bx(Vector3(0, 0.42, -0.62), Vector3(1.55, 0.07, 0.55), dk)
	for sx in [-0.8, 0.8]: for sz in [-0.26, 0.26]: _bx(Vector3(sx, 0.42, -0.62 + sz), Vector3(0.11, 0.84, 0.11), dk)
	# 실제 작업 원료·완성품과 현지 상품을 전시한다. 문화권에 무관한 런던 직물 선반을 강제하지 않는다.
	var shelf_goods: Array = []
	var local: Array = GameState.port(GameState.port_id).get("produces", [])
	for g in [str(job.get("from", "")), str(job.get("good", ""))] + local:
		if g != "" and not shelf_goods.has(g) and GoodIcon.model_path(str(g)) != "": shelf_goods.append(g)
	_shelf(Vector3(3.0, 1.45, 2.85), shelf_goods.slice(0, 8))
	_put("cask", Vector3(2.9, 0, 1.9), 0.4)
	_put("cask", Vector3(3.6, 0, 1.4), 1.4)
	_put("sack", Vector3(-3.7, 0, 0.6), 0.6)
	_put("plank", Vector3(3.2, 0, 0.2), 1.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.52, 0.40, 0.26)
	_goods(str(job.get("from", "timber")), Vector3(-0.68, 0.91, -0.55), 0.26, 0.6)
	product = _goods(str(job.good), Vector3(0.0, 0.93, -0.62), 0.36, 0.5)   # 다 만들면 나타난다
	if product: product.visible = false
	cam_to = Vector3(-0.75, 1.75, -4.0)
	cam_look = Vector3(0.05, 1.12, 0.2)

func _kitchen() -> void:
	_room(Color(0.90, 0.82, 0.68))
	_hearth(Vector3(-2.6, 0, 2.2))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.085, 0.08, 0.078)
	iron.roughness = 0.55
	iron.metallic = 0.6
	iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	Folk._lathe(s, Vector3(0, 0.46, -0.72), [[0.0, 0.0], [0.02, 0.20], [0.13, 0.33], [0.27, 0.37], [0.40, 0.33], [0.44, 0.31], [0.48, 0.355], [0.495, 0.33], [0.44, 0.285], [0.27, 0.34], [0.22, 0.0]], Color.WHITE, 40)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		Folk._tube(s, [Vector3(cos(a) * 0.24, 0.52, -0.72 + sin(a) * 0.24), Vector3(cos(a) * 0.32, 0.20, -0.72 + sin(a) * 0.32)], 0.028, Color.WHITE, 8)
	var pot := MeshInstance3D.new()
	pot.mesh = s.commit()
	pot.material_override = iron
	stage.add_child(pot)
	var soup := CylinderMesh.new()
	soup.top_radius = 0.30
	soup.bottom_radius = 0.30
	soup.height = 0.02
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; uniform float spin=0.0; float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} varying vec3 q; void vertex(){q=VERTEX;} void fragment(){ vec2 p=q.xz*3.3; float r=length(p); float a=atan(p.y,p.x)+TIME*1.6-r*2.2; vec2 u=vec2(cos(a),sin(a))*r; float k=n(u*6.0)*0.6+n(u*15.0)*0.4; ALBEDO=mix(vec3(0.30,0.12,0.03),vec3(0.62,0.34,0.10),k)+smoothstep(0.80,0.95,n(u*22.0))*vec3(0.35,0.28,0.12); ROUGHNESS=0.22; NORMAL=normalize(NORMAL+vec3(k-0.5,0.0,n(u*9.0+3.0)-0.5)*0.5);}"
	var sp := MeshInstance3D.new()
	sp.mesh = soup
	sp.material_override = sm
	sp.position = Vector3(0, 0.86, -0.72)
	stage.add_child(sp)
	var steam := _particles(26, 2.2, Color(1, 1, 1, 0.16), 0.20)
	steam.position = Vector3(0, 0.95, -0.72)
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.18
	steam.direction = Vector3.UP
	steam.gravity = Vector3(0.05, 0.30, 0)
	steam.emitting = true
	stage.add_child(steam)
	var stn := _slab_mat("stone", Color(0.55, 0.50, 0.45), 1.0)
	for i in 8:
		var a := TAU * i / 8.0
		_bx(Vector3(cos(a) * 0.46, 0.08, -0.72 + sin(a) * 0.46), Vector3(0.24, 0.18, 0.20), stn, -a)
	var fr := _particles(26, 0.45, Color(1.0, 0.55, 0.16, 0.85), 0.10)
	fr.position = Vector3(0, 0.12, -0.72)
	fr.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fr.emission_sphere_radius = 0.2
	fr.direction = Vector3.UP
	fr.gravity = Vector3(0, 1.0, 0)
	fr.emitting = true
	stage.add_child(fr)
	_lamp(Vector3(0, 0.35, -1.25), Color(1.0, 0.55, 0.24), 1.6, 3.0)
	var wd := _slab_mat("wood", Color(0.66, 0.50, 0.34), 0.9)
	_bx(Vector3(1.55, 0.80, -0.35), Vector3(1.2, 0.08, 0.75), wd)
	for sx in [-0.5, 0.5]: for sz in [-0.28, 0.28]: _bx(Vector3(1.55 + sx, 0.40, -0.35 + sz), Vector3(0.09, 0.8, 0.09), wd)
	var ings: Array = job.get("ings", [])
	for i in mini(4, ings.size()): _goods(str(ings[i]), Vector3(1.15 + 0.27 * i, 0.84, -0.42 + 0.14 * (i % 2)), 0.20, i * 1.3)
	_shelf(Vector3(3.0, 1.45, 2.85), ["salt", "olive_oil", "wine", "cheese", "pepper", "rice", "sugar", "beer"].filter(func(g): return GoodIcon.model_path(g) != ""))
	_put("cask", Vector3(3.5, 0, 1.6), 0.4)
	_put("jar", Vector3(2.7, 0, 1.9), 0.0)
	_put("sack", Vector3(-3.8, 0, 0.5), 0.6)
	var hb := SurfaceTool.new()   # 매달아 말리는 풀
	hb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var o := Vector3(-1.2 + k * 0.42, 3.2, 1.35)
		for i in 18: _blade(hb, o, Vector3(rng.randf_range(-0.3, 0.3), -1.0, rng.randf_range(-0.3, 0.3)), 0.42, 0.012, 0.2, Color("6d6a3a"), [Color("8c9a50"), Color("a88a56"), Color("7d5f7a")][k % 3], 1, 4)
	var hm := MeshInstance3D.new()
	hm.mesh = hb.commit()
	hm.material_override = _cmat()
	stage.add_child(hm)
	cam_to = Vector3(-0.8, 1.85, -4.0)
	cam_look = Vector3(0.15, 1.05, 0.1)

func _toss(i: int) -> void:   # 재료를 솥에 넣는다
	var ings: Array = job.get("ings", [])
	if ings.is_empty(): return
	var n := _goods(str(ings[i % ings.size()]), Vector3(1.3, 0.95, -0.4), 0.12)
	if n == null: return
	var a := n.position
	var tw := n.create_tween()
	tw.tween_method(func(k: float): n.position = a.lerp(Vector3(0, 0.86, -0.72), k) + Vector3(0, sin(PI * k) * 0.55, 0), 0.0, 1.0, 0.42)
	tw.tween_callback(func():
		_splash(Vector3(0, 0.9, -0.72), Color(0.75, 0.45, 0.18))
		n.queue_free())


# ---------- 알갱이 ----------
func _particles(n: int, life: float, c: Color, z: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.spread = 14.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.7
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c.r, c.g * 0.6, c.b * 0.5, 0.0) if c.r > 0.9 and c.b < 0.4 else Color(c.r, c.g, c.b, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(z, z) * 2.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://scripts/cinema.gd")._smoke_tex()
	if c.r > 0.9 and c.b < 0.4: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	return p

func _burst(at_: Vector3, n: int, life: float, c: Color, z: float, v: float, g: float) -> void:
	var p := _particles(n, life, c, z)
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = 70.0
	p.direction = Vector3.UP
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -g, 0)
	p.position = at_
	stage.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

func _dust(p: Vector3, c: Color) -> void: _burst(p, 18, 0.7, Color(c, 0.55), 0.07, 1.3, 2.5)
func _splash(p: Vector3, c: Color) -> void: _burst(p, 14, 0.45, Color(c, 0.8), 0.02, 1.5, 6.0)
func _sparks(p: Vector3, q: float) -> void: _burst(p, int(10 + 24 * q), 0.45, Color(1.0, 0.72, 0.25, 1.0), 0.012, 2.6, 7.0)
func _leaves(p: Vector3) -> void: _burst(p, 9, 1.3, Color(0.45, 0.58, 0.24, 0.95), 0.03, 0.8, 1.6)

func _wet(p: Vector3) -> void:   # 물이 스민 흙
	var d := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.9, 0.7)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.065, 0.04, 0.55)
	m.albedo_texture = load("res://scripts/cinema.gd")._smoke_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.35
	q.material = m
	d.mesh = q
	d.position = p + Vector3(0, 0.035, 0)
	stage.add_child(d)
