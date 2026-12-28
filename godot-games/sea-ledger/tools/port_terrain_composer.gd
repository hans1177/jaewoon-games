extends RefCounted
## Developer-only Godot Vibe terrain sculpting. Operates on the actual far_land
## mesh and existing forest; returns a detached staged preview, never changes scene.
## Near harbor lots, roads, rivers, canals and ground/collision are not touched.
const Land = preload("res://scripts/port_land.gd")
const MAX_BRUSHES := 24

static func _smooth(v: float) -> float:
	var t := clampf(v, 0.0, 1.0)
	return t*t*(3.0-2.0*t)

static func _mask(pos:Vector3)->float:
	var z:=-pos.z
	return _smooth((z-370.0)/75.0)*_smooth((1100.0-z)/80.0)*_smooth((1150.0-absf(pos.x))/100.0)*_smooth((pos.y-5.0)/12.0)

static func _delta(pos: Vector3, brushes: Array, relief: float, slope: float) -> float:
	var z := -pos.z
	# Fade out before near/far overlap; preserve ocean edge and low/water cells.
	var mask := _mask(pos)
	var d := (relief-1.0)*maxf(0.0,pos.y-5.0)
	for b: Dictionary in brushes:
		var center := Vector2(float(b.x),float(b.z))
		var r := Vector2(pos.x,z).distance_to(center)/float(b.radius)
		var falloff := _smooth(1.0-r)
		d += float(b.height)*pow(falloff,slope)
	return clampf(d,-35.0,35.0)*mask

static func _valid(settings: Dictionary) -> bool:
	var relief := float(settings.get("relief",1.0))
	var slope := float(settings.get("slope",1.0))
	var density := float(settings.get("density",1.0))
	var weathering := float(settings.get("weathering",1.0))
	var erosion:=float(settings.get("erosion",0.0))
	var wetness:=float(settings.get("wetness",0.0))
	if not is_finite(relief) or not is_finite(slope) or not is_finite(density) or not is_finite(weathering) or not is_finite(erosion) or not is_finite(wetness): return false
	if relief < 0.8 or relief > 1.2 or slope < 0.7 or slope > 2.0 or density < 0.0 or density > 1.0 or weathering < 0.8 or weathering > 1.2 or erosion<0.0 or erosion>1.0 or wetness<0.0 or wetness>1.0: return false
	var brushes: Array = settings.get("brushes",[])
	if brushes.size() > MAX_BRUSHES: return false
	for b in brushes:
		if not b is Dictionary or not b.has_all(["x","z","radius","height"]): return false
		for k in ["x","z","radius","height"]:
			if not (b[k] is float or b[k] is int) or not is_finite(float(b[k])): return false
		if absf(b.x)>1100.0 or b.z<370.0 or b.z>1100.0 or b.radius<60.0 or b.radius>420.0 or absf(b.height)>30.0: return false
	return true

static func _far_mesh(n: Node) -> bool:
	if not n is MeshInstance3D or n.mesh == null or n.mesh.get_surface_count()!=1: return false
	var a: AABB = n.mesh.get_aabb()
	# Exact current port_land.far_land footprint and low/high mesh vertex budgets.
	var v: PackedVector3Array = n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return is_equal_approx(a.position.x,-1500.0) and is_equal_approx(a.size.x,3000.0) and is_equal_approx(a.position.z,-1100.0) and is_equal_approx(a.size.z,804.0) and v.size() in [2553,15921]

# Existing far_land grid uses regular x and non-linear z. Interpolate the same
# triangle split as the runtime surface; preserve original tree root clearance.
static func _sample(v: PackedVector3Array,x:float,z:float)->Vector2:
	var nx:=110 if v.size()==2553 else 260
	var nz:=22 if nx==110 else 60
	var u:=clampf((x+1500.0)/3000.0*nx,0.0,nx-0.00001)
	var i:=int(u)
	var j:=0
	while j<nz-1 and -v[(j+1)*(nx+1)].z<z: j+=1
	var a:=v[j*(nx+1)+i]
	var b:=v[j*(nx+1)+i+1]
	var d:=v[(j+1)*(nx+1)+i]
	var e:=v[(j+1)*(nx+1)+i+1]
	var f:=u-i
	var k:=clampf((z+a.z)/(a.z-d.z),0.0,1.0)
	var h:=a.y+(b.y-a.y)*f+(d.y-a.y)*k
	var dx:float=b.y-a.y
	var dz:float=d.y-a.y
	if f+k>1.0:
		h=e.y+(d.y-e.y)*(1.0-f)+(b.y-e.y)*(1.0-k)
		dx=e.y-d.y
		dz=e.y-b.y
	return Vector2(h,Vector2(dx/(b.x-a.x),dz/(a.z-d.z)).length())

