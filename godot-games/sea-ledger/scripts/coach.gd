extends Control
## 처음 하는 사람을 위한 한 수 배우기(오너 2026-12-27 18:20): 스승이 한마디씩, 해내야 다음으로. 그동안 시간은 멈춘다.
## 기기마다 한 번만 나온다("?" 단추로 다시). 걸음 = {say: 글 열쇠(기기별 _T/_P/_M 이 있으면 그것), glow: 조작판 단추, at: Callable→가리킬 자리, drag: 끌 방향, done: Callable→해냈나, info: 읽고 넘기는 걸음}
var pad: Control
var steps: Array = []
var at := -1
var who := ""
var face: Texture2D
var key := ""
var t := 0.0
var cheer := 0.0


static func seen(k: String) -> bool: return bool(L._load_settings().get("taught_" + k, false))


func active() -> bool: return at >= 0 and at < steps.size()


func start(k: String, s: Array, name_: String, f: Texture2D, p: Control) -> void:
	key = k
	steps = s
	who = name_
	face = f
	pad = p
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	at = -1
	_next()


func _next() -> void:
	at += 1
	t = 0.0
	cheer = 0.0
	pad.glow = str(steps[at].get("glow", "")) if active() else ""
	if not active():
		L._save_settings({"taught_" + key: true})
		visible = false
	else: visible = true


func skip() -> void:
	if not active(): return
	at = steps.size() - 1
	_next()


func _process(d: float) -> void:
	if not active(): return
	t += d
	var s: Dictionary = steps[at]
	if cheer > 0.0:
		cheer -= d
		if cheer <= 0.0: _next()
	elif s.get("info", false):
		if t > 4.5: _next()
	elif t > 0.3 and (s.done as Callable).call():
		cheer = 0.8
		pad.glow = ""
		Sfx.play("win", -8.0, 1.2)
	queue_redraw()


func _line() -> String:
	var k: String = steps[at].say
	var v: String = k + {"touch": "_T", "pad": "_P", "mouse": "_M"}[pad.dev]
	var s := L.t(v)
	return s if s != v else L.t(k)


func _draw() -> void:
	if not active(): return
	var sm := UISkin.small()
	var f: Font = L.title_font if L.title_font else ThemeDB.fallback_font
	var fs := 16 if sm else 23
	var s := _line()
	var fw := 58.0 if sm else 84.0
	var w := minf(size.x * 0.62, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fw + 44)
	var tw := w - fw - 34
	var h := maxf(fw + 10, f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, tw, fs).y + (32 if sm else 44))
	var r := Rect2((size.x - w) * 0.5, 54 if sm else 74, w, h)
	draw_rect(r.grow(3), Color(0.32, 0.20, 0.08, 0.95))
	draw_rect(r, Color(0.95, 0.89, 0.76, 0.97))
	if face: draw_texture_rect(face, Rect2(r.position + Vector2(6, 5), Vector2(fw, fw)), false)
	var x := r.position.x + fw + 18
	draw_string(f, Vector2(x, r.position.y + (18 if sm else 26)), who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 4, Color(0.60, 0.34, 0.08))
	draw_multiline_string(f, Vector2(x, r.position.y + (38 if sm else 54)), s, HORIZONTAL_ALIGNMENT_LEFT, tw, fs, -1, Color(0.18, 0.10, 0.04))
	for i in steps.size():   # 몇 걸음 남았나
		draw_circle(Vector2(r.end.x - 14 - (steps.size() - 1 - i) * 13, r.position.y + 12), 4, Color(0.75, 0.48, 0.12) if i <= at else Color(0.70, 0.62, 0.48))
	if cheer > 0.0:
		var c := Vector2(size.x * 0.5, r.end.y + (34 if sm else 50))
		var z := fs + 12
		var g := L.t("CO_GOOD")
		var gw := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		draw_string_outline(f, c - Vector2(gw * 0.5, 0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 8, Color(0.1, 0.05, 0.02))
		draw_string(f, c - Vector2(gw * 0.5, 0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(1, 0.88, 0.45))
	elif pad.dev != "pad" and (steps[at].has("at") or pad.dev == "touch" and steps[at].get("glow", "") != ""):   # 손가락이 시범을 보인다
		var p: Vector2 = steps[at].at.call() if steps[at].has("at") else pad.center(steps[at].glow)
		var u := fmod(t, 1.6) / 1.6
		p += (steps[at].get("drag", Vector2.ZERO) as Vector2) * smoothstep(0.25, 0.85, u)
		var press := u > 0.2 and u < 0.88
		if press: draw_arc(p, 14 + 16 * u, 0, TAU, 32, Color(1, 0.95, 0.75, 1.0 - u), 3.0, true)
		_finger(p + (Vector2.ZERO if press else Vector2(5, 9)))


func _finger(p: Vector2) -> void:
	if ResourceLoader.exists("res://assets/ui/pad/finger.webp"):
		draw_texture_rect(load("res://assets/ui/pad/finger.webp"), Rect2(p - Vector2(12, 4), Vector2(52, 52)), false)
		return
	var ink := Color(0.18, 0.10, 0.05)
	var skin := Color(1.0, 0.93, 0.82)
	for q in [[10.0, ink], [7.5, skin]]:   # 집게손가락 하나 편 손
		draw_line(p, p + Vector2(9, 27), q[1], q[0] * 1.5, true)
		draw_circle(p, q[0] * 0.75, q[1])
		draw_circle(p + Vector2(17, 34), q[0] * 1.7, q[1])
		draw_circle(p + Vector2(4, 32), q[0] * 0.9, q[1])
