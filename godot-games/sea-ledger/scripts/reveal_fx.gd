extends Control
## 지식카드 분류별 발견 연출. GPT 원화 두 겹(뒤 장면 _bg, 앞을 가리는 것 _fg) 사이에서 카드가 드러난다.
## 뒤 장면은 천천히 다가오고, 앞의 것은 분류마다 다르게 물러난다: 흙·바위는 부서지고, 풀은 갈라지고, 칼은 부딪힌다. 보상·확률과는 무관하다.

## 분류 → [원화, 물러나는 방식, 바탕빛, 첫 소리, 절정 소리]
const KIND := {
	"Site": ["site", "sink", Color(1.0, 0.78, 0.46), "whoosh", "bell"], "Architecture": ["architecture", "lay", Color(0.62, 0.78, 1.0), "whoosh", "bell"],
	"Geography": ["geography", "rise", Color(1.0, 0.66, 0.50), "whoosh", "paper"], "Weather": ["weather", "wave", Color(0.70, 0.80, 1.0), "whoosh", "shot"],
	"Navigation": ["navigation", "lay", Color(1.0, 0.76, 0.42), "paper", "bell"], "Zoology": ["zoology", "part", Color(0.72, 0.92, 0.60), "whoosh", "paper"],
	"Botany": ["botany", "part", Color(0.86, 1.0, 0.60), "paper", "coin"], "Medicine": ["medicine", "lay", Color(0.70, 1.0, 0.80), "paper", "coin"],
	"Relic": ["relic", "break", Color(1.0, 0.72, 0.40), "paper", "coin"], "Lost": ["lost", "lay", Color(1.0, 0.70, 0.56), "whoosh", "bell"],
	"Mineral": ["mineral", "break", Color(1.0, 0.70, 0.42), "reel_hit", "coin"], "Astronomy": ["astronomy", "lay", Color(0.70, 0.80, 1.0), "whoosh", "bell"],
	"Myth": ["myth", "lay", Color(1.0, 0.80, 0.50), "whoosh", "bell"], "Mystery": ["mystery", "lay", Color(0.60, 1.0, 0.86), "whoosh", "bell"],
	"Military": ["military", "clash", Color(1.0, 0.62, 0.36), "whoosh", "shot"], "Art": ["art", "lay", Color(1.0, 0.76, 0.50), "paper", "coin"],
	"Language": ["language", "lay", Color(1.0, 0.84, 0.58), "paper", "stamp"], "Philosophy": ["philosophy", "lay", Color(1.0, 0.78, 0.46), "paper", "bell"],
	"Physics": ["physics", "lay", Color(0.76, 0.88, 1.0), "bell", "bell"], "Chemistry": ["chemistry", "lay", Color(0.62, 1.0, 0.70), "paper", "coin"],
	"Shipbuilding": ["shipbuilding", "lay", Color(1.0, 0.78, 0.50), "rope", "bell"], "Goods": ["goods", "lay", Color(1.0, 0.74, 0.44), "paper", "coin"]}
const SECONDS := 2.3
const AT := 0.70   # 앞의 것이 물러나기 시작하는 때(연출 길이의 비율)
static var _g: GradientTexture2D
var move := "lay"
var tint := Color.WHITE
var card := Rect2()
var t := 0.0
var bg: Texture2D
var fg: Texture2D
var front: Control
var seeds: Array[Vector4] = []

static func _glow() -> Texture2D:   # 가장자리가 고르게 사라지는 둥근 빛
	if _g == null:
		var gd := Gradient.new()
		gd.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		gd.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0)])
		_g = GradientTexture2D.new()
		_g.gradient = gd
		_g.fill = GradientTexture2D.FILL_RADIAL
		_g.fill_from = Vector2(0.5, 0.5)
		_g.fill_to = Vector2(1.0, 0.5)
		_g.width = 256
		_g.height = 256
	return _g

static func has(field: String) -> bool:
	return KIND.has(field)

## front 는 카드 앞에 놓는다(부르는 쪽이 자리를 잡아 준다)
func start(field: String, card_rect: Rect2) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var q: Array = KIND.get(field, KIND.Site)
	bg = load("res://assets/reveal/%s_bg.webp" % q[0])
	fg = load("res://assets/reveal/%s_fg.webp" % q[0])
	move = q[1]
	tint = q[2]
	card = card_rect
	front = Control.new()
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_draw_front)
	var r := RandomNumberGenerator.new()
	r.seed = hash(field)
	for i in 120: seeds.append(Vector4(r.randf(), r.randf(), r.randf(), r.randf()))
	_play(q[3])
	get_tree().create_timer(SECONDS * AT).timeout.connect(func(): if is_inside_tree(): _play(q[4]))

