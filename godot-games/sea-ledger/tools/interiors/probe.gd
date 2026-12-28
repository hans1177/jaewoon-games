extends SceneTree
const Interior=preload("res://interior_producer.gd")
func _initialize():call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args()
	var render:=args.has("render")
	var atlas_requested:=args.has("atlas")
	for sp in [["lisbon_navigators","lisbon"],["antwerp_cabinet","antwerp"],["falun_mine","stockholm"]]:
		for is_low in [false,true]:
			var vp:=SubViewport.new();vp.size=Vector2i(800,360) if is_low else Vector2i(1280,720);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.own_world_3d=true
			root.add_child(vp)
			var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("161714");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("b8a88e");env.ambient_light_energy=.32;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
			var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
			var r:=Interior.new();vp.add_child(r)
			if atlas_requested:
				var ai:=args.find("atlas")
				assert(args.size()>ai+2 and r.configure_existing_atlas(args[ai+1],args[ai+2]))
			var ok:bool=r.build({"id":sp[0],"port":sp[1]},is_low)
			print("ACTUAL_INTERIOR ",JSON.stringify(r.receipt))
			assert(ok and r.receipt.route.obstructed_samples==0 and r.receipt.portal_count==1)
			# Physical collision queries: center aisle and doorway clear vs side wall solid.
			await physics_frame
			await physics_frame
			var state:=r.get_world_3d().direct_space_state
			var wall:=float(r.profile.width)*.5
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(0,1.20,-.8),Vector3(wall+1,1.20,-.8))
			assert(not state.intersect_ray(ray).is_empty())
			var floor_ray:=PhysicsRayQueryParameters3D.create(Vector3(0,1.0,-1.2),Vector3(0,-.5,-1.2))
			assert(not state.intersect_ray(floor_ray).is_empty())
			var door_ray:=PhysicsRayQueryParameters3D.create(Vector3(0,1.2,.35),Vector3(0,1.2,-1.0))
			assert(state.intersect_ray(door_ray).is_empty())
			print("ACTUAL_PHYSICS ",sp[0]," ",is_low," door/floor/wall PASS")
			if render:
				var cam:=Camera3D.new();vp.add_child(cam);cam.current=true;cam.fov=63;cam.near=.035;cam.position=Vector3(.0,1.65,-.50);cam.look_at(Vector3(0,1.48,-float(r.profile.depth)+.9))
				for q in 8:await process_frame
				await RenderingServer.frame_post_draw
				var path:="%s_%s_entry.png" % [sp[0],"mobile" if is_low else "pc"]
				assert(vp.get_texture().get_image().save_png(path)==OK)
				if str(r.profile.kind)=="archive":
					cam.position=Vector3(1.15,1.73,-7.0);cam.look_at(Vector3(-1.8,1.15,-10.2))
				else:
					cam.position=Vector3(.2,1.60,-9.0);cam.look_at(Vector3(1.0,1.4,-18.8))
				for q in 6:await process_frame
				await RenderingServer.frame_post_draw
				assert(vp.get_texture().get_image().save_png("%s_%s_detail.png" % [sp[0],"mobile" if is_low else "pc"])==OK)
			root.remove_child(vp);vp.free()
	var bad:=Interior.new();assert(not bad.build({"id":"unknown","port":"lisbon"},false));bad.free()
	print("NATIVE_INTERIOR_PASS 3 profiles × 2 LODs, actual collision checks + unknown site refusal; fixture only")
	quit()
