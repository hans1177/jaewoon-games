# main.gd — 가로형 15장 덱 편성 및 오프라인 삼막 연구 화면
extends Control

const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const Models = preload("res://scripts/models.gd")
const CardTile = preload("res://scripts/card_tile.gd")
const ArenaView = preload("res://scripts/arena_view.gd")
const Icons = preload("res://scripts/ui_icons.gd")
const LocaleUI = preload("res://scripts/ui_locale.gd")
const DeckStore = preload("res://scripts/deck_store.gd")
const CardLinks = preload("res://scripts/card_links.gd")
const LeaderPage = preload("res://scripts/leader_page.gd")
const SfxPreview = preload("res://scripts/sfx_preview.gd")
const GOLD := Color("#ffe2a0")
const INK := Color("#203249")
const PANEL := Color("#2d4761")
const CARD_ART_ROOT := "res://assets/card_art/"
const ROLE := {"tank":"방어", "spear":"창병", "ranged":"원거리", "melee":"근접", "heal":"치유", "command":"지휘", "charge":"돌격", "plague":"역병", "soul":"영혼", "raise":"소환", "shield":"보호막", "boost":"강화", "blast":"광역 피해", "poison":"독", "cleanse":"정화", "revive":"부활"}
const SIDE_COLOR := [Color("#85adff"), Color("#6cdcc4")]
var persist_decks := true
var decks: Array = [Cards.HUMAN_DECK.duplicate(), Cards.UNDEAD_DECK.duplicate()]
var battle := Battle.new()
var side := 0
var selected := 0
var running := false
var paused := false
var speed := 1
var accumulator := 0.0
var event_cursor := 0
var recent: Array[String] = []
var slots: Array[Button] = []
var side_buttons: Array[Button] = []
var status: Label
var model_status: Label
var detail: Label
var replace_button: Button
var start_button: Button
var pause_button: Button
var speed_button: Button
var clock: Label
var human_score: Label
var undead_score: Label
var human_troops: Label
var undead_troops: Label
var stage_stats: Array[Label] = []
var stage_panels: Array[PanelContainer] = []
var score_bars: Array[ProgressBar] = []
var log_text: Label
var progress: ProgressBar
var result_label: Label
var swap_button: Button
var reset_deck_button: Button
var swap_from := -1
var deck_page: Control
var battle_page: Control
var selected_tile: Button
var art_cache: Dictionary = {}
var faction_page: Control
var faction_buttons: Array[Button]=[]
var faction_locked: Array[Button]=[]
var faction_art: Array[TextureRect]=[]
var results_page: Control
var final_title: Label
var final_summary: Label
var final_hero: TextureRect
var final_stage_human: Array[ProgressBar]=[]
var final_stage_undead: Array[ProgressBar]=[]
var final_scores: Array[Label]=[]
var final_alive: Array[Label]=[]
var final_stages: Array[Label]=[]
var final_rematch: Button
var final_deck: Button
var final_factions: Button
var current_locale: String="ko"
var language_buttons: Array[Button]=[]
var lobby_page: Control
var lobby_art: TextureRect
var lobby_faction: Label
var lobby_deck_status: Label
var lobby_card_count: Label
var lobby_battle: Button
var lobby_deck: Button
var lobby_catalog: Button
var lobby_factions: Button
var lobby_locked: Array[Button]=[]
var lobby_leader: Button
var leader_page: Control
var leader_button: Button
var lobby_return_to_catalog := false
var title_page: Control
var loading_page: Control
var title_start: Button
var title_background: TextureRect
var load_bar: ProgressBar
var load_status: Label
var load_retry: Button
var loading := false
var load_pending: Dictionary = {}
var load_failed: Array[String] = []
var load_done := 0
var load_total := 0
var load_screen_frames := 0

var card_role: Label
var card_stats: Label
var deck_metric_values: Array[Label]=[]
var deck_metrics: HBoxContainer
var card_effect: Label
var deck_status: Label
var battle_back: Button
var arena: Node3D
var arena_container: SubViewportContainer
var camera_button: Button
var camera_focus := false
var cinema_button: Button
var cinema_mode:=false
var controls_open:=false
var controls_button: Button
var sfx_preview: Node
var sfx_button: Button
var battle_gradient: Gradient
var battle_veil: TextureRect
var battle_overlay: MarginContainer
var battle_header: HBoxContainer
var battle_command_rail: HBoxContainer
var battle_stages: HBoxContainer
var only_battle_button: Button
var restore_hud_button: Button
var pure_battle:=false
var battle_subtitle: Label
var subtitle_act:=-1
var subtitle_until:=0.0
var battle_card_row: HBoxContainer
var battle_status_row: HBoxContainer
var active_cards: Array[Button]=[]
var active_act_label: Label
var last_act := -1
var battle_deck_side := 0
var battle_deck_tabs: Array[Button] = []
var active_card_ids: Array[String] = []
var catalog_page: Control
var catalog_grid: GridContainer
var card_detail_page: Control
var catalog_tiles: Array[Button] = []
var catalog_tabs: Array[Button] = []
var catalog_count: Label
var catalog_back: Button
var catalog_title: Label
var catalog_footer: Label
var catalog_replace_mode := false
var catalog_filter := 0
var catalog_ids: Array[String] = []
var detail_source := "deck"
var detail_id := ""
var detail_title: Label
var detail_portrait: TextureRect
var detail_role: Label
var detail_cost: Label
var detail_stats: Label
var detail_metrics: VBoxContainer
var detail_metric_values: Array[Label]=[]
var detail_effect: Label
var detail_model: Label
var detail_art_notice: Label
var detail_replace_button: Button
var detail_replace_status: Label
var detail_motion_strip: HBoxContainer
var detail_links_panel: PanelContainer
var detail_links_title: Label
var detail_links_note: Label
var detail_link_rows: Array[VBoxContainer]=[]
var detail_link_buttons: Array[Button]=[]
var detail_link_reasons: Array[Label]=[]
var detail_link_ids: Array[String]=[]

func _ready() -> void:
	LocaleUI.install()
	current_locale=LocaleUI.selected()
	TranslationServer.set_locale(current_locale)
	var args := OS.get_cmdline_user_args()
	persist_decks = not ("--smoke" in args or "--capture-ui" in args or "--locale-switch-smoke" in args)
	if persist_decks:
		var draft := DeckStore.load_draft()
		if not draft.is_empty():
			decks = draft.decks
			side = draft.side
	if Engine.has_meta("triwar_locale_decks"):
		decks=Engine.get_meta("triwar_locale_decks")
		Engine.remove_meta("triwar_locale_decks")
		side=int(Engine.get_meta("triwar_locale_side",side))
		Engine.remove_meta("triwar_locale_side")
	var ui_theme := Theme.new()
	ui_theme.default_font = LocaleUI.font(current_locale)
	ui_theme.default_font_size = 16
	theme=ui_theme
	sfx_preview = SfxPreview.new()
	sfx_preview.name = "SfxPreview"
	add_child(sfx_preview)
	_build()
	_show_title()
	if "--locale-switch-smoke" in OS.get_cmdline_user_args(): call_deferred("_locale_switch_smoke")
	elif "--smoke" in OS.get_cmdline_user_args(): call_deferred("_smoke")
	elif "--capture-ui" in OS.get_cmdline_user_args(): call_deferred("_capture_ui")

func _locale_switch_smoke()->void:
	await get_tree().process_frame
	if Engine.has_meta("triwar_test_locale"):
		var expected:String=Engine.get_meta("triwar_test_locale")
		var valid:bool=current_locale==expected and LocaleUI.selected()==expected and decks==Engine.get_meta("triwar_test_decks") and title_page.visible
		Engine.remove_meta("triwar_test_locale")
		Engine.remove_meta("triwar_test_decks")
		print("LOCALE_SWITCH_PERSISTED=",valid," LOCALE=",current_locale)
		get_tree().quit(0 if valid else 1)
		return
	var target:=2 if current_locale!="ja" else 1
	decks[0][0]=Cards.HUMAN_DECK[1]
	decks[0][1]=Cards.HUMAN_DECK[0]
	Engine.set_meta("triwar_test_decks",decks.duplicate(true))
	Engine.set_meta("triwar_test_locale",LocaleUI.LANGS[target])
	language_buttons[target].pressed.emit()

