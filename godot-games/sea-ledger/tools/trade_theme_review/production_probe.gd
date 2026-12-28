extends SceneTree
class FixtureHost extends Control:
	func open_graphics()->void: pass
const STYLES=["normal","hover","pressed","focus","disabled"]
func _initialize():call_deferred("run")
func freeze_model(m)->int:
	var count:=0
	for node in m.find_children("*","SubViewportContainer",true,false):
		if node.get_script() and node.get_script().resource_path=="res://scripts/model_view.gd" and node.holder:
			node.set_process(false)
			node.yaw=node.sway_c if node.sway else 0.6
			node.holder.rotation.y=node.yaw
			count+=1
	return count
func stable(m)->void:
	freeze_model(m)
	for f in 7:await process_frame
	freeze_model(m)
	await RenderingServer.frame_post_draw
func style_signature(s:StyleBox)->Array:
	var result=[]
	for prop in s.get_property_list():
		var n:=str(prop.name)
		if n.begins_with("resource_") or n=="resource_local_to_scene" or n=="script" or (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0:continue
		var v:Variant=s.get(n)
		if v is Texture2D:v=v.resource_path
		result.append([n,str(v)])
	return result
func _grid(m)->GridContainer:
	for node in m.list.find_children("*","GridContainer",true,false):
		if node.is_visible_in_tree():return node
	return null
func collect(m)->Dictionary:
	var ids:Dictionary={};var scoped_ids:Dictionary={};var textures:Dictionary={};var signatures=[]
	var nodes=m.find_children("*","Button",true,false)
	var grid:=_grid(m)
	var scoped_buttons:=0
	for b in nodes:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.visible:continue
		var parent=b.get_parent()
		var scoped:bool=(grid!=null and grid.is_ancestor_of(b)) or m.fr.info.is_ancestor_of(b) or m.fr.acts.is_ancestor_of(b)
		if scoped:scoped_buttons+=1
		var s=[]
		for k in STYLES:
			var style=b.get_theme_stylebox(k);ids[style.get_instance_id()]=true
			if scoped:
				scoped_ids[style.get_instance_id()]=true
				if style is StyleBoxTexture and style.texture:textures[style.texture.resource_path]=style.texture
			s.append(style_signature(style))
		var colors=[]
		for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_outline_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:colors.append(str(b.get_theme_color(k)))
		var constants=[]
		for k in ["outline_size","icon_max_width","h_separation"]:constants.append(b.get_theme_constant(k))
		signatures.append([b.text,b.disabled,str(b.get_global_rect()),str(b.custom_minimum_size),str(b.get_combined_minimum_size()),b.get_theme_font_size("font_size"),colors,constants,s])
	var tex_bytes:=0
	for tex in textures.values():
		var im:Image=tex.get_image()
		if im:tex_bytes+=im.get_data_size()
	return {"buttons":signatures.size(),"unique_styles":ids.size(),"scoped_buttons":scoped_buttons,"scoped_styles":scoped_ids.size(),"scoped_texture_cpu_image_bytes":tex_bytes,"signatures":signatures}
func click(b:Button)->void:
	assert(b!=null and b.is_visible_in_tree() and not b.disabled)
	var original=[]
	for k in STYLES:original.append(style_signature(b.get_theme_stylebox(k)))
	var point:=b.get_global_rect().get_center()
	var mv:=InputEventMouseMotion.new();mv.position=point;mv.global_position=point;root.push_input(mv,true)
	var p:=InputEventMouseButton.new();p.position=point;p.global_position=point;p.button_index=MOUSE_BUTTON_LEFT;p.pressed=true;root.push_input(p,true)
	await process_frame
	for i in STYLES.size():assert(original[i]==style_signature(b.get_theme_stylebox(STYLES[i])))
	var u:=InputEventMouseButton.new();u.position=point;u.global_position=point;u.button_index=MOUSE_BUTTON_LEFT;u.pressed=false;root.push_input(u,true)
func run():
	var args:=OS.get_cmdline_user_args()
	for mode in ["production"]:await run_case(args,mode)
	quit()
func run_case(args:PackedStringArray,mode:String):
	var lang:=args[1];var mobile:=args[2]=="mobile"
	root.size=Vector2i(800,360) if mobile else Vector2i(1280,720);DisplayServer.window_set_size(root.size)
	var locale=root.get_node("L");locale.lang=lang;locale._apply_fonts()
	var gs=root.get_node("GameState");gs.no_save=true;gs.new_game("portugal");gs.day=6
	gs.cargo={"salt":3};gs.basis={"salt":10}
	var economic=[gs.coins,gs.cargo.duplicate(true),gs.basis.duplicate(true),gs.day,gs.ledger.duplicate(true)]
	var host:=FixtureHost.new();root.add_child(host);current_scene=host;host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m=load("res://scripts/market_ui.gd").new();host.add_child(m);m.port_id=gs.port_id;m.tab="goods"
	var times=[]
	for rep in 4:
		var start:=Time.get_ticks_usec();m.refresh();times.append((Time.get_ticks_usec()-start)/1000.0);await stable(m)
	assert(m.sel_gid=="salt")
	var first=collect(m)
	var prefix=args[4]+"/"+lang+"_"+args[2]+"_"+mode
	var models:=freeze_model(m);if not mobile:assert(models>0)
	assert(root.get_texture().get_image().save_png(prefix+"_initial.png")==OK)
	var sugar:Button=null
	for b in _grid(m).find_children("*","Button",true,false):
		if not b.is_visible_in_tree():continue
		for l in b.find_children("*","Label",true,false):
			if l.text==gs.good_name("sugar"):sugar=b;break
		if sugar:break
	assert(sugar!=null and sugar.theme in m._trade_theme_pool.tiles.values());await click(sugar);await stable(m)
	assert(m.sel_gid=="sugar" and m.qty==1)
	if mobile:assert(m.fr.pop)
	var selected=collect(m);assert(root.get_texture().get_image().save_png(prefix+"_selected.png")==OK)
	var plus:Button=null
	for b in m.find_children("*","Button",true,false):
		if b.text==("+1" if mobile else "+") and b.is_visible_in_tree():plus=b;break
	assert(plus!=null and not plus.disabled and plus.theme in m._trade_theme_pool.buttons.values());await click(plus);await stable(m)
	assert(m.qty==2)
	var quantity=collect(m);assert(root.get_texture().get_image().save_png(prefix+"_quantity.png")==OK)
	if mobile:
		assert(m.fr.x_btn.is_visible_in_tree())
		await click(m.fr.x_btn);await stable(m)
		assert(not m.fr.pop)

	# No buy/sell/haggle or other transaction callback invoked.
	assert(economic==[gs.coins,gs.cargo,gs.basis,gs.day,gs.ledger])
	var pool=m._trade_theme_pool
	var a=pool.market_button("A","paper",Vector2(52,52));var b=pool.market_button("B","paper",Vector2(52,52))
	var old:int=b.get_theme_stylebox("normal").get_instance_id()
	var disabled_sig:=style_signature(b.get_theme_stylebox("disabled"));a.disabled=true
	assert(disabled_sig==style_signature(b.get_theme_stylebox("disabled")))
	a.add_theme_stylebox_override("normal",a.get_theme_stylebox("normal").duplicate())
	assert(a.get_theme_stylebox("normal").get_instance_id()!=old and b.get_theme_stylebox("normal").get_instance_id()==old)
	a.free();b.free()
	var old_font_id:int=pool._font_id
	locale.lang="en" if lang!="en" else "ja";locale._apply_fonts()
	var new_button:Button=pool.market_button("new","paper",Vector2(52,52))
	assert(pool._font_id!=old_font_id and pool.buttons.size()==1)
	new_button.free();locale.lang=lang;locale._apply_fonts()
	m.tab="port";m.refresh()
	assert(pool.buttons.is_empty() and pool.tiles.is_empty() and pool.entries.is_empty())

	var out={"lang":lang,"mobile":mobile,"mode":mode,"native_pc_model":models>0,"refresh_ms":times,"initial":first,"selected":selected,"quantity":quantity,"actual_tile_pointer":true,"actual_quantity_pointer":true,"economic_unchanged":true,"local_override_isolation":true,"actual_shared_press_hover_unchanged":true,"disabled_state_unchanged":true,"locale_cache_invalidated":true,"cross_screen_cache_cleared":true,"mobile_popup_close":mobile,"actual_game_save":false}
	var f:=FileAccess.open(prefix+".json",FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
	print("TRADE_NATIVE_PASS ",lang," ",args[2]," ",mode," ",first.buttons," styles ",first.unique_styles," selected ",selected.unique_styles," quantity ",quantity.unique_styles," ms ",times)
	current_scene=null;host.queue_free();await process_frame;await process_frame
