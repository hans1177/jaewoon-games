extends Control
class_name AvatarCustomizationPanel
## Optional reviewable customization screen; NOT wired to Title/GameState.
## Caller passes a pinned, validated guarded registry and existing portrait.
## A complete approved preset is selected first, then only valid per-slot IDs.
## No save, no economic mutation, no new avatar construction or asset lookup.
signal apply_requested(selection: Dictionary, portrait: Dictionary)
signal canceled
const KitSkin=preload("res://scripts/ui_skin.gd")
const Access=preload("res://scripts/avatar_appearance_registry_access.gd")
const PortraitReceipt=preload("res://scripts/captain_portrait_session.gd")
const OfferCard=preload("res://scripts/wardrobe_offer_card.gd")
const Offers=preload("res://scripts/wardrobe_offer_catalog.gd")
const Preview=preload("res://scripts/avatar_turntable_preview_safe.gd")
const TABS_ORDER:=["face","body","hair","outfit"]
const WORDS:={
	"title":["선장 꾸미기","Customize captain","船長の容姿","船长外观"],
	"country":["국가","Country","国","国家"],
	"preset":["승인된 전체 복장·체형","Approved full preset","承認済み全身衣装","已审核整体预设"],
	"choose":["전체 프리셋 선택","Choose full preset","全身プリセットを選択","选择整体预设"],
	"quick_random":["랜덤 조합 미리보기","Preview random look","ランダム試着","随机搭配预览"],
	"reset_preview":["미리보기 되돌리기","Reset preview","試着を戻す","重置预览"],
	"preview_area":["전신 미리보기","Full-body preview","全身プレビュー","全身预览"],
	"selection_area":["외형 구성","Appearance options","容姿の設定","外观选项"],
	"presets":["전체 조합","Full looks","全身セット","整体搭配"],
	"presets_short":["조합","Looks","セット","搭配"],
	"portrait_label":["현재 초상화","Current portrait","現在の肖像","当前肖像"],
	"motion_area":["동작 확인","Motion preview","動作確認","动作预览"],
	"face":["얼굴","Face","顔","面容"], "body":["체형","Body","体型","体型"],
	"hair":["머리","Hair","髪型","头发"], "outfit":["복장","Outfit","衣装","服装"],
	"body_proportion":["체형 비율","Proportions","体の比率","身体比例"],
	"eyes":["눈","Eyes","目","眼睛"], "nose":["코","Nose","鼻","鼻子"],
	"mouth":["입","Mouth","口","嘴"], "brows":["눈썹","Brows","眉","眉毛"],
	"skin":["피부색","Skin tone","肌色","肤色"],
	"hair_color":["머리색","Hair color","髪の色","发色"],
	"hair_length":["머리 길이","Hair length","髪の長さ","发长"],
	"hair_part":["가르마","Part","分け目","分发"],
	"hair_bun":["묶음머리","Bun","結い髪","发髻"],
	"beard":["수염","Beard","あごひげ","胡须"], "moustache":["콧수염","Moustache","口ひげ","八字胡"],
	"upperwear":["상의","Upper clothing","上衣","上装"], "lowerwear":["하의","Lower clothing","下衣","下装"],
	"footwear":["신발","Footwear","靴","鞋履"], "headwear":["모자","Headwear","帽子","帽饰"], "accessories":["장신구","Accessories","装身具","饰品"],
	"front":["정면","Front","正面","正面"], "side":["측면","Side","側面","侧面"], "back":["후면","Back","背面","背面"],
	"drag":["끌어서 회전","Drag to rotate","ドラッグで回転","拖动旋转"],
	"expression":["표정","Expression","表情","表情"], "walk":["걸음","Walk","歩行","行走"],
	"apply":["적용","Apply","適用","应用"], "cancel":["취소","Cancel","取消","取消"],
	"current":["현재 선택","Current selection","現在の選択","当前选择"],
	"unavailable":["승인된 모델 준비 중","Awaiting approved models","承認済みモデルの準備中","等待审核模型"],
	"compat":["호환 항목 없음","No compatible option","互換項目なし","无兼容选项"],
	"filtered":["전체 프리셋을 선택하세요","Choose a complete preset","全身プリセットを選んでください","请选择整体预设"],
	"diagnostic":["진단용 비인체 픽스처 — 게임 적용 불가","Diagnostic nonhuman fixture — not playable","診断用非人物データ — ゲーム適用不可","非人物诊断数据—不可用于游戏"],
	"failed":["승인 또는 호환 조건 불충족","Approval/compatibility check failed","承認・互換条件を満たしません","审核或兼容条件未通过"],
	"fallback":["기존 초상화 유지 — 3D 화면 미검증","Existing portrait retained — 3D not verified","既存の肖像を維持 — 3D未検証","保留原肖像—3D未验证"],
	"busy":["확인 중…","Checking…","確認中…","检查中…"],
	"preview_loaded":["승인 모델 미리보기 준비","Approved model preview staged","承認モデル表示準備","已审核模型预览就绪"]
}
const CULTURE_LABELS:={
	"england":["잉글랜드","England","イングランド","英格兰"],"netherlands":["네덜란드","Netherlands","ネーデルラント","尼德兰"],"france":["프랑스","France","フランス","法国"],
	"portugal":["포르투갈","Portugal","ポルトガル","葡萄牙"],"spain":["에스파냐","Spain","スペイン","西班牙"],"venice":["베네치아","Venice","ヴェネツィア","威尼斯"],
	"sweden":["스웨덴","Sweden","スウェーデン","瑞典"],"denmark":["덴마크","Denmark","デンマーク","丹麦"],"ottoman":["오스만","Ottoman","オスマン","奥斯曼"],
	"swahili":["스와힐리","Swahili","スワヒリ","斯瓦希里"],"malabar":["말라바르","Malabar","マラバール","马拉巴尔"],"china":["명","Ming","明","明朝"],
	"korea":["조선","Joseon","朝鮮","朝鲜"],"japan":["일본","Japan","日本","日本"],"new_spain":["메소아메리카","Mesoamerica","メソアメリカ","中部美洲"]
}
func _option_label(item:Dictionary)->String:
	var label:=String(item.label)
	var origins:Variant=item.get("culture_origins",[])
	if not origins is Array or origins.is_empty() or origins.size()>2:return label
	var names:=PackedStringArray()
	var i:=Access.LANGS.find(_lang)
	if i<0:return label
	for origin:Variant in origins:
		if CULTURE_LABELS.has(origin):names.append(String(CULTURE_LABELS[origin][i]))
	return label if names.is_empty() else "/".join(names)+" · "+label

