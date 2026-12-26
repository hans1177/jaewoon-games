extends Control
## 지식카드 분류별 발견 연출. 카드가 뒤집히기 전 2초 남짓, 그 분야를 "발견하는 순간"을 카드 둘레에 그린다. 그림 파일 없이 선과 면으로만 그려 가볍다.
## 원판 카드 분류 22가지가 모두 자기 장면을 가진다. 보상·확률과는 무관하다.

## 분류 → [장면, 바탕빛, 첫 소리, 절정 소리]
const KIND := {
	"Site": ["ruin", Color(0.86, 0.66, 0.36), "whoosh", "bell"], "Architecture": ["draft", Color(0.42, 0.62, 0.86), "paper", "bell"],
	"Geography": ["contour", Color(0.42, 0.70, 0.52), "whoosh", "paper"], "Weather": ["storm", Color(0.50, 0.62, 0.78), "whoosh", "shot"],
	"Navigation": ["compass", Color(0.88, 0.70, 0.34), "paper", "bell"], "Zoology": ["beast", Color(0.46, 0.62, 0.30), "whoosh", "paper"],
	"Botany": ["vine", Color(0.45, 0.74, 0.36), "paper", "coin"], "Medicine": ["herb", Color(0.56, 0.80, 0.62), "paper", "coin"],
	"Relic": ["dig", Color(0.80, 0.60, 0.34), "paper", "coin"], "Lost": ["deep", Color(0.24, 0.58, 0.64), "splash", "bell"],
	"Mineral": ["rock", Color(0.70, 0.56, 0.92), "reel_hit", "coin"], "Astronomy": ["stars", Color(0.52, 0.62, 1.0), "whoosh", "bell"],
	"Myth": ["sigil", Color(0.66, 0.42, 0.96), "whoosh", "bell"], "Mystery": ["mist", Color(0.36, 0.80, 0.70), "whoosh", "bell"],
	"Military": ["blades", Color(0.94, 0.44, 0.26), "shot", "bell"], "Art": ["paint", Color(0.94, 0.62, 0.40), "paper", "coin"],
	"Language": ["letters", Color(0.92, 0.80, 0.54), "paper", "stamp"], "Philosophy": ["candle", Color(1.0, 0.78, 0.42), "paper", "bell"],
	"Physics": ["pendulum", Color(0.60, 0.78, 0.92), "bell", "bell"], "Chemistry": ["flask", Color(0.46, 0.86, 0.54), "paper", "coin"],
	"Shipbuilding": ["hull", Color(0.80, 0.58, 0.34), "rope", "bell"], "Goods": ["crate", Color(0.86, 0.66, 0.36), "paper", "coin"]}
const SECONDS := 2.3
const SCRIPT_LETTERS := "文字書天あいう가나다한ABGDQRSXZ海図星言葉"
var kind := "ruin"
var tint := Color.WHITE
var card := Rect2()
var t := 0.0
var seeds: Array[Vector4] = []
var _font: Font

const OVER := ["dig", "rock", "vine"]   # 카드 위를 덮는 장면
static func has(field: String) -> bool:
	return KIND.has(field)

func start(field: String, card_rect: Rect2) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var q: Array = KIND.get(field, KIND.Site)
	kind = q[0]
	tint = q[1]
	card = card_rect
	_font = ThemeDB.fallback_font if L.body_font == null else L.body_font
	var r := RandomNumberGenerator.new()
	r.seed = hash(field)
	for i in 160: seeds.append(Vector4(r.randf(), r.randf(), r.randf(), r.randf()))
	_play(q[2])
	get_tree().create_timer(SECONDS * 0.82).timeout.connect(func(): if is_inside_tree(): _play(q[3]))

func _play(n: String) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s: s.play(n)

func _process(d: float) -> void:
	t += d
	queue_redraw()

func u(a: float, b: float) -> float:   # 장면 진행 0~1 구간
	return smoothstep(a, b, t / SECONDS)

func _draw() -> void:
	var out := 1.0 - smoothstep(1.15, 1.75, t / SECONDS) * 0.82   # 카드가 뒤집히면 물러난다
	var c := card.get_center()
	var h := card.size.y
	for i in 5: draw_circle(c, h * (0.35 + 0.16 * i), Color(tint, 0.05 * u(0.0, 0.5) * out))
	call("_k_" + kind, c, h, out)

func ln(a: Vector2, b: Vector2, col: Color, w: float, k := 1.0) -> void:   # k 만큼 그어지는 선
	if k > 0.0: draw_line(a, a.lerp(b, clampf(k, 0, 1)), col, w, true)

func poly(p: PackedVector2Array, col: Color, w: float, k := 1.0) -> void:   # 이어 그리는 선
	var n := int(ceil((p.size() - 1) * clampf(k, 0, 1)))
	if n >= 1: draw_polyline(p.slice(0, n + 1), col, w, true)

