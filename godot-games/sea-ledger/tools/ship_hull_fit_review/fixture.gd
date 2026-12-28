extends Node3D
const Paint=preload("res://scripts/ship_paint.gd")
func _ready():
	var args=OS.get_cmdline_user_args()
	var mobile="mobile" in args
	var candidate="candidate" in args
	L.settings["reduce_motion"]=true
	if mobile:get_viewport().size=Vector2i(800,360)
	await get_tree().process_frame
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("536575");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("d7d3c7");env.environment.ambient_light_energy=0.9;add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38,-36,0);sun.light_color=Color("fff1dc");sun.light_energy=1.45;sun.shadow_enabled=true;add_child(sun)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=40;add_child(cam);cam.position=Vector3(62,23,23);cam.look_at(Vector3(0,11.5,0));cam.current=true
	var ship:=Node3D.new();add_child(ship)
	var model:Node3D=load("res://assets/ships/caravel.glb").instantiate();ship.add_child(model)
	_fix_roblox_colors(model)
	var aabb:=_aabb(model);var length:float=maxf(aabb.size.x,aabb.size.z);model.scale=Vector3.ONE*(34.0/maxf(length,0.001));aabb=_aabb(model)
	if aabb.size.x>aabb.size.z:model.rotation_degrees.y=90.0;aabb=_aabb(model)
	var ship_length:=maxf(aabb.size.x,aabb.size.z);var draft:=aabb.position.y+minf(aabb.size.y*0.10,ship_length*0.04);model.position-=Vector3(aabb.get_center().x,draft,aabb.get_center().z)
	Paint.skin(ship)
	var count=0
	var diagnostic=("diagnostic" in args)
	for m in model.find_children("*","MeshInstance3D",true,false):
		if diagnostic and m.name in ["caravel_hull_seam","caravel_hull_darkwood"]:
			var mat=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color.RED if m.name=="caravel_hull_seam" else Color.GREEN;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;m.set_surface_override_material(0,mat)
		if m.name not in ["caravel_hull_hull","caravel_hull_hull2"]:continue
		var uv=(m.mesh as ArrayMesh).surface_get_format(0)&Mesh.ARRAY_FORMAT_TEX_UV
		print("UV ",m.name," ",uv," tangents ",(m.mesh as ArrayMesh).surface_get_format(0)&Mesh.ARRAY_FORMAT_TANGENT)
		if candidate:
			assert(uv!=0)
			var old=m.get_active_material(0) as ShaderMaterial
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://shaders/planks.gdshader")
			mat.set_shader_parameter("tone",old.get_shader_parameter("tint"))
			mat.set_shader_parameter("grain",preload("res://assets/env/ship_grain.webp"))
			mat.set_shader_parameter("relief",preload("res://assets/env/ship_grain_n.webp"))
			m.set_surface_override_material(0,mat)
			count+=1
	assert(count==(2 if candidate else 0))
	var tag=("diagnostic" if diagnostic else ("candidate" if candidate else "baseline"))+("_mobile" if mobile else "")
	if "seam" in args:tag="seam_"+tag
	if "ribs" in args:tag="ribs_"+tag
	if "geometry" in args:tag="geometry_"+tag
	if "original" in args:tag="original_"+tag
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://"+tag+"_full.png")
	cam.size=23;cam.position=Vector3(68,13,17);cam.look_at(Vector3(0,1.7,0))
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://"+tag+"_close.png")
	var t:=Time.get_ticks_usec()
	for i in 20:await RenderingServer.frame_post_draw
	print("NATIVE ",tag," surfaces=",count," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," sampled_ms=",float(Time.get_ticks_usec()-t)/20000.0)
	get_tree().quit()
func _fix_roblox_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
				dup.albedo_color = dup.albedo_color.srgb_to_linear()
				dup.roughness = max(dup.roughness, 0.7)
				var nm := String(mat.resource_name).to_lower()
				if nm.begins_with("sail"):
					# 돛: 양면, 리넨 천(빛이 비치는 느낌은 약한 뒷빛)
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.roughness = 0.95
					dup.backlight_enabled = true
					dup.backlight = Color(0.35, 0.30, 0.22)
					_grain(dup, "cloth", 0.5)
				elif nm in ["darkwood", "hull", "hull2", "seam", "wood", "pale", "decklight", "deck", "window", "rig", "rope"]:
					_grain(dup, "wood", 0.42)
				elif nm in ["bronze", "gold", "iron"]:
					dup.metallic = 0.75 if nm != "iron" else 0.55
					dup.roughness = 0.38
				else:
					var ac: Color = (mat as StandardMaterial3D).albedo_color
					_grain(dup, "stone" if ac.s < 0.22 else ("wood" if ac.v < 0.62 and ac.h < 0.14 else "plaster"), 0.24)
					dup.metallic = minf(dup.metallic, 0.15)  # 텍스처 없는 건물 재질이 쇠처럼 번쩍이지 않게
				mi.set_surface_override_material(i, dup)

# 사진 재질의 무늬만 세 방향에서 입힌다(원본 UV 없어도 됨). 색은 원본 그대로.
func _grain(m: StandardMaterial3D, kind: String, scale: float) -> void:
	m.albedo_texture = load("res://assets/env/one_%s.webp" % kind)
	m.albedo_color = Color(m.albedo_color.r * 1.36, m.albedo_color.g * 1.36, m.albedo_color.b * 1.36, m.albedo_color.a)   # 무늬 평균(회색)만큼 되돌림
	m.normal_enabled = true
	m.normal_texture = load("res://assets/env/one_%s_n.webp" % kind)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale

func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out

