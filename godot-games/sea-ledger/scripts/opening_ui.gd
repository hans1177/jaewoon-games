extends Control
## 새 게임: 나라 고르기(역사·시작 항구·장점) → 선장 이름·얼굴 → 시작 이야기(원판 OpeningDrama 순서) → 고향 동료 합류. 디자인은 GPT 담당, 여기는 작동만.
signal finished
signal staged

const Faces = preload("res://scripts/faces.gd")
const Scene = preload("res://scripts/story_scene.gd")
const Origin = preload("res://scripts/origin.gd")
var pick := "portugal"
var origin_pick := Origin.DEFAULT
var origin_detail: Label
var face_i := 0
var name_in: LineEdit
var info: VBoxContainer
var grid: GridContainer
var root: Control
var wardrobe_router: Control
var _appearance_step: PanelContainer
var _appearance_continue: Button
var _appearance_status: Label
var _appearance_face: TextureRect
var _started_story:=false
var my_look := {}            # 선장 꾸미기에서 고른 모습(안 고르면 기존 얼굴)
const APPEARANCE_WORDS:={
	"title":["선장 외형 (선택)","Captain appearance (optional)","船長の外見（任意）","船长外观（可选）"],
	"detail":["승인된 무료 기본 외형만 선택할 수 있습니다. 출신 국가는 변경되지 않습니다.","Only approved free starter looks. Your chosen nation is unchanged.","承認済みの無料初期外見のみ。選んだ国は変わりません。","仅可选择已审核的免费初始外观，不改变所选国家。"],
	"quick":["빠른 조합 미리보기","Quick look preview","クイック試着","快速搭配预览"],
	"custom":["직접 꾸미기","Customize","自分で設定","自定义"],
	"skip":["기존 얼굴로 진행","Skip · use existing portrait","スキップ・既存の肖像","跳过·使用现有肖像"],
	"continue":["선택한 외형으로 진행","Continue with selected look","選んだ外見で進む","使用所选外观继续"],
	"pending":["검증된 외형 선택 완료","Verified appearance selected","承認外見を選択済み","已选择验证通过的外观"],
	"none":["미리보기만 해도 됩니다. 언제든 건너뛸 수 있습니다.","Preview if you like. You can always skip.","試着だけでも大丈夫。いつでもスキップできます。","可以只预览，随时可跳过。"],
}
func _appearance_word(key:String)->String:
	return APPEARANCE_WORDS[key][maxi(0,["ko","en","ja","zh_CN"].find(L.lang))]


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
		if b.text.length() > 6: b.add_theme_font_size_override("font_size", 11 if nar else 15)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 긴 나라 이름은 두 줄로(잘리던 것)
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
	_origin_panel(nar)
	var deco := UISkin.button(L.t("HR_TITLE"), "ink" if my_look.is_empty() else "gold", Vector2(0, 44 if nar else 56))
	deco.pressed.connect(_decorate)
	info.add_child(deco)
	name_in = LineEdit.new()
	name_in.max_length = 12
	name_in.text = typed
	name_in.placeholder_text = L.t("OP_NAME")
	name_in.add_theme_font_size_override("font_size", 16 if nar else 20)
	info.add_child(name_in)
	var go := UISkin.button(L.t("OP_GO"), "gold", Vector2(0, 44 if nar else 64))
	go.pressed.connect(_start)
	info.add_child(go)


## 출신 선택은 원판처럼 새 항해 이전에 한다. 중막의 집안 이야기는 따로 이어진다.
func _origin_panel(nar: bool) -> void:
	info.add_child(_t(L.t("FO_TITLE"), 18 if nar else 24, Color(0.35, 0.18, 0.06), true))
	var choice := OptionButton.new()
	choice.name = "StartingOrigin"
	choice.custom_minimum_size.y = 52 if nar else 54
	choice.add_theme_font_size_override("font_size", 16 if nar else 20)
	for id in Origin.ORDER: choice.add_item(Origin.name_of(id))
	choice.select(Origin.ORDER.find(origin_pick))
	info.add_child(choice)
	origin_detail = _t("", 13 if nar else 17)
	info.add_child(origin_detail)
	_origin_text()
	choice.item_selected.connect(func(i):
		if i >= 0 and i < Origin.ORDER.size():
			origin_pick = Origin.ORDER[i]
			_origin_text())
	info.add_child(_t(L.t("FO_START_INFO"), 12 if nar else 15))

func _origin_text() -> void:
	var gear := Origin.gear(origin_pick, 1517)
	origin_detail.text = Origin.benefit(origin_pick) + "\n" + L.t("FO_GEAR", {"primary": Origin.gear_name(str(gear[0])), "secondary": Origin.gear_name(str(gear[1]))})