# ---- 유적: 모래바람이 걷히며 기둥과 돌문이 솟는다
func _k_ruin(c: Vector2, h: float, o: float) -> void:
	var up := u(0.10, 0.75)
	var g := c.y + h * 0.56
	for i in 9:
		var x := c.x + (i - 4) * h * 0.24
		if absf(i - 4) < 1.6: continue
		var hh := h * (0.62 + 0.30 * seeds[i].x) * up
		var w := h * 0.075
		var col := Color(0.62, 0.50, 0.34, 0.9 * o).darkened(0.12 * absf(i - 4))
		draw_rect(Rect2(x - w, g - hh, w * 2, hh), col)
		for j in 4: draw_rect(Rect2(x - w + w * 0.5 * j, g - hh, w * 0.12, hh), col.darkened(0.35))
		draw_rect(Rect2(x - w * 1.4, g - hh - w * 0.55, w * 2.8, w * 0.6), col.lightened(0.16))
	for i in 70:   # 모래바람
		var s: Vector4 = seeds[i]
		var x := fposmod(s.x + t * (0.25 + 0.5 * s.z), 1.0) * size.x
		var y := g - h * 1.2 * s.y + sin(t * 2.0 + s.w * 9.0) * 8.0
		draw_line(Vector2(x, y), Vector2(x + 26 + 40 * s.z, y - 2), Color(0.86, 0.70, 0.46, (0.34 - 0.24 * up) * o), 1.5 + s.w * 2.0)

# ---- 건축: 푸른 설계도가 자와 컴퍼스로 그려진다
func _k_draft(c: Vector2, h: float, o: float) -> void:
	var col := Color(0.70, 0.86, 1.0, 0.75 * o)
	for i in 15: ln(Vector2(c.x - h * 1.1, c.y + (i - 7) * h * 0.1), Vector2(c.x + h * 1.1, c.y + (i - 7) * h * 0.1), Color(col, 0.10 * o), 1, u(0, 0.3))
	for s: float in [-1.0, 1.0]:
		var x: float = c.x + s * h * 0.62
		ln(Vector2(x - h * 0.22, c.y + h * 0.5), Vector2(x - h * 0.22, c.y - h * 0.2), col, 2, u(0.1, 0.4))
		ln(Vector2(x + h * 0.22, c.y + h * 0.5), Vector2(x + h * 0.22, c.y - h * 0.2), col, 2, u(0.15, 0.45))
		draw_arc(Vector2(x, c.y - h * 0.2), h * 0.22, PI, PI + PI * u(0.35, 0.7), 32, col, 2, true)
		draw_arc(Vector2(x, c.y + h * 0.1), h * 0.12, 0, TAU * u(0.45, 0.8), 32, col, 1.5, true)
		for i in 8: ln(Vector2(x, c.y + h * 0.1), Vector2(x, c.y + h * 0.1) + Vector2.from_angle(TAU * i / 8) * h * 0.12, col, 1, u(0.6, 0.85))
	ln(Vector2(c.x - h * 0.95, c.y + h * 0.5), Vector2(c.x + h * 0.95, c.y + h * 0.5), col, 3, u(0.0, 0.3))

# ---- 지리: 등고선이 물결처럼 번져 땅 모양이 드러난다
func _k_contour(c: Vector2, h: float, o: float) -> void:
	for i in 12:
		var k := u(0.03 * i, 0.03 * i + 0.4)
		var p := PackedVector2Array()
		for j in 73:
			var a := TAU * j / 72
			p.append(c + Vector2.from_angle(a) * h * (0.30 + 0.085 * i) * (1.0 + 0.13 * sin(a * 3 + 1.2) + 0.08 * sin(a * 5 + i * 0.35)) * Vector2(1.25, 0.95))
		poly(p, Color(tint.lightened(0.3 if i % 4 == 0 else 0.0), (0.75 if i % 4 == 0 else 0.42) * o * k), 2.6 if i % 4 == 0 else 1.3, k)

# ---- 날씨: 바람이 휘돌고 번개가 친다
func _k_storm(c: Vector2, h: float, o: float) -> void:
	for i in 26:
		var s: Vector4 = seeds[i]
		var r := h * (0.45 + 0.75 * s.x)
		var a := s.y * TAU + t * (2.4 - 1.2 * s.x)
		draw_arc(c, r, a, a + 0.5 + s.z * 0.7, 20, Color(0.80, 0.88, 0.96, 0.30 * u(0, 0.25) * o), 1.5 + 2.5 * s.w, true)
	for i in 60: 
		var s: Vector4 = seeds[i + 30]
		var p := Vector2(s.x * size.x, fposmod(s.y + t * 1.6, 1.0) * size.y)
		draw_line(p, p + Vector2(-7, 24), Color(0.75, 0.85, 0.95, 0.22 * o), 1.3)
	var f := u(0.76, 0.80) * (1.0 - u(0.86, 1.05))
	if f > 0.0:
		var p := PackedVector2Array([Vector2(c.x + h * 0.5, 0)])
		for i in 9: p.append(Vector2(c.x + h * (0.5 + 0.30 * (seeds[i].x - 0.5)) - h * 0.045 * i, (c.y - h * 0.2) * (i + 1) / 9.0))
		draw_polyline(p, Color(0.9, 0.95, 1, f), 7, true)
		draw_polyline(p, Color(1, 1, 1, f), 3, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.88, 1.0, 0.30 * f))