func _panel(bg: Color, edge: Color = Color("#8298ae")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(15)
	style.shadow_color=Color(0.03,0.08,0.16,0.30)
	style.shadow_size=3
	style.shadow_offset=Vector2(0,2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _label(parent: Node, value: String, size: int = 20, tint: Color = Color("#e8e3d5")) -> Label:
	var l := Label.new()
	l.text = tr(value)
	l.add_theme_font_size_override("font_size", mini(17,size+2) if current_locale=="ko" and size<17 else size)
	if size>=18:l.add_theme_font_override("font",LocaleUI.display_font(current_locale))
	l.add_theme_color_override("font_color", tint)
	parent.add_child(l)
	return l

func _button(parent: Node, value: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = tr(value)
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 18 if current_locale=="ko" else 16)
	b.add_theme_font_override("font",LocaleUI.display_font(current_locale))
	b.add_theme_stylebox_override("normal", _panel(Color("#3c6387"),Color("#7d9cb8")))
	b.add_theme_stylebox_override("hover", _panel(Color("#4876a0"),GOLD))
	b.add_theme_stylebox_override("pressed", _panel(Color("#285078"),GOLD))
	var key:String={"진영":"flag","진영 선택":"flag","메인":"home","카드 도감":"book","덱 편성":"deck","전투 시작":"play","게임 시작":"play","순서 교환":"swap","기본 덱":"retry","다시 시도":"retry","다시 전투":"retry","내 덱":"deck","상대 덱":"enemy","일시정지":"pause","속도 1배":"speed","전장 전체":"overview","뒤로":"back","선택 슬롯 교체":"swap","인간 유닛":"shield","언데드 유닛":"enemy","주문 전체":"spell","기본 동작":"play","공격 모션":"attack","방어 모션":"shield"}.get(value,"")
	if value.ends_with("준비 중"):key="lock"
	if not key.is_empty():_set_button_icon(b,key,value)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _set_button_icon(b:Button,key:String,tip:String)->void:
	b.icon=Icons.icon(key)
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",22)
	b.tooltip_text=tr(tip)

func _metric(parent:Node,key:String,value:String,tint:Color=Color("#e8e3d5"),font_size:int=16)->Label:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",3)
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var mark:=TextureRect.new()
	mark.texture=Icons.icon(key)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size=Vector2(20,20)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var label_:=_label(row,value,font_size,tint)
	return label_

func _primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _panel(Color("#c18e48"), GOLD))
	b.add_theme_stylebox_override("hover", _panel(Color("#cf994a"), Color("#f4d69a")))

func _page() -> VBoxContainer:
	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: page.add_theme_constant_override("margin_"+edge, 12)
	add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	page.add_child(v)
	return v

func _build() -> void:
	var menu_gradient:=Gradient.new()
	menu_gradient.colors=PackedColorArray([Color("#162c47"),Color("#405e72")])
	var bg_texture:=GradientTexture2D.new()
	bg_texture.gradient=menu_gradient
	bg_texture.width=256
	bg_texture.height=256
	bg_texture.fill_from=Vector2(0,0)
	bg_texture.fill_to=Vector2(1,1)
	var bg:=TextureRect.new()
	bg.texture=bg_texture
	bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := _page()
	deck_page = root.get_parent()
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 48
	header.add_theme_constant_override("separation",10)
	root.add_child(header)
	_label(header,"삼막전쟁",20,GOLD)
	_label(header,"덱 편성",20)
	if current_locale=="ko":_button(header,"메인",_show_lobby)
	_button(header,"진영",_show_factions)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	for s in range(2):
		var b := _button(header, ["인간","언데드"][s],_switch_side.bind(s))
		b.custom_minimum_size.x=104
		side_buttons.append(b)
	_button(header,"카드 도감",_open_catalog)
	status=_label(header,"",16,GOLD)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",10)
	root.add_child(columns)
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio=2.75
	left_panel.add_theme_stylebox_override("panel",_panel(PANEL,Color("#8da7bd")))
	columns.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation",7)
	left_panel.add_child(left)
	for act in range(3):
		var row:=HBoxContainer.new()
		row.size_flags_vertical=Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation",7)
		left.add_child(row)
		var act_box:=PanelContainer.new()
		act_box.custom_minimum_size.x=110
		act_box.add_theme_stylebox_override("panel",_panel(Color("#315474"),Color("#d5ba7e")))
		row.add_child(act_box)
		var badge_center:=CenterContainer.new()
		act_box.add_child(badge_center)
		var badge_column:=VBoxContainer.new()
		badge_column.add_theme_constant_override("separation",3)
		badge_center.add_child(badge_column)
		var act_number:=_label(badge_column,tr("%d막")%(act+1),18,GOLD)
		act_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var act_label:=_label(badge_column,["전열 구축","전력 증강","결전"][act],15,Color("#fff1d6"))
		act_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var mark:=TextureRect.new()
		mark.texture=load("res://assets/ui/act_%s.svg"%["one","two","three"][act]) as Texture2D
		mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size=Vector2(32,32)
		badge_column.add_child(mark)

		for k in range(5):
			var slot := CardTile.new()
			slot.custom_minimum_size=Vector2(102,120)
			slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical=Control.SIZE_EXPAND_FILL
			slot.pressed.connect(_select_slot.bind(act*5+k))
			row.add_child(slot)
			slot.build()
			slots.append(slot)
	var right_panel:=PanelContainer.new()
	right_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio=1.0
	right_panel.custom_minimum_size.x=312
	right_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	columns.add_child(right_panel)
	var right:=VBoxContainer.new()
	right.add_theme_constant_override("separation",5)
	right_panel.add_child(right)
	_label(right,"카드 정보 · 원화 터치 상세",15,GOLD)
	selected_tile=CardTile.new()
	selected_tile.custom_minimum_size=Vector2(0,138)
	selected_tile.size_flags_vertical=Control.SIZE_EXPAND_FILL
	selected_tile.pressed.connect(func(): _open_card_detail(str(decks[side][selected]), "deck"))
	selected_tile.add_theme_stylebox_override("normal",_panel(Color("#2b4865"),GOLD))
	right.add_child(selected_tile)
	selected_tile.build()
	card_role=_label(right,"",14,GOLD)
	card_role.hide()
	card_stats=_label(right,"",15)
	deck_metrics=HBoxContainer.new()
	deck_metrics.add_theme_constant_override("separation",3)
	right.add_child(deck_metrics)
	for spec in [["heart","체력"],["attack","공격"],["troops","병력"]]:
		deck_metric_values.append(_metric(deck_metrics,spec[0],spec[1],Color("#e4eaf1"),13))
	card_effect=_label(right,"",14)
	card_effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_effect.custom_minimum_size.y=42
	detail=_label(right,"",14,Color("#a8b5c6"))
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	replace_button=_button(right,"선택 슬롯 교체",_open_replacement)
	replace_button.custom_minimum_size.y=54
	_set_button_icon(replace_button,"swap","선택 슬롯 카드 교체")
	replace_button.add_theme_font_size_override("font_size",18)
	_primary(replace_button)
	var edit:=HBoxContainer.new()
	right.add_child(edit)
	swap_button=_button(edit,"순서 교환",_begin_swap)
	swap_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	leader_button=_button(edit,"리더",_open_leaders)
	leader_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	reset_deck_button=_button(edit,"기본 덱",_reset_deck)
	reset_deck_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var footer:=HBoxContainer.new()
	root.add_child(footer)
	model_status=_label(footer,"",14,Color("#a8b5c6"))
	model_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	start_button=_button(footer,"전투 시작",_start)
	start_button.custom_minimum_size.x=248
	start_button.add_theme_font_size_override("font_size",18)
	_primary(start_button)
	_build_battle()
	_build_catalog()
	_build_card_detail()
	_build_title()
	_build_loading()
	_build_factions()
	_build_results()
	_build_lobby()

func _menu_background(parent:Control)->TextureRect:
	var picture:=TextureRect.new()
	picture.texture=load("res://assets/menu/title_background.webp") as Texture2D
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return picture

func _menu_veil(parent:Control,vertical:bool)->void:
	var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.0,0.42,0.76,1.0])
	if vertical:
		g.colors=PackedColorArray([Color(0.03,0.06,0.1,0.08),Color(0.03,0.06,0.1,0.12),Color(0.03,0.06,0.1,0.60),Color(0.03,0.06,0.1,0.85)])
	else:
		g.colors=PackedColorArray([Color(0.02,0.04,0.08,0.65),Color(0.02,0.04,0.08,0.40),Color(0.02,0.04,0.08,0.06),Color(0.02,0.04,0.08,0.03)])
	var tex:=GradientTexture2D.new()
	tex.gradient=g
	tex.width=256
	tex.height=256
	tex.fill_from=Vector2(0.5,0.0) if vertical else Vector2(0,0.5)
	tex.fill_to=Vector2(0.5,1.0) if vertical else Vector2(1,0.5)
	var veil:=TextureRect.new()
	veil.texture=tex
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_title()->void:
	title_page=Control.new()
	add_child(title_page)
	title_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_background=_menu_background(title_page)
	_menu_veil(title_page,false)
	var left:=VBoxContainer.new()
	left.position=Vector2(62,20)
	left.custom_minimum_size.x=430
	left.add_theme_constant_override("separation",8)
	title_page.add_child(left)
	var insignia:=TextureRect.new()
	insignia.texture=load("res://assets/menu/icon.svg") as Texture2D
	insignia.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	insignia.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insignia.custom_minimum_size=Vector2(76,76)
	insignia.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	left.add_child(insignia)
	_label(left,"THREE ACT WAR",19,GOLD)
	var game_logo:=_label(left,"삼막전쟁",46 if current_locale=="en" else (66 if current_locale=="ko" else 58),Color("#f8e7c6"))
	game_logo.add_theme_color_override("font_shadow_color",Color("#1b1310"))
	game_logo.add_theme_constant_override("shadow_offset_x",2)
	game_logo.add_theme_constant_override("shadow_offset_y",4)
	game_logo.add_theme_color_override("font_outline_color",Color("#6b462a"))
	game_logo.add_theme_constant_override("outline_size",3)
	var line:=ColorRect.new()
	line.color=GOLD
	line.custom_minimum_size=Vector2(380,2)
	left.add_child(line)
	_label(left,"세 번의 전장, 하나의 승리",22,Color("#efe7d8"))
	_label(left,"15장 편성 · 90초 자동 전투",18,Color("#dbe6f3"))
	var gap:=Control.new()
	gap.custom_minimum_size.y=16
	left.add_child(gap)
	title_start=_button(left,"게임 시작",_begin_loading)
	title_start.custom_minimum_size=Vector2(340,66)
	title_start.add_theme_font_size_override("font_size",24)
	title_start.add_theme_color_override("font_color",Color("#21190e"))
	title_start.add_theme_color_override("font_hover_color",Color("#21190e"))
	title_start.add_theme_stylebox_override("normal",_panel(Color("#d4a75d"),Color("#ffedb1")))
	title_start.add_theme_stylebox_override("hover",_panel(Color("#edc57f"),Color("#ffedb1")))
	var langs:=HBoxContainer.new()
	langs.add_theme_constant_override("separation",4)
	left.add_child(langs)
	for i in range(LocaleUI.LANGS.size()):
		var language:=_button(langs,LocaleUI.TITLES[i],_choose_language.bind(LocaleUI.LANGS[i]))
		language.custom_minimum_size=Vector2(100,44)
		language.add_theme_font_override("font",LocaleUI.font(LocaleUI.LANGS[i]))
		language.add_theme_font_size_override("font_size",14)
		language.modulate=GOLD if current_locale==LocaleUI.LANGS[i] else Color.WHITE
		language_buttons.append(language)
	_label(left,"개발 중인 테스트 버전",14,Color("#d9e2ef"))
	var footer:=_label(title_page,"삼막전쟁  /  오프라인 전투 프로토타입",14,Color("#e0d5bf"))
	footer.position=Vector2(62,668)

func _choose_language(locale:String)->void:
	if running or loading or locale==current_locale:return
	if not LocaleUI.save(locale):return
	Engine.set_meta("triwar_locale_decks",decks.duplicate(true))
	Engine.set_meta("triwar_locale_side",side)
	get_tree().reload_current_scene()

func _build_loading()->void:
	loading_page=Control.new()
	add_child(loading_page)
	loading_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_background(loading_page)
	_menu_veil(loading_page,true)
	var pane:=PanelContainer.new()
	pane.position=Vector2(245,492)
	pane.custom_minimum_size=Vector2(790,170)
	pane.add_theme_stylebox_override("panel",_panel(Color("#263e58"),GOLD))
	loading_page.add_child(pane)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	pane.add_child(box)
	var heading:=_label(box,"전장을 준비합니다",24,GOLD)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	load_status=_label(box,"카드 리소스 불러오는 중",18)
	load_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	load_bar=ProgressBar.new()
	load_bar.custom_minimum_size.y=24
	load_bar.show_percentage=false
	load_bar.max_value=Cards.CARDS.size()
	var fill:=StyleBoxFlat.new()
	fill.bg_color=GOLD
	fill.set_corner_radius_all(4)
	load_bar.add_theme_stylebox_override("fill",fill)
	load_bar.add_theme_stylebox_override("background",_panel(Color("#26354a"),Color("#53677c")))
	box.add_child(load_bar)
	var tip:=_label(box,"3막마다 편성한 5장의 카드가 전장에 투입됩니다.",16,Color("#c5d2e4"))
	tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	load_retry=_button(box,"다시 시도",_begin_loading)
	load_retry.hide()
	loading_page.hide()

func _show_title()->void:
	if running or loading:return
	lobby_page.hide()
	deck_page.hide(); battle_page.hide(); catalog_page.hide(); card_detail_page.hide()
	faction_page.hide(); results_page.hide()
	loading_page.hide()
	title_page.show()

func _begin_loading()->void:
	if loading:return
	title_page.hide()
	loading_page.show()
	load_retry.hide()
	load_pending.clear()
	load_failed.clear()
	load_done=0
	load_total=Cards.CARDS.size()
	load_screen_frames=0
	load_bar.value=0
	loading=true
	for id:String in Cards.CARDS:
		if art_cache.get(id) is Texture2D:
			load_done+=1
			continue
		art_cache.erase(id)
		var path:=CARD_ART_ROOT+id+".webp"
		var request:=ResourceLoader.load_threaded_request(path,"Texture2D")
		if request==OK:load_pending[id]=path
		else:load_failed.append(id)
	load_bar.value=load_done
	load_status.text=tr("카드 준비 %d / %d    ·    %d%%")%[load_done,load_total,int(100.0*load_done/maxi(1,load_total))]

func _poll_loading()->void:
	# Each iteration samples native asynchronous resource status, not a timer-based percentage.
	load_screen_frames+=1
	for id:String in load_pending.keys():
		var path:String=load_pending[id]
		var status_:=ResourceLoader.load_threaded_get_status(path)
		if status_==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status_==ResourceLoader.THREAD_LOAD_LOADED:
			var tex:=ResourceLoader.load_threaded_get(path) as Texture2D
			if tex!=null:
				art_cache[id]=tex
				load_done+=1
			else:load_failed.append(id)
		else:load_failed.append(id)
		load_pending.erase(id)
	load_bar.value=load_done
	load_status.text=tr("카드 준비 %d / %d    ·    %d%%")%[load_done,load_total,int(100.0*load_done/maxi(1,load_total))]
	if not load_pending.is_empty() or load_screen_frames<2:return
	loading=false
	if not load_failed.is_empty():
		load_status.text=tr("불러오기 실패 %d종 · 다시 시도")%load_failed.size()
		load_retry.show()
		return
	_refresh_deck()
	loading_page.hide()
	if current_locale=="ko":_show_lobby()
	else:_show_factions()

func _build_factions()->void:
	var root:=_page()
	faction_page=root.get_parent()
	var header:=HBoxContainer.new()
	root.add_child(header)
	_label(header,"삼막전쟁 · 진영 선택",26,GOLD)
	var gap:=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	_button(header,"메인",_return_to_main)
	_label(root,"전장에 함께할 진영을 선택하세요",18,Color("#dce5ef"))
	var choices:=HBoxContainer.new()
	choices.size_flags_vertical=Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation",12)
	root.add_child(choices)
	for f in range(2):
		var pane:=PanelContainer.new()
		pane.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pane.add_theme_stylebox_override("panel",_panel(Color("#29445f") if f==0 else Color("#244945"),SIDE_COLOR[f]))
		choices.add_child(pane)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		pane.add_child(row)
		var art:=TextureRect.new()
		art.custom_minimum_size=Vector2(220,300)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size_flags_vertical=Control.SIZE_EXPAND_FILL
		row.add_child(art)
		faction_art.append(art)
		var box:=VBoxContainer.new()
		box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation",10)
		row.add_child(box)
		var top:=Control.new()
		top.size_flags_vertical=Control.SIZE_EXPAND_FILL
		box.add_child(top)
		_label(box,["인간","언데드"][f],36,SIDE_COLOR[f])
		var roles:=HBoxContainer.new()
		box.add_child(roles)
		var faction_roles:Array=[["shield","수호"],["flag","지휘"],["heart","치유"]] if f==0 else [["retry","부활"],["spell","역병"],["power","영혼"]]
		for spec in faction_roles:_metric(roles,spec[0],spec[1],GOLD,16)
		var count:=0
		for id in Cards.CARDS:
			if Cards.CARDS[id][0]==f and int(Cards.CARDS[id][4])>0:count+=1
		_label(box,tr("%d종 유닛 · 15장 기본 덱")%count,15,Color("#c7d6e4"))
		var choose:=_button(box,"진영 선택",_select_faction.bind(f))
		choose.custom_minimum_size.y=58
		choose.add_theme_stylebox_override("normal",_panel(Color("#345f83") if f==0 else Color("#326b60"),SIDE_COLOR[f]))
		faction_buttons.append(choose)
		var bottom:=Control.new()
		bottom.size_flags_vertical=Control.SIZE_EXPAND_FILL
		box.add_child(bottom)
	var locked:=HBoxContainer.new()
	locked.add_theme_constant_override("separation",8)
	root.add_child(locked)
	for name_ in ["엘프","드워프","야수","악마"]:
		var disabled:=_button(locked,tr(name_)+tr(" · 준비 중"),func():pass)
		_set_button_icon(disabled,"lock",tr("준비 중"))
		disabled.disabled=true
		disabled.custom_minimum_size.y=62
		disabled.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		disabled.add_theme_stylebox_override("disabled",_panel(Color("#22364c"),Color("#57687a")))
		faction_locked.append(disabled)
	_label(root,"현재 인간·언데드 전투 가능 · 나머지 네 진영은 개발 예정",14,Color("#a8b5c6"))
	faction_page.hide()

