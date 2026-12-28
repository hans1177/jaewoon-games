extends Node3D
const Paint=preload("res://scripts/ship_paint.gd")
const Base=preload("res://scripts/ship_paint_baseline.gd")
var checks:=0
var failures:=0
func ck(v:bool,msg:String)->void:
	checks+=1
	if not v:failures+=1;print("FAIL ",msg)
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var mode:="baseline" if "baseline" in args else "candidate"
	var mobile:bool="mobile" in args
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
	if mode=="baseline":Base.skin(ship)
	else:Paint.skin(ship)
	var wood_count:=0;var cloth_count:=0
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mi:=item as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat:=mi.get_active_material(i)
			if mat is ShaderMaterial:
				if (mat as ShaderMaterial).get_shader_parameter("own_cloth") == true:
					cloth_count+=1;ck(float((mat as ShaderMaterial).get_shader_parameter("cloth_flutter"))==0.0,"cloth held still")
				var role:Variant=(mat as ShaderMaterial).get_shader_parameter("own_hull_wood")
				if role!=null and int(role)>0:
					wood_count+=1;print("WOOD_ROLE ",mi.name," ",role)
					ck(mi.name in ["caravel_hull_darkwood","caravel_hull_hull","caravel_hull_hull2","caravel_hull_seam","caravel_hull_wood","caravel_hull_pale"],"reviewed hull only")
	ck(wood_count==(0 if mode=="baseline" else 6),"explicit shell/caulk surfaces only")
	ck(cloth_count==1,"same cloth role")
	ck(model.find_children("*","MeshInstance3D",true,false).size()==31,"same existing model")
	var tag:=mode+("_mobile" if mobile else "")
	await get_tree().create_timer(0.7).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://"+tag+"_full.png")
	cam.size=23;cam.position=Vector3(68,13,17);cam.look_at(Vector3(0,1.7,0))
	await get_tree().create_timer(0.6).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://"+tag+"_close.png")
		var t:=Time.get_ticks_usec()
		for i in 20:await RenderingServer.frame_post_draw
		var dt:=float(Time.get_ticks_usec()-t)/20000.0
		print("DRAW_MONITOR calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," frame_ms_llvmpipe=",dt)
	print("WOOD_NATIVE ",tag," checks=",checks," failures=",failures," roles=",wood_count," viewport=",get_viewport().size)
	get_tree().quit(failures)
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