const INK:=Color(0.24,0.15,0.075)
const PAPER:=Color(0.93,0.87,0.73)
const GOLD:=Color(0.68,0.47,0.16)
var _registry:Access
var _fallback:Texture2D
var _lang:="ko"
var _allow_diagnostic:=false
var _busy:=false
var _filter_country:=""
var _refreshing:=false

var _root:VBoxContainer
var _country:OptionButton
var _preset:OptionButton
var _current:Label
var _status:Label
var _tabs:TabBar
var _scroll:ScrollContainer
var _body:BoxContainer
var _preview_column:VBoxContainer
var _controls:VBoxContainer
var _options:VBoxContainer
var _preview:Preview
var _front:Button
var _side:Button
var _back:Button
var _express:OptionButton
var _walk:OptionButton
var _apply:Button
var _cancel:Button
var _country_label:Label
var _preset_label:Label
var _title:Label
var _drag:Label
var _preview_frame:PanelContainer
var _preview_caption:Label
var _selection_caption:Label
var _motion_caption:Label
var _portrait_thumb:TextureRect
var _header:HBoxContainer
var _motion_row:HBoxContainer
var _angles:BoxContainer
var _preview_stack:BoxContainer
var _touch_ratio:=1.0
var _compact_layout:=false
var _category_nav:BoxContainer
var _category_buttons:Dictionary={}
var _selected_section:="presets"
var _preset_group:VBoxContainer
var _options_frame:PanelContainer

func _word(key:String)->String:
	var row:Variant=WORDS.get(key)
	return String(row[Access.LANGS.find(_lang)]) if row is Array and _lang in Access.LANGS else key

func _label(text:String,fontsize:=18)->Label:
	var l:=Label.new()
	l.text=text
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",INK)
	l.set_meta("wardrobe_font_base",fontsize)
	l.add_theme_font_size_override("font_size",ceili(fontsize*_touch_ratio))
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return l

func _button(text:String)->Button:
	var b:=Button.new()
	b.text=text
	b.set_meta("wardrobe_touch_base",Vector2(44,44))
	b.custom_minimum_size=Vector2(44,44)*_touch_ratio
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

func _picker()->OptionButton:
	var b:=OptionButton.new()
	b.custom_minimum_size=Vector2(44,44)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.fit_to_longest_item=false
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	# Popup rows are touchable even on compact phone layouts.
	b.get_popup().add_theme_constant_override("v_separation",ceili(24*_touch_ratio))
	b.get_popup().add_theme_font_size_override("font_size",ceili(20*_touch_ratio))
	return b

func _style(bg:Color,border:Color)->StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=bg
	box.border_color=border
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left=10
	box.content_margin_right=10
	box.content_margin_top=7
	box.content_margin_bottom=7
	return box

func _theme()->Theme:
	var t:=Theme.new()
	t.default_font_size=18
	for typ:String in ["Button","OptionButton"]:
		t.set_color("font_color",typ,INK)
		t.set_color("font_hover_color",typ,INK)
		t.set_stylebox("normal",typ,_style(Color(0.88,0.79,0.57),GOLD))
		t.set_stylebox("hover",typ,_style(Color(0.99,0.90,0.64),GOLD))
		t.set_stylebox("pressed",typ,_style(Color(0.83,0.66,0.33),GOLD))
		t.set_stylebox("disabled",typ,_style(Color(0.79,0.75,0.65),Color(0.65,0.60,0.49)))
		t.set_stylebox("focus",typ,_style(Color(0.99,0.91,0.67,0.0),Color(0.52,0.34,0.08)))
		t.set_color("font_pressed_color",typ,INK)
	var selected:=_style(Color(0.90,0.73,0.38),Color(0.54,0.33,0.09))
	selected.set_border_width_all(2)
	t.set_stylebox("tab_selected","TabBar",selected)
	t.set_stylebox("tab_unselected","TabBar",_style(Color(0.86,0.80,0.64),Color(0.66,0.53,0.29)))
	t.set_stylebox("tab_hovered","TabBar",_style(Color(0.98,0.89,0.63),GOLD))
	t.set_color("font_selected_color","TabBar",INK)
	t.set_color("font_unselected_color","TabBar",INK)
	t.set_color("font_hovered_color","TabBar",INK)
	return t

# Reuse the repository-authored Sea Ledger parchment/ink/gold UI kit only.
# Missing optional art keeps a readable flat fallback, never guessed thumbnails.
func _kit_or_flat(kind:String, fallback:StyleBox, cx:=10, cy:=4)->StyleBox:
	if not ResourceLoader.exists("res://assets/ui/kit/"+kind+"_s.png"):return fallback
	return KitSkin.kit(kind,true,cx,cy)