# ---- 항해: 나침반 바늘이 흔들리다 북쪽에 멎는다
func _k_compass(c: Vector2, h: float, o: float) -> void:
	var r := h * 0.80
	draw_arc(c, r, -PI / 2, -PI / 2 + TAU * u(0, 0.4), 90, Color(tint, 0.85 * o), 3, true)
	draw_arc(c, r * 0.88, -PI / 2, -PI / 2 + TAU * u(0.05, 0.45), 90, Color(tint, 0.45 * o), 1.5, true)
	for i in 72: ln(c + Vector2.from_angle(TAU * i / 72) * r * 0.89, c + Vector2.from_angle(TAU * i / 72) * r * (0.99 if i % 9 == 0 else 0.94), Color(tint, 0.8 * o), 2.5 if i % 9 == 0 else 1.0, u(0.004 * i, 0.004 * i + 0.2))
	var a := -PI / 2 + sin(t * 7.0) * 1.7 * exp(-t * 1.55)
	for s: float in [0.0, PI]:
		var d := Vector2.from_angle(a + s)
		draw_colored_polygon(PackedVector2Array([c + d * r * 0.86, c + d.orthogonal() * r * 0.045, c - d.orthogonal() * r * 0.045]), Color(0.86, 0.24, 0.16, 0.9 * o) if s == 0.0 else Color(0.90, 0.88, 0.80, 0.9 * o))

# ---- 동물: 풀숲이 흔들리고 눈빛이 켜진 뒤 발자국이 찍힌다
func _k_beast(c: Vector2, h: float, o: float) -> void:
	var g := c.y + h * 0.66
	var e := u(0.18, 0.30) * (1.0 - u(0.80, 0.92))
	var bl := 0.0 if absf(t / SECONDS - 0.52) < 0.025 else 1.0
	for s: float in [-1.0, 1.0]:
		var p := Vector2(c.x + h * 0.78 + s * h * 0.055, g - h * 0.42)
		for i in 4: draw_circle(p, h * (0.012 + 0.012 * i), Color(1.0, 0.82, 0.30, 0.24 * e * bl))
		draw_circle(p, h * 0.014, Color(1.0, 0.92, 0.55, e * bl))
		draw_line(p - Vector2(0, h * 0.012), p + Vector2(0, h * 0.012), Color(0.05, 0.04, 0.02, e * bl), 2)
	for i in 110:   # 풀잎
		var s: Vector4 = seeds[i]
		var x := s.x * size.x
		var hh := h * (0.22 + 0.36 * s.y)
		var rush := exp(-pow((x - (c.x + h * 0.78)) / (h * 0.35), 2)) * sin(t * 13.0 + s.w * 5.0) * 15.0 * (1.0 - u(0.35, 0.7))
		var tip := Vector2(x + sin(t * 1.6 + s.z * 6.0) * 7.0 + rush, g + h * 0.14 - hh)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3.5, g + h * 0.2), tip, Vector2(x + 3.5, g + h * 0.2)]), Color(0.22, 0.36, 0.15).lerp(Color(0.52, 0.62, 0.28), s.z) * Color(1, 1, 1, 0.85 * u(0, 0.12) * o))
	for i in 7:   # 발자국
		var k := u(0.38 + 0.06 * i, 0.42 + 0.06 * i)
		var p := Vector2(c.x - h * 1.05 + i * h * 0.155, c.y + h * (0.70 - 0.03 * i) + (h * 0.035 if i % 2 else 0.0))
		var col := Color(0.95, 0.86, 0.62, 0.75 * k * o)
		draw_circle(p, h * 0.020, col)
		for j in 4: draw_circle(p + Vector2(h * 0.026, 0).rotated(-0.75 + 0.5 * j) , h * 0.008, col)

func _leaf(p: Vector2, a: float, l: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([p, p + d * l * 0.4 + n * l * 0.26, p + d * l, p + d * l * 0.4 - n * l * 0.26]), col)
	draw_line(p, p + d * l * 0.9, col.darkened(0.3), 1.2, true)

