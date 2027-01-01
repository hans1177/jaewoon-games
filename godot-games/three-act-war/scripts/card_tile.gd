# Original UI widget. Art is a separate optional real asset, never a screenshot.
extends Button

var portrait: TextureRect
var name_label: Label
var role_label: Label
var cost_label: Label
var missing_label: Label

func _ready() -> void:
	clip_contents = true

func build() -> void:
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 3
	portrait.offset_right = -3
	portrait.offset_top = 3
	portrait.offset_bottom = -37
	missing_label = Label.new()
	missing_label.text = "원화 준비 중"
	missing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	missing_label.add_theme_font_size_override("font_size", 14)
	missing_label.add_theme_color_override("font_color", Color("#8c9aaf"))
	missing_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(missing_label)
	missing_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	missing_label.offset_bottom = -35
	var footer := ColorRect.new()
	footer.color = Color("#141d29")
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -37
	footer.offset_left = 3
	footer.offset_right = -3
	footer.offset_bottom = -3
	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", Color("#f2e9d6"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_label.offset_top = -37
	name_label.offset_bottom = -18
	name_label.clip_text = true
	role_label = Label.new()
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.add_theme_font_size_override("font_size", 12)
	role_label.add_theme_color_override("font_color", Color("#b7c7d9"))
	role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(role_label)
	role_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	role_label.offset_top = -19
	role_label.offset_bottom = -3
	cost_label = Label.new()
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.add_theme_font_size_override("font_size", 18)
	cost_label.add_theme_color_override("font_color", Color("#fff2c8"))
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color("#214263")
	badge.border_color = Color("#d9b678")
	badge.set_border_width_all(2)
	badge.set_corner_radius_all(7)
	cost_label.add_theme_stylebox_override("normal", badge)
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cost_label)
	cost_label.position = Vector2(5,5)
	cost_label.size = Vector2(32,30)

func set_card(card: Array, role: String, art: Texture2D, tint: Color) -> void:
	portrait.texture = art
	portrait.visible = art != null
	missing_label.visible = art == null
	name_label.text = str(card[1])
	role_label.text = role
	role_label.modulate = tint
	cost_label.text = str(card[2])
	tooltip_text = "%s · %s · %d" % [card[1], role, card[2]]
