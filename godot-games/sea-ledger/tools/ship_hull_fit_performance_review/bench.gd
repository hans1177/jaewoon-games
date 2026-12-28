extends Node3D
const Paint=preload("res://scripts/ship_paint.gd")
const ORIGINAL=preload("res://assets/ships/caravel.glb")
const CORRECTED=preload("res://assets/ships/benchmark_corrected.glb")
var current:Node3D
func _ready():
	var mobile="mobile" in OS.get_cmdline_user_args()
	L.settings["reduce_motion"]=true
	if mobile:get_viewport().size=Vector2i(800,360)
	await get_tree().process_frame
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("536575");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("d7d3c7");env.environment.ambient_light_energy=0.9;add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38,-36,0);sun.light_color=Color("fff1dc");sun.light_energy=1.45;sun.shadow_enabled=true;add_child(sun)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=23;add_child(cam);cam.position=Vector3(68,13,17);cam.look_at(Vector3(0,1.7,0));cam.current=true
	print("BENCH viewport=",get_viewport().size," six paired alternating order, 25 warmup frames, 40 measured post-draw intervals")
	for pair in 6:
		for mode in (["baseline","candidate"] if pair%2==0 else ["candidate","baseline"]):
			await measure(pair,mode)
	get_tree().quit()
func measure(pair:int,mode:String)->void:
	if is_instance_valid(current):
		current.queue_free()
		await get_tree().process_frame
	current=Node3D.new();add_child(current)
	var model:Node3D=(ORIGINAL if mode=="baseline" else CORRECTED).instantiate();current.add_child(model)
	# Both packed scenes are exact in-project asset byte variants. Use exact active
	# caravel identity solely for shared cloth-role code, not path-dependent material changes.
	model.scene_file_path="res://assets/ships/caravel.glb"
	_fix_roblox_colors(model)
	var aabb:=_aabb(model);var length:float=maxf(aabb.size.x,aabb.size.z);model.scale=Vector3.ONE*(34.0/maxf(length,0.001));aabb=_aabb(model)
	if aabb.size.x>aabb.size.z:model.rotation_degrees.y=90.0;aabb=_aabb(model)
	var ship_length:=maxf(aabb.size.x,aabb.size.z);var draft:=aabb.position.y+minf(aabb.size.y*0.10,ship_length*0.04);model.position-=Vector3(aabb.get_center().x,draft,aabb.get_center().z)
	Paint.skin(current)
	var cloth=0
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	assert(meshes.size()==31)
	for m in meshes:
		for i in m.mesh.get_surface_count():
			var mat=m.get_active_material(i)
			if mat is ShaderMaterial and mat.get_shader_parameter("own_cloth")==true:
				cloth+=1
				assert(float(mat.get_shader_parameter("cloth_flutter"))==0.)
	assert(cloth==1)
	for i in 25:await RenderingServer.frame_post_draw
	var frames:Array[float]=[]
	var time:=Time.get_ticks_usec()
	for i in 40:
		await RenderingServer.frame_post_draw
		var t:=Time.get_ticks_usec()
		frames.append(float(t-time)/1000.)
		time=t
	print("SAMPLE ",JSON.stringify({"pair":pair,"mode":mode,"ms":frames,"calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"meshes":meshes.size(),"cloth":cloth}))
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