# ---- 식물: 덩굴이 카드를 감고 올라 꽃이 핀다
func _k_vine(c: Vector2, h: float, o: float) -> void:
	for s: float in [-1.0, 1.0]:
		var p := PackedVector2Array()
		for i in 41: p.append(Vector2(c.x + s * (card.size.x * 0.60 + sin(i * 0.42) * h * 0.075), c.y + h * 0.58 - i * h * 0.0285))
		var k := u(0.0, 0.7)
		poly(p, Color(0.30, 0.46, 0.18, o), 5, k)
		for i in range(2, 40, 3):
			var g := u(0.02 + i * 0.0165, 0.14 + i * 0.0165)
			if g > 0.0: _leaf(p[i], -PI / 2 + s * (1.1 if i % 2 else -1.0) + sin(t * 2 + i) * 0.06, h * 0.105 * g, Color(0.40, 0.62, 0.24, o).lerp(Color(0.62, 0.76, 0.34, o), seeds[i].x))
		for i in [12, 24, 36]:
			var g := u(0.62 + i * 0.004, 0.80 + i * 0.004)
			for j in 6: _leaf(p[i], TAU * j / 6 + t * 0.15, h * 0.075 * g, Color(1.0, 0.76, 0.80, o) if i != 24 else Color(1.0, 0.90, 0.62, o))
			draw_circle(p[i], h * 0.017 * g, Color(0.96, 0.72, 0.20, o))

# ---- 의학: 약초가 떨어져 막자사발에서 빛으로 빻아진다
func _k_herb(c: Vector2, h: float, o: float) -> void:
	var b := Vector2(c.x + h * 0.86, c.y + h * 0.40)
	for i in 14:
		var s: Vector4 = seeds[i]
		var f := fposmod(t * 0.55 + s.x, 1.0)
		_leaf(Vector2(b.x + (s.y - 0.5) * h * 0.30, lerpf(c.y - h * 0.7, b.y, f)), t * 2 + s.z * 6, h * 0.05, Color(0.50, 0.72, 0.36, o * u(0, 0.2) * (1.0 - smoothstep(0.85, 1.0, f))))
	draw_arc(b, h * 0.17, 0, PI, 24, Color(0.86, 0.82, 0.74, o), h * 0.05, true)
	var a := sin(t * 9.0) * 0.22
	draw_line(b + Vector2(0, h * 0.05), b + Vector2(sin(a) * h * 0.4 + h * 0.1, -h * 0.30), Color(0.76, 0.70, 0.60, o), h * 0.035, true)
	for i in 16:
		var s: Vector4 = seeds[i + 20]
		var f := fposmod(t * 0.6 + s.x, 1.0)
		draw_circle(b.lerp(c, f) + Vector2(sin(f * 6 + s.y * 6) * h * 0.07, -sin(f * PI) * h * 0.2), 2.0 + 3.0 * s.z, Color(tint.lightened(0.3), u(0.45, 0.7) * sin(f * PI) * o))

# ---- 유물: 덮인 흙을 붓으로 털어낸다
func _k_dig(c: Vector2, h: float, o: float) -> void:
	for i in 96:   # 흙 조각: 붓이 지나가면 날아간다
		var s: Vector4 = seeds[i]
		var g := Vector2((i % 12) / 11.0 - 0.5, floorf(i / 12.0) / 7.0 - 0.5)
		var p := c + Vector2(g.x * card.size.x * 1.35, g.y * h * 1.16) + (Vector2(s.x, s.y) - Vector2(0.5, 0.5)) * h * 0.09
		var row := g.y + 0.5
		var when := 0.16 + row * 0.52 + (g.x + 0.5) * 0.10 * (1.0 if int(row * 7) % 2 == 0 else -1.0)
		var f := u(when, when + 0.12)
		p += Vector2(f * h * (0.25 + 0.4 * s.z), f * f * h * 0.55 - f * h * 0.16)
		var r := h * (0.072 + 0.035 * s.w)
		var q := PackedVector2Array()
		for j in 7: q.append(p + Vector2.from_angle(TAU * j / 7 + s.x * 6 + f * 3) * r * (0.75 + 0.4 * seeds[(i + j * 7) % 160].y))
		draw_colored_polygon(q, Color(0.40, 0.29, 0.18).lerp(Color(0.58, 0.44, 0.28), s.z) * Color(1, 1, 1, (1.0 - f) * u(0, 0.06)))
	var k := clampf((t / SECONDS - 0.14) / 0.66, 0, 1)
	if k < 1.0:   # 붓
		var y := c.y - h * 0.5 + k * h
		var x := c.x + sin(k * 7.0 * PI) * card.size.x * 0.56
		draw_line(Vector2(x + h * 0.06, y - h * 0.09), Vector2(x + h * 0.30, y - h * 0.42), Color(0.55, 0.34, 0.16), h * 0.035, true)
		for i in 9: draw_line(Vector2(x + h * 0.06 + (i - 4) * 2.5, y - h * 0.09), Vector2(x + (i - 4) * 6.5, y + h * 0.03), Color(0.90, 0.80, 0.60), 3, true)

