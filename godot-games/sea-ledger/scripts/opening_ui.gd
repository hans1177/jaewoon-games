extends Control
## 새 게임: 나라 고르기(역사·시작 항구·장점) → 선장 이름·얼굴 → 시작 이야기(원판 OpeningDrama 순서) → 고향 동료 합류. 디자인은 GPT 담당, 여기는 작동만.
signal finished
signal staged

const Faces = preload("res://scripts/faces.gd")
const Scene = preload("res://scripts/story_scene.gd")
const Origin = preload("res://scripts/origin.gd")
const CareerInterest = preload("res://scripts/career_interest.gd")
var pick := "portugal"
var origin_pick := Origin.DEFAULT
var career_interest_id := ""
var origin_detail: Label
var face_i := 0
var name_in: LineEdit
var info: VBoxContainer
var port_buttons := {}
var region_buttons := {}
var region_grids := {}
var region_pick := "europe"
var face_button: Button
var _custom_room: Control
var _region_icon_cache := {}
var _start_narrow := false
var _start_scale := 1.0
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


# New-voyage presentation only. The effective historical port and nation ID
# remain the existing GameState mapping; the New World is still a destination.
const START_GROUPS := [
	["europe", ["portugal", "spain", "england", "france", "netherlands", "denmark", "sweden", "venice"]],
	["middle_east", ["ottoman"]], ["south_asia", ["malabar"]], ["africa", ["swahili"]],
	["east_asia", ["china", "korea", "japan"]],
]
const START_WORDS := {
	"heading": ["출발 지역 · 항구", "Starting region · port", "出発地域・港", "出发地区·港口"],
	"europe": ["유럽", "Europe", "ヨーロッパ", "欧洲"],
	"middle_east": ["중동", "Middle East", "中東", "中东"],
	"south_asia": ["남아시아", "South Asia", "南アジア", "南亚"],
	"africa": ["동아프리카", "East Africa", "東アフリカ", "东非"],
	"east_asia": ["동아시아", "East Asia", "東アジア", "东亚"],
	"details": ["자세히", "Details", "詳細", "详情"],
	"begin": ["항해 시작", "Begin voyage", "航海を始める", "开始航行"],
	"captain": ["선장 설정", "Captain setup", "船長設定", "船长设置"],
	"interest": ["관심 학문", "Field of interest", "関心のある学問", "感兴趣的学科"],
	"interest_none": ["선택 안 함", "None selected", "選択なし", "未选择"],
	"art": ["항구 원화", "Port illustration", "港の原画", "港口原画"],
	"regional_art": ["지역 참고 원화", "Regional illustration", "地域参考イラスト", "地区参考原画"],
	"art_missing": ["항구 원화 미등록", "Port art unavailable", "港の原画なし", "港口原画未注册"],
	"portrait": ["초상화 선택", "Portrait", "肖像を選択", "选择头像"],
	"portrait_selected": ["선택됨", "Selected", "選択中", "已选择"],
	"name_confirm": ["이름 확인", "Confirm name", "名前を確定", "确认姓名"],
	"name_customize": ["이름을 확인하고 외형을 꾸밉니다.", "Confirm your name and customize your look.", "名前を確定して外見を設定します。", "确认姓名后设置外观。"],
	"art_details": ["참고 원화 · 항구 정보", "Illustration · port details", "参考画像・港の情報", "参考原画·港口详情"],
	"interest_hint": ["원하는 분야를 선택하세요. 선택하지 않아도 됩니다.", "Choose a field if you wish.", "興味のある分野を選択できます。任意です。", "可选择感兴趣的学科，也可不选。"],
}
func _start_word(key: String) -> String:
	return START_WORDS[key][maxi(0, ["ko", "en", "ja", "zh_CN"].find(L.lang))]

func _px(n: float) -> float: return n * _start_scale
func _fs(n: int) -> int: return ceili(n * _start_scale)