func _tint_button(b:Button,kind:String)->void:
	var normal:=_kit_or_flat(kind,_style(Color(0.88,0.79,0.57),GOLD))
	b.add_theme_stylebox_override("normal",normal)
	var hover:=_kit_or_flat(kind,_style(Color(0.99,0.90,0.64),GOLD))
	if hover is StyleBoxTexture:hover.modulate_color=Color(1.12,1.10,1.06)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",_kit_or_flat("gold_down" if kind=="ink" else kind+"_down",_style(Color(0.83,0.66,0.33),GOLD)))
	b.add_theme_stylebox_override("disabled",_kit_or_flat("grey",_style(Color(0.79,0.75,0.65),Color(0.65,0.60,0.49))))
	var fg:=Color(1.0,0.94,0.78) if kind in ["gold","ink"] else INK
	# Flat fallback is bright, so use dark readable text when kit is absent.
	if not normal is StyleBoxTexture:fg=INK
	for key:String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:b.add_theme_color_override(key,fg)
	b.add_theme_color_override("font_disabled_color",Color(0.32,0.27,0.20) if not normal is StyleBoxTexture else Color(0.90,0.88,0.84))

func _select_section(section:String)->void:
	if section!="presets" and section not in TABS_ORDER:return
	if _busy:return
	_selected_section=section
	if section in TABS_ORDER:
		_tabs.current_tab=TABS_ORDER.find(section)
		_populate_options()
	_apply_section()
	if section=="presets":_shop_refresh(_scope())
	_scroll.scroll_vertical=0

func _apply_section()->void:
	if not is_instance_valid(_preset_group):return
	var presets:=_selected_section=="presets"
	_preset_group.visible=presets
	_controls.visible=not presets
	_shop_box.visible=presets and _preview_only and not _scope().is_empty() and not _shop_rows.is_empty()
	_selection_caption.text=_word(_selected_section)
	for key:String in _category_buttons:
		var b:Button=_category_buttons[key]
		b.set_pressed_no_signal(key==_selected_section)
		b.disabled=_busy

