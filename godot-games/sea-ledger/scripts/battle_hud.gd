extends Control
## 전투 화면 틀 하나 — 해전과 탐험 전투가 같이 쓴다(오너 2026-12-26 "로블처럼, 해전·지상 같은 구성").
## 배치·크기는 로블판 NavalBattle.combatSlot·MobileUI 그대로: 오른쪽 아래 큰 공격 버튼, 그 위로 둥글게 두 개, 바깥에 보조. 왼쪽은 떠오르는 조이스틱.
## 왼쪽 위 = 나, 오른쪽 위 = 적, 가운데 위 = 신호 한 줄. 판정은 하나도 하지 않는다.
signal down(id: String)
signal up(id: String)

## 둥근 단추 새 그림(GPT #22400): 바탕 base_<main|sub|seal>_<on|down|off> 위에 놋쇠 부조 icon/<이름>.
## 한 화면의 단추 부조가 모두 있을 때만 새 그림으로 바꾼다(섞이면 어수선하다). 부조 이름 = 단추 id.
const KIT := "res://assets/ui/frame/"
const RELIEF := {"hit": "attack", "fire": "naval_shot"}
var kit_on := false
const ART := "res://assets/ui/battle/%s.png"
var stick := Vector2.ZERO
var buttons: Dictionary = {}     # id → {slot, art, name, key, cd, cd_max, on, num, held, glow, pop}
var sides: Array = [{}, {}]      # {name, tex, bars: [[값, 최대, 색, 글]], tag}
var cue := ""
var cue_c := Color.WHITE
var cue_t := 0.0
var hint := ""
var top := false                # 거대한 괴수전: 글씨를 화면 맨 위로(얼굴을 가리지 않게)
var tip := ""                    # 내 배(무기) 특징 한 줄 — 처음 6초만
var gauge := -1.0                # 큰 버튼 둘레 조준·박자 게이지(0~1, 음수면 숨김)
var gauge_zone := Vector2(-1, -1)   # 좋은 구간
var hurt := 0.0
var wind := Vector3.ZERO         # x,y 화면 방향, z 세기(0이면 안 그림)
var floats: Array = []           # 떠오르는 숫자 {p, s, c, t}
var over := Callable()           # 장면이 자기 표식을 더 그릴 때
var _stick_id := -1
var _org := Vector2.ZERO
var _knob := Vector2.ZERO
var _hold := {}                  # 손가락 → 버튼
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 그리는 동안만 불러온 그림은 바로 지워져 흰 네모로 나온다 → 붙들고 있는다(오너 2026-12-27 "버튼 체크해")
static func _relief(id: String) -> String: return KIT + "icon/%s.png" % str(RELIEF.get(id, id))

func put(id: String, slot: int, art: String, title: String, key: int) -> void:
	_add(id, slot, art, title, key)
	kit_on = buttons.keys().all(func(k): return ResourceLoader.exists(_relief(k)))
	for k in buttons:
		if kit_on: buttons[k].relief = load(_relief(k))

func _add(id: String, slot: int, art: String, title: String, key: int) -> void:
	buttons[id] = {"slot": slot, "art": load(ART % art), "name": title, "key": key, "cd": 0.0, "cd_max": 1.0, "on": true, "show": true, "held": false, "num": "",
		"s": 1.0, "v": 0.0, "no": 0.0, "glint": 9.0, "heat": 0.0, "rings": [], "sparks": [], "tone": Color(1.0, 0.80, 0.42)}   # s·v = 용수철 크기, no = 도리도리, glint = 훑는 빛, heat = 달아오름


## 로블판 combatSlot: 0 = 주 공격, 1·2 = 위쪽 둘, 3·4 = 바깥 보조
func spot(slot: int) -> Array:
	var nar := UISkin.small()
	var s: float = 78.0 if nar else 108.0
	var m: float = 62.0 if nar else 84.0
	var u: float = 52.0 if nar else 66.0
	var c := size - (Vector2(64, 68) if nar else Vector2(96, 96))
	var r: float = s * 0.5 + m * 0.5 + (22.0 if nar else 26.0)   # 이름표가 겹치지 않게
	match slot:
		0: return [c, s]
		1: return [c + Vector2.from_angle(deg_to_rad(-92)) * r, m]
		2: return [c + Vector2.from_angle(deg_to_rad(-178)) * r, m]
		3: return [c + Vector2.from_angle(deg_to_rad(-135)) * r * 1.22, m]
		_: return [c + Vector2.from_angle(deg_to_rad(-112 if slot == 4 else -158)) * r * 1.90, u]