func _show_factions()->void:
	if running or loading:return
	lobby_page.hide()
	title_page.hide();loading_page.hide();deck_page.hide();battle_page.hide()
	catalog_page.hide();card_detail_page.hide();results_page.hide()
	for f in range(2):
		faction_art[f].texture=_card_art(["leon","morden"][f])
	faction_page.show()

func _select_faction(f:int)->void:
	if running or loading or f not in [0,1]:return
	_switch_side(f)
	lobby_page.hide()
	faction_page.hide()
	deck_page.show()

func _return_to_main()->void:
	if current_locale=="ko":_show_lobby()
	else:_show_title()

func _build_lobby()->void:
	var root:=_page()
	lobby_page=root.get_parent()
	var header:=HBoxContainer.new()
	header.custom_minimum_size.y=52
	root.add_child(header)
	_label(header,"삼막전쟁",26,GOLD)
	var gap:=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	_label(header,"개발 중인 테스트 버전",16,Color("#c4d1dd"))
	_button(header,"뒤로",_show_title)
	var main:=HBoxContainer.new()
	main.add_theme_constant_override("separation",14)
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(main)
	var art_panel:=PanelContainer.new()
	art_panel.custom_minimum_size.x=360
	art_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	art_panel.size_flags_stretch_ratio=0.85
	art_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	main.add_child(art_panel)
	var art_box:=VBoxContainer.new()
	art_panel.add_child(art_box)
	lobby_faction=_label(art_box,"",28,GOLD)
	lobby_faction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	lobby_art=TextureRect.new()
	lobby_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	lobby_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lobby_art.size_flags_vertical=Control.SIZE_EXPAND_FILL
	art_box.add_child(lobby_art)
	var caption:=_label(art_box,"진영 대표 원화",14,Color("#c5d2e4"))
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions:=PanelContainer.new()
	actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.size_flags_stretch_ratio=1.55
	actions.add_theme_stylebox_override("panel",_panel(PANEL,Color("#8298ae")))
	main.add_child(actions)
	var menu:=VBoxContainer.new()
	menu.add_theme_constant_override("separation",12)
	actions.add_child(menu)
	var heading:=_label(menu,"전투 준비",30,GOLD)
	var summary:=HBoxContainer.new()
	menu.add_child(summary)
	_metric(summary,"clock","%d초"%int(Battle.TICKS*Battle.STEP),GOLD,18)
	_metric(summary,"flag","3막",GOLD,18)
	lobby_card_count=_metric(summary,"deck","",GOLD,18)
	lobby_deck_status=_label(menu,"",18,Color("#f2e9d6"))
	lobby_deck_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var acts:=HBoxContainer.new()
	acts.add_theme_constant_override("separation",8)
	menu.add_child(acts)
	for i in range(3):
		var act:=PanelContainer.new()
		act.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		act.custom_minimum_size.y=100
		act.add_theme_stylebox_override("panel",_panel(Color("#34516c"),Color("#7996b2")))
		acts.add_child(act)
		var act_box:=VBoxContainer.new()
		act_box.add_theme_constant_override("separation",3)
		act.add_child(act_box)
		var icon:=TextureRect.new()
		icon.texture=load("res://assets/ui/act_%s.svg"%["one","two","three"][i])
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(30,30)
		act_box.add_child(icon)
		var title:=_label(act_box,tr("%d막")%(i+1)+" · "+str(int(Battle.TICKS*Battle.STEP/3))+"초",18,GOLD)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var role:=_label(act_box,["전열 구축","전력 증강","결전"][i],15)
		role.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	menu.add_child(spacer)
	lobby_battle=_button(menu,"전투 시작",_start)
	lobby_battle.custom_minimum_size.y=92
	lobby_battle.add_theme_font_size_override("font_size",27)
	_primary(lobby_battle)
	var secondary:=HBoxContainer.new()
	secondary.add_theme_constant_override("separation",10)
	menu.add_child(secondary)
	lobby_factions=_button(secondary,"진영 선택",_show_factions)
	lobby_deck=_button(secondary,"덱 편성",_lobby_open_deck)
	lobby_catalog=_button(secondary,"카드 도감",_lobby_open_catalog)
	for button in [lobby_factions,lobby_deck,lobby_catalog]:
		button.custom_minimum_size.y=76
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",20)
	var lower:=HBoxContainer.new()
	lower.add_theme_constant_override("separation",10)
	root.add_child(lower)
	for name_ in ["리더","캠페인","연구소","상점"]:
		var button:=_button(lower,name_+" · 준비 중",func():pass)
		button.custom_minimum_size.y=66
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if name_=="리더":
			button.text=name_
			button.pressed.connect(_open_leaders)
			lobby_leader=button
			continue
		button.disabled=true
		button.add_theme_stylebox_override("disabled",_panel(Color("#23384b"),Color("#566d82")))
		_set_button_icon(button,"lock","아직 구현되지 않은 기능")
		lobby_locked.append(button)
	lobby_page.hide()

func _show_lobby()->void:
	if running or loading:return
	if current_locale!="ko":
		_show_factions()
		return
	title_page.hide();loading_page.hide();deck_page.hide();battle_page.hide()
	catalog_page.hide();card_detail_page.hide();results_page.hide();faction_page.hide()
	lobby_return_to_catalog=false
	var cost:=0
	for id in decks[side]:cost+=int(Cards.CARDS[id][2])
	lobby_art.texture=_card_art(["leon","morden"][side])
	lobby_faction.text=tr(["인간","언데드"][side])
	lobby_faction.modulate=SIDE_COLOR[side]
	lobby_card_count.text="%d종"%Cards.CARDS.size()
	var error:=Cards.validate(decks[side],side)
	var other:=Cards.validate(decks[1-side],1-side)
	lobby_battle.disabled=not error.is_empty() or not other.is_empty()
	lobby_deck_status.text=tr("15/15  ·  비용 %d/90")%cost+"   |   "+(tr("편성 가능") if not lobby_battle.disabled else (tr(error) if not error.is_empty() else tr("상대 덱")+": "+tr(other)))
	lobby_page.show()

func _open_leaders()->void: # 리더는 덱 밖에서 종족마다 한 명 고른다
	if running or loading:return
	if leader_page==null:
		leader_page=LeaderPage.new()
		add_child(leader_page)
		leader_page.build(theme,_panel,_primary)
		leader_page.closed.connect(_close_leaders)
	var from_lobby:=lobby_page.visible
	leader_page.set_meta("lobby",from_lobby)
	lobby_page.hide();deck_page.hide()
	leader_page.open(side)

func _close_leaders()->void:
	leader_page.hide()
	if bool(leader_page.get_meta("lobby",false)):_show_lobby()
	else:
		_refresh_deck();deck_page.show()

func _lobby_open_deck()->void:
	if running or loading:return
	lobby_page.hide()
	_refresh_deck()
	deck_page.show()

func _lobby_open_catalog()->void:
	if running or loading:return
	lobby_return_to_catalog=true
	_show_catalog(false)

func _build_results()->void:
	var root:=_page()
	results_page=root.get_parent()
	var header:=HBoxContainer.new()
	root.add_child(header)
	_label(header,"삼막전쟁 · 전투 결과",26,GOLD)
	var header_space:=Control.new()
	header_space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(header_space)
	_label(header,"막마다 1점 · 먼저 2점이면 승리",16,Color("#a8b5c6"))
	var body:=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	root.add_child(body)
	var left:=VBoxContainer.new()
	left.custom_minimum_size.x=450
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=0.85
	left.add_theme_constant_override("separation",8)
	body.add_child(left)
	var outcome:=PanelContainer.new()
	outcome.size_flags_vertical=Control.SIZE_EXPAND_FILL
	outcome.add_theme_stylebox_override("panel",_panel(Color("#32465d"),GOLD))
	left.add_child(outcome)
	var outcome_box:=VBoxContainer.new()
	outcome.add_child(outcome_box)
	final_title=_label(outcome_box,"전투 종료",32,GOLD)
	final_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	final_summary=_label(outcome_box,"",16)
	final_summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	final_hero=TextureRect.new()
	final_hero.custom_minimum_size=Vector2(140,118)
	final_hero.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	final_hero.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	final_hero.size_flags_vertical=Control.SIZE_EXPAND_FILL
	final_hero.mouse_filter=Control.MOUSE_FILTER_IGNORE
	outcome_box.add_child(final_hero)
	var art_note:=_label(outcome_box,"진영 대표 원화",13,Color("#b9c8d7"))
	art_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var scores:=HBoxContainer.new()
	scores.add_theme_constant_override("separation",12)
	left.add_child(scores)
	for f in range(2):
		var pane:=PanelContainer.new()
		pane.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pane.add_theme_stylebox_override("panel",_panel(Color("#29445f") if f==0 else Color("#234840"),SIDE_COLOR[f]))
		scores.add_child(pane)
		var box:=VBoxContainer.new()
		pane.add_child(box)
		var name_:=_label(box,["인간","언데드"][f],20,SIDE_COLOR[f])
		name_.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var score_:=_label(box,"",28)
		score_.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		final_scores.append(score_)
		var alive_:=_label(box,"",15,Color("#d1deeb"))
		alive_.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		final_alive.append(alive_)
	var board:=PanelContainer.new()
	board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	board.size_flags_stretch_ratio=1.15
	board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel",_panel(PANEL,Color("#7391ac")))
	body.add_child(board)
	var record:=VBoxContainer.new()
	record.add_theme_constant_override("separation",6)
	board.add_child(record)
	_label(record,"막별 전력 기록",19,GOLD)
	var stage_row:=VBoxContainer.new()
	stage_row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation",8)
	record.add_child(stage_row)
	for i in range(3):
		var stage:=PanelContainer.new()
		stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
		stage.add_theme_stylebox_override("panel",_panel(Color("#304c67"),Color("#627f97")))
		stage_row.add_child(stage)
		var summary_box:=VBoxContainer.new()
		summary_box.add_theme_constant_override("separation",6)
		stage.add_child(summary_box)
		var filler:=Control.new()
		filler.size_flags_vertical=Control.SIZE_EXPAND_FILL
		summary_box.add_child(filler)
		var label_:=_label(summary_box,"",18)
		label_.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label_.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		final_stages.append(label_)
		var meters:=HBoxContainer.new()
		meters.add_theme_constant_override("separation",12)
		summary_box.add_child(meters)
		for f in range(2):
			var meter:=_score_meter(meters,SIDE_COLOR[f])
			meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			meter.custom_minimum_size.y=12
			if f==0:final_stage_human.append(meter)
			else:final_stage_undead.append(meter)
		var end_fill:=Control.new()
		end_fill.size_flags_vertical=Control.SIZE_EXPAND_FILL
		summary_box.add_child(end_fill)
	_label(record,"전력 = 생존 병력 체력 + 보호막의 절반",14,Color("#b9c8d7"))
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	root.add_child(actions)
	final_factions=_button(actions,"진영 선택",_result_to_factions)
	final_deck=_button(actions,"덱 편성",_reset_battle)
	final_rematch=_button(actions,"다시 전투",_rematch)
	for b in [final_factions,final_deck,final_rematch]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=58
	_primary(final_rematch)
	results_page.hide()

func _show_results()->void:
	if not battle.finished or battle.stages.size()<2 or battle.stages.size()>3:return
	var report:=battle.result()
	var winner:String=report.winner
	var player:String=["인간","언데드"][side]
	final_title.text=tr("무승부" if winner=="무승부" else ("승리" if winner==player else "패배"))
	final_title.add_theme_color_override("font_color",GOLD if winner==player or winner=="무승부" else Color("#f1b2a5"))
	final_summary.text=tr("%s 진영 · %s · %d초 종료")%[tr(player),tr("무승부") if winner=="무승부" else tr("%s 승리")%tr(winner),int(report.seconds)]
	final_summary.text+=" · %d:%d"%[int(report.match_points[0]),int(report.match_points[1])]
	if bool(report.get("tie_break_candidate",false)):final_summary.text+=" · "+tr("전력 판정")
	final_hero.texture=_card_art("leon" if winner=="인간" else ("morden" if winner=="언데드" else ["leon","morden"][side]))
	var vals: Array=[report.human,report.undead]
	for f in range(2):
		final_scores[f].text=tr("전력 %.0f")%vals[f]
		final_alive[f].text=tr("생존 %d명")%battle.alive(f).size()
	for i in range(3):
		var played:bool=i<report.stages.size()
		(final_stages[i].get_parent().get_parent() as CanvasItem).visible=played
		if not played:
			final_stages[i].text="";final_stage_human[i].value=0;final_stage_undead[i].value=0
			continue
		var st:Dictionary=report.stages[i]
		final_stages[i].text=tr("%d막  ·  인간 전력 %.0f  :  언데드 전력 %.0f")%[i+1,st.human,st.undead]
		final_stages[i].add_theme_color_override("font_color",Color.WHITE if int(st.get("act_winner",-1))<0 else SIDE_COLOR[int(st.act_winner)])
		var max_power:=maxf(1.0,maxf(st.human,st.undead))
		final_stage_human[i].value=100.0*st.human/max_power
		final_stage_undead[i].value=100.0*st.undead/max_power
	battle_page.hide()
	results_page.show()

