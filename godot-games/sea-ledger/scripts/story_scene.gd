extends Control
## 이야기 장면(공용): 항구 3D 를 배경으로 카메라가 천천히 흐르고, 위아래 검은 띠 → 인물이 금테 액자로 들어옴 → 한 문장씩 써지는 대사 → 선택 → 결과.
## 날씨 입자(비·불티·안개·꽃잎·먼지)와 번개·흔들림은 분위기(mood)로 고른다. 보상은 결과가 실제로 처리된 뒤에만 보여 준다.
signal closed(picked: int)
const Direction = preload("res://scripts/scene_direction.gd")
var _direction: Direction = Direction.new()
var _transitioning := true
var _queued_fast := false
var _generation := 0
var _reduce_motion := false
var _plate_tween: Tween
var _face_tween: Tween
var _mood_tween: Tween
var _page_texture: Texture2D


const MOOD := {   # 화면 색(곱하기), 입자, 세기
	"calm": [Color(1.0, 0.96, 0.90), "dust", 26], "dusk": [Color(1.0, 0.78, 0.60), "dust", 34], "night": [Color(0.42, 0.50, 0.82), "mist", 14], "fire": [Color(1.0, 0.62, 0.42), "ember", 130],
	"storm": [Color(0.52, 0.60, 0.74), "rain", 190], "horror": [Color(0.40, 0.55, 0.62), "mist", 26], "warm": [Color(1.0, 0.84, 0.62), "ember", 16], "garden": [Color(1.0, 0.98, 0.90), "petal", 26], "dawn": [Color(1.0, 0.88, 0.76), "mist", 9]}
const ART := {"palace": "warm", "tavern": "warm", "harbor": "calm", "ruins": "dusk", "observatory": "night", "storm": "storm", "library": "warm", "market": "calm", "garden": "garden", "epilogue": "dawn", "forge": "fire"}

var spec: Dictionary
var pages: Array = []
var at := 0
var mood := "calm"
var t := 0.0
var shown := 0.0
var typing := false
var picked := -1
var nar := false
var bars := 0.0
var bolt := 0.0
var next_bolt := 2.0
var bits: Array = []
var frame: Control
var face: TextureRect
var who: Label
var role: Label
var body: RichTextLabel
var opts: VBoxContainer
var hint: Label
var panel: PanelContainer
var tint: ColorRect
var fx: Control
var plate: TextureRect            # 장면 그림(쪽의 art). 있으면 3D 무대 대신 보인다


