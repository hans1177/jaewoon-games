extends RefCounted
## Private Lisbon pilot clearance. No city/navmesh approval. Fail closed.
const ROUTE := Rect2(-12.0,-254.0,24.0,6.0)
const ACTOR_RADIUS := 1.5
const ACTOR_HEIGHT := 3.5
const TOP := 2.5
const EXPECTED := AABB(Vector3(-120,-1.5,-324),Vector3(240,4,80))

static func _world_aabb(t:Transform3D, b:AABB)->AABB:
	var out := AABB(t*b.position,Vector3.ZERO)
	for x in [0.0,1.0]:
		for y in [0.0,1.0]:
			for z in [0.0,1.0]:
				out=out.expand(t*(b.position+b.size*Vector3(x,y,z)))
	return out

static func _finite(b:AABB)->bool:
	return b.position.is_finite() and b.size.is_finite() and b.size.x>=0 and b.size.y>=0 and b.size.z>=0

static func _clearance_box()->AABB:
	return AABB(Vector3(ROUTE.position.x,TOP+0.005,ROUTE.position.y),Vector3(ROUTE.size.x,ACTOR_HEIGHT,ROUTE.size.y))

static func _material_margin(m:Material,b:AABB)->float:
	if m==null or m is StandardMaterial3D:return 0.0
	if m is ShaderMaterial:
		var sh:Shader=m.shader
		if sh==null:return -1.0
		var code:String=sh.code
		match code.sha256_text():
			"b1ba63749424651c149ddd929fa8a3e992e64365b7358c1769529451af3b9efa", "43acef3f366b63a39ef7cf25865f9980f24ab79bdb41f941d7172be9bb0f143a", "4ce02fa60c52e9fd6a1bd198816456cbae3716919d8ef0ee14fc68ee6f41a62f":
				return 0.0
			"62edf3711f5807a7722476f6c0e02d894970ea8f25d2e771b0fe9fabdb443812":
				return 0.01*maxf(absf(b.position.y),absf(b.end.y))
			"2b1ae89076f4d3f28c34bdf55bbdd302501b58c0c266dd8ab7175617632d4e3c":
				# Exact original gull local orbit<=30m, flap/bank/translation bounded.
				return 35.0+4.0*Vector3(maxf(absf(b.position.x),absf(b.end.x)),maxf(absf(b.position.y),absf(b.end.y)),maxf(absf(b.position.z),absf(b.end.z))).length()
		if not code.contains("vertex") and not code.contains("#include") and not code.contains("VERTEX") and not code.contains("POSITION"):return 0.0
	return -1.0

static func _mesh_margin(mi:MeshInstance3D)->float:
	if mi.skin!=null or mi.skeleton!=NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:return -1.0
	var b:=mi.mesh.get_aabb()
	var margins:Array[float]=[_material_margin(mi.material_override,b),_material_margin(mi.material_overlay,b)]
	for i:int in mi.mesh.get_surface_count():
		margins.append(_material_margin(mi.get_active_material(i),b))
	if margins.min()<0.0:return -1.0
	return margins.max()

static func _tri_clear(mi:MeshInstance3D,space:AABB,receipt:Dictionary)->bool:
	# For a large exact terrain surface, triangle AABBs are conservative.
	# Unknown mesh, nontriangle primitive, skin, or vertex shader fails closed.
	if not mi.mesh is ArrayMesh:return false
	for i:int in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return false
		var arrays:Array=mi.mesh.surface_get_arrays(i)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var count:int=indices.size() if not indices.is_empty() else verts.size()
		if count%3!=0:return false
		for k:int in range(0,count,3):
			var a:int=indices[k] if not indices.is_empty() else k
			var b:int=indices[k+1] if not indices.is_empty() else k+1
			var c:int=indices[k+2] if not indices.is_empty() else k+2
			if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=verts.size():return false
			var v0:Vector3=mi.global_transform*verts[a]
			var v1:Vector3=mi.global_transform*verts[b]
			var v2:Vector3=mi.global_transform*verts[c]
			if not v0.is_finite() or not v1.is_finite() or not v2.is_finite():return false
			receipt.triangles+=1
			if AABB(v0,Vector3.ZERO).expand(v1).expand(v2).intersects(space):return false
	return true