func _result_to_factions()->void:
	_reset_battle()
	_show_factions()

func _rematch()->void:
	_reset_battle()
	_start()

func _score_meter(parent:Node,tint:Color)->ProgressBar:
	var m:=ProgressBar.new()
	m.show_percentage=false
	m.custom_minimum_size.y=8
	var fill:=StyleBoxFlat.new()
	fill.bg_color=tint
	fill.set_corner_radius_all(3)
	m.add_theme_stylebox_override("fill",fill)
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("#27394d")
	track.set_corner_radius_all(3)
	m.add_theme_stylebox_override("background",track)
	parent.add_child(m)
	return m

func _hud_panel(bg:Color,edge:Color,opacity:float=0.70)->StyleBoxFlat:
	var shade:=bg
	shade.a=opacity
	var border:=edge
	border.a=0.73
	var style:=_panel(shade,border)
	style.set_border_width_all(1)
	style.shadow_size=0
	return style

func _hud_button(b:Button)->void:
	b.add_theme_stylebox_override("normal",_hud_panel(Color("#22354a"),Color("#a7bbcc"),0.40))
	b.add_theme_stylebox_override("hover",_hud_panel(Color("#416481"),GOLD,0.84))
	b.add_theme_stylebox_override("pressed",_hud_panel(Color("#294f73"),GOLD,0.82))
	b.add_theme_color_override("font_outline_color",Color("#101927"))
	b.add_theme_constant_override("outline_size",3)

func _cinema_veil(parent:Control)->void:
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,0.13,0.26,0.73,0.86,1.0])
	battle_gradient=gradient
	gradient.colors=PackedColorArray([Color(0.018,0.035,0.065,0.76),Color(0.018,0.035,0.065,0.45),Color(0.018,0.035,0.065,0),Color(0.018,0.035,0.065,0),Color(0.018,0.035,0.065,0.42),Color(0.018,0.035,0.065,0.73)])
	var gradient_texture:=GradientTexture2D.new()
	gradient_texture.gradient=gradient
	gradient_texture.width=32
	gradient_texture.height=256
	gradient_texture.fill_from=Vector2(0.5,0)
	gradient_texture.fill_to=Vector2(0.5,1)
	var veil:=TextureRect.new()
	battle_veil=veil
	veil.texture=gradient_texture
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_battle() -> void:
	# Full-bleed battlefield: native 3D viewport occupies the complete landscape
	# canvas. HUD floats over it; there is no opaque arena frame or layout gutter.
	battle_page=Control.new()
	add_child(battle_page)
	battle_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena_container=SubViewportContainer.new()
	arena_container.stretch=true
	arena_container.stretch_shrink=1
	arena_container.mouse_filter=Control.MOUSE_FILTER_IGNORE
	battle_page.add_child(arena_container)
	arena_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport:=SubViewport.new()
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	arena_container.add_child(viewport)
	arena=ArenaView.new()
	viewport.add_child(arena)
	_cinema_veil(battle_page)
	var overlay:=MarginContainer.new()
	battle_overlay=overlay
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	battle_page.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:overlay.add_theme_constant_override("margin_"+edge,12)
	var root:=VBoxContainer.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation",5)
	overlay.add_child(root)
	# Compact match scoreboard. Keep all three act indicators together, without
	# the old full-width stack of bars and stage panels.
	var header_center:=CenterContainer.new()
	header_center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(header_center)
	var header:=HBoxContainer.new()
	battle_header=header
	header.add_theme_constant_override("separation",18)
	header_center.add_child(header)
	var left_score:=VBoxContainer.new()
	left_score.custom_minimum_size.x=260
	left_score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left_score.add_theme_constant_override("separation",1)
	header.add_child(left_score)
	_label(left_score,"인간",17,SIDE_COLOR[0])
	var hm:=HBoxContainer.new()
	hm.add_theme_constant_override("separation",7)
	left_score.add_child(hm)
	human_score=_metric(hm,"power","전력 0",SIDE_COLOR[0],15)
	human_troops=_metric(hm,"troops","병력 0명",SIDE_COLOR[0],15)
	score_bars.append(_score_meter(left_score,SIDE_COLOR[0]))
	var middle:=VBoxContainer.new()
	middle.custom_minimum_size.x=260
	middle.add_theme_constant_override("separation",3)
	header.add_child(middle)
	clock=_label(middle,"1막 · 00초 / 90",22,GOLD)
	clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var stages:=HBoxContainer.new()
	battle_stages=stages
	stages.add_theme_constant_override("separation",4)
	middle.add_child(stages)
	for i in range(3):
		var p:=PanelContainer.new()
		p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
		stages.add_child(p)
		var l:=_label(p,tr("%d막 —")%(i+1),13,GOLD)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stage_stats.append(l)
		stage_panels.append(p)
	progress=_score_meter(middle,GOLD)
	progress.max_value=90
	progress.custom_minimum_size.y=4
	var right_score:=VBoxContainer.new()
	right_score.custom_minimum_size.x=260
	right_score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right_score.add_theme_constant_override("separation",1)
	header.add_child(right_score)
	var uname:=_label(right_score,"언데드",17,SIDE_COLOR[1])
	uname.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var um:=HBoxContainer.new()
	um.add_theme_constant_override("separation",7)
	right_score.add_child(um)
	undead_score=_metric(um,"power","전력 0",SIDE_COLOR[1],15)
	undead_troops=_metric(um,"troops","병력 0명",SIDE_COLOR[1],15)
	score_bars.append(_score_meter(right_score,SIDE_COLOR[1]))
	var air:=Control.new()
	air.mouse_filter=Control.MOUSE_FILTER_IGNORE
	air.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(air)
	battle_subtitle=_label(root,"",21,Color("#fff3d9"))
	battle_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	battle_subtitle.hide()
	var status_row:=HBoxContainer.new()
	battle_status_row=status_row
	status_row.add_theme_constant_override("separation",8)
	root.add_child(status_row)
	result_label=_label(status_row,"전투 준비",15,GOLD)
	_label(status_row,"· 모델 적용 대기",12,Color("#a8b5c6"))
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status_row.add_child(spacer)
	log_text=_label(status_row,"아직 기록 없음",13)
	log_text.custom_minimum_size.x=390
	log_text.clip_text=true
	log_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	log_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# One command rail; five portrait-first cards remain readable without
	# forcing a very wide crop of the original vertical card illustration.
	var command_center:=CenterContainer.new()
	command_center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(command_center)
	var deck_header:=HBoxContainer.new()
	battle_command_rail=deck_header
	deck_header.add_theme_constant_override("separation",6)
	command_center.add_child(deck_header)
	for i in range(2):
		var tab:=_button(deck_header,["내 덱","상대 덱"][i],_tap_battle_deck.bind(i==1))
		tab.custom_minimum_size=Vector2(108,44)
		battle_deck_tabs.append(tab)
	active_act_label=_label(deck_header,"현재 막 카드",14,GOLD)
	cinema_button=_button(deck_header,"접기",_toggle_cinema)
	cinema_button.custom_minimum_size=Vector2(82,44)
	_set_button_icon(cinema_button,"back","카드와 전투 기록 접기")
	pause_button=_button(deck_header,"일시정지",_toggle_pause)
	pause_button.text=tr("정지")
	pause_button.custom_minimum_size.x=88
	pause_button.disabled=true
	speed_button=_button(deck_header,"속도 1배",_toggle_speed)
	speed_button.text=tr("1배")
	speed_button.custom_minimum_size.x=83
	camera_button=_button(deck_header,"전장 전체",_toggle_camera)
	camera_button.text=tr("전체")
	camera_button.custom_minimum_size.x=90
	battle_back=_button(deck_header,"덱 편성",_reset_battle)
	battle_back.custom_minimum_size.x=100
	controls_button=_button(deck_header,"조작",_toggle_controls)
	controls_button.custom_minimum_size=Vector2(86,44)
	_set_button_icon(controls_button,"controls","추가 조작 펼치기")
	only_battle_button=_button(deck_header,"전장만" if current_locale=="ko" else "전장 전체",_set_pure_battle.bind(true))
	only_battle_button.custom_minimum_size=Vector2(92,44)
	_set_button_icon(only_battle_button,"overview","전장만" if current_locale=="ko" else "전장 전체")
	# Optional original-only SFX audition, tucked into existing extra controls.
	sfx_button = _button(deck_header, "효과음 OFF" if current_locale=="ko" else "SFX OFF", _toggle_sfx_preview)
	sfx_button.custom_minimum_size = Vector2(128,44)
	sfx_button.tooltip_text = "원본 효과음 시험 (대사 없음)" if current_locale=="ko" else "Original SFX preview (no speech)"
	sfx_button.hide()
	_hud_button(sfx_button)
	for b in [battle_deck_tabs[0],battle_deck_tabs[1],pause_button,speed_button,camera_button,battle_back,cinema_button,controls_button,only_battle_button]:_hud_button(b)
	var card_center:=CenterContainer.new()
	card_center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(card_center)
	var row:=HBoxContainer.new()
	battle_card_row=row
	row.add_theme_constant_override("separation",5)
	card_center.add_child(row)
	for i in range(5):
		var tile:=CardTile.new()
		tile.compact_battle=true
		tile.custom_minimum_size=Vector2(184,78)
		tile.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_theme_stylebox_override("normal",_hud_panel(Color("#22364c"),Color("#91a9c0"),0.38))
		row.add_child(tile)
		tile.build()
		active_cards.append(tile)
	restore_hud_button=_button(battle_page,"UI 보기" if current_locale=="ko" else "조작",_set_pure_battle.bind(false))
	restore_hud_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	restore_hud_button.offset_left=-112
	restore_hud_button.offset_right=-12
	restore_hud_button.offset_top=-56
	restore_hud_button.offset_bottom=-12
	_set_button_icon(restore_hud_button,"controls","UI 보기" if current_locale=="ko" else "조작")
	_hud_button(restore_hud_button)
	restore_hud_button.hide()
	for node in root.find_children("*","Label",true,false):
		node.add_theme_color_override("font_outline_color",Color("#101927"))
		node.add_theme_constant_override("outline_size",3)
	battle_page.hide()

func _update_hud_veil()->void:
	# Local edge shading only. Keep the central battlefield entirely transparent.
	battle_gradient.offsets=PackedFloat32Array([0.0,0.07,0.15,0.91,0.97,1.0] if cinema_mode and not controls_open else [0.0,0.09,0.18,0.80,0.92,1.0])
	battle_gradient.colors=PackedColorArray([Color(0.018,0.035,0.065,0.42),Color(0.018,0.035,0.065,0.22),Color(0.018,0.035,0.065,0),Color(0.018,0.035,0.065,0),Color(0.018,0.035,0.065,0.18),Color(0.018,0.035,0.065,0.43)])
	battle_veil.visible=not pure_battle

func _set_pure_battle(enabled:bool)->void:
	pure_battle=enabled
	if enabled:
		_set_cinema(true)
		_set_controls(false)
	battle_overlay.visible=not enabled
	restore_hud_button.visible=enabled
	_update_hud_veil()

func _set_cinema(folded:bool)->void:
	cinema_mode=folded
	battle_card_row.visible=not folded
	battle_status_row.visible=controls_open
	active_act_label.visible=not folded
	cinema_button.visible=not folded
	_update_hud_veil()
	last_act=-1
	_refresh_active_cards(_active_battle_act())

func _toggle_cinema()->void:
	_set_cinema(not cinema_mode)

func _set_controls(open_:bool)->void:
	controls_open=open_
	camera_button.visible=open_
	battle_back.visible=open_
	speed_button.visible=open_
	only_battle_button.visible=open_
	sfx_button.visible=open_
	battle_status_row.visible=open_
	battle_stages.visible=open_
	progress.visible=open_
	for bar in score_bars:bar.visible=open_
	_update_hud_veil()
	controls_button.text=tr("접기") if open_ else tr("조작")
	_set_button_icon(controls_button,"back" if open_ else "controls","추가 조작 접기" if open_ else "추가 조작 펼치기")

func _toggle_controls()->void:
	_set_controls(not controls_open)

func _toggle_sfx_preview() -> void:
	sfx_preview.set_enabled(not sfx_preview.enabled)
	if current_locale=="ko":
		sfx_button.text = "효과음 ON" if sfx_preview.enabled else "효과음 OFF"
	else:
		sfx_button.text = "SFX ON" if sfx_preview.enabled else "SFX OFF"

func _tap_battle_deck(enemy:bool)->void:
	var requested:=1-side if enemy else side
	if not cinema_mode and requested==battle_deck_side:
		_set_cinema(true)
		return
	_set_battle_deck_choice(enemy)


func _set_battle_deck_choice(enemy:bool)->void:
	# This is a read-only display toggle. It never edits either deck or the battle state.
	battle_deck_side=1-side if enemy else side
	if cinema_mode:_toggle_cinema()
	last_act=-1
	var act:=_active_battle_act()
	_refresh_active_cards(act)

