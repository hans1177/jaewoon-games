extends RefCounted
## Developer-only near-land material recipe. No terrain sculpt, placement,
## collision, roadway or hydrology edits. Exact current native arrays retained.
const MAX_DETAIL := 1.0

static func _near_mesh(n:Node)->bool:
	if not n is MeshInstance3D or n.mesh==null or n.mesh.get_surface_count()!=1:return false
	var a:AABB=n.mesh.get_aabb()
	var v:PackedVector3Array=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return is_equal_approx(a.position.x,-560.0) and is_equal_approx(a.size.x,1120.0) and is_equal_approx(a.position.z,-330.0) and is_equal_approx(a.size.z,410.0) and v.size() in [5439,12483]

static func _unit(v:Variant)->bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)>=0.0 and float(v)<=MAX_DETAIL

## Existing inland road is a separate field-shader strip. Improve only the
## current road node; never recolor shared field shader/material or alter UVs.
static func _compose_road(city:Node3D,land:Variant,source:ShaderMaterial,level:int,detail:float,high:bool)->Dictionary:
	var matches:Array=[]
	var half_width:=1.9+0.28*level
	for child in city.get_children():
		if not child is MeshInstance3D or child.mesh==null or child.mesh.get_surface_count()!=1 or not child.material_override is ShaderMaterial:continue
		var sm:ShaderMaterial=child.material_override
		if sm.shader==null or sm.shader.resource_path!="res://shaders/field.gdshader":continue
		var a:Array=child.mesh.surface_get_arrays(0)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var col:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		if v.is_empty() or col.size()!=v.size() or uv.size()!=v.size():continue
		var valid:=true
		for i in v.size():
			if col[i].a<0.99 or uv[i].x< -0.001 or uv[i].x>1.001 or absf(v[i].y-float(land.ground(v[i].x,-v[i].z))-0.32)>0.025 or float(land._road_far(v[i].x,-v[i].z))>half_width+0.75:
				valid=false;break
		if valid:matches.append(child)
	if matches.size()!=1:return {"roadDecision":"HOLD_NO_UNIQUE_CANONICAL_ROAD","roadMatches":matches.size()}
	var old:MeshInstance3D=matches[0]
	var original:ShaderMaterial=old.material_override
	var code:=original.shader.code
	var header:="render_mode cull_disabled;"
	var output:="ALBEDO = c; ROUGHNESS = r;"
	if code.count(header)!=1 or code.count(output)!=1:return {"roadDecision":"HOLD_ROAD_SHADER_CHANGED"}
	code=code.replace(header,header+"\nuniform sampler2DArray vibe_road_tex : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2DArray vibe_road_nrm : filter_linear_mipmap, repeat_enable;\nuniform float vibe_road_amount=0.0;\nuniform bool vibe_road_high=false;\nuniform float vibe_road_width=5.0;")
	var detail_code:="if (k>0.99){ vec2 vibe_world=vec2(UV.x*vibe_road_width,UV.y*2.5); vec3 macro = pow(texture(vibe_road_tex,vec3(vibe_world*0.09,8.0)).rgb,vec3(2.2))*2.0; vec3 grit = pow(texture(vibe_road_tex,vec3(vibe_world*0.63,10.0)).rgb,vec3(2.2))*2.0; float wheel = smoothstep(0.11,0.025,abs(abs(UV.x-0.5)-0.20)); float interrupted = n(vibe_world*0.9+vec2(7.2,2.3)); float dark_rut = wheel*mix(0.09,0.28,smoothstep(0.15,0.85,interrupted)); float edge = smoothstep(0.26,0.015,min(UV.x,1.0-UV.x)); float old_wheel = smoothstep(0.10,0.03,abs(abs(UV.x-0.5)-0.20)); vec3 worn_base = c / max(0.68,1.0-0.32*old_wheel); vec3 earth = worn_base * mix(0.86,1.12,clamp(macro.g,0.0,1.0)) * mix(0.72,1.28,clamp(grit.g,0.0,1.0)) * (1.0-dark_rut); earth = mix(earth,earth*vec3(0.88,1.04,0.78),edge*0.28); c=mix(c,earth*0.70,vibe_road_amount); if(vibe_road_high){vec2 gn=(texture(vibe_road_nrm,vec3(vibe_world*0.63,10.0)).rg*2.0-1.0)*0.3*vibe_road_amount; NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(gn.x,0.0,gn.y,0.0)).xyz);} } "
	code=code.replace(output,detail_code+output)
	var shader:=Shader.new()
	shader.code=code
	var mat:ShaderMaterial=original.duplicate()
	mat.shader=shader
	mat.set_shader_parameter("vibe_road_tex",source.get_shader_parameter("tex"))
	mat.set_shader_parameter("vibe_road_nrm",source.get_shader_parameter("nrm"))
	mat.set_shader_parameter("vibe_road_amount",detail)
	mat.set_shader_parameter("vibe_road_high",high)
	mat.set_shader_parameter("vibe_road_width",half_width*2.0)
	var preview:=MeshInstance3D.new()
	preview.name="VibeExistingRoadMaterialReviewOnly"
	preview.mesh=old.mesh
	preview.material_override=mat
	preview.transform=old.transform
	preview.cast_shadow=old.cast_shadow
	return {"roadDecision":"STAGED_EXACT_ROAD_MATERIAL_ONLY","roadPreview":preview,"roadSource":old,"roadVertices":old.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(),"roadSameMesh":preview.mesh==old.mesh}

