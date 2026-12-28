extends Node
const Scene=preload("res://scripts/explore_scene.gd")
const Land=preload("res://scripts/port_land.gd")
const Composer=preload("res://tools/explore_outdoor_surface_composer.gd")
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
	for sid in ["london_fields","aden_crater"]:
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
			var originals:=ex.get_children();var fingerprint:=_fingerprint(originals)
			var ground:Array=[]
			for zz in [-120,-80,-40,-20,0,20]:
				var xx:=ex.path_x(zz)
				ground.append([ex.ground(xx,zz),ex.ground(xx+7.0,zz),ex.ground(ex.stream_x(zz),zz),ex.stream_depth(ex.stream_x(zz),zz)])
			var t1:=Time.get_ticks_usec()
			var result:=Composer.compose(ex,site,{"bankWetness":0.8,"erosion":0.65,"pathWear":0.0})
			var compose_ms:=float(Time.get_ticks_usec()-t1)/1000.0
			if result.decision!="STAGED_OUTDOOR_SURFACE_ONLY":print("OUTDOOR_HOLD ",JSON.stringify(result));get_tree().quit(2);return
			assert(_fingerprint(originals)==fingerprint)
			var old:MeshInstance3D=result.sourceNode
			var candidate:MeshInstance3D=result.preview
			candidate.visible=false;ex.add_child(candidate)
			var arr:=candidate.mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var masks:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
			var best:=-1;var score:=0.0
			for i in vertices.size():
				var q:=vertices[i]
				if q.z> -70.0 and q.z<5.0 and absf(q.x)<40.0:
					var s:float=masks[i].x if result.stream else masks[i].y
					if s>score:score=s;best=i
			assert(best>=0)
			var at:Vector3=old.to_global(vertices[best])
			var metrics:Array=[]
			# Temporary ground diagnostic only: hide all original foliage/props equally.
			for n in originals:
				if n is Node3D and n != old: n.visible=false
			for view in ["surface_close"]:
				if view=="route":
					cam.position=route_at;cam.look_at(route_look)
				else:
					# Raised inspection camera on existing bank/eroded slope.
					cam.position=at+Vector3(2.5,4.2,4.8);cam.look_at(at)
				for mode in ["original","staged"]:
					var staged:bool=mode=="staged"
					old.visible=not staged;candidate.visible=staged
					for i in 3:await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var f0:=Time.get_ticks_usec()
					for i in 3:
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
					var ms:=float(Time.get_ticks_usec()-f0)/3000.0
					var record:Dictionary={"view":view,"mode":mode,"softwareFrameMsMean3":ms,"drawCalls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
					metrics.append(record);print("OUTDOOR_FRAME ",sid," ",low," ",JSON.stringify(record))
					vp.get_texture().get_image().save_png("res://proof/out_%s_%s_%s_%s.png"%[sid,"mobile" if low else "pc",view,mode])
			var after:Array=[]
			for zz in [-120,-80,-40,-20,0,20]:
				var xx:=ex.path_x(zz)
				after.append([ex.ground(xx,zz),ex.ground(xx+7.0,zz),ex.ground(ex.stream_x(zz),zz),ex.stream_depth(ex.stream_x(zz),zz)])
			assert(ground==after)
			assert(_fingerprint(originals)==fingerprint)
			result.erase("preview");result.erase("sourceNode")
			result["buildMs"]=build_ms;result["composeMs"]=compose_ms;result["sourceNodes"]=originals.size();result["sourceFingerprintsEqual"]=true;result["groundRouteStreamSamples"]=24;result["targetScore"]=score;result["metrics"]=metrics
			rows.append(result);print("OUTDOOR_ROW ",JSON.stringify(result))
			vp.queue_free();await get_tree().process_frame
	var f=FileAccess.open("res://proof/outdoor_close_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"\t"))
	get_tree().quit()

