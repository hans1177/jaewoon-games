extends SceneTree
var UPY:=float(OS.get_environment("UPY"))
func _initialize()->void:
	var w:=Node3D.new();root.add_child(w);var e:=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=Environment.BG_COLOR;e.environment.background_color=Color(.55,.55,.56);e.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.environment.ambient_light_color=Color.WHITE;e.environment.ambient_light_energy=.55;w.add_child(e)
	var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-40,30,0);l.light_energy=1.1;w.add_child(l)
	var d:=GLTFDocument.new();var st:=GLTFState.new();d.append_from_file(OS.get_environment("GLB"),st);var n:=d.generate_scene(st);w.add_child(n)
	var ap:AnimationPlayer=n.find_children("*","AnimationPlayer",true,false)[0];ap.play("idle");ap.seek(.2,true);ap.pause()
	var c:=Camera3D.new();w.add_child(c);c.fov=30;c.current=true;var imgs:=[]
	for v in [[0,1.62,1.15],[45,1.62,1.15],[90,1.62,1.15],[180,1.62,1.15],[10,1.3,5.6],[90,1.3,5.6],[180,1.3,5.6]]:
		var a:=deg_to_rad(float(v[0]));c.position=Vector3(sin(a)*v[2],v[1]+UPY,cos(a)*v[2]);c.look_at(Vector3(0,v[1]+UPY+(0 if v[2]<2 else .1),0))
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image();im.crop(480,640);imgs.append(im)
	var o:=Image.create(480*7,640,false,imgs[0].get_format())
	for k in imgs.size():o.blit_rect(imgs[k],Rect2i(0,0,480,640),Vector2i(480*k,0))
	o.save_jpg(OS.get_environment("OUT"),.9);quit()