# ---- 잃어버린 것: 깊은 바다에서 거품과 함께 떠오른다
func _k_deep(c: Vector2, h: float, o: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.16, 0.22, 0.55 * u(0, 0.15) * (1.0 - u(0.8, 1.1))))
	for i in 7:
		var x := c.x + (i - 3) * h * 0.42 + sin(t * 0.6 + i) * 20.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 14, 0), Vector2(x + 14, 0), Vector2(x + h * 0.16, size.y), Vector2(x - h * 0.10, size.y)]), Color(0.55, 0.90, 0.88, 0.07 * o))
	for i in 46:
		var s: Vector4 = seeds[i]
		var p := Vector2(c.x + (s.x - 0.5) * h * 1.9 + sin(t * 3 + s.y * 9) * 7, size.y * (1.0 - fposmod(s.y + t * (0.28 + 0.4 * s.z), 1.0)))
		draw_arc(p, 3 + s.w * 9, 0, TAU, 16, Color(0.75, 0.96, 0.95, 0.55 * o), 1.4, true)

# ---- 광물: 바위에 금이 가고 빛이 새다가 깨진다
func _k_rock(c: Vector2, h: float, o: float) -> void:
	var br := u(0.76, 0.98)
	var shake := Vector2(sin(t * 61), cos(t * 53)) * 4.0 * u(0.3, 0.7) * (1.0 - br)
	for ring in 2:   # 안쪽 다섯 · 바깥쪽 아홉 조각
		var n: int = [9, 5][ring]
		for i in n:
			var a := TAU * i / n + ring * 0.4
			var w := TAU / n
			var rr := func(j: int, base: float) -> float: return h * (base + 0.075 * (seeds[(i + j) % n + 20 * ring].x - 0.5) * 2.0)
			var o0: float = [0.68, 0.36][ring]
			var i0: float = [0.34, 0.0][ring]
			var q: Array[Vector2] = [Vector2.from_angle(a) * rr.call(0, i0), Vector2.from_angle(a) * rr.call(0, o0), Vector2.from_angle(a + w * 0.5) * h * (o0 + 0.05 * seeds[i + 40].y), Vector2.from_angle(a + w) * rr.call(1, o0), Vector2.from_angle(a + w) * rr.call(1, i0)]
			if ring == 1:
				q[0] = Vector2.ZERO
				q[4] = Vector2.ZERO
			var mv := Vector2.from_angle(a + w * 0.5) * br * h * (1.1 - 0.3 * ring) + Vector2(0, br * br * h * 0.5)
			var m := PackedVector2Array()
			for p in (q if ring == 0 else q.slice(0, 4)): m.append(c + shake + mv + (p * Vector2(0.86, 1.0)).rotated(br * (seeds[i].y - 0.5) * 3.0))
			var col := Color(0.30, 0.28, 0.30).lerp(Color(0.56, 0.52, 0.50), 0.5 + 0.5 * sin(a + w * 0.5 + 2.4) * 0.8 + 0.12 * seeds[i].z)
			draw_colored_polygon(m, col * Color(1, 1, 1, u(0, 0.08) * (1.0 - br)))
			m.append(m[0])
			draw_polyline(m, Color(0.12, 0.11, 0.13, 0.6 * (1.0 - br)), 2.0, true)
	for i in 9:   # 금
		var p := PackedVector2Array([c + shake])
		for j in 6: p.append(c + shake + Vector2.from_angle(TAU * i / 9 + (seeds[i * 6 + j].x - 0.5) * 0.55) * h * 0.115 * (j + 1))
		poly(p, Color(tint.lightened(0.45), 0.95 * (1.0 - br)), 2.0 + 5.0 * u(0.4, 0.75), u(0.14 + 0.03 * i, 0.55 + 0.03 * i))
	for i in 26:   # 수정 조각
		var s: Vector4 = seeds[i + 60]
		var d := Vector2.from_angle(s.x * TAU)
		var p := c + d * h * (0.2 + 1.1 * br * (0.4 + s.y))
		if br > 0.0: draw_colored_polygon(PackedVector2Array([p + d * h * 0.05, p + d.orthogonal() * h * 0.014, p - d * h * 0.03, p - d.orthogonal() * h * 0.014]), Color(tint.lightened(0.3 + 0.4 * s.z), (1.0 - u(1.1, 1.5)) * br))

# ---- 천문: 별이 켜지고 별자리가 이어진다
func _k_stars(c: Vector2, h: float, o: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.12, 0.5 * o))
	for i in 120:
		var s: Vector4 = seeds[i]
		draw_circle(Vector2(s.x * size.x, s.y * size.y), 0.8 + 1.8 * s.z, Color(0.9, 0.94, 1, u(s.w * 0.3, s.w * 0.3 + 0.1) * (0.5 + 0.5 * sin(t * 4 + s.w * 20)) * o))
	var P := [Vector2(-0.95, -0.35), Vector2(-0.72, -0.52), Vector2(-0.55, -0.36), Vector2(-0.62, 0.05), Vector2(-0.90, 0.30), Vector2(0.58, -0.50), Vector2(0.80, -0.30), Vector2(0.62, 0.02), Vector2(0.92, 0.20), Vector2(0.74, 0.46)]
	for i in 9:
		if i == 4: continue
		ln(c + P[i] * h, c + P[i + 1] * h, Color(tint.lightened(0.3), 0.8 * o), 1.8, u(0.28 + 0.055 * i, 0.38 + 0.055 * i))
	for i in 10:
		var k := u(0.22 + 0.055 * i, 0.32 + 0.055 * i)
		for j in 3: draw_circle(c + P[i] * h, (3 + 4 * j) * k, Color(0.85, 0.92, 1.0, 0.4 * o))

