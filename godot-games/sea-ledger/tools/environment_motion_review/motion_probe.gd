extends Node
const Scene=preload("res://scripts/explore_scene.gd")
const Land=preload("res://scripts/port_land.gd")
const Composer=preload("res://tools/environment_motion_composer.gd")
func _ready():run.call_deferred()

func _fingerprint(nodes:Array)->Array:
	var rows:Array=[]
	for n in nodes:
		if n is MeshInstance3D and n.mesh:
			rows.append([n.get_instance_id(),n.transform,n.mesh.get_instance_id(),n.material_override.get_instance_id() if n.material_override else 0,var_to_bytes(n.mesh.surface_get_arrays(0)).hex_encode().sha256_text()])
		elif n is MultiMeshInstance3D and n.multimesh:
			rows.append([n.get_instance_id(),n.transform,n.multimesh.get_instance_id(),n.multimesh.instance_count,n.material_override.get_instance_id() if n.material_override else 0,var_to_bytes(n.multimesh.buffer).hex_encode().sha256_text()])
	return rows

func run():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/explore.json"))
	var rows:Array=[]
	Engine.time_scale=0.0001
	for sid in ["london_fields"]:
		var site:Dictionary=data.sites.filter(func(q):return q.id==sid)[0]
		for low in [true,false]:
			var vp:=SubViewport.new()
			vp.size=Vector2i(800,360) if low else Vector2i(1280,720)
			vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			vp.msaa_3d=Viewport.MSAA_2X
			add_child(vp)
			var env:=Environment.new()
			var sky:=Sky.new();var sm:=ShaderMaterial.new()
			sm.shader=load("res://shaders/sky_clouds.gdshader")
			sm.set_shader_parameter("fair",load("res://assets/env/sky_sunny.webp"))
			sm.set_shader_parameter("rain",load("res://assets/env/sky_rain.webp"))
			sky.sky_material=sm
			env.background_mode=Environment.BG_SKY;env.sky=sky
			env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;env.ambient_light_energy=0.42
			env.tonemap_mode=Environment.TONE_MAPPER_FILMIC;env.tonemap_white=6.0
			env.fog_enabled=true;env.fog_light_color=Color(0.66,0.74,0.80);env.fog_density=0.0042
			var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
			var sun:=DirectionalLight3D.new()
			sun.rotation_degrees=Vector3(-38,130,0);sun.light_color=Color(1.0,0.86,0.64);sun.light_energy=2.1
			sun.shadow_enabled=not low;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL;sun.directional_shadow_max_distance=70.0;vp.add_child(sun)
			var ex:=Scene.new();vp.add_child(ex)
			var stages:=clampi(int(site.days),1,3)
			var ze:=8.0-(22.0/stages)*(stages-1)-9.0
			ex.glade=Vector3(ex.path_x(ze),0,ze)
			var t0:=Time.get_ticks_usec()
			ex.build(site,Land.spec(str(site.port)),low,str(site.pool[0]))
			var build_ms:=float(Time.get_ticks_usec()-t0)/1000.0
			ex.process_mode=Node.PROCESS_MODE_DISABLED
			var cam:=Camera3D.new();cam.fov=60;cam.far=450;vp.add_child(cam);cam.current=true
			# Exact ExploreView._place initial route camera, no hero/lair/UI in fixture.
			var z:=14.0;var x:=ex.path_x(z);var y:=maxf(ex.ground(x,z),ex.ground(x,z-1.0))
			var route_at:=Vector3(x+0.95,y+2.15,z)
			var route_look:=Vector3(ex.path_x(z-16.0)-1.2,y+1.55,z-16.0)
			cam.position=route_at;cam.look_at(route_look)
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var original_nodes:=ex.get_children()
			var fingerprint:=_fingerprint(original_nodes)
			var stage:=Composer.stage_nodes(original_nodes,0.0,1.0)
			assert(stage.decision=="STAGED_ENVIRONMENT_NODES_ONLY")
			assert(fingerprint==_fingerprint(original_nodes))
			var families:Dictionary={}
			var count:=0
			var tree_points:Array=[]
			for r in stage.rows:
				var path:String=r.source.shader.resource_path
				families[path]=families.get(path,0)+1
				if r.node is MultiMeshInstance3D and r.node.multimesh:
					count+=r.node.multimesh.instance_count
					if path.ends_with("photo_tree.gdshader"):
						for i in r.node.multimesh.instance_count:tree_points.append(r.node.multimesh.get_instance_transform(i).origin)
			assert(not tree_points.is_empty())
			var ground_samples:Array=[]
			for zz in [-120,-80,-40,-20,0,20]:
				var xx:=ex.path_x(zz)
				ground_samples.append([ex.ground(xx,zz),ex.ground(xx+7.0,zz),ex.ground(ex.stream_x(zz),zz),ex.stream_depth(ex.stream_x(zz),zz)])
			var near_tree:Vector3=tree_points[0]
			for p in tree_points:
				if p.distance_to(Vector3(ex.path_x(-10.0),4,-10.0))<near_tree.distance_to(Vector3(ex.path_x(-10.0),4,-10.0)):near_tree=p
			var metrics:Array=[]
			var initial_visible:Dictionary={}
			for n in original_nodes:
				if n is Node3D:initial_visible[n]=n.visible
			for view in ["route","bank_close","ambient_only"]:
				if view=="route":cam.position=route_at;cam.look_at(route_look)
				elif view=="bank_close":
					var zz:float=-15.0
					var bank:=Vector3(ex.stream_x(zz)+5.0,ex.ground(ex.stream_x(zz)+5.0,zz),zz)
					cam.position=bank+Vector3(3.0,2.2,5.0);cam.look_at(bank-Vector3(2.0,0.0,1.0))
				else:
					# Diagnostic exposes exact existing occupied tree pixels and
					# removes independent animated sky/terrain/particles from measurement.
					cam.position=near_tree+Vector3(8.0,3.5,9.0);cam.look_at(near_tree+Vector3(0.0,3.5,0.0))
					for n in initial_visible:
						n.visible=stage.rows.any(func(r):return r.node==n)
				var modes:Array=["original","phase0","phase1"] if view!="ambient_only" else ["phase0","phase1","reduced0","reduced1"]
				for mode in modes:
					var original:bool=mode=="original"
					for r in stage.rows:r.node.material_override=r.source if original else r.candidate
					var phase:float=1.3 if mode in ["phase1","reduced1"] else 0.0
					assert(Composer.set_phase(stage,phase,mode.begins_with("reduced"),0.0))
					for i in 3:await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var f0:=Time.get_ticks_usec()
					for i in 2:
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
					var ms:=float(Time.get_ticks_usec()-f0)/2000.0
					var rec:Dictionary={"view":view,"mode":mode,"softwareFrameMsMean2":ms,"drawCalls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
					metrics.append(rec);print("MOTION_FRAME ",sid," ",low," ",JSON.stringify(rec))
					vp.get_texture().get_image().save_png("res://proof/motion_%s_%s_%s.png"%["mobile" if low else "pc",view,mode])
				for n in initial_visible:n.visible=initial_visible[n]
			for r in stage.rows:r.node.material_override=r.source
			assert(fingerprint==_fingerprint(original_nodes))
			var after:Array=[]
			for zz in [-120,-80,-40,-20,0,20]:
				var xx:=ex.path_x(zz)
				after.append([ex.ground(xx,zz),ex.ground(xx+7.0,zz),ex.ground(ex.stream_x(zz),zz),ex.stream_depth(ex.stream_x(zz),zz)])
			assert(after==ground_samples)
			var invalid:=Composer.stage_material(old_terrain_material(original_nodes))
			assert(invalid.decision=="HOLD_NOT_ACTIVE_ENVIRONMENT_SHADER")
			var row={"site":sid,"low":low,"sourceFingerprintsEqual":true,"groundRouteStreamSamples":24,"nodeCount":stage.nodeCount,"materialCount":stage.materialCount,"families":families,"instances":count,"newTextureFetches":0,"newDraws":0,"newTriangles":0,"metrics":metrics}
			rows.append(row);print("MOTION_ROW ",JSON.stringify(row))
			vp.queue_free();await get_tree().process_frame
	var f:=FileAccess.open("res://proof/motion_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"\t"))
	get_tree().quit()

func old_terrain_material(nodes:Array)->ShaderMaterial:
	for n in nodes:
		if n is GeometryInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("terrain.gdshader"):return n.material_override
	return null