## s = {title, chapter, mood, cine, pages:[{who, role, face, text, mood?, cine?, sfx?}], choices:[{label, hint, lock}], choose:Callable(i)->Dictionary{ok,result,msgs,card,why}, last:단추 글}
func play(s: Dictionary) -> void:
	spec = s
	pages = (s.pages as Array).duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("story_cinema_active")
	get_tree().set_group("sea_hud", "modulate", Color(1, 1, 1, 0))
	tree_exiting.connect(func():
		var tree := get_tree()
		if tree and not tree.get_nodes_in_group("story_cinema_active").any(func(n): return n != self and is_instance_valid(n) and not n.is_queued_for_deletion()):
			tree.set_group("sea_hud", "modulate", Color.WHITE))
	var vs := get_viewport_rect().size
	nar = vs.y < 480.0
	_reduce_motion = bool(L._load_settings().get("reduce_motion", false))
	_direction.prefetch(pages, 0)
	plate = TextureRect.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.modulate.a = 0.0
	add_child(plate)
	veil = ColorRect.new()   # 무대가 바뀌는 순간을 덮는 막: 뚝 끊기지 않고 어두워졌다 밝아진다(오너 2026-12-27 21:42)
	veil.color = Color(0.015, 0.012, 0.02)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	tint = ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	tint.material = cm
	tint.color = Color.WHITE
	add_child(tint)
	fx = Control.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_fx)
	add_child(fx)
	var bar := vs.y * (0.05 if nar else 0.075)
	if str(s.get("title", "")) != "":
		var cap := _label(str(s.get("chapter", "")), 13 if nar else 18, Color(0.93, 0.78, 0.46))
		cap.position = Vector2(vs.x * 0.05, bar + (2 if nar else 12))
		add_child(cap)
		var tl := _label(str(s.title), 22 if nar else 40, Color(1.0, 0.94, 0.80), true, 6)
		tl.position = Vector2(vs.x * 0.05, bar + (18 if nar else 36))
		add_child(tl)
		for l in [cap, tl]:
			l.modulate.a = 0.0
			create_tween().tween_property(l, "modulate:a", 1.0, 0.9)
	# 인물 액자
	var fh := vs.y * (0.50 if nar else 0.46)
	frame = Panel.new()
	frame.size = Vector2(fh * 0.80, fh)
	frame.position = Vector2(vs.x * 0.05, vs.y - bar - fh - (6 if nar else 18))
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.16, 0.10, 0.06)
	fs.border_color = Color(0.80, 0.60, 0.28)
	fs.set_border_width_all(3 if nar else 5)
	fs.set_corner_radius_all(6)
	fs.shadow_color = Color(0, 0, 0, 0.6)
	fs.shadow_size = 16
	frame.add_theme_stylebox_override("panel", fs)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(frame)
	face = TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_child(face)
	# 말 판
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UISkin.plate(nar))
	var left := frame.position.x + frame.size.x + (10 if nar else 22)
	panel.position = Vector2(left, frame.position.y)
	panel.size = Vector2(vs.x * 0.95 - left, fh)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2 if nar else 6)
	panel.add_child(v)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	v.add_child(hb)
	who = _label("", 17 if nar else 25, Color(1.0, 0.86, 0.52), true)
	hb.add_child(who)
	role = _label("", 13 if nar else 16, Color(0.86, 0.78, 0.64))
	role.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(role)
	body = RichTextLabel.new()
	body.bbcode_enabled = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 16 if nar else 22)
	body.add_theme_constant_override("line_separation", 3 if nar else 7)
	body.add_theme_color_override("default_color", Color(0.98, 0.94, 0.85))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	opts = VBoxContainer.new()
	opts.add_theme_constant_override("separation", 4 if nar else 8)
	v.add_child(opts)
	hint = _label("", 13 if nar else 15, Color(0.90, 0.80, 0.60))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	for c in [frame, panel] + frame.find_children("*", "Control", true, false) + panel.find_children("*", "Control", true, false):   # 글판·초상을 눌러도 넘어간다
		if not c is BaseButton: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto = bool(L._load_settings().get("auto_talk", true))
	auto_b = UISkin.button("", "paper", Vector2(112, 46 if nar else 50))
	auto_b.anchor_left = 1.0
	auto_b.anchor_right = 1.0
	auto_b.offset_left = -vs.x * 0.05 - 112
	auto_b.offset_right = -vs.x * 0.05
	auto_b.offset_top = bar + (4 if nar else 12)
	auto_b.pressed.connect(func():
		auto = not auto
		rest = 0.0
		L._save_settings({"auto_talk": auto})
		_auto_face())
	add_child(auto_b)
	_auto_face()
	frame.modulate.a = 0.0
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "bars", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _show(0))
	


## 자동 넘기기(오너 2026-12-27 18:11): 글 길이만큼 기다렸다 넘어간다. 고르기와 마지막 쪽에서는 멈춘다. 켠 것은 다음 이야기에도 남는다
var auto := false
var auto_b: Button
var rest := 0.0
func _auto_face() -> void:
	auto_b.text = L.t("ST_AUTO_ON" if auto else "ST_AUTO")
	auto_b.modulate = Color(1.0, 0.92, 0.6) if auto else Color(1, 1, 1, 0.8)