func _ready()->void:
	theme=_theme()
	var bg:=Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel",_style(Color(0.12,0.085,0.055),Color(0.48,0.30,0.12)))
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side:String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	_root=VBoxContainer.new()
	_root.add_theme_constant_override("separation",6)
	margin.add_child(_root)
	# Stable preview remains in the first pane; long lists scroll independently.
	_header=HBoxContainer.new()
	_header.add_theme_constant_override("separation",10)
	_root.add_child(_header)
	var heading:=VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_header.add_child(heading)
	_title=_label("",24);heading.add_child(_title)
	_title.add_theme_color_override("font_color",Color(1.0,0.91,0.70))
	_title.autowrap_mode=TextServer.AUTOWRAP_OFF
	_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var thumb_frame:=PanelContainer.new()
	thumb_frame.add_theme_stylebox_override("panel",_style(Color(0.29,0.20,0.10),GOLD))
	_header.add_child(thumb_frame)
	_portrait_thumb=TextureRect.new()
	_portrait_thumb.name="ExistingPortraitThumb"
	_portrait_thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_portrait_thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_thumb.custom_minimum_size=Vector2(42,42)
	_portrait_thumb.texture=_fallback
	thumb_frame.add_child(_portrait_thumb)
	thumb_frame.visible=_fallback!=null
	_body=BoxContainer.new()
	_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",12)
	_root.add_child(_body)
	# Always-visible category navigation; detailed options never hide behind presets.
	_category_nav=BoxContainer.new()
	_category_nav.name="WardrobeCategories"
	_category_nav.vertical=true
	_category_nav.add_theme_constant_override("separation",4)
	_body.add_child(_category_nav)
	var category_group:=ButtonGroup.new()
	for key:String in ["presets","face","body","hair","outfit"]:
		var category:=_button("")
		category.name="Category_"+key
		category.toggle_mode=true
		category.button_group=category_group
		category.set_meta("wardrobe_touch_base",Vector2(100,44))
		category.custom_minimum_size=Vector2(100,44)
		category.expand_icon=true
		category.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		var icon_name:String={"presets":"star","face":"mask","body":"crew"}.get(key,"")
		if not icon_name.is_empty():category.icon=KitSkin.icon(icon_name)
		category.add_theme_constant_override("icon_max_width",26)
		_tint_button(category,"ink")
		_category_nav.add_child(category)
		_category_buttons[key]=category
		category.pressed.connect(func():_select_section(key))
	_preview_frame=PanelContainer.new()
	_preview_frame.name="FullBodyPane"
	_preview_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_preview_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_preview_frame.size_flags_stretch_ratio=1.05
	_preview_frame.add_theme_stylebox_override("panel",_kit_or_flat("plate",_style(Color(0.24,0.16,0.095),GOLD),8,5))
	_body.add_child(_preview_frame)
	_preview_column=VBoxContainer.new()
	_preview_column.add_theme_constant_override("separation",4)
	_preview_frame.add_child(_preview_column)
	_preview_caption=_label("",18)
	_preview_caption.add_theme_color_override("font_color",Color(1.0,0.91,0.70))
	_preview_column.add_child(_preview_caption)
	_preview_stack=BoxContainer.new()
	_preview_stack.vertical=true
	_preview_stack.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_preview_stack.add_theme_constant_override("separation",4)
	_preview_column.add_child(_preview_stack)
	_preview=Preview.new()
	_preview.name="ActualAvatarPreview"
	_preview.fallback=_fallback
	_preview.custom_minimum_size=Vector2(160,160)
	_preview.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_preview_stack.add_child(_preview)
	_angles=BoxContainer.new();_preview_stack.add_child(_angles)
	var angle_group:=ButtonGroup.new()
	_front=_button("");_angles.add_child(_front)
	_side=_button("");_angles.add_child(_side)
	_back=_button("");_angles.add_child(_back)
	for b:Button in [_front,_side,_back]:
		b.toggle_mode=true
		b.button_group=angle_group
		_tint_button(b,"ink")
	_front.set_pressed_no_signal(true)
	_drag=_label("",14);_preview_column.add_child(_drag)
	_drag.add_theme_color_override("font_color",Color(1.0,0.91,0.70))
	# Choose motion in the settings scroll, preserving preview pixels on phone.
	_scroll=ScrollContainer.new()
	_scroll.name="AppearanceOptionsScroll"
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio=1.0
	_scroll.follow_focus=true
	_options_frame=PanelContainer.new()
	_options_frame.name="OptionsParchment"
	_options_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_options_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_options_frame.size_flags_stretch_ratio=1.0
	_options_frame.add_theme_stylebox_override("panel",_kit_or_flat("card",_style(PAPER,GOLD),8,5))
	_body.add_child(_options_frame)
	_options_frame.add_child(_scroll)
	var contents:=VBoxContainer.new()
	contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",8)
	_scroll.add_child(contents)
	_selection_caption=_label("",20);contents.add_child(_selection_caption)
	_current=_label("",15);contents.add_child(_current)
	_status=_label("",15);contents.add_child(_status)
	_preset_group=VBoxContainer.new()
	_preset_group.add_theme_constant_override("separation",4)
	contents.add_child(_preset_group)
	var country_row:=HBoxContainer.new();_preset_group.add_child(country_row)
	_country_label=_label("",17)
	_country_label.custom_minimum_size.x=96*_touch_ratio
	_country_label.set_meta("wardrobe_label_width",96)
	_country_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	_country_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_country_label.size_flags_stretch_ratio=0.7
	country_row.add_child(_country_label)
	_country=_picker();_country.size_flags_stretch_ratio=1.4;country_row.add_child(_country)
	_preset_label=_label("",17);_preset_group.add_child(_preset_label)
	_preset=_picker();_preset_group.add_child(_preset)
	var quick_row:=HBoxContainer.new();_preset_group.add_child(quick_row)
	_quick_random=_button("");_quick_random.name="QuickRandomPreview";quick_row.add_child(_quick_random)
	_quick_random.hide();_quick_random.pressed.connect(_random_preset_pressed)
	_reset_preview=_button("");_reset_preview.name="ResetPreview"
	_reset_preview.hide();_reset_preview.pressed.connect(_reset_preview_pressed)
	_controls=VBoxContainer.new()
	_controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	contents.add_child(_controls)
	_tabs=TabBar.new()
	_tabs.custom_minimum_size=Vector2(0,44)
	_tabs.clip_tabs=true
	for _i in TABS_ORDER.size():_tabs.add_tab("")
	_controls.add_child(_tabs)
	_tabs.hide() # category rail is the sole visible navigation, same exact tab slots
	_options=VBoxContainer.new()
	_options.add_theme_constant_override("separation",6)
	_controls.add_child(_options)
	_motion_caption=_label("",18);contents.add_child(_motion_caption)
	_motion_row=HBoxContainer.new();contents.add_child(_motion_row)
	_express=_picker();_motion_row.add_child(_express)
	_walk=_picker();_motion_row.add_child(_walk)
	_shop_box=VBoxContainer.new();contents.add_child(_shop_box)
	_shop_box.hide()
	_shop_heading=_label("",18);_shop_box.add_child(_shop_heading)
	_shop_filter=_picker();_shop_filter.name="OfferCategory";_shop_box.add_child(_shop_filter)
	_shop_picker=_picker();_shop_picker.name="RegisteredOfferList";_shop_box.add_child(_shop_picker)
	_shop_detail=_label("",16);_shop_box.add_child(_shop_detail)
	_shop_card=OfferCard.new();_shop_card.name="ApprovedOfferCard";_shop_box.add_child(_shop_card)
	_shop_card.hide()
	_shop_filter.item_selected.connect(_shop_filter_selected)
	_shop_picker.item_selected.connect(_shop_selected)
	_shop_card.preview_requested.connect(_shop_preview_requested)
	var footer:=HBoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	_root.add_child(footer)
	_cancel=_button("");footer.add_child(_cancel)
	footer.add_child(_reset_preview)
	_apply=_button("");footer.add_child(_apply)
	_tint_button(_cancel,"paper")
	_tint_button(_reset_preview,"paper")
	_tint_button(_apply,"gold")
	_country.item_selected.connect(_country_selected)
	_preset.item_selected.connect(_preset_selected)
	_tabs.tab_changed.connect(func(_i):_populate_options())
	_front.pressed.connect(func():_preview.view_direction("front"))
	_side.pressed.connect(func():_preview.view_direction("side"))
	_back.pressed.connect(func():_preview.view_direction("back"))
	_express.item_selected.connect(func(i):_play_clip(_express,i))
	_walk.item_selected.connect(func(i):_play_clip(_walk,i))
	_apply.pressed.connect(_apply_pressed)
	_cancel.pressed.connect(_cancel_pressed)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_apply_section()
	if _scope()==Access.REAL_SCOPE:_show_preview_selection()
	_refresh()

