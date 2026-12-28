extends Node
const Scene=preload("res://scripts/explore_scene.gd")
const Land=preload("res://scripts/port_land.gd")
const Composer=preload("res://tools/environment_motion_composer.gd")
const Fast=preload("res://tools/environment_motion_lowcost.gd")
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
		for low in [false,true]:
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
			var fast:=Fast.stage_nodes(original_nodes,0.0,1.0)
			assert(stage.decision=="STAGED_ENVIRONMENT_NODES_ONLY" and fast.decision=="STAGED_ENVIRONMENT_NODES_ONLY")
			assert(stage.nodeCount==fast.nodeCount and fast.optimizedTreeMaterials>0)
			assert(fingerprint==_fingerprint(original_nodes))
			var metrics:Array=[]
			var mode_rows:Dictionary={"A":stage.rows,"B":stage.rows,"C":fast.rows}
			# All three modes warm once before alternating. One frame settle
			# and two measured frames per repeated mode. Fixed camera, source
			# geometry/fingerprints restored; all software timing is local.
			for mode in ["A","B","C"]:
				for r in mode_rows[mode]:r.node.material_override=r.source if mode=="A" else r.candidate
				for i in 4:
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
			var order:Array=["ABC","CBA","BAC","CAB","ACB","BCA"]
			for cycle in order.size():
				for mode in order[cycle]:
					for r in mode_rows[mode]:r.node.material_override=r.source if mode=="A" else r.candidate
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var sample:Array=[]
					for i in 2:
						var tm:=Time.get_ticks_usec()
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
						sample.append(float(Time.get_ticks_usec()-tm)/1000.0)
					var rec:Dictionary={"cycle":cycle,"order":order[cycle],"mode":mode,"sampleMs":sample,"drawCalls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
					metrics.append(rec);print("BENCH_FRAME ",low," ",JSON.stringify(rec))
			for phase in [0.0,1.3]:
				for mode in ["B","C"]:
					for r in mode_rows[mode]:r.node.material_override=r.candidate
					assert(Composer.set_phase(stage if mode=="B" else fast,phase))
					for i in 2:
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
					vp.get_texture().get_image().save_png("res://proof/bench_%s_%s_%s.png"%["mobile" if low else "pc",mode,str(phase)])
			# Existing target-only render: freeze phase and separately change
			# elapsed input. Unrelated terrain/particles hidden equally.
			var initial_visible:Dictionary={}
			for n in original_nodes:
				if n is Node3D:
					initial_visible[n]=n.visible
					n.visible=fast.rows.any(func(r):return r.node==n)
			for r in fast.rows:r.node.material_override=r.candidate
			for elapsed in [0.0,1.3]:
				assert(Fast.set_phase(fast,elapsed,true,0.0))
				for i in 2:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png("res://proof/bench_%s_reduced_%s.png"%["mobile" if low else "pc",str(elapsed)])
			for n in initial_visible:n.visible=initial_visible[n]
			for r in stage.rows:r.node.material_override=r.source
			assert(fingerprint==_fingerprint(original_nodes))
			var row={"site":sid,"low":low,"sourceFingerprintsEqual":true,"nodeCount":stage.nodeCount,"optimizedTreeMaterials":fast.optimizedTreeMaterials,"order":order,"metrics":metrics,"newDraws":0,"newTriangles":0,"newTextureFetches":0}
			rows.append(row);print("BENCH_ROW ",JSON.stringify(row))
			var f:=FileAccess.open("res://proof/bench_motion_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"\t"))
			vp.queue_free();await get_tree().process_frame
	get_tree().quit()