func _origin_start_look() -> Dictionary:
	var result: Dictionary = load("res://scripts/human.gd").for_nation(pick)
	result.nation = pick
	var gear := Origin.gear(origin_pick, 1517)
	if not gear.is_empty(): result.arms = Origin.visual(str(gear[0]), pick, 1517)
	return result

func _decorate() -> void:
	var rm: Control = load("res://scripts/human_room.gd").new()
	add_child(rm)
	rm.open(my_look if not my_look.is_empty() else _origin_start_look(), origin_pick)
	rm.done.connect(func(l):
		my_look = l
		rm.queue_free()
		_select(pick))
	rm.closed.connect(rm.queue_free)


func _start() -> void:
	if _started_story or is_instance_valid(_appearance_step):return
	if is_instance_valid(wardrobe_router) and wardrobe_router.initial_free_available():
		_show_appearance_step()
		return
	_commit_start()

func _show_appearance_step()->void:
	root.hide()
	_appearance_step=PanelContainer.new()
	_appearance_step.name="OptionalInitialAppearance"
	_appearance_step.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_appearance_step.add_theme_stylebox_override("panel",UISkin.page())
	add_child(_appearance_step)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	_appearance_step.add_child(scroll)
	var center:=CenterContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	box.custom_minimum_size.x=minf(440.0,maxf(200.0,get_viewport_rect().size.x-80.0))
	center.add_child(box)
	box.add_child(_t(_appearance_word("title"),24,Color(0.35,0.18,0.06),true))
	box.add_child(_t(_appearance_word("detail"),16))
	_appearance_face=TextureRect.new()
	_appearance_face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_appearance_face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_appearance_face.custom_minimum_size=Vector2(100,100)
	box.add_child(_appearance_face)
	_appearance_status=_t("",16)
	box.add_child(_appearance_status)
	var quick:=UISkin.button(_appearance_word("quick"),"paper",Vector2(0,44))
	quick.name="InitialQuickPreview"
	quick.pressed.connect(func():_open_initial_appearance(true))
	box.add_child(quick)
	var custom:=UISkin.button(_appearance_word("custom"),"gold",Vector2(0,44))
	custom.name="InitialCustomize"
	custom.pressed.connect(func():_open_initial_appearance(false))
	box.add_child(custom)
	_appearance_continue=UISkin.button(_appearance_word("continue"),"gold",Vector2(0,44))
	_appearance_continue.name="InitialContinue"
	_appearance_continue.pressed.connect(func():_finish_appearance_step(false))
	box.add_child(_appearance_continue)
	var skip:=UISkin.button(_appearance_word("skip"),"paper",Vector2(0,44))
	skip.name="InitialSkip"
	skip.pressed.connect(func():_finish_appearance_step(true))
	box.add_child(skip)
	wardrobe_router.pending_portrait_changed.connect(_refresh_appearance_step)
	_refresh_appearance_step(null)

func _refresh_appearance_step(_texture:Texture2D)->void:
	if not is_instance_valid(_appearance_step):return
	var pending:bool=wardrobe_router.has_pending_free_starter()
	_appearance_face.texture=wardrobe_router.pending_portrait_or(null) if pending else null
	_appearance_face.visible=pending
	_appearance_continue.disabled=not pending
	_appearance_status.text=_appearance_word("pending" if pending else "none")

func _open_initial_appearance(quick:bool)->void:
	if not is_instance_valid(_appearance_step) or _started_story:return
	var faces:=Faces.heroes(pick)
	var fallback:Texture2D=Faces._tex(str(faces[clampi(face_i,0,faces.size()-1)])) if not faces.is_empty() else null
	wardrobe_router.open_initial_free(L.lang,fallback,quick)

func _finish_appearance_step(skip:bool)->void:
	if not is_instance_valid(_appearance_step) or _started_story or wardrobe_router.visible:return
	if not skip and not wardrobe_router.has_pending_free_starter():return
	wardrobe_router.pending_portrait_changed.disconnect(_refresh_appearance_step)
	if skip:wardrobe_router.discard_pending_appearance()
	remove_child(_appearance_step)
	_appearance_step.queue_free()
	_appearance_step=null
	_commit_start()