# ---- 신화: 빛의 문양이 겹겹이 돌며 맞물린다
func _k_sigil(c: Vector2, h: float, o: float) -> void:
	for i in 4:
		var r := h * (0.46 + 0.14 * i)
		var a := t * (0.9 if i % 2 else -0.7) * (1.0 - u(0.6, 0.85) * 0.8)
		var k := u(0.06 * i, 0.35 + 0.06 * i)
		draw_arc(c, r, a, a + TAU * k, 80, Color(tint.lightened(0.15 * i), 0.8 * o), 2.4, true)
		var n := 3 + i * 2
		var p := PackedVector2Array()
		for j in n + 1: p.append(c + Vector2.from_angle(a + TAU * (j * (2 if n > 4 else 1) % n) / n) * r)
		if n % 2 == 1: poly(p, Color(tint, 0.55 * o), 1.6, k)
		for j in n: draw_circle(c + Vector2.from_angle(a + TAU * j / n) * r, 4.5, Color(1, 0.95, 1, 0.8 * k * o))

# ---- 수수께끼: 안개 속 도깨비불
func _k_mist(c: Vector2, h: float, o: float) -> void:
	for i in 26:
		var s: Vector4 = seeds[i]
		var p := Vector2(fposmod(s.x + t * 0.05 * (1 if i % 2 else -1), 1.0) * size.x, c.y + (s.y - 0.5) * h * 1.7)
		draw_circle(p, h * (0.14 + 0.16 * s.z), Color(0.62, 0.74, 0.72, 0.055 * (1.0 - u(0.7, 1.1) * 0.7)))
	for i in 7:
		var a := t * 0.9 + TAU * i / 7
		var p := c + Vector2(cos(a) * h * 0.72, sin(a * 2.0) * h * 0.40 + sin(t * 3 + i) * 8.0)
		for j in 5: draw_circle(p - Vector2(0, j * 7), 13.0 - j * 2.2, Color(tint.lightened(0.12 * j), 0.30 * u(0.05 * i, 0.05 * i + 0.15) * o))

# ---- 군사: 칼날 둘이 부딪쳐 불꽃이 튄다
func _k_blades(c: Vector2, h: float, o: float) -> void:
	var k := u(0.30, 0.52)
	for s: float in [-1.0, 1.0]:
		var piv := c + Vector2(s * h * 0.55, h * 0.72)
		var a := -PI / 2 + s * lerpf(1.15, -0.62, k)
		var d := Vector2.from_angle(a)
		var n := d.orthogonal() * h * 0.022
		draw_colored_polygon(PackedVector2Array([piv + n, piv + d * h * 1.32 + n * 0.5, piv + d * h * 1.42, piv + d * h * 1.32 - n * 0.5, piv - n]), Color(0.84, 0.87, 0.91, o))
		draw_line(piv, piv + d * h * 1.36, Color(0.58, 0.62, 0.68, o), 1.5, true)
		draw_line(piv - d.orthogonal() * h * 0.10, piv + d.orthogonal() * h * 0.10, Color(0.82, 0.62, 0.24, o), h * 0.03, true)
		draw_line(piv, piv - d * h * 0.18, Color(0.36, 0.20, 0.10, o), h * 0.038, true)
	var f := (t / SECONDS - 0.50) / 0.35
	if f > 0.0 and f < 1.0:
		var hit := c - Vector2(0, h * 0.06)
		draw_circle(hit, h * 0.30 * (1.0 - f), Color(1.0, 0.92, 0.70, 0.7 * (1.0 - f)))
		for i in 34:
			var s: Vector4 = seeds[i]
			var d := Vector2.from_angle(s.x * TAU) * h * (0.4 + 0.9 * s.y)
			var p := hit + d * f + Vector2(0, f * f * h * 0.4)
			draw_line(p, p - d * 0.07, Color(1.0, 0.75 - 0.4 * f, 0.30, 1.0 - f), 2.5, true)

