extends SceneTree
func _initialize():call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args()
	assert(args.size()==3)
	var id:=args[0]
	for low in [false,true]:
		for side in ["source","candidate"]:
			var path:=args[1] if side=="source" else args[2]
			var vp:=SubViewport.new();vp.size=Vector2i(800,360) if low else Vector2i(1280,720);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
			var doc:=GLTFDocument.new();var state:=GLTFState.new()
			assert(doc.append_from_file(path,state)==OK)
			var node:=doc.generate_scene(state) as Node3D;assert(node!=null);vp.add_child(node)
			var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("202428");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("ddd5ca");env.ambient_light_energy=.65;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
			var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
			var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-35,-40,0);key.light_energy=1.35;key.shadow_enabled=false;vp.add_child(key)
			var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-10,140,0);fill.light_energy=.65;vp.add_child(fill)
			var bounds:=AABB();var have:=false;var tris:=0;var nverts:=0;var nbatches:=0
			for mi in node.find_children("*","MeshInstance3D",true,false):
				var mesh:Mesh=mi.mesh
				if mesh==null:continue
				var b:AABB=mi.global_transform*mesh.get_aabb()
				bounds=b if not have else bounds.merge(b);have=true
				for s in mesh.get_surface_count():
					var a:=mesh.surface_get_arrays(s);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];nverts+=v.size();var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array();tris+=(ix.size() if ix.size()>0 else v.size())/3;nbatches+=1
			assert(have)
			var cam:=Camera3D.new();vp.add_child(cam);cam.current=true;cam.fov=42
			var center:=bounds.get_center();var height:=maxf(bounds.size.length(),.001);cam.near=height*.005;cam.far=height*10
			for angle in [0,45,120]:
				var rot:=deg_to_rad(float(angle));cam.position=center+Vector3(sin(rot),.32,cos(rot))*height*1.65;cam.look_at(center,Vector3.UP)
				for f in 8:await process_frame
				await RenderingServer.frame_post_draw
				assert(vp.get_texture().get_image().save_png("%s_%s_%s_%03d.png"%[id,side,"mobile" if low else "pc",angle])==OK)
			print("ACTUAL_PROP ",id," ",side," ",low," bounds ",bounds," tris ",tris," verts ",nverts," material_batches ",nbatches)
			root.remove_child(vp);vp.free()
	print("NATIVE_PROP_REPLAY_PASS ",id)
	quit()
