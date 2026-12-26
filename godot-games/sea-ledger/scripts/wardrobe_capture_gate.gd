extends RefCounted
static func inspect(args:PackedStringArray, no_save:bool, renderer:bool)->Dictionary:
	if not no_save:return {"reason":"save_enabled"}
	var path:=""
	var lang:=""
	var mode_count:=0
	var path_count:=0
	var lang_count:=0
	for arg:String in args:
		if arg=="--shot-ui=wardrobe":mode_count+=1
		elif arg.begins_with("--shot="):
			path_count+=1
			path=arg.substr(7)
		elif arg.begins_with("--lang="):
			lang_count+=1
			lang=arg.substr(7)
		elif arg in ["--quality=high","--quality=low"]:pass
		else:return {"reason":"conflicting_argument"}
	if mode_count!=1 or path_count!=1 or lang_count!=1 or lang not in ["ko","en","ja","zh_CN"]:return {"reason":"invalid_mode_or_locale"}
	if not path.is_absolute_path() or path.begins_with("res://") or path.begins_with("user://") or path.get_extension()!="png" or path.simplify_path()!=path:return {"reason":"invalid_path"}
	var folder:=path.get_base_dir()
	if DirAccess.dir_exists_absolute(folder) or FileAccess.file_exists(folder) or not DirAccess.dir_exists_absolute(folder.get_base_dir()):return {"reason":"not_fresh_capture_folder"}
	if not renderer:return {"reason":"renderer_unavailable"}
	return {"path":path,"lang":lang}

static func matches_screen(screen:Image, preview:Image, rect:Rect2, logical:Vector2)->bool:
	if screen==null or preview==null or screen.is_empty() or preview.is_empty() or logical.x<=0 or logical.y<=0:return false
	if not Rect2(Vector2.ZERO,logical).encloses(rect) or rect.size.x<64 or rect.size.y<64:return false
	var bg:=preview.get_pixel(0,0)
	var matched:=0
	var total:=0
	for y in range(1,24):
		for x in range(1,24):
			var uv:=Vector2(x,y)/24.0
			var pp:=Vector2i(uv*Vector2(preview.get_size()))
			var c:=preview.get_pixelv(pp)
			if c.a<0.9 or Vector3(c.r-bg.r,c.g-bg.g,c.b-bg.b).length()<0.12:continue
			total+=1
			var sp:=Vector2i((rect.position+uv*rect.size)/logical*Vector2(screen.get_size()))
			var q:=screen.get_pixelv(sp)
			if Vector3(c.r-q.r,c.g-q.g,c.b-q.b).length()<0.15:matched+=1
	return total>=30 and matched>=total*0.8

static func write_new(screen:Image,path:String)->bool:
	var folder:=path.get_base_dir()
	if DirAccess.dir_exists_absolute(folder) or FileAccess.file_exists(folder):return false
	if DirAccess.make_dir_absolute(folder)!=OK:return false
	var temporary:=folder.path_join("capture_"+str(Time.get_ticks_usec())+".png")
	if FileAccess.file_exists(temporary) or FileAccess.file_exists(path):return false
	if screen.save_png(temporary)!=OK:return false
	if FileAccess.file_exists(path):return false
	return DirAccess.rename_absolute(temporary,path)==OK