# Exact city art comes first. Existing non-East-Asia regional references remain
# explicitly labeled as regional; never substitute a card for the three actual
# East Asian ports. An absent source has a clearly labeled flag/icon.
const START_ART_DIR := "res://assets/ui/start_ports/"
const REGIONAL_ART := {
	"portugal": "site_belem_tower", "spain": "site_alhambra",
	"england": "geo_white_cliffs", "france": "site_rouen_cathedral",
	"netherlands": "arch_canal_house", "denmark": "site_copenhagen_castle",
	"sweden": "geo_skerries", "venice": "arch_arsenal",
	"ottoman": "site_hagia_sophia", "malabar": "site_cochin_nets",
	"swahili": "site_zanzibar_stone",
}
# Five simple code-native category pictograms, not raster port imagery.
const REGION_PICTOGRAM := {
	"europe": '<path d="M5 27h38v17H5zM7 17h10v10H7zM31 17h10v10H31zM20 12h8v15h-8zM6 17l6-9 6 9zm14-5 4-9 4 9zm11 5 5-9 6 9z"/><path fill="#f0dca4" d="M11 29h4v6h-4zm22 0h4v6h-4zm-11 5h4v10h-4z"/>',
	"middle_east": '<path d="M8 26h32v18H8zM12 26c0-9 8-9 12-16 4 7 12 7 12 16zM4 14h4v30H4zM40 14h4v30h-4zM3 14l3-7 3 7zm36 0 3-7 3 7z"/><path fill="#f0dca4" d="M21 44V34a3 3 0 016 0v10zM12 32h4v6h-4zm20 0h4v6h-4z"/>',
	"south_asia": '<path d="M8 18c2-7 12-10 21-8 8 1 11 6 11 13v8c0 5 2 7 5 6v4c-6 2-10-2-10-7v-4h-4v14h-5l-2-10h-8l-2 10H8l1-15-5-1V19z"/><circle fill="#f0dca4" cx="34" cy="20" r="2"/><path fill="none" stroke="#f0dca4" stroke-width="2" d="M24 14c7 0 9 6 5 11"/>',
	"africa": '<path d="M20 19c-2 8-3 16-6 25h5c3-10 4-18 4-25zM12 15C8 6 0 9 1 11l13 5C5 15 2 22 3 25l14-7C11 27 4 32 6 36l13-15C19 6 25 4 29 5l-5 13c8-6 14-2 15 3l-15-1zM33 24c2 5 1 12-2 20h5c2-9 2-15 1-20zM35 23c-8-6-10-1-12 1l11 1c-3 1-4 5-4 7l6-5c3-7 9-8 12-5l-10 4 9 5c-3-6-6-8-12-8z"/>',
	"east_asia": '<path d="M4 18h40l-5 5H9zM11 22h26v9H11zM3 30h42l-6 5H9zM12 35h24v9H12zM11 17l13-10 13 10zM21 7l3-4 3 4z"/><path fill="#f0dca4" d="M21 35h6v9h-6zm-5-11h4v6h-4zm12 0h4v6h-4z"/>'
}

func _exact_start_art(nid: String) -> Texture2D:
	var pid := GameState.start_port(nid)
	var path := START_ART_DIR + pid + ".webp"
	return UISkin.keep(path) if pid != "" and ResourceLoader.exists(path, "Texture2D") else null

func _start_art(nid: String) -> Texture2D:
	var exact := _exact_start_art(nid)
	if exact != null: return exact
	var id := str(REGIONAL_ART.get(nid, ""))
	var path := "res://assets/cards/%s.webp" % id
	return UISkin.keep(path) if id != "" and ResourceLoader.exists(path, "Texture2D") else null

func _art_title(nid: String) -> String:
	if _exact_start_art(nid) != null: return _start_word("art") + " · " + GameState.port_name(GameState.start_port(nid))
	var id := str(REGIONAL_ART.get(nid, ""))
	return _start_word("regional_art") + " · " + GameState.card_name(id) if id != "" and _start_art(nid) != null else _start_word("art_missing")

func _flag(nid: String) -> Texture2D:
	var path := "res://assets/ui/flags/%s.png" % nid
	return UISkin.keep(path) if ResourceLoader.exists(path, "Texture2D") else null

func _region_symbol(id: String, selected: bool) -> Texture2D:
	var key := id + ("_on" if selected else "_off")
	if _region_icon_cache.has(key): return _region_icon_cache[key]
	var color := "#e9bc65" if selected else "#8b5724"
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48" fill="%s">%s</svg>' % [color, REGION_PICTOGRAM[id]]
	var img := Image.new()
	if img.load_svg_from_string(svg, 2.0) != OK: return UISkin.icon("compass")
	var tex := ImageTexture.create_from_image(img)
	_region_icon_cache[key] = tex
	return tex

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_start_narrow = UISkin.small()
	_start_scale = UISkin.menu_touch_ratio() if _start_narrow else 1.0
	root = PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", ceili(_px(4)), ceili(_px(4))))
	add_child(root)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", ceili(_px(4)))
	root.add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", ceili(_px(8)))
	head.custom_minimum_size.y = _px(28 if _start_narrow else 38)
	page.add_child(head)
	var compass := TextureRect.new()
	compass.texture = UISkin.icon("compass")
	compass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	compass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	compass.custom_minimum_size = Vector2(_px(34), _px(26))
	head.add_child(compass)
	var heading := _t(_start_word("heading"), _fs(20 if _start_narrow else 28), UISkin.MENU_IVORY, true)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	head.add_child(heading)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", ceili(_px(5)))
	page.add_child(h)
	var region_panel := PanelContainer.new()
	region_panel.name = "StartingRegionCard"
	region_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region_panel.size_flags_stretch_ratio = 1.25
	region_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(5)), ceili(_px(4))))
	h.add_child(region_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", ceili(_px(5)))
	region_panel.add_child(left)
	var tabs := HBoxContainer.new()
	tabs.name = "StartingRegionTabs"
	tabs.add_theme_constant_override("separation", ceili(_px(3)))
	left.add_child(tabs)
	for spec in START_GROUPS:
		var id := str(spec[0])
		_add_region_tab(tabs, id)
		_add_port_group(left, spec)
	var captain_panel := PanelContainer.new()
	captain_panel.name = "StartingCaptainCard"
	captain_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captain_panel.size_flags_stretch_ratio = 1.0
	captain_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(5)), ceili(_px(4))))
	h.add_child(captain_panel)
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", ceili(_px(3)))
	captain_panel.add_child(info)
	if not port_buttons.has(pick): pick = "portugal"
	_select(pick)

