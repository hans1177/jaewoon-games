extends PanelContainer
const Catalog = preload("res://scripts/wardrobe_offer_catalog.gd")
signal preview_requested(offer_id: String)
var preview_button: Button
const EXTRA := {"equipped":["착용 중인 전체 조합","Equipped complete look","装備中の全身組合せ","已装备整体搭配"],"locked":["해금 필요","Locked","解放が必要","需要解锁"],"outfit":["복장","Clothing","衣装","服装"],"headwear":["모자","Headwear","帽子","头饰"],"footwear":["신발","Footwear","履物","鞋履"],"accessories":["장신구","Accessories","装飾品","配饰"],"hair":["헤어·수염","Hair & beard","髪・髭","头发·胡须"],"identity":["외형","Appearance","外見","外观"]}
const INK := Color(0.21,0.14,0.08)
const GREEN := Color(0.15,0.31,0.23)
func _word(key:String, lang:String)->String:
	if EXTRA.has(key): return String(EXTRA[key][maxi(0,["ko","en","ja","zh_CN"].find(lang))])
	return Catalog.word(key,lang)
func _category(slot:String)->String:
	if slot in ["outfit","upperwear","lowerwear"]: return "outfit"
	if slot in ["headwear","footwear","accessories"]: return slot
	if slot.begins_with("hair") or slot in ["beard","moustache"]: return "hair"
	return "identity"
func _label(txt:String, sz:int, color:Color=INK)->Label:
	var l:=Label.new()
	l.text=txt;l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return l
func _texture(icon:Texture2D,n:int)->TextureRect:
	var t:=TextureRect.new()
	t.texture=icon;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size=Vector2(n,n);t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return t
# Resolve the existing skin at runtime after autoload L is ready. This also
# preserves standalone diagnostic preload/compiled registry tests.
func _skin()->Script:
	return load("res://scripts/ui_skin.gd")

func _status_icon(key:String)->Texture2D:
	if key in ["free","cash","owned","equipped"]:
		var path:="res://assets/ui/status/%s.svg"%key
		if ResourceLoader.exists(path): return load(path) as Texture2D
	return _skin().icon({"free":"quest","cash":"book","owned":"book","equipped":"crew"}.get(key,key))
func _badge(txt:String,icon:String,color:Color)->HBoxContainer:
	var h:=HBoxContainer.new();h.add_theme_constant_override("separation",6);h.add_child(_texture(_status_icon(icon),25));h.add_child(_label(txt,17,color))
	return h
## Only a row returned from approved catalog.rows_for. No item entitlement.
func configure(row:Dictionary,lang:String,equipped_assembly_id:String="",locked_explicit:bool=false)->bool:
	if not row.get("access_kind","") in Catalog.KINDS or row.get("effect_kind","")!="appearance_only":return false
	var labels:Dictionary=row.get("labels",{}).get(lang,{})
	if labels.get("item","")=="" or labels.get("look","")=="" or row.get("id","")=="" or row.get("assembly_id","")=="" or not row.get("slot","") is String:return false
	for c in get_children():remove_child(c);c.queue_free()
	var skin:=_skin()
	add_theme_stylebox_override("panel",skin.card(skin.small()))
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",8);add_child(col)
	var header:=HBoxContainer.new();header.add_theme_constant_override("separation",10);col.add_child(header)
	var cat:=_category(str(row.slot))
	# Never load a path from a row. Source verified kit fallback.
	var category_icon:String={"outfit":"crate","headwear":"crew","footwear":"crate","accessories":"gem","hair":"crew","identity":"mask"}.get(cat,"crew")
	header.add_child(_texture(skin.icon(category_icon),54 if skin.small() else 74))
	var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(body)
	body.add_child(_label(_word(cat,lang),15,Color(.40,.30,.17)));body.add_child(_label(str(labels.item),23));body.add_child(_label(str(labels.look),16))
	var acq:String=row.access_kind
	col.add_child(_badge(_word(acq,lang),{"starter_free":"free","earned_unlock":"quest","game_currency":"coin","cash_cosmetic":"cash"}[acq],INK))
	var equipped:bool=equipped_assembly_id==str(row.assembly_id)
	var owned:bool=bool(row.get("owned_look",false))
	if equipped and owned:col.add_child(_badge(_word("equipped",lang),"equipped",GREEN))
	elif owned:col.add_child(_badge(_word("owned_look",lang),"owned",GREEN))
	elif locked_explicit:col.add_child(_badge(_word("locked",lang),"lock",INK))
	else:col.add_child(_label(_word("unowned_look",lang),17))
	col.add_child(_label(_word(acq+"_note",lang),15));col.add_child(_label(_word("appearance_only",lang),15))
	col.add_child(_label(_word("owned_note",lang),15))
	var preview:Button=skin.button(_word("preview",lang),"gold",Vector2(0,68));preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var focus:=StyleBoxFlat.new();focus.draw_center=false;focus.border_color=Color(.19,.35,.48);focus.set_border_width_all(3);focus.set_corner_radius_all(6);preview.add_theme_stylebox_override("focus",focus)
	col.add_child(preview)
	preview.name="OfferPreviewOnly"
	preview_button=preview
	var offer_id:String=row.id
	preview.pressed.connect(func():preview_requested.emit(offer_id))
	return true
