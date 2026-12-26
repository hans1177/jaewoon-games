extends Node3D
## 사람 하나: 몸(남·여) + 얼굴·체형 조절 + 머리·수염·옷·신발 고르기 + 실제 모션캡처 움직임.
## 몸은 MakeHuman(CC0), 움직임은 CMU 모션캡처. tools/people/ 가 만든다. 이 파일은 저장·승인·소유를 건드리지 않는다.

const DIR := "res://assets/people/"
const TEX := "res://assets/people/tex/"
const SKINS := [   # 피부색 8단계: [어두운 결 비율, 색]
	[0.0, Color(0.53, 0.50, 0.49)], [0.0, Color(0.50, 0.48, 0.46)], [0.0, Color(0.48, 0.44, 0.40)], [0.0, Color(0.44, 0.38, 0.33)],
	[0.35, Color(0.50, 0.45, 0.40)], [0.62, Color(0.54, 0.50, 0.45)], [0.85, Color(0.56, 0.53, 0.50)], [1.0, Color(0.46, 0.45, 0.46)]]
const HAIR := {"black": Color(0.040, 0.034, 0.032), "dark": Color(0.105, 0.062, 0.038), "brown": Color(0.135, 0.075, 0.038), "chestnut": Color(0.20, 0.082, 0.034), "blond": Color(0.46, 0.31, 0.15), "red": Color(0.34, 0.10, 0.030), "gray": Color(0.34, 0.33, 0.32), "white": Color(0.66, 0.65, 0.62)}
const SHAPES := {"oval": {}, "round": {"face_wide": 0.7, "face_long": -0.5, "chin": -0.4, "jaw": -0.1}, "square": {"jaw": 0.9, "face_wide": 0.15, "chin": 0.3}, "long": {"face_long": 0.8, "face_wide": -0.3, "chin": 0.4}, "heart": {"jaw": -0.8, "cheek": 0.6, "chin": 0.2}}
## 얼굴 유형: 출발점일 뿐, 피부·머리·눈·얼굴형은 무엇이든 자유롭게 섞는다
const TYPES := {
	"med": {"m": {"nose_long": 0.35, "nose_bridge": 0.45, "brow": -0.15, "lips": 0.1}, "skin": 2, "hair": "dark", "eye": "brown"},
	"north": {"m": {"nose_wide": -0.3, "face_long": 0.2, "cheek": 0.25, "lips": -0.3}, "skin": 0, "hair": "blond", "eye": "blue"},
	"west_asia": {"m": {"nose_long": 0.55, "nose_bridge": 0.65, "brow": -0.25, "eye_size": 0.25, "face_long": 0.2}, "skin": 3, "hair": "black", "eye": "brown"},
	"south_asia": {"m": {"asian": 0.12, "african": 0.18, "eye_size": 0.4, "nose_bridge": 0.3, "lips": 0.3}, "skin": 5, "hair": "black", "eye": "brown"},
	"east_asia": {"m": {"asian": 1.0}, "skin": 1, "hair": "black", "eye": "brown"},
	"se_asia": {"m": {"asian": 0.75, "african": 0.15, "nose_wide": 0.35, "lips": 0.35}, "skin": 4, "hair": "black", "eye": "brown"},
	"west_africa": {"m": {"african": 1.0}, "skin": 7, "hair": "black", "eye": "brown"}}