func _add_region_tab(parent: Container, id: String) -> void:
	var button := Button.new()
	button.name = "StartRegion_" + id
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(_px(44), _px(46 if _start_narrow else 64))
	button.tooltip_text = _start_word(id)
	parent.add_child(button)
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_top = _px(2)
	content.offset_bottom = -_px(2)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 0)
	button.add_child(content)
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size.y = _px(22 if _start_narrow else 31)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var word := _t(_start_word(id), _fs(12 if _start_narrow else 17), UISkin.MENU_INK, true)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.autowrap_mode = TextServer.AUTOWRAP_OFF
	word.clip_text = true
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(word)
	region_buttons[id] = {"button": button, "icon": icon, "label": word}
	button.pressed.connect(func(): _select_region(id))

func _add_port_group(parent: Container, spec: Array) -> void:
	var id := str(spec[0])
	var cards := GridContainer.new()
	cards.name = "StartPorts_" + id
	cards.columns = 4 if id == "europe" else maxi(1, mini(3, spec[1].size()))
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", ceili(_px(4)))
	cards.add_theme_constant_override("v_separation", ceili(_px(5)))
	parent.add_child(cards)
	region_grids[id] = cards
	cards.hide()
	for entry in spec[1]:
		var nid := str(entry)
		if not GameState.data.Nations.has(nid): continue
		var n: Dictionary = GameState.data.Nations[nid]
		var port := GameState.port_name(GameState.start_port(nid))
		var button := Button.new()
		button.name = "StartPort_" + nid
		button.tooltip_text = port + " · " + L.name_of("nation", nid, str(n.name)) + "\n" + _art_title(nid)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(_px(44), _px(64 if _start_narrow else 112))
		button.set_meta("nid", nid)
		button.set_meta("region", id)
		cards.add_child(button)
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = _px(3)
		content.offset_right = -_px(3)
		content.offset_top = _px(3)
		content.offset_bottom = -_px(2)
		content.add_theme_constant_override("separation", ceili(_px(2)))
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		var art := TextureRect.new()
		art.name = "PortArt"
		art.texture = _start_art(nid)
		var art_missing := art.texture == null
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if art_missing:
			art.texture = _flag(nid)
			if art.texture == null: art.texture = UISkin.icon("port")
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(art)
		if art_missing:
			var missing := _t(_start_word("art_missing"), _fs(10 if _start_narrow else 12), UISkin.MENU_INK)
			missing.name = "PortArtUnavailable"
			missing.autowrap_mode = TextServer.AUTOWRAP_OFF
			missing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			missing.clip_text = true
			missing.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(missing)
		var word := _t(port, _fs(14 if _start_narrow else 21), UISkin.MENU_INK, true)
		word.name = "PortName"
		word.autowrap_mode = TextServer.AUTOWRAP_OFF
		word.clip_text = true
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		word.custom_minimum_size.y = _px(23 if _start_narrow else 36)
		content.add_child(word)
		var chosen := Label.new()
		chosen.name = "Chosen"
		chosen.text = "*"
		chosen.add_theme_font_size_override("font_size", _fs(18))
		chosen.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		chosen.add_theme_color_override("font_outline_color", UISkin.MENU_NAVY)
		chosen.add_theme_constant_override("outline_size", ceili(_px(4)))
		chosen.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		chosen.offset_left = -_px(24)
		chosen.offset_right = -_px(3)
		chosen.offset_top = _px(2)
		chosen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(chosen)
		button.pressed.connect(func(): _select(nid))
		port_buttons[nid] = button

func _select_region(id: String) -> void:
	if not region_grids.has(id): return
	if port_buttons.has(pick) and str(port_buttons[pick].get_meta("region")) == id:
		_show_region(id)
		return
	for n in port_buttons:
		if str(port_buttons[n].get_meta("region")) == id:
			_select(str(n))
			return

func _show_region(id: String) -> void:
	region_pick = id
	for key in region_grids:
		region_grids[key].visible = key == id
		var row: Dictionary = region_buttons[key]
		var selected: bool = key == id
		UISkin.menu_button_skin(row.button, "ink" if selected else "paper", ceili(_px(2)), ceili(_px(2)))
		(row.icon as TextureRect).texture = _region_symbol(str(key), selected)
		(row.label as Label).add_theme_color_override("font_color", UISkin.MENU_IVORY if selected else UISkin.MENU_INK)

