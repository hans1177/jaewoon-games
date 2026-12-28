extends RefCounted
## Developer-only exploration outdoor surface stage. Existing native terrain
## positions, indices, color, walkable ground, route, props and actors unchanged.
## No new location, stream, rock, tree, grass, placement or runtime activation.
const Land=preload("res://scripts/port_land.gd")
const SCENE_PATH:="res://scripts/explore_scene.gd"
const STREAM_HALF:=4.2
const STREAM_LEVEL:=6.15

static func _unit(v:Variant)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=0.0 and float(v)<=1.0

static func _ground_mesh(n:Node)->bool:
	if not n is MeshInstance3D or n.mesh==null or n.mesh.get_surface_count()!=1:return false
	var a:AABB=n.mesh.get_aabb()
	var v:PackedVector3Array=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return is_equal_approx(a.position.x,-90.0) and is_equal_approx(a.size.x,180.0) and is_equal_approx(a.position.z,-150.0) and is_equal_approx(a.size.z,180.0) and v.size() in [8281,40401]

static func compose(scene:Node3D,site:Dictionary,settings:Dictionary)->Dictionary:
	if scene.get_script()==null or scene.get_script().resource_path!=SCENE_PATH:return {"decision":"HOLD_NOT_EXISTING_EXPLORE_SCENE"}
	if scene.hunt_wading:return {"decision":"HOLD_HUNT_NOT_THIS_RECIPE"}
	var wet:Variant=settings.get("bankWetness",0.8)
	var erosion:Variant=settings.get("erosion",0.65)
	var wear:Variant=settings.get("pathWear",0.0)
	if not _unit(wet) or not _unit(erosion) or not _unit(wear):return {"decision":"HOLD_INVALID_SETTINGS"}
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/explore.json"))
	var rows:Array=data.get("sites",[]).filter(func(q):return q.get("id")==site.get("id") and q==site)
	if rows.size()!=1:return {"decision":"HOLD_CANONICAL_SITE_UNVERIFIED"}
	var spec:Dictionary=Land.spec(str(site.port)).duplicate()
	if site.has("land"):spec.merge(site.land,true)
	var rg:=RandomNumberGenerator.new()
	rg.seed=hash(str(site.name))
	if scene.sp!=spec or scene.nz.seed!=rg.randi()%9999:return {"decision":"HOLD_CURRENT_BIOME_OR_SEED_MISMATCH"}
	# ExploreView.open always supplies this existing clearing; preserve it and
	# its encounter props. The separate hunt/battle scene recipe is not routed.
	var stages:=clampi(int(site.days),1,3)
	var ze:=8.0-(22.0/stages)*(stages-1)-9.0
	var expected_glade:=Vector3(scene.path_x(ze),0,ze)
	if scene.glade==Vector3.INF or scene.glade.distance_to(expected_glade)>0.001:return {"decision":"HOLD_EXISTING_ROUTE_CLEARING_MISMATCH"}
	var matches:=scene.get_children().filter(_ground_mesh)
	if matches.size()!=1:return {"decision":"HOLD_NO_UNIQUE_NATIVE_GROUND"}
	var original:MeshInstance3D=matches[0]
	if not original.material_override is ShaderMaterial:return {"decision":"HOLD_NO_NATIVE_GROUND_MATERIAL"}
	var source:ShaderMaterial=original.material_override
	if source.shader==null or source.shader.resource_path!="res://shaders/terrain.gdshader" or not source.get_shader_parameter("tex") is TextureLayered or not source.get_shader_parameter("nrm") is TextureLayered:return {"decision":"HOLD_EXACT_NATIVE_ATLAS_UNAVAILABLE"}
	var code:=source.shader.code
	var anchor_uniform:="varying vec3 lp;"
	var anchor_vertex:="void vertex() {"
	var anchor_output:="ALBEDO = c * 0.85; ROUGHNESS ="
	if code.count(anchor_uniform)!=1 or code.count(anchor_vertex)!=1 or code.count(anchor_output)!=1:return {"decision":"HOLD_NATIVE_SHADER_CHANGED"}
	var arrays:=original.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	if normals.size()!=vertices.size() or colors.size()!=vertices.size():return {"decision":"HOLD_NATIVE_MASK_UNAVAILABLE"}
	if scene.low!=(vertices.size()==8281):return {"decision":"HOLD_NATIVE_LOD_MISMATCH"}
	var n:=90 if scene.low else 200
	var masks:=PackedVector2Array()
	var stream:=bool(scene.has_stream())
	var wet_vertices:=0
	var erosion_vertices:=0
	var wet_outside:=0
	var protected_vertices:=0
	var ground_error:=0.0
	for i in vertices.size():
		var v:=vertices[i]
		var x:=v.x
		var z:=v.z
		var path_dist:=absf(x-float(scene.path_x(z)))
		var clearing_dist:=Vector2(x-expected_glade.x,z-expected_glade.z).length()
		var clear:=smoothstep(5.0,9.0,clearing_dist)
		var edge:=smoothstep(0.0,4.0,90.0-absf(x))*smoothstep(-150.0,-145.0,z)*(1.0-smoothstep(25.0,30.0,z))
		var moisture:=0.0
		if stream:
			var bank:=absf(x-float(scene.stream_x(z)))-STREAM_HALF
			var above:=v.y-STREAM_LEVEL
			if bank>=0.0 and above>0.0:
				moisture=(1.0-smoothstep(0.8,5.5,bank))*smoothstep(0.0,0.3,above)*(1.0-smoothstep(1.1,3.2,above))*smoothstep(0.25,0.85,normals[i].y)*edge*clear
			if moisture>0.001 and (bank<0.0 or above<=0.0):wet_outside+=1
		var ix:=i%(n+1)
		var iz:=int(i/(n+1))
		var erode:=0.0
		if ix>0 and ix<n and iz>0 and iz<n:
			# Local curvature plus real vertex normal. This is visual erosion
			# microdetail only, never a new height / collision deformation.
			var avg:float=(vertices[i-1].y+vertices[i+1].y+vertices[i-n-1].y+vertices[i+n+1].y)*0.25
			var curvature:=absf(avg-v.y)/(180.0/n)
			var slope:=1.0-normals[i].y
			erode=clampf(0.65*smoothstep(0.07,0.5,slope)+0.35*smoothstep(0.025,0.23,curvature),0.0,1.0)*smoothstep(1.5,5.0,path_dist)*edge*clear
		if moisture>0.001:wet_vertices+=1
		if erode>0.001:erosion_vertices+=1
		if clear<0.01:protected_vertices+=1
		masks.append(Vector2(moisture,erode))
		if i%97==0:ground_error=maxf(ground_error,absf(v.y-float(scene.ground(x,z))))
	if ground_error>0.02 or wet_outside>0 or (not stream and wet_vertices>0):return {"decision":"HOLD_NATIVE_GROUND_OR_DRY_MASK_MISMATCH"}
	var add_arrays:=arrays.duplicate()
	add_arrays[Mesh.ARRAY_TEX_UV2]=masks
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,add_arrays)
	var actual:=mesh.surface_get_arrays(0)
	var new_n:PackedVector3Array=actual[Mesh.ARRAY_NORMAL]
	var normal_error:=0.0
	for i in normals.size():normal_error=maxf(normal_error,normals[i].distance_to(new_n[i]))
	if actual[Mesh.ARRAY_VERTEX]!=vertices or actual[Mesh.ARRAY_INDEX]!=arrays[Mesh.ARRAY_INDEX] or actual[Mesh.ARRAY_COLOR]!=colors or normal_error>0.001:return {"decision":"HOLD_NATIVE_GEOMETRY_CHANGED"}
	# Derive from actual current shader, preserve all existing texture lookups
	# and existing close detail path. No extra texture fetch in the new branch.
	code=code.replace(anchor_uniform,"uniform float vibe_bank_wetness=0.0;\nuniform float vibe_erosion=0.0;\nuniform float vibe_path_wear=0.0;\nvarying vec2 vibe_ground;\n"+anchor_uniform)
	code=code.replace(anchor_vertex,anchor_vertex+"\n\tvibe_ground=UV2;")
	var effect:="float vibe_damp = clamp(vibe_ground.x*vibe_bank_wetness*mix(0.55,1.0,smoothstep(0.65,1.25,mid))*(1.0-0.35*rk),0.0,0.85); float vibe_expose = vibe_ground.y*vibe_erosion*(1.0-rd)*(1.0-vibe_damp); float vibe_grain = mix(0.82,1.18,smoothstep(0.65,1.35,mid)); float vibe_worn = vibe_path_wear*rd*(1.0-rk)*smoothstep(0.45,0.9,up); c *= mix(1.0,vibe_grain,vibe_expose); c *= mix(1.0,mix(0.88,1.10,smoothstep(0.65,1.35,big)),vibe_worn); c *= mix(1.0,0.61,vibe_damp); shine=max(shine,vibe_damp*0.72); "
	code=code.replace(anchor_output,effect+anchor_output)
	var shader:=Shader.new()
	shader.code=code
	var mat:ShaderMaterial=source.duplicate()
	mat.shader=shader
	for p in source.shader.get_shader_uniform_list():
		var value:Variant=source.get_shader_parameter(p.name)
		if value!=null:mat.set_shader_parameter(p.name,value)
	mat.set_shader_parameter("vibe_bank_wetness",float(wet) if stream else 0.0)
	mat.set_shader_parameter("vibe_erosion",float(erosion))
	mat.set_shader_parameter("vibe_path_wear",float(wear))
	var preview:=MeshInstance3D.new()
	preview.name="VibeExploreOutdoorGroundReviewOnly"
	preview.mesh=mesh
	preview.material_override=mat
	preview.transform=original.transform
	preview.cast_shadow=original.cast_shadow
	return {"decision":"STAGED_OUTDOOR_SURFACE_ONLY","preview":preview,"sourceNode":original,"site":site.id,"port":site.port,"biome":spec.veg,"form":spec.form,"stream":stream,"low":scene.low,"vertices":vertices.size(),"triangles":arrays[Mesh.ARRAY_INDEX].size()/3,"bankWetVertices":wet_vertices,"erosionVertices":erosion_vertices,"protectedClearingVertices":protected_vertices,"wetOutsideBankVertices":wet_outside,"maxGroundError":ground_error,"maxNormalEncodingError":normal_error,"newTextureFetches":0,"geometryChanged":false,"placementChanged":false,"noActivation":true}