const HAIRS := {"m": ["short02", "short04", "short01", "ponytail01", "long01", "sangtu", "ming", "chonmage", "sohatsu", ""], "f": ["braid01", "ponytail01", "long01", "bob01", "short02", "daenggi", "jjok", "ssang", "suihatsu", "sohatsu"]}
## 나라마다 다른 한두 가지만 살린다(색은 원본 NationAttire 색표 = data/nation_attire_palette.json)
const NATION := {
	"portugal": {"outfit": "voyager", "hat": "beret", "acc": ["cross"], "type": "med"},
	"spain": {"outfit": "merchant", "hat": "beret", "acc": ["cross", "collar"], "type": "med"},
	"england": {"outfit": "voyager", "hat": "knit", "acc": ["collar"], "type": "north"},
	"netherlands": {"outfit": "merchant", "hat": "wide", "acc": ["collar"], "type": "north"},
	"france": {"outfit": "merchant", "hat": "beret", "acc": ["collar"], "type": "north"},
	"venice": {"outfit": "merchant", "hat": "beret", "acc": ["necklace"], "type": "med"},
	"denmark": {"outfit": "hunter", "hat": "knit", "acc": [], "type": "north"},
	"sweden": {"outfit": "hunter", "hat": "wide", "acc": ["collar"], "type": "north"},
	"ottoman": {"outfit": "caftan", "hat": "turban", "acc": [], "type": "west_asia"},
	"swahili": {"outfit": "caftan", "hat": "turban", "acc": ["necklace"], "type": "west_africa"},
	"malabar": {"outfit": "sailor", "hat": "turban", "acc": ["necklace", "earring"], "type": "south_asia"},
	"new_spain": {"outfit": "sailor", "hat": "wide", "acc": ["cross"], "type": "med"},
	"china": {"outfit": "caftan", "hat": "square", "acc": [], "type": "east_asia", "hair": ["ming", "ssang"]},
	"korea": {"outfit": "jeogori", "hat": "gat", "acc": ["manggeon"], "type": "east_asia", "hair": ["sangtu", "daenggi"]},
	"japan": {"outfit": "jeogori", "hat": "", "acc": [], "type": "east_asia", "hair": ["chonmage", "suihatsu"]}}
const OUTER := ["jerkin", "jerkin_skirt", "coat", "coat_skirt", "caftan", "caftan_skirt"]
## 옷감마다 다른 흔들림
const FLEX := {"leather": 0.10, "velvet": 0.40, "wool": 0.35, "linen": 0.65, "brocade": 0.45, "satin": 1.0}
static var _pal := {}

static func nation_look(nid: String, base: Dictionary) -> Dictionary:
	var n: Dictionary = NATION[nid]
	var l := base.duplicate(true)
	var t: Dictionary = TYPES[n.type]
	l.merge({"type": n.type, "skin": t.skin, "hair_col": t.hair, "eye": t.eye, "outfit": n.outfit, "hat": n.hat, "acc": (n.acc as Array).duplicate(), "dye": {}, "shoes": "shoes_low" if n.outfit in ["merchant", "caftan", "jeogori", "sailor"] else "boots_tall"}, true)
	l.hair = n.hair[0 if l.sex == "m" else 1] if n.has("hair") else HAIRS[l.sex][0]
	if l.sex == "f" and nid == "korea":
		l.hat = ""
		l.acc = []
	if _pal.is_empty():
		var f := FileAccess.open("res://data/nation_attire_palette.json", FileAccess.READ)
		_pal = JSON.parse_string(f.get_as_text()).palette
	if _pal.has(nid):
		var p: Dictionary = _pal[nid].merchant[l.sex]
		var o := Color(str(p.outer[1])).srgb_to_linear()
		var lo := Color(str(p.lower[0])).srgb_to_linear()
		var h := Color(str(p.hatColors[0])).srgb_to_linear()
		var has_outer := false
		for k in OUTER:
			if CLOTH[l.outfit].has(k):
				l.dye[k] = o
				has_outer = true
		if not has_outer: l.dye["doublet"] = o
		elif l.outfit != "caftan": l.dye["doublet"] = Color(str(p.outer[2])).srgb_to_linear()
		for k in ["hose", "wide"]: l.dye[k] = lo
		for k in HATS[l.hat]:
			if k != "hat_plume" and l.hat != "gat": l.dye[k] = h
	return l