func _port_skin(button: Button, selected: bool) -> void:
	UISkin.menu_button_skin(button, "ink" if selected else "paper", ceili(_px(2)), ceili(_px(2)))
	for state in ["normal", "hover", "pressed", "focus"]:
		var base := UISkin.menu_surface("ink" if selected else "paper", state, ceili(_px(2)), ceili(_px(2)))
		base.border_color = Color(0.98, 0.76, 0.29) if selected else Color(0.65, 0.45, 0.25)
		base.set_border_width_all(ceili(_px(3 if selected else 1)))
		button.add_theme_stylebox_override(state, base)
	var label := button.find_child("PortName", true, false) as Label
	label.add_theme_color_override("font_color", UISkin.MENU_IVORY if selected else UISkin.MENU_INK)
	var unavailable := button.find_child("PortArtUnavailable", true, false) as Label
	if is_instance_valid(unavailable): unavailable.add_theme_color_override("font_color", UISkin.MENU_IVORY if selected else UISkin.MENU_INK)
	button.get_node("Chosen").visible = selected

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
	if not port_buttons.has(nid): return
	var typed := name_in.text if name_in and is_instance_valid(name_in) else ""
	if nid != pick:
		face_i = 0
	pick = nid
	_show_region(str(port_buttons[nid].get_meta("region")))
	for id in port_buttons: _port_skin(port_buttons[id], id == nid)
	for c in info.get_children():
		info.remove_child(c)
		c.queue_free()
	var nar := _start_narrow
	var n: Dictionary = GameState.data.Nations[nid]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", ceili(_px(4)))
	info.add_child(top)
	var flag := TextureRect.new()
	flag.texture = _flag(nid)
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flag.custom_minimum_size = Vector2(_px(33), _px(24))
	top.add_child(flag)
	var full_identity := GameState.port_name(GameState.start_port(nid)) + " · " + L.name_of("nation", nid, str(n.name))
	var identity := _t(full_identity, _fs(16 if nar else 25), UISkin.MENU_INK, true)
	identity.name = "SelectedPortName"
	identity.autowrap_mode = TextServer.AUTOWRAP_OFF
	identity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.clip_text = true
	identity.tooltip_text = full_identity
	identity.mouse_filter = Control.MOUSE_FILTER_STOP
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(identity)
	_add_scenic_preview(nid, nar)
	_interest_panel(nar)
	_origin_panel(nar)
	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", ceili(_px(4)))
	info.add_child(edit_row)
	face_button = Button.new()
	face_button.name = "StartingPortrait"
	face_button.custom_minimum_size = Vector2(_px(132 if nar else 180), _px(60 if nar else 76))
	face_button.text = _start_word("portrait")
	face_button.tooltip_text = _start_word("portrait")
	face_button.clip_text = true
	face_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	face_button.expand_icon = true
	face_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	face_button.add_theme_font_size_override("font_size", _fs(12 if nar else 16))
	face_button.add_theme_constant_override("icon_max_width", ceili(_px(55 if nar else 70)))
	UISkin.menu_button_skin(face_button, "gold", ceili(_px(3)), ceili(_px(3)))
	face_button.pressed.connect(_show_portrait_picker)
	edit_row.add_child(face_button)
	_refresh_face_button()
	name_in = LineEdit.new()
	name_in.name = "StartingCaptainName"
	name_in.max_length = 12
	name_in.text = typed
	name_in.placeholder_text = L.t("OP_NAME")
	name_in.tooltip_text = L.t("OP_NAME")
	name_in.custom_minimum_size = Vector2(_px(60), _px(44))
	name_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_in.add_theme_font_size_override("font_size", _fs(13 if nar else 20))
	for state in ["normal", "focus", "read_only"]:
		name_in.add_theme_stylebox_override(state, UISkin.menu_surface("paper", "focus" if state == "focus" else "normal", ceili(_px(5)), ceili(_px(3))))
	name_in.add_theme_color_override("font_color", UISkin.MENU_INK)
	name_in.add_theme_color_override("font_placeholder_color", Color(0.42, 0.34, 0.25))
	name_in.add_theme_color_override("caret_color", UISkin.MENU_INK)
	edit_row.add_child(name_in)
	var deco := Button.new()
	deco.name = "StartingCustomize"
	deco.text = _start_word("name_confirm")
	deco.tooltip_text = _start_word("name_customize")
	deco.clip_text = true
	deco.custom_minimum_size = Vector2(_px(90 if nar else 120), _px(44))
	deco.add_theme_font_size_override("font_size", _fs(12 if nar else 18))
	UISkin.menu_button_skin(deco, "ink" if my_look.is_empty() else "gold", ceili(_px(4)), ceili(_px(3)))
	deco.disabled = name_in.text.strip_edges() == ""
	deco.pressed.connect(_confirm_name_and_customize)
	name_in.text_changed.connect(func(value: String): deco.disabled = value.strip_edges() == "")
	name_in.text_submitted.connect(func(_value: String): _confirm_name_and_customize())
	edit_row.add_child(deco)
	var go := Button.new()
	go.name = "StartingVoyage"
	go.text = _start_word("begin")
	go.custom_minimum_size = Vector2(0, _px(44 if nar else 64))
	go.add_theme_font_size_override("font_size", _fs(17 if nar else 25))
	go.icon = UISkin.icon("ship")
	go.expand_icon = true
	go.add_theme_constant_override("icon_max_width", ceili(_px(28)))
	UISkin.menu_button_skin(go, "gold", ceili(_px(4)), ceili(_px(3)))
	go.pressed.connect(_start)
	info.add_child(go)

