extends SceneTree
func _initialize():call_deferred("run")
func run():
	var f:=OS.get_cmdline_user_args()
	var vp:=SubViewport.new()
	vp.size=Vector2i(1200,900)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.47,.47,.45)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.98,.95,.90)
	env.ambient_light_energy=.90
	we.environment=env
	vp.add_child(we)
	for d in [Vector3(-45,-35,0),Vector3(45,145,0)]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=d
		light.light_energy=.55
		vp.add_child(light)
	var cam:=Camera3D.new()
	vp.add_child(cam)
	cam.current=true
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=.68
	cam.near=.01
	var gd:=GLTFDocument.new()
	var st:=GLTFState.new()
	assert(gd.append_from_file(f[0],st)==OK)
	var model:=gd.generate_scene(st)
	vp.add_child(model)
	model.scale=Vector3.ONE*(.56 if f.size()>2 and f[2]=="goose" else (.468 if f.size()>2 and f[2]=="duck" else .432))
	var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	var views:=[
		["side","Idle",Vector3(-1.2,.22,0),Vector3(0,.22,0),Vector3.UP,.68],
		["front","Idle",Vector3(0,.22,-1.2),Vector3(0,.22,0),Vector3.UP,.58],
		["rear","Idle",Vector3(0,.22,1.2),Vector3(0,.22,0),Vector3.UP,.58],
		["dorsal","Fly_Glide",Vector3(0,1.2,0),Vector3(0,.22,0),Vector3(0,0,-1),1.18],
		["ventral","Fly_Glide",Vector3(0,-1.2,0),Vector3(0,.22,0),Vector3(0,0,-1),1.18]
	]
	if f.size()>2 and f[2]=="goose":
		for i in range(3):
			views[i][2].y=.29
			views[i][3].y=.29
			views[i][5]=.80 if i==0 else .76
	for r in views:
		ap.play(r[1]);ap.seek(.25,true);ap.advance(0);ap.pause()
		cam.size=r[5]
		cam.position=r[2]
		cam.look_at(r[3],r[4])
		for k in 5:await process_frame
		await RenderingServer.frame_post_draw
		assert(vp.get_texture().get_image().save_png(f[1]+"_"+r[0]+".png")==OK)
		print("ACTUAL_SOURCE_CAMERA_RENDER ",r[0])
	root.remove_child(vp)
	vp.free()
	quit()