## Supply an already opened guarded registry and current fallback. Diagnostic
## choice lists are visible only under explicit debug-test mode; never apply.
var _quick_random: Button
var _reset_preview:Button
var _quick_rng := RandomNumberGenerator.new()
var _shop_box: VBoxContainer
var _shop_heading: Label
var _shop_picker: OptionButton
var _shop_detail: Label
var _shop_filter: OptionButton
var _shop_card: OfferCard
var _shop_kind := ""
var _equipped_assembly_id := ""
var _shop_rows: Array[Dictionary] = []
var _shop_choice := ""
var _preview_only := false
var _verified_session_apply := false
var _last_verified_capture: Dictionary={}
var _preview_only_message := ""

## A vetted complete preset can be staged for visual comparison without commit.
func stage_preview_preset(id: String) -> bool:
	if _busy or _scope().is_empty() or not _registry.stage_assembly(id): return false
	_filter_country=String(_registry.token().selection.country)
	_show_preview_selection()
	_refresh()
	return true

func _random_preset_pressed() -> void:
	if not _preview_only or _busy or _scope().is_empty(): return
	var rows:=_registry.approved_assemblies(_lang)
	if rows.size()>1:
		stage_preview_preset(rows[_quick_rng.randi_range(0,rows.size()-1)].id)

## Router supplies only approved offer rows for this exact location.
## Payment labels are informational. No purchase or entitlement action.
func set_shop_offers(rows: Array[Dictionary],equipped_assembly_id: String = "") -> void:
	_shop_rows=rows.duplicate(true)
	_shop_choice=""
	_shop_kind=""
	_equipped_assembly_id=equipped_assembly_id
	if is_node_ready():_refresh()

func _reset_preview_pressed()->void:
	if _busy or _scope().is_empty():return
	if not _registry.rollback():
		_status.text=_word("failed")
		return
	var t:=_registry.token()
	if t.is_empty():return
	_filter_country=String(t.selection.country)
	_show_preview_selection()
	_refresh()

func _shop_word(key: String)->String:
	return Offers.word(key,_lang)

func _shop_refresh(scope: String)->void:
	_shop_box.visible=_selected_section=="presets" and _preview_only and not scope.is_empty() and not _shop_rows.is_empty()
	_shop_picker.clear();_shop_filter.clear()
	_shop_card.hide()
	if not _shop_box.visible:return
	_shop_heading.text=_shop_word("offers")
	_shop_filter.add_item(["모든 아이템","All items","すべてのアイテム","全部物品"][Access.LANGS.find(_lang)])
	_shop_filter.set_item_metadata(0,"")
	_shop_filter.select(0)
	for kind:String in Offers.KINDS:
		_shop_filter.add_item(_shop_word(kind))
		var i:=_shop_filter.item_count-1
		_shop_filter.set_item_metadata(i,kind)
		if kind==_shop_kind:_shop_filter.select(i)
	_shop_filter.disabled=_busy
	_shop_picker.add_item(_shop_word("choose"))
	_shop_picker.set_item_metadata(0,"")
	_shop_picker.select(0)
	var allowed:Dictionary={}
	for a:Dictionary in _registry.approved_assemblies(_lang):allowed[a.id]=true
	for row:Dictionary in _shop_rows:
		if not allowed.has(row.assembly_id) or (_shop_kind!="" and row.access_kind!=_shop_kind):continue
		var labels:Dictionary=row.labels.get(_lang,{})
		if labels.is_empty():continue
		_shop_picker.add_item(_shop_word(row.access_kind)+" · "+String(labels.item))
		var i:=_shop_picker.item_count-1
		_shop_picker.set_item_metadata(i,row.id)
		if row.id==_shop_choice:_shop_picker.select(i)
	_shop_picker.disabled=_busy or _shop_picker.item_count<2
	# Focus the first card for browsing, never stage or equip on focus/filter.
	if _shop_picker.selected==0 and _shop_picker.item_count>1:_shop_picker.select(1)
	_shop_choice=String(_shop_picker.get_item_metadata(_shop_picker.selected))
	_shop_detail_update()

func _shop_filter_selected(i:int)->void:
	if _busy or _refreshing:return
	_shop_kind=String(_shop_filter.get_item_metadata(i))
	_shop_choice=""
	_refresh()

func _shop_selected(i:int)->void:
	if _busy or _refreshing:return
	_shop_choice=String(_shop_picker.get_item_metadata(i))
	_shop_detail_update()

func _shop_detail_update()->void:
	_shop_card.hide()
	_shop_detail.show()
	_shop_detail.text=_shop_word("pending")
	for row:Dictionary in _shop_rows:
		if row.id!=_shop_choice:continue
		# Explicit lock only: current approved data emits no lock, not inferred
		# from a missing ownership entry or an unapproved acquisition condition.
		if _shop_card.configure(row,_lang,_equipped_assembly_id,row.get("locked_explicit",false)==true):
			_shop_card.preview_button.disabled=_busy
			_shop_card.show()
			_shop_detail.hide()
		return

func _shop_preview_requested(offer_id:String)->void:
	if _busy or not _preview_only or not _shop_box.visible or not _shop_card.visible or offer_id!=_shop_choice:return
	for row:Dictionary in _shop_rows:
		if row.id==offer_id:
			stage_preview_preset(row.assembly_id)
			return

func set_verified_session_apply(enabled: bool) -> void:
	_verified_session_apply=enabled
	if is_node_ready():_refresh()

func verified_render_ready()->bool:
	return is_instance_valid(_preview) and _preview.renderer_available() and _preview.has_display_avatar()

func is_capture_busy()->bool:
	return _busy