static func compose(port_root:Node3D,pid:String,level:int,settings:Dictionary)->Dictionary:
	if level<1 or level>5 or int(port_root.get_meta("lv",-1))!=level:return {"decision":"HOLD_CURRENT_LEVEL_UNVERIFIED"}
	var detail:Variant=settings.get("detail",0.75)
	var damp:Variant=settings.get("damp",0.55)
	if not _unit(detail) or not _unit(damp):return {"decision":"HOLD_INVALID_SETTINGS"}
	var city:=port_root.get_node_or_null("ProceduralCity")
	if not city is Node3D or not port_root.has_meta("land"):return {"decision":"HOLD_NATIVE_PORT_NOT_BUILT"}
	var land:Variant=port_root.get_meta("land")
	var plans:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/port_plots.json"))
	if not plans.get("ports",{}).has(pid) or land.data!=plans.ports[pid]:return {"decision":"HOLD_CANONICAL_LAYOUT_MISMATCH"}
	var matches:=city.get_children().filter(_near_mesh)
	if matches.size()!=1:return {"decision":"HOLD_NO_UNIQUE_NEAR_MESH"}
	var old:MeshInstance3D=matches[0]
	if not old.material_override is ShaderMaterial:return {"decision":"HOLD_NO_NATIVE_TERRAIN_MATERIAL"}
	var source:ShaderMaterial=old.material_override
	if not source.get_shader_parameter("tex") is TextureLayered or not source.get_shader_parameter("nrm") is TextureLayered:return {"decision":"HOLD_EXACT_ATLAS_UNAVAILABLE"}
	var code:=source.shader.code
	var uniform_anchor:="varying vec3 lp;"
	var vertex_anchor:="void vertex() {"
	var output_anchor:="ALBEDO = c * 0.85; ROUGHNESS ="
	if code.count(uniform_anchor)!=1 or code.count(vertex_anchor)!=1 or code.count(output_anchor)!=1:return {"decision":"HOLD_NATIVE_SHADER_CHANGED"}
	var arrays:=old.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	if colors.size()!=vertices.size() or normals.size()!=vertices.size():return {"decision":"HOLD_NATIVE_VERTEX_MASK_MISSING"}
	# Canonical authored current lots; never edit. Conservative material exclusion
	# near lot centers protects building/facility surfaces without inventing roads.
	var lots:Array=land.data.lots.filter(func(q):return int(q[4])<=level)
	var grid:Dictionary={}
	const CELL:=16.0
	for q in lots:
		var key:=Vector2i(floori(float(q[0])/CELL),floori(float(q[1])/CELL))
		if not grid.has(key):grid[key]=[]
		grid[key].append(q)
	var masks:=PackedVector2Array()
	var road_vertices:=0
	var wet_vertices:=0
	var occupied_vertices:=0
	var max_ground_error:=0.0
	for i in vertices.size():
		var v:=vertices[i]
		var x:=v.x
		var z:=-v.z
		var wear:=0.0
		var moisture:=0.0
		if absf(x)<410.0 and z>=-25.0 and z<=330.0 and v.y>1.0:
			var key:=Vector2i(floori(x/CELL),floori(z/CELL))
			var exclusion:=1.0
			for a in range(-1,2):
				for b in range(-1,2):
					for q in grid.get(key+Vector2i(a,b),[]):
						var d:=Vector2(x-float(q[0]),z-float(q[1])).length()
						var radius:=float(q[2])*0.32
						exclusion=minf(exclusion,smoothstep(radius,radius+3.0,d))
			if exclusion<0.05:occupied_vertices+=1
			var near_water:Array=land._near(x,z)
			# Exact active water plane height and bank distance: no wet material
			# below water, on cliff walls or across unrelated land.
			var above:float=v.y-float(near_water[1])
			var bank:=smoothstep(0.0,2.5,float(near_water[0]))*(1.0-smoothstep(3.0,12.0,float(near_water[0])))
			moisture=bank*smoothstep(0.05,0.5,above)*(1.0-smoothstep(1.2,4.0,above))*smoothstep(0.55,0.92,normals[i].y)*exclusion
			# Existing road paint is the source of truth; dirt lane distance
			# uses actual authored inland path only and never paints a new road.
			var path:=1.0-smoothstep(2.0,6.0,float(land._road_far(x,z)))
			wear=maxf(colors[i].a,path*0.65)*smoothstep(0.55,0.96,normals[i].y)*exclusion
			if near_water[0]<0.0: wear=0.0;moisture=0.0
		if wear>0.01:road_vertices+=1
		if moisture>0.01:wet_vertices+=1
		masks.append(Vector2(wear,moisture))
		if i%193==0:max_ground_error=maxf(max_ground_error,absf(v.y-float(land.ground(x,z))))
	if max_ground_error>0.02:return {"decision":"HOLD_NATIVE_GROUND_MISMATCH","maxGroundError":max_ground_error}
	var added_arrays:=arrays.duplicate()
	added_arrays[Mesh.ARRAY_TEX_UV2]=masks
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,added_arrays)
	var dst_arrays:=mesh.surface_get_arrays(0)
	var dst_n:PackedVector3Array=dst_arrays[Mesh.ARRAY_NORMAL]
	var normal_error:=0.0
	for i in normals.size():normal_error=maxf(normal_error,normals[i].distance_to(dst_n[i]))
	if dst_arrays[Mesh.ARRAY_VERTEX]!=vertices or dst_arrays[Mesh.ARRAY_INDEX]!=arrays[Mesh.ARRAY_INDEX] or dst_arrays[Mesh.ARRAY_COLOR]!=colors or normal_error>0.001:return {"decision":"HOLD_GEOMETRY_CHANGED","normalError":normal_error,"vertsEqual":dst_arrays[Mesh.ARRAY_VERTEX]==vertices,"indicesEqual":dst_arrays[Mesh.ARRAY_INDEX]==arrays[Mesh.ARRAY_INDEX],"colorsEqual":dst_arrays[Mesh.ARRAY_COLOR]==colors}
	var mat:ShaderMaterial=source.duplicate()
	code=code.replace(uniform_anchor,"uniform float vibe_road_detail=0.0;\nuniform float vibe_bank_damp=0.0;\nuniform bool vibe_dense_normals=false;\nvarying vec2 vibe_masks;\n"+uniform_anchor)
	code=code.replace(vertex_anchor,vertex_anchor+"\n\tvibe_masks=UV2;")
	# Existing atlas layer and existing road color/mask govern micro-wear. At
	# stage1 use soil where there is no original stone road; no pavement added.
	var detail_code:="float vibe_used = clamp(vibe_masks.x * vibe_road_detail * (1.0-rk) * (1.0-sd),0.0,0.85); float vibe_mud = clamp(vibe_masks.y * vibe_bank_damp * (1.0-rk) * smoothstep(0.65,1.25,mid),0.0,0.7); float grit = clamp(T(p*0.75, rd>0.35 ? road_layer : 12.0).g,0.55,1.45); float edge_wear = clamp(4.0*vc.a*(1.0-vc.a),0.0,1.0); c *= mix(1.0,mix(0.80,1.22,smoothstep(0.7,1.3,grit)),vibe_used); c *= mix(1.0,0.64,vibe_mud); c *= mix(1.0,0.91,vibe_used*edge_wear); shine=max(shine,vibe_mud); if (vibe_dense_normals) { vec2 gn=(texture(nrm,vec3(p*0.75, rd>0.35 ? road_layer : 12.0)).rg*2.0-1.0)*vibe_used*0.28; NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(gn.x,0.0,gn.y,0.0)).xyz); } "
	code=code.replace(output_anchor,detail_code+output_anchor)
	var shader:=Shader.new()
	shader.code=code
	mat.shader=shader
	for u in source.shader.get_shader_uniform_list():
		var pname:StringName=u.name
		mat.set_shader_parameter(pname,source.get_shader_parameter(pname))
	mat.set_shader_parameter("vibe_road_detail",float(detail))
	mat.set_shader_parameter("vibe_bank_damp",float(damp))
	# Avoid extra normal lookup on the native low mesh.
	mat.set_shader_parameter("vibe_dense_normals",vertices.size()==12483)
	var preview:=MeshInstance3D.new()
	preview.name="VibeNearMaterialReviewOnly"
	preview.mesh=mesh
	preview.material_override=mat
	preview.transform=old.transform
	preview.cast_shadow=old.cast_shadow
	var result:Dictionary={"decision":"STAGED_NEAR_MATERIAL_ONLY","preview":preview,"sourceNode":old,"port":pid,"level":level,"lots":lots.size(),"vertices":vertices.size(),"triangles":arrays[Mesh.ARRAY_INDEX].size()/3,"roadMaskVertices":road_vertices,"bankMaskVertices":wet_vertices,"occupiedMaskVertices":occupied_vertices,"maxGroundError":max_ground_error,"maxNormalEncodingError":normal_error,"geometryChanged":false,"placementChanged":false,"noActivation":true}
	result.merge(_compose_road(city,land,source,level,float(detail),vertices.size()==12483),true)
	return result