static func compose(city: Node3D, settings: Dictionary) -> Dictionary:
	if not _valid(settings): return {"decision":"HOLD_INVALID_SETTINGS"}
	var matches := city.get_children().filter(_far_mesh)
	if matches.size()!=1: return {"decision":"HOLD_NO_UNIQUE_ACTIVE_FAR_MESH","matches":matches.size()}
	var old:MeshInstance3D = matches[0]
	var arrays: Array = old.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var original:PackedVector3Array = verts.duplicate()
	var indices:PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors:PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var brushes:Array = settings.get("brushes",[])
	var relief:=float(settings.get("relief",1.0))
	var slope:=float(settings.get("slope",1.0))
	var weathering:=float(settings.get("weathering",1.0))
	var erosion:=float(settings.get("erosion",0.0))
	var wetness:=float(settings.get("wetness",0.0))
	var density:=float(settings.get("density",1.0))
	var changed:=0
	# Compute erosion from unchanged-neighbor sculpted grid, not in-place order.
	var sculpted:PackedVector3Array=original.duplicate()
	for i in range(sculpted.size()): sculpted[i].y+=_delta(original[i],brushes,relief,slope)
	var nx:=110 if original.size()==2553 else 260
	var nz:=22 if nx==110 else 60
	var depression:=PackedFloat32Array()
	depression.resize(verts.size())
	var protected_changed:=0
	var max_delta:=0.0
	for i in range(verts.size()):
		var v:=verts[i]
		var d:=sculpted[i].y-v.y
		var ix:=i%(nx+1)
		var iz:=int(i/(nx+1))
		if ix>0 and ix<nx and iz>0 and iz<nz:
			var avg:float=(sculpted[i-1].y+sculpted[i+1].y+sculpted[i-nx-1].y+sculpted[i+nx+1].y)*0.25
			var curvature:=avg-sculpted[i].y
			# Smooth local crests and fill very small depressions: bounded erosion,
			# not a hydrology simulator. Mark retained low pockets for material.
			d+=clampf(curvature,-6.0,6.0)*erosion*0.65*_mask(v)
			depression[i]=clampf(curvature/7.5,0.0,1.0)*_mask(v)
		if absf(d)>0.00001:
			changed+=1
			max_delta=maxf(max_delta,absf(d))
			if -v.z<=370.0 or v.y<=5.0: protected_changed+=1
		verts[i].y+=d
	if protected_changed>0: return {"decision":"HOLD_PROTECTED_TERRAIN"}
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(verts.size()):
		if colors.size()==verts.size(): st.set_color(colors[i])
		st.set_uv2(Vector2(depression[i],_mask(original[i])))
		st.add_vertex(verts[i])
	for idx in indices: st.add_index(idx)
	st.generate_normals()
	var candidate:=MeshInstance3D.new()
	candidate.name="VibeFarTerrainPreview"
	candidate.mesh=st.commit()
	candidate.transform=old.transform
	candidate.material_override=old.material_override
	var material_ready:=false
	if old.material_override is ShaderMaterial:
		var mat:ShaderMaterial=old.material_override.duplicate()
		var strata:Variant=mat.get_shader_parameter("strata")
		if strata is float: mat.set_shader_parameter("strata",clampf(strata*weathering,0.0,1.2))
		# Existing source texture atlas only. Stage a small shader derivation
		# matching the exact actual code anchors, never edit source/runtime shader.
		var src_shader:Shader=old.material_override.shader
		var shader_code:=src_shader.code if src_shader else ""
		var uniform_anchor:="varying vec3 lp;"
		var vertex_anchor:="void vertex() {"
		var wet_anchor:="ALBEDO = c * 0.85; ROUGHNESS ="
		var anchors_ok:=shader_code.count(uniform_anchor)==1 and shader_code.count(vertex_anchor)==1 and shader_code.count(wet_anchor)==1
		material_ready=mat.get_shader_parameter("tex") is TextureLayered and mat.get_shader_parameter("nrm") is TextureLayered and anchors_ok
		if wetness>0.0:
			if not material_ready:
				candidate.free()
				return {"decision":"HOLD_EXACT_MATERIAL_OR_SHADER_UNAVAILABLE"}
			var derived:=Shader.new()
			var code:=shader_code.replace(uniform_anchor,"uniform float vibe_wetness = 0.0;\nvarying vec2 vibe_surface;\n"+uniform_anchor)
			code=code.replace(vertex_anchor,vertex_anchor+"\n\tvibe_surface = UV2;")
			# Local rock/soil wetness based on retained concavity, slope and
			# existing texture noise. No full-surface color shift.
			code=code.replace(wet_anchor,"float vibe_damp = clamp(vibe_surface.x * vibe_surface.y * vibe_wetness * smoothstep(0.65, 0.95, up) * smoothstep(0.7, 1.25, mid), 0.0, 0.6); c *= mix(1.0, 0.62, vibe_damp); shine = max(shine, vibe_damp); "+wet_anchor)
			derived.code=code
			mat.shader=derived
			# ShaderMaterial preserves compatible parameter bindings on swap;
			# explicitly restore every original parameter to avoid defaults.
			for u in src_shader.get_shader_uniform_list():
				var pname:StringName=u.name
				mat.set_shader_parameter(pname,old.material_override.get_shader_parameter(pname))
			if strata is float: mat.set_shader_parameter("strata",clampf(strata*weathering,0.0,1.2))
			mat.set_shader_parameter("vibe_wetness",wetness)
		candidate.material_override=mat

	candidate.cast_shadow=old.cast_shadow
	var preview:=Node3D.new()
	preview.name="VibePortTerrainReviewOnly"
	preview.add_child(candidate)
	# Land.far_land adds its crossed-card MultiMesh immediately after the terrain.
	# Retain existing positions in XZ; stage a subset only, never scatter new trees.
	var existing:=0
	var retained:=0
	var clearance_rejected:=0
	var max_ground_error:=0.0
	var next_index:=old.get_index()+1
	if next_index<city.get_child_count():
		var n:=city.get_child(next_index)
		if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.multimesh.mesh.get_surface_count()==1:
			var m:MultiMesh=n.multimesh
			var vv:PackedVector3Array=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var bounds:=m.mesh.get_aabb()
			if vv.size() in [8,12] and m.transform_format==MultiMesh.TRANSFORM_3D and m.use_colors and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and bounds.size.y>9.0 and bounds.size.y<12.0 and bounds.size.x<11.0 and bounds.size.z<11.0:
				var xf:Array=[]
				var tint:Array=[]
				existing=m.instance_count
				for i in range(existing):
					if float(posmod(i*7919,10000))/10000.0>=density: continue
					var t:=m.get_instance_transform(i)
					var prior:=_sample(original,t.origin.x,-t.origin.z)
					var next:=_sample(verts,t.origin.x,-t.origin.z)
					if next.y>maxf(prior.y,0.75)+0.12 or (prior.x>=5.0 and next.x<5.0):
						clearance_rejected+=1
						continue
					var offset:=t.origin.y-prior.x
					t.origin.y=next.x+offset
					max_ground_error=maxf(max_ground_error,absf(t.origin.y-next.x-offset))
					xf.append(t)
					tint.append(m.get_instance_color(i))
				retained=xf.size()
				Land.multi(preview,m.mesh,xf,tint,n.material_override,false)
	return {"decision":"STAGED_GEOMETRY_REVIEW_ONLY","preview":preview,"mesh":candidate.mesh,"vertices":verts.size(),"triangles":indices.size()/3,"changedVertices":changed,"protectedChangedVertices":protected_changed,"maxHeightDelta":max_delta,"existingForest":existing,"retainedForest":retained,"clearanceRejected":clearance_rejected,"maxGroundOffsetError":max_ground_error,"materialReady":material_ready,"erosion":erosion,"wetness":wetness,"noActivation":true}
