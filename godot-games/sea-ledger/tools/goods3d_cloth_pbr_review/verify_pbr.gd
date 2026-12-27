extends SceneTree
# Isolated proof using exact glb_thumbs.gd camera/lighting for the actual list icon.
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
func _initialize():call_deferred("run")
func spawn(path:String)->Node3D:
	var doc=GLTFDocument.new()
	var st=GLTFState.new()
	var ec=doc.append_from_file(path,st)
	if ec!=OK:push_error("GLTF load "+path+str(ec));return null
	return doc.generate_scene(st) as Node3D
func find_mesh(n:Node)->MeshInstance3D:
	var x=n.find_children("*","MeshInstance3D",true,false)
	return x[0] if x.size()==1 else null
func run():
	vp=SubViewport.new()
	vp.size=Vector2i(192,192)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.own_world_3d=true
	vp.transparent_bg=true
	root.add_child(vp)
	var env=WorldEnvironment.new()
	var e=Environment.new()
	e.background_mode=Environment.BG_CLEAR_COLOR
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(.75,.75,.8)
	e.ambient_light_energy=.6
	env.environment=e
	vp.add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-50,-35,0)
	sun.light_energy=1.2
	vp.add_child(sun)
	cam=Camera3D.new()
	vp.add_child(cam)
	cam.current=true
	holder=Node3D.new()
	vp.add_child(holder)
	var a=spawn(ProjectSettings.globalize_path("res://original.glb"))
	var b=spawn(ProjectSettings.globalize_path("res://candidate.glb"))
	if not a or not b:quit(1);return
	holder.add_child(a);holder.add_child(b)
	var ma=find_mesh(a);var mb=find_mesh(b)
	if not ma or not mb:push_error("Mesh count");quit(2);return
	var aa=ma.mesh.surface_get_arrays(0);var bb=mb.mesh.surface_get_arrays(0)
	# Importer may normalize normals/tangents or duplicate vertices; compare expanded oriented corners.
	var ia=aa[Mesh.ARRAY_INDEX];var ib=bb[Mesh.ARRAY_INDEX]
	if ia.size()!=ib.size():push_error("Index count");quit(3);return
	var max_pos=0.0;var max_uv=0.0;var max_norm=0.0;var norm_bad=0;var norm_large=0
	var expected=JSON.parse_string(FileAccess.get_file_as_string("res://expected_corners.json"));var max_other=0.0;var max_fixed=0.0;var fixed=0
	for i in range(ia.size()):
		max_pos=maxf(max_pos,aa[Mesh.ARRAY_VERTEX][ia[i]].distance_to(bb[Mesh.ARRAY_VERTEX][ib[i]]))
		max_uv=maxf(max_uv,aa[Mesh.ARRAY_TEX_UV][ia[i]].distance_to(bb[Mesh.ARRAY_TEX_UV][ib[i]]))
		var drift=aa[Mesh.ARRAY_NORMAL][ia[i]].distance_to(bb[Mesh.ARRAY_NORMAL][ib[i]])
		max_norm=maxf(max_norm,drift)
		var match_row={}
		var position:Vector3=aa[Mesh.ARRAY_VERTEX][ia[i]]
		var uv:Vector2=aa[Mesh.ARRAY_TEX_UV][ia[i]]
		for row in expected:
			var p:Array=row.p;var u:Array=row.uv
			if position.distance_to(Vector3(p[0],p[1],p[2]))<0.0001 and uv.distance_to(Vector2(u[0],u[1]))<0.0001: match_row=row;break
		if not match_row.is_empty():
			var t:Array=match_row.normal;var fixed_normal=Vector3(t[0],t[1],t[2]);max_fixed=maxf(max_fixed,bb[Mesh.ARRAY_NORMAL][ib[i]].distance_to(fixed_normal));fixed+=1
		else:max_other=maxf(max_other,drift)
		if drift>.001:norm_bad+=1
		if drift>.1:
			norm_large+=1
			if norm_large<=8:print("NORMAL_LARGE ",i," ",aa[Mesh.ARRAY_NORMAL][ia[i]]," -> ",bb[Mesh.ARRAY_NORMAL][ib[i]]," position ",aa[Mesh.ARRAY_VERTEX][ia[i]])
	print("CORNER_DRIFT pos=",max_pos," uv=",max_uv," normal=",max_norm," bad=",norm_bad," large=",norm_large)
	print("V3 repaired corners ",fixed," candidate_to_expected ",max_fixed," max_other_corner_drift ",max_other)
	if max_pos>0.000001 or max_uv>0.000001 or fixed!=6 or max_fixed>.001 or max_other>.001:push_error("Expanded corner mismatch");quit(3);return
	if ma.mesh.get_surface_count()!=1 or mb.mesh.get_surface_count()!=1 or aa[Mesh.ARRAY_INDEX].size()!=30000:
		push_error("Unexpected topology");quit(4);return
	var mat0:StandardMaterial3D=ma.mesh.surface_get_material(0)
	var mat1:StandardMaterial3D=mb.mesh.surface_get_material(0)
	if mat0.albedo_texture.get_image().get_data()!=mat1.albedo_texture.get_image().get_data():push_error("Decoded albedo mismatch");quit(5);return
	if not mat1.normal_enabled or mat1.normal_texture==null or mat1.roughness_texture==null:
		push_error("Candidate maps failed");quit(6);return
	print("NATIVE triangles=",aa[Mesh.ARRAY_INDEX].size()/3," vertices=",aa[Mesh.ARRAY_VERTEX].size()," tangent_floats=",bb[Mesh.ARRAY_TANGENT].size()," corner_geometry_and_albedo_checked=true")
	print("MATERIAL before_normal=",mat0.normal_enabled," before_roughness=",mat0.roughness," after_normal=",mat1.normal_enabled," normal_size=",mat1.normal_texture.get_size()," roughness_size=",mat1.roughness_texture.get_size()," channel=",mat1.roughness_texture_channel)
	print("EXACT_IMPORT_DONE")
	quit(0)
