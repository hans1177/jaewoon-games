extends SceneTree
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
func _initialize():call_deferred("run")
func count_tri(mesh:Mesh)->int:
	var n=0
	for i in range(mesh.get_surface_count()):
		var a=mesh.surface_get_arrays(i)
		n+= (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].size()>0 else a[Mesh.ARRAY_VERTEX].size())/3
	return n
func mesh_map(model:Node)->Dictionary:
	var m={}
	for inst in model.find_children("*","MeshInstance3D",true,false): m[str(inst.name)]=inst
	return m
func run():
	root.size=Vector2i(800,450)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#182734")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#cedbea")
	env.ambient_light_energy=.7
	var w=WorldEnvironment.new()
	w.environment=env
	root.add_child(w)
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-38,-46,0)
	key.light_color=Color("#ffedd6")
	key.light_energy=1.65
	root.add_child(key)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-20,120,0)
	fill.light_energy=.40
	root.add_child(fill)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	cam.current=true
	var m0=load("res://original.glb").instantiate()
	var m1=load("res://refined_v2.glb").instantiate()
	root.add_child(m0)
	root.add_child(m1)
	var a=mesh_map(m0)
	var b=mesh_map(m1)
	if a.size()!=31 or b.size()!=31:push_error("Mesh count mismatch");quit(2);return
	var base_total=0;var cand_total=0;var untouched=0
	for k in a:
		var p:MeshInstance3D=a[k];var q:MeshInstance3D=b[k]
		base_total+=count_tri(p.mesh);cand_total+=count_tri(q.mesh)
		if p.transform!=q.transform:push_error("Transform mismatch "+k);quit(3);return
		if k=="caravel_railings_wood":
			print("RAIL ", count_tri(p.mesh),"->",count_tri(q.mesh)," surfaces ",p.mesh.get_surface_count(),"->",q.mesh.get_surface_count(), " bounds ",p.get_aabb()," / ",q.get_aabb())
			if count_tri(p.mesh)!=2560 or count_tri(q.mesh)!=4672 or q.mesh.get_surface_count()!=2:push_error("Rail counts");quit(4);return
			for i in range(q.mesh.get_surface_count()):
				if q.mesh.surface_get_material(i).resource_name!=p.mesh.surface_get_material(0).resource_name:push_error("Rail material mismatch");quit(5);return
			if q.mesh.surface_get_arrays(1)[Mesh.ARRAY_NORMAL]==null:push_error("Refined normals missing");quit(6);return
		else:
			if p.mesh.get_surface_count()!=q.mesh.get_surface_count():push_error("Surface mismatch "+k);quit(7);return
			for i in range(p.mesh.get_surface_count()):
				var aa=p.mesh.surface_get_arrays(i);var bb=q.mesh.surface_get_arrays(i)
				for ch in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV]:
					if aa[ch]!=bb[ch]:push_error("Untouched array mismatch "+k+" ch "+str(ch));quit(8);return
				if p.mesh.surface_get_material(i).resource_name!=q.mesh.surface_get_material(i).resource_name:push_error("Material mismatch "+k);quit(9);return
			untouched+=1
	print("NATIVE_COUNTS ",base_total,"->",cand_total," untouched ",untouched)
	if base_total!=42187 or cand_total!=44299 or untouched!=30:push_error("Total count mismatch");quit(10);return
	for v in ["original","refined","worn"]:
		m0.visible=v=="original";m1.visible=v!="original"
		var model=m0 if v=="original" else m1
		apply_mat(model,v=="worn")
		var views=["whole","rail_close","component_close"] if v!="worn" else ["whole","rail_close"]
		for view in views:
			for inst in model.find_children("*","MeshInstance3D",true,false):
				inst.visible=view!="component_close" or str(inst.name)=="caravel_railings_wood"
			var center=Vector3(1.6,13,0) if view=="whole" else Vector3(-3.15,2.25,4.02)
			cam.size=37.5 if view=="whole" else 2.7
			cam.position=center+(Vector3(10,7,80) if view=="whole" else Vector3(-1.8,2.1,7))
			cam.look_at(center)
			for i in range(3):
				await process_frame
				await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			var path="res://captures/v2_"+v+"_"+view+".png"
			var err=im.save_png(path)
			print("CAPTURE ",path," ",im.get_size()," err=",err)
			if err!=OK:quit(11);return
	print("COMPLETE")
	quit()
func apply_mat(model:Node3D,worn:bool):
	var sh:Shader=load("res://rail_finish.gdshader")
	for inst in model.find_children("*","MeshInstance3D",true,false):
		var m:MeshInstance3D=inst
		for surf in range(m.mesh.get_surface_count()):
			var orig:StandardMaterial3D=m.mesh.surface_get_material(surf)
			var row:Array=CARAVEL.get(str(m.name),[])
			if row.size()!=2 or row[0]!=str(orig.resource_name):push_error("Unexpected role");continue
			var role:int=row[1]
			if role==7:continue
			var mat=ShaderMaterial.new()
			mat.shader=sh
			mat.set_shader_parameter("surface_role",role)
			mat.set_shader_parameter("sample_source_skin",false)
			mat.set_shader_parameter("source_has_normals",(m.mesh.surface_get_format(surf)&Mesh.ARRAY_FORMAT_NORMAL)!=0)
			mat.set_shader_parameter("tint",orig.albedo_color.srgb_to_linear())
			mat.set_shader_parameter("to_ship",model.global_transform.affine_inverse()*m.global_transform)
			mat.set_shader_parameter("worn",.85 if worn else .67)
			mat.set_shader_parameter("finish_detail",1.0 if worn else 0.0)
			mat.set_shader_parameter("preview_flutter_time",0.0)
			mat.set_shader_parameter("optical_edge_mode",false) # raw original GLB has no component COLOR metadata
			mat.set_shader_parameter("edge_atlas",load("res://edge_atlas.png"))
			mat.set_shader_parameter("rail_finish",1.0 if worn and str(m.name)=="caravel_railings_wood" else 0.0)
			mat.set_shader_parameter("rail_post_surface",str(m.name)=="caravel_railings_wood" and surf==1)
			for prm in ["wood","wood_n","cloth","cloth_n"]:
				mat.set_shader_parameter(prm,load("res://textures/one_"+prm+".webp"))
			m.set_surface_override_material(surf,mat)
