extends "res://scripts/life_ui_theme.gd"
## Separate per-market trade pool. Same exact original read-only kit from life helper.
## Trade tile styles are immutable; callers needing customization must duplicate locally.
var tiles: Dictionary={}
func reset()->void:
	super.reset()
	tiles.clear()
func market_tile(b:Button,chosen:bool,tag_color:Color)->void:
	var key: String="selected" if chosen else str(tag_color)
	if not tiles.has(key):
		var t:=Theme.new()
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color(1.0,0.97,0.88,0.55) if not chosen else Color(1.0,0.90,0.62,0.85)
		sb.border_color=tag_color if not chosen else Color(0.55,0.32,0.05)
		sb.set_border_width_all(3 if chosen else 1)
		sb.set_corner_radius_all(8)
		for k in ["normal","hover","pressed","focus"]:
			var st:=sb.duplicate() as StyleBoxFlat
			if k=="hover":st.bg_color=st.bg_color.lightened(0.15)
			t.set_stylebox(k,"Button",st)
		# Existing selected/produce/demand/held variants only. Bound future palette changes.
		if tiles.size()>=8:tiles.clear()
		tiles[key]=t
	b.theme=tiles[key]