func _add_scenic_preview(nid: String, nar: bool) -> void:
	var button := Button.new()
	button.name = "SelectedPortScenery"
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = _px(58 if nar else 126)
	button.tooltip_text = _start_word("art_details") + "\n" + _art_title(nid)
	UISkin.menu_button_skin(button, "paper", ceili(_px(2)), ceili(_px(2)))
	button.pressed.connect(_show_start_details)
	info.add_child(button)
	var art := TextureRect.new()
	art.name = "ScenicArt"
	art.texture = _start_art(nid)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if art.texture == null:
		art.texture = _flag(nid)
		if art.texture == null: art.texture = UISkin.icon("port")
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = _px(3)
	art.offset_right = -_px(3)
	art.offset_top = _px(3)
	art.offset_bottom = -_px(3)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.11, 0.18, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_left = _px(3)
	shade.offset_right = -_px(3)
	shade.offset_top = -_px(20 if nar else 28)
	shade.offset_bottom = -_px(3)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(shade)
	var cap := _t(_art_title(nid) + "  ·  " + _start_word("details"), _fs(11 if nar else 15), UISkin.MENU_IVORY)
	cap.name = "ScenicArtTitle"
	cap.autowrap_mode = TextServer.AUTOWRAP_OFF
	cap.clip_text = true
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cap.offset_left = _px(4)
	cap.offset_right = -_px(4)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(cap)

## Display-only framing of the existing authored portraits, never new artwork.
## Keep the face/eyes and headwear in the upper crop; Japan source heads sit lower.
func _portrait_crop(tex: Texture2D, nid: String) -> Texture2D:
	if tex == null: return null
	var dims := tex.get_size()
	if dims.x < 128 or dims.y < 128: return tex
	var w := dims.x * 0.68
	var h := dims.y * 0.58
	var y := dims.y * (0.18 if nid == "japan" else (0.07 if nid == "korea" else 0.0 if nid == "china" else 0.06))
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2((dims.x - w) * 0.5, clampf(y, 0.0, dims.y - h), w, h)
	a.filter_clip = true
	return a

func _refresh_face_button() -> void:
	if not is_instance_valid(face_button): return
	var faces: Array = Faces.heroes(pick)
	var source: Texture2D = Faces._tex(str(faces[clampi(face_i, 0, faces.size()-1)])) if not faces.is_empty() else null
	face_button.icon = _portrait_crop(source, pick) if source != null else UISkin.icon("crew")

func _show_portrait_picker() -> void:
	if is_instance_valid(get_node_or_null("StartPortraitPicker")): return
	var overlay := ColorRect.new()
	overlay.name = "StartPortraitPicker"
	overlay.color = Color(0.05, 0.08, 0.12, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.12
	panel.anchor_right = 0.88
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.96
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(7)), ceili(_px(5))))
	overlay.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", ceili(_px(4)))
	panel.add_child(col)
	col.add_child(_t(_start_word("portrait"), _fs(18), UISkin.MENU_INK, true))
	var portraits := GridContainer.new()
	portraits.name = "StartingPortraitChoices"
	portraits.columns = 3
	portraits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portraits.add_theme_constant_override("h_separation", ceili(_px(4)))
	portraits.add_theme_constant_override("v_separation", ceili(_px(4)))
	col.add_child(portraits)
	var faces: Array = Faces.heroes(pick)
	for i in faces.size():
		var fb := TextureButton.new()
		fb.name = "StartingFace_" + str(i)
		fb.texture_normal = _portrait_crop(Faces._tex(str(faces[i])), pick)
		if fb.texture_normal == null: fb.texture_normal = UISkin.icon("crew")
		fb.ignore_texture_size = true
		fb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(_px(44), _px(44))
		var frame := Panel.new()
		frame.name = "PortraitSelectionFrame"
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fb.add_child(frame)
		var selected_badge := _t(_start_word("portrait_selected"), _fs(12 if _start_narrow else 15), UISkin.MENU_IVORY, true)
		selected_badge.name = "PortraitSelectedBadge"
		selected_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		selected_badge.add_theme_color_override("font_outline_color", UISkin.MENU_NAVY)
		selected_badge.add_theme_constant_override("outline_size", ceili(_px(5)))
		selected_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		selected_badge.offset_top = -_px(22)
		selected_badge.offset_bottom = -_px(2)
		selected_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fb.add_child(selected_badge)
		_portrait_skin(fb, i == face_i)
		fb.pressed.connect(func():
			face_i = i
			_refresh_face_button()
			overlay.queue_free())
		portraits.add_child(fb)
	var close := UISkin.button(L.t("CLOSE"), "paper", Vector2(0, _px(44)))
	UISkin.menu_button_skin(close, "paper")
	close.pressed.connect(overlay.queue_free)
	col.add_child(close)

