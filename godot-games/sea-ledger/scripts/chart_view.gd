class_name ChartView
extends Control
## 확대해도 깨지지 않는 해도. 사진 한 장이 아니라 실제 해안선·강(Natural Earth, 공개 자료)을 선과 면으로 그린다.
## 자료: tools/chart_vector.py → data/chart.bin(세 단계 자세함), data/chart_names.json(해역 27조각 · 바다 이름 · 산과 숲 자리)
## 좌표: 메르카토르 비율. 가로 0~1 = 경도 -180~180, 세로는 같은 자. MapUI 가 가운데(center)와 배율(k = 세계 가로의 픽셀)을 준다.

const Y0 := 0.1122594
const Y1 := 0.7096004
var center := Vector2(0.5, 0.4)
var k := 1280.0
var picked := -1            # 고른 해역 번호
var zones: Array = []
var names: Array = []
var head := {}
var _blob: PackedByteArray
var _lod := -1
var _tiles := {}            # "lod:번호" → [땅, 강, 해안]
var _sea: ColorRect
var _hold: Node2D
var _top: Node2D
var _edge: Node2D
var _mats := {}
var _bins: Array = []       # 단계마다 {칸: [그림]}
var _glyph: Texture2D
var _zone_img: Image
var _rose: Texture2D
const BIN := 48.0

static func merc(lon: float, lat: float) -> Vector2:
	return Vector2((lon + 180.0) / 360.0, 0.5 - log(tan(PI / 4.0 + deg_to_rad(clampf(lat, -84.0, 84.0)) / 2.0)) / TAU)

static func geo(f: Vector2) -> Vector2:   # 경도, 위도
	return Vector2(f.x * 360.0 - 180.0, rad_to_deg(2.0 * atan(exp((0.5 - f.y) * TAU)) - PI / 2.0))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	clip_contents = true
	var fa := FileAccess.open("res://data/chart.bin", FileAccess.READ)
	fa.get_32()
	var n := fa.get_32()
	head = JSON.parse_string(fa.get_buffer(n).get_string_from_utf8())
	_blob = fa.get_buffer(fa.get_length() - fa.get_position())
	var nm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chart_names.json"))
	zones = nm.zones
	names = nm.names
	for l in nm.glyphs:
		var b := {}
		for g in l:
			var key := Vector2i(int(float(g[0]) * BIN), int(float(g[1]) * BIN))
			if not b.has(key): b[key] = []
			b[key].append(g)
		_bins.append(b)
	_glyph = load("res://assets/ui/chart/chart_glyphs.png")
	_rose = load("res://assets/ui/chart/chart_compass.png")
	var field: Texture2D = load("res://assets/ui/chart/chart_field.png")
	var ztex: Texture2D = load("res://assets/ui/chart/chart_zone.png")
	_zone_img = ztex.get_image()
	if _zone_img.is_compressed(): _zone_img.decompress()
	_sea = ColorRect.new()
	_sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sea.show_behind_parent = true
	_mats.sea = _mat("chart_sea")
	_mats.sea.set_shader_parameter("zone", ztex)
	_sea.material = _mats.sea
	add_child(_sea)
	_mats.land = _mat("chart_land")
	_mats.under = _line(Color(0.24, 0.17, 0.10, 0.30), 4.5)
	_mats.coast = _line(Color(0.25, 0.15, 0.07), 1.7)
	_mats.river = _line(Color(0.27, 0.45, 0.45, 0.85), 1.2)
	_mats.edge = _line(Color(0.36, 0.20, 0.10, 0.55), 1.3)
	for m in ["sea", "land"]:
		_mats[m].set_shader_parameter("field", field)
		_mats[m].set_shader_parameter("relief", load("res://assets/ui/chart/chart_relief.webp"))   # 실제 수심·산맥(tools/chart_relief.py)
	_hold = Node2D.new()
	_hold.show_behind_parent = true
	add_child(_hold)
	_top = Node2D.new()   # 해안선·강은 땅 면보다 위
	_top.show_behind_parent = true
	add_child(_top)
	_edge = Node2D.new()
	_edge.show_behind_parent = true
	add_child(_edge)
	_build_edges(nm.edges)
	resized.connect(refresh)

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	m.set_shader_parameter("yr", Vector2(Y0, Y1))
	return m

