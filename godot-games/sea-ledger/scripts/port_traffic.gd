extends Node3D
## 내륙 길의 오가는 짐: 1단계 노새 한 마리 → 5단계 마차 줄. 고장 탈것은 data/port_growth.json 의 road. 보이기만 한다
const Country = preload("res://scripts/port_country.gd")
const Folk = preload("res://scripts/port_folk.gd")
const Arch = preload("res://scripts/port_arch.gd")
var line: Array = []
var ln := 0.0
var cars: Array = []


func setup(r: Array, hf: Callable, lv: int, kind: String, low: bool) -> void:
	for i in r.size() - 1:
		for k in 4:
			var p := (r[i] as Vector2).lerp(r[i + 1], k / 4.0)
			line.append(Vector3(p.x, float(hf.call(p.x, p.y)) + 0.35, -p.y))
	ln = line.size() - 1.0
	var beast := "camel" if "낙타" in kind else ("mule" if "노새" in kind or "나귀" in kind or lv < 3 else "cow")
	var n := [0, 1, 3, 4, 5, 7][lv] as int
	if low: n = mini(n, 3)
	var bm := Country.beast(beast)
	var pull := Country.beast("cow" if lv < 4 else "horse")
	for i in n:
		var c := Node3D.new()
		add_child(c)
		var cart: bool = lv >= 3 and beast != "camel" and i % 2 == 0
		for k in (1 if cart else (1 if lv < 2 else 3)):   # 수레 하나 또는 짐승 세 마리 줄
			var m := MeshInstance3D.new()
			m.mesh = pull if cart else bm
			m.material_override = load("res://scripts/port_city.gd")._arch_mat()
			m.position = Vector3(0, 0, 3.0 if cart else -k * 3.6)
			m.scale = Vector3.ONE * 1.35
			c.add_child(m)
		if cart:
			var w := MeshInstance3D.new()
			w.mesh = Folk._thing("cart", "")
			w.material_override = Folk._stuff_mat("cart")
			w.rotation.y = -PI / 2
			w.scale = Vector3.ONE * 1.5
			c.add_child(w)
		cars.append({"n": c, "t": ln * (i + 0.5) / n, "v": (0.55 if cart else 0.7) * (1.0 if i % 2 else -1.0)})
	_process(0.0)


func _process(dt: float) -> void:
	if ln < 2.0: return
	for c in cars:
		c.t += c.v * dt
		if c.t < 1.0 or c.t > ln - 1.0: c.v = -c.v; c.t = clampf(c.t, 1.0, ln - 1.0)
		var i := int(c.t)
		var p: Vector3 = (line[i] as Vector3).lerp(line[i + 1], c.t - i)
		var d: Vector3 = (line[i + 1] - line[i] as Vector3) * signf(c.v)
		c.n.position = p + Vector3(d.z, 0, -d.x).normalized() * 1.0
		if d.length() > 0.01: c.n.basis = Basis.looking_at(-d.normalized(), Vector3.UP)
