extends SceneTree
func _initialize():call_deferred("run")
func run():
	var f:=OS.get_cmdline_user_args()
	var vp:=SubViewport.new();vp.size=Vector2i(1280,720);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
	var world:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(.37,.39,.38);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.9,.9,.85);env.ambient_light_energy=.75;world.environment=env;vp.add_child(world)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-42,-35,0);light.light_energy=1.1;light.shadow_enabled=true;vp.add_child(light)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-25,145,0);fill.light_energy=.3;vp.add_child(fill)
	var plane:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(500,500);plane.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.25,.28,.24);mat.roughness=.95;plane.material_override=mat;plane.position.y=-.01;vp.add_child(plane)
	var cam:=Camera3D.new();vp.add_child(cam);cam.current=true;cam.near=.01;cam.fov=39;cam.position=Vector3(.78,.45,.86);cam.look_at(Vector3(0,.23,0))
	var holder:=Node3D.new();vp.add_child(holder)
	var gd:=GLTFDocument.new();var st:=GLTFState.new();assert(gd.append_from_file(f[0],st)==OK);var model:=gd.generate_scene(st);holder.add_child(model);model.scale=Vector3.ONE*(.64 if f.size()>2 and f[2]=="goose" else (.468 if f.size()>2 and f[2]=="duck" else .432))
	holder.rotation.y=PI
	var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	for clip in ["Idle","Fly_Glide","Fly_Flap"]:
		ap.play(clip);ap.seek(.18,true);ap.advance(0);ap.pause()
		holder.position=Vector3(0,0 if clip=="Idle" else .12,0)
		cam.position=Vector3(.78,.45,.86) if clip=="Idle" else Vector3(.98,.55,1.06);cam.look_at(Vector3(0,.24 if clip=="Idle" else .30,0))
		if f.size()>2 and f[2]=="goose":
			cam.position*=1.30
			cam.look_at(Vector3(0,.33 if clip=="Idle" else .38,0))
		for k in 5:await process_frame
		await RenderingServer.frame_post_draw
		assert(vp.get_texture().get_image().save_png(f[1]+"_"+clip+".png")==OK)
		print("ACTUAL_NATIVE_RENDER ",f[1],"_",clip)
	# Authentic gameplay camera distance, neutral fixture only.
	vp.size=Vector2i(800,360);cam.fov=62;cam.position=Vector3(0,1.58,0);cam.rotation=Vector3.ZERO
	holder.position=Vector3(0,1.88,-7.2);holder.rotation.y=PI/2
	ap.play("Fly_Glide");ap.seek(.5,true);ap.advance(0);ap.pause()
	for k in 5:await process_frame
	await RenderingServer.frame_post_draw
	assert(vp.get_texture().get_image().save_png(f[1]+"_mobile_7m.png")==OK)
	root.remove_child(vp);vp.free();quit()
