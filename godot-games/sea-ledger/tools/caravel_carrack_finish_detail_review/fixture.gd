extends SceneTree
const CR = preload("res://carrack/roles.gd")
const CARAVEL := {
"caravel_hull_darkwood":["darkwood",1],
"caravel_hull_hull":["hull",1],
"caravel_hull_hull2":["hull2",1],
"caravel_hull_seam":["seam",4],
"caravel_hull_bronze":["bronze",7],
"caravel_hull_wood":["wood",1],
"caravel_hull_pale":["pale",1],
"caravel_hull_decklight":["decklight",1],
"caravel_hull_deck":["deck",1],
"caravel_cannons_black":["black",6],
"caravel_cannons_bronze":["bronze",7],
"caravel_cannons_iron":["iron",7],
"caravel_railings_wood":["wood",4],
"caravel_fittings_darkwood":["darkwood",4],
"caravel_fittings_wood":["wood",4],
"caravel_fittings_seam":["seam",4],
"caravel_fittings_rope":["rope",3],
"caravel_fittings_iron":["iron",7],
"caravel_fittings_window":["window",6],
"caravel_fittings_gold":["gold",7],
"caravel_masts_darkwood":["darkwood",8],
"caravel_masts_bronze":["bronze",7],
"caravel_masts_rope":["rope",3],
"caravel_masts_rig":["rig",3],
"caravel_sails_sail":["sail",2],
"caravel_rigging_wood":["wood",4],
"caravel_rigging_rope":["rope",3],
"caravel_rigging_sailshade":["sailshade",2],
"caravel_flags_wood":["wood",6],
"caravel_flags_red":["red",5],
"caravel_flags_gold":["gold",7],
}
func _initialize():
	call_deferred("run")
func run():
	root.size=Vector2i(800,450)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#182734")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#cbd7e4")
	env.ambient_light_energy=0.75
	var w:=WorldEnvironment.new()
	w.environment=env
	root.add_child(w)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-36,-38,0)
	key.light_color=Color("#ffecd5")
	key.light_energy=1.45
	key.shadow_enabled=false
	root.add_child(key)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-28,125,0)
	fill.light_energy=.45
	root.add_child(fill)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(camera)
	camera.current=true
	for vessel in ["caravel","carrack"]:
		var packed:PackedScene=load("res://"+vessel+"/model.glb")
		if packed==null: push_error("Missing model "+vessel); quit(1);return
		var model=packed.instantiate()
		root.add_child(model)
		var mesh_list=model.find_children("*","MeshInstance3D",true,false)
		var expected=31 if vessel=="caravel" else 41
		if mesh_list.size()!=expected: push_error("Mesh count mismatch "+str(mesh_list.size()));quit(2);return
		var radius:=AABB()
		var first=true
		var overrides=[]
		for inst in mesh_list:
			var m:=inst as MeshInstance3D
			var box: AABB=m.global_transform * m.get_aabb()
			radius=box if first else radius.merge(box)
			first=false
			for surf in range(m.mesh.get_surface_count()):
				var orig:Material=m.mesh.surface_get_material(surf)
				var role=0
				if vessel=="caravel":
					var row:Array=CARAVEL.get(str(m.name),[])
					if row.size()==2 and str(orig.resource_name)==row[0]: role=int(row[1])
				else:
					role=CR.classify(str(m.name),str(orig.resource_name))
				if role==0: push_error("UNKNOWN "+str(m.name)+" / "+str(orig.resource_name));quit(3);return
				if role!=7:
					overrides.append([m,surf,orig,role])
		print("ROLE ",vessel," count=",expected," overrides=",overrides.size())
		var center=radius.get_center()
		camera.size=max(radius.size.y*1.13,radius.size.x*1.13/(800.0/450.0))
		camera.position=center+Vector3(10,7,80)
		camera.look_at(center)
		for phase in ["baseline","off","on"]:
			var shader_path="res://"+vessel+"/"
			if phase=="baseline":shader_path+=("weathered_v3.gdshader" if vessel=="caravel" else "weathered_final.gdshader")
			else:shader_path+="finish_candidate.gdshader"
			var sh:Shader=load(shader_path)
			for row in overrides:
				var m:MeshInstance3D=row[0]
				var surf:int=row[1]
				var orig:StandardMaterial3D=row[2]
				var role:int=row[3]
				var mat:=ShaderMaterial.new()
				mat.shader=sh
				mat.set_shader_parameter("surface_role",role)
				mat.set_shader_parameter("sample_source_skin",false)
				mat.set_shader_parameter("source_has_normals",(m.mesh.surface_get_format(surf)&Mesh.ARRAY_FORMAT_NORMAL)!=0)
				mat.set_shader_parameter("tint",orig.albedo_color.srgb_to_linear())
				mat.set_shader_parameter("to_ship",model.global_transform.affine_inverse()*m.global_transform)
				mat.set_shader_parameter("worn",.67)
				mat.set_shader_parameter("preview_flutter_time",0.0)
				mat.set_shader_parameter("edge_atlas",load("res://"+vessel+"/edge_atlas.png"))
				for prm in ["wood","wood_n","cloth","cloth_n"]:
					mat.set_shader_parameter(prm,load("res://textures/one_"+prm+".webp"))
				if vessel=="caravel":
					mat.set_shader_parameter("optical_edge_mode",str(m.name)=="caravel_sails_sail")
				else:
					mat.set_shader_parameter("sail_profile",CR.sail_profile(str(m.name),role))
					mat.set_shader_parameter("sail_edge_mode",1 if str(m.name)=="carrack_sails_sail" else (2 if str(m.name)=="carrack_sails_sailbright" else 0))
				if phase!="baseline":mat.set_shader_parameter("finish_detail",1.0 if phase=="on" else 0.0)
				m.set_surface_override_material(surf,mat)
			for k in range(3):
				await process_frame
				await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			var path="res://captures/"+vessel+"_"+phase+".png"
			var err=im.save_png(path)
			print("CAPTURE ",path," size=",im.get_size()," err=",err)
			if err!=OK:quit(4);return
		model.queue_free()
		await process_frame
	print("FIXTURE_DONE")
	quit()
