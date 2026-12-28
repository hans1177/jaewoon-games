extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var world:=Node3D.new()
	root.add_child(world)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#323b43")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#d2d4d0")
	env.environment.ambient_light_energy=.60
	world.add_child(env)
	var floor:=MeshInstance3D.new()
	floor.mesh=PlaneMesh.new()
	floor.mesh.size=Vector2(12,40)
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color("#77796e")
	floor.material_override=m
	world.add_child(floor)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-50,-35,0)
	light.light_energy=.70
	light.shadow_enabled=true
	world.add_child(light)
	var camera:=Camera3D.new()
	camera.fov=34
	camera.current=true
	world.add_child(camera)
	var canvas:=CanvasLayer.new()
	root.add_child(canvas)
	var label:=Label.new()
	label.position=Vector2(12,10)
	label.text="Actual native Godot 4.3 original humanoid rig - left baseline / right review correction"
	label.add_theme_font_size_override("font_size",20)
	canvas.add_child(label)
	for sex in ["m","f"]:
		var actors:Array[Human]=[]
		for i in 2:
			seed(42)
			var h:=Human.new()
			world.add_child(h)
			var look=Human.for_nation("portugal")
			look.sex=sex
			look.arms=""
			h.build(look)
			h.set_process(false)
			h.global_position=Vector3(-1.05 if i==0 else 1.05,0,-8)
			h.alive()
			h.body.contact_enabled=i==1
			h.body.phase_enabled=false
			actors.append(h)
		var tune_by_sex:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/selected_profile.json")).settings[sex]
		for k in 515:
			var t=float(k)/60.0
			var g=actors[0].gait
			var speed=0.0
			if t>=1.0 and t<2.0:speed=lerpf(0.0,float(g.walk.speed),t-1.0)
			elif t>=2.0 and t<4.5:speed=float(g.walk.speed)
			elif t>=4.5 and t<5.5:speed=lerpf(float(g.walk.speed),float(g.run.speed),t-4.5)
			elif t>=5.5 and t<8.0:speed=float(g.run.speed)
			elif t>=8.0 and t<9.5:speed=lerpf(float(g.run.speed),0.0,(t-8.0)/1.5)
			for h in actors:
				h.global_position.z+=speed/60.0
				h.move(speed)
				var tune:Dictionary=tune_by_sex.get(h._state,{})
				h.body.contact.review_cap=float(tune.get("cap",0))
				h.body.contact.review_rate=float(tune.get("rate",0))
				h.body.contact.review_pelvis_cap=float(tune.get("pelvis_cap",0))
				h._process(1.0/60.0)
				h.skel.force_update_all_bone_transforms()
			if k in [195,307,384,500]:
				var z=actors[0].global_position.z
				camera.position=Vector3(0,1.55,z+4.9)
				camera.look_at(Vector3(0,.82,z))
				floor.position.z=z
				label.text="Godot 4.3 original "+sex+" / t="+str(snappedf(t,.01))+"s - baseline left, review right"
				await process_frame
				await RenderingServer.frame_post_draw
				get_root().get_texture().get_image().save_png("res://visual_"+sex+"_"+str(k)+".png")
		for h in actors:h.queue_free()
		await process_frame
	print("ACTUAL_NATIVE_VISUAL 8 frames")
	quit()