func _commit_start()->void:
	if _started_story:return
	_started_story=true
	GameState.new_game(pick, origin_pick)
	load("res://scripts/village.gd").begin()   # 서막: 배가 불탄 밤을 캐며 마을을 한 바퀴
	var nm := name_in.text.strip_edges()
	GameState.saga.captain = nm if nm != "" else L.t("OP_DEFAULT")
	GameState.saga["face"] = face_i
	if my_look.is_empty():   # 고른 얼굴 그대로 돌아다니고 싸운다
		var hf: Array = Faces.heroes(pick)
		if not hf.is_empty(): my_look = load("res://scripts/persona.gd").look(str(hf[clampi(face_i, 0, hf.size() - 1)]))
		if my_look.is_empty(): my_look = _origin_start_look()
		else:
			var gear := Origin.gear(origin_pick, 1517)
			if not gear.is_empty(): my_look.arms = Origin.visual(str(gear[0]), pick, 1517)
	if not my_look.is_empty(): GameState.saga["look"] = load("res://scripts/captain_look.gd").pack(my_look)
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


const HOUSE := "res://assets/house/%s.webp"   # GPT 원화가 들어오면 저절로 쓴다
static func family_spec() -> Dictionary:
	var P = GameState.Post
	var H: Dictionary = P.home()
	return {"title": P.tr_(str(H.scene.title)), "chapter": GameState.port_name(GameState.port_id), "mood": "night", "cine": "dawn", "cols": 2,
		"pages": [{"who": "", "face": null, "art": HOUSE % "dawn", "text": P.tr_(str(H.scene.page))}, {"who": "", "face": null, "art": HOUSE % "dawn", "text": L.t("OP_HAND") + "\n\n" + L.t("FO_STORY_SEPARATE")}],
		"choices": H.order.map(func(k): return {"label": P.tr_(str(H.families[k].thing)), "hint": P.tr_(str(H.families[k].name)), "icon": HOUSE % ("hold_" + str(k))}),
		"choose": func(i):
			P.choose_family(str(H.order[i]))
			var f: Dictionary = H.families[H.order[i]]
			return {"ok": true, "result": P.tr_(str(f.memory)), "msgs": [], "then": [{"who": "", "face": null, "mood": "dawn", "art": HOUSE % "dawn", "text": P.tr_(str(f.root))}, {"who": "", "face": null, "mood": "dawn", "text": P.tr_(str(H.scene.last))}]}}

## 원판 순서: 약속 → 폭풍 전야 → 그날 밤 → 남은 것 → 압류 → 라이벌(선택) → 낡은 배
static func debt_dialogue(n: Dictionary) -> String:
	var variants: Dictionary = n.get("demandDialogue", {})
	var line := str(variants.get(L.lang, variants.get("ko", n.demand)))
	return line.replace("{n}", str(int(n.debt))).replace("{days}", str(int(n.days)))


static func drama_spec() -> Dictionary:
	var S = GameState.Saga
	var n: Dictionary = S.nation()
	var pn: String = GameState.port_name(GameState.port_id)
	var pages := [
		{"who": str(n.mentor), "role": str(n.mentorRole), "face": Faces.cast("mentor"), "mood": "dusk", "cine": "eve", "text": S.fill(str(n.promise)) + "\n\n" + L.t("OP_KEEP", {"who": str(n.mentor), "what": str(n.keepsake)})},
		{"who": "", "face": null, "mood": "night", "text": S.fill(str(n.omen))},
		{"who": "", "face": null, "mood": "fire", "cine": "fire", "sfx": "bell", "text": S.fill(str(n.disaster))},
		{"who": "", "face": null, "mood": "horror", "cine": "wreck", "text": S.fill(str(n.clue))},
		{"who": str(n.creditor), "role": str(n.creditorTitle), "face": Faces.cast("creditor"), "mood": "calm", "cine": "seize", "sfx": "deny", "text": S.fill(debt_dialogue(n))},
		{"who": str(n.rival), "role": L.t("OP_RIVAL"), "face": Faces.cast("rival"), "mood": "calm", "text": S.fill(str(n.rivalTaunt)) + "\n\n" + S.fill(str(n.emblemFlash))}]
	return {"title": str(n.ship), "chapter": "1517 · " + pn, "mood": "dusk", "cine": "eve", "pages": pages,
		"choices": [{"label": L.t("OP_REPAY"), "hint": ""}, {"label": L.t("OP_WHO"), "hint": ""}],
		"choose": func(i):
			S.drama_start("who" if i == 1 else "repay")
			return {"ok": true, "result": L.t("OP_WHO_DONE" if i == 1 else "OP_REPAY_DONE"), "msgs": [], "then": [
				{"who": str(n.keeper), "role": "", "face": Faces.cast("keeper"), "mood": "dawn", "cine": "dawn", "sfx": "bell", "text": str(n.keeperLine)},
				{"who": "", "face": null, "mood": "dawn", "text": L.t("OP_AIM", {"n": int(n.debt), "what": str(n.keepsake)})}]}}