func _play(n: String) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s: s.play(n)

func _process(d: float) -> void:
	t += d
	queue_redraw()
	if front: front.queue_redraw()

func u(a: float, b: float) -> float:   # 연출 진행 0~1 구간
	return smoothstep(a, b, t / SECONDS)

## 화면을 꽉 채우는 자리. 카드 가운데를 축으로 키운다.
func _cover(zoom: float, slide := Vector2.ZERO) -> Rect2:
	var s := size
	var k := maxf(s.x / 1920.0, s.y / 1080.0) * zoom
	var full := Vector2(1920, 1080) * k
	var at := card.get_center()
	var p := (s - full / zoom) * 0.5
	return Rect2(at + (p - at) * zoom + slide, full)

func _draw() -> void:
	var push := 1.16 - 0.12 * smoothstep(0.0, 1.0, t / 6.0)
	draw_texture_rect(bg, _cover(push, Vector2(sin(t * 0.35), cos(t * 0.27)) * size.y * 0.006), false, Color(1, 1, 1, u(0.0, 0.22)))
	var c := card.get_center()
	var h := size.y
	if move == "wave":   # 번개: 뒤 장면이 하얗게 번쩍인다
		var z := maxf(0.0, 1.0 - absf(t - SECONDS * AT) * 7.0) + 0.6 * maxf(0.0, 1.0 - absf(t - SECONDS * 0.34) * 11.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.80, 0.88, 1.0, 0.55 * minf(z, 1.0)))
	# 왼쪽 위에서 비스듬히 드는 빛
	for i in 4:
		var x := h * (-0.10 + 0.17 * i) + sin(t * 0.3 + i * 1.7) * h * 0.02
		var a := (0.05 + 0.02 * sin(t * 0.8 + i * 2.1)) * u(0.15, 0.6)
		draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + h * 0.07, 0), Vector2(x + h * 0.86, h), Vector2(x + h * 0.52, h)]), PackedColorArray([Color(tint, a), Color(tint, a), Color(tint, 0), Color(tint, 0)]))
	# 카드 뒤에서 번지는 빛: 드러날 때 한 번 크게
	var hit := clampf((t / SECONDS - AT) * 2.6, 0.0, 1.0)
	var gr := card.size.y * (1.25 + 0.5 * hit)
	draw_texture_rect(_glow(), Rect2(c - Vector2.ONE * gr, Vector2.ONE * gr * 2.0), false, Color(tint, 0.30 * u(0.2, 0.7) + 0.6 * sin(hit * PI)))

