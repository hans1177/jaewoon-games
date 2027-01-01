# Original UI widget. Art is a separate optional real asset, never a screenshot.
extends Button

var portrait: TextureRect
var name_label: Label
var role_label: Label
var cost_label: Label
var missing_label: Label
var source_portrait: Texture2D
var character_portrait := true
var decorative_frame: NinePatchRect
var gem: TextureRect

func _ready() -> void:
	clip_contents = true

func build() -> void:
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 3
	portrait.offset_right = -3
	portrait.offset_top = 3
	portrait.offset_bottom = -44
	portrait.resized.connect(_refresh_portrait_crop)
	missing_label = Label.new()
	missing_label.text = "원화 준비 중"
	missing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	missing_label.add_theme_font_size_override("font_size", 14)
	missing_label.add_theme_color_override("font_color", Color("#8c9aaf"))
	missing_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(missing_label)
	missing_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	missing_label.offset_bottom = -44
	var footer := ColorRect.new()
	footer.color = Color("#141d29")
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -44
	footer.offset_left = 3
	footer.offset_right = -3
	footer.offset_bottom = -3
	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", Color("#f2e9d6"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_label.offset_top = -44
	name_label.offset_bottom = -22
	name_label.clip_text = true
	role_label = Label.new()
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.add_theme_font_size_override("font_size", 13)
	role_label.add_theme_color_override("font_color", Color("#b7c7d9"))
	role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(role_label)
	role_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	role_label.offset_top = -23
	role_label.offset_bottom = -3
	decorative_frame=NinePatchRect.new()
	decorative_frame.texture=load("res://assets/ui/gold_frame.svg") as Texture2D
	decorative_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	decorative_frame.draw_center=false
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		decorative_frame.set_patch_margin(edge,16)
	add_child(decorative_frame)
	decorative_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gem=TextureRect.new()
	gem.texture=load("res://assets/ui/cost_gem.svg") as Texture2D
	gem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gem.position=Vector2(4,4)
	gem.size=Vector2(42,42)
	add_child(gem)
	cost_label=Label.new()
	cost_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cost_label.add_theme_font_size_override("font_size",21)
	cost_label.add_theme_color_override("font_color",Color("#fff6df"))
	cost_label.add_theme_color_override("font_outline_color",Color("#0a1931"))
	cost_label.add_theme_constant_override("outline_size",4)
	cost_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(cost_label)
	cost_label.position=gem.position
	cost_label.size=gem.size

func _refresh_portrait_crop() -> void:
	if source_portrait==null:
		portrait.texture=null
		return
	var src:=source_portrait.get_size()
	var target:=portrait.size
	if target.x<1.0 or target.y<1.0:
		portrait.texture=source_portrait
		return
	var aspect:=target.x/target.y
	var crop:=src
	if src.x/src.y>aspect:
		crop.x=src.y*aspect
	else:
		crop.y=src.x/aspect
	var offset:=(src-crop)*0.5
	if character_portrait:offset.y=0.0 # retain the source head, crop the lower body first.
	var atlas:=AtlasTexture.new()
	atlas.atlas=source_portrait
	atlas.region=Rect2(offset,crop)
	atlas.filter_clip=true
	portrait.texture=atlas

func set_card(card: Array, role: String, art: Texture2D, tint: Color) -> void:
	source_portrait=art
	character_portrait=int(card[4])>0
	_refresh_portrait_crop()
	portrait.visible = art != null
	missing_label.visible = art == null
	name_label.text = str(card[1])
	role_label.text = role
	role_label.modulate = tint
	cost_label.text = str(card[2])
	tooltip_text = "%s · %s · %d" % [card[1], role, card[2]]