func _refresh_active_cards(act:int)->void:
	if act==last_act:return
	last_act=act
	active_card_ids.clear()
	var relation:="내 덱" if battle_deck_side==side else "상대 덱"
	active_act_label.text=tr("%d막 · %s · %s")%[act+1,tr(relation),tr(["인간","언데드"][battle_deck_side])]
	for i in range(2):
		var selected_tab:bool=not cinema_mode and ((i==0)==(battle_deck_side==side))
		battle_deck_tabs[i].add_theme_stylebox_override("normal",_hud_panel(Color("#365270") if selected_tab else PANEL,GOLD if selected_tab else Color("#8298ae"),0.62 if selected_tab else 0.40))
	for i in range(5):
		var id:String=decks[battle_deck_side][act*5+i]
		active_card_ids.append(id)
		var c:Array=Cards.CARDS[id]
		active_cards[i].set_card(c,_role_text(c),_card_art(id),SIDE_COLOR[battle_deck_side])

func _build_catalog() -> void:
	var root := _page()
	catalog_page = root.get_parent()
	var header := HBoxContainer.new()
	root.add_child(header)
	catalog_title=_label(header,"삼막전쟁 · 카드 도감",25,GOLD)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	catalog_count = _label(header,"",16,GOLD)
	catalog_back=_button(header,"덱 편성",_close_catalog)
	var filters := HBoxContainer.new()
	root.add_child(filters)
	for i in range(5):
		var tab := _button(filters,["인간 유닛","언데드 유닛","인간 특수","언데드 특수","공통 특수"][i],_filter_catalog.bind(i))
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		catalog_tabs.append(tab)
	var pane := PanelContainer.new()
	pane.size_flags_vertical=Control.SIZE_EXPAND_FILL
	pane.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	root.add_child(pane)
	var center := CenterContainer.new()
	pane.add_child(center)
	var grid := GridContainer.new()
	catalog_grid=grid
	grid.custom_minimum_size=Vector2(900,474)
	grid.columns=5
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	center.add_child(grid)
	for i in range(10):
		var tile := CardTile.new()
		tile.custom_minimum_size = Vector2(160,220)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical=Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("normal",_panel(Color("#2b4865"),Color("#8298ae")))
		tile.add_theme_stylebox_override("hover",_panel(Color("#4978a0"),GOLD))
		grid.add_child(tile)
		tile.build()
		tile.pressed.connect(_catalog_select.bind(i))
		catalog_tiles.append(tile)
	catalog_footer=_label(root,"카드를 터치해 상세 보기 · 카드 그림은 3D 외형 확정 전 시안",15,Color("#a8b5c6"))
	catalog_page.hide()

