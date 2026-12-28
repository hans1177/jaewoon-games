extends SceneTree
## 3D 초상 사진관: 초상 이름마다 게임 속 인물을 세워 찍는다. godot --path . -s tools/people/booth.gd -- [앞글자,…|all] [몫 나머지]
const W := Vector2i(350, 460)
func _init() -> void: run.call_deferred()

func run() -> void:
	await process_frame
	var P = load("res://scripts/persona.gd")
	var H = load("res://scripts/human.gd")
	var arg := OS.get_cmdline_user_args()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
	var fs: Array = []
	for k in d.hero: fs.append_array(d.hero[k])
	for k in d.crew: fs.append(d.crew[k])
	for q in d.npc: fs.append(q.f)
	if arg.size() > 0 and arg[0] != "all": fs = fs.filter(func(f): return Array(arg[0].split(",")).any(func(a): return str(f).begins_with(a)))
	if arg.size() > 2: fs = fs.filter(func(f): return fs.find(f) % int(arg[1]) == int(arg[2]))
	var v := SubViewport.new()
	v.size = W * 2
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.08, 0.065)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.68, 0.80)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	v.add_child(env)
	for q in [[Vector3(-32, 48, 0), Color(1.0, 0.89, 0.74), 0.95], [Vector3(-14, -140, 0), Color(0.55, 0.70, 1.0), 0.75]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = float(q[2]) > 0.9
		l.directional_shadow_max_distance = 6.0
		v.add_child(l)
	# 뒷배경: 어두운 항구 빛 번짐(문화권마다 빛깔이 다르다)
	var bg := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(5, 5)
	bg.mesh = qm
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = "shader_type spatial; render_mode unshaded; uniform vec3 a : source_color; uniform vec3 b : source_color; float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} void fragment(){ vec2 p=UV*6.0; float k=n(p)*0.6+n(p*2.3+4.0)*0.3+n(p*5.0)*0.1; float r=1.0-smoothstep(0.05,0.34,distance(UV,vec2(0.5,0.48))); ALBEDO=mix(a,b,clamp(k*0.7+r*0.65-0.2,0.0,1.0)); }"
	bg.material_override = bm
	v.add_child(bg)
	var cam := Camera3D.new()
	cam.fov = 20.0
	v.add_child(cam)
	for f in fs:
		var l: Dictionary = P.look(str(f))
		l.arms = ""
		var m: Node3D = H.new()
		v.add_child(m)
		m.build(l)
		m.play("idle", 0.0)
		m.rotation.y = (0.42 if hash(f) % 2 else -0.42)
		var tone: Array = {"east_asia": [Color(0.05, 0.07, 0.09), Color(0.30, 0.33, 0.33)], "north": [Color(0.05, 0.07, 0.10), Color(0.32, 0.36, 0.40)], "west_asia": [Color(0.10, 0.06, 0.04), Color(0.48, 0.33, 0.19)],
			"south_asia": [Color(0.09, 0.06, 0.05), Color(0.44, 0.31, 0.20)], "west_africa": [Color(0.10, 0.07, 0.04), Color(0.50, 0.38, 0.22)]}.get(str(l.type), [Color(0.08, 0.065, 0.055), Color(0.42, 0.34, 0.25)])
		bm.set_shader_parameter("a", tone[0])
		bm.set_shader_parameter("b", tone[1])
		for i in 4: await process_frame
		var hd: Vector3 = (m.skel.global_transform * m.skel.get_bone_global_pose(m.skel.find_bone("head"))).origin
		var tall := 0.0 if str(l.hat) in ["turban", "beret", "wide", "knit", "cone", "gat", "hachi", "pyrae"] else 1.0   # 모자가 높으면 조금 물러난다
		cam.position = hd + Vector3(0, 0.0, 1.72 - 0.26 * tall)
		cam.look_at(hd + Vector3(0, -0.035 + 0.025 * tall, 0))
		bg.position = hd + Vector3(0, 0, -1.6)
		for i in 2: await RenderingServer.frame_post_draw
		var im := v.get_texture().get_image()
		im.resize(W.x, W.y, Image.INTERPOLATE_LANCZOS)
		var p := "res://assets/portraits3d/" + str(f)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(p.get_base_dir()))
		im.save_webp(ProjectSettings.globalize_path(p), true, 0.86)
		m.free()
		print("SHOT ", f)
	quit()