static func _smoke_clear(p:CPUParticles3D,space:AABB)->bool:
	# Exact source PortCity 1517 chimney smoke configuration. Unknown FX HOLD.
	# A worst-case full gravity integration bound (not half acceleration) and
	# spherical billboard extent safely overbound every particle position.
	if p.get_script()!=null or p.mesh==null or not p.mesh is QuadMesh:return false
	if not p.global_transform.basis.is_equal_approx(Basis.IDENTITY) or p.local_coords:return false
	if p.material_override!=null or p.material_overlay!=null:return false
	if not p.mesh.size.is_equal_approx(Vector2(3.2,3.2)):return false
	var mat:=p.mesh.material as StandardMaterial3D
	if mat==null or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_PARTICLES or mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA:return false
	if p.emission_shape!=CPUParticles3D.EMISSION_SHAPE_POINT or p.amount!=16 or not is_equal_approx(p.lifetime,7.0) or not is_equal_approx(p.speed_scale,1.0):return false
	if not p.direction.is_equal_approx(Vector3(0.35,1,0)) or not is_equal_approx(p.spread,9.0) or not p.gravity.is_equal_approx(Vector3(0.25,0.05,0)):return false
	if not is_equal_approx(p.initial_velocity_min,1.4) or not is_equal_approx(p.initial_velocity_max,2.2) or not is_equal_approx(p.scale_amount_min,0.7) or not is_equal_approx(p.scale_amount_max,1.5):return false
	if p.split_scale or p.scale_amount_curve!=null:return false
	for prop:String in ["lifetime_randomness","linear_accel_min","linear_accel_max","radial_accel_min","radial_accel_max","tangential_accel_min","tangential_accel_max","damping_min","damping_max"]:
		if p.get(prop)==null or not is_zero_approx(float(p.get(prop))):return false
	for prop:String in ["linear_accel_curve","radial_accel_curve","tangential_accel_curve","damping_curve"]:
		if p.get(prop)!=null:return false
	# Direction normalization is not assumed. Lifetime integrates no more
	# than max speed*direction length and gravity magnitude*time^2.
	var radius:float=p.initial_velocity_max*maxf(1.0,p.direction.length())*p.lifetime+p.gravity.length()*p.lifetime*p.lifetime+p.mesh.size.length()*0.5*p.scale_amount_max+1.0
	var swept:=AABB(p.global_position-Vector3.ONE*radius,Vector3.ONE*radius*2.0)
	return _finite(swept) and not swept.intersects(space)

static func _scan(n:Node,quay:MeshInstance3D,space:AABB,r:Dictionary)->bool:
	if n.get_script()!=null:return false
	if n is Node3D and not n.is_visible_in_tree():return true
	if n is AnimationPlayer or n is Skeleton3D:return false
	if n is MeshInstance3D and n!=quay:
		if n.mesh==null:return false
		var margin:=_mesh_margin(n)
		if margin<0.0:return false
		var b:=_world_aabb(n.global_transform,n.get_aabb().grow(margin))
		if not _finite(b):return false
		r.meshes+=1
		if b.intersects(space) and (margin>0.0 or not _tri_clear(n,space,r)):return false
	elif n is MultiMeshInstance3D:
		if n.multimesh==null or n.multimesh.mesh==null:return false
		var local:AABB=n.multimesh.mesh.get_aabb()
		var margins:Array[float]=[_material_margin(n.material_override,local),_material_margin(n.material_overlay,local)]
		for i:int in n.multimesh.mesh.get_surface_count():
			margins.append(_material_margin(n.multimesh.mesh.surface_get_material(i),local))
		if margins.min()<0.0:return false
		var margin:float=margins.max()
		var count:int=n.multimesh.visible_instance_count
		if count<0:count=n.multimesh.instance_count
		for i:int in count:
			var b:=_world_aabb(n.global_transform*n.multimesh.get_instance_transform(i),local.grow(margin))
			if not _finite(b):return false
			r.meshes+=1
			if b.intersects(space):return false
	elif n is CPUParticles3D:
		if not _smoke_clear(n,space):return false
		r.meshes+=1
	elif n is GeometryInstance3D and n!=quay:return false
	for c:Node in n.get_children():
		if not _scan(c,quay,space,r):return false
	return true

static func certify(port:Node3D)->Dictionary:
	if not is_instance_valid(port) or not port.is_inside_tree():return {}
	var quay:=port.get_node_or_null("Quay") as MeshInstance3D
	if quay==null or not quay.mesh is BoxMesh or not quay.is_visible_in_tree():return {}
	var b:=_world_aabb(quay.global_transform,quay.get_aabb())
	if not b.position.is_equal_approx(EXPECTED.position) or not b.size.is_equal_approx(EXPECTED.size):return {}
	if _mesh_margin(quay)!=0.0:return {}
	var receipt:Dictionary={"meshes":0,"triangles":0}
	if not _scan(port,quay,_clearance_box(),receipt):return {}
	receipt["usable_bounds"]=ROUTE.grow(-ACTOR_RADIUS)
	receipt["floor"]=TOP
	return receipt

static func bounded_step(at:Vector3, input:Vector2, dt:float, bounds:Rect2)->Vector3:
	if not at.is_finite() or not input.is_finite() or not is_finite(dt) or dt<0 or dt>0.25:return at
	var walk:=input.limit_length(1.0)*dt*1.65
	return Vector3(clampf(at.x+walk.x,bounds.position.x,bounds.end.x),TOP,clampf(at.z+walk.y,bounds.position.y,bounds.end.y))