func _label(s: String, size_px: int, c: Color, head := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", c)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	if head and L.title_font:
		l.add_theme_font_override("font", L.title_font)
	return l


func _set_mood(m: String) -> void:
	var target := m if MOOD.has(m) else "calm"
	if mood == target and not bits.is_empty(): return
	mood = target
	if _mood_tween: _mood_tween.kill()
	_mood_tween = create_tween()
	_mood_tween.tween_property(tint, "color", MOOD[mood][0], 0.35 if _reduce_motion else 1.2)
	bits.clear()
	for i in int(MOOD[mood][2]) / (2 if nar else 1):
		bits.append([randf(), randf(), randf_range(0.4, 1.0), randf() * TAU])


var veil: ColorRect
var _tv: Tween
func _cut(i: int, plan_: Dictionary, first: bool) -> void:
	if _tv: _tv.kill()
	if _face_tween: _face_tween.kill()
	_generation += 1
	var stamp := _generation
	_transitioning = true
	typing = false
	rest = 0.0
	for c in opts.get_children(): c.queue_free()
	_tv = create_tween().set_parallel()
	var fade: float = Direction.timing(str(plan_.shot), _reduce_motion)[0]
	_tv.tween_property(veil, "modulate:a", 1.0, 0.0 if first else fade)
	_tv.tween_property(panel, "modulate:a", 0.0, 0.0 if first else fade)
	_tv.tween_property(frame, "modulate:a", 0.0, 0.0 if first else fade)
	_tv.finished.connect(func(): _commit_cut(i, plan_, stamp))

func _commit_cut(i: int, plan_: Dictionary, stamp: int) -> void:
	# A covered render frame gives the previous camera shot time to finish.
	await get_tree().process_frame
	if _shut or stamp != _generation: return
	var elapsed := 0.0
	while not _direction.ready(str(plan_.art)) and elapsed < 0.7:
		await get_tree().process_frame
		if _shut or stamp != _generation: return
		elapsed += get_process_delta_time()
	var m := get_tree().current_scene
	if str(plan_.shot) != _direction.shot and m and m.has_method("cine"): m.cine(str(plan_.shot))
	_page_texture = _direction.texture(str(plan_.art))
	var changed: bool = str(plan_.shot) != _direction.shot
	_direction.commit(plan_)
	_present(i, changed)
	await get_tree().process_frame
	if _shut or stamp != _generation: return
	_tv = create_tween().set_parallel()
	var fade: float = Direction.timing(str(plan_.shot), _reduce_motion)[1]
	_tv.tween_property(veil, "modulate:a", 0.0, fade).set_trans(Tween.TRANS_SINE)
	_tv.tween_property(panel, "modulate:a", 1.0, fade)
	_tv.tween_property(frame, "modulate:a", 1.0, fade)
	_tv.finished.connect(func():
		if _shut or stamp != _generation: return
		_transitioning = false
		if _queued_fast:
			_queued_fast = false
			_finish_line())

# Sfx reads the committed shot, never an unshown page.
func scene_audio(base: Array) -> Array:
	return Direction.cue(_direction.shot, mood, base)

## 글이 판 안에 다 들어가게: 판을 키우고, 글자를 조금 줄이고, 그래도 길면 문장에서 나눠 다음 쪽으로 넘긴다(오너 21:42 "대사 스크롤 없이")
func _room(last: bool) -> float:   # 글에 쓸 수 있는 높이
	var used := panel.get_theme_stylebox("panel").get_minimum_size().y + (13.0 if nar else 15.0) * 1.5 + (4.0 if nar else 12.0)
	if who.text != "": used += (17.0 if nar else 25.0) * 1.5
	var ch: Array = spec.get("choices", [])
	if last and picked < 0 and not ch.is_empty():
		var each := (44.0 if nar else 78.0) if ch.any(func(c): return ResourceLoader.exists(str(c.get("icon", "")))) else (38.0 if nar else 54.0)
		used += ceilf(ch.size() / float(maxi(1, int(spec.get("cols", 1))))) * (each + (4.0 if nar else 8.0))
	elif last: used += 46.0 if nar else 64.0
	return used

func _tall(s: String, fs: int) -> float:
	var f := body.get_theme_font("normal_font")
	var w := panel.size.x - panel.get_theme_stylebox("panel").get_minimum_size().x - 4.0
	var h := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	return h + (h / f.get_height(fs)) * (3.0 if nar else 7.0) + 4.0

func _bits(s: String) -> Array:   # 문장으로 나누기(따옴표 안에서는 자르지 않는다)
	var out: Array = []
	var cur := ""
	var quoted := false
	for i in s.length():
		var c := s[i]
		cur += c
		if c == "\"": quoted = not quoted
		elif c == "“": quoted = true
		elif c == "”": quoted = false
		var ends := c in ["。", "！", "？"] or (c in [".", "!", "?", "\"", "”"] and i + 1 < s.length() and s[i + 1] in [" ", "\n"])
		if (ends and not quoted) or c == "\n":
			out.append(cur)
			cur = ""
	if cur != "": out.append(cur)
	return out

func _fit(i: int) -> void:
	var p: Dictionary = pages[i]
	var top := size.y * (0.66 if nar else 0.60)
	var text := str(p.text).strip_edges()
	for fs in ([16, 15, 14] if nar else [22, 20, 18]):
		body.add_theme_font_size_override("normal_font_size", fs)
		var need := _tall(text, fs) + _room(i == pages.size() - 1)
		if need <= top:
			panel.size.y = clampf(need, size.y * 0.30, top)
			return
	var fs2 := 15 if nar else 20
	body.add_theme_font_size_override("normal_font_size", fs2)
	var got := ""
	var parts := _bits(text)
	while not parts.is_empty() and (got == "" or _tall(got + parts[0], fs2) + _room(false) <= top): got += parts.pop_front()
	if parts.is_empty():
		panel.size.y = top
		return
	var more := p.duplicate()
	more.text = "".join(parts).strip_edges()
	more.erase("cine")
	more.erase("sfx")
	p = p.duplicate()
	p.text = got.strip_edges()
	pages[i] = p
	pages.insert(i + 1, more)
	panel.size.y = clampf(_tall(str(p.text), fs2) + _room(false), size.y * 0.30, top)


## 읽기 편하게: 이미 적힌 단서·고유명만 절제된 금색. 일반 글의 줄바꿈·폰트·속도는 같다.
## 새 대사는 page.emphasis: ["실제 대사 안의 구절"] 로 정확히 지정 가능.
const CLUE_TERMS := ["붉은 닻", "Red Anchor", "red anchor", "赤い錨", "红锚", "세 줄 파도 연합", "Three Waves Alliance"]
const CLUE_COLOR := Color(1.0, 0.80, 0.39)

static func _ascii_word(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)

static func _term_at(text: String, term: String) -> int:
	var start := text.find(term)
	while start >= 0:
		var end := start + term.length()
		var left_ok := start == 0 or not _ascii_word(term.unicode_at(0)) or not _ascii_word(text.unicode_at(start - 1))
		var right_ok := end == text.length() or not _ascii_word(term.unicode_at(term.length() - 1)) or not _ascii_word(text.unicode_at(end))
		if left_ok and right_ok: return start
		start = text.find(term, start + 1)
	return -1

static func _mark_spans(text: String, page: Dictionary) -> Array:
	var terms: Array = []
	var authored = page.get("emphasis", [])
	if authored is Array:
		for term in authored:
			if term is String: terms.append(term)
	terms.append_array(CLUE_TERMS)
	var speaker := str(page.get("who", "")).strip_edges()
	if not speaker in ["이야기", "항구 소식", "Story", "Port news"]: terms.append(speaker)
	var marks: Array = []
	for item in terms:
		var term := str(item).strip_edges()
		if term.length() < 2 or term.length() > 80: continue
		var start := _term_at(text, term)
		if start < 0: continue
		var end := start + term.length()
		if marks.any(func(m): return start < int(m[1]) and end > int(m[0])): continue
		marks.append([start, end])
		if marks.size() >= 3: break
	marks.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	return marks

static func _write_emphasis(label: RichTextLabel, text: String, page: Dictionary) -> void:
	label.clear()
	var pos := 0
	for m in _mark_spans(text, page):
		var from := int(m[0])
		var until := int(m[1])
		label.add_text(text.substr(pos, from - pos))
		label.push_color(CLUE_COLOR)
		label.add_text(text.substr(from, until - from))
		label.pop()
		pos = until
	label.add_text(text.substr(pos))


func _show(i: int) -> void:
	if _shut: return
	at = i
	_direction.prefetch(pages, i)
	var p: Dictionary = pages[i]
	var first: bool = i == 0 and picked < 0 and _direction.shot == ""
	var plan_: Dictionary = _direction.plan(p, spec, first)
	if bool(plan_.cut):
		_cut(i, plan_, first)
		return
	if _tv: _tv.kill()
	_generation += 1
	_transitioning = false
	_present(i)

func _present(i: int, shot_changed := false) -> void:
	var p: Dictionary = pages[i]
	_set_mood(str(p.get("mood", spec.get("mood", "calm"))))
	if p.has("sfx"): Sfx.play(str(p.sfx))
	elif shot_changed and Direction.SHOT_FX.has(_direction.shot):
		var cue: Array = Direction.SHOT_FX[_direction.shot]
		Sfx.play(str(cue[0]), float(cue[1]))
	var had := plate.texture
	plate.texture = _page_texture
	if plate.texture != had:
		if _plate_tween: _plate_tween.kill()
		plate.modulate.a = 1.0 if plate.texture else 0.0
		plate.pivot_offset = size * Vector2(0.5, 0.4)
		plate.scale = Vector2.ONE
		if plate.texture and not nar and not _reduce_motion:
			_plate_tween = create_tween()
			_plate_tween.tween_property(plate, "scale", Vector2.ONE * 1.045, 12.0)
	tint.visible = plate.texture == null   # 그림에는 무대 색을 덧씌우지 않는다
	var f: Texture2D = p.get("face")
	if f != face.texture or (i == 0 and picked < 0):
		if _face_tween: _face_tween.kill()
		face.texture = f
		frame.visible = f != null
		var home := size.x * 0.05
		frame.position.x = home if _transitioning or _reduce_motion else home - 25
		frame.modulate.a = 0.0
		if not _transitioning:
			_face_tween = create_tween().set_parallel()
			_face_tween.tween_property(frame, "position:x", home, 0.15 if _reduce_motion else 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_face_tween.tween_property(frame, "modulate:a", 1.0, 0.25)
	var left := size.x * 0.05 + (frame.size.x + (10 if nar else 22) if f != null else 0.0)
	panel.position.x = left
	panel.size.x = size.x * 0.95 - left
	who.text = str(p.get("who", ""))
	role.text = str(p.get("role", ""))
	who.get_parent().visible = who.text != ""
	_fit(i)
	panel.position.y = frame.position.y + frame.size.y - panel.size.y
	_write_emphasis(body, str(pages[i].text).strip_edges(), pages[i])
	body.scroll_active = false
	body.visible_characters = 0
	shown = 0.0
	typing = true
	rest = 0.0
	for c in opts.get_children():
		c.queue_free()
	hint.text = L.t("NAR_PROGRESS", {"n": at + 1, "all": pages.size()})


func _finish_line() -> void:
	if _transitioning:
		_queued_fast = true
		return
	if not typing: return
	typing = false
	body.visible_characters = -1
	if at < pages.size() - 1:
		hint.text = L.t("QS_TAP_NEXT") + "  ·  " + L.t("NAR_PROGRESS", {"n": at + 1, "all": pages.size()})
		return
	if picked < 0 and not (spec.get("choices", []) as Array).is_empty():
		hint.text = L.t("NAR_DECISION")
		var into: Container = opts
		if int(spec.get("cols", 1)) > 1:   # 고를 것이 많으면 여러 칸으로
			into = GridContainer.new()
			(into as GridContainer).columns = int(spec.cols)
			opts.add_child(into)
		var i := 0
		for c in spec.choices:
			var idx := i
			var b := UISkin.button(str(c.label), "gold" if i == 0 else "ink", Vector2(0, 38 if nar else 54))
			b.add_theme_font_size_override("font_size", 14 if nar else 18)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if str(c.get("lock", "")) != "":
				b.disabled = true
				b.icon = UISkin.icon("lock")
				b.text += "   " + str(c.lock)
			elif str(c.get("hint", "")) != "":
				b.text += "   ( " + str(c.hint) + " )"
			b.clip_text = true
			if ResourceLoader.exists(str(c.get("icon", ""))):
				b.icon = load(str(c.icon))
				b.add_theme_constant_override("icon_max_width", 40 if nar else 72)
				b.custom_minimum_size.y = 44 if nar else 78
			b.pressed.connect(func(): _choose(idx))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			into.add_child(b)
			b.modulate.a = 0.0
			create_tween().tween_property(b, "modulate:a", 1.0, 0.25).set_delay(0.12 * i)
			i += 1
	else:
		var b := UISkin.button(str(spec.get("last", L.t("CLOSE"))) if picked < 0 else L.t("CLOSE"), "gold", Vector2(200, 40 if nar else 56))
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.pressed.connect(_close)
		opts.add_child(b)


func _choose(i: int) -> void:
	if picked >= 0:
		return
	var r: Dictionary = spec.choose.call(i) if spec.has("choose") else {"ok": true, "result": ""}
	if not r.get("ok", false):
		hint.text = L.t(r.why[0], r.why[1])
		Sfx.play("deny")
		return
	picked = i
	Sfx.play("paper")
	var text := str(r.get("result", ""))
	var got: Array = (r.get("msgs", []) as Array).map(func(m): return L.t(m[0], m[1]))
	if not got.is_empty():
		text += "\n\n" + "   ·   ".join(got)
	if str(r.get("card", "")) != "":
		_card(str(r.card))
	if text.strip_edges() == "":
		_close()
		return
	var last: Dictionary = pages[at].duplicate()
	last.text = text
	last.erase("cine")
	last.erase("sfx")
	last.erase("emphasis")   # 선택 결과에 이전 대사의 강조를 물려주지 않는다.
	pages = [last] + (r.get("then", []) as Array)   # 고른 뒤 이어지는 장면
	_show(0)


func _card(id: String) -> void:
	var d: Dictionary = GameState.card_def(id)
	var ex = load("res://scripts/explore.gd")
	var rs: Control = load("res://scripts/reward_scene.gd").new()
	add_child(rs)
	rs.play({"title": L.t("RW_FOUND"), "name": GameState.card_name(id), "rarity": str(d.rarity), "rarity_name": GameState.rarity_name(str(d.rarity)), "desc": GameState.card_desc(id),
		"icon": ex.art(id), "why": ex.why(id, GameState.card_origins.get(id, {})), "coins": 0, "fame": 0, "xp": 0})


var _shut := false
func _close() -> void:
	if _shut: return
	_shut = true
	_generation += 1
	if _tv: _tv.kill()
	_transitioning = true
	var tw := create_tween().set_parallel()
	tw.tween_property(veil, "modulate:a", 1.0, 0.20)
	tw.tween_property(panel, "modulate:a", 0.0, 0.20)
	tw.tween_property(frame, "modulate:a", 0.0, 0.20)
	tw.finished.connect(func():
		var m := get_tree().current_scene
		if m and m.has_method("cine"): m.cine("")
		var end := create_tween()
		end.tween_property(self, "modulate:a", 0.0, 0.20)
		end.tween_callback(func():
			closed.emit(picked)
			queue_free()))


func _process(d: float) -> void:
	t += d
	if _transitioning: return
	if typing:
		shown += d * (46.0 if L.lang in ["ko", "ja", "zh_CN"] else 80.0)
		body.visible_characters = int(shown)
		if shown >= body.get_total_character_count():
			_finish_line()
	elif auto and body and (at < pages.size() - 1 or picked >= 0 or (spec.get("choices", []) as Array).is_empty()):   # 고르는 쪽만 기다린다. 마지막 쪽도 스스로 닫힌다(오너 2026-12-27 22:03)
		rest += d
		if rest > clampf(1.2 + body.get_total_character_count() * (0.055 if L.lang in ["ko", "ja", "zh_CN"] else 0.030), 1.8, 7.5) + (1.2 if at >= pages.size() - 1 else 0.0): _next()
	if mood == "storm" and not nar and not _reduce_motion:
		next_bolt -= d
		bolt = maxf(0.0, bolt - d * 2.6)
		if next_bolt <= 0.0:
			bolt = 1.0
			next_bolt = randf_range(3.0, 7.0)
	else:
		bolt = 0.0
	fx.queue_redraw()


func _draw_fx() -> void:
	var s := fx.size
	match str(MOOD[mood][1]):
		"rain":
			for b in bits:
				var p := Vector2(fposmod(b[0] + t * 0.10, 1.1) * s.x, fposmod(b[1] + t * (1.5 + b[2]), 1.1) * s.y)
				fx.draw_line(p, p + Vector2(-5, 22) * b[2], Color(0.82, 0.90, 1.0, 0.30 * b[2]), 1.3)
		"ember":
			for b in bits:
				var u := fposmod(b[1] + t * 0.13 * (0.5 + b[2]), 1.0)
				var p := Vector2((b[0] + 0.03 * sin(t * 1.7 + b[3])) * s.x, (1.05 - u) * s.y)
				fx.draw_circle(p, 1.2 + 2.2 * b[2], Color(1.0, 0.55 + 0.3 * b[2], 0.18, (1.0 - u) * (0.55 + 0.45 * sin(t * 9.0 + b[3]))))
		"mist":
			for b in bits:
				var p := Vector2(fposmod(b[0] + t * 0.012 * b[2], 1.3) - 0.15, 0.45 + 0.5 * b[1]) * s
				for k in 4:
					fx.draw_circle(p + Vector2(sin(b[3] + k) * 46, 0), s.y * (0.05 + 0.035 * k) * (0.7 + b[2]), Color(0.80, 0.88, 0.95, 0.016))
		"petal":
			for b in bits:
				var u := fposmod(b[1] + t * 0.06 * b[2], 1.0)
				var p := Vector2(fposmod(b[0] + u * 0.25 + 0.02 * sin(t + b[3]), 1.0) * s.x, u * s.y)
				var a: float = t * 1.3 + b[3]
				fx.draw_colored_polygon(PackedVector2Array([p + Vector2(cos(a), sin(a)) * 6, p + Vector2(cos(a + 1.9), sin(a + 1.9)) * 3, p - Vector2(cos(a), sin(a)) * 6]), Color(1.0, 0.80, 0.82, 0.75))
		_:
			for b in bits:
				var p := Vector2(fposmod(b[0] + t * 0.008 * b[2], 1.0), fposmod(b[1] - t * 0.012 * b[2], 1.0)) * s
				fx.draw_circle(p, 1.0 + 1.6 * b[2], Color(1.0, 0.92, 0.70, 0.35 + 0.25 * sin(t * 1.2 + b[3])))
	if bolt > 0.0:
		fx.draw_rect(Rect2(Vector2.ZERO, s), Color(0.85, 0.92, 1.0, 0.55 * bolt * bolt))
	var h := s.y * (0.05 if nar else 0.075) * bars
	fx.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
	fx.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	# 아래쪽은 글이 읽히게 어둡게
	fx.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.30), Vector2(s.x, s.y * 0.30), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.02, 0.015, 0.01, 0.72), Color(0.02, 0.015, 0.01, 0.72)]))


