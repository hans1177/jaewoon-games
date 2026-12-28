extends SceneTree

const STYLES=["normal","hover","pressed","focus","disabled"]
class FixtureHost extends Control:
	func open_graphics()->void: pass # unrelated settings callback, not exercised
func _initialize():call_deferred("run")
func stable()->void:
	for f in 6:await process_frame
	await RenderingServer.frame_post_draw
func style_signature(s:StyleBox)->Array:
	var result=[]
	for prop in s.get_property_list():
		var n:=str(prop.name)
		if n.begins_with("resource_") or n=="resource_local_to_scene" or n=="script" or (int(prop.usage) & PROPERTY_USAGE_STORAGE)==0:continue
		var v:Variant=s.get(n)
		if v is Texture2D: v=v.resource_path
		result.append([n,str(v)])
	return result
func collect(m)->Dictionary:
	var ids:Dictionary={}
	var scoped_ids:Dictionary={}
	var scoped_buttons:=0
	var textures:Dictionary={}
	var signatures=[]
	var ctrls= m.find_children("*","Button",true,false)
	var seen:Dictionary={}
	for it in m.items:
		for b in it.buttons:
			if not ctrls.has(b):ctrls.append(b)
	for b in ctrls:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or seen.has(b.get_instance_id()):continue
		seen[b.get_instance_id()]=true
		if not b.visible:continue
		var entry=b.has_meta("item")
		var scoped:bool=entry or b.has_meta("vibe_scope")
		if scoped:scoped_buttons+=1
		var s=[]
		for k in STYLES:
			var style=b.get_theme_stylebox(k)
			ids[style.get_instance_id()]=true
			if scoped:
				scoped_ids[style.get_instance_id()]=true
				if style is StyleBoxTexture and style.texture: textures[style.texture.resource_path]=style.texture
			s.append(style_signature(style))
		var colors=[]
		for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_outline_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			colors.append(str(b.get_theme_color(k)))
		var constants=[]
		for k in ["outline_size","icon_max_width","h_separation"]:constants.append(b.get_theme_constant(k))
		var font=b.get_theme_font("font")
		var rect=b.get_global_rect() if b.is_inside_tree() else Rect2()
		signatures.append([b.text,b.disabled,entry,str(rect),str(b.custom_minimum_size),str(b.get_combined_minimum_size()),b.get_theme_font_size("font_size"),colors,constants,s,str(font.resource_path) if font else ""])
	var texture_bytes:=0
	for tex in textures.values():
		var im:Image=tex.get_image()
		if im:texture_bytes+=im.get_data_size()
	return {"buttons":signatures.size(),"unique_style_resources":ids.size(),"scoped_buttons":scoped_buttons,"scoped_style_resources":scoped_ids.size(),"unique_scoped_style_textures":textures.size(),"scoped_texture_cpu_image_bytes":texture_bytes,"signatures":signatures}
func run():
	var args:=OS.get_cmdline_user_args()
	for mode in (["base","button","entry","both"] if args[3]=="all" else [args[3]]):
		await run_case(args,mode)
	quit()
func run_case(args:PackedStringArray,mode:String):
	var lang:String=args[1];var mobile:=args[2]=="mobile"
	root.size=Vector2i(800,360) if mobile else Vector2i(1280,720)
	DisplayServer.window_set_size(root.size)
	var locale=root.get_node("L");locale.lang=lang;locale._apply_fonts()
	var gs=root.get_node("GameState");gs.no_save=true;gs.new_game("portugal");gs.day=6
	var host:=FixtureHost.new();root.add_child(host);current_scene=host;host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m=load("res://scripts/market_ui.gd").new();host.add_child(m);m._ui_bench_mode=mode;m.port_id=gs.port_id;m.tab="life"
	var time=[]
	for rep in 4:
		var start=Time.get_ticks_usec()
		m.refresh()
		time.append((Time.get_ticks_usec()-start)/1000.0)
		await stable()
	var before=collect(m)
	var folder:String=args[4]; var prefix=folder+"/"+lang+"_"+args[2]+"_"+mode
	assert(root.get_texture().get_image().save_png(prefix+"_all.png")==OK)
	# Real existing cooking filter button callback using its actual current rectangle and pointer events.
	var target:Button=null
	for b in m.find_children("*","Button",true,false):
		if b.text==locale.t("RM_COOK") and b.is_visible_in_tree():target=b;break
	assert(target!=null and not target.disabled)
	var position:=target.get_global_rect().get_center();print("TARGET ",target.text," ",position," viewport ",root.get_visible_rect())
	var move:=InputEventMouseMotion.new();move.position=position;move.global_position=position;root.push_input(move,true)
	var ev:=InputEventMouseButton.new();ev.position=position;ev.global_position=position;ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;root.push_input(ev,true)
	ev=InputEventMouseButton.new();ev.position=position;ev.global_position=position;ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=false;root.push_input(ev,true)
	await stable()
	assert(m.life_focus=="cook")
	var after=collect(m)
	assert(root.get_texture().get_image().save_png(prefix+"_cook.png")==OK)
	# Verify local style overrides cannot mutate the shared cached prototype.
	var p=m._ui_bench_pool
	var a=p.market_button("A","gold",Vector2(150,58));var b=p.market_button("B","gold",Vector2(150,58))
	var old:int=b.get_theme_stylebox("normal").get_instance_id()
	a.add_theme_stylebox_override("normal",a.get_theme_stylebox("normal").duplicate())
	assert(a.get_theme_stylebox("normal").get_instance_id()!=old and b.get_theme_stylebox("normal").get_instance_id()==old)
	a.free();b.free()
	var out={"lang":lang,"mobile":mobile,"mode":mode,"refresh_ms":time,"before":before,"after":after,"actual_pointer_cook":true,"local_override_isolation":true,"button_template_builds":p.button_template_builds,"entry_template_builds":p.entry_template_builds,"button_cache_hits":p.button_hits,"entry_cache_hits":p.entry_hits,"actual_game_save":false}
	var file:=FileAccess.open(prefix+".json",FileAccess.WRITE);file.store_string(JSON.stringify(out));file.close()
	print("UI_NATIVE_PASS ",lang," ",args[2]," ",mode," ",before.buttons," styles ",before.unique_style_resources," cook ",after.buttons," styles ",after.unique_style_resources," ms ",time)
	current_scene=null;host.queue_free()
	await process_frame
	await process_frame