func say(s: String, c := Color(1.0, 0.92, 0.66), secs := 1.6) -> void:
	cue = s
	cue_c = c
	cue_t = secs


func pop_text(p: Vector2, s: String, c: Color) -> void:
	floats.append({"p": p + Vector2(randf_range(-14, 14), randf_range(-8, 8)), "s": s, "c": c, "t": 0.0})


func _process(d: float) -> void:
	t += d
	cue_t -= d
	hurt = maxf(0.0, hurt - d * 1.8)
	for b in buttons.values():
		var was: float = b.cd
		b.cd = maxf(0.0, b.cd - d)
		if was > 0.0 and b.cd <= 0.0:   # 준비 끝: 톡 튀며 빛이 훑는다
			b.glint = 0.0
			b.v += 1.6
		var goal: float = 0.90 if b.held else 1.0   # 용수철: 눌리면 들어가고, 놓으면 살짝 넘쳤다 돌아온다
		var h := minf(d, 0.033)
		b.v += ((goal - float(b.s)) * 420.0 - float(b.v) * 22.0) * h
		b.s = clampf(float(b.s) + float(b.v) * h, 0.7, 1.3)
		b.no = maxf(0.0, b.no - d * 3.2)
		b.glint += d
		b.heat = move_toward(b.heat, 1.0 if b.held else 0.0, d * (1.4 if b.held else 4.0))
		for r in b.rings:
			r[1] += d
		b.rings = b.rings.filter(func(r): return r[1] < 0.45)
		for q in b.sparks:
			q[0] += q[1] * d
			q[1] = q[1] * (1.0 - 2.4 * h) + Vector2(0, 220) * d
			q[2] -= d
		b.sparks = b.sparks.filter(func(q): return q[2] > 0.0)
	for f in floats:
		f.t += d
	floats = floats.filter(func(f): return f.t < 1.1)
	if _stick_id == -1:
		stick = Vector2(Input.get_axis("rudder_left", "rudder_right"), Input.get_axis("throttle_down", "throttle_up"))
	queue_redraw()


func _press(id: String, at := Vector2(-999, 0)) -> void:
	var b: Dictionary = buttons[id]
	b.held = true
	if not b.on or b.cd > 0.0:   # 아직 못 씀: 살짝 도리도리
		b.no = 1.0
		Sfx.play("deny", -14.0, 1.2)
	else:
		b.rings.append([at if at.x > -900.0 else Vector2.ZERO, 0.0])
		b.v -= 1.2
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(14)
	down.emit(id)


## 기술이 실제로 나갔을 때 부른다: 불티가 튀고 버튼이 크게 튕긴다
func fired(id: String, power := 1.0) -> void:
	var b: Dictionary = buttons[id]
	b.v += 2.6 * power
	b.rings.append([Vector2.ZERO, 0.0])
	var r: float = float(spot(b.slot)[1]) * 0.5
	for i in int(9 * power):
		var a := Vector2.from_angle(randf() * TAU)
		b.sparks.append([a * r * 0.8, a * randf_range(70, 190) + Vector2(0, -70), randf_range(0.25, 0.6)])
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(30 * power))


func cool(id: String, secs: float) -> void:
	buttons[id].cd = secs
	buttons[id].cd_max = maxf(0.01, secs)