func _draw_front() -> void:
	var h := size.y
	var o := u(AT, AT + 0.38)   # 물러난 정도
	var come := u(0.05, 0.42)
	var drift := Vector2(-cos(t * 0.35), sin(t * 0.27)) * h * 0.010
	var R := _cover(1.05, drift)
	match move:
		"break": _shatter(R, come, o)
		"part":   # 풀숲이 눈앞에서 양옆으로 비켜난다(다가가며 벌어진다)
			var z := _cover(1.05 + 0.10 * (1.0 - come) + 0.34 * ease(o, 0.5), drift + Vector2(sin(t * 1.6) * h * 0.004, h * 0.06 * o))
			front.draw_texture_rect(fg, z, false, Color(1, 1, 1, come))
		"clash":   # 두 칼이 날아와 부딪히고, 불꽃이 튄 뒤 흐려진다
			var k := u(0.30, AT - 0.02)
			var z := _cover(2.0 - 0.95 * k * k, drift)
			front.draw_texture_rect(fg, z, false, Color(1, 1, 1, k * (1.0 - o)))
			_sparks(card.get_center(), h, 60)
		"sink": front.draw_texture_rect(fg, Rect2(R.position + Vector2(0, h * (0.16 * o - 0.10 * (1.0 - come))), R.size), false, Color(1, 1, 1, come))
		"rise": front.draw_texture_rect(fg, Rect2(R.position + Vector2(0, h * (0.35 * (1.0 - ease(come, 0.4)) + 0.27 * o)), R.size), false, Color(1, 1, 1, come))
		"wave": front.draw_texture_rect(fg, Rect2(R.position + Vector2(sin(t * 0.9) * h * 0.02, h * (0.10 * (1.0 - come) + 0.02 * sin(t * 1.4))), R.size), false, Color(1, 1, 1, come))
		_: front.draw_texture_rect(fg, Rect2(R.position + Vector2(-h * 0.28, h * 0.12) * (1.0 - ease(come, 0.35)), R.size), false, Color(1, 1, 1, come))
	# 떠다니는 먼지(비 오는 장면은 빗줄기)
	for i in 46:
		var s := seeds[i]
		if move in ["wave", "clash"]:
			var y := fmod(s.y + t * (1.1 + s.z * 0.5), 1.0)
			var p := Vector2(s.x * size.x - y * h * 0.10, y * h)
			front.draw_line(p, p + Vector2(-h * 0.008, h * 0.05), Color(0.8, 0.88, 1.0, 0.16 * u(0.1, 0.4)), 1.2, true)
		else:
			var p := Vector2(fmod(s.x + t * 0.012 * (0.4 + s.z), 1.0) * size.x * 0.7, h * (0.5 + 0.5 * sin(s.y * TAU + t * (0.10 + 0.12 * s.w))))
			front.draw_circle(p, h * (0.0012 + 0.0022 * s.z), Color(tint, (0.20 + 0.30 * s.w) * (0.5 + 0.5 * sin(t * (0.8 + s.z) + s.x * 9.0)) * u(0.2, 0.6)))

## 흙덩이·바위: 떨리다가 조각나 쏟아진다
func _shatter(R: Rect2, come: float, o: float) -> void:
	var q := (t / SECONDS - 0.32) / (AT - 0.32)
	var shake := Vector2(sin(t * 71.0), cos(t * 57.0)) * size.y * 0.006 * clampf(q, 0.0, 1.0) * (1.0 - o)
	if o <= 0.0:
		front.draw_texture_rect(fg, Rect2(R.position + shake, R.size), false, Color(1, 1, 1, come))
		return
	var T := (t - SECONDS * AT)
	var N := Vector2i(26, 18)
	var cs := Vector2(1920.0 / N.x, 1080.0 / N.y)
	var k := R.size.x / 1920.0
	var mid := (card.get_center() - R.position) / k
	for y in N.y:
		for x in N.x:
			var s := seeds[(x * 7 + y * 13 + x * y) % 120]
			var src := Rect2(Vector2(x, y) * cs, cs)
			var c := src.get_center()
			var v := (c - mid) * (1.5 + s.x) + Vector2((s.y - 0.5) * 500.0, -260.0 * s.z)
			var p := c + v * T * 0.8 + Vector2(0, 1500.0) * T * T
			front.draw_set_transform(R.position + p * k, (s.w - 0.5) * T * 9.0, Vector2.ONE * k * (1.0 - 0.35 * o))
			front.draw_texture_rect_region(fg, Rect2(-cs * 0.5, cs), src, Color(1, 1, 1, 1.0 - o))
	front.draw_set_transform(Vector2.ZERO)
	for i in 40:   # 흙먼지
		var s := seeds[i + 60]
		var p := card.get_center() + Vector2(cos(s.x * TAU), sin(s.x * TAU) * 0.7) * size.y * (0.12 + 0.5 * s.y) * ease(minf(T * 1.3, 1.0), 0.4)
		front.draw_circle(p, size.y * (0.02 + 0.05 * s.z) * (1.0 + T), Color(0.50, 0.38, 0.26, 0.10 * (1.0 - u(AT, AT + 0.7))))

func _sparks(c: Vector2, h: float, n: int) -> void:
	var T := t - SECONDS * (AT - 0.04)
	if T < 0.0 or T > 0.9: return
	front.draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.95, 0.85, 0.5 * maxf(0.0, 1.0 - T * 6.0)))
	for i in n:
		var s := seeds[i + 40]
		var v := Vector2(cos(s.x * TAU), sin(s.x * TAU)) * h * (0.25 + 1.1 * s.y)
		var p := c + v * T + Vector2(0, h * 0.9) * T * T
		front.draw_line(p, p - (v + Vector2(0, h * 1.8) * T) * 0.03, Color(1.0, 0.75 + 0.2 * s.z, 0.35, 1.0 - T / 0.9), 2.0, true)