func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		accept_event()
		if typing or _transitioning:
			_finish_line()
		else: _next()


func _next() -> void:
	if _transitioning:
		_queued_fast = true
		return
	rest = 0.0
	if at < pages.size() - 1:
		_show(at + 1)
		Sfx.play("click")
	elif picked >= 0 or (spec.get("choices", []) as Array).is_empty(): _close()   # 고를 것이 없는 마지막 쪽은 아무 데나 눌러 닫는다


# ---------- 만들어 쓰는 틀 ----------
## 항구 이야기(원판 Story.Events)
static func of_story(e: Dictionary) -> Dictionary:
	var F = load("res://scripts/faces.gd")
	var f: Texture2D = F.npc(str(e.npc), str(e.port), " ".join(e.lines))
	var place := GameState.port_name(str(e.port)) if e.get("port") != null else GameState.port_name(GameState.port_id)
	var chapter := str(e.chapter) if e.get("chapter") != null else ""
	var out := {"title": str(e.title), "chapter": L.t("NAR_PORT_CONTEXT", {"chapter": chapter, "port": place}) if chapter != "" else place, "mood": ART.get(str(e.art), "calm"), "cine": "port", "pages": [], "choices": []}
	for l in e.lines:
		var said: bool = str(l).contains("\"")
		out.pages.append({"who": str(e.npc), "role": "", "face": f, "text": str(l)} if said or out.pages.size() > 0 else {"who": "", "face": null, "text": str(l)})
	for c in e.choices:
		var h: Array = []
		if c.get("cost") != null: h.append(L.t("FX_COIN", {"n": "-%d" % int(c.cost)}))
		out.choices.append({"label": str(c.text), "hint": " ".join(h), "lock": L.t("CR_FAME", {"n": int(c.minFame)}) if c.get("minFame") != null and GameState.fame < int(c.minFame) else ""})
	out["choose"] = func(i): return GameState.Saga.story_choose(str(e.id), i)
	return out