## 한 번만 하고 돌아오는 동작 / 싸움 동작
const ONCE := ["jump", "leap", "duck", "slash1", "slash2", "slash3", "thrust", "aim", "fish_cast", "plant", "pickup", "drink"]
const FIGHT := ["slash1", "slash2", "slash3", "thrust", "aim", "duck"]
const MOVES := ["idle", "walk", "run", "jump", "leap", "duck", "guard", "slash1", "slash2", "slash3", "thrust", "aim", "fish_cast", "fish_reel", "chop", "dig", "hammer", "saw", "row", "sweep", "rope", "cook", "plant", "pickup", "drink", "climb", "push"]
const TIES := {"sangtu": ["linen", Color(0.03, 0.03, 0.035)], "ming": ["satin", Color(0.10, 0.22, 0.20)], "ssang": ["satin", Color(0.45, 0.05, 0.06)], "chonmage": ["linen", Color(0.75, 0.73, 0.68)], "sohatsu": ["linen", Color(0.40, 0.06, 0.05)], "daenggi": ["satin", Color(0.42, 0.03, 0.05)], "jjok": ["satin", Color(0.55, 0.62, 0.56)], "suihatsu": ["linen", Color(0.80, 0.78, 0.72)]}
const CLOTH := {   # 옷 한 벌: 보이는 조각 = [옷감, 색, 무늬 크기]
	"voyager": {"doublet": ["linen", Color(0.13, 0.19, 0.30), 9.0], "jerkin": ["leather", Color(0.27, 0.14, 0.07), 0.6], "jerkin_skirt": ["leather", Color(0.27, 0.14, 0.07), 0.6], "jerkin_trim": ["leather", Color(0.12, 0.065, 0.035), 1.0], "buttons": "brass", "hose": ["linen", Color(0.15, 0.13, 0.11), 9.0], "belt": ["leather", Color(0.09, 0.05, 0.03), 1.0], "buckle": "brass", "pouch": ["leather", Color(0.22, 0.115, 0.055), 1.0]},
	"sailor": {"doublet": ["linen", Color(0.60, 0.55, 0.45), 9.0], "sash": ["linen", Color(0.40, 0.055, 0.04), 1.0], "wide": ["linen", Color(0.17, 0.20, 0.24), 9.0]},
	"merchant": {"doublet": ["satin", Color(0.32, 0.045, 0.05), 6.0], "coat": ["velvet", Color(0.055, 0.075, 0.065), 0.6], "coat_skirt": ["velvet", Color(0.055, 0.075, 0.065), 0.6], "coat_trim": ["velvet", Color(0.30, 0.19, 0.10), 1.6], "hose": ["linen", Color(0.075, 0.065, 0.06), 9.0], "belt": ["leather", Color(0.07, 0.04, 0.025), 1.0], "buckle": "brass", "pouch": ["leather", Color(0.18, 0.09, 0.045), 1.0]},
	"hunter": {"doublet": ["linen", Color(0.30, 0.27, 0.19), 9.0], "jerkin": ["leather", Color(0.10, 0.075, 0.05), 0.6], "jerkin_trim": ["leather", Color(0.24, 0.15, 0.08), 1.0], "hose": ["linen", Color(0.13, 0.145, 0.09), 9.0], "belt": ["leather", Color(0.15, 0.08, 0.04), 1.0], "buckle": "iron", "pouch": ["leather", Color(0.15, 0.08, 0.04), 1.0]},
	"caftan": {"doublet": ["linen", Color(0.62, 0.58, 0.49), 9.0], "caftan": ["brocade", Color(0.045, 0.21, 0.20), 0.45], "caftan_skirt": ["brocade", Color(0.045, 0.21, 0.20), 0.45], "caftan_trim": ["satin", Color(0.50, 0.33, 0.10), 1.0], "sash": ["satin", Color(0.48, 0.13, 0.05), 1.0], "wide": ["linen", Color(0.46, 0.40, 0.31), 9.0]},
	"jeogori": {"doublet": ["satin", Color(0.40, 0.48, 0.50), 6.0], "git": ["linen", Color(0.74, 0.72, 0.68), 1.0], "goreum": ["satin", Color(0.16, 0.055, 0.075), 1.0], "wide": ["linen", Color(0.62, 0.60, 0.54), 9.0], "sash": ["linen", Color(0.10, 0.12, 0.18), 1.0]}}
