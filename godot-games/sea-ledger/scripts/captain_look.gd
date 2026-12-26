extends SubViewport
## 꾸민 선장을 저장·되살리고, 얼굴 사진을 한 번 찍어 초상으로 쓴다. 겉모습만 다룬다(능력·소유·결제와 무관)
signal shot(tex: Texture2D)
const Human = preload("res://scripts/human.gd")
static var portrait: Texture2D       # 지금 선장의 얼굴 사진(Faces.hero 가 먼저 쓴다)

## 저장용: 색은 숫자 셋으로
static func pack(l: Dictionary) -> Dictionary:
	var o := clean(l)
	for k in o.dye:
		var c: Color = o.dye[k]
		o.dye[k] = [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001)]
	return o

## 되살리기: 모르는 이름·틀린 모양은 버리고 기본값. 빈 사전은 '아직 안 꾸밈'
static func clean(v: Variant) -> Dictionary:
	if not v is Dictionary or v.is_empty(): return {}
	if Human.OLD_OUTFIT.has(v.get("outfit")): v = v.merged({"outfit": Human.OLD_OUTFIT[v.outfit], "dye": {}}, true)
	var o: Dictionary = Human.DEFAULT.duplicate(true)
	var pick := {"sex": ["m", "f"], "outfit": Human.CLOTH.keys(), "hat": Human.HATS.keys(), "arms": Human.ARMS.keys(), "type": Human.TYPES.keys()}
	for k in o:
		if not v.has(k): continue
		var x: Variant = v[k]
		match typeof(o[k]):
			TYPE_STRING:
				if x is String and x.length() <= 40 and (not pick.has(k) or x in pick[k]) and (x == "" or x.is_valid_identifier()): o[k] = x
			TYPE_INT:
				if x is int or x is float: o[k] = clampi(int(x), 0, 63)
			TYPE_FLOAT:
				if (x is int or x is float) and is_finite(float(x)): o[k] = clampf(float(x), 0.88 if k in ["height", "frame"] else -1.0, 1.14 if k in ["height", "frame"] else 1.0)
			TYPE_ARRAY:
				if x is Array: o[k] = x.filter(func(a): return a is String and Human.ACC.has(a)).slice(0, 8)
			TYPE_DICTIONARY:
				if not x is Dictionary: continue
				for n in x:
					if not n is String or n.length() > 24: continue
					var y: Variant = x[n]
					if k == "morph" and (y is float or y is int) and is_finite(float(y)): o.morph[n] = clampf(float(y), -1.0, 1.0)
					elif k == "dye" and y is Color: o.dye[n] = y
					elif k == "dye" and y is Array and y.size() == 3 and y.all(func(c): return c is float or c is int): o.dye[n] = Color(clampf(y[0], 0, 1), clampf(y[1], 0, 1), clampf(y[2], 0, 1))
	if not o.hair in Human.HAIRS[o.sex]: o.hair = Human.HAIRS[o.sex][0]
	if int(Human.ARMS[o.arms][4]) > GameState.year(): o.arms = ""
	return o

func snap(look: Dictionary) -> void:
	size = Vector2i(384, 480)
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.085, 0.066, 0.050)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.66, 0.70, 0.78)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	for q in [[Vector3(-30, 42, 0), Color(1.0, 0.90, 0.76), 1.15], [Vector3(-18, -145, 0), Color(0.55, 0.68, 1.0), 0.6]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = float(q[2]) > 1.0
		l.directional_shadow_max_distance = 6.0
		add_child(l)
	var m: Node3D = Human.new()
	add_child(m)
	var bare := look.duplicate(true)
	bare.arms = ""
	m.build(bare)
	m.rotation.y = 0.32
	var cam := Camera3D.new()
	cam.fov = 20.0
	add_child(cam)
	for i in 3: await get_tree().process_frame
	var hd: Vector3 = (m.skel.global_transform * m.skel.get_bone_global_pose(m.skel.find_bone("head"))).origin
	cam.position = hd + Vector3(0, 0.05, 1.45)
	cam.look_at(hd + Vector3(0, 0.0, 0))
	for i in 3: await RenderingServer.frame_post_draw
	portrait = ImageTexture.create_from_image(get_texture().get_image())
	shot.emit(portrait)
	queue_free()