## 역사 사건(원판 HistoryEvents)
static func of_history(e: Dictionary) -> Dictionary:
	var out := {"title": str(e.title), "chapter": "%d · %s" % [int(e.year), str(e.tag)], "mood": "dusk", "cine": "port", "pages": [{"who": "", "face": null, "text": str(e.text)}], "choices": []}
	var map := []
	for o in GameState.Saga.hist_options(e):
		out.choices.append({"label": o.label, "hint": o.hint, "lock": L.t("HI_NEED", {"name": o.lock}) if o.lock != "" else (L.t("CR_COIN", {"n": o.cost}) if o.cost > GameState.coins else "")})
	out["choose"] = func(i): return GameState.Saga.hist_choose(i, func(): return randf())
	return out


## 빚 30일 사건(원판 OpeningDrama.EVENTS)
static func of_debt(id: String) -> Dictionary:
	var F = load("res://scripts/faces.gd")
	var S = GameState.Saga
	var ev: Dictionary = S.data().opening.events[id]
	var w := S.fill(str(ev.speaker))
	var told := w == "이야기" or w == "항구 소식"
	var f: Texture2D = null
	if not told:
		f = F.npc(w, GameState.port_id)
	var pages_: Array = []
	for part in S.fill(str(ev.text)).split("\n\n"):
		pages_.append({"who": "" if told else w, "role": "" if told else str(ev.role), "face": f, "text": part})
	pages_[0]["sfx"] = {"knock": "deny", "coin": "coin", "storm": "bell"}.get(str(ev.fx), "paper")
	return {"title": str(ev.role), "chapter": L.t("DR_DAY", {"n": GameState.day - (int(S.drama().deadline) - int(S.nation().days)), "left": maxi(0, int(S.drama().deadline) - GameState.day)}),
		"mood": {"knock": "night", "storm": "storm", "ultimatum": "dusk", "letter": "warm"}.get(str(ev.fx), "calm") if not str(ev.role).contains("호러") else "horror", "cine": {"storm": "storm", "knock": "seize", "ultimatum": "seize"}.get(str(ev.fx), "port"), "pages": pages_, "choices": [], "last": str(ev.button)}
