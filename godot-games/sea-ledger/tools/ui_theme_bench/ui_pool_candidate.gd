extends RefCounted
## Optional immutable-scoped Theme prototypes for read-only market buttons/entries.
## Consumers must not mutate a returned shared StyleBox; per-node overrides replace locally.
const STYLES := ["normal","hover","pressed","focus","disabled"]
const COLORS := ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_outline_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]
const CONSTANTS := ["outline_size","icon_max_width","h_separation"]
var buttons: Dictionary={}
var entries: Dictionary={}
var button_template_builds:=0
var entry_template_builds:=0
var button_hits:=0
var entry_hits:=0
func reset()->void:
	buttons.clear();entries.clear()
func market_button(text:String,kind:String,size:Vector2)->Button:
	var small:=UISkin.small()
	var thin:=small or size.y<52.0
	var cx:=8 if size.x<80.0 else (12 if thin else 18)
	var font_id:=L.title_font.get_instance_id() if L.title_font else 0
	var key: String=JSON.stringify([kind,small,thin,cx,font_id])
	if not buttons.has(key):
		var proto:=UISkin.button("",kind,size)
		var t:=Theme.new()
		for k in STYLES:
			if proto.has_theme_stylebox_override(k):t.set_stylebox(k,"Button",proto.get_theme_stylebox(k))
		for k in COLORS:
			if proto.has_theme_color_override(k):t.set_color(k,"Button",proto.get_theme_color(k))
		for k in CONSTANTS:
			if proto.has_theme_constant_override(k):t.set_constant(k,"Button",proto.get_theme_constant(k))
		if proto.has_theme_font_override("font"):t.set_font("font","Button",proto.get_theme_font("font"))
		if proto.has_theme_font_size_override("font_size"):t.set_font_size("font_size","Button",proto.get_theme_font_size("font_size"))
		proto.free()
		# Bound cache and avoid holding old font instances across repeated language changes.
		if buttons.size()>=24:buttons.clear()
		buttons[key]=t
		button_template_builds+=1
	else:button_hits+=1
	var b:=Button.new()
	b.text=text
	b.custom_minimum_size=size
	b.theme=buttons[key]
	b.expand_icon=true
	UISkin.juice(b)
	return b
func market_entry(b:Button,on:bool)->void:
	if not entries.has(on):
		var t:=Theme.new()
		for st in ["normal","hover","pressed","focus"]:
			var f:=StyleBoxFlat.new()
			f.bg_color=Color(1.0,0.965,0.86) if on else (Color(1.0,0.95,0.82,0.9) if st=="hover" else Color(0.985,0.935,0.80,0.75))
			f.border_color=Color(0.80,0.52,0.16) if on else Color(0.74,0.60,0.38)
			f.set_border_width_all(3 if on else 1)
			f.set_corner_radius_all(8)
			t.set_stylebox(st,"Button",f)
		entries[on]=t
		entry_template_builds+=1
	else:entry_hits+=1
	b.theme=entries[on]