# ---- 예술: 붓질이 빛깔을 채운다
func _k_paint(c: Vector2, h: float, o: float) -> void:
	var cs := [Color(0.82, 0.26, 0.20), Color(0.92, 0.68, 0.22), Color(0.22, 0.46, 0.66), Color(0.34, 0.56, 0.34), Color(0.94, 0.86, 0.68), Color(0.52, 0.30, 0.52)]
	for i in 12:
		var k := u(0.05 * i, 0.05 * i + 0.22)
		if k <= 0.0: continue
		var y := c.y + (i - 5.5) * h * 0.115
		var w := h * (0.85 + 0.25 * seeds[i].x)
		var dir := 1.0 if i % 2 else -1.0
		for j in 9:   # 붓털 결
			var yy := y + (j - 4) * h * 0.012
			var x0 := c.x - dir * w
			var x1 := x0 + dir * 2.0 * w * k * (0.92 + 0.08 * seeds[i * 9 + j].y)
			draw_line(Vector2(x0, yy + 3), Vector2(x1, yy - h * 0.03 * sin(k * PI)), Color((cs[i % 6] as Color).lightened(0.18 * seeds[i * 9 + j].z), 0.62 * o), h * 0.013, true)

# ---- 언어: 온 세상 글자가 줄지어 써진다
func _k_letters(c: Vector2, h: float, o: float) -> void:
	for i in 60:
		var a := i * 0.42
		var r := h * (0.42 + 0.011 * i)
		var k := u(0.010 * i, 0.010 * i + 0.10)
		var ch := SCRIPT_LETTERS[i % SCRIPT_LETTERS.length()]
		draw_string(_font, c + Vector2.from_angle(a - t * 0.10) * r * Vector2(1.2, 0.95) - Vector2(9, -9), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * (0.062 + 0.03 * seeds[i].x)), Color(tint.lightened(0.25 * seeds[i].y), k * 0.9 * o))

# ---- 철학: 어둠 속에 촛불이 켜지고 빛의 고리가 넓어진다
func _k_candle(c: Vector2, h: float, o: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45 * (1.0 - u(0.3, 0.8))))
	for s: float in [-1.0, 1.0]:
		var p := c + Vector2(s * h * 0.74, h * 0.34)
		draw_rect(Rect2(p.x - h * 0.03, p.y, h * 0.06, h * 0.26), Color(0.93, 0.88, 0.76, o))
		var k := u(0.18 if s < 0 else 0.34, 0.30 if s < 0 else 0.46)
		var fl := 1.0 + 0.12 * sin(t * 17 + s) + 0.07 * sin(t * 29)
		for i in 7: draw_circle(p - Vector2(0, h * 0.05), h * (0.04 + 0.055 * i) * fl * k, Color(1.0, 0.70, 0.30, 0.10 * o))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-h * 0.018, -h * 0.02), p + Vector2(sin(t * 6) * 3, -h * 0.11 * fl * k - 1), p + Vector2(h * 0.018, -h * 0.02), p + Vector2(0, h * 0.002)]), Color(1.0, 0.86, 0.45, k * o))
	for i in 4: draw_arc(c, h * (0.4 + fposmod(t * 0.35 + i * 0.25, 1.0) * 0.8), 0, TAU, 64, Color(1.0, 0.86, 0.55, 0.30 * u(0.4, 0.7) * (1.0 - fposmod(t * 0.35 + i * 0.25, 1.0)) * o), 1.5, true)

# ---- 물리: 진자와 톱니가 맞물려 돈다
func _k_pendulum(c: Vector2, h: float, o: float) -> void:
	for q in [[Vector2(-0.80, 0.28), 0.23, 12, 1.0], [Vector2(-0.80 + 0.34, 0.62), 0.16, 8, -1.5], [Vector2(0.86, -0.42), 0.19, 10, -1.0]]:
		var p: Vector2 = c + q[0] * h
		var r: float = q[1] * h * u(0.0, 0.25)
		var g := PackedVector2Array()
		for i in int(q[2]) * 4: g.append(p + Vector2.from_angle(TAU * i / (int(q[2]) * 4) + t * float(q[3])) * r * (1.0 if i % 4 < 2 else 0.82))
		if r > 2.0:
			draw_colored_polygon(g, Color(0.72, 0.56, 0.28, 0.85 * o))
			draw_circle(p, r * 0.56, Color(0.10, 0.09, 0.12, 0.9 * o))
			for i in 5: draw_line(p, p + Vector2.from_angle(TAU * i / 5 + t * float(q[3])) * r * 0.62, Color(0.72, 0.56, 0.28, o), r * 0.12, true)
	var top := c + Vector2(h * 0.86, -h * 0.42)
	var a := PI / 2 + sin(t * 3.4) * 0.62
	for i in 14: draw_circle(top + Vector2.from_angle(PI / 2 + sin((t - i * 0.028) * 3.4) * 0.62) * h * 0.82, h * 0.040 * (1.0 - i / 15.0), Color(tint, 0.13 * o))
	draw_line(top, top + Vector2.from_angle(a) * h * 0.82, Color(0.86, 0.82, 0.72, o), 2, true)
	draw_circle(top + Vector2.from_angle(a) * h * 0.82, h * 0.045, Color(0.92, 0.74, 0.34, o))