# A readable brass/ink portrait border instead of only darkening the face.
func _portrait_skin(button: TextureButton, selected: bool) -> void:
	button.modulate = Color.WHITE
	button.get_node("PortraitSelectedBadge").visible = selected
	var frame := button.get_node("PortraitSelectionFrame") as Panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = Color(0.96, 0.78, 0.43) if selected else UISkin.MENU_NAVY
	style.set_border_width_all(ceili(_px(3 if selected else 1)))
	style.set_corner_radius_all(ceili(_px(4)))
	frame.add_theme_stylebox_override("panel", style)


## Full original history and family details remain available without taking room
## away from the fourteen port choices and the mandatory name/family/start inputs.
func _show_start_details() -> void:
	var n: Dictionary = GameState.data.Nations[pick]
	var hi: Dictionary = GameState.Saga.data().history1517.get(pick, {})
	var overlay := ColorRect.new()
	overlay.name = "StartDetails"
	overlay.color = Color(0.05, 0.08, 0.12, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.10
	panel.anchor_right = 0.90
	panel.anchor_top = 0.10
	panel.anchor_bottom = 0.90
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(12)), ceili(_px(8))))
	overlay.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", ceili(_px(4)))
	panel.add_child(box)
	box.add_child(_t(GameState.port_name(GameState.start_port(pick)), _fs(18 if _start_narrow else 24), UISkin.MENU_INK, true))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(sc)
	var body := _t(str(hi.get("title", "")) + "\n" + str(hi.get("text", "")) + "\n\n" + L.t("OP_BONUS") + " " + str(n.get("summary", "")) + "\n\n" + origin_detail.tooltip_text + "\n\n" + L.t("FO_START_INFO") + "\n\n" + _start_word("interest_hint") + ("\n" + CareerInterest.description(career_interest_id) if career_interest_id != "" else ""), _fs(13 if _start_narrow else 18))
	body.name = "DetailsText"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body)
	var close := Button.new()
	close.name = "DetailsClose"
	close.text = L.t("CLOSE")
	close.custom_minimum_size.y = _px(44)
	close.add_theme_font_size_override("font_size", _fs(14 if _start_narrow else 18))
	UISkin.menu_button_skin(close, "ink")
	close.pressed.connect(overlay.queue_free)
	box.add_child(close)

const CAREER_ICONS := {
	"combat": "swords", "exploration": "compass", "seafaring_trade": "ship",
	"research": "flask", "engineering_crafting": "column", "livelihood": "food",
	"arts": "mask", "management": "coin",
}

func _interest_panel(nar: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ceili(_px(4)))
	info.add_child(row)
	var label := _t(_start_word("interest"), _fs(13 if nar else 20), UISkin.MENU_INK, true)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.tooltip_text = _start_word("interest_hint")
	row.add_child(label)
	var choice := Button.new()
	choice.name = "StartingCareerInterest"
	choice.custom_minimum_size = Vector2(_px(44), _px(44 if nar else 54))
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_theme_font_size_override("font_size", _fs(13 if nar else 20))
	choice.clip_text = true
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(choice)
	_update_interest_button(choice)
	choice.pressed.connect(func(): _show_interest_picker(choice))

func _update_interest_button(button: Button) -> void:
	button.text = _start_word("interest_none") if career_interest_id == "" else CareerInterest.name(career_interest_id)
	button.tooltip_text = _start_word("interest_hint") if career_interest_id == "" else CareerInterest.description(career_interest_id)
	button.icon = UISkin.icon(str(CAREER_ICONS.get(career_interest_id, "quest")))
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", ceili(_px(22)))
	UISkin.menu_button_skin(button, "paper" if career_interest_id == "" else "ink", ceili(_px(5)), ceili(_px(3)))