# Only a successful actual capture currently being dispatched by this panel
# can be accepted by its route. Public signal spoofing is not a receipt.
func dispatched_verified_capture(capture:Dictionary)->bool:
	return not _last_verified_capture.is_empty() and _last_verified_capture==capture and verified_render_ready()

func set_preview_only(enabled: bool, message: String = "") -> void:
	_preview_only = enabled
	_preview_only_message = message
	if is_node_ready(): _refresh()

func configure(registry:Access,existing_portrait:Texture2D,language:="ko",diagnostic_fixture:=false)->void:
	_registry=registry
	_fallback=existing_portrait
	_lang=language if language in Access.LANGS else "ko"
	_allow_diagnostic=diagnostic_fixture and OS.is_debug_build()
	if is_node_ready():
		_preview.fallback=existing_portrait
		_portrait_thumb.texture=existing_portrait
		_portrait_thumb.get_parent().visible=existing_portrait!=null
		_preview.clear_preview()
		_filter_country=""
		if _scope()==Access.REAL_SCOPE:_show_preview_selection()
		_refresh()

func set_locale(lang:String)->bool:
	if not lang in Access.LANGS or _busy:return false
	_lang=lang
	if is_node_ready():_refresh()
	return true

# Window pixels versus stretched canvas units. Do not change the game viewport.
static func physical_touch_ratio(logical:Vector2,pixels:Vector2)->float:
	if logical.x<=0 or logical.y<=0 or pixels.x<=0 or pixels.y<=0:return 1.0
	return maxf(1.0,maxf(logical.x/pixels.x,logical.y/pixels.y))

func _refresh_touch_tree(node:Node)->void:
	if node is Button:
		var base:Vector2=node.get_meta("wardrobe_touch_base",node.custom_minimum_size)
		if not node.has_meta("wardrobe_touch_base"):node.set_meta("wardrobe_touch_base",base)
		node.custom_minimum_size=Vector2(maxf(44,base.x),maxf(44,base.y))*_touch_ratio
		if node is OptionButton:
			node.get_popup().add_theme_constant_override("v_separation",ceili(24*_touch_ratio))
			node.get_popup().add_theme_font_size_override("font_size",ceili(20*_touch_ratio))
	elif node is TabBar:
		node.custom_minimum_size.y=44*_touch_ratio
	if node is Label and node.has_meta("wardrobe_font_base"):
		node.add_theme_font_size_override("font_size",ceili(float(node.get_meta("wardrobe_font_base"))*_touch_ratio))
	if node is Label and node.has_meta("wardrobe_label_width"):
		node.custom_minimum_size.x=float(node.get_meta("wardrobe_label_width"))*_touch_ratio
	for child:Node in node.get_children():_refresh_touch_tree(child)

func _layout()->void:
	if not is_instance_valid(_body):return
	# Real window ratio (e.g. 1600 logical units on an 800px phone).
	# Headless has no physical display; direct layout probes use explicit dimensions.
	var ratio:=1.0 if DisplayServer.get_name()=="headless" else physical_touch_ratio(get_viewport().get_visible_rect().size,Vector2(get_window().size))
	_layout_for_ratio(ratio)

func _layout_for_ratio(ratio:float)->void:
	_touch_ratio=maxf(1.0,ratio)
	var physical_size:=size/_touch_ratio
	var portrait_layout:=physical_size.x<620
	var compact:=physical_size.y<460 or portrait_layout
	_compact_layout=compact
	_body.vertical=portrait_layout
	var compact_landscape:=compact and not portrait_layout
	var nav_parent:Control=_header if compact_landscape else _body
	if _category_nav.get_parent()!=nav_parent:
		_category_nav.reparent(nav_parent,false)
		if nav_parent==_body:_body.move_child(_category_nav,0)
	_category_nav.vertical=not compact
	_category_nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
	for key:String in _category_buttons:
		var category:Button=_category_buttons[key]
		category.set_meta("wardrobe_touch_base",Vector2(44 if compact else 120,44))
		category.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		category.add_theme_constant_override("icon_max_width",ceili((18 if compact else 26)*_touch_ratio))
		category.add_theme_font_size_override("font_size",ceili((14 if compact else 16)*_touch_ratio))
		if compact:category.icon=null
		else:
			var icon_name:String={"presets":"star","face":"mask","body":"crew"}.get(key,"")
			category.icon=KitSkin.icon(icon_name) if not icon_name.is_empty() else null
		category.text=_word("presets_short" if compact and key=="presets" else key)
	var narrow_landscape:=physical_size.y<460 and not portrait_layout
	_preview_stack.vertical=not narrow_landscape
	_angles.vertical=narrow_landscape
	_preview_frame.size_flags_stretch_ratio=1.0 if portrait_layout else 1.40
	_preview.custom_minimum_size=Vector2(0,(120 if physical_size.y<460 else 180)*_touch_ratio)
	_preview_caption.set_meta("wardrobe_font_base",16 if compact else 20)
	_title.set_meta("wardrobe_font_base",18 if compact else 28)
	_preview_caption.visible=not compact
	_drag.visible=not compact and not _front.disabled
	theme.default_font_size=ceili(18*_touch_ratio)
	_refresh_touch_tree(_root)
	for b:Button in [_front,_side,_back,_cancel,_reset_preview,_apply]:b.add_theme_font_size_override("font_size",ceili((14 if compact else 18)*_touch_ratio))
	_portrait_thumb.custom_minimum_size=(Vector2(36,36) if compact else Vector2(48,48))*_touch_ratio
	_preview.set_mobile_mode(compact)
	# Keep the independently scrollable controls usable even below the fold.

