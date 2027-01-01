extends Control
## 보상 연출(공용): 봉인된 카드가 떠오름 → 희귀도 색 빛줄기 → 뒤집혀 정체 공개 → 얻은 까닭 → 두카트·명성·경험치가 차오름.
## 까닭 없이 주는 보상은 이 장면을 쓸 수 없다(why 가 비면 카드를 그리지 않는다). 누르면 바로 다 보이고, 한 번 더 누르면 닫힌다.
signal closed
const RevealFx := preload("res://scripts/reveal_fx.gd")
const RAR := {"Common": Color(0.80, 0.74, 0.62), "Uncommon": Color(0.42, 0.74, 0.40), "Rare": Color(0.34, 0.60, 0.95), "Epic": Color(0.72, 0.42, 0.92), "Legendary": Color(1.0, 0.74, 0.22)}
const RANK := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
var col := Color(1, 0.8, 0.4)
var rank := 0
var t := 0.0
var rays := 0.0
var card: Control
var face: Control
var back: Control
var info: VBoxContainer
var bits: Array = []
var done := false
var tw: Tween
var center := Vector2.ZERO


## d = {title, name, rarity, field(원판 분류: 발견 장면을 고른다), desc, icon(Texture2D), why, coins, fame, xp, button}
func play(d: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vs := get_viewport_rect().size
	var nar := vs.y < 420.0
	col = RAR.get(str(d.get("rarity", "")), Color(1.0, 0.78, 0.36))
	rank = maxi(0, RANK.find(str(d.get("rarity", "Common"))))
	var cs := Vector2(150, 214) if nar else Vector2(266, 380)
	center = Vector2(vs.x * (0.27 if nar else 0.30), vs.y * 0.52)
	# 뒤 배경: 방금 있던 곳이 흐려지고 카드의 빛깔로 물든다(오너 2026-12-27 22:53 "배경이랑 매치가 안 되는")
	var melt := ColorRect.new()
	melt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	melt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	melt.show_behind_parent = true
	var mm := ShaderMaterial.new()
	mm.shader = Shader.new()
	mm.shader.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 tone : source_color;
uniform vec2 mid = vec2(0.3, 0.52);
uniform float k = 1.0;
void fragment() {
	vec3 c = vec3(0.0); float w = 0.0;
	for (int i = 0; i < 12; i++) { float a = float(i) * 2.4; vec2 o = vec2(cos(a), sin(a)) * sqrt(float(i) + 0.5) * 0.010 * k; c += textureLod(scr, SCREEN_UV + o, 3.0 * k).rgb; w += 1.0; }
	c /= w;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g), 0.45) * mix(vec3(1.0), tone * 1.5, 0.45);
	float d = distance(UV * vec2(1.6, 1.0), mid * vec2(1.6, 1.0));
	c = c * mix(0.62, 0.16, smoothstep(0.15, 1.1, d)) + tone * 0.16 * smoothstep(0.75, 0.0, d);
	COLOR = vec4(mix(textureLod(scr, SCREEN_UV, 0.0).rgb, c, k), 1.0);
}"""
	mm.set_shader_parameter("tone", Vector3(col.r, col.g, col.b))
	mm.set_shader_parameter("mid", center / vs)
	mm.set_shader_parameter("k", 0.0)
	melt.material = mm
	add_child(melt)
	create_tween().tween_method(func(q: float): mm.set_shader_parameter("k", q), 0.0, 1.0, 0.6)
	var title := _text(str(d.title), 20 if nar else 34, Color(1.0, 0.88, 0.58), true)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 4 if nar else 34
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.offset_left = vs.x * (0.48 if d.get("name", "") != "" and str(d.get("why", "")) != "" else 0.24)   # 카드에 가리지 않게 글 쪽에
	add_child(title)
	var with_card: bool = d.get("name", "") != "" and str(d.get("why", "")) != ""
	card = Control.new()
	card.size = cs
	card.pivot_offset = cs * 0.5
	card.position = center - cs * 0.5
	add_child(card)
	back = _shadow(cs)   # 뒷면: 지금 있는 대륙의 카드 뒷면
	var seal := TextureRect.new()
	seal.texture = load("res://assets/tablegame/back_%s.webp" % load("res://scripts/album.gd").back())
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.size = cs
	seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(seal)
	card.add_child(back)
	face = _shadow(cs)   # 앞면: 원화가 카드를 꽉 채우고 귀한 정도에 맞는 조각 테를 두른다
	var plate := 0.19
	var tx: Texture2D = d.get("icon")
	var art := ColorRect.new()
	art.size = cs
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/card_face.gdshader")
	var full: bool = tx != null and tx.resource_path.contains("/cards/")
	fm.set_shader_parameter("has_art", 1.0 if full else 0.0)
	if full:
		fm.set_shader_parameter("art", tx)
		fm.set_shader_parameter("art_ratio", float(tx.get_width()) / tx.get_height())
	fm.set_shader_parameter("tint", col.darkened(0.15))
	fm.set_shader_parameter("tier", float(rank))
	fm.set_shader_parameter("plate", plate)
	art.material = fm
	face.add_child(art)
	if not full and tx:   # 원화가 아직 없는 카드: 그림을 가운데 놓는다
		var ic := TextureRect.new()
		ic.texture = tx
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(cs.x * 0.18, cs.y * 0.14)
		ic.size = Vector2(cs.x * 0.64, cs.y * 0.54)
		face.add_child(ic)
	var nm := _text(str(d.get("name", "")), 16 if nar else 25, Color(1.0, 0.94, 0.80), true)
	var fs := nm.get_theme_font_size("font_size")
	var fw := nm.get_theme_font("font").get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if fw > cs.x * 0.74: nm.add_theme_font_size_override("font_size", maxi(10, int(fs * cs.x * 0.74 / fw)))
	nm.position = Vector2(cs.x * 0.12, cs.y * (1.0 - plate + 0.012))
	nm.size = Vector2(cs.x * 0.76, cs.y * 0.085)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.add_theme_constant_override("outline_size", 3)
	nm.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02))
	face.add_child(nm)
	var rr := _text("★".repeat(rank + 1) + "  " + str(d.get("rarity_name", "")), 11 if nar else 16, col.lightened(0.35), true)
	rr.position = Vector2(cs.x * 0.12, cs.y * (1.0 - plate + 0.095))
	rr.size = Vector2(cs.x * 0.76, cs.y * 0.05)
	rr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face.add_child(rr)
	face.visible = false
	card.add_child(face)
	card.visible = with_card
	# 오른쪽: 설명 · 얻은 까닭 · 보상
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 5 if nar else 12)
	info.position = Vector2(vs.x * (0.48 if with_card else 0.24), vs.y * (0.17 if nar else 0.22))
	info.size = Vector2(vs.x * (0.48 if with_card else 0.52), vs.y * 0.7)
	add_child(info)
	if str(d.get("desc", "")) != "":
		var ds := _text(str(d.desc), 15 if nar else 21, Color(0.96, 0.91, 0.80))
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(ds)
	if str(d.get("why", "")) != "":
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UISkin.card(nar))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		pc.add_child(v)
		v.add_child(_text(L.t("RW_WHY"), 13 if nar else 16, Color(0.60, 0.36, 0.12), true))
		var wy := _text(str(d.why), 14 if nar else 19, Color(0.22, 0.13, 0.06))
		wy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(wy)
		info.add_child(pc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14 if nar else 26)
	info.add_child(row)
	var counts: Array = []
	for r in [["coin", int(d.get("coins", 0))], ["star", int(d.get("fame", 0))], ["compass", int(d.get("xp", 0))]]:
		if r[1] > 0:
			var p := UISkin.pair(r[0], 18 if nar else 28)
			p.tooltip_text = L.t({"coin": "DUCATS", "star": "RW_FAME", "compass": "RW_XP"}[r[0]])
			row.add_child(p)
			counts.append([p.get_node("V"), r[1]])
	for extra in d.get("extra", []):
		var x := _text(str(extra), 14 if nar else 18, Color(1.0, 0.86, 0.52))
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(x)
	var btn := UISkin.button(str(d.get("button", L.t("RW_CARD"))), "gold", Vector2(200, 46) if nar else Vector2(260, 64))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.pressed.connect(_close)
	info.add_child(btn)
	for i in 46 + rank * 26:   # 금가루
		bits.append([randf() * TAU, randf_range(0.4, 1.0), randf_range(1.5, 4.2), randf()])
	modulate.a = 0.0
	info.modulate.a = 0.0
	for c in counts:
		(c[0] as Label).text = "0"
	var fx: Control = null
	if with_card and RevealFx.has(str(d.get("field", ""))):   # 분류별 발견 순간
		fx = RevealFx.new()
		add_child(fx)
		fx.start(str(d.field), Rect2(center - cs * 0.5, cs))
		move_child(fx, 0)   # 장면은 맨 뒤, 가리는 것은 카드 바로 앞
		add_child(fx.front)
		move_child(fx.front, card.get_index() + 1)
	tw = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	if with_card:
		card.scale = Vector2(0.3, 0.3)
		card.rotation = -0.25
		tw.tween_callback(func(): _sfx("paper"))
		tw.tween_property(card, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "rotation", 0.0, 0.55)
		for i in 3 + rank:   # 귀할수록 오래 두근거린다
			tw.tween_property(card, "scale", Vector2.ONE * (1.03 + 0.015 * i), 0.10)
			tw.tween_property(card, "scale", Vector2.ONE, 0.10)
		if fx: tw.tween_interval(maxf(0.05, RevealFx.SECONDS * 0.92 - 0.8 - 0.2 * (3 + rank)))
		tw.tween_property(card, "scale:x", 0.02, 0.16).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			back.visible = false
			face.visible = true
			_sfx("win"))
		tw.tween_property(card, "scale", Vector2(1.10, 1.10), 0.18).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "rays", 1.0, 0.35)
		tw.tween_property(card, "scale", Vector2.ONE, 0.2)
	else:
		tw.tween_callback(func(): _sfx("win"))
		tw.tween_property(self, "rays", 0.7, 0.35)
	tw.tween_property(info, "modulate:a", 1.0, 0.3)
	for c in counts:
		tw.tween_callback(func(): _sfx("coin"))
		tw.tween_method(func(v: float): (c[0] as Label).text = "+%d" % int(round(v)), 0.0, float(c[1]), 0.45)
	tw.tween_callback(func(): done = true)


func _shadow(cs: Vector2) -> Panel:   # 카드 밑 그림자만 있는 빈 판(카드 비율 0.7)
	var p := Panel.new()
	p.size = cs
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0, 0, 0, 0)
	f.draw_center = false
	f.set_corner_radius_all(int(cs.x * 0.055))
	f.shadow_color = Color(0, 0, 0, 0.55)
	f.shadow_size = 16
	f.shadow_offset = Vector2(3, 7)
	p.add_theme_stylebox_override("panel", f)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _text(s: String, size_px: int, c: Color, head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", c)
	if head and L.title_font:
		l.add_theme_font_override("font", L.title_font)
	return l


func _sfx(n: String) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s and s.has_method("play"):
		s.play(n)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var R := size.length()
	var n := 14
	for i in n:   # 돌아가는 빛줄기
		var a := TAU * i / n + t * 0.12
		var w := 0.09 + 0.05 * sin(i * 2.3)
		var c0 := col
		c0.a = 0.30 * rays
		var c1 := col
		c1.a = 0.0
		c0.a = 0.14 * rays
		var c2 := col
		c2.a = 0.05 * rays
		for e in [-1.0, 1.0]:   # 가장자리가 스르르 사라지는 빛(예전엔 부채꼴이 뚝 끊겼다)
			draw_polygon(PackedVector2Array([center, center + Vector2(cos(a), sin(a)) * R, center + Vector2(cos(a + w * 1.8 * e), sin(a + w * 1.8 * e)) * R]), PackedColorArray([c0, c2, c1]))
	for k in 6:
		var c := col
		c.a = 0.055 * rays
		draw_circle(center, size.y * (0.16 + 0.07 * k), c)
	for b in bits:   # 떠오르는 금가루
		var u := fposmod(t * 0.22 * b[1] + b[3], 1.0)
		var p := center + Vector2(cos(b[0]), sin(b[0]) * 0.8) * size.y * (0.12 + 0.62 * u) - Vector2(0, u * 40.0)
		var g := Color(1.0, 0.87, 0.5).lerp(col, b[3] * 0.6)
		g.a = rays * sin(u * PI) * 0.9
		draw_circle(p, b[2], g)


func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed):
		if not done and tw and tw.is_running():
			tw.custom_step(30.0)
			done = true
		else:
			_close()


func _close() -> void:
	closed.emit()
	queue_free()