func _show_interest_picker(button: Button) -> void:
	if is_instance_valid(get_node_or_null("StartCareerPicker")): return
	var overlay := ColorRect.new()
	overlay.name = "StartCareerPicker"
	overlay.color = Color(0.05, 0.08, 0.12, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.06
	panel.anchor_right = 0.94
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.96
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(8)), ceili(_px(6))))
	overlay.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", ceili(_px(4)))
	panel.add_child(box)
	var heading := _t(_start_word("interest"), _fs(13 if _start_narrow else 18), UISkin.MENU_INK, true)
	box.add_child(heading)
	var tiles := GridContainer.new()
	tiles.name = "CareerTiles"
	tiles.columns = 4
	tiles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tiles.add_theme_constant_override("h_separation", ceili(_px(4)))
	tiles.add_theme_constant_override("v_separation", ceili(_px(4)))
	box.add_child(tiles)
	for id in CareerInterest.ORDER:
		var key := str(id)
		var picked := career_interest_id == key
		var tile := Button.new()
		tile.name = "Career_" + key
		tile.custom_minimum_size = Vector2(_px(44), _px(96 if _start_narrow else 150))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.tooltip_text = CareerInterest.name(key) + "\n" + CareerInterest.description(key)
		UISkin.menu_button_skin(tile, "ink" if picked else "paper")
		tiles.add_child(tile)
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = _px(4)
		content.offset_right = -_px(4)
		content.offset_top = _px(4)
		content.offset_bottom = -_px(4)
		content.add_theme_constant_override("separation", ceili(_px(2)))
		tile.add_child(content)
		var icon := TextureRect.new()
		icon.texture = UISkin.icon(CAREER_ICONS[key])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y = _px(26 if _start_narrow else 54)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon)
		var fg := UISkin.MENU_IVORY if picked else UISkin.MENU_INK
		var title := _t(("* " if picked else "") + CareerInterest.name(key), _fs(13 if _start_narrow else 19), fg, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(title)
		var explanation := _t(CareerInterest.description(key), _fs(11 if _start_narrow else 15), fg)
		explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		explanation.mouse_filter = Control.MOUSE_FILTER_IGNORE
		explanation.max_lines_visible = 3
		content.add_child(explanation)
		tile.pressed.connect(func():
			career_interest_id = key
			_update_interest_button(button)
			overlay.queue_free())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", ceili(_px(4)))
	box.add_child(footer)
	for item in [["CareerUndecided", CareerInterest.name("")], ["CareerCancel", L.t("CLOSE")]]:
		var action := Button.new()
		action.name = str(item[0])
		action.text = str(item[1])
		action.custom_minimum_size.y = _px(44)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_theme_font_size_override("font_size", _fs(14 if _start_narrow else 18))
		UISkin.menu_button_skin(action, "ink" if item[0] == "CareerUndecided" and career_interest_id == "" else "paper")
		footer.add_child(action)
		action.pressed.connect(func():
			if item[0] == "CareerUndecided":
				career_interest_id = ""
				_update_interest_button(button)
			overlay.queue_free())

## The existing ten family origins and actual perks are distinct from player professions.
const ORIGIN_ICONS := {"farmer":"leaf", "noble":"star", "merchant":"coin", "sailor":"ship", "soldier":"swords", "scholar":"book", "cook":"food", "doctor":"flask", "craftsman":"crate", "clergy":"column"}

## Family choice is a dedicated one-tap card picker, not a text dropdown.
func _origin_panel(nar: bool) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", ceili(_px(4)))
	info.add_child(line)
	var label := _t(L.t("FO_TITLE"), _fs(13 if nar else 20), UISkin.MENU_INK, true)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(label)
	var choice := Button.new()
	choice.name = "StartingOrigin"
	choice.custom_minimum_size = Vector2(_px(44), _px(44 if nar else 54))
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_theme_font_size_override("font_size", _fs(13 if nar else 20))
	choice.clip_text = true
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(choice)
	_update_origin_button(choice)
	choice.pressed.connect(func(): _show_origin_picker(choice))
	origin_detail = _t("", _fs(12 if nar else 16))
	origin_detail.max_lines_visible = 1
	origin_detail.clip_text = true
	info.add_child(origin_detail)
	_origin_text()

func _update_origin_button(button: Button) -> void:
	button.text = Origin.name_of(origin_pick)
	button.tooltip_text = Origin.benefit(origin_pick)
	button.icon = UISkin.icon(str(ORIGIN_ICONS.get(origin_pick, "crew")))
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", ceili(_px(22)))
	UISkin.menu_button_skin(button, "paper", ceili(_px(5)), ceili(_px(3)))

func _show_origin_picker(button: Button) -> void:
	if is_instance_valid(get_node_or_null("StartOriginPicker")): return
	var overlay := ColorRect.new()
	overlay.name = "StartOriginPicker"
	overlay.color = Color(0.05, 0.08, 0.12, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.04
	panel.anchor_right = 0.96
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.96
	panel.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(6)), ceili(_px(4))))
	overlay.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", ceili(_px(4)))
	panel.add_child(col)
	var title := _t(L.t("FO_TITLE"), _fs(18), UISkin.MENU_INK, true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(title)
	var tiles := GridContainer.new()
	tiles.name = "StartingFamilyCards"
	tiles.columns = 5
	tiles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tiles.add_theme_constant_override("h_separation", ceili(_px(4)))
	tiles.add_theme_constant_override("v_separation", ceili(_px(4)))
	col.add_child(tiles)
	for id in Origin.ORDER:
		var key := str(id)
		var picked := origin_pick == key
		var tile := Button.new()
		tile.name = "Family_" + key
		tile.set_meta("origin", key)
		tile.custom_minimum_size = Vector2(_px(44), _px(85 if _start_narrow else 140))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.tooltip_text = Origin.name_of(key) + "\n" + Origin.benefit(key)
		UISkin.menu_button_skin(tile, "ink" if picked else "paper", ceili(_px(3)), ceili(_px(3)))
		tiles.add_child(tile)
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = _px(4)
		content.offset_right = -_px(4)
		content.offset_top = _px(4)
		content.offset_bottom = -_px(4)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", ceili(_px(2)))
		tile.add_child(content)
		var icon := TextureRect.new()
		icon.texture = UISkin.icon(str(ORIGIN_ICONS[key]))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.y = _px(22 if _start_narrow else 48)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon)
		var fg := UISkin.MENU_IVORY if picked else UISkin.MENU_INK
		var word := _t(("* " if picked else "") + Origin.name_of(key), _fs(13 if _start_narrow else 20), fg, true)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(word)
		var perk := _t(Origin.benefit(key), _fs(11 if _start_narrow else 15), fg)
		perk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		perk.max_lines_visible = 3
		content.add_child(perk)
		tile.pressed.connect(func():
			origin_pick = key
			_update_origin_button(button)
			_origin_text()
			overlay.queue_free())
	var close := UISkin.button(L.t("CLOSE"), "paper", Vector2(0, _px(44)))
	UISkin.menu_button_skin(close, "paper")
	close.pressed.connect(overlay.queue_free)
	col.add_child(close)