func _scope()->String:
	if not is_instance_valid(_registry):return ""
	var scope:=_registry.catalog_scope()
	if scope==Access.DIAGNOSTIC_SCOPE and not _allow_diagnostic:return ""
	return scope

func _refresh()->void:
	if not is_node_ready() or _refreshing:return
	_refreshing=true
	_title.text=_word("title");_country_label.text=_word("country");_preset_label.text=_word("preset")
	_preview_caption.text=_word("preview_area")
	_selection_caption.text=_word(_selected_section)
	for key:String in _category_buttons:_category_buttons[key].text=_word("presets_short" if _compact_layout and key=="presets" else key)
	_motion_caption.text=_word("motion_area")
	_portrait_thumb.tooltip_text=_word("portrait_label")
	_front.text=_word("front");_side.text=_word("side");_back.text=_word("back")
	_cancel.text=_word("cancel");_apply.text=_word("apply");_drag.text=_word("drag")
	for i in TABS_ORDER.size():_tabs.set_tab_title(i,_word(TABS_ORDER[i]))
	var scope:=_scope()
	var t:Dictionary=_registry.token() if not scope.is_empty() else {}
	var active:=not t.is_empty()
	_current.text=_word("current")+": "+(_registry.current_assembly_label(_lang) if active else _word("unavailable"))
	_refresh_assemblies(scope,t)
	_quick_random.text=_word("quick_random")
	_quick_random.visible=_preview_only and not scope.is_empty() and _registry.approved_assemblies(_lang).size()>1
	_quick_random.disabled=_busy
	_reset_preview.text=_word("reset_preview")
	var committed:Dictionary=_registry.token(false) if active else {}
	_reset_preview.visible=active and not committed.is_empty() and t.id!=committed.id
	_reset_preview.disabled=_busy
	_shop_refresh(scope)
	_populate_options()
	_populate_clips()
	_cancel.disabled=_busy
	_apply.disabled=(_preview_only and not _verified_session_apply) or _busy or not active or scope!=Access.REAL_SCOPE or not verified_render_ready()
	_front.disabled=not active or scope!=Access.REAL_SCOPE or _busy or not _preview.has_display_avatar()
	_side.disabled=_front.disabled;_back.disabled=_front.disabled
	_drag.visible=not _front.disabled and not _compact_layout
	_preview.tooltip_text=_word("drag")
	_status.text=_word("busy") if _busy else (_word("diagnostic") if scope==Access.DIAGNOSTIC_SCOPE else _word("preview_loaded") if _preview.has_display_avatar() else _word("fallback") if active else _word("unavailable"))
	if _preview_only and not _preview_only_message.is_empty(): _status.text += "\n" + _preview_only_message
	_apply_section()
	_refresh_touch_tree(_root)
	_refreshing=false

func _refresh_assemblies(scope:String,t:Dictionary)->void:
	_country.clear();_preset.clear()
	var all:Array[Dictionary]=[]
	if not scope.is_empty():all=_registry.approved_assemblies(_lang)
	if all.is_empty():
		_country.add_item(_word("unavailable"));_preset.add_item(_word("unavailable"))
		_country.disabled=true;_preset.disabled=true
		return
	var countries:Dictionary={}
	for row:Dictionary in all:countries[row.country]=row.country_label
	if _filter_country.is_empty() or not countries.has(_filter_country):
		_filter_country=t.selection.country if not t.is_empty() else String(all[0].country)
	for id:Variant in countries:
		_country.add_item(countries[id]);_country.set_item_metadata(_country.item_count-1,id)
		if id==_filter_country:_country.select(_country.item_count-1)
	_country.disabled=_busy or countries.size()<2
	_preset.add_item(_word("choose"))
	_preset.set_item_metadata(0,"")
	_preset.select(0)
	for row:Dictionary in all:
		if row.country!=_filter_country:continue
		_preset.add_item(row.body_label+" · "+row.label)
		var k:=_preset.item_count-1
		_preset.set_item_metadata(k,row.id)
		if not t.is_empty() and row.id==t.id:_preset.select(k)
	_preset.disabled=_busy or _preset.item_count<2

func _country_selected(i:int)->void:
	if _busy or _refreshing:return
	var id:Variant=_country.get_item_metadata(i)
	if id is String and not id.is_empty():
		_filter_country=id
		_refresh()
		# Filter only; actual country/body changes on a full approved selection.

func _preset_selected(i:int)->void:
	if _busy or _refreshing or _scope().is_empty():return
	var id:Variant=_preset.get_item_metadata(i)
	if not id is String or id.is_empty():return
	var ok:=_registry.begin_from(id) if _registry.token(false).is_empty() else _registry.stage_assembly(id)
	if ok:
		_show_preview_selection()
	_refresh()
	if not ok:_status.text=_word("failed")