const HATS := {"": {}, "beret": {"hat_beret": ["velvet", Color(0.10, 0.03, 0.04), 1.0], "hat_plume": ["satin", Color(0.72, 0.68, 0.58), 1.0]}, "knit": {"hat_knit": ["wool", Color(0.26, 0.055, 0.04), 1.4]}, "wide": {"hat_wide": ["leather", Color(0.13, 0.095, 0.065), 0.6], "hat_band": ["leather", Color(0.30, 0.17, 0.08), 1.0]}, "bandana": {"hat_bandana": ["linen", Color(0.34, 0.05, 0.045), 1.0]}, "gat": {"hat_gat": ["linen", Color(0.022, 0.021, 0.022), 2.0], "gat_string": ["satin", Color(0.05, 0.05, 0.06), 1.0]}, "square": {"hat_square": ["linen", Color(0.03, 0.032, 0.045), 2.0]}, "turban": {"hat_turban": ["linen", Color(0.70, 0.67, 0.58), 1.0]}}
const ACC := {"collar": ["linen", Color(0.74, 0.72, 0.67), 2.0], "cross": "gold", "manggeon": ["linen", Color(0.028, 0.026, 0.028), 3.0], "earring": "gold", "necklace": "gold", "eyepatch": ["leather", Color(0.035, 0.028, 0.024), 1.0]}
const METAL := {"brass": [Color(0.62, 0.43, 0.17), 0.36], "gold": [Color(0.90, 0.62, 0.22), 0.24], "iron": [Color(0.34, 0.34, 0.35), 0.48]}
## 직업별 손에 든 것·허리에 찬 것: [오른손, 왼손, 허리]
const ARMS := {"": [], "admiral": ["sword", "", "dagger"], "hunter": ["axe", "shield", ""], "explorer": ["crossbow", "", "dagger"], "merchant": ["staff", "", "dagger"], "navigator": ["astrolabe", "", "dagger"], "raider": ["cutlass", "", "dagger"], "guard": ["spear", "", "sword"]}
const DEFAULT := {"sex": "m", "type": "med", "shape": "oval", "skin": 2, "hair": "short02", "hair_col": "dark", "eye": "brown", "beard": "", "age": 0.0, "build": 0.0, "strong": 0.0, "height": 1.0, "morph": {}, "shoes": "boots_tall", "outfit": "voyager", "hat": "", "acc": [], "arms": "", "dye": {}}
static var _res := {}
var look := {}
var parts := {}
var skel: Skeleton3D
var anim: AnimationPlayer
var gait := {}               # 이름 → 원본 이동 속도(m/s): 발이 미끄러지지 않게 재생 속도를 맞춘다
var _state := ""

static func tex(n: String) -> Texture2D:
	if not _res.has(n):
		_res[n] = load(TEX + n) if ResourceLoader.exists(TEX + n) else null
	return _res[n]


func build(l: Dictionary) -> Node3D:
	look = DEFAULT.duplicate(true)
	look.merge(l, true)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	parts.clear()
	var s: Node3D = (load(DIR + "human_%s.glb" % look.sex) as PackedScene).instantiate()
	add_child(s)
	for m in s.find_children("*", "MeshInstance3D", true, false):
		parts[str(m.name)] = m
		(m as MeshInstance3D).extra_cull_margin = 1.0
	skel = s.find_children("*", "Skeleton3D", true, false)[0]
	anim = s.find_children("*", "AnimationPlayer", true, false)[0]
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ONCE else Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n): play("guard" if look.arms != "" and _state in FIGHT else "idle", 0.3))
	var gf := FileAccess.open(DIR + "gait.json", FileAccess.READ)
	gait = JSON.parse_string(gf.get_as_text())[look.sex]
	apply()
	play("idle")
	return self