func _release(id: String) -> void:
	if buttons.has(id) and buttons[id].held:
		buttons[id].held = false
		up.emit(id)


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventKey and not e.echo:
		for id in buttons:
			if buttons[id].key == e.keycode and buttons[id].show:
				if e.pressed: _press(id)
				else: _release(id)
				get_viewport().set_input_as_handled()
				return
	elif e is InputEventScreenTouch:
		if e.pressed:
			for id in buttons:
				var b: Dictionary = buttons[id]
				var sp := spot(b.slot)
				if b.show and e.position.distance_to(sp[0]) <= float(sp[1]) * 0.5 + 6.0:
					_hold[e.index] = id
					_press(id, e.position - (sp[0] as Vector2))
					get_viewport().set_input_as_handled()
					return
			if _stick_id == -1 and e.position.x < size.x * 0.45 and e.position.y > size.y * 0.32:
				_stick_id = e.index
				_org = e.position
				_knob = e.position
		else:
			if _hold.has(e.index):
				_release(_hold[e.index])
				_hold.erase(e.index)
			if e.index == _stick_id:
				_stick_id = -1
				stick = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == _stick_id:
		if e.position.distance_to(_org) > 64.0: _org = e.position - (e.position - _org).limit_length(64.0)
		var off: Vector2 = e.position - _org
		_knob = e.position
		stick = (Vector2(off.x, -off.y) / 44.0).limit_length(1.0)


func _text(p: Vector2, s: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, title := false) -> void:
	var f: Font = L.title_font if title and L.title_font else get_theme_default_font()
	draw_string_outline(f, p, s, al, w, px, maxi(3, px / 4), Color(0.05, 0.04, 0.05, 0.85))
	draw_string(f, p, s, al, w, px, c)