func _populate_options()->void:
	if not is_instance_valid(_options):return
	for c in _options.get_children():
		_options.remove_child(c)
		c.queue_free()
	var scope:=_scope()
	var t:Dictionary=_registry.token() if not scope.is_empty() else {}
	var tab:String=TABS_ORDER[maxi(0,_tabs.current_tab)]
	var slots:Array=_registry.tab_slots(tab) if not scope.is_empty() else Access.TABS[tab]
	for slot:String in slots:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		_options.add_child(row)
		var l:=_label(_word(slot),16)
		l.size_flags_stretch_ratio=0.7
		l.custom_minimum_size.x=96*_touch_ratio
		l.set_meta("wardrobe_label_width",96)
		l.autowrap_mode=TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(l)
		var picker:=_picker()
		picker.name="Option_"+slot
		picker.size_flags_stretch_ratio=1.4
		row.add_child(picker)
		var choices:Array[Dictionary]=[]
		if not t.is_empty():choices=_registry.options_for(slot,_lang)
		if choices.is_empty():
			picker.add_item(_word("unavailable" if t.is_empty() else "compat"))
			picker.disabled=true
			continue
		for item:Dictionary in choices:
			picker.add_item(_option_label(item))
			var i:=picker.item_count-1
			picker.set_item_metadata(i,item.id)
			if item.id==t.selection[slot]:picker.select(i)
		picker.disabled=_busy or choices.size()<2
		picker.item_selected.connect(func(i:int):_option_selected(slot,picker,i))
		# Short approved lists get readable choice cards; longer lists retain
		# the existing exact picker/metadata path. Cards have no fabricated art.
		if choices.size()>=2 and choices.size()<=4:
			picker.hide()
			var cards:=HFlowContainer.new()
			cards.name="ChoiceCards_"+slot
			cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			cards.size_flags_stretch_ratio=1.4
			row.add_child(cards)
			var group:=ButtonGroup.new()
			for i:int in choices.size():
				var card:=_choice_card(picker.get_item_text(i),i==picker.selected,group)
				cards.add_child(card)
				card.pressed.connect(func():_option_selected(slot,picker,i))

func _choice_card(label:String,selected:bool,group:ButtonGroup)->Button:
	var card:=_button(label)
	card.set_meta("wardrobe_touch_base",Vector2(88,44))
	card.custom_minimum_size=Vector2(88,44)*_touch_ratio
	card.tooltip_text=label
	card.toggle_mode=true
	card.button_group=group
	card.disabled=_busy
	_tint_button(card,"paper")
	card.add_theme_stylebox_override("pressed",_kit_or_flat("gold_down",_style(Color(0.90,0.73,0.38),Color(0.54,0.33,0.09))))
	card.add_theme_color_override("font_pressed_color",Color(0.20,0.11,0.04))
	card.set_pressed_no_signal(selected)
	return card

func _option_selected(slot:String,picker:OptionButton,i:int)->void:
	if _busy or _refreshing or _scope().is_empty() or not is_instance_valid(picker):return
	var id:Variant=picker.get_item_metadata(i)
	if not id is String:return
	var ok:=_registry.stage_options({slot:id})
	if ok:_show_preview_selection()
	_refresh()
	if not ok:_status.text=_word("failed")

func _show_preview_selection()->bool:
	if is_instance_valid(_front):_front.set_pressed_no_signal(true)
	return _preview.show_selection(_registry)

func _populate_clips()->void:
	var choices:Array[Dictionary]=[]
	if _scope()==Access.REAL_SCOPE:choices=_registry.verified_clip_choices(_lang)
	for pair in [[_express,"expression"],[_walk,"walk"]]:
		var p:OptionButton=pair[0]
		var kind:String=pair[1]
		p.clear()
		p.add_item(_word(kind)+" · "+_word("unavailable"))
		p.set_item_metadata(0,"")
		p.select(0)
		for clip:Dictionary in choices:
			if clip.kind==kind:
				p.add_item(clip.label)
				p.set_item_metadata(p.item_count-1,clip.id)
		if p.item_count>1:p.set_item_text(0,_word(kind))
		p.disabled=_busy or p.item_count==1 or not _preview.has_display_avatar()

func _play_clip(p:OptionButton,i:int)->void:
	if _busy or _scope()!=Access.REAL_SCOPE:return
	var id:Variant=p.get_item_metadata(i)
	if id is String and not id.is_empty() and not _preview.play_verified_clip(_registry,id):
		_status.text=_word("failed")

func _apply_pressed()->void:
	if (_preview_only and not _verified_session_apply) or _busy or _scope()!=Access.REAL_SCOPE or not verified_render_ready():
		return
	var previous:=_registry.token(false)
	var draft:=_registry.token()
	if previous.is_empty() or draft.is_empty() or not _registry.commit():return
	var selection:=_registry.export_for_game()
	if selection.is_empty():return
	_busy=true
	_refresh()
	_apply.disabled=true
	var portrait:Dictionary=await _preview.capture_committed_portrait(_registry)
	_busy=false
	var committed:=_registry.token(false)
	if selection!=_registry.export_for_game() or not _registry.current_token_matches(committed,false) or not PortraitReceipt.payload_matches(selection,portrait,committed):
		# Capture failed: restore prior committed registry identity and keep
		# requested appearance as a draft for retry, not as equipped state.
		if _registry.begin_from(previous.id):_registry.stage_assembly(draft.id)
		_show_preview_selection()
		_refresh()
		_status.text=_word("failed")
		return
	_refresh()
	_last_verified_capture=portrait.duplicate(true)
	apply_requested.emit(selection,portrait)
	_last_verified_capture.clear()

func _cancel_pressed()->void:
	if _busy:return
	if not _scope().is_empty():
		_registry.rollback()
		var t:=_registry.token(false)
		_filter_country=String(t.selection.country) if not t.is_empty() else ""
	_preview.clear_preview()
	_refresh()
	canceled.emit()

func focus_full_body_capture()->bool:
	if _scope()!=Access.REAL_SCOPE or _busy or not verified_render_ready():return false
	_front.set_pressed_no_signal(true)
	return _preview.view_direction("front")

func full_body_capture_receipt()->Dictionary:
	if _scope()!=Access.REAL_SCOPE or _busy or not is_visible_in_tree() or not verified_render_ready():return {}
	var receipt:=_preview.full_display_receipt(_registry)
	if receipt.is_empty() or not _preview.get_global_rect().encloses(receipt.rect):return {}
	return receipt