func _shader(p: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % p)
	return m

func _hair_mat(t: String, c: Color, cut := 0.45) -> ShaderMaterial:
	var m := _shader("human_hair")
	m.set_shader_parameter("tex", tex(t))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("cut", cut)
	if not _res.has("strand"):   # 머리카락 한 올 한 올의 결
		var ns := FastNoiseLite.new()
		ns.noise_type = FastNoiseLite.TYPE_SIMPLEX
		ns.frequency = 0.09
		ns.fractal_octaves = 2
		var im := ns.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_res["strand"] = ImageTexture.create_from_image(im)
	m.set_shader_parameter("strand", _res["strand"])
	return m

func _sway_mat(n: String, kind: String, c: Color, scale_: float) -> ShaderMaterial:
	var m := _shader("cloth_sway")
	m.set_shader_parameter("tex", tex("fab_%s_dif.jpg" % kind))
	m.set_shader_parameter("nor", tex("fab_%s_nor.jpg" % kind))
	m.set_shader_parameter("rou", tex("fab_%s_rou.jpg" % kind))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("uvs", scale_)
	m.set_shader_parameter("flex", FLEX[kind])
	m.set_shader_parameter("reach", {"jerkin_skirt": 1.35, "coat_skirt": 2.4, "caftan_skirt": 3.0}.get(n, 2.0))
	m.set_shader_parameter("rim", 0.3 if kind == "velvet" else 0.0)
	return m