# ---- 화학: 플라스크가 끓고 색이 변한다
func _k_flask(c: Vector2, h: float, o: float) -> void:
	var col := Color(0.86, 0.36, 0.30).lerp(Color(0.95, 0.82, 0.32), u(0.25, 0.5)).lerp(Color(0.36, 0.86, 0.52), u(0.55, 0.8))
	for s: float in [-1.0, 1.0]:
		var p := c + Vector2(s * h * 0.80, h * 0.30)
		var r := h * 0.20
		draw_circle(p, r * 0.93, Color(col, 0.55 * o))
		draw_circle(p - Vector2(0, r * 0.30), r * 0.78, Color(1, 1, 1, 0.08 * o))
		draw_arc(p, r, -PI / 2 + 0.36, PI * 1.5 - 0.36, 48, Color(0.88, 0.95, 0.98, 0.8 * o), 2.5, true)
		for q: float in [-1.0, 1.0]: draw_line(p + Vector2(q * r * 0.35, -r * 0.94), p + Vector2(q * r * 0.35, -r * 1.9), Color(0.88, 0.95, 0.98, 0.8 * o), 2.5, true)
		for i in 18:
			var b: Vector4 = seeds[i]
			var f := fposmod(t * (0.6 + b.z) + b.x, 1.0)
			draw_circle(p + Vector2((b.y - 0.5) * r * (1.2 if f < 0.4 else 0.55) + sin(t * 5 + i) * 3, r * 0.7 - f * r * 3.1), 2 + 5 * b.w * f, Color(col.lightened(0.35), (1.0 - f) * 0.8 * o))

# ---- 조선: 용골에 늑골이 차례로 선다
func _k_hull(c: Vector2, h: float, o: float) -> void:
	var y := c.y + h * 0.62
	var col := Color(0.70, 0.48, 0.26, o)
	var K := PackedVector2Array()
	for i in 31: var x := (i / 30.0 - 0.5) * 2.0; K.append(Vector2(c.x + x * h * 1.12, y - pow(absf(x), 3.0) * h * 0.30))
	poly(K, col, 9, u(0.0, 0.25))
	for i in 13:
		var k := u(0.18 + 0.035 * i, 0.32 + 0.035 * i)
		var b: Vector2 = K[3 + i * 2]
		var x := (i - 6) / 6.0
		var R := PackedVector2Array()
		for j in 11: var v := j / 10.0; R.append(b + Vector2(x * h * 0.05 * v + h * 0.10 * sin(v * PI * 0.5) * (1 if i % 2 else -1) * 0.4, -h * 0.46 * v))
		poly(R, col.lightened(0.15), 5, k)
	for j in 4:
		var P := PackedVector2Array()
		for i in 27: var p: Vector2 = K[2 + i]; P.append(p - Vector2(0, h * (0.09 + 0.11 * j)))
		poly(P, col.darkened(0.12), 4, u(0.62 + 0.05 * j, 0.80 + 0.05 * j))

# ---- 교역품: 궤짝 뚜껑이 튀어 열린다
func _k_crate(c: Vector2, h: float, o: float) -> void:
	var w := card.size.x * 0.86
	var y := c.y + h * 0.40
	var op := u(0.42, 0.66)
	var sh := sin(t * 38.0) * 5.0 * u(0.12, 0.38) * (1.0 - op)
	for i in 9:
		var a := -PI / 2 + (i - 4) * 0.17
		draw_colored_polygon(PackedVector2Array([Vector2(c.x, y), Vector2(c.x, y) + Vector2.from_angle(a - 0.05) * h * 1.3, Vector2(c.x, y) + Vector2.from_angle(a + 0.05) * h * 1.3]), Color(1.0, 0.86, 0.50, 0.16 * op * o))
	for i in 4: draw_rect(Rect2(c.x - w + sh, y + i * h * 0.075, w * 2, h * 0.070), Color(0.50, 0.33, 0.17, o).lightened(0.10 * (i % 2)))
	for x: float in [-0.86, 0.80]: draw_rect(Rect2(c.x + x * w + sh, y, w * 0.09, h * 0.30), Color(0.32, 0.30, 0.30, o))
	var a := -op * 2.0
	var piv := Vector2(c.x - w + sh, y)
	var d := Vector2.from_angle(a)
	var n := d.orthogonal() * -h * 0.075
	draw_colored_polygon(PackedVector2Array([piv, piv + d * w * 2, piv + d * w * 2 + n, piv + n]), Color(0.56, 0.38, 0.20, o))
	for i in 30:
		var s: Vector4 = seeds[i]
		var f := clampf((t / SECONDS - 0.46 - s.x * 0.2) / 0.5, 0, 1)
		if f > 0.0 and f < 1.0: draw_circle(Vector2(c.x + (s.y - 0.5) * w * 2.6 * f, y - sin(f * PI * 0.8) * h * (0.5 + 0.6 * s.z)), 3 + 3 * s.w, Color(1.0, 0.82, 0.36, 1.0 - f))