func _draw() -> void:
	var nar := UISkin.small()
	if over.is_valid():
		over.call(self)
	if hurt > 0.0:   # 맞으면 가장자리가 붉어짐
		for i in 5:
			draw_rect(Rect2(Vector2.ONE * i * 7.0, size - Vector2.ONE * i * 14.0), Color(0.75, 0.08, 0.04, hurt * 0.20 * (1.0 - i / 5.0)), false, 14.0)
	_side(0, nar)
	_side(1, nar)
	if cue_t > 0.0:
		var a := clampf(cue_t * 3.0, 0.0, 1.0)
		_text(Vector2(0, size.y * (0.075 if top else (0.27 if nar else 0.24))), cue, 20 if nar else 32, Color(cue_c, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, true)
	if hint != "":
		_text(Vector2(0, size.y - (12 if nar else 20)), hint, 12 if nar else 15, Color(1, 0.96, 0.84, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if tip != "" and t < 7.0:
		var tl := tip.split("\n")
		for i in tl.size():
			_text(Vector2(0, size.y * (0.13 if top else (0.35 if nar else 0.30)) + i * (17 if nar else 24)), tl[i], 12 if nar else 17, Color(0.80, 0.93, 1.0, clampf(7.0 - t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if wind.z > 0.0:   # 바람: 내 판 아래 작은 나침반
		var c := Vector2(38, 104) if nar else Vector2(54, 152)
		var r := 20.0 if nar else 28.0
		draw_circle(c, r, Color(0.06, 0.09, 0.14, 0.62))
		draw_arc(c, r, 0, TAU, 32, Color(0.90, 0.72, 0.36, 0.9), 2.0, true)
		var v := Vector2(wind.x, wind.y).normalized() * r * 0.72
		var n := v.orthogonal() * 0.34
		draw_colored_polygon(PackedVector2Array([c + v, c - v * 0.6 + n, c - v * 0.25, c - v * 0.6 - n]), Color(0.62, 0.86, 1.0))
		_text(c + Vector2(r + 6, 5), L.t("BH_WIND"), 12 if nar else 15, Color(0.86, 0.94, 1.0))
	for id in buttons:
		_button(buttons[id], nar)
	if _stick_id != -1:
		draw_circle(_org, 64, Color(0.06, 0.09, 0.14, 0.34))
		draw_arc(_org, 64, 0, TAU, 48, Color(0.90, 0.72, 0.36, 0.8), 2.5, true)
		draw_circle(_knob, 24, Color(0.96, 0.84, 0.54, 0.88))
	for f in floats:
		var k: float = f.t / 1.1
		_text(f.p - Vector2(60, 46.0 * k), f.s, int((20 if nar else 30) * (1.25 - 0.25 * minf(1.0, k * 5.0))), Color(f.c, 1.0 - k * k), HORIZONTAL_ALIGNMENT_CENTER, 120, true)


func _side(i: int, nar: bool) -> void:
	var s: Dictionary = sides[i]
	if s.is_empty():
		return
	var w: float = clampf(size.x * 0.27, 180.0, 330.0)
	var ps := 46.0 if nar else 72.0
	var x := 12.0 if i == 0 else size.x - w - 12.0
	var y := 10.0
	var tex: Texture2D = s.get("tex")
	var px := x if i == 0 else x + w - ps
	if tex:
		var ts := tex.get_size()
		var q := minf(ts.x, ts.y)
		draw_texture_rect_region(tex, Rect2(px, y, ps, ps), Rect2((ts.x - q) * 0.5, 0, q, q))
		draw_rect(Rect2(px, y, ps, ps), Color(0.90, 0.72, 0.36), false, 2.0)
	var bx := x + (ps + 8 if i == 0 and tex else 0.0)
	var bw := w - (ps + 8 if tex else 0.0)
	_text(Vector2(bx, y + (13 if nar else 19)), str(s.name), 14 if nar else 20, Color(1.0, 0.93, 0.74), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, bw, true)
	var by := y + (18.0 if nar else 27.0)
	for b in s.bars:
		var h: float = float(b[4]) if b.size() > 4 else (12.0 if nar else 18.0)
		var k := clampf(float(b[0]) / maxf(1.0, float(b[1])), 0.0, 1.0)
		draw_rect(Rect2(bx - 1, by - 1, bw + 2, h + 2), Color(0.90, 0.72, 0.36, 0.75), false, 1.0)
		draw_rect(Rect2(bx, by, bw, h), Color(0.05, 0.06, 0.09, 0.72))
		draw_rect(Rect2(bx if i == 0 else bx + bw * (1.0 - k), by, bw * k, h), b[2])
		draw_rect(Rect2(bx if i == 0 else bx + bw * (1.0 - k), by, bw * k, h * 0.4), Color(1, 1, 1, 0.16))
		if str(b[3]) != "":
			_text(Vector2(bx + 5, by + h - (2 if nar else 4)), str(b[3]), 10 if nar else 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, bw - 10)
		by += h + (3 if nar else 5)
	if s.get("tag", "") != "":
		_text(Vector2(bx, by + (10 if nar else 14)), str(s.tag), 11 if nar else 15, Color(1.0, 0.78, 0.48), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, bw)


func _button(b: Dictionary, nar: bool) -> void:
	if not b.show:
		return
	var sp := spot(b.slot)
	var c: Vector2 = sp[0]
	var r0: float = float(sp[1]) * 0.5
	var r: float = r0 * float(b.s)
	c.x += sin(float(b.no) * 22.0) * 5.0 * float(b.no)
	var live: bool = b.on and b.cd <= 0.0
	var tone: Color = b.tone
	draw_circle(c + Vector2(0, r0 * 0.12), r * 1.10, Color(0.0, 0.0, 0.0, 0.26))   # 바닥 그림자
	if b.heat > 0.0 and live:   # 쥐고 있으면 뒤가 달아오른다
		for i in 4:
			draw_circle(c, r * (1.10 + 0.09 * i + 0.02 * sin(t * 14.0)), Color(tone, 0.16 * float(b.heat)))
	var dim := Color.WHITE if live else Color(0.52, 0.54, 0.60, 0.95)
	if live:
		dim = dim.lerp(Color(1.25, 1.18, 1.05), float(b.heat) * 0.6)
	if kit_on:
		var base := "round/base_%s_%s.png" % ["main" if b.slot == 0 else ("seal" if b.get("seal", false) else "sub"), "off" if not live else ("down" if b.held else "on")]
		draw_texture_rect(UISkin.keep(KIT + base), Rect2(c - Vector2(r, r) * 1.18, Vector2(r, r) * 2.36), false, Color.WHITE.lerp(dim, 0.4))
		draw_texture_rect(b.relief, Rect2(c - Vector2(r, r) * 0.74, Vector2(r, r) * 1.48), false, dim)
	else: draw_texture_rect(b.art, Rect2(c - Vector2(r, r) * 1.12, Vector2(r, r) * 2.24), false, dim)
	for w in b.rings:   # 누른 자리에서 퍼지는 빛 물결
		var k1: float = float(w[1]) / 0.45
		var e2 := 1.0 - (1.0 - k1) * (1.0 - k1)
		draw_arc(c + (w[0] as Vector2) * (1.0 - e2), r * (0.25 + 0.95 * e2), 0, TAU, 40, Color(tone, 0.85 * (1.0 - k1)), 5.0 * (1.0 - k1) + 1.0, true)
	if b.glint < 0.42:   # 준비되면 비스듬한 빛이 훑고 지나간다
		var g: float = float(b.glint) / 0.42
		for i in 7:
			var off: float = lerpf(-0.8, 0.8, g) * r + (i - 3) * 2.6
			var hh := sqrt(maxf(0.0, r * r * 0.72 - off * off))
			draw_line(c + Vector2(off + hh * 0.35, -hh), c + Vector2(off - hh * 0.35, hh), Color(1, 0.98, 0.86, (0.42 - absf(i - 3) * 0.10) * sin(g * PI)), 3.0, true)
		draw_arc(c, r * (1.05 + 0.25 * g), 0, TAU, 40, Color(tone, 0.8 * (1.0 - g)), 3.0, true)
	for q in b.sparks:
		draw_line(c + (q[0] as Vector2), c + (q[0] as Vector2) - (q[1] as Vector2) * 0.035, Color(1.0, 0.86, 0.5, clampf(float(q[2]) * 3.0, 0, 1)), 2.5, true)
	if b.cd > 0.0:   # 다시 쓸 때까지: 시계 방향으로 걷힘
		var k: float = clampf(b.cd / maxf(0.01, b.cd_max), 0.0, 1.0)
		var pts := PackedVector2Array([c])
		for i in 25:
			pts.append(c + Vector2.from_angle(-PI * 0.5 - TAU * k * i / 24.0) * r * 0.80)
		if k > 0.02:
			draw_colored_polygon(pts, Color(0.03, 0.05, 0.09, 0.60))
			draw_line(c, c + Vector2.from_angle(-PI * 0.5 - TAU * k) * r * 0.80, Color(tone, 0.9), 2.0, true)   # 걷히는 앞날이 빛난다
		if b.cd >= 1.0:
			_text(c + Vector2(-r, 7), "%d" % ceili(b.cd), 18 if nar else 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2, true)
	if b.slot == 0 and gauge >= 0.0:
		var a0 := -PI * 0.5
		draw_arc(c, r * 1.20, a0, a0 + TAU, 48, Color(0.05, 0.06, 0.09, 0.7), 8.0, true)
		if gauge_zone.x >= 0.0:
			draw_arc(c, r * 1.20, a0 + TAU * gauge_zone.x, a0 + TAU * gauge_zone.y, 24, Color(0.44, 0.90, 0.48), 8.0, true)
			draw_line(c + Vector2.from_angle(a0 + TAU * gauge) * r * 1.06, c + Vector2.from_angle(a0 + TAU * gauge) * r * 1.36, Color.WHITE, 4.0, true)
		elif gauge > 0.0:
			draw_arc(c, r * 1.20, a0, a0 + TAU * gauge, 48, Color(1.0, 0.62, 0.22).lerp(Color(0.44, 0.90, 0.48), gauge), 6.0, true)
	if b.num != "":
		draw_circle(c + Vector2(r, -r) * 0.72, 11 if nar else 15, Color(0.70, 0.16, 0.08))
		_text(c + Vector2(r, -r) * 0.72 + Vector2(-15, 5), b.num, 13 if nar else 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 30)
	_text(c + Vector2(-60, r + (9 if nar else 13)), b.name, 11 if nar else 14, Color(1.0, 0.95, 0.80) if live else Color(0.72, 0.72, 0.72), HORIZONTAL_ALIGNMENT_CENTER, 120)
	if not nar:
		var kn := OS.get_keycode_string(b.key)   # 글쇠: 버튼 왼쪽 위 작은 쪽지
		var kw := 20.0 + 6.0 * maxi(0, kn.length() - 1)
		var kp := c + Vector2(-0.86 * r - kw * 0.5, -0.92 * r)
		draw_rect(Rect2(kp, Vector2(kw, 18)), Color(0.06, 0.08, 0.12, 0.82))
		draw_rect(Rect2(kp, Vector2(kw, 18)), Color(0.90, 0.72, 0.36, 0.9), false, 1.0)
		_text(kp + Vector2(0, 13), kn, 11, Color(0.96, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER, kw)