static func metal(k: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = METAL[k][0]
	m.metallic = 0.85
	m.roughness = METAL[k][1]
	return m

static func fabric(kind: String, c: Color, scale_ := 5.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex("fab_%s_dif.jpg" % ("linen" if kind == "wool" else kind))
	m.albedo_color = c.lightened(0.0) * 1.25
	m.normal_enabled = true
	m.normal_texture = tex("fab_%s_nor.jpg" % kind)
	m.normal_scale = 1.1
	m.roughness_texture = tex("fab_%s_rou.jpg" % kind)
	m.roughness = 1.0
	m.metallic_specular = 0.3
	m.uv1_scale = Vector3(scale_, scale_, 1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind in ["velvet", "wool"]:
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.8
	return m


func _weights() -> Dictionary:
	var t: Dictionary = TYPES[look.type]
	var w := {}
	for src in [t.m, SHAPES[look.shape], look.morph]:
		for k in src:
			w[k] = float(w.get(k, 0.0)) + float(src[k])
	w["age"] = float(look.age)
	w["strong"] = float(look.strong)
	w["thin"] = maxf(0.0, -float(look.build))
	w["heavy"] = maxf(0.0, float(look.build))
	return w

## 얼굴·체형·키만 바로 반영(막대를 끄는 동안)
func apply_shape() -> void:
	var w := _weights()
	for n in parts:
		var mi: MeshInstance3D = parts[n]
		for i in mi.get_blend_shape_count():
			var b := str(mi.mesh.get_blend_shape_name(i))
			var v := 0.0
			if b.ends_with("+"): v = maxf(0.0, float(w.get(b.trim_suffix("+"), 0.0)))
			elif b.ends_with("-"): v = maxf(0.0, -float(w.get(b.trim_suffix("-"), 0.0)))
			else: v = float(w.get(b, 0.0))
			mi.set_blend_shape_value(i, clampf(v, 0.0, 1.2))
	scale = Vector3.ONE * float(look.height)

## 지금 look 을 몸에 반영
func apply() -> void:
	var sx: String = look.sex
	var w := _weights()
	apply_shape()
	for n in parts:
		var mi: MeshInstance3D = parts[n]
		mi.visible = n in ["body", "eyes", "lashes", "brow"] or n == "hair_" + str(look.hair) or n == "beard_" + str(look.beard) or n == ("shoes_low" if CLOTH[look.outfit].has("wide") else str(look.shoes))   # 통바지엔 낮은 신
	var on := {}
	on.merge(CLOTH[look.outfit])
	on.merge(HATS[look.hat])
	for k in look.acc:
		on[k] = ACC[k]
	if TIES.has(look.hair):
		on["tie_" + str(look.hair)] = [TIES[look.hair][0], TIES[look.hair][1], 1.0]
	for n in on:
		if not parts.has(n):
			continue
		parts[n].visible = true
		if on[n] is String:
			_mat(n, metal(on[n]))
		else:
			var dc: Color = look.dye.get(n, on[n][1])
			if n.ends_with("_skirt"): _mat(n, _sway_mat(n, on[n][0], dc, on[n][2]))
			else: _mat(n, fabric(on[n][0], dc, on[n][2]))
	var sk: Array = SKINS[int(look.skin)]
	var b := _shader("human_skin")
	b.set_shader_parameter("light_tex", tex("skin_%s_%s.jpg" % [sx, "asia" if float(w.get("asian", 0.0)) > 0.5 else "light"]))
	b.set_shader_parameter("dark_tex", tex("skin_%s_dark.jpg" % sx))
	b.set_shader_parameter("old_tex", tex("skin_%s_old.jpg" % sx))
	b.set_shader_parameter("dark", sk[0])
	b.set_shader_parameter("old", clampf(float(look.age), 0.0, 1.0))
	b.set_shader_parameter("tone", sk[1])
	b.set_shader_parameter("grain", tex("fab_leather_dif.jpg"))
	_mat("body", b)
	var hc: Color = (HAIR[look.hair_col] as Color).lerp(HAIR.gray, clampf(float(look.age) * 1.4 - 0.5, 0.0, 0.85))
	for n in parts:
		if n.begins_with("hair_") or n.begins_with("beard_"):
			var hm := _hair_mat(n + ".png" if ResourceLoader.exists(TEX + n + ".png") else "hair_plain.png", hc, 0.35)
			hm.set_shader_parameter("lid", {"": 99.0, "gat": 1.6, "square": 1.2}.get(look.hat, 0.25))
			_mat(n, hm)
	_mat("brow", _hair_mat("brow_%s.png" % sx, hc.darkened(0.15), 0.3))
	_mat("lashes", _hair_mat("lash_%s.png" % sx, Color(0.02, 0.015, 0.012), 0.35))
	var e := StandardMaterial3D.new()
	e.albedo_texture = tex("eye_%s.jpg" % look.eye)
	e.roughness = 0.08
	e.metallic_specular = 0.6
	_mat("eyes", e)
	for q in [["shoes_low", "shoe_low.jpg"], ["boots_tall", "boot_tall.jpg"]]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(q[1])
		m.roughness = 0.62
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if q[0] == "shoes_low":
			m.normal_enabled = true
			m.normal_texture = tex("shoe_low_nor.jpg")
		_mat(q[0], m)
	_arm()
	grip()

func _mat(n: String, m: Material) -> void:
	if parts.has(n):
		(parts[n] as MeshInstance3D).material_override = m


## 옷자락 용수철: 몸이 가면 자락은 뒤에 남고, 멈추면 앞으로 넘어왔다 돌아온다
var _sw := Vector3.ZERO
var _sv := Vector3.ZERO
var _last := Vector3.INF
var _stir := 0.0
func _process(d: float) -> void:
	if skel == null or d <= 0.0:
		return
	var here := global_position
	if _last == Vector3.INF: _last = here
	var v := global_basis.inverse() * (here - _last) / d
	_last = here
	var walk := 0.0
	if anim and _state in ["walk", "run"]:
		walk = float(gait[_state].speed) * anim.speed_scale
		if v.length() < 0.2: v = Vector3(0, 0, walk)   # 제자리걸음 미리보기
	_stir = lerpf(_stir, clampf(walk / 3.0, 0.0, 1.0), 1.0 - exp(-d * 5.0))
	var pel := skel.get_bone_pose_rotation(skel.find_bone("pelvis")).get_euler()
	var want := (Vector3(-v.x, 0, -v.z) * 0.045 + Vector3(pel.y * 0.25, 0, 0)).limit_length(0.16)
	_sv += ((want - _sw) * 90.0 - _sv * 9.0) * minf(d, 0.04)
	_sw += _sv * minf(d, 0.04)
	for n in ["jerkin_skirt", "coat_skirt", "caftan_skirt"]:
		if parts.has(n) and parts[n].visible:
			var m: ShaderMaterial = parts[n].material_override
			if m == null: continue
			m.set_shader_parameter("sway", _sw * (0.25 + 0.75 * float(m.get_shader_parameter("flex"))))
			m.set_shader_parameter("stir", _stir)

func play(s: String, blend := 0.35) -> void:
	if anim and anim.has_animation(s) and (s != _state or s in ONCE):
		_state = s
		anim.speed_scale = 1.0
		anim.play(s, blend)
		if s in ONCE: anim.seek(0.0)
		grip()

## 손가락: 힘 뺀 손 / 자루를 쥔 손(든 것이 있거나 도구를 쓰는 동작)
const BOTH_HANDS := ["guard", "slash1", "slash2", "slash3", "thrust", "fish_cast", "fish_reel", "chop", "dig", "saw", "row", "sweep", "rope", "climb"]
func grip() -> void:
	var l: Array = ARMS[look.arms]
	for i in 2:
		var hold: bool = _state in BOTH_HANDS or _state == "hammer" and i == 0 or l.size() > i and str(l[i]) != ""
		var sg := 1.0 if i == 0 else -1.0
		for f in {"index": 0.28, "middle": 0.36, "ring": 0.42, "pinky": 0.46}:
			var a: float = ({"index": 1.15, "middle": 1.30, "ring": 1.36, "pinky": 1.40} if hold else {"index": 0.28, "middle": 0.36, "ring": 0.42, "pinky": 0.46})[f]
			for j in 3:
				var bn := skel.find_bone("%s_0%d_%s" % [f, j + 1, "r" if i == 0 else "l"])
				skel.set_bone_pose_rotation(bn, Quaternion(_curl_axis(i, f), a * (0.75 if j == 0 else 1.0) * sg))
		for j in 3:
			skel.set_bone_pose_rotation(skel.find_bone("thumb_0%d_%s" % [j + 1, "r" if i == 0 else "l"]), Quaternion(Vector3(0, 1, 0), (0.42 if hold and j > 0 else 0.10) * -sg))

## 손가락 마디가 굽는 축: 손등에서 본 손가락 줄의 가로 방향
func _curl_axis(i: int, f: String) -> Vector3:
	var sd := "r" if i == 0 else "l"
	var p := func(n: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(n + "_" + sd)).origin
	var row: Vector3 = p.call("index_01") - p.call("pinky_01")
	var dir: Vector3 = p.call(f + "_02") - p.call(f + "_01")
	return (row - dir * row.dot(dir) / dir.length_squared()).normalized() * (1.0 if i == 0 else -1.0) * CURL
const CURL := 1.0

## 실제 이동 속도에 맞춰 서기·걷기·달리기를 고르고 발놀림 빠르기를 맞춘다
func move(speed: float) -> void:
	if speed < 0.12:
		play("idle")
		anim.speed_scale = 1.0
		return
	var s := "walk" if speed < (float(gait.walk.speed) + float(gait.run.speed)) * 0.5 else "run"
	play(s, 0.25)
	anim.speed_scale = clampf(speed / (float(gait[s].speed) * scale.x), 0.5, 1.8)


## 무기·도구: 손과 허리에 붙인다(tools/people/arms.py 가 만든 실물 크기, 원점 = 쥐는 곳, 날 = +Y)
const ARM_MAT := {"steel": [Color(0.72, 0.74, 0.77), 0.24, 0.95], "iron": [Color(0.26, 0.255, 0.25), 0.46, 0.85], "brass": [Color(0.66, 0.46, 0.18), 0.34, 0.9]}
func _arm() -> void:
	for c in skel.get_children():
		if c is BoneAttachment3D:
			skel.remove_child(c)
			c.queue_free()
	var l: Array = ARMS[look.arms]
	for i in l.size():
		if l[i] == "":
			continue
		var at := BoneAttachment3D.new()
		skel.add_child(at)
		at.bone_name = ["hand_r", "lowerarm_l" if l[i] == "shield" else "hand_l", "thigh_l"][i]
		var g: Node3D = (load(DIR + "arm_%s.glb" % l[i]) as PackedScene).instantiate()
		at.add_child(g)
		for m in g.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = _arm_mat(str(m.name))
		_pose(g, str(l[i]), i)

func _arm_mat(k: String) -> Material:
	if ARM_MAT.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = ARM_MAT[k][0]
		m.roughness = ARM_MAT[k][1]
		m.metallic = ARM_MAT[k][2]
		m.roughness_texture = tex("fab_leather_rou.jpg")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m
	match k:
		"grip": return fabric("leather", Color(0.10, 0.05, 0.03), 1.0)
		"rope": return fabric("linen", Color(0.45, 0.38, 0.26), 1.0)
	var w := fabric("leather", Color(0.30, 0.17, 0.085), 0.4)
	w.uv1_scale = Vector3(0.5, 0.12, 1)
	return w

func _pose(g: Node3D, k: String, slot: int) -> void:
	var sd := "r" if slot == 0 else "l"
	var hand := skel.get_bone_global_rest(skel.find_bone("hand_" + sd)).origin
	var mid := skel.get_bone_global_rest(skel.find_bone("middle_01_" + sd)).origin
	var thumb := skel.get_bone_global_rest(skel.find_bone("thumb_02_" + sd)).origin
	if slot == 2:   # 허리 왼쪽에 비스듬히
		g.basis = Basis(Vector3(1, 0, 0), -2.62) * Basis(Vector3(0, 1, 0), PI * 0.5)
		g.position = Vector3(0.13, 0.075, 0.03)
		return
	var ax := (mid - hand).normalized()          # 손목 → 손가락
	var out := (thumb - hand)
	out = (out - ax * out.dot(ax)).normalized()   # 엄지 쪽 = 날이 나가는 쪽
	var palm := ax.cross(out).normalized() * (1.0 if slot == 0 else -1.0)
	if k == "shield":
		var fore := skel.get_bone_global_rest(skel.find_bone("lowerarm_l")).origin
		var fx := (hand - fore).normalized()
		var nz := (Vector3(1, 0, 0) - fx * fx.x).normalized()
		g.basis = Basis(nz.cross(fx) * -1.0, fx, nz).orthonormalized()
		g.position = fx * (hand - fore).length() * 0.62 + nz * 0.055
		return
	var up := out if k != "astrolabe" else -ax
	if k in ["staff", "spear"]:   # 세워 짚는다
		up = (out * 0.35 - ax).normalized()
	elif k != "astrolabe":       # 칼끝이 앞쪽 아래로
		up = (out + ax * 0.75).normalized()
	var xx := (up.cross(palm)).normalized()
	g.basis = Basis(xx, up, xx.cross(up)).orthonormalized()
	g.position = (mid - hand) * 0.86 + palm * -0.022
	if k == "astrolabe":
		g.position = mid - hand + ax * 0.03