func _build_card_detail() -> void:
	var root := _page()
	card_detail_page = root.get_parent()
	var header := HBoxContainer.new()
	root.add_child(header)
	_label(header,"삼막전쟁 · 카드 상세",20,GOLD)
	var gap := Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	_button(header,"뒤로",_close_card_detail)
	var cols:=HBoxContainer.new()
	cols.add_theme_constant_override("separation",7)
	cols.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	var art_panel:=PanelContainer.new()
	art_panel.custom_minimum_size.x=315
	art_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	art_panel.size_flags_stretch_ratio=0.82
	art_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	cols.add_child(art_panel)
	var art_box:=VBoxContainer.new()
	art_panel.add_child(art_box)
	detail_portrait=TextureRect.new()
	detail_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	detail_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_portrait.size_flags_vertical=Control.SIZE_EXPAND_FILL
	art_box.add_child(detail_portrait)
	detail_art_notice=_label(art_box,"",13,Color("#a8b5c6"))
	detail_art_notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_art_notice.custom_minimum_size.y=38
	detail_art_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	# The approved visual layout has a central live model preview. Until Claude's
	# approved models arrive, reserve the space and clearly label it as unavailable.
	var model_panel:=PanelContainer.new()
	model_panel.custom_minimum_size.x=300
	model_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	model_panel.size_flags_stretch_ratio=1.0
	model_panel.add_theme_stylebox_override("panel",_panel(Color("#2a425a"),GOLD))
	cols.add_child(model_panel)
	var model_box:=VBoxContainer.new()
	model_box.add_theme_constant_override("separation",8)
	model_panel.add_child(model_box)
	var model_heading:=_label(model_box,"3D 캐릭터 미리보기",19,GOLD)
	model_heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var stage:=PanelContainer.new()
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.add_theme_stylebox_override("panel",_panel(Color("#23384e"),Color("#53677b")))
	model_box.add_child(stage)
	var center:=CenterContainer.new()
	stage.add_child(center)
	var empty:=VBoxContainer.new()
	empty.custom_minimum_size.x=245
	empty.add_theme_constant_override("separation",12)
	center.add_child(empty)
	var emblem:=TextureRect.new()
	emblem.texture=load("res://assets/menu/icon.svg") as Texture2D
	emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size=Vector2(90,90)
	emblem.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	emblem.modulate=Color(1,1,1,0.55)
	empty.add_child(emblem)
	detail_model=_label(empty,"",16,Color("#c8d5e4"))
	detail_model.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_model.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	detail_motion_strip=HBoxContainer.new()
	detail_motion_strip.add_theme_constant_override("separation",4)
	model_box.add_child(detail_motion_strip)
	for caption in ["기본 동작","공격 모션","방어 모션"]:
		var motion:=_button(detail_motion_strip,caption,func():pass)
		motion.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		motion.add_theme_font_size_override("font_size",13)
		motion.disabled=true
	var info_panel:=PanelContainer.new()
	info_panel.custom_minimum_size.x=375
	info_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info_panel.size_flags_stretch_ratio=1.2
	info_panel.add_theme_stylebox_override("panel",_panel(PANEL,GOLD))
	cols.add_child(info_panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",7)
	info_panel.add_child(box)
	detail_title=_label(box,"",30,GOLD)
	detail_role=_label(box,"",14,Color("#b7c7d9"))
	detail_cost=_label(box,"",17,GOLD)
	var stat_panel:=PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel",_panel(Color("#34516c"),Color("#715c46")))
	box.add_child(stat_panel)
	var stat_box:=VBoxContainer.new()
	stat_panel.add_child(stat_box)
	_label(stat_box,"기본 능력치",14,GOLD)
	detail_stats=_label(stat_box,"",15)
	detail_metrics=VBoxContainer.new()
	detail_metrics.add_theme_constant_override("separation",3)
	stat_box.add_child(detail_metrics)
	var metric_row:=HBoxContainer.new()
	detail_metrics.add_child(metric_row)
	for spec in [["troops","병력"],["heart","체력"],["attack","공격"]]:
		detail_metric_values.append(_metric(metric_row,spec[0],spec[1],Color("#e4eaf1"),15))
	var second_row:=HBoxContainer.new()
	detail_metrics.add_child(second_row)
	for spec in [["range","사거리"],["clock","공격 간격"]]:
		detail_metric_values.append(_metric(second_row,spec[0],spec[1],Color("#e4eaf1"),15))
	var effect_panel:=PanelContainer.new()
	effect_panel.add_theme_stylebox_override("panel",_panel(Color("#34516c"),Color("#715c46")))
	box.add_child(effect_panel)
	var effect_box:=VBoxContainer.new()
	effect_panel.add_child(effect_box)
	_label(effect_box,"현재 구현 효과",14,GOLD)
	detail_effect=_label(effect_box,"",17)
	detail_effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_links_panel=PanelContainer.new()
	detail_links_panel.add_theme_stylebox_override("panel",_panel(Color("#2b475f"),Color("#8298ae")))
	model_box.add_child(detail_links_panel)
	var links:=VBoxContainer.new()
	links.add_theme_constant_override("separation",4)
	detail_links_panel.add_child(links)
	detail_links_title=_label(links,"추천 연계",18,GOLD)
	detail_links_note=_label(links,"",15)
	detail_links_note.autowrap_mode=TextServer.AUTOWRAP_OFF
	for i in range(2):
		var link_row:=VBoxContainer.new()
		link_row.add_theme_constant_override("separation",1)
		links.add_child(link_row)
		detail_link_rows.append(link_row)
		var button:=_button(link_row,"",_open_link_detail.bind(i))
		button.custom_minimum_size.y=48
		button.expand_icon=true
		button.add_theme_constant_override("icon_max_width",40)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		detail_link_buttons.append(button)
		var reason:=_label(link_row,"",13,Color("#e5e8eb"))
		reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail_link_reasons.append(reason)
	detail_links_panel.hide()
	var filler:=Control.new()
	filler.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	detail_replace_status=_label(box,"",15,Color("#c8d5e4"))
	detail_replace_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_replace_button=_button(box,"선택 슬롯 교체",_apply_detail_to_deck)
	detail_replace_button.custom_minimum_size.y=56
	detail_replace_button.add_theme_font_size_override("font_size",19)
	_primary(detail_replace_button)
	card_detail_page.hide()

func _open_replacement() -> void:
	if running: return
	lobby_return_to_catalog=false
	_show_catalog(true)

func _open_catalog() -> void:
	if running: return
	lobby_return_to_catalog=false
	_show_catalog(false)

func _show_catalog(replace:bool) -> void:
	lobby_page.hide()
	catalog_replace_mode=replace
	catalog_back.text=tr("메인") if lobby_return_to_catalog else tr("덱 편성")
	_set_button_icon(catalog_back,"home" if lobby_return_to_catalog else "deck",catalog_back.text)
	catalog_title.text=tr("선택 슬롯 카드 교체") if replace else tr("삼막전쟁 · 카드 도감")
	for i in range(4):
		catalog_tabs[i].visible=not replace or i%2==side
	catalog_footer.text=("카드를 누르면 교체 · 편성 화면에서 언제든 수정 가능" if current_locale=="ko" else tr("선택 슬롯 교체")) if replace else tr("카드를 터치해 상세 보기 · 카드 그림은 3D 외형 확정 전 시안")
	deck_page.hide()
	battle_page.hide()
	card_detail_page.hide()
	catalog_page.show()
	_filter_catalog(side)

func _filter_catalog(which: int) -> void:
	if catalog_replace_mode and which<4 and which%2!=side:return
	catalog_filter=which
	catalog_grid.columns=5
	catalog_grid.custom_minimum_size=Vector2(1000,340) if which>=2 else Vector2(900,474)
	catalog_ids.clear()
	for id in Cards.CARDS:
		var c: Array=Cards.CARDS[id]
		if catalog_replace_mode and int(c[0])!=side and int(c[0])!=Cards.NEUTRAL:continue
		if (which>=2 and int(c[4])==0 and int(c[0])==[0,1,Cards.NEUTRAL][which-2]) or (which<2 and int(c[0])==which and int(c[4])>0):catalog_ids.append(id)
	var active:Array=Cards.CARDS[decks[side][selected]]
	catalog_count.text=(tr("%d막")%(int(selected/5)+1)+" · "+str(selected%5+1)+"  |  "+tr(str(active[1]))) if catalog_replace_mode else tr("%d종 / 전체 %d종")%[catalog_ids.size(),Cards.CARDS.size()]
	for i in range(catalog_tabs.size()): catalog_tabs[i].modulate=GOLD if i==which else Color.WHITE
	for i in range(catalog_tiles.size()):
		var tile=catalog_tiles[i]
		tile.custom_minimum_size=Vector2(190,300) if which>=2 else Vector2(160,220)
		tile.visible=i<catalog_ids.size()
		if tile.visible:
			var id:String=catalog_ids[i]
			var c:Array=Cards.CARDS[id]
			var tint:Color=GOLD if int(c[0])<0 else SIDE_COLOR[int(c[0])]
			tile.set_card(c,_role_text(c),_card_art(id),tint)
			var is_current:bool=catalog_replace_mode and id==decks[side][selected]
			tile.add_theme_stylebox_override("normal",_panel(Color("#4978a0") if is_current else Color("#2b4865"),GOLD if is_current else Color("#8298ae")))

func _catalog_select(i: int)->void:
	if i<0 or i>=catalog_ids.size():return
	if catalog_replace_mode:
		_replace_card_id(catalog_ids[i])
		_close_catalog()
	else:
		_open_card_detail(catalog_ids[i],"catalog")

func _close_catalog()->void:
	catalog_page.hide()
	card_detail_page.hide()
	if lobby_return_to_catalog:
		_show_lobby()
	else:deck_page.show()

func _open_card_detail(id:String, source:String)->void:
	if running or not Cards.CARDS.has(id): return
	detail_source=source
	detail_id=id
	var c:Array=Cards.CARDS[id]
	detail_title.text=tr(str(c[1]))
	detail_role.text=_role_text(c)
	detail_cost.text=tr("편성 비용 %d / 90")% int(c[2])
	detail_portrait.texture=_card_art(id)
	detail_art_notice.text=tr("원화 시안 · 실제 3D 외형 확정 후 반영") if detail_portrait.texture != null else tr("원화 미입고")
	detail_effect.text=tr(_effect(c))
	if int(c[4])==0:
		detail_stats.text=tr("주문 · 병력 없음")
		detail_stats.show()
		detail_metrics.hide()
		detail_model.text=tr("주문 카드
별도 출전 캐릭터 없음")
		detail_motion_strip.hide()
	else:
		detail_stats.hide()
		detail_metrics.show()
		var metric_text:=[tr("병력 %d명")%int(c[4]),tr("체력 %.0f")%float(c[5]),tr("공격 %.0f")%float(c[6]),tr("사거리 %.1fm")%float(c[7]),tr("간격 %.1f초")%float(c[8])]
		for i in range(metric_text.size()):detail_metric_values[i].text=metric_text[i]
		var report:=Models.inspect(id)
		detail_model.text=tr("구조 확인") if report.ready else tr("%s\n실제 외형·모션 승인 대기")%tr(str(report.reason))
		detail_motion_strip.show()
	_refresh_card_links(id)
	_refresh_detail_replace()
	deck_page.hide()
	catalog_page.hide()
	battle_page.hide()
	card_detail_page.show()

func _refresh_card_links(id:String)->void:
	# Korean UI design first. The approved existing translations remain intact.
	detail_link_ids.clear()
	var advice:=CardLinks.advice(id)
	detail_links_panel.visible=current_locale=="ko" and not advice.is_empty()
	if not detail_links_panel.visible:return
	detail_links_title.text=str(advice.heading)
	detail_links_note.text=str(advice.get("note",""))
	detail_links_note.visible=not detail_links_note.text.is_empty()
	var rows:Array=advice.get("rows",[])
	for i in range(detail_link_rows.size()):
		detail_link_rows[i].visible=i<rows.size()
		if i>=rows.size():continue
		var link_id:String=rows[i][0]
		detail_link_ids.append(link_id)
		detail_link_buttons[i].text=str(Cards.CARDS[link_id][1])
		detail_link_buttons[i].icon=_card_art(link_id)
		detail_link_reasons[i].text=str(rows[i][1])

func _open_link_detail(i:int)->void:
	if i>=0 and i<detail_link_ids.size():
		_open_card_detail(detail_link_ids[i],detail_source)

func _refresh_detail_replace()->void:
	if detail_id.is_empty() or not Cards.CARDS.has(detail_id):return
	if lobby_return_to_catalog:
		detail_replace_button.disabled=true
		detail_replace_status.text="덱 편성에서 카드 교체 가능"
		return
	var c:Array=Cards.CARDS[detail_id]
	var candidate:Array=decks[side].duplicate()
	candidate[selected]=detail_id
	var reason:=Cards.validate(candidate,side)
	var compatible:=int(c[0])==side or int(c[0])==Cards.NEUTRAL
	detail_replace_button.disabled=not compatible or not reason.is_empty() or decks[side][selected]==detail_id
	if not compatible:
		detail_replace_status.text=tr("현재 덱과 진영이 다릅니다.")
	elif not reason.is_empty():
		detail_replace_status.text=tr(reason)
	elif decks[side][selected]==detail_id:
		detail_replace_status.text=tr("이미 선택 슬롯에 있는 카드")
	else:
		detail_replace_status.text=tr("%d막 · %d번 슬롯 교체 가능")%[int(selected/5)+1,selected%5+1]

func _apply_detail_to_deck()->void:
	if detail_replace_button.disabled or running:return
	var candidate:Array=decks[side].duplicate()
	candidate[selected]=detail_id
	if Cards.validate(candidate,side)!="":return
	decks[side]=candidate
	_save_deck_draft()
	_refresh_deck()
	_refresh_detail_replace()
	_close_card_detail()

func _close_card_detail()->void:
	card_detail_page.hide()
	if detail_source=="catalog": catalog_page.show()
	else: deck_page.show()

func _card_art(id:String) -> Texture2D:
	if art_cache.has(id):return art_cache[id]
	var path:=CARD_ART_ROOT+id+".webp"
	var tex:Texture2D=null
	if ResourceLoader.exists(path,"Texture2D"):tex=load(path) as Texture2D
	art_cache[id]=tex
	return tex

func _role_text(card:Array)->String:
	var race: String = ["인간","언데드"][int(card[0])] if int(card[0])>=0 else "중립"
	return tr(race)+" · "+tr("주문" if card[4]==0 else str(ROLE.get(card[3],card[3])))

func _effect(c:Array)->String:
	match c[3]:
		"tank":return "받는 피해 22% 감소."
		"spear":return "돌격 병과 우선 공격, 돌격 대상 피해 40% 증가."
		"command":return "5m 내 인간 아군 공격력 25% 증가." if int(c[0])==Cards.HUMAN else "모르덴: 조건 충족 시 최대 3명 집단부활 (전투당 한 번)."
		"charge":return "원거리·치유·소환 병과 우선 공격."
		"heal":return "범위 내 생명력이 낮은 아군 치유."
		"plague":return "공격 적중 시 4초 동안 독 피해."
		"raise":return "영혼 3개로 쓰러진 언데드 1명 부활 (막당 총 3명 상한)."
		"shield":return "아군 보호막 부여. 최대 60."
		"boost":return "아군 3명 이상일 때 인간 공격속도 35% 증가 (10초)."
		"blast":return "적 2명 이상일 때 범위 피해."
		"poison":return "적에게 6초 동안 독 부여."
		"cleanse":return "아군의 독 상태 제거."
		"revive":return "영혼 3개씩 사용해 최대 3명 부활 (막당 총 3명 상한)."
		"soul":return "주변 언데드 사망에서 영혼 추가 수집."
		"tactic_ironwall":return "전열 2명 이상, 최대 4명 진형 방어 15초."
		"tactic_recharge":return "기병 최대 2기 다음 공격 강화 60%, 8초 내 한 번."
		"tactic_arrow_rain":return "후방 적 2명 이상, 최대 4명 피해 38."
		"tactic_bone_prison":return "적 기병 최대 2기 이동 속박 6초, 재돌격 해제."
		"tactic_plague_spread":return "감염자 근처 최대 4명에게 역병 6초 확산."
		"tactic_skeleton_legion":return "영혼 3개로 해골검병 3명 소환."
		"tactic_earthquake":return "밀집 적 진형 최대 4명 분산·진형 해제."
		"tactic_silence":return "적 시전자 최대 2명 6초 봉쇄·대기 마법 4초 지연."
		_:return "사거리 내 적을 자동으로 공격."
func _save_deck_draft() -> void:
	if persist_decks and not DeckStore.save_draft(decks,side):
		push_warning("Deck draft save failed; previous usable generation retained.")

func _switch_side(s: int) -> void:
	if running: return
	side = s; selected = 0; swap_from = -1
	_save_deck_draft()
	_refresh_deck()

func _select_slot(i: int) -> void:
	if running: return
	if swap_from >= 0 and swap_from != i:
		var old = decks[side][swap_from]
		decks[side][swap_from] = decks[side][i]
		decks[side][i] = old
		_save_deck_draft()
		swap_from = -1
	selected = i
	_refresh_deck()

func _begin_swap() -> void:
	if running: return
	swap_from = selected if swap_from == -1 else -1
	_refresh_deck()

func _replace_card_id(id:String) -> void:
	if running or not Cards.CARDS.has(id): return
	var owner:int=Cards.CARDS[id][0]
	if owner!=side and owner!=Cards.NEUTRAL:return
	decks[side][selected] = id
	_save_deck_draft()
	swap_from = -1
	_refresh_deck()

func _reset_deck() -> void:
	if running: return
	decks[side] = (Cards.HUMAN_DECK if side == 0 else Cards.UNDEAD_DECK).duplicate()
	_save_deck_draft()
	swap_from = -1
	_refresh_deck()

func _refresh_deck() -> void:
	var total := 0
	var neutral := 0
	for i in range(15):
		var id: String = decks[side][i]
		var c: Array = Cards.CARDS[id]
		total += int(c[2])
		if c[0] == Cards.NEUTRAL: neutral += 1
		slots[i].set_card(c,_role_text(c),_card_art(id),SIDE_COLOR[side])
		slots[i].disabled = running
		slots[i].add_theme_stylebox_override("normal", _panel(Color("#2b4660") if i != selected else Color("#4978a0"), GOLD if i == selected else Color("#8298ae")))
		slots[i].add_theme_stylebox_override("hover",_panel(Color("#293f57"),GOLD))
	for i in range(2):
		side_buttons[i].disabled = running
		side_buttons[i].modulate = SIDE_COLOR[i] if i == side else Color.WHITE
	var error := Cards.validate(decks[side], side)
	status.text = tr("15/15  ·  비용 %d/90") % total
	status.modulate = Color.WHITE if error.is_empty() else Color("#ff9b8e")
	var card: Array = Cards.CARDS[decks[side][selected]]
	selected_tile.set_card(card,_role_text(card),_card_art(decks[side][selected]),SIDE_COLOR[side])
	card_role.text = _role_text(card)
	card_stats.text = tr("주문 · 비용 %d") % card[2]
	card_stats.visible=int(card[4])==0
	deck_metrics.visible=int(card[4])>0
	if int(card[4])>0:
		deck_metric_values[0].text="%.0f"%card[5]
		deck_metric_values[1].text="%.0f"%card[6]
		deck_metric_values[2].text=tr("%d명")%int(card[4])
	card_effect.text = tr(_effect(card))
	detail.text = tr("중립 %d/5 · %s") % [neutral,tr("편성 가능") if error.is_empty() else tr(error)]
	var opposite_error := Cards.validate(decks[1-side],1-side)
	if error.is_empty() and not opposite_error.is_empty():
		detail.text = tr("상대 덱") + ": " + tr(opposite_error)
	replace_button.disabled=running
	swap_button.text = tr("교환할 슬롯 선택") if swap_from >= 0 else tr("순서 교환")
	swap_button.disabled = running
	reset_deck_button.disabled = running
	leader_button.disabled=running
	leader_button.text=tr(str(Cards.LEADERS[LeaderPage.chosen(side)][1]))
	var model_report := Models.deck_report(decks)
	model_status.text = tr("3D 모델 %d/%d · %s") % [model_report.ready, model_report.total, tr("미입고 모델 있음") if model_report.ready != model_report.total else tr("구조 확인")]
	start_button.disabled = running or Cards.validate(decks[0],0) != "" or Cards.validate(decks[1],1) != ""

func _start() -> void:
	if running: return
	var error := battle.begin(decks[0], decks[1],LeaderPage.chosen(0),LeaderPage.chosen(1))
	if error != "": result_label.text = tr(error); return
	sfx_preview.reset_battle()
	running = true; paused = false; accumulator = 0; event_cursor = 0; recent.clear()
	last_act=-1
	battle_deck_side=side
	lobby_page.hide();deck_page.hide();results_page.hide();faction_page.hide();battle_page.show()
	subtitle_act=-1; subtitle_until=0.0
	battle_subtitle.hide()
	_set_pure_battle(false)
	_set_cinema(true)
	_set_controls(false)
	for i in range(3): stage_stats[i].text = tr("%d막  —") % (i+1)
	log_text.text = tr("전투 시작")
	result_label.text = tr("전투 진행 중")
	pause_button.disabled = false
	pause_button.text = tr("정지")
	_set_button_icon(pause_button,"pause","일시정지")
	_refresh_deck()
	_update_battle()

func _process(delta: float) -> void:
	if loading:
		_poll_loading()
		return
	arena.pace = 0.0 if paused else float(speed if running else 1)
	if not running or paused: return
	accumulator += delta * speed
	var stepped := 0
	while accumulator >= Battle.STEP and not battle.finished and stepped < 32:
		accumulator -= Battle.STEP
		battle.step()
		stepped += 1
	if stepped > 0: _update_battle()

func _active_battle_act()->int:
	if battle.finished and not battle.stages.is_empty():return battle.stages.size()-1
	return mini(2,int(battle.tick/120))

func _update_battle() -> void:
	var sec: float = battle.tick * Battle.STEP
	var active_stage:=_active_battle_act()
	var limit_seconds:=int(sec) if battle.finished else int(Battle.TICKS*Battle.STEP)
	clock.text = tr("%d막 · %02d초 / %d") % [active_stage+1,int(sec),limit_seconds]
	progress.max_value=limit_seconds
	progress.value = sec
	arena.sync_units(battle.units)
	arena.set_act(active_stage) # terminal uses last played act, never a skipped act
	arena.show_events(battle.events,battle.units)
	_refresh_active_cards(active_stage)
	human_score.text = tr("전력 %.0f") % battle.score(0)
	human_troops.text = tr("병력 %d명") % battle.alive(0).size()
	undead_score.text = tr("전력 %.0f") % battle.score(1)
	undead_troops.text = tr("병력 %d명") % battle.alive(1).size()
	var reference:=maxf(1.0,maxf(battle.score(0),battle.score(1)))
	for i in range(2): score_bars[i].value=100.0*battle.score(i)/reference
	if subtitle_act!=active_stage:
		subtitle_act=active_stage
		battle_subtitle.text=tr("%d막")%(active_stage+1)+" · "+tr(["전열 구축","전력 증강","결전"][active_stage])
		subtitle_until=sec+2.5
	for i in range(3):
		var is_active:=i==active_stage
		stage_panels[i].visible=not battle.finished or i<battle.stages.size()
		stage_panels[i].add_theme_stylebox_override("panel",_hud_panel(Color("#9a6a31") if is_active else PANEL,Color("#ffeab0") if is_active else Color("#8298ae"),0.78 if is_active else 0.52))
		stage_stats[i].text=tr("%d막 · %s")%[i+1,tr("진행") if is_active else tr("대기")]
	for i in range(battle.stages.size()):
		var s: Dictionary = battle.stages[i]
		stage_stats[i].text = tr("%d막  %.0f : %.0f") % [i+1,s.human,s.undead]
	if running and not paused and not battle.finished:
		sfx_preview.offer(battle.events, event_cursor)
	while event_cursor < battle.events.size():
		var e: Dictionary = battle.events[event_cursor]
		event_cursor += 1
		var action: String = {"deploy":"투입","spell":"발동","revive":"부활","expire":"불발","leader_active":"리더 발동"}.get(e.kind,"")
		if e.kind=="act_end":
			battle_subtitle.text=tr("%d막")%int(str(e.card).trim_prefix("act_"))+" · "+(tr("무승부") if int(e.side)<0 else tr("%s 승리")%tr(["인간","언데드"][int(e.side)]))
			subtitle_until=sec+2.5
		if action == "": continue
		var name_:String=""
		if Cards.CARDS.has(e.card):name_=str(Cards.CARDS[e.card][1])
		elif Cards.LEADERS.has(e.card):name_=str(Cards.LEADERS[e.card][1])
		else:continue
		recent.append(tr("%02d초  %s %s") % [int(e.tick*Battle.STEP),tr(name_),tr(action)])
		while recent.size() > 3: recent.pop_front()
		if e.kind in ["spell","revive","leader_active"]:
			battle_subtitle.text=tr(["인간","언데드"][int(e.side)])+" · "+tr(name_)+" "+tr(action)
			subtitle_until=sec+2.5
	battle_subtitle.visible=sec<subtitle_until
	battle_subtitle.modulate.a=clampf((subtitle_until-sec)/0.75,0.0,1.0)
	log_text.text = "  ·  ".join(recent.slice(-2))
	log_text.tooltip_text = "\n".join(recent)
	if battle.finished and running:
		var won:String=battle.result().winner
		if won!="무승부":arena.celebrate(0 if won=="인간" else 1)
		sfx_preview.stop_fx()
		running = false
		pause_button.disabled = true
		result_label.text = tr("%s 승리") % tr(battle.result().winner) if battle.result().winner != "무승부" else tr("무승부")
		_refresh_deck()
		if "--smoke" in OS.get_cmdline_user_args() or battle.stages.size()==2:_show_results()
		else: # 이긴 쪽이 환호하는 모습을 잠깐 보여 준 뒤 결과 화면을 연다
			var done:=battle
			get_tree().create_timer(2.8).timeout.connect(func()->void:
				if battle==done and battle.finished and not running:_show_results())

func _toggle_camera() -> void:
	camera_focus=not camera_focus
	arena.set_focus(camera_focus)
	camera_button.text=tr("확대") if camera_focus else tr("전체")
	_set_button_icon(camera_button,"zoom" if camera_focus else "overview","교전 확대" if camera_focus else "전장 전체")

func _toggle_pause() -> void:
	if not running: return
	paused = not paused
	if paused: sfx_preview.stop_fx()
	pause_button.text = tr("재생") if paused else tr("정지")
	_set_button_icon(pause_button,"play" if paused else "pause","계속" if paused else "일시정지")

func _toggle_speed() -> void:
	speed = 2 if speed == 1 else (4 if speed == 2 else 1)
	speed_button.text = tr("%d배") % speed

func _reset_battle() -> void:
	sfx_preview.reset_battle()
	running = false; paused = false; accumulator = 0; event_cursor = 0; recent.clear()
	_set_pure_battle(false)
	_set_controls(false)
	battle_subtitle.hide()
	lobby_page.hide();battle_page.hide();results_page.hide();faction_page.hide();deck_page.show()
	battle = Battle.new()
	arena.sync_units([])
	if camera_focus:_toggle_camera()
	last_act=-1
	battle_deck_side=side
	active_card_ids.clear()
	clock.text = tr("대기 · 90초")
	progress.value = 0
	human_score.text = tr("전력 0")
	human_troops.text = tr("병력 0명")
	undead_score.text = tr("전력 0")
	undead_troops.text = tr("병력 0명")
	for i in range(3): stage_stats[i].text = tr("%d막  —") % (i+1)
	result_label.text = tr("전투 시작을 누르면 자동 계산")
	log_text.text = tr("아직 기록 없음")
	pause_button.disabled = true
	_refresh_deck()

func _capture_frame(folder:String,name_:String)->bool:
	await RenderingServer.frame_post_draw
	var picture:=get_viewport().get_texture().get_image()
	return picture!=null and not picture.is_empty() and picture.save_png(folder.path_join(name_+".png"))==OK

func _capture_ui()->void:
	# Only used by the dedicated visual test build; captures actual rendered game frames.
	var folder:="user://capture"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):folder=arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(folder)
	await get_tree().process_frame
	var ok:=await _capture_frame(folder,"01_title")
	_begin_loading()
	ok=(await _capture_frame(folder,"02_loading")) and ok and loading_page.visible
	await get_tree().process_frame
	while loading:await get_tree().process_frame
	if current_locale=="ko":
		await get_tree().process_frame
		ok=(await _capture_frame(folder,"17_lobby")) and ok and lobby_page.visible
		lobby_factions.pressed.emit()
		await get_tree().process_frame
	ok=ok and faction_page.visible
	ok=(await _capture_frame(folder,"08_faction")) and ok
	_select_faction(0)
	await get_tree().process_frame
	ok=ok and deck_page.visible
	ok=(await _capture_frame(folder,"03_deck")) and ok
	replace_button.pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"13_replace_units")) and ok and catalog_replace_mode and catalog_page.visible
	_filter_catalog(2)
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"14_replace_spells")) and ok and catalog_ids.size()==5
	_close_catalog()
	_open_catalog()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"05_catalog")) and ok
	_catalog_select(0)
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"06_card_detail")) and ok
	if current_locale=="ko":
		ok=(await _capture_frame(folder,"15_card_links_human")) and ok and detail_links_panel.visible
		_open_card_detail("bones","catalog")
		await get_tree().process_frame
		ok=(await _capture_frame(folder,"16_card_links_undead")) and ok and detail_links_panel.visible
	_close_card_detail()
	_close_catalog()
	_start()
	for i in range(4):_process(0.25)
	arena._frame_camera(0.25)
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"19_battle_subtitle")) and ok and battle_subtitle.visible and subtitle_act==0 and cinema_mode
	for i in range(8):_process(0.25)
	arena._frame_camera(0.25)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"04_arena")) and ok and cinema_mode and not controls_open
	battle_deck_tabs[0].pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"11_own_deck")) and ok and not cinema_mode
	battle_deck_tabs[1].pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"07_opponent_deck")) and ok and not cinema_mode
	battle_deck_tabs[1].pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"10_cinema")) and ok and cinema_mode and not battle_card_row.visible
	controls_button.pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"12_controls")) and ok and controls_open and camera_button.visible and battle_back.visible
	only_battle_button.pressed.emit()
	await get_tree().process_frame
	ok=(await _capture_frame(folder,"18_pure_battle")) and ok and pure_battle and not battle_overlay.visible and not battle_veil.visible and restore_hud_button.visible
	restore_hud_button.pressed.emit()
	ok=ok and not pure_battle and battle_overlay.visible
	for i in range(360):
		if running:_process(0.25)
	await get_tree().process_frame
	ok=ok and results_page.visible and battle.finished
	ok=(await _capture_frame(folder,"09_result")) and ok
	print("RENDERED_CAPTURES=",ok)
	get_tree().quit(0 if ok else 1)

