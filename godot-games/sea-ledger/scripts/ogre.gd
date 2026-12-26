extends "res://scripts/human.gd"
## 큰 사람형 괴물(뼈대 HB): 몸은 tools/ogres/ogre.py 가 정면 시트에서 만든 것, 동작·무기·효과는 사람 것을 그대로 쓴다.
const OG := "res://assets/ogres/"
static var _og := {}
const CLAW := ["ghoul", "golem", "loup_garou"]   # 무기 대신 발톱·주먹으로 싸운다
var kind := "troll"
var fur: Array = []

static func has_kind(n: String) -> bool:
	return ResourceLoader.exists(OG + n + ".glb")

static func info(n: String) -> Dictionary:
	if _og.is_empty(): _og = JSON.parse_string(FileAccess.get_file_as_string(OG + "ogres.json"))
	return _og.get(n, {})

func build(l: Dictionary) -> Node3D:
	kind = str(l.get("kind", "troll"))
	var q := info(kind)
	look = DEFAULT.duplicate(true)
	look.merge(l, true)
	if not l.has("arms"): look.arms = q.arms
	look.sex = "m"
	var s: Node3D = (load(OG + kind + ".glb") as PackedScene).instantiate()
	add_child(s)
	for m in s.find_children("*", "MeshInstance3D", true, false):
		parts[str(m.name)] = m
		(m as MeshInstance3D).extra_cull_margin = 1.5
	skel = s.find_children("*", "Skeleton3D", true, false)[0]
	skel.motion_scale = q.motion
	var h: Node3D = (load(DIR + "human_m.glb") as PackedScene).instantiate()   # 사람 동작을 빌린다(뼈 이름·쉬는 자세가 같다)
	anim = h.find_children("*", "AnimationPlayer", true, false)[0]
	anim.owner = null
	anim.get_parent().remove_child(anim)
	h.queue_free()
	s.add_child(anim)
	anim.root_node = NodePath("..")
	for a in anim.get_animation_list(): anim.get_animation(a).loop_mode = Animation.LOOP_NONE if is_act(a) else Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n):
		if _state == "down" or _state.begins_with("die_"): return
		if _state == "knock_down":
			play("get_up", 0.0)
			return
		if FAMILY.has(look.arms) and _state != "idle" and is_act(_state): guard()
		else: play("idle", 0.35))
	gait = (JSON.parse_string(FileAccess.get_file_as_string(DIR + "gait.json")).m as Dictionary).duplicate(true)
	for g in ["walk", "run"]: gait[g].speed = float(gait[g].speed) * float(q.motion)
	process_priority = 20
	apply()
	play("idle")
	return self

func apply() -> void:
	_gone = false
	var q := info(kind)
	var hairy: bool = q.fur
	var n := (4 if UISkin.small() else 10) if hairy else 0
	fur.clear()
	var prev: ShaderMaterial
	for i in n + 1:
		var m := _shader("ogre_skin")
		m.set_shader_parameter("skin", load(OG + kind + "_skin.jpg"))
		m.set_shader_parameter("shell", 0.0 if n == 0 else float(i) / n)
		m.set_shader_parameter("gain", q.get("gain", 1.0))
		if prev: prev.next_pass = m
		else: parts.body.material_override = m
		prev = m
		fur.append(m)
	if parts.has("bits"):
		var b := StandardMaterial3D.new()
		b.vertex_color_use_as_albedo = true
		b.roughness = 0.32
		parts.bits.material_override = b
	_arm()
	var big := float(q.get("hand", 1.0)) * 1.12   # 손이 큰 만큼 무기도 크게
	for c in skel.get_children():
		if c is BoneAttachment3D and c.get_child_count() > 0:
			var g: Node3D = c.get_child(0)
			if c.bone_name == "thigh_l" or kind in CLAW: c.visible = false
			g.basis = g.basis.scaled(Vector3.ONE * big)
	grip()

func apply_shape() -> void: pass

func aura(c: Color) -> void:
	for m in fur: m.set_shader_parameter("aura", c)

func status(k: String, secs: float) -> void:
	aura(STATUS[k] * 0.6)
	if k == "stun": play("stun", 0.15)
	get_tree().create_timer(secs).timeout.connect(func():
		aura(Color.BLACK)
		if k == "stun" and _state == "stun": guard())

func fade(kd := "ash") -> void:
	_gone = true
	create_tween().tween_method(func(x: float): for m in fur: m.set_shader_parameter("gone", x), 0.0, 1.0, 1.5)
	for x in skel.find_children("*", "MeshInstance3D", true, false):
		if x != parts.body: (x as MeshInstance3D).visible = false
	for i in 6: get_tree().create_timer(0.1 + i * 0.2).timeout.connect(func(): _sparks(global_position + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)) * scale.x, Vector3.UP, 18, Color(1.0, 0.55, 0.22) if kd != "light" else Color(0.8, 0.9, 1.0), 1.4, ""))
	get_tree().create_timer(1.7).timeout.connect(func():
		visible = false
		faded.emit())