func _line(c: Color, w: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chart_line.gdshader")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("width", w)
	return m

func _strip(p: PackedVector2Array, uv: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	if not uv.is_empty(): a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(3, 3, 2))
	return m

func _inst(m: ArrayMesh, mat: ShaderMaterial, to: Node2D) -> MeshInstance2D:
	var i := MeshInstance2D.new()
	i.mesh = m
	i.material = mat
	to.add_child(i)
	return i

func _build_edges(e: Array) -> void:   # 해역 경계: 끊어진 선으로
	var p := PackedVector2Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for l in e:
		for i in range(l.size() - 1):
			var a := Vector2(l[i][0], l[i][1])
			var b := Vector2(l[i + 1][0], l[i + 1][1])
			var cuts := maxi(1, int(a.distance_to(b) / 0.0011))
			for j in cuts:
				if j % 2 == 1: continue
				var s := a.lerp(b, float(j) / cuts)
				var t := a.lerp(b, float(j + 1) / cuts)
				var nn := (t - s).normalized().orthogonal()
				var o := p.size()
				p.append_array([s, s, t, t])
				uv.append_array([nn, -nn, nn, -nn])
				ix.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	if p.is_empty(): return
	_inst(_strip(p, uv, ix), _mats.edge, _edge)

func _tile(l: int, i: int) -> Array:
	var key := "%d:%d" % [l, i]
	if _tiles.has(key): return _tiles[key]
	var d: Dictionary = head.lods[l].t[i]
	var raw := _blob.slice(int(d.z[0]), int(d.z[0]) + int(d.z[1])).decompress(int(d.z[2]), FileAccess.COMPRESSION_DEFLATE)
	var n: Array = d.n
	var o := 0
	var out: Array = []
	if int(n[1]) > 0:
		var v := _v2(raw, o, int(n[0])); o += int(n[0]) * 8
		var ix := raw.slice(o, o + int(n[1]) * 4).to_int32_array(); o += int(n[1]) * 4
		out.append(_inst(_strip(v, PackedVector2Array(), ix), _mats.land, _hold))
	for q in 2:
		var nv := int(n[2 + q * 2])
		var ni := int(n[3 + q * 2])
		if nv == 0: continue
		var v := _v2(raw, o, nv); o += nv * 8
		var u := _v2(raw, o, nv); o += nv * 8
		var ix := raw.slice(o, o + ni * 4).to_int32_array(); o += ni * 4
		var m := _strip(v, u, ix)
		if q == 0:
			out.append(_inst(m, _mats.under, _top))
			out.append(_inst(m, _mats.coast, _top))
		else: out.append(_inst(m, _mats.river, _top))
	_tiles[key] = out
	return out

func _v2(raw: PackedByteArray, o: int, n: int) -> PackedVector2Array:
	var f := raw.slice(o, o + n * 8).to_float32_array()
	var v := PackedVector2Array()
	v.resize(n)
	for i in n: v[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return v

func px(f: Vector2) -> Vector2:
	return size * 0.5 + (f - center) * k

func at(p: Vector2) -> Vector2:
	return center + (p - size * 0.5) / k

func zone_at(p: Vector2) -> int:   # 화면 자리 → 해역 번호(-1 = 먼바다)
	var f := at(p)
	var u := Vector2i(int(fposmod(f.x, 1.0) * _zone_img.get_width()), int((f.y - Y0) / (Y1 - Y0) * _zone_img.get_height()))
	if u.y < 0 or u.y >= _zone_img.get_height(): return -1
	return int(round(_zone_img.get_pixelv(u).r * 255.0 / 8.0)) - 1

func grid_step() -> float:
	var deg := 95.0 * 360.0 / k
	for s in [1.0, 2.0, 5.0, 10.0, 15.0, 30.0]:
		if deg <= s: return s
	return 30.0

func look(c: Vector2, kk: float) -> void:
	center = c
	k = kk
	refresh()

func refresh() -> void:
	if _sea == null or size.x < 2.0: return
	for m in ["sea", "land"]:
		_mats[m].set_shader_parameter("center", center)
		_mats[m].set_shader_parameter("k", k)
		_mats[m].set_shader_parameter("px", size)
	_mats.sea.set_shader_parameter("grid_step", grid_step())
	_mats.sea.set_shader_parameter("picked", float(picked))
	var fat := clampf(0.85 + log(k / 1200.0) / log(2.0) * 0.14, 0.7, 1.6)
	_mats.coast.set_shader_parameter("width", 1.55 * fat)
	_mats.under.set_shader_parameter("width", 4.2 * fat)
	_mats.river.set_shader_parameter("width", 1.0 * fat)
	var l := 0 if k < 3000.0 else (1 if k < 13000.0 else 2)
	var see := Rect2(at(Vector2.ZERO), size / k)
	var show := {}
	var ts: Array = head.lods[l].t
	for i in ts.size():
		var r: Array = ts[i].r
		var b := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		if not b.intersects(see): continue
		show["%d:%d" % [l, i]] = true
		for n in _tile(l, i):
			n.visible = true
			n.position = px(b.position)
			n.scale = b.size * k
	for key in _tiles:
		if not show.has(key):
			for n in _tiles[key]: n.visible = false
	if _tiles.size() > 90:   # 오래 안 본 조각은 치운다(폰 메모리)
		for key in _tiles.keys():
			if not show.has(key):
				for n in _tiles[key]: n.queue_free()
				_tiles.erase(key)
	_edge.position = px(Vector2.ZERO)
	_edge.scale = Vector2(k, k)
	_lod = l
	queue_redraw()

func _draw() -> void:
	if _bins.is_empty(): return
	# 산·숲·모래: 화면에서 늘 같은 크기라 또렷하다
	var l := 0 if k < 3000.0 else (1 if k < 9500.0 else 2)
	var gap: float = [0.0125, 0.0052, 0.0021][l] * k
	var s := clampf(gap * 1.45, 15.0, 54.0)
	var a := at(Vector2(-s, -s)) * BIN
	var b := at(size + Vector2(s, s * 2.0)) * BIN
	var thin := gap > 90.0
	var fade := clampf(1.0 - (gap - 90.0) / 160.0, 0.35, 1.0)
	for y in range(int(floor(a.y)), int(floor(b.y)) + 1):
		for x in range(int(floor(a.x)), int(floor(b.x)) + 1):
			for g in _bins[l].get(Vector2i(x, y), []):
				var p := px(Vector2(g[0], g[1]))
				var w: float = s * float(g[4]) * (1.0 if int(g[2]) == 0 else 0.86)
				draw_texture_rect_region(_glyph, Rect2(p.x - w * 0.5, p.y - w * 0.86, w, w), Rect2(int(g[3]) * 128, int(g[2]) * 128, 128, 128), Color(1, 1, 1, fade if thin else 1.0))
	if k < 7000.0:
		for o in [Vector2(0.383, 0.417), Vector2(0.722, 0.530), Vector2(0.118, 0.470)]:
			var w := clampf(k * 0.055, 46.0, 120.0)
			draw_texture_rect(_rose, Rect2(px(o) - Vector2(w, w) * 0.5, Vector2(w, w)), false, Color(1, 1, 1, 0.85))
	_labels()
	_frame()

func _labels() -> void:
	var font: Font = ThemeDB.fallback_font if L.body_font == null else L.body_font
	var used: Array[Rect2] = []
	var lang := 5 + ["ko", "en", "ja", "zh"].find(str(L.lang).substr(0, 2)) if ["ko", "en", "ja", "zh"].has(str(L.lang).substr(0, 2)) else 6
	for i in zones.size():
		var z: Dictionary = zones[i]
		var room := float(z.room) * k
		if room < 9.0 and i != picked: continue
		var fs := int(clampf(room * 0.42, 13.0, 30.0))
		_spread(font, L.t("SEA_" + str(z.id).to_upper()), px(Vector2(z.at[0], z.at[1])), fs, 2.0 + fs * 0.12, Color(0.13, 0.22, 0.20, 0.92), used)
	var zl := log(k / 256.0) / log(2.0) + 0.6
	for n in names:
		if n[0] == "ocean" or float(n[4]) > zl: continue
		if float(n[3]) * k < 16.0: continue
		var p := px(Vector2(n[1], n[2]))
		if p.x < -60 or p.y < -20 or p.x > size.x + 60 or p.y > size.y + 20: continue
		var t := str(n[lang])
		if t == "": continue
		_spread(font, t, p, 14 if n[0] == "sea" else 12, 1.0 if n[0] == "sea" else 0.0, Color(0.17, 0.30, 0.29, 0.85) if n[0] != "strait" else Color(0.32, 0.22, 0.14, 0.8), used)

func _spread(font: Font, t: String, c: Vector2, fs: int, gap: float, col: Color, used: Array[Rect2]) -> void:
	var w := 0.0
	for ch in t: w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + gap
	var r := Rect2(c.x - w * 0.5 - 4, c.y - fs * 0.8, w + 8, fs * 1.3)
	for u in used:
		if u.intersects(r): return
	used.append(r)
	var x := c.x - w * 0.5
	for ch in t:
		draw_string_outline(font, Vector2(x, c.y + fs * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.80, 0.85, 0.76, 0.45))
		draw_string(font, Vector2(x, c.y + fs * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + gap

func _frame() -> void:   # 해도 테두리: 경위도 눈금 자
	var ink := Color(0.27, 0.16, 0.07)
	var pap := Color(0.90, 0.79, 0.58)
	var st := grid_step() / 5.0 if grid_step() >= 5.0 else grid_step() / 2.0
	draw_rect(Rect2(0, 0, size.x, 9), pap)
	draw_rect(Rect2(0, size.y - 9, size.x, 9), pap)
	draw_rect(Rect2(0, 0, 9, size.y), pap)
	draw_rect(Rect2(size.x - 9, 0, 9, size.y), pap)
	var g0 := geo(at(Vector2.ZERO))
	var g1 := geo(at(size))
	var i := int(floor(g0.x / st))
	while i * st < g1.x:
		if posmod(i, 2) == 0:
			var a := clampf(px(merc(i * st, 0)).x, 9, size.x - 9)
			var b := clampf(px(merc((i + 1) * st, 0)).x, 9, size.x - 9)
			for y in [3.0, size.y - 6.0]: draw_rect(Rect2(a, y, b - a, 3), ink)
		i += 1
	i = int(floor(g1.y / st))
	while i * st < g0.y:
		if posmod(i, 2) == 0:
			var a := clampf(px(merc(0, (i + 1) * st)).y, 9, size.y - 9)
			var b := clampf(px(merc(0, i * st)).y, 9, size.y - 9)
			for x in [3.0, size.x - 6.0]: draw_rect(Rect2(x, a, 3, b - a), ink)
		i += 1
	draw_rect(Rect2(0.5, 0.5, size.x - 1, size.y - 1), ink, false, 1.0)
	draw_rect(Rect2(9, 9, size.x - 18, size.y - 18), ink, false, 1.5)
