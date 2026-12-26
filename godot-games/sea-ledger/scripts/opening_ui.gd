extends Control
## 새 게임: 나라 고르기(역사·시작 항구·장점) → 선장 이름·얼굴 → 시작 이야기(원판 OpeningDrama 순서) → 고향 동료 합류. 디자인은 GPT 담당, 여기는 작동만.
signal finished
signal staged

const Faces = preload("res://scripts/faces.gd")
const Scene = preload("res://scripts/story_scene.gd")
var pick := "portugal"
var face_i := 0
var name_in: LineEdit
var info: VBoxContainer
var grid: GridContainer
var root: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	root = PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", UISkin.page())
	add_child(root)
	var nar := get_viewport_rect().size.y < 480.0
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	root.add_child(h)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.05
	h.add_child(sc)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	for nid in GameState.data.Nations:
		var b := UISkin.button(L.name_of("nation", nid, str(GameState.data.Nations[nid].name)), "paper", Vector2(0, 44 if nar else 74))
		b.icon = load("res://assets/ui/flags/%s.png" % nid)
		b.add_theme_constant_override("icon_max_width", 48 if nar else 84)
		b.add_theme_font_size_override("font_size", 13 if nar else 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func(): _select(nid))
		b.set_meta("nid", nid)
		grid.add_child(b)
	var sr := ScrollContainer.new()
	sr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sr)
	info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	sr.add_child(info)
	_select(pick)


func _t(s: String, n: int, c := Color(0.24, 0.14, 0.06), head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", n)
	l.add_theme_color_override("font_color", c)
	if head and L.title_font:
		l.add_theme_font_override("font", L.title_font)
	return l


func _select(nid: String) -> void:
	var typed := name_in.text if name_in and is_instance_valid(name_in) else ""
	if nid != pick:
		face_i = 0
	pick = nid
	for b in grid.get_children():
		UISkin.restyle(b, "ink" if b.get_meta("nid") == nid else "paper")
		UISkin.flat_skin(b, "ink" if b.get_meta("nid") == nid else "paper")
	for c in info.get_children():
		c.queue_free()
	var nar := get_viewport_rect().size.y < 480.0
	var n: Dictionary = GameState.data.Nations[nid]
	var S = GameState.Saga
	var hi: Dictionary = S.data().history1517.get(nid, {})
	info.add_child(_t(L.name_of("nation", nid, str(n.name)) + " · " + GameState.port_name(GameState.start_port(nid)), 20 if nar else 30, Color(0.35, 0.18, 0.06), true))
	info.add_child(_t(str(hi.get("title", "")), 14 if nar else 18, Color(0.55, 0.33, 0.12)))
	info.add_child(_t(str(hi.get("text", "")), 13 if nar else 17))
	info.add_child(_t(L.t("OP_BONUS") + " " + str(n.get("summary", "")), 13 if nar else 17, Color(0.20, 0.34, 0.20)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	info.add_child(row)
	var faces: Array = Faces.heroes(nid)
	for i in faces.size():
		var fb := TextureButton.new()
		fb.texture_normal = Faces._tex(str(faces[i]))
		fb.ignore_texture_size = true
		fb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		fb.custom_minimum_size = Vector2(50, 64) if nar else Vector2(84, 108)
		fb.modulate = Color.WHITE if i == face_i else Color(0.62, 0.58, 0.52)
		fb.pressed.connect(func():
			face_i = i
			for j in row.get_child_count():
				(row.get_child(j) as Control).modulate = Color.WHITE if j == face_i else Color(0.62, 0.58, 0.52))
		row.add_child(fb)
	name_in = LineEdit.new()
	name_in.max_length = 12
	name_in.text = typed
	name_in.placeholder_text = L.t("OP_NAME")
	name_in.add_theme_font_size_override("font_size", 16 if nar else 20)
	info.add_child(name_in)
	var go := UISkin.button(L.t("OP_GO"), "gold", Vector2(0, 44 if nar else 64))
	go.pressed.connect(_start)
	info.add_child(go)


func _start() -> void:
	GameState.new_game(pick)
	var nm := name_in.text.strip_edges()
	GameState.saga.captain = nm if nm != "" else L.t("OP_DEFAULT")
	GameState.saga["face"] = face_i
	root.visible = false
	staged.emit()
	var sc := Scene.new()
	add_child(sc)
	sc.play(drama_spec())
	sc.closed.connect(func(_i):
		var c := str(GameState.Saga.data().origin.get(pick, ""))
		if c != "" and GameState.saga.companions.is_empty():
			var r: Array = GameState.Saga.recruit(c)
			var s2 := Scene.new()
			add_child(s2)
			s2.play({"title": str(GameState.Saga.comp(c).name), "chapter": L.t("OP_JOIN"), "mood": "dawn", "cine": "port", "pages": [
				{"who": str(GameState.Saga.comp(c).name), "role": str(GameState.Saga.comp(c).get("role", "")), "face": Faces.crew(c), "text": str(GameState.Saga.data().talk[c][0][0])},
				{"who": "", "face": Faces.crew(c), "text": L.t(r[0], r[1]) + "\n" + str(GameState.Saga.comp(c).summary)}], "choices": [], "last": L.t("OP_SAIL")})
			s2.closed.connect(func(_j): finished.emit())
		else:
			finished.emit())


## 원판 순서: 약속 → 폭풍 전야 → 그날 밤 → 남은 것 → 압류 → 라이벌(선택) → 낡은 배
static func drama_spec() -> Dictionary:
	var S = GameState.Saga
	var n: Dictionary = S.nation()
	var pn: String = GameState.port_name(GameState.port_id)
	var pages := [
		{"who": str(n.mentor), "role": str(n.mentorRole), "face": Faces.cast("mentor"), "mood": "dusk", "cine": "eve", "text": S.fill(str(n.promise)) + "\n\n" + L.t("OP_KEEP", {"who": str(n.mentor), "what": str(n.keepsake)})},
		{"who": "", "face": null, "mood": "night", "text": S.fill(str(n.omen))},
		{"who": "", "face": null, "mood": "fire", "cine": "fire", "sfx": "bell", "text": S.fill(str(n.disaster))},
		{"who": "", "face": null, "mood": "horror", "cine": "wreck", "text": S.fill(str(n.clue))},
		{"who": str(n.creditor), "role": str(n.creditorTitle), "face": Faces.cast("creditor"), "mood": "calm", "cine": "seize", "sfx": "deny", "text": S.fill(str(n.demand))},
		{"who": str(n.rival), "role": L.t("OP_RIVAL"), "face": Faces.cast("rival"), "mood": "calm", "text": S.fill(str(n.rivalTaunt)) + "\n\n" + S.fill(str(n.emblemFlash))}]
	return {"title": str(n.ship), "chapter": "1517 · " + pn, "mood": "dusk", "cine": "eve", "pages": pages,
		"choices": [{"label": L.t("OP_REPAY"), "hint": ""}, {"label": L.t("OP_WHO"), "hint": ""}],
		"choose": func(i):
			S.drama_start("who" if i == 1 else "repay")
			return {"ok": true, "result": L.t("OP_WHO_DONE" if i == 1 else "OP_REPAY_DONE"), "msgs": [], "then": [
				{"who": str(n.keeper), "role": "", "face": Faces.cast("keeper"), "mood": "dawn", "cine": "dawn", "sfx": "bell", "text": str(n.keeperLine)},
				{"who": "", "face": null, "mood": "dawn", "text": L.t("OP_AIM", {"n": int(n.debt), "what": str(n.keepsake)})}]}}
