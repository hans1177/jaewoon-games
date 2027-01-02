extends SceneTree
# GLBS=a.glb,b.glb CLIPS=idle,ready OUT=x.jpg : 오른쪽 앞 45도에서 상체 가까이
func _initialize()->void:
	var w:=Node3D.new();root.add_child(w);var e:=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=Environment.BG_COLOR;e.environment.background_color=Color(.55,.55,.56);e.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.environment.ambient_light_color=Color.WHITE;e.environment.ambient_light_energy=.6;w.add_child(e)
	var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-40,-30,0);w.add_child(l)
	var c:=Camera3D.new();w.add_child(c);c.fov=30;c.current=true;var imgs:=[];var views:=[-35.0,-90.0]
	var gl:=OS.get_environment("GLBS").split(",");var cl:=OS.get_environment("CLIPS").split(",")
	for g in gl:
		var d:=GLTFDocument.new();var st:=GLTFState.new();d.append_from_file(g,st);var n:=d.generate_scene(st);w.add_child(n)
		var ap:AnimationPlayer=n.find_children("*","AnimationPlayer",true,false)[0];var sk:Skeleton3D=n.find_children("*","Skeleton3D",true,false)[0]
		for k in cl:
			ap.play(k);ap.seek(ap.current_animation_length*.3,true);ap.pause()
			var h:=sk.find_bone("hand_r");var f:=sk.find_bone("lowerarm_r")
			await process_frame
			print(g.get_file()," ",k," 팔뚝→손 굽힘 %.0f도"%rad_to_deg((sk.get_bone_global_pose(f).basis.get_rotation_quaternion().inverse()*sk.get_bone_global_pose(h).basis.get_rotation_quaternion()).angle_to(sk.get_bone_rest(h).basis.get_rotation_quaternion())))
			for v in views:
				var a:float=deg_to_rad(v);c.position=Vector3(sin(a)*3.4,1.2,cos(a)*3.4);c.look_at(Vector3(0,1.0,0))
				for q in 3:await process_frame
				await RenderingServer.frame_post_draw
				var im:=root.get_texture().get_image();im.convert(Image.FORMAT_RGB8);imgs.append(im)
		n.queue_free()
	var W:int=imgs[0].get_width();var H:int=imgs[0].get_height();var per:=cl.size()*views.size();var o:=Image.create(W*per,H*gl.size(),false,Image.FORMAT_RGB8)
	for i in imgs.size():o.blit_rect(imgs[i],Rect2i(0,0,W,H),Vector2i(W*(i%per),H*(i/per)))
	o.save_jpg(OS.get_environment("OUT"),.9);quit()
