extends SceneTree
const Interior=preload("res://interior_producer.gd")
func _initialize():call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args()
	var mode:=args[0]
	var render:=args.has("render")
	for sp in [["lisbon_navigators","lisbon"],["antwerp_cabinet","antwerp"],["falun_mine","stockholm"]]:
		for is_low in [false,true]:
			var prefix: String=sp[0]+"_"+("mobile" if is_low else "pc")
			var vp:=SubViewport.new();vp.size=Vector2i(800,360) if is_low else Vector2i(1280,720);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.own_world_3d=true
			root.add_child(vp)
			var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("161714");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("b8a88e");env.ambient_light_energy=.32;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
			var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
			var r:=Interior.new();vp.add_child(r)
			assert(r.configure_existing_atlas(args[1],args[2]))
			assert(r.build({"id":sp[0],"port":sp[1]},is_low))
			var meta: Array=[]
			for mi in r.get_children():
				if not mi is MeshInstance3D:continue
				var fpath:=prefix+"_"+str(mi.name)
				if mode=="export":
					var a:Array=mi.mesh.surface_get_arrays(0)
					var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var t:PackedFloat32Array=a[Mesh.ARRAY_TANGENT];var c:PackedColorArray=a[Mesh.ARRAY_COLOR];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
					assert(a[Mesh.ARRAY_INDEX]==null or a[Mesh.ARRAY_INDEX].is_empty())
					var f:=FileAccess.open(fpath+".raw",FileAccess.WRITE)
					f.store_32(v.size())
					for i in v.size():
						for x in [v[i].x,v[i].y,v[i].z,n[i].x,n[i].y,n[i].z,t[i*4],t[i*4+1],t[i*4+2],t[i*4+3],c[i].r,c[i].g,c[i].b,c[i].a,uv[i].x,uv[i].y]:f.store_float(x)
					f.close()
				else:
					var f:=FileAccess.open(fpath+".opt",FileAccess.READ)
					assert(f!=null)
					var nv:=f.get_32();var ni:=f.get_32()
					var v:=PackedVector3Array();var n:=PackedVector3Array();var t:=PackedFloat32Array();var c:=PackedColorArray();var uv:=PackedVector2Array();var ind:=PackedInt32Array()
					for i in nv:
						v.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
						n.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
						for k in 4:t.append(f.get_float())
						c.append(Color(f.get_float(),f.get_float(),f.get_float(),f.get_float()))
						uv.append(Vector2(f.get_float(),f.get_float()))
					for i in ni:ind.append(f.get_32())
					var a:=[];a.resize(Mesh.ARRAY_MAX)
					a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_TANGENT]=t;a[Mesh.ARRAY_COLOR]=c;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_INDEX]=ind
					var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);mi.mesh=m
					meta.append([str(mi.name),nv,ni])
			await physics_frame
			await physics_frame
			var state:=r.get_world_3d().direct_space_state
			assert(not state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,1.20,-.8),Vector3(float(r.profile.width)*.5+1,1.20,-.8))).is_empty())
			assert(not state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,1,-1.2),Vector3(0,-.5,-1.2))).is_empty())
			assert(state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,1.2,.35),Vector3(0,1.2,-1))).is_empty())
			print("BENCH ",mode," ",prefix," ",JSON.stringify(meta)," collision PASS")
			if render:
				var cam:=Camera3D.new();vp.add_child(cam);cam.current=true;cam.fov=63;cam.near=.035;cam.position=Vector3(0,1.65,-.5);cam.look_at(Vector3(0,1.48,-float(r.profile.depth)+.9))
				for q in 8:await process_frame
				await RenderingServer.frame_post_draw
				assert(vp.get_texture().get_image().save_png(mode+"_"+prefix+".png")==OK)
			root.remove_child(vp);vp.free()
	print("MESHOPT_PROBE_PASS ",mode)
	quit()