func _origin_text() -> void:
	var gear := Origin.gear(origin_pick, 1517)
	origin_detail.text = Origin.benefit(origin_pick)
	origin_detail.tooltip_text = origin_detail.text + "\n" + L.t("FO_GEAR", {"primary": Origin.gear_name(str(gear[0])), "secondary": Origin.gear_name(str(gear[1]))})

func _origin_start_look() -> Dictionary:
	var result: Dictionary = load("res://scripts/human.gd").for_nation(pick)
	result.nation = pick
	var gear := Origin.gear(origin_pick, 1517)
	if not gear.is_empty(): result.arms = Origin.visual(str(gear[0]), pick, 1517)
	return result

func _confirm_name_and_customize() -> void:
	if not is_instance_valid(name_in) or name_in.text.strip_edges() == "":
		if is_instance_valid(name_in): name_in.grab_focus()
		return
	_decorate()

func _decorate() -> void:
	if is_instance_valid(_custom_room) or _started_story or is_instance_valid(_appearance_step): return
	var rm: Control = load("res://scripts/human_room.gd").new()
	_custom_room = rm
	rm.name = "StartingCustomizationRoom"
	add_child(rm)
	rm.tree_exited.connect(func(): _custom_room = null, CONNECT_ONE_SHOT)
	rm.done.connect(func(l):
		my_look = l
		rm.queue_free()
		_select(pick))
	rm.closed.connect(rm.queue_free)
	rm.open(my_look if not my_look.is_empty() else _origin_start_look(), origin_pick)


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
	_appearance_step.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", ceili(_px(6)), ceili(_px(5))))
	add_child(_appearance_step)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	_appearance_step.add_child(scroll)
	var center:=CenterContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", ceili(_px(10)), ceili(_px(7))))
	center.add_child(card)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation", ceili(_px(4)))
	box.custom_minimum_size.x=minf(_px(460),maxf(_px(200),get_viewport_rect().size.x-_px(40)))
	card.add_child(box)
	box.add_child(_t(_appearance_word("title"),_fs(22),UISkin.MENU_INK,true))
	box.add_child(_t(_appearance_word("detail"),_fs(13)))
	var portrait_row := HBoxContainer.new()
	portrait_row.add_theme_constant_override("separation", ceili(_px(6)))
	box.add_child(portrait_row)
	_appearance_face=TextureRect.new()
	_appearance_face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_appearance_face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_appearance_face.custom_minimum_size=Vector2.ONE * _px(64)
	portrait_row.add_child(_appearance_face)
	_appearance_status=_t("",_fs(13))
	_appearance_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_appearance_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	portrait_row.add_child(_appearance_status)
	var quick:=UISkin.button(_appearance_word("quick"),"paper",Vector2(0,_px(44)))
	UISkin.menu_button_skin(quick, "paper")
	quick.add_theme_font_size_override("font_size", _fs(14))
	quick.name="InitialQuickPreview"
	quick.pressed.connect(func():_open_initial_appearance(true))
	box.add_child(quick)
	var custom:=UISkin.button(_appearance_word("custom"),"gold",Vector2(0,_px(44)))
	UISkin.menu_button_skin(custom, "gold")
	custom.add_theme_font_size_override("font_size", _fs(14))
	custom.name="InitialCustomize"
	custom.pressed.connect(func():_open_initial_appearance(false))
	box.add_child(custom)
	_appearance_continue=UISkin.button(_appearance_word("continue"),"gold",Vector2(0,_px(44)))
	UISkin.menu_button_skin(_appearance_continue, "gold")
	_appearance_continue.add_theme_font_size_override("font_size", _fs(14))
	_appearance_continue.name="InitialContinue"
	_appearance_continue.pressed.connect(func():_finish_appearance_step(false))
	box.add_child(_appearance_continue)
	var skip:=UISkin.button(_appearance_word("skip"),"paper",Vector2(0,_px(44)))
	UISkin.menu_button_skin(skip, "paper")
	skip.add_theme_font_size_override("font_size", _fs(14))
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
	GameState.new_game(pick, origin_pick, GameState.start_port(pick), career_interest_id)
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
