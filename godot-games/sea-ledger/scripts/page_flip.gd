extends Control
## 휘어지는 책장 한 장. 책등에서부터 가는 띠로 나눠 각도를 누적해 그린다(가운데가 더 휘고, 끝이 늦게 따라온다).
var turn := 0.0:
	set(v):
		turn = v
		queue_redraw()
var front: Texture2D
var behind: Texture2D
var fwd := true
var pw := 100.0
var on := false
const N := 28


func start(f: Texture2D, b: Texture2D, forward: bool, page_w: float) -> void:
	front = f
	behind = b
	fwd = forward
	pw = page_w
	on = true
	turn = 0.0


func stop() -> void:
	on = false
	queue_redraw()


func _draw() -> void:
	if not on or front == null:
		return
	var h := size.y
	var sd := 1.0 if fwd else -1.0
	var th := PI * turn
	var bend := sin(PI * turn) * 1.15      # 넘기는 중간에 가장 많이 휜다
	var xs := [0.0]
	var ys := [0.0]
	var cs := []
	for i in N:
		var u := (i + 0.5) / N
		var a := clampf(th - bend * (u - 0.35), 0.0, PI)
		xs.append(xs[i] + cos(a) * pw / N)
		ys.append(ys[i] + sin(a) * pw / N)
		cs.append(cos(a))
	# 바닥 그림자: 종이가 높이 들릴수록 넓고 옅다
	var reach: float = xs[N]
	var lift: float = ys[N] / pw
	var s0 := Color(0, 0, 0, 0.34 * (1.0 - lift * 0.5) * sin(PI * clampf(turn, 0.02, 0.98)))
	var s1 := Color(0, 0, 0, 0)
	var sx := pw + sd * reach
	var ex := sx + sd * (26.0 + 90.0 * lift)
	draw_polygon(PackedVector2Array([Vector2(sx, 0), Vector2(ex, 0), Vector2(ex, h), Vector2(sx, h)]), PackedColorArray([s0, s1, s1, s0]))
	for i in N:
		var x0: float = pw + sd * xs[i]
		var x1: float = pw + sd * xs[i + 1]
		if absf(x1 - x0) < 0.02:
			continue
		var p0: float = ys[i] * 0.10          # 들린 만큼 위아래로 조금 커 보인다(원근)
		var p1: float = ys[i + 1] * 0.10
		var show_front: bool = cs[i] > 0.0
		var tex: Texture2D = front if show_front else behind
		var u0 := float(i) / N
		var u1 := float(i + 1) / N
		if (fwd and not show_front) or (not fwd and show_front):
			u0 = 1.0 - u0
			u1 = 1.0 - u1
		var lit := 0.62 + 0.38 * absf(cs[i])
		lit = lit * (1.0 if show_front == fwd else 0.95) + (0.10 if absf(cs[i]) > 0.55 and absf(cs[i]) < 0.8 else 0.0)
		var c := Color(lit, lit, lit * 0.98)
		draw_polygon(PackedVector2Array([Vector2(x0, -p0), Vector2(x1, -p1), Vector2(x1, h + p1), Vector2(x0, h + p0)]), PackedColorArray([c, c, c, c]), PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]), tex)