func _card_label_fits(tile:Button)->bool:
	for label in [tile.name_label,tile.role_label]:
		var sf:Font=label.get_theme_font("font")
		var sz:int=label.get_theme_font_size("font_size")
		if sf.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>label.size.x+0.5:return false
		if sf.get_height(sz)>label.size.y+0.5:return false
	return true

func _smoke() -> void:
	await get_tree().process_frame
	var valid:=title_page.visible and not deck_page.visible and title_background.texture!=null and get_viewport_rect().encloses(title_start.get_global_rect())
	for b in language_buttons:valid=valid and get_viewport_rect().encloses(b.get_global_rect())
	var translations:=0
	for key in LocaleUI.DATA:
		if tr(key)==(key if current_locale=="ko" else LocaleUI.DATA[key][current_locale]):translations+=1
	valid=valid and translations==LocaleUI.DATA.size()
	var glyph_missing:=0
	var headline_font:=LocaleUI.display_font(current_locale)
	for key in LocaleUI.DATA:
		var value:String=tr(key)
		for ch in value:
			if ch.unicode_at(0)<32:continue
			if not theme.default_font.has_char(ch.unicode_at(0)) or not headline_font.has_char(ch.unicode_at(0)):glyph_missing+=1
	valid=valid and glyph_missing==0
	print("LOCALE_GLYPH_MISSING=",glyph_missing)
	print("UI_LOCALE=",current_locale," TRANSLATIONS=",translations,"/",LocaleUI.DATA.size()," PASS=",valid)
	title_start.pressed.emit()
	valid=valid and loading_page.visible and not title_page.visible
	var waits:=0
	while loading and waits<600:
		await get_tree().process_frame
		waits+=1
	valid=valid and not loading and load_done==Cards.CARDS.size() and load_failed.is_empty() and not loading_page.visible
	if current_locale=="ko":
		await get_tree().process_frame
		var bounds:=get_viewport_rect()
		valid=valid and lobby_page.visible and lobby_art.texture!=null and not lobby_battle.disabled
		for b in [lobby_battle,lobby_deck,lobby_catalog,lobby_factions]:
			valid=valid and bounds.encloses(b.get_global_rect()) and not b.disabled
		for b in lobby_locked:
			valid=valid and bounds.encloses(b.get_global_rect()) and b.disabled
		var before:=decks.duplicate(true)
		lobby_catalog.pressed.emit()
		valid=valid and catalog_page.visible and not lobby_page.visible and lobby_return_to_catalog
		_catalog_select(0)
		valid=valid and card_detail_page.visible and detail_replace_button.disabled
		_close_card_detail()
		_close_catalog()
		valid=valid and lobby_page.visible and decks==before
		lobby_deck.pressed.emit()
		valid=valid and deck_page.visible and not lobby_page.visible
		_show_lobby()
		lobby_battle.pressed.emit()
		valid=valid and running and battle_page.visible and not lobby_page.visible
		_reset_battle()
		_show_lobby()
		lobby_factions.pressed.emit()
		valid=valid and faction_page.visible and not lobby_page.visible and decks==before
		print("LOBBY_NAVIGATION=",valid," ACTIVE=4 LOCKED=",lobby_locked.size())
	else:valid=valid and faction_page.visible
	print("TITLE_AND_LOADING=",valid," LOADED=",load_done,"/",load_total," STATUS_FRAMES=",load_screen_frames)
	var layout_rect:=get_viewport_rect()
	for b in faction_buttons:valid=valid and layout_rect.encloses(b.get_global_rect())
	for art in faction_art:valid=valid and art.texture!=null and layout_rect.encloses(art.get_global_rect())
	for b in faction_locked:valid=valid and layout_rect.encloses(b.get_global_rect()) and b.disabled
	faction_buttons[1].pressed.emit()
	valid=valid and deck_page.visible and side==1 and not faction_page.visible
	_show_title()
	valid=valid and title_page.visible and not deck_page.visible
	title_start.pressed.emit()
	while loading and waits<700:
		await get_tree().process_frame
		waits+=1
	if current_locale=="ko":
		valid=valid and lobby_page.visible
		lobby_factions.pressed.emit()
	valid=valid and faction_page.visible and not loading_page.visible
	faction_buttons[0].pressed.emit()
	await get_tree().process_frame
	valid=valid and deck_page.visible and side==0 and slots.size() == 15 and not start_button.disabled
	print("FACTION_SELECTION=",valid," AVAILABLE=",faction_buttons.size()," LOCKED=",faction_locked.size())
	var viewport_rect := get_viewport_rect()
	for b in slots: valid = valid and viewport_rect.encloses(b.get_global_rect())
	valid = valid and viewport_rect.encloses(start_button.get_global_rect())
	print("DECK_START_BOUNDS=",start_button.get_global_rect()," VIEWPORT=",viewport_rect," FIT=",viewport_rect.encloses(start_button.get_global_rect()))
	valid = valid and viewport_rect.encloses(selected_tile.get_global_rect()) and viewport_rect.encloses(replace_button.get_global_rect())
	var card_set_count:=0
	var font_card_checks:=0
	for faction in range(2):
		_switch_side(faction)
		for i in range(15):
			_select_slot(i)
			await get_tree().process_frame
			valid = valid and viewport_rect.encloses(selected_tile.get_global_rect()) and viewport_rect.encloses(replace_button.get_global_rect()) and viewport_rect.encloses(start_button.get_global_rect())
			for b in slots: valid = valid and viewport_rect.encloses(b.get_global_rect())
			if current_locale=="ko":
				valid=valid and _card_label_fits(slots[i])
				font_card_checks+=1
			card_set_count += 1
	_switch_side(0)
	var detail_checks:=0
	var seen:Dictionary={}
	var deck_copy: Array=decks.duplicate(true)
	var before_side:=side
	var before_slot:=selected
	_open_card_detail(str(decks[side][selected]),"deck")
	await get_tree().process_frame
	valid=valid and card_detail_page.visible and detail_portrait.texture!=null and viewport_rect.encloses(detail_portrait.get_global_rect()) and viewport_rect.encloses(detail_model.get_global_rect())
	_close_card_detail()
	valid=valid and deck_page.visible and selected==before_slot
	_open_catalog()
	for f in range(5):
		_filter_catalog(f)
		await get_tree().process_frame
		valid=valid and catalog_ids.size()==[10,10,5,5,4][f]
		for i in range(catalog_ids.size()):
			valid=valid and viewport_rect.encloses(catalog_tiles[i].get_global_rect())
			var id:String=catalog_ids[i]
			if current_locale=="ko":
				valid=valid and _card_label_fits(catalog_tiles[i])
				font_card_checks+=1
			_catalog_select(i)
			await get_tree().process_frame
			valid=valid and card_detail_page.visible and detail_id==id and (not detail_metrics.visible or viewport_rect.encloses(detail_metrics.get_global_rect())) and detail_title.text==tr(str(Cards.CARDS[id][1])) and detail_portrait.texture!=null and viewport_rect.encloses(detail_portrait.get_global_rect()) and viewport_rect.encloses(detail_model.get_global_rect()) and viewport_rect.encloses(detail_stats.get_global_rect()) and viewport_rect.encloses(detail_replace_button.get_global_rect())
			seen[id]=true
			detail_checks+=1
			_close_card_detail()
			valid=valid and catalog_page.visible and catalog_filter==f
	_close_catalog()
	if current_locale=="ko":
		print("FONT_CARD_LABELS=",font_card_checks,"/%d PASS="%(Cards.CARDS.size()+30),valid)
	valid=valid and seen.size()==Cards.CARDS.size() and decks==deck_copy and side==before_side and selected==before_slot and deck_page.visible
	print("CATALOG_DETAIL=", detail_checks," UNIQUE=",seen.size()," VERIFIED=",valid)
	if current_locale=="ko":
		var links_seen:=0
		for id in Cards.CARDS:
			_open_card_detail(id,"deck")
			await get_tree().process_frame
			valid=valid and detail_links_panel.visible and viewport_rect.encloses(detail_links_panel.get_global_rect()) and viewport_rect.encloses(detail_replace_button.get_global_rect())
			for text in [detail_links_title.text,detail_links_note.text]:
				for ch in text:
					if ch.unicode_at(0)>=32:valid=valid and theme.default_font.has_char(ch.unicode_at(0))
			for i in range(detail_link_ids.size()):
				valid=valid and Cards.CARDS.has(detail_link_ids[i]) and detail_link_buttons[i].icon!=null and viewport_rect.encloses(detail_link_buttons[i].get_global_rect()) and viewport_rect.encloses(detail_link_reasons[i].get_global_rect())
				for ch in detail_link_reasons[i].text:
					if ch.unicode_at(0)>=32:valid=valid and theme.default_font.has_char(ch.unicode_at(0))
			links_seen+=1
			_close_card_detail()
		_open_card_detail("shield","deck")
		detail_link_buttons[0].pressed.emit()
		valid=valid and detail_id=="priest" and decks==deck_copy
		_close_card_detail()
		print("CARD_TACTICAL_LINKS=",links_seen,"/%d PASS="%Cards.CARDS.size(),valid)
	var top_crop_checks:=0
	for i in range(15):
		var tile=slots[i]
		if int(Cards.CARDS[decks[side][i]][4])<=0:continue
		var atlas:=tile.portrait.texture as AtlasTexture
		valid=valid and atlas!=null and is_zero_approx(atlas.region.position.y)
		top_crop_checks+=1
	print("PORTRAIT_TOP_CROP=",top_crop_checks," PASS=",valid)
	var old: String = decks[0][0]
	_select_slot(0); _begin_swap(); _select_slot(1)
	valid = valid and decks[0][1] == old
	_reset_deck()
	_select_slot(0)
	replace_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and catalog_replace_mode and catalog_page.visible and catalog_tabs[0].visible and not catalog_tabs[1].visible and catalog_ids.size()==10
	_filter_catalog(2)
	await get_tree().process_frame
	valid=valid and catalog_ids.size()==5 and catalog_ids.has("bless") and not catalog_ids.has("fire") and not catalog_ids.has("revive")
	_filter_catalog(4)
	await get_tree().process_frame
	valid=valid and catalog_ids.size()==4 and catalog_ids.has("fire") and catalog_ids.has("silence")
	for i in range(catalog_ids.size()):valid=valid and viewport_rect.encloses(catalog_tiles[i].get_global_rect())
	_filter_catalog(0)
	await get_tree().process_frame
	for i in range(catalog_ids.size()):valid=valid and viewport_rect.encloses(catalog_tiles[i].get_global_rect())
	catalog_tiles[catalog_ids.find("leon")].pressed.emit()
	valid=valid and deck_page.visible and decks[0][0]=="leon"
	print("VISUAL_CARD_REPLACEMENT=",valid)
	valid = valid and start_button.disabled and Cards.validate(decks[0],0) != ""
	if current_locale=="ko":
		_show_lobby()
		valid=valid and lobby_page.visible and lobby_battle.disabled and lobby_deck_status.text.contains(tr(Cards.validate(decks[0],0)))
		_lobby_open_deck()
	_reset_deck()
	valid = valid and not start_button.disabled
	_switch_side(1)
	_select_slot(0)
	_start()
	await get_tree().process_frame
	valid = valid and battle_page.visible and not deck_page.visible and viewport_rect.encloses(pause_button.get_global_rect()) and viewport_rect.encloses(speed_button.get_global_rect()) and viewport_rect.encloses(arena_container.get_global_rect())
	valid=valid and cinema_mode and not controls_open and not battle_card_row.visible and not battle_status_row.visible and not camera_button.visible and not battle_back.visible and not speed_button.visible and not battle_stages.visible
	var initial_tick:=battle.tick
	controls_button.pressed.emit()
	only_battle_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and pure_battle and not battle_overlay.visible and not battle_veil.visible and restore_hud_button.visible and viewport_rect.encloses(restore_hud_button.get_global_rect()) and battle.tick>=initial_tick and running
	restore_hud_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and not pure_battle and battle_overlay.visible and battle_veil.visible and cinema_mode and not controls_open
	print("PURE_BATTLE_RESTORE=",valid)
	battle_deck_tabs[0].pressed.emit()
	controls_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and not cinema_mode and controls_open and battle_card_row.visible and camera_button.visible and battle_back.visible
	for tile in active_cards:
		valid=valid and viewport_rect.encloses(tile.get_global_rect()) and tile.portrait.size.y>=65 and tile.portrait.size.x>=48 and tile.portrait.size.x/tile.portrait.size.y<0.95
		valid=valid and not tile.portrait.get_global_rect().intersects(tile.name_label.get_global_rect())
	for b in [pause_button,speed_button,camera_button,battle_back,battle_deck_tabs[0],battle_deck_tabs[1],cinema_button,controls_button]:
		valid=valid and b.icon!=null and viewport_rect.encloses(b.get_global_rect())
	for stat in [human_score,undead_score,human_troops,undead_troops]:
		valid=valid and viewport_rect.encloses(stat.get_global_rect())
	valid=valid and arena_container.get_global_rect().is_equal_approx(viewport_rect)
	_toggle_cinema()
	await get_tree().process_frame
	valid=valid and cinema_mode and not battle_card_row.visible and battle_status_row.visible==controls_open and arena_container.get_global_rect().is_equal_approx(viewport_rect)
	_set_battle_deck_choice(true)
	await get_tree().process_frame
	valid=valid and not cinema_mode and battle_card_row.visible and battle_status_row.visible and arena_container.get_global_rect().is_equal_approx(viewport_rect)
	battle_deck_tabs[1].pressed.emit()
	await get_tree().process_frame
	valid=valid and cinema_mode and not battle_card_row.visible
	controls_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and not controls_open and not camera_button.visible and not battle_back.visible
	battle_deck_tabs[0].pressed.emit()
	controls_button.pressed.emit()
	await get_tree().process_frame
	valid=valid and not cinema_mode and controls_open and camera_button.visible
	valid=valid and battle_card_row.size.x<=1000 and battle_card_row.size.y<=82 and battle_command_rail.size.x<viewport_rect.size.x and battle_header.size.x<viewport_rect.size.x
	for tile in active_cards:
		var sb:StyleBoxFlat=tile.get_theme_stylebox("normal")
		valid=valid and sb.bg_color.a<=0.40
	print("SUBTITLE_HUD_COMPACT=",valid," CARD_ROW=",battle_card_row.size," HEADER=",battle_header.size)
	print("DEFAULT_COLLAPSED_DRAWERS=",valid)
	print("FULLSCREEN_CINEMA=",valid," VIEWPORT=",arena_container.size)
	print("BATTLE_ICON_HUD=",valid)
	print("BATTLE_COMPACT_PORTRAITS=",active_cards.size()," ARENA_SIZE=",arena_container.size," PASS=",valid)
	for tab in battle_deck_tabs:valid=valid and viewport_rect.encloses(tab.get_global_rect())
	var deck_snapshot:Array=decks.duplicate(true)
	var opponent_checks:=0
	for act in range(3):
		for enemy in [false,true]:
			battle_deck_side=1-side if enemy else side
			last_act=-1
			_refresh_active_cards(act)
			valid=valid and active_card_ids==decks[battle_deck_side].slice(act*5,act*5+5)
			if current_locale=="ko":
				for tile in active_cards:valid=valid and _card_label_fits(tile)
			opponent_checks+=1
	_set_battle_deck_choice(false)
	valid=valid and decks==deck_snapshot and opponent_checks==6
	print("BOTH_DECKS_ALL_ACTS=",opponent_checks," IMMUTABLE=",decks==deck_snapshot," PASS=",valid)
	valid=valid and arena_container.size.x>=1200 and viewport_rect.encloses(camera_button.get_global_rect()) and viewport_rect.encloses(battle_back.get_global_rect())
	_toggle_camera()
	valid=valid and camera_focus and arena.focus_enabled
	_toggle_pause()
	valid = valid and paused
	_toggle_pause()
	speed = 1
	var camera_checks:=0
	var focus_min:=INF
	var subtitle_stages:Dictionary={}
	for i in range(360):
		if not running: break
		_process(0.25)
		arena._frame_camera(0.25)
		valid=valid and arena.check_units(battle.units) and arena.check_camera_bounds() and viewport_rect.encloses(log_text.get_global_rect())
		subtitle_stages[subtitle_act]=true
		if battle_subtitle.visible:
			valid=valid and not battle_subtitle.text.is_empty() and subtitle_until>battle.tick*Battle.STEP and battle_subtitle.modulate.a>=0 and battle_subtitle.modulate.a<=1
		camera_checks+=1
		if camera_focus:focus_min=minf(focus_min,arena.view_size)
		if i==120 or i==180:_toggle_camera()
	valid=valid and camera_checks==battle.tick and focus_min<12.0 and subtitle_stages.size()==battle.stages.size()
	print("NATIVE_BATTLE_SUBTITLES=",subtitle_stages.size(),"/",battle.stages.size()," PASS=",valid)
	print("CAMERA_FRAME_CHECKS=",camera_checks," FOCUS_MIN=",focus_min," ARENA_WIDTH=",arena_container.size.x," PASS=",valid)
	valid = valid and battle.finished
	valid = valid and battle.stages.size() in [2,3] and battle.result().seconds == 30.0*battle.stages.size() and not running
	await get_tree().process_frame
	var report:=battle.result()
	valid=valid and final_hero.texture!=null and viewport_rect.encloses(final_hero.get_global_rect())
	valid=valid and results_page.visible and not battle_page.visible and final_scores[0].text==tr("전력 %.0f")%report.human and final_scores[1].text==tr("전력 %.0f")%report.undead
	for i in range(report.stages.size()):
		var st:Dictionary=report.stages[i]
		valid=valid and final_stages[i].text==tr("%d막  ·  인간 전력 %.0f  :  언데드 전력 %.0f")%[i+1,st.human,st.undead] and viewport_rect.encloses(final_stages[i].get_global_rect())
	for b in [final_rematch,final_deck,final_factions]:valid=valid and viewport_rect.encloses(b.get_global_rect())
	print("RESULT_VIEW=",valid," ACTS=",report.stages.size()," FINAL=",final_title.text," REMATCH=",final_rematch.get_global_rect())
	var final_decks:=decks.duplicate(true)
	final_rematch.pressed.emit()
	valid=valid and running and battle_page.visible and not results_page.visible and battle.tick==0 and decks==final_decks
	for i in range(360):
		if running:_process(0.25)
	valid=valid and results_page.visible and battle.finished
	final_factions.pressed.emit()
	valid=valid and faction_page.visible and not running and not results_page.visible and decks==final_decks
	faction_buttons[side].pressed.emit()
	_start()
	for i in range(360):
		if running:_process(0.25)
	valid=valid and results_page.visible and battle.finished
	print("RESULT_NAVIGATION=",valid," DECKS_PRESERVED=",decks==final_decks)
	var model_report := Models.deck_report(decks)
	valid = valid and model_report.total > 0 and model_report.ready + model_report.missing.size() == model_report.total
	print("삼막 UI 확인: 카드 선택=",card_set_count," 슬롯=",slots.size()," 막=",battle.stages.size()," 결과=",battle.result().winner," 모델=",model_report.ready,"/",model_report.total," 검증=",valid)
	final_deck.pressed.emit()
	await get_tree().process_frame
	valid = valid and deck_page.visible and not battle_page.visible and not results_page.visible
	valid=valid and arena.marker_count==0
	print("ARENA_STATIC_INSTANCES=",arena.static_instances," MARKERS_CLEARED=",arena.marker_count==0," CAMERA_RESET=",not camera_focus," WIDTH=",arena_container.size.x)
	print("RETURN_TO_DECK=", valid)
	get_tree().quit(0 if valid else 1)
