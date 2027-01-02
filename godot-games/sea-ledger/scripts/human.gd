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
	"china": {"outfit": "ming", "hat": "", "acc": [], "type": "east_asia", "hair": ["ming", "ssang"]},
	"korea": {"outfit": "joseon", "hat": "gat", "acc": ["manggeon"], "type": "east_asia", "hair": ["sangtu", "daenggi"]},
	"japan": {"outfit": "edo", "hat": "", "acc": [], "type": "east_asia", "hair": ["chonmage", "suihatsu"]}}
const OUTER := ["jerkin", "jerkin_skirt", "coat", "coat_skirt", "caftan", "caftan_skirt"]
## 옷감마다 다른 흔들림
const FLEX := {"leather": 0.10, "velvet": 0.40, "wool": 0.35, "linen": 0.65, "brocade": 0.45, "satin": 1.0}
static var _pal := {}

static func for_nation(nid: String) -> Dictionary:
	return nation_look(nid, DEFAULT) if NATION.has(nid) else DEFAULT.duplicate(true)

static func nation_look(nid: String, base: Dictionary) -> Dictionary:
	var n: Dictionary = NATION[nid]
	var l := base.duplicate(true)
	var t: Dictionary = TYPES[n.type]
	l.merge({"type": n.type, "skin": t.skin, "hair_col": t.hair, "eye": t.eye, "outfit": n.outfit, "hat": n.hat, "acc": (n.acc as Array).duplicate(), "dye": {}, "shoes": "shoes_low" if n.outfit in ["merchant", "caftan", "sailor", "joseon", "ming"] else ("geta" if n.outfit == "edo" else "boots_tall")}, true)
	nation_face(l, nid, 0)
	if str(l.arms) in ARM_GROUPS.blade: l.arms = NATION_SWORD.get(nid, "rapier")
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
		if CLOTH[l.outfit].has("jeo_long"):   # 동아시아 활동복: 윗옷·소매는 겉빛, 자락과 치마는 아랫빛
			if nid != "korea": for k in ["jeo_long", "sl_bound_skirt"]: l.dye[k] = (CLOTH[l.outfit][k][1] as Color).lerp(o, 0.45)
		elif not has_outer: l.dye["doublet"] = o
		elif l.outfit != "caftan": l.dye["doublet"] = Color(str(p.outer[2])).srgb_to_linear()
		for k in ["hose", "wide"]: l.dye[k] = lo
		for k in HATS[l.hat]:
			if HATS[l.hat][k] is Array and k != "hat_plume" and l.hat != "gat": l.dye[k] = h
	return l
## 한 번만 하고 돌아오는 동작 / 싸움 동작
const ONCE := ["jump", "leap", "duck", "slash1", "slash2", "slash3", "thrust", "aim", "fire", "pfire", "fish_cast", "plant", "pickup", "drink", "farm_harvest", "farm_seed", "farm_water", "give"]
const FIGHT := ["slash1", "slash2", "slash3", "thrust", "aim", "fire", "pfire", "duck"]
const MOVES := ["idle", "walk", "run", "jump", "leap", "duck", "dodge", "block", "hit", "down", "fish_cast", "fish_reel", "chop", "dig", "hammer", "saw", "row", "sweep", "rope", "cook", "plant", "pickup", "drink", "climb", "push"]
const TIES := {"sangtu": ["linen", Color(0.03, 0.03, 0.035)], "ming": ["satin", Color(0.10, 0.22, 0.20)], "ssang": ["satin", Color(0.45, 0.05, 0.06)], "chonmage": ["linen", Color(0.75, 0.73, 0.68)], "sohatsu": ["linen", Color(0.40, 0.06, 0.05)], "daenggi": ["satin", Color(0.42, 0.03, 0.05)], "jjok": ["satin", Color(0.55, 0.62, 0.56)], "suihatsu": ["linen", Color(0.80, 0.78, 0.72)]}
const CLOTH := {   # 옷 한 벌: 보이는 조각 = [옷감, 색, 무늬 크기]
	"voyager": {"doublet": ["linen", Color(0.13, 0.19, 0.30), 9.0], "jerkin": ["leather", Color(0.27, 0.14, 0.07), 0.6], "jerkin_skirt": ["leather", Color(0.27, 0.14, 0.07), 0.6], "jerkin_trim": ["leather", Color(0.12, 0.065, 0.035), 1.0], "buttons": "brass", "hose": ["linen", Color(0.15, 0.13, 0.11), 9.0], "belt": ["leather", Color(0.09, 0.05, 0.03), 1.0], "buckle": "brass", "pouch": ["leather", Color(0.22, 0.115, 0.055), 1.0]},
	"sailor": {"doublet": ["linen", Color(0.60, 0.55, 0.45), 9.0], "sash": ["linen", Color(0.40, 0.055, 0.04), 1.0], "wide": ["linen", Color(0.17, 0.20, 0.24), 9.0]},
	"merchant": {"doublet": ["satin", Color(0.32, 0.045, 0.05), 6.0], "coat": ["velvet", Color(0.055, 0.075, 0.065), 0.6], "coat_skirt": ["velvet", Color(0.055, 0.075, 0.065), 0.6], "coat_trim": ["velvet", Color(0.30, 0.19, 0.10), 1.6], "hose": ["linen", Color(0.075, 0.065, 0.06), 9.0], "belt": ["leather", Color(0.07, 0.04, 0.025), 1.0], "buckle": "brass", "pouch": ["leather", Color(0.18, 0.09, 0.045), 1.0]},
	"hunter": {"doublet": ["linen", Color(0.30, 0.27, 0.19), 9.0], "jerkin": ["leather", Color(0.10, 0.075, 0.05), 0.6], "jerkin_trim": ["leather", Color(0.24, 0.15, 0.08), 1.0], "hose": ["linen", Color(0.13, 0.145, 0.09), 9.0], "belt": ["leather", Color(0.15, 0.08, 0.04), 1.0], "buckle": "iron", "pouch": ["leather", Color(0.15, 0.08, 0.04), 1.0]},
	"caftan": {"doublet": ["linen", Color(0.62, 0.58, 0.49), 9.0], "caftan": ["brocade", Color(0.045, 0.21, 0.20), 0.45], "caftan_skirt": ["brocade", Color(0.045, 0.21, 0.20), 0.45], "caftan_trim": ["satin", Color(0.50, 0.33, 0.10), 1.0], "sash": ["satin", Color(0.48, 0.13, 0.05), 1.0], "wide": ["linen", Color(0.46, 0.40, 0.31), 9.0]},
	"pirate": {"pirate_shirt": ["linen", Color(0.48, 0.42, 0.32), 9.0], "sash": ["linen", Color(0.33, 0.045, 0.035), 1.0], "hose": ["linen", Color(0.11, 0.10, 0.095), 9.0]},
	# --- 나라별 일꾼·살림 옷
	"cooper": {"doublet": ["linen", Color(0.50, 0.45, 0.35), 9.0], "hose": ["linen", Color(0.12, 0.10, 0.08), 9.0], "apron_long": ["leather", Color(0.20, 0.11, 0.055), 0.8]},
	"dockhand": {"doublet": ["linen", Color(0.42, 0.36, 0.26), 9.0], "jerkin": ["wool", Color(0.12, 0.13, 0.15), 0.8], "hose": ["linen", Color(0.14, 0.12, 0.10), 9.0], "sash": ["linen", Color(0.30, 0.06, 0.04), 1.0]},
	"wife": {"doublet": ["linen", Color(0.26, 0.10, 0.08), 9.0], "gown_skirt": ["wool", Color(0.10, 0.14, 0.20), 1.2], "apron": ["linen", Color(0.62, 0.58, 0.49), 2.0]},
	"fishwife": {"doublet": ["linen", Color(0.46, 0.41, 0.32), 9.0], "gown_skirt": ["wool", Color(0.22, 0.12, 0.07), 1.2], "shawl": ["wool", Color(0.24, 0.05, 0.04), 1.0], "shawl_trim": ["wool", Color(0.40, 0.30, 0.16), 1.0], "apron": ["linen", Color(0.34, 0.32, 0.27), 2.0]},
	"farmer": {"doublet": ["wool", Color(0.24, 0.20, 0.13), 7.0], "tunic_skirt": ["wool", Color(0.24, 0.20, 0.13), 2.6], "hose": ["linen", Color(0.11, 0.09, 0.07), 9.0], "belt": ["leather", Color(0.09, 0.05, 0.03), 1.0], "buckle": "iron"},
	"lungi": {"doublet": ["linen", Color(0.60, 0.55, 0.44), 9.0], "lungi_skirt": ["linen", Color(0.40, 0.12, 0.05), 1.6], "sash": ["linen", Color(0.50, 0.33, 0.10), 1.0]},
	"kurta": {"doublet": ["linen", Color(0.58, 0.54, 0.44), 9.0], "tunic_skirt": ["linen", Color(0.58, 0.54, 0.44), 1.6], "wide": ["linen", Color(0.40, 0.36, 0.28), 9.0], "sash": ["linen", Color(0.36, 0.08, 0.05), 1.0]},
	"sari": {"doublet": ["satin", Color(0.40, 0.07, 0.10), 6.0], "gown_skirt": ["satin", Color(0.44, 0.17, 0.04), 1.6], "shawl": ["satin", Color(0.50, 0.24, 0.05), 1.0], "shawl_trim": ["satin", Color(0.58, 0.42, 0.12), 1.0]},
	# --- 동아시아 활동복: 깃 없음 · 팔에 감은 소매 · 네 폭 자락 · 등 뒤로 날리는 띠
	"joseon": {"jo_top": ["art:joseon", Color(0.62, 0.62, 0.62), 1.0], "jo_sleeve_skirt": ["art:joseon", Color(0.62, 0.62, 0.62), 1.0], "jo_belt": ["art:joseon", Color(0.80, 0.80, 0.80), 1.0], "jo_low_skirt": ["art:joseon", Color(0.80, 0.80, 0.80), 1.0], "jo_low2_skirt": ["art:joseon", Color(0.80, 0.80, 0.80), 1.0], "jo_low3_skirt": ["art:joseon", Color(0.80, 0.80, 0.80), 1.0], "jo_ties_skirt": ["tie:joseon", Color(0.80, 0.80, 0.80), 1.0], "jo_knot": ["tie:joseon", Color(0.80, 0.80, 0.80), 1.0], "balloon": ["linen", Color(0.42, 0.36, 0.28), 9.0], "leg_wrap": ["linen", Color(0.075, 0.08, 0.10), 2.0]},
	"ming": {"mi_top": ["art:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_sleeve_skirt": ["art:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_belt": ["art:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_low_skirt": ["art:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_low2_skirt": ["art:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_ties_skirt": ["tie:ming", Color(0.80, 0.80, 0.80), 1.0], "mi_knot": ["tie:ming", Color(0.80, 0.80, 0.80), 1.0], "balloon": ["linen", Color(0.050, 0.046, 0.045), 9.0], "leg_wrap": ["linen", Color(0.060, 0.056, 0.052), 2.0]},
	"edo": {"ed_top": ["art:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_sleeve_skirt": ["art:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_belt": ["art:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_low_skirt": ["art:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_low2_skirt": ["art:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_ties_skirt": ["tie:edo", Color(0.80, 0.80, 0.80), 1.0], "ed_knot": ["tie:edo", Color(0.80, 0.80, 0.80), 1.0], "balloon": ["linen", Color(0.060, 0.058, 0.056), 9.0], "leg_wrap": ["linen", Color(0.060, 0.054, 0.048), 2.0]},
	"joseon_work": {"jeo_long": ["linen", Color(0.5, 0.48, 0.41), 9.0], "sl_bound_skirt": ["linen", Color(0.5, 0.48, 0.41), 2.4], "neck_edge": ["linen", Color(0.34, 0.32, 0.26), 1.4], "wrap_line": ["linen", Color(0.34, 0.32, 0.26), 1.4], "jarak_s_skirt": ["linen", Color(0.5, 0.48, 0.41), 2.4], "jarak_s_edge_skirt": ["linen", Color(0.34, 0.32, 0.26), 1.4], "wide_belt": ["linen", Color(0.26, 0.24, 0.19), 1.2], "tail_knot": ["linen", Color(0.26, 0.24, 0.19), 1.0], "tail_skirt": ["linen", Color(0.26, 0.24, 0.19), 1.0], "arm_wrap": ["linen", Color(0.34, 0.32, 0.26), 1.6], "arm_cord": ["leather", Color(0.1, 0.06, 0.035), 1.0], "wide": ["linen", Color(0.42, 0.4, 0.33), 9.0], "leg_wrap": ["linen", Color(0.34, 0.32, 0.26), 2.0]},
	"edo_work": {"jeo_long": ["linen", Color(0.05, 0.08, 0.17), 9.0], "sl_bound_skirt": ["linen", Color(0.05, 0.08, 0.17), 2.4], "neck_edge": ["linen", Color(0.48, 0.47, 0.42), 1.4], "wrap_line": ["linen", Color(0.48, 0.47, 0.42), 1.4], "jarak_s_skirt": ["linen", Color(0.05, 0.08, 0.17), 2.4], "jarak_s_edge_skirt": ["linen", Color(0.48, 0.47, 0.42), 1.4], "wide_belt": ["linen", Color(0.42, 0.39, 0.31), 1.2], "tail_knot": ["linen", Color(0.42, 0.39, 0.31), 1.0], "tail_skirt": ["linen", Color(0.42, 0.39, 0.31), 1.0], "arm_wrap": ["linen", Color(0.3, 0.29, 0.25), 1.6], "arm_cord": ["leather", Color(0.1, 0.06, 0.035), 1.0], "wide": ["linen", Color(0.1, 0.11, 0.15), 9.0], "leg_wrap": ["linen", Color(0.3, 0.29, 0.25), 2.0]},
	"ming_work": {"jeo_long": ["linen", Color(0.14, 0.19, 0.24), 9.0], "sl_bound_skirt": ["linen", Color(0.14, 0.19, 0.24), 2.4], "neck_edge": ["linen", Color(0.08, 0.1, 0.13), 1.4], "wrap_line": ["linen", Color(0.08, 0.1, 0.13), 1.4], "knots": ["satin", Color(0.08, 0.1, 0.13), 1.0], "jarak_s_skirt": ["linen", Color(0.14, 0.19, 0.24), 2.4], "jarak_s_edge_skirt": ["linen", Color(0.08, 0.1, 0.13), 1.4], "wide_belt": ["linen", Color(0.32, 0.25, 0.15), 1.2], "tail_knot": ["linen", Color(0.32, 0.25, 0.15), 1.0], "tail_skirt": ["linen", Color(0.32, 0.25, 0.15), 1.0], "arm_wrap": ["linen", Color(0.34, 0.3, 0.23), 1.6], "arm_cord": ["leather", Color(0.1, 0.06, 0.035), 1.0], "wide": ["linen", Color(0.15, 0.17, 0.19), 9.0], "leg_wrap": ["linen", Color(0.34, 0.3, 0.23), 2.0]},
	"soldier": {"gambeson": ["linen", Color(0.33, 0.24, 0.14), 7.0], "hose": ["linen", Color(0.15, 0.08, 0.07), 9.0], "belt": ["leather", Color(0.10, 0.055, 0.03), 1.0], "buckle": "iron", "pouch": ["leather", Color(0.14, 0.075, 0.04), 1.0]}}
const HATS := {"": {}, "beret": {"hat_beret": ["velvet", Color(0.10, 0.03, 0.04), 1.0], "hat_plume": ["satin", Color(0.72, 0.68, 0.58), 1.0], "hat_pin": "gold"}, "knit": {"hat_knit": ["knit", Color(0.30, 0.065, 0.05), 0.35]}, "wide": {"hat_wide": ["leather", Color(0.13, 0.095, 0.065), 0.6], "hat_band": ["leather", Color(0.30, 0.17, 0.08), 1.0], "hat_buckle": "brass", "hat_edge": ["leather", Color(0.26, 0.16, 0.08), 1.0]}, "bandana": {"hat_bandana": ["linen", Color(0.34, 0.05, 0.045), 1.0]}, "gat": {"hat_gat": ["mesh", Color(0.016, 0.015, 0.016), 0.5], "gat_beads": ["satin", Color(0.10, 0.04, 0.015), 1.0], "gat_band": ["satin", Color(0.02, 0.02, 0.022), 1.0], "gat_string": ["satin", Color(0.05, 0.05, 0.06), 1.0]}, "square": {"hat_square": ["linen", Color(0.03, 0.032, 0.045), 2.0]}, "cone": {"hat_cone": ["linen", Color(0.46, 0.34, 0.16), 2.5]}, "pyrae": {"hat_pyrae": ["linen", Color(0.40, 0.30, 0.15), 2.5]}, "cap": {"hat_cap": ["wool", Color(0.50, 0.46, 0.38), 0.7]}, "barret": {"hat_barret": ["knit", Color(0.36, 0.035, 0.03), 0.35]}, "hachi": {"hat_hachi": ["linen", Color(0.66, 0.63, 0.57), 1.0]}, "coif": {"hat_coif": ["linen", Color(0.66, 0.63, 0.56), 2.0]}, "veil": {"hat_veil": ["linen", Color(0.40, 0.33, 0.22), 2.0]}, "turban": {"hat_turban": ["linen", Color(0.66, 0.63, 0.55), 1.0], "hat_gem": "gold"}}
const OLD_OUTFIT := {"jeogori": "joseon", "minbok": "joseon_work", "chima": "joseon", "joseon_f": "joseon", "ming_f": "ming", "edo_f": "edo", "dopo": "joseon", "happi": "edo_work", "kosode": "edo", "hakama": "edo", "porter": "ming_work", "hanfu": "ming", "mamian": "ming"}   # 갈아 치운 옛 옷 → 새 활동복
const LOOSE := ["lungi", "kurta", "sari", "wife", "fishwife"]
const BEARDS := ["", "thin", "mous", "curl", "goat", "vandyke", "short", "full", "curtain", "long", "wisp", "sage"]
## 신발: 맨발에 신는 것들. 짚신·가죽끈신·나막신·맨발
const SHOES := {"sandal": {"sandal_sole": ["leather", Color(0.17, 0.09, 0.045), 1.0], "sandal_strap": ["leather", Color(0.20, 0.10, 0.05), 1.0]}, "straw": {"sandal_sole": ["linen", Color(0.44, 0.33, 0.16), 3.0], "sandal_strap": ["linen", Color(0.38, 0.28, 0.13), 3.0]}, "clogs": {"clogs": ["linen", Color(0.42, 0.28, 0.13), 0.7]}, "geta": {"geta_wood": ["linen", Color(0.40, 0.25, 0.12), 0.7], "geta_strap": ["satin", Color(0.20, 0.03, 0.04), 1.0]}, "bare": {}}
const ACC := {"collar": ["linen", Color(0.74, 0.72, 0.67), 2.0], "cross": "gold", "manggeon": ["linen", Color(0.028, 0.026, 0.028), 3.0], "earring": "gold", "necklace": "gold", "eyepatch": ["leather", Color(0.035, 0.028, 0.024), 1.0]}
const METAL := {"brass": [Color(0.62, 0.43, 0.17), 0.36], "gold": [Color(0.90, 0.62, 0.22), 0.24], "iron": [Color(0.34, 0.34, 0.35), 0.48]}
## 무기(id = 원본 Weapons.luau): [오른손, 왼손, 허리, 드는 자세, 나오는 해]. 총은 시대가 와야 고를 수 있다
const ARMS := {"": ["", "", "", "", 0],
	"rapier": ["rapier", "", "dagger", "blade", 0], "cutlass": ["cutlass", "", "dagger", "blade", 0], "hwando": ["hwando", "", "", "blade", 0], "katana": ["katana", "", "", "blade", 0], "dao": ["dao", "", "", "blade", 0], "shamshir": ["shamshir", "", "dagger", "blade", 0], "talwar": ["talwar", "", "dagger", "blade", 0], "dagger": ["dagger", "", "", "blade", 0],
	"axe": ["axe", "shield", "", "shield", 0], "doubleaxe": ["doubleaxe", "", "dagger", "blade", 0], "mace": ["mace", "shield", "", "shield", 0], "warhammer": ["warhammer", "", "dagger", "blade", 0], "spear": ["spear", "", "", "pole", 0],
	"crossbow": ["crossbow", "", "dagger", "bow", 0], "english_longbow": ["", "english_longbow", "dagger", "arch", 0], "ottoman_composite": ["", "ottoman_composite", "", "arch", 0], "chinese_recurve": ["", "chinese_recurve", "", "arch", 0], "korean_gakgung": ["", "korean_gakgung", "", "arch", 0], "japanese_yumi": ["", "japanese_yumi", "", "arch", 0],
	"matchlock_musket": ["matchlock_musket", "", "dagger", "bow", 0], "wheellock_pistol": ["wheellock_pistol", "", "dagger", "blade", 0], "tanegashima": ["tanegashima", "", "", "bow", 1543], "ottoman_kubur": ["ottoman_kubur", "", "dagger", "blade", 1650], "flintlock_musket": ["flintlock_musket", "", "dagger", "bow", 1680], "flintlock_pistol": ["flintlock_pistol", "", "dagger", "blade", 1680],
	"staff": ["staff", "", "dagger", "pole", 0], "astrolabe": ["astrolabe", "", "dagger", "sight", 0]}
const ARM_GROUPS := {"blade": ["rapier", "cutlass", "hwando", "katana", "dao", "shamshir", "talwar", "dagger"], "heavy": ["axe", "doubleaxe", "mace", "warhammer", "spear"], "bow": ["crossbow", "english_longbow", "ottoman_composite", "chinese_recurve", "korean_gakgung", "japanese_yumi"], "gun": ["matchlock_musket", "wheellock_pistol", "tanegashima", "ottoman_kubur", "flintlock_musket", "flintlock_pistol"], "tool": ["staff", "astrolabe"]}
## 나라별 칼·활은 원본 Weapons.forCompanion 규칙
const NATION_SWORD := {"japan": "katana", "korea": "hwando", "china": "dao", "ottoman": "shamshir", "malabar": "talwar"}
const NATION_BOW := {"japan": "japanese_yumi", "korea": "korean_gakgung", "china": "chinese_recurve", "ottoman": "ottoman_composite", "england": "english_longbow"}
const JOBS := ["admiral", "hunter", "explorer", "merchant", "navigator", "gunner", "guard"]
static func job_arms(job: String, nid: String) -> String:
	match job:
		"admiral": return NATION_SWORD.get(nid, "rapier")
		"hunter": return "axe"
		"explorer": return NATION_BOW.get(nid, "crossbow")
		"merchant": return "staff"
		"navigator": return "astrolabe"
		"gunner": return "matchlock_musket"
	return "spear"
const SLIDE := {"spear": -0.25, "staff": -0.31}   # 자루를 쥐는 높이
const DEFAULT := {"sex": "m", "type": "med", "shape": "oval", "skin": 2, "hair": "short02", "hair_col": "dark", "eye": "brown", "beard": "", "age": 0.0, "build": 0.0, "strong": 0.0, "height": 1.0, "frame": 1.0, "face": 0, "brows": 0, "nation": "", "morph": {}, "shoes": "boots_tall", "outfit": "voyager", "hat": "", "acc": [], "arms": "", "dye": {}}
static var _res := {}
var look := {}
var parts := {}
var skel: Skeleton3D
var anim: AnimationPlayer
var gait := {}               # 이름 → 원본 이동 속도(m/s): 발이 미끄러지지 않게 재생 속도를 맞춘다
var _state := ""
var combat_motion := false   # 전투에서만 보행 전환의 짧은 흔들림을 막는다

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
		anim.get_animation(a).loop_mode = Animation.LOOP_NONE if is_act(a) else Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n):
		if _state == "down" or _state.begins_with("die_"): return
		if _state == "knock_down":
			play("get_up", 0.0)
			return
		if FAMILY.has(look.arms) and _state != "idle" and is_act(_state): guard()
		else: play("idle", 0.35))
	var gf := FileAccess.open(DIR + "gait.json", FileAccess.READ)
	gait = JSON.parse_string(gf.get_as_text())[look.sex]
	process_priority = 20   # 움직임이 정해진 뒤에 자락·궤적을 계산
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
	if kind.begins_with("art:") or kind.begins_with("tie:"):   # 원화의 천을 그대로 입힌 옷(tools/people/artwear.py)
		var a := "art_%s_%s" % [kind.substr(4), look.sex]
		m.set_shader_parameter("tex", tex(a + ("_tie.webp" if kind.begins_with("tie:") else ".webp")))
		m.set_shader_parameter("nor", tex("flat_n.webp" if kind.begins_with("tie:") else a + "_n.webp"))
		m.set_shader_parameter("art", 1.0)
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("uvs", 1.0)
		m.set_shader_parameter("flex", 0.75 if n.ends_with("_skirt") else 0.0)
		m.set_shader_parameter("reach", (1.6 if n.contains("_ties") else 3.3) if n.ends_with("_skirt") and not n.contains("_sleeve") else 99.0)
		m.set_shader_parameter("wear", _worn() * 0.25)
		return m
	m.set_shader_parameter("tex", tex("fab_%s_dif.jpg" % kind))
	m.set_shader_parameter("nor", tex("fab_%s_nor.jpg" % kind))
	m.set_shader_parameter("rou", tex("fab_%s_rou.jpg" % kind))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("uvs", scale_)
	m.set_shader_parameter("flex", FLEX[kind])
	m.set_shader_parameter("reach", {"jerkin_skirt": 1.35, "coat_skirt": 2.4, "caftan_skirt": 3.0, "gown_skirt": 4.2, "lungi_skirt": 4.0, "tunic_skirt": 2.2, "sl_hanbok_skirt": 0.95, "sl_hanbok_cuff_skirt": 0.95, "sl_work_skirt": 0.8, "sl_work_cuff_skirt": 0.8, "sl_dopo_skirt": 1.5, "sl_dopo_cuff_skirt": 1.5, "sl_kimono_skirt": 1.7, "sl_kimono_cuff_skirt": 1.7, "sl_happi_skirt": 1.0, "sl_happi_cuff_skirt": 1.0, "chima_skirt": 5.6, "chima_band_skirt": 5.6, "dopo_skirt": 3.4, "kimono_skirt": 6.0, "hakama_skirt": 5.0, "peplum_skirt": 1.4, "sl_bound_skirt": 0.9, "jarak_skirt": 3.3, "jarak_edge_skirt": 3.3, "jarak_s_skirt": 2.6, "jarak_s_edge_skirt": 2.6, "tail_skirt": 2.6, "goreum_skirt": 1.7, "goreumx_skirt": 1.5, "sash_skirt": 2.0}.get(n, 2.0))
	m.set_shader_parameter("rim", 0.3 if kind == "velvet" else 0.0)
	m.set_shader_parameter("wear", _worn())
	return m

## 옷 상태: 뱃일꾼·사냥꾼은 낡고 흙 묻은 옷, 상인·예복은 덜하다. look.wear 가 있으면 그것을 쓴다
const WEAR := {"sailor": 0.95, "pirate": 1.0, "soldier": 0.75, "hunter": 0.90, "voyager": 0.75, "caftan": 0.42, "merchant": 0.35, "cooper": 1.0, "dockhand": 1.0, "farmer": 0.9, "fishwife": 0.9, "wife": 0.55, "lungi": 0.8, "kurta": 0.6, "sari": 0.4, "joseon": 0.55, "ming": 0.4, "edo": 0.6, "joseon_work": 0.9, "edo_work": 0.9, "ming_work": 0.95}
func _worn() -> float:
	return clampf(float(look.get("wear", WEAR.get(look.outfit, 0.6))), 0.0, 1.0)

## Exact skin/UV of the existing Godot male wardrobe parts; the dye remains authoritative.
## Same mesh, material kind and bones. Original roughness sampler packs only the
## two real upper-arm elbow masks (G/B) for refined satin/linen upper garments.
const ACTIVE_GARMENT_BAKES := {
	"jerkin:leather": ["bake_jerkin_m_", Vector4(-0.0579400063, -7.0774002075, 0.1232759953, 0.1241372600)],
	"jerkin_skirt:leather": ["bake_jerkin_skirt_m_", Vector4(-0.1659180820, -0.8535983562, 0.1435016990, 0.5266461968)],
	"coat:velvet": ["bake_coat_m_", Vector4(-0.0808999985, -7.0774002075, 0.1229196042, 0.1241372600)],
	"coat_skirt:velvet": ["bake_coat_skirt_m_", Vector4(-0.1893840879, -2.0553846359, 0.1257208288, 0.3194983900)],
	"doublet:satin": ["bake_doublet_m_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588)],
	"doublet_in:satin": ["bake_doublet_in_m_", Vector4(0.0270975009, 0.5246574879, 1.0580835342, 2.1758763790)],
	"caftan:brocade": ["bake_caftan_m_", Vector4(-0.0808999985, -7.0774002075, 0.1229196042, 0.1241372600)],
	"caftan_skirt:brocade": ["bake_caftan_skirt_m_", Vector4(-0.1921746433, -2.5434067249, 0.1238952428, 0.2754949033)],
	"doublet:linen": ["bake_doublet_m_linen_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588)],
	"doublet_in:linen": ["bake_doublet_in_m_linen_", Vector4(0.0270975009, 0.5246574879, 1.0580835342, 2.1758763790)],
	"caftan:brocade:plain": ["bake_caftan_m_plain_", Vector4(-0.0808999985, -7.0774002075, 0.1229196042, 0.1241372600)],
	"caftan_skirt:brocade:plain": ["bake_caftan_skirt_m_plain_", Vector4(-0.1921746433, -2.5434067249, 0.1238952428, 0.2754949033)],
	"shirt:linen": ["bake_shirt_m_linen_", Vector4(-0.0202600006, -0.0172350202, 0.9734066129, 0.9664917588)],
	"wide:linen": ["bake_wide_m_linen_", Vector4(-0.0247900020, 0.3482075036, 0.9527620673, 1.4981611967)],
}
## Female geometry has the same rig names but distinct mesh/UV/anatomical
## measurements. Its own maps are never borrowed from the male wardrobe.
const ACTIVE_GARMENT_BAKES_F := {
	"jerkin:leather": ["bake_jerkin_f_", Vector4(-0.0579400063, -7.0372200012, 0.1232759953, 0.1247747913)],
	"jerkin_skirt:leather": ["bake_jerkin_skirt_f_", Vector4(-0.1623675525, -0.7354998589, 0.1466396749, 0.5624837875)],
	"coat:velvet": ["bake_coat_f_", Vector4(-0.0808999985, -7.0774002075, 0.1229196042, 0.1241372600)],
	"coat_skirt:velvet": ["bake_coat_skirt_f_", Vector4(-0.1825573891, -1.8190796375, 0.1304221451, 0.3462798595)],
	"doublet:satin": ["bake_doublet_f_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588)],
	"doublet_in:satin": ["bake_doublet_in_f_", Vector4(0.0270975009, 0.5560474992, 1.0580835342, 2.3451886177)],
	"caftan:brocade": ["bake_caftan_f_", Vector4(-0.0808999985, -7.0536198616, 0.1229196042, 0.1245137826)],
	"caftan_skirt:brocade": ["bake_caftan_skirt_f_", Vector4(-0.1824024469, -2.3083503246, 0.1305329204, 0.2950686812)],
	"doublet:linen": ["bake_doublet_f_linen_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588)],
	"doublet_in:linen": ["bake_doublet_in_f_linen_", Vector4(0.0270975009, 0.5560474992, 1.0580835342, 2.3451886177)],
	"caftan:brocade:plain": ["bake_caftan_f_plain_", Vector4(-0.0808999985, -7.0536198616, 0.1229196042, 0.1245137826)],
	"caftan_skirt:brocade:plain": ["bake_caftan_skirt_f_plain_", Vector4(-0.1824024469, -2.3083503246, 0.1305329204, 0.2950686812)],
	"shirt:linen": ["bake_shirt_f_linen_", Vector4(-0.0202600006, -0.0172350202, 0.9734066129, 0.9664917588)],
	"wide:linen": ["bake_wide_f_linen_", Vector4(-0.0247900020, 0.3482075036, 0.9527620673, 1.4981611967)],
}
var _fold_materials: Array[ShaderMaterial] = []
var _fold_bones: Array[int] = []
var _fold_tension := Vector2.ZERO
var _fold_elapsed := 0.0

const CONCEPT_BAKE_TEXTURES := {
	"dockhand_shirt": ["m", "bake_shirt_m_linen_", Vector4(-0.0202600006, -0.0172350202, 0.9734066129, 0.9664917588), true],
	"dockhand_vest": ["m", "bake_jerkin_m_", Vector4(-0.0579400063, -7.0774002075, 0.1232759953, 0.1241372600), false],
	"dockhand_hem_skirt": ["m", "bake_jerkin_skirt_m_", Vector4(-0.1659180820, -0.8535983562, 0.1435016990, 0.5266461968), false],
	"dockhand_trousers": ["m", "bake_wide_m_linen_", Vector4(-0.0247900020, 0.3482075036, 0.9527620673, 1.4981611967), false],
	"merchant_jacket": ["m", "bake_doublet_m_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588), true],
	"merchant_peplum_skirt": ["m", "bake_coat_skirt_m_", Vector4(-0.1893840879, -2.0553846359, 0.1257208288, 0.3194983900), false],
	"voyager_blouse": ["f", "bake_doublet_f_linen_", Vector4(-0.0202600006, -0.0172349997, 0.9734066129, 0.9664917588), true],
	"voyager_jacket": ["f", "bake_jerkin_f_", Vector4(-0.0579400063, -7.0372200012, 0.1232759953, 0.1247747913), false],
	"voyager_panel_skirt": ["f", "bake_jerkin_skirt_f_", Vector4(-0.1623675525, -0.7354998589, 0.1466396749, 0.5624837875), false],
}

func _active_garment_bake(n: String, kind: String, fm: ShaderMaterial) -> void:
	if look.sex not in ["m", "f"]: return
	var concept: Array = CONCEPT_BAKE_TEXTURES.get(n, [])
	if not concept.is_empty() and look.sex == concept[0]:
		var base: String = concept[1]
		var d := tex("bake_" + n + "_" + str(look.sex) + "_dif.jpg")
		var no := tex("bake_" + n + "_" + str(look.sex) + "_nor.jpg")
		if no == null: no = tex(base + "nor.jpg")
		var r := tex(base + "rou.jpg")
		if d == null or no == null or r == null: return
		fm.set_shader_parameter("tex", d)
		fm.set_shader_parameter("nor", no)
		fm.set_shader_parameter("rou", r)
		fm.set_shader_parameter("bake_uv", concept[2])
		fm.set_shader_parameter("wear", _worn() * 0.65)
		if n.ends_with("_skirt"):
			fm.set_shader_parameter("flex", 0.35 if look.sex == "m" else 0.42)
			fm.set_shader_parameter("reach", 2.4 if look.sex == "m" else 1.5)
		else:
			fm.set_shader_parameter("own_k", 0.0)
			fm.set_shader_parameter("gain", 0.96)
			if concept[3]:
				fm.set_shader_parameter("fold_k", 1.0)
				fm.set_shader_parameter("fold_tension", _fold_tension)
				_fold_materials.append(fm)
		return
	var bakes: Dictionary = ACTIVE_GARMENT_BAKES_F if look.sex == "f" else ACTIVE_GARMENT_BAKES
	var key := "%s:%s" % [n, kind]
	if kind == "brocade" and n in ["caftan", "caftan_skirt"] and str(look.get("nation", "")) != "ottoman": key += ":plain"
	if not bakes.has(key): return
	var entry: Array = bakes[key]
	var prefix: String = entry[0]
	var d := tex(prefix + "dif.jpg")
	var no := tex(prefix + "nor.jpg")
	var r := tex(prefix + "rou.jpg")
	if d == null or no == null or r == null: return
	fm.set_shader_parameter("tex", d)
	fm.set_shader_parameter("nor", no)
	fm.set_shader_parameter("rou", r)
	fm.set_shader_parameter("bake_uv", entry[1])
	if kind == "brocade":
		fm.set_shader_parameter("brocade_k", 0.0 if key.ends_with(":plain") else 1.0)
	if not n.ends_with("_skirt"):
		fm.set_shader_parameter("own_k", 0.0)
		if n in ["doublet", "doublet_in", "shirt"] and kind in ["satin", "linen"]:
			fm.set_shader_parameter("fold_k", 1.0)
			fm.set_shader_parameter("fold_tension", _fold_tension)
			_fold_materials.append(fm)

## Compression wrinkles track the actual elbow angle, sampled only on the
## currently visible baked upper garments; no bones, motion or vertex changes.
func _tick_baked_folds(d: float) -> void:
	if _fold_materials.is_empty() or skel == null or not is_visible_in_tree(): return
	_fold_elapsed += d
	if _fold_elapsed < (0.18 if lite else 0.12): return
	var elapsed := _fold_elapsed
	_fold_elapsed = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam != null and global_position.distance_squared_to(cam.global_position) > 100.0: return # nearby fabric only
	if _fold_bones.is_empty():
		for n in ["upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]:
			var id := skel.find_bone(n)
			if id < 0:
				_fold_bones.clear()
				return
			_fold_bones.append(id)
	var tension := Vector2.ZERO
	for side in 2:
		var start := side * 3
		var shoulder := skel.get_bone_global_pose(_fold_bones[start]).origin
		var elbow := skel.get_bone_global_pose(_fold_bones[start + 1]).origin
		var hand := skel.get_bone_global_pose(_fold_bones[start + 2]).origin
		var v1 := shoulder - elbow
		var v2 := hand - elbow
		if v1.length_squared() > 0.000001 and v2.length_squared() > 0.000001:
			tension[side] = smoothstep(0.08, 0.65, clampf(1.0 - v1.angle_to(v2) / PI, 0.0, 1.0))
	var eased := _fold_tension.lerp(tension, 1.0 - exp(-elapsed * 9.0))
	if eased.distance_to(_fold_tension) < 0.008: return
	_fold_tension = eased
	for mat in _fold_materials:
		mat.set_shader_parameter("fold_tension", _fold_tension)

func _cloth_mat(kind: String, c: Color, scale_: float) -> Material:
	if kind == "mesh": return fabric(kind, c, scale_)
	var m := _shader("cloth")
	m.set_shader_parameter("tex", tex("fab_%s_dif.jpg" % ("linen" if kind == "wool" else kind)))
	m.set_shader_parameter("nor", tex("fab_%s_nor.jpg" % kind))
	m.set_shader_parameter("rou", tex("fab_%s_rou.jpg" % kind))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("uvs", scale_)
	m.set_shader_parameter("rim", 0.3 if kind in ["velvet", "wool"] else 0.0)
	m.set_shader_parameter("wear", _worn())
	return m

static func metal(k: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = METAL[k][0]
	m.metallic = 0.85
	m.roughness = METAL[k][1]
	return m

static func fabric(kind: String, c: Color, scale_ := 5.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if kind == "mesh":   # 말총으로 엮어 비치는 갓
		m.albedo_texture = tex("fab_mesh.png")
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.roughness = 0.5
		m.uv1_scale = Vector3(scale_, scale_, 1)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m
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


## 문화별 얼굴본: 한 갈래 안에서도 사람마다 다르다. 출발점일 뿐이라 막대로 더 다듬을 수 있다.
const FACES := {
	"med": [
		{"shape": "oval", "brows": 0, "m": {"nose_bridge": 0.25, "eye_deep": 0.25, "jaw_line": 0.20}},
		{"shape": "long", "brows": 1, "m": {"nose_long": 0.45, "nose_tip": -0.60, "cheek_full": -0.60, "eye_bag": 0.50, "lips": -0.30}},
		{"shape": "round", "brows": 2, "m": {"nose_wide": 0.50, "nostril": 0.50, "cheek_full": 0.80, "ear": 0.60, "mouth_corner": 0.50}},
		{"shape": "square", "brows": 3, "m": {"brow": -0.50, "eye_deep": 0.70, "jaw_line": 0.80, "nose_root": 0.60, "mouth_wide": 0.40}},
		{"shape": "heart", "brows": 1, "m": {"eye_size": 0.50, "nose_long": -0.40, "nose_bridge": -0.60, "nose_tip": 0.50, "lips": 0.50}},
		{"shape": "long", "brows": 0, "m": {"forehead": 0.80, "eye_gap": -0.50, "nose_bridge": 0.50, "jaw": -0.50, "chin": -0.60, "ear": 0.80}}],
	"north": [
		{"shape": "oval", "brows": 0, "m": {"eye_deep": 0.30, "nose_tip": 0.25}},
		{"shape": "square", "brows": 2, "m": {"jaw_line": 0.90, "chin": 0.50, "brow": -0.60, "eye_deep": 0.80, "nose_wide": 0.50}},
		{"shape": "round", "brows": 1, "m": {"cheek_full": 0.90, "nose_tip": 0.80, "nose_long": -0.50, "eye_size": 0.30, "mouth_corner": 0.40}},
		{"shape": "long", "brows": 3, "m": {"forehead": 0.60, "cheek_full": -0.70, "nose_long": 0.60, "nose_root": -0.50, "mouth_wide": -0.40}},
		{"shape": "heart", "brows": 1, "m": {"cheek": 0.60, "eye_tilt": 0.50, "eye_gap": 0.40, "nose_bridge": -0.50, "lips": 0.40}},
		{"shape": "square", "brows": 0, "m": {"face_long": 0.40, "nose_bridge": 0.70, "eye_bag": 0.70, "mouth_corner": -0.60, "ear": 0.70}}],
	"west_asia": [
		{"shape": "oval", "brows": 2, "m": {"eye_deep": 0.35, "eye_open": 0.30}},
		{"shape": "long", "brows": 3, "m": {"nose_bridge": 0.45, "nose_tip": -0.70, "cheek_full": -0.50, "eye_bag": 0.50}},
		{"shape": "square", "brows": 0, "m": {"jaw_line": 0.70, "brow": -0.50, "nose_wide": 0.40, "nose_bridge": -0.50, "lips": 0.30}},
		{"shape": "round", "brows": 1, "m": {"cheek_full": 0.80, "nose_long": -0.50, "nose_bridge": -0.70, "eye_size": 0.35, "chin": -0.40}},
		{"shape": "heart", "brows": 3, "m": {"eye_tilt": 0.40, "forehead": 0.50, "nose_root": -0.50, "nose_wide": -0.50, "lips": 0.40}},
		{"shape": "long", "brows": 2, "m": {"eye_gap": 0.40, "eye_lid": 0.70, "nose_long": -0.30, "mouth_wide": 0.50, "ear": 0.60}}],
	"south_asia": [
		{"shape": "oval", "brows": 0, "m": {"eye_open": 0.30, "lips": 0.15}},
		{"shape": "round", "brows": 2, "m": {"cheek_full": 0.80, "nostril": 0.50, "nose_wide": 0.35, "chin": -0.40}},
		{"shape": "long", "brows": 1, "m": {"nose_bridge": 0.50, "nose_long": 0.40, "cheek": 0.50, "cheek_full": -0.60, "eye_deep": 0.50}},
		{"shape": "square", "brows": 3, "m": {"jaw_line": 0.60, "nose_root": 0.50, "eye_bag": 0.60, "mouth_wide": 0.50}},
		{"shape": "heart", "brows": 1, "m": {"eye_size": 0.35, "eye_tilt": 0.40, "nose_wide": -0.50, "lips": 0.50}},
		{"shape": "oval", "brows": 3, "m": {"forehead": 0.70, "eye_lid": 0.60, "nose_tip": -0.50, "mouth_corner": -0.40, "ear": 0.70}}],
	"east_asia": [
		{"shape": "oval", "brows": 0, "m": {"eye_fold": 0.40, "nose_bridge": 0.35, "nose_long": 0.35, "cheek_full": 0.15}},
		{"shape": "square", "brows": 2, "m": {"eye_fold": 0.70, "eye_lid": 0.50, "cheek": 0.60, "jaw_line": 0.60, "nose_long": 0.30, "eye_open": -0.30}},
		{"shape": "long", "brows": 1, "m": {"eye_fold": 0.30, "eye_tilt": 0.50, "nose_bridge": 0.70, "nose_long": 0.60, "cheek_full": -0.50, "lips": -0.30}},
		{"shape": "round", "brows": 3, "m": {"eye_fold": 0.60, "cheek_full": 0.80, "nose_tip": 0.40, "nostril": 0.30, "eye_gap": 0.30, "mouth_corner": 0.50}},
		{"shape": "heart", "brows": 1, "m": {"eye_size": 0.35, "eye_lid": -0.60, "eye_open": 0.40, "nose_wide": -0.40, "nose_long": 0.30, "lips": 0.30}},
		{"shape": "long", "brows": 2, "m": {"forehead": 0.60, "brow": -0.40, "eye_deep": 0.50, "eye_bag": 0.60, "cheek": 0.50, "nose_root": 0.40, "mouth_wide": 0.40, "ear": 0.50}},
		{"shape": "square", "brows": 0, "m": {"eye_fold": 0.80, "eye_open": -0.50, "eye_tilt": 0.60, "brow_angle": 0.60, "chin": 0.40, "nose_bridge": 0.40, "mouth_corner": -0.40}},
		{"shape": "oval", "brows": 3, "m": {"eye_lid": 0.80, "eye_tilt": -0.50, "cheek_full": 0.40, "nose_wide": 0.40, "jaw": -0.40, "chin": -0.40, "lips": 0.40}}],
	"se_asia": [
		{"shape": "oval", "brows": 0, "m": {"eye_fold": 0.20, "eye_open": 0.30}},
		{"shape": "square", "brows": 2, "m": {"cheek": 0.60, "jaw_line": 0.50, "nostril": 0.50, "eye_deep": 0.40}},
		{"shape": "round", "brows": 1, "m": {"cheek_full": 0.70, "nose_tip": 0.40, "eye_gap": 0.40, "mouth_corner": 0.50}},
		{"shape": "long", "brows": 3, "m": {"nose_bridge": 0.60, "nose_long": 0.50, "nose_wide": -0.40, "cheek_full": -0.60}},
		{"shape": "heart", "brows": 1, "m": {"eye_size": 0.40, "eye_tilt": 0.40, "forehead": 0.40, "lips": 0.40}},
		{"shape": "square", "brows": 0, "m": {"brow": -0.50, "eye_bag": 0.60, "nose_root": 0.60, "mouth_wide": 0.50, "chin": 0.40, "ear": 0.60}}],
	"west_africa": [
		{"shape": "oval", "brows": 0, "m": {"forehead_round": 0.30}},
		{"shape": "long", "brows": 1, "m": {"nose_bridge": 0.50, "nose_wide": -0.50, "cheek": 0.60, "cheek_full": -0.50, "forehead": 0.40}},
		{"shape": "round", "brows": 2, "m": {"cheek_full": 0.70, "eye_size": 0.35, "mouth_corner": 0.50, "chin": -0.30}},
		{"shape": "square", "brows": 3, "m": {"jaw_line": 0.80, "eye_deep": 0.50, "brow": -0.40, "nose_root": 0.40}},
		{"shape": "heart", "brows": 1, "m": {"cheek": 0.50, "eye_tilt": 0.50, "lips": -0.40, "nose_long": 0.30, "eye_open": 0.40}},
		{"shape": "oval", "brows": 2, "m": {"forehead": 0.60, "eye_bag": 0.60, "eye_gap": 0.40, "lips": 0.40, "nostril": 0.40, "ear": 0.60}}]}


## 나라마다 두드러지는 결(평균적인 인상일 뿐, 한 나라 안에서도 여섯 사람이 모두 다르다): 피부·머리빛·눈빛·수염·이목구비
const NATION_FACE := {
	"korea": {"type": "east_asia", "skin": [1, 0, 1, 1, 2, 0], "hair": ["black", "black", "black", "black", "black", "dark"], "eye": ["brown"], "beard": ["short", "wisp", "", "mous", "full", "goat"], "m": {"cheek": 0.58, "eye_lid": 0.58, "eye_tilt": 0.17, "nose_long": 0.17, "jaw": 0.36, "lips": -0.17}},
	"japan": {"type": "east_asia", "skin": [1, 1, 2, 0, 2, 1], "hair": ["black", "black", "black", "black", "black", "black"], "eye": ["brown"], "beard": ["thin", "", "mous", "goat", "thin", "short"], "m": {"face_long": 0.25, "eye_lid": -0.66, "nose_bridge": 0.69, "nose_long": 0.46, "chin": -0.46, "brow": -0.46, "cheek": -0.41, "eye_deep": 0.49}},
	"china": {"type": "east_asia", "skin": [1, 2, 3, 1, 2, 1], "hair": ["black", "black", "black", "black", "black", "black"], "eye": ["brown"], "beard": ["sage", "", "wisp", "goat", "sage", "mous"], "m": {"eye_tilt": 0.69, "forehead": 0.18, "jaw_line": -0.49, "brow_angle": 0.58, "nose_wide": 0.30, "face_wide": 0.20}},
	"portugal": {"type": "med", "skin": [2, 3, 2, 3, 1, 2], "hair": ["black", "dark", "dark", "black", "brown", "dark"], "eye": ["brown", "brownlight"], "beard": ["full", "short", "mous", "full", "", "goat"], "m": {"nose_bridge": 0.36, "eye_deep": 0.41, "face_long": -0.25, "nostril": 0.25}},
	"spain": {"type": "med", "skin": [2, 2, 3, 1, 2, 3], "hair": ["black", "dark", "black", "dark", "black", "brown"], "eye": ["brown"], "beard": ["vandyke", "curl", "vandyke", "goat", "", "full"], "m": {"face_long": 0.58, "cheek_full": -0.41, "brow": -0.41, "nose_long": 0.33, "chin": 0.41}},
	"france": {"type": "north", "skin": [1, 0, 1, 2, 1, 0], "hair": ["chestnut", "brown", "dark", "brown", "chestnut", "dark"], "eye": ["brownlight", "green", "grey"], "beard": ["curl", "thin", "", "vandyke", "mous", "short"], "m": {"nose_long": 0.69, "nose_tip": -0.41, "lips": 0.41, "mouth_wide": -0.25, "cheek": 0.25}},
	"venice": {"type": "med", "skin": [2, 1, 2, 2, 3, 1], "hair": ["brown", "dark", "chestnut", "black", "dark", "brown"], "eye": ["brownlight", "green", "brown"], "beard": ["short", "full", "", "curtain", "long", "vandyke"], "m": {"nose_bridge": 0.91, "eye_size": 0.33, "forehead": 0.41, "jaw": -0.25}},
	"england": {"type": "north", "skin": [0, 0, 1, 0, 1, 0], "hair": ["chestnut", "brown", "chestnut", "blond", "dark", "brown"], "eye": ["grey", "green", "blue"], "beard": ["", "short", "mous", "", "curtain", "full"], "m": {"cheek_full": 0.58, "nose_tip": 0.49, "nose_wide": 0.33, "ear": 0.49, "jaw_line": 0.25}},
	"netherlands": {"type": "north", "skin": [0, 1, 0, 0, 1, 0], "hair": ["blond", "brown", "blond", "chestnut", "blond", "brown"], "eye": ["blue", "grey", "green"], "beard": ["curtain", "", "vandyke", "short", "goat", "curtain"], "m": {"forehead": 0.66, "jaw": 0.49, "chin": 0.33, "eye_gap": 0.33, "nose_long": 0.25}},
	"denmark": {"type": "north", "skin": [0, 0, 1, 0, 0, 1], "hair": ["blond", "blond", "chestnut", "blond", "brown", "blond"], "eye": ["blue", "blue", "grey"], "beard": ["full", "long", "short", "", "full", "curtain"], "m": {"jaw_line": 0.91, "brow": -0.49, "eye_deep": 0.58, "nose_wide": 0.41, "cheek": 0.25}},
	"sweden": {"type": "north", "skin": [0, 0, 0, 1, 0, 0], "hair": ["blond", "blond", "brown", "blond", "chestnut", "blond"], "eye": ["blue", "grey", "blue"], "beard": ["long", "", "curtain", "short", "full", "mous"], "m": {"face_long": 0.66, "cheek": 0.69, "nose_wide": -0.41, "lips": -0.25, "eye_tilt": 0.33}},
	"ottoman": {"type": "west_asia", "skin": [3, 2, 4, 3, 2, 3], "hair": ["black", "dark", "black", "dark", "black", "brown"], "eye": ["brown", "brownlight"], "beard": ["full", "long", "curl", "mous", "short", "full"], "m": {"nose_bridge": 0.30, "brow": -0.33, "eye_open": 0.25}},
	"malabar": {"type": "south_asia", "skin": [5, 4, 6, 5, 4, 5], "hair": ["black", "black", "black", "black", "black", "black"], "eye": ["brown"], "beard": ["mous", "curl", "", "full", "short", "mous"], "m": {"eye_size": 0.20, "lips": 0.25}},
	"swahili": {"type": "west_africa", "skin": [7, 6, 7, 5, 6, 7], "hair": ["black", "black", "black", "black", "black", "black"], "eye": ["brown"], "beard": ["short", "goat", "", "curtain", "full", "short"], "m": {"cheek": 0.33, "forehead": 0.25, "nose_bridge": 0.33}},
	"new_spain": {"type": "med", "skin": [3, 4, 3, 2, 4, 3], "hair": ["black", "black", "dark", "black", "dark", "black"], "eye": ["brown"], "beard": ["mous", "short", "", "goat", "full", "vandyke"], "m": {"cheek": 0.49, "eye_tilt": 0.33, "face_wide": 0.33, "nose_wide": 0.33, "eye_fold": 0.25}}}

## 얼굴본을 입힌다. r 이 있으면 사람마다 조금씩 흔든다.
static func face_look(l: Dictionary, i: int, r: RandomNumberGenerator = null) -> void:
	var f: Dictionary = FACES[l.type][posmod(i, FACES[l.type].size())]
	l.face = posmod(i, FACES[l.type].size())
	l.shape = f.shape
	l.brows = f.brows
	l.morph = {}
	for k in f.m: l.morph[k] = clampf(float(f.m[k]) * (r.randf_range(0.7, 1.35) if r else 1.0), -1.0, 1.0)
	if r:
		for k in ["face_wide", "jaw", "chin", "brow", "eye_gap", "eye_tilt", "nose_wide", "nose_long", "mouth_wide", "lips", "forehead", "ear"]:
			l.morph[k] = clampf(float(l.morph.get(k, 0.0)) + r.randf_range(-0.3, 0.3), -1.0, 1.0)
	_not_too_long(l)

## 얼굴 세로 길이 제한: 얼굴형 + 나라 + 개인 값이 겹쳐 사람보다 길어지지 않게 합을 묶는다
const TALL := {"face_long": 1.0, "forehead": 0.75, "chin": 0.55, "nose_long": 0.15}
static func _not_too_long(l: Dictionary, cap := 0.26) -> void:
	var sum := 0.0
	for src in [TYPES[l.type].m, SHAPES[l.shape], l.morph]:
		for k in TALL: sum += float(src.get(k, 0.0)) * float(TALL[k])
	if sum <= cap: return
	var up := 0.0
	for k in ["forehead", "chin"]: up += maxf(float(l.morph.get(k, 0.0)), 0.0) * float(TALL[k])
	var cut := minf(up * 0.6, sum - cap)   # 이마·턱을 먼저 줄이고, 남으면 얼굴 길이를 줄인다
	for k in ["forehead", "chin"]:
		if float(l.morph.get(k, 0.0)) > 0.0: l.morph[k] = float(l.morph[k]) * (1.0 - cut / up)
	l.morph.face_long = clampf(float(l.morph.get("face_long", 0.0)) - (sum - cap - cut), -1.0, 1.0)

## 나라 얼굴 i 번. 머리·수염까지 어울리게 바꾼다. r 이 있으면 사람마다 흔든다
static func nation_face(l: Dictionary, nid: String, i: int, r: RandomNumberGenerator = null) -> void:
	if not NATION_FACE.has(nid):
		face_look(l, i, r)
		return
	var n: Dictionary = NATION_FACE[nid]
	l.type = n.type
	face_look(l, i, r)
	l.nation = nid
	for k in n.m: l.morph[k] = clampf(float(l.morph.get(k, 0.0)) * 0.7 + float(n.m[k]) * (r.randf_range(0.7, 1.3) if r else 1.0), -1.0, 1.0)
	_not_too_long(l)
	var q := posmod(i, 6)
	l.skin = n.skin[q]
	l.hair_col = n.hair[q]
	l.eye = n.eye[q % (n.eye as Array).size()]
	l.beard = n.beard[q] if l.sex == "m" else ""


## 두 얼굴이 얼마나 다른가. 눈·코·턱을 크게, 수염·머리·나이는 덤으로 센다.
static func face_gap(a: Dictionary, b: Dictionary) -> float:
	if str(a.sex) != str(b.sex): return 9.0
	var w := {}
	for p in [[a, 1.0], [b, -1.0]]:
		for src in [TYPES[p[0].type].m, SHAPES[p[0].shape], p[0].morph]:
			for k in src: w[k] = float(w.get(k, 0.0)) + float(src[k]) * float(p[1])
	var s := 0.0
	for k in w: s += absf(w[k]) * (3.0 if k in ["asian", "african"] else 1.0)
	s += absf(float(a.age) - float(b.age)) * 2.0 + absf(float(a.build) - float(b.build)) * 0.8
	for k in ["hair", "beard", "hair_col", "brows"]: s += 0.8 if str(a.get(k, "")) != str(b.get(k, "")) else 0.0
	return s


## 얼굴이 일그러지지 않는 테두리(오너 2026-12-27 17:51): 인종·얼굴형·얼굴본·막대를 다 더한 뒤에 부드럽게 눌러 이 안에 머문다. 없는 것은 0.5
const LIMIT := {"face_wide": 0.26, "face_long": 0.26, "chin": 0.26, "jaw": 0.32, "jaw_line": 0.35, "forehead": 0.26, "forehead_round": 0.3, "cheek": 0.35, "cheek_full": 0.30, "ear": 0.35, "eye_size": 0.32, "eye_gap": 0.30, "eye_deep": 0.4, "nose_long": 0.40, "nose_wide": 0.42, "asian": 9.0, "african": 9.0}
static func _hold_in(k: String, v: float) -> float:
	var b: float = LIMIT.get(k, 0.5)
	return v * 0.85 if b > 5.0 else b * tanh(v / b)

func _weights() -> Dictionary:
	var t: Dictionary = TYPES[look.type]
	var w := {}
	for src in [t.m, SHAPES[look.shape], look.morph]:
		for k in src:
			w[k] = float(w.get(k, 0.0)) + float(src[k])
	for k in w: w[k] = _hold_in(k, w[k])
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
	scale = Vector3(lerpf(1.0, float(look.height), 0.75) * float(look.get("frame", 1.0)), float(look.height), lerpf(1.0, float(look.height), 0.75) * float(look.get("frame", 1.0)))
	if get_child_count() > 0 and get_child(0) is Node3D: (get_child(0) as Node3D).position.y = 0.055 if str(look.shoes) == "geta" else 0.0   # 나막신 굽만큼 선다

## Exact concept-backed male merchant alternative. New mesh resources are shared;
## the skinned instances keep their original skeleton path, skin and morph names.
const DOCKHAND_BAKE_PARTS := {"dockhand_shirt": "shirt", "dockhand_vest": "jerkin", "dockhand_hem_skirt": "jerkin_skirt", "dockhand_trousers": "wide", "dockhand_sash": "sash", "dockhand_toggles": "buttons", "dockhand_pouch": "pouch"}
const MERCHANT_BAKE_PARTS := {"merchant_jacket": "doublet", "merchant_peplum_skirt": "coat_skirt", "merchant_buttons": "buttons", "merchant_belt": "belt", "merchant_buckle": "buckle", "merchant_pouch": "pouch", "merchant_collar": "collar", "merchant_hose": "hose", "merchant_hose_low": "hose_low"}
const VOYAGER_BAKE_PARTS := {"voyager_blouse": "doublet", "voyager_jacket": "jerkin", "voyager_panel_skirt": "jerkin_skirt", "voyager_buttons": "buttons", "voyager_belt": "belt", "voyager_buckle": "buckle", "voyager_pouch": "pouch", "voyager_collar": "collar", "voyager_hose": "hose", "voyager_hose_low": "hose_low"}
func _ensure_concept_bake(mapping: Dictionary, file: String, key: String, first: String) -> bool:
	if parts.has(first): return true
	if not _res.has(key):
		var packed := load(DIR + file) as PackedScene
		if packed == null: return false
		var candidate := packed.instantiate()
		var meshes := {}
		for k in mapping:
			var m := candidate.find_child(k, true, false) as MeshInstance3D
			if m != null: meshes[k] = m.mesh
		candidate.free()
		if meshes.size() != mapping.size(): return false
		_res[key] = meshes
	var meshes: Dictionary = _res[key]
	for k in mapping:
		var source := parts.get(mapping[k]) as MeshInstance3D
		var mesh := meshes.get(k) as ArrayMesh
		if source == null or mesh == null or source.get_blend_shape_count() != mesh.get_blend_shape_count(): return false
		for i in source.get_blend_shape_count():
			if source.mesh.get_blend_shape_name(i) != mesh.get_blend_shape_name(i): return false
	for k in mapping:
		var source: MeshInstance3D = parts[mapping[k]]
		var garment := source.duplicate() as MeshInstance3D
		garment.name = k
		garment.mesh = meshes[k]
		source.get_parent().add_child(garment)
		parts[k] = garment
	return true


func _ensure_dockhand_bake() -> bool:
	return look.sex == "m" and look.outfit == "dockhand" and _ensure_concept_bake(DOCKHAND_BAKE_PARTS, "dockhand_concept_m.glb", "dockhand_concept_meshes_m", "dockhand_shirt")

func _ensure_merchant_bake() -> bool:
	return look.sex == "m" and look.outfit == "merchant" and _ensure_concept_bake(MERCHANT_BAKE_PARTS, "merchant_concept_m.glb", "merchant_concept_meshes_m", "merchant_jacket")

func _ensure_voyager_bake() -> bool:
	return look.sex == "f" and look.outfit == "voyager" and _ensure_concept_bake(VOYAGER_BAKE_PARTS, "voyager_concept_f.glb", "voyager_concept_meshes_f", "voyager_blouse")

## 지금 look 을 몸에 반영
func apply() -> void:
	_fold_materials.clear()
	_fold_bones.clear()
	_fold_tension = Vector2.ZERO
	_fold_elapsed = 0.0
	_gone = false
	var sx: String = look.sex
	var w := _weights()
	var merchant_baked := _ensure_merchant_bake()
	var voyager_baked := _ensure_voyager_bake()
	var dockhand_baked := _ensure_dockhand_bake()
	apply_shape()
	for n in parts:
		var mi: MeshInstance3D = parts[n]
		mi.visible = n in ["body", "eyes", "lashes"] or n == ("brow" if int(look.get("brows", 0)) == 0 else "brow%d" % (int(look.brows) + 1)) or n == "hair_" + str(look.hair) or n == "beard_" + str(look.beard) or not SHOES.has(look.shoes) and n == ("shoes_low" if CLOTH[look.outfit].has("wide") or CLOTH[look.outfit].has("balloon") else str(look.shoes).replace("fold", "tall"))   # 통바지엔 낮은 신
	var on := {}
	on.merge(CLOTH[look.outfit])
	if merchant_baked:
		for old in ["doublet", "coat", "coat_trim", "coat_skirt", "belt", "buckle", "pouch", "hose", "hose_low"]: on.erase(old)
		# Use the actual new concept albedo, not the old red/black tint.
		var concept_tint := Color.WHITE
		if look.dye.has("coat"):
			var selected: Color = look.dye["coat"]
			var hi := maxf(maxf(selected.r, selected.g), maxf(selected.b, 0.01))
			concept_tint = Color.WHITE.lerp(Color(selected.r / hi, selected.g / hi, selected.b / hi), 0.55)
		on["merchant_jacket"] = ["satin", concept_tint, 6.0]
		on["merchant_peplum_skirt"] = ["velvet", concept_tint * 0.82, 0.6]
		on["doublet_in"] = ["linen", Color(0.26, 0.31, 0.48), 9.0]
		on["merchant_buttons"] = "brass"
		on["merchant_belt"] = CLOTH.merchant.belt
		on["merchant_buckle"] = CLOTH.merchant.buckle
		on["merchant_pouch"] = CLOTH.merchant.pouch
		on["merchant_collar"] = ["linen", Color(0.48, 0.40, 0.31), 2.0]
		on["merchant_hose"] = ["linen", Color(0.15, 0.12, 0.10), 9.0]
	if voyager_baked:
		for old in ["doublet", "jerkin", "jerkin_skirt", "jerkin_trim", "buttons", "belt", "buckle", "pouch", "hose", "hose_low"]: on.erase(old)
		var concept_tint := Color.WHITE
		if look.dye.has("jerkin"):
			var selected: Color = look.dye["jerkin"]
			var hi := maxf(maxf(selected.r, selected.g), maxf(selected.b, 0.01))
			concept_tint = Color.WHITE.lerp(Color(selected.r / hi, selected.g / hi, selected.b / hi), 0.55)
		on["voyager_blouse"] = ["linen", Color.WHITE, 9.0]
		on["voyager_jacket"] = ["wool", concept_tint, 0.6]
		on["voyager_panel_skirt"] = ["wool", concept_tint * 0.82, 0.6]
		on["voyager_buttons"] = "brass"
		on["voyager_belt"] = CLOTH.voyager.belt
		on["voyager_buckle"] = CLOTH.voyager.buckle
		on["voyager_pouch"] = CLOTH.voyager.pouch
		on["voyager_collar"] = ["linen", Color(0.48, 0.40, 0.31), 2.0]
		on["voyager_hose"] = CLOTH.voyager.hose
	if dockhand_baked:
		for old in ["doublet", "shirt", "jerkin", "jerkin_skirt", "jerkin_trim", "buttons", "hose", "wide", "sash", "pouch"]: on.erase(old)
		var work_tint := Color.WHITE
		if look.dye.has("jerkin"):
			var selected: Color = look.dye["jerkin"]
			var hi := maxf(maxf(selected.r, selected.g), maxf(selected.b, 0.01))
			work_tint = Color.WHITE.lerp(Color(selected.r / hi, selected.g / hi, selected.b / hi), 0.55)
		on["dockhand_shirt"] = ["linen", Color.WHITE, 9.0]
		on["dockhand_vest"] = ["wool", work_tint, 0.8]
		on["dockhand_hem_skirt"] = ["wool", work_tint, 0.8]
		on["dockhand_trousers"] = ["linen", Color.WHITE, 9.0]
		on["dockhand_sash"] = ["linen", Color(0.36, 0.23, 0.12), 1.0]
		on["dockhand_toggles"] = ["leather", Color(0.19, 0.105, 0.055), 0.8]
		on["dockhand_pouch"] = ["leather", Color(0.14, 0.069, 0.037), 1.0]
	on.merge(HATS[look.hat])
	for k in look.acc:
		if k == "collar" and (merchant_baked or voyager_baked): continue
		on[k] = ACC[k]
	if SHOES.has(look.shoes) and parts.has("feet"):
		on.merge(SHOES[look.shoes])
		parts.feet.visible = true
	elif CLOTH[look.outfit].has("wide") or look.shoes == "shoes_low":
		on["shoe_strap"] = ["leather", Color(0.10, 0.055, 0.03), 1.0]
		on["shoe_buckle"] = "brass"
	else:
		on["boot_strap"] = ["leather", Color(0.085, 0.045, 0.025), 1.0]
		on["boot_buckle"] = "brass"
		if look.shoes == "boots_fold": on["boot_cuff"] = ["leather", Color(0.24, 0.13, 0.065), 0.8]
	if TIES.has(look.hair):
		on["tie_" + str(look.hair)] = [TIES[look.hair][0], TIES[look.hair][1], 1.0]
	var booted: bool = look.shoes != "shoes_low" and not SHOES.has(look.shoes) and not CLOTH[look.outfit].has("wide")
	if on.has("hose") and not booted: on["hose_low"] = on["hose"]
	if merchant_baked and not booted: on["merchant_hose_low"] = on["merchant_hose"]
	if voyager_baked and not booted: on["voyager_hose_low"] = on["voyager_hose"]
	for q in ["pirate_shirt", "gambeson"]:   # 아직 굽지 않은 성별이면 기본 윗옷으로
		if on.has(q) and not parts.has(q):
			on["doublet"] = on[q]
			on.erase(q)
	if look.outfit in ["sailor", "lungi", "kurta", "cooper"] and parts.has("shirt"):   # 겉옷이 없으면 주름 잡힌 헐렁한 윗옷(GPT 가공)
		on["shirt"] = on["doublet"]
		on.erase("doublet")
	if look.outfit in LOOSE and parts.has("loose_top"):   # 몸에 붙지 않는 저고리·적삼
		on["loose_top"] = on.get("shirt", on.get("doublet"))
		on.erase("shirt")
		on.erase("doublet")
		for q in ["git", "goreum"]:
			if on.has(q):
				on[q + "_l"] = on[q]
				on.erase(q)
	if on.has("doublet") and not on.has("jerkin"): on["doublet_in"] = on["doublet"]
	for n in on:
		if not parts.has(n):
			continue
		parts[n].visible = true
		if on[n] is String:
			_mat(n, metal(on[n]))
		else:
			var dc: Color = look.dye.get(str(n).trim_suffix("_low").trim_suffix("_in"), look.dye.get("doublet", on[n][1]) if n in ["shirt", "pirate_shirt", "gambeson", "loose_top"] else (look.dye.get("hose", on[n][1]) if n == "breeches" else on[n][1]))
			if n in ["merchant_hose", "merchant_hose_low", "voyager_hose", "voyager_hose_low"]: dc = look.dye.get("hose", on[n][1])
			var fm: Material
			if n.ends_with("_skirt") or str(on[n][0]).contains(":"):
				fm = _sway_mat(n, on[n][0], dc, on[n][2])
			else:
				fm = _cloth_mat(on[n][0], dc, on[n][2])
				var own := tex("%s_%s_nor.jpg" % [str(n).trim_suffix("_in"), look.sex])   # 그 옷만의 주름 노멀맵(1024)이 있으면 쓴다
				if own != null and fm is ShaderMaterial:
					fm.set_shader_parameter("own", own)
					fm.set_shader_parameter("own_k", 1.0)
			if fm is ShaderMaterial:
				_active_garment_bake(n, str(on[n][0]), fm)
			_mat(n, fm)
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
	if parts.has("feet"): _mat("feet", b)
	var hc: Color = (HAIR[look.hair_col] as Color).lerp(HAIR.gray, clampf(float(look.age) * 1.4 - 0.5, 0.0, 0.85))
	for n in parts:
		if n.begins_with("hair_") or n.begins_with("beard_"):
			var hm := _hair_mat("hair_plain.png" if n in ["beard_curl", "beard_sage"] else "beard_full.png" if n.begins_with("beard_") else n + ".png" if ResourceLoader.exists(TEX + n + ".png") else "hair_plain.png", hc, 0.35)
			hm.set_shader_parameter("lid", {"": 99.0, "gat": 99.0, "square": 0.7, "cone": 0.9, "pyrae": 0.55, "hachi": 99.0, "beret": 0.10}.get(look.hat, 0.05))
			if n.begins_with("beard_") and not n in ["beard_curl", "beard_sage"]:
				hm.set_shader_parameter("own", 1.0)
				hm.set_shader_parameter("tint", hc.lightened(0.05) * 1.25)
			_mat(n, hm)
	for bn in ["brow", "brow2", "brow3", "brow4"]:
		if parts.has(bn): _mat(bn, _hair_mat("%s_%s.png" % [bn, sx], hc.darkened(0.15), 0.3))
	_mat("lashes", _hair_mat("lash_%s.png" % sx, Color(0.02, 0.015, 0.012), 0.35))
	var e := StandardMaterial3D.new()
	e.albedo_texture = tex("eye_%s.jpg" % look.eye)
	if str(look.eye) == "brown": e.albedo_color = Color(0.80, 0.86, 0.90)   # 붉은 기를 눌러 짙은 밤색으로
	e.roughness = 0.08
	e.metallic_specular = 0.6
	_mat("eyes", e)
	for q in [["shoes_low", "shoe_low.jpg"], ["boots_tall", "boot_tall.jpg"]]:   # 신발도 같은 때가 탄다
		var m := _shader("cloth")
		m.set_shader_parameter("tex", tex(q[1]))
		m.set_shader_parameter("nor", tex("shoe_low_nor.jpg") if q[0] == "shoes_low" else tex("fab_leather_nor.jpg"))
		m.set_shader_parameter("tint", Color.WHITE)
		m.set_shader_parameter("gain", 1.0)
		m.set_shader_parameter("uvs", 1.0)
		m.set_shader_parameter("rough", 0.62)
		m.set_shader_parameter("wear", _worn())
		_mat(q[0], m)
	_arm()
	if _state != "": play(_state if not is_act(_state) else "idle", 0.25)
	grip()

func _mat(n: String, m: Material) -> void:
	if parts.has(n):
		(parts[n] as MeshInstance3D).material_override = m


## 옷자락 용수철: 몸이 가면 자락은 뒤에 남고, 멈추면 앞으로 넘어왔다 돌아온다
var _sw := Vector3.ZERO
var _sv := Vector3.ZERO
var _last := Vector3.INF
var _stir := 0.0
var _pp := Vector3.INF
var _py := 0.0
var _fl := 0.0
var lite := false        # 전화기 싸움터의 여럿: 치지 않을 때는 두 틀에 한 번만 움직인다(빠르게 돌 때만)
var _skip := 0.0
var _clip_handoff_left := 0.0
# A deferred low-detail idle/walk frame belongs to the old clip, never
# advance a newly requested attack by that old elapsed time.
func _clip_handoff(blend: float) -> void:
	if lite:
		_skip = 0.0
		_clip_handoff_left = maxf(_clip_handoff_left, clampf(blend, 0.10, 0.35))

func _process(d: float) -> void:
	if skel == null or d <= 0.0:
		return
	var in_handoff := _clip_handoff_left > 0.0
	_clip_handoff_left = maxf(0.0, _clip_handoff_left - d)
	if lite and not in_handoff and _skip == 0.0 and d < 0.026 and _state in ["idle", "walk", "run", "guard", "die_back", "die_front", "die_spin", "die_launch"]:
		_skip = d
		return
	d += _skip
	_skip = 0.0
	_tempo()
	_step_anim(d)
	_trail(d)
	_beats()
	_glide()
	_ult_fx()
	_status_tick(d)
	if body: body.tick(d)
	_tool_tick()
	_tick_baked_folds(d)
	var here := global_position
	if _last == Vector3.INF: _last = here
	var v := global_basis.inverse() * (here - _last) / d
	_last = here
	var walk := 0.0
	if anim and _state in ["walk", "run", "sprint", "carry_walk"]:
		walk = float(gait[_state].speed) * anim.speed_scale
		if v.length() < 0.2: v = Vector3(0, 0, walk)   # 제자리걸음 미리보기
	_stir = lerpf(_stir, clampf(walk / 3.0, 0.0, 1.0), 1.0 - exp(-d * 5.0))
	var pb := skel.find_bone("pelvis")
	var pp := skel.get_bone_pose_position(pb)
	var pq := skel.get_bone_pose_rotation(pb)
	var pv := (pp - _pp) / d if _pp != Vector3.INF else Vector3.ZERO
	var fz := pq * Vector3(0, 0, 1)
	var yaw_now := atan2(fz.x, fz.z)
	var yr := wrapf(yaw_now - _py, -PI, PI) / d if _pp != Vector3.INF else 0.0
	_pp = pp
	_py = yaw_now
	var vv := (v + pv).limit_length(6.0)
	var want := (Vector3(-vv.x, clampf(-vv.y * 0.6, -0.4, 1.6), -vv.z) * 0.045 + Vector3(cos(yaw_now), 0, -sin(yaw_now)) * clampf(-yr, -9, 9) * 0.006).limit_length(0.22)
	_sv += ((want - _sw) * 90.0 - _sv * 9.0) * minf(d, 0.04)
	_sw += _sv * minf(d, 0.04)
	_fl = lerpf(_fl, clampf(absf(yr) * 0.016 + maxf(0.0, -pv.y) * 0.05, 0.0, 0.26), 1.0 - exp(-d * (14.0 if absf(yr) * 0.016 > _fl else 4.0)))
	if _gone: return
	var hy: float = skel.get_bone_global_pose(skel.find_bone("neck_01")).origin.y
	for n in parts:   # 긴 머리·댕기·띠 끝·깃털도 같이 흔들린다
		if (str(n).begins_with("hair_") or str(n) == "tie_daenggi") and parts[n].visible and parts[n].material_override is ShaderMaterial:
			parts[n].material_override.set_shader_parameter("sway", _sw * 1.3)
			parts[n].material_override.set_shader_parameter("root_y", hy)
	for n in _skirts():
		if parts[n].visible:
			var m: ShaderMaterial = parts[n].material_override
			if m == null: continue
			m.set_shader_parameter("sway", _sw * (0.25 + 0.75 * float(m.get_shader_parameter("flex"))))
			m.set_shader_parameter("stir", maxf(_stir, clampf(_sv.length() * 0.5, 0.0, 1.0)))
			m.set_shader_parameter("flare", _fl * (0.35 + 0.65 * float(m.get_shader_parameter("flex"))))
			m.set_shader_parameter("mid", skel.get_bone_global_pose(pb).origin)

var _sk: Array = []
func _skirts() -> Array:   # 펄럭이는 조각들
	if _sk.is_empty(): _sk = parts.keys().filter(func(x): return str(x).ends_with("_skirt"))
	return _sk

## 살아 있는 몸놀림(발 디디기·바라보기·밀림·숨). alive() 를 부른 사람만 쓴다
const Body = preload("res://scripts/body_layer.gd")
var body: Body
func alive(ground := Callable(), easy := false) -> void:   # easy = 서 있는 주민(손 자세·짝다리까지)
	body = (load("res://scripts/work_moves.gd") if easy else Body).new(self)
	body.ground = ground
	if easy and body.book().has(_state):   # 하던 일을 엔진이 이어받는다
		var s := _state
		_state = ""
		play(s)

## 동작을 직접 한 칸씩 넘긴다: 먼저 녹화 자세를 놓고, 그 위에 몸놀림을 얹는다.
## (전에는 얹은 것이 다음 장면에 지워지거나, 동작이 끝난 뒤 계속 쌓여 골격이 틀어졌다)
var _pose0 := {}
func _full() -> bool:
	var c: Dictionary = CLOTH.get(look.outfit, {})
	return c.has("jo_top") or c.has("mi_top") or c.has("ed_top") or c.has("jeo_long") or c.has("jeo_short") or c.has("gown_skirt") or c.has("lungi_skirt") or c.has("tunic_skirt")

func _step_anim(d: float) -> void:
	if anim == null: return
	if anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL: anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if anim.is_playing():
		anim.advance(d)
		if not _state in ["run", "sprint"]: _run_w = 0.0
		if _state in ["idle", "walk"] and _full():   # 폭 넓은 치마를 입으면 팔이 옷을 파고들지 않게 조금 벌린다
			for q in [["upperarm_l", 0.13], ["upperarm_r", -0.13]]:
				var ub := skel.find_bone(q[0])
				var pr := skel.get_bone_global_pose(skel.get_bone_parent(ub)).basis.orthonormalized()
				skel.set_bone_pose_rotation(ub, (pr.inverse() * Basis(Vector3(0, 0, 1), q[1]) * pr).get_rotation_quaternion() * skel.get_bone_pose_rotation(ub))
		if str(look.arms) == "" and _state in ["run", "sprint"]: _run_arms()
		_pose0.clear()
		if body:
			for n in body.ix:
				var b: int = body.ix[n]
				if b >= 0: _pose0[b] = [skel.get_bone_pose_rotation(b), skel.get_bone_pose_position(b)]
	elif body:
		for b in _pose0:
			skel.set_bone_pose_rotation(b, _pose0[b][0])
			skel.set_bone_pose_position(b, _pose0[b][1])

## 맨손 달리기의 팔: 반대쪽 다리에 맞춰 팔꿈치를 뒤까지 치고, 주먹은 몸 옆을 스쳐 가슴 앞으로 온다
## (전에는 두 손이 배 앞에 모여 있었다. 오너 휴대폰 2026-12-27 20:53)
var _run_w := 0.0
func _run_arms() -> void:
	_run_w = minf(1.0, _run_w + 0.12)
	var ps := func(n: String) -> Vector3: return skel.get_bone_global_pose(skel.find_bone(n)).origin
	var hip: Vector3 = ps.call("thigh_l") - ps.call("thigh_r")
	var chest: Vector3 = ps.call("upperarm_l") - ps.call("upperarm_r")
	var yaw := lerp_angle(atan2(-hip.z, hip.x), atan2(-chest.z, chest.x), 0.5)
	var yb := Basis(Vector3.UP, yaw)
	for sd in ["l", "r"]:
		var g := 1.0 if sd == "l" else -1.0
		var op := "r" if sd == "l" else "l"
		var th: Vector3 = ps.call("calf_" + op) - ps.call("thigh_" + op)
		var sw := clampf((atan2(th.z, -th.y) - 0.12) * 1.35, -0.85, 0.85)
		var front := maxf(0.0, sw)
		var up := -0.40 + sw * 0.95
		var el := 1.62 + front * 0.28 + sw * 0.10
		var ab := 0.20 - front * 0.08 + maxf(0.0, -sw) * 0.18
		var inn := 0.06 + front * 0.42
		var u := yb * Vector3(g * sin(ab), -cos(ab) * cos(up), cos(ab) * sin(up))
		var a2 := up + el
		var w := yb * Vector3(-g * sin(inn), -cos(a2) * cos(inn), sin(a2) * cos(inn)).normalized()
		_aim_bone("upperarm_" + sd, "lowerarm_" + sd, u)
		_aim_bone("lowerarm_" + sd, "hand_" + sd, w)
		# 손목은 팔뚝과 곧게, 엄지가 위로
		var h := skel.find_bone("hand_" + sd)
		var gr := skel.get_bone_global_pose(h).basis.orthonormalized()
		var rs := skel.get_bone_global_rest(h).basis.orthonormalized()
		var at := func(n: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(n + "_" + sd)).origin
		var fw: Vector3 = (gr * rs.inverse() * ((at.call("middle_01") as Vector3) - (at.call("hand") as Vector3))).normalized()
		gr = Basis(Quaternion(fw, w)) * gr
		var thumb: Vector3 = gr * rs.inverse() * ((at.call("index_01") as Vector3) - (at.call("pinky_01") as Vector3))
		thumb = (thumb - w * thumb.dot(w)).normalized()
		var top := yb * Vector3(-g * 0.25, 1.0, -0.6)
		top = (top - w * top.dot(w)).normalized()
		gr = Basis(w, thumb.signed_angle_to(top, w) * 0.8) * gr
		var pr := skel.get_bone_global_pose(skel.get_bone_parent(h)).basis.orthonormalized()
		skel.set_bone_pose_rotation(h, skel.get_bone_pose_rotation(h).slerp((pr.inverse() * gr).get_rotation_quaternion(), _run_w))

func _aim_bone(n: String, tip: String, to: Vector3) -> void:
	var b := skel.find_bone(n)
	var gp := skel.get_bone_global_pose(b)
	var dir := (skel.get_bone_global_pose(skel.find_bone(tip)).origin - gp.origin).normalized()
	var pr := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.orthonormalized()
	var nb := Basis(Quaternion(dir, to.normalized())) * gp.basis.orthonormalized()
	skel.set_bone_pose_rotation(b, skel.get_bone_pose_rotation(b).slerp((pr.inverse() * nb).get_rotation_quaternion(), _run_w))

## 동작에 담긴 만큼 앞으로 나아간다(발이 미끄러지지 않게). 받는 쪽이 부딪침을 보고 옮긴다
signal glide(dist: float)
var _go := 0.0
func _glide() -> void:
	var g: Dictionary = gait.get(_state, {})
	if not g.has("go") or not anim.is_playing(): return
	var l: Array = g.go
	var x := clampf(anim.current_animation_position * 20.0, 0.0, l.size() - 1.001)
	var z := lerpf(float(l[int(x)]), float(l[int(x) + 1]), x - int(x)) * 0.001 * skel.motion_scale
	var dz := z - _go
	_go = z
	if absf(dz) < 0.0001 or absf(dz) > 0.5: return
	glide.emit(dz)
	if self_move: position += global_basis.z.normalized() * dz

## 생활 동작마다 손에 드는 도구
const TOOLS := {"sweep": "broom", "hammer": "mallet", "saw": "handsaw", "dig": "spade", "plant": "spade", "fish_cast": "rod", "fish_reel": "rod", "chop": "axe"}
const TWO_TOOL := ["broom", "spade", "rod", "axe"]   # 두 손을 지나게 자루를 놓는다
var tool_at: Node3D
var tool_now := ""

func _tool(k: String) -> void:
	if k == tool_now or skel == null: return
	if tool_at: tool_at.queue_free()
	tool_at = null
	tool_now = k
	for c in skel.get_children():   # 도구를 들면 손에 든 무기는 치운다(허리 칼은 둔다)
		if c is BoneAttachment3D and c.bone_name != "thigh_l": c.visible = k == ""
	if k == "": return
	tool_at = (load(DIR + "arm_%s.glb" % k) as PackedScene).instantiate()
	for m in tool_at.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _arm_mat(str(m.name))
	skel.add_child(tool_at)
	_tool_tick()

## 도구는 손바닥 가운데에. 두 손 도구는 자루가 양손을 지나고, 일하는 끝은 아래쪽(낚싯대는 앞쪽)으로 간다
func _tool_tick() -> void:
	if tool_at == null: return
	if body and body.get("tool_on"):
		tool_at.transform = body.tool_x
		return
	var c: Array = []
	var ax := Vector3.UP
	for sd in ["r", "l"]:
		var h := skel.get_bone_global_pose(skel.find_bone("hand_" + sd))
		var rh := skel.get_bone_global_rest(skel.find_bone("hand_" + sd)).origin
		var at := func(n: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(n + "_" + sd)).origin
		var out: Vector3 = (at.call("index_01") - at.call("pinky_01")).normalized()
		var fw: Vector3 = at.call("middle_01") - rh
		var f2 := (fw - out * fw.dot(out)).normalized()
		var inn := f2.cross(out) * (-1.0 if sd == "r" else 1.0)
		c.append(h.origin + h.basis * (fw * 0.82 + inn * 0.027))
		if sd == "r": ax = (h.basis * out).normalized()
	if tool_now in TWO_TOOL:
		var d: Vector3 = c[1] - c[0]
		if d.length() > 0.10:
			d = d.normalized()
			var fwd := skel.get_bone_global_pose(skel.find_bone("pelvis")).basis * Vector3(0, 0, 1)
			if (d.dot(fwd) + d.y * 0.6 < 0.0) if tool_now == "rod" else (d.y > 0.0 if tool_now != "axe" else d.dot(ax) < 0.0): d = -d
			ax = d
	var x := ax.cross(Vector3(0, 0, 1) if absf(ax.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	if tool_now == "handsaw":   # 톱은 앞으로 비스듬히 눕히고 날을 아래로
		var fw2 := skel.get_bone_global_pose(skel.find_bone("pelvis")).basis * Vector3(0, 0, 1)
		ax = (Vector3(fw2.x, 0, fw2.z).normalized() + Vector3(0, -0.42, 0)).normalized()
		x = (Vector3.UP - ax * ax.y).normalized()
	tool_at.transform = Transform3D(Basis(x, ax, x.cross(ax)), c[0])

const SkillGesture = preload("res://scripts/skill_gesture.gd")
func play_skill_gesture(id: String, blend := 0.10) -> void:
	var visual := SkillGesture.ensure(anim, skel, id, "taunt")
	play("taunt", blend, visual)

func play_mastery_skill(id: String, base: String, blend := 0.08) -> void:
	var visual := SkillGesture.ensure_recovery(anim, skel, id, base, gait.get(base, {}))
	play(base, blend, visual)

func play(s: String, blend := 0.35, visual_clip := "") -> void:
	if anim == null: return
	_tool(TOOLS.get(s, ""))
	var clip := visual_clip if not visual_clip.is_empty() and anim.has_animation(visual_clip) else s
	_wind_at = -1.0
	_go = 0.0
	if body and body.has_method("begin") and body.begin(s):   # 일하는 동작은 움직임 엔진이 푼다
		_clip_handoff(blend)
		_state = s
		pace = 1.0
		anim.speed_scale = 1.0
		anim.play("idle", blend)
		grip()
		return
	if s == "hit" and randf() < 0.5: clip = "hit_head"
	if s == "block" and FAMILY.get(look.arms, "") == "shield": clip = "block_shield"
	var h: String = str(ARMS[look.arms][3])
	if visual_clip.is_empty() and h != "" and anim.has_animation(s + "_" + h): clip = s + "_" + h
	if anim.has_animation(clip) and (clip != anim.current_animation or is_act(s)):
		_clip_handoff(blend)
		_state = s
		pace = 1.0
		anim.speed_scale = 1.0
		anim.play(clip, blend)
		if is_act(s): anim.seek(0.0)
		grip()

## 무기 계열마다 세 번 이어지는 공격(tools/people/action.py)
const FAMILY := {"rapier": "blade", "cutlass": "blade", "dao": "blade", "shamshir": "blade", "talwar": "blade", "katana": "katana", "hwando": "katana", "dagger": "dagger", "axe": "shield", "mace": "shield", "doubleaxe": "heavy", "warhammer": "heavy", "spear": "pole", "staff": "pole"}
const REACT := ["dodge", "hit", "block", "down", "parry", "riposte", "behind", "die_back", "die_front", "die_spin", "die_launch", "stagger", "guard_break", "kneel", "knock_down", "get_up", "hit_head", "block_shield", "taunt", "victory"]
## 무기 숙련(원본 Weapons.MasteryXp): 명중 경험치 → 1~10단. 단수 = 이어지는 타 수. 피해 배율은 바꾸지 않는다
const MASTERY := [0, 8, 26, 55, 100, 170, 260, 380, 530, 720]
static func rank_of(xp: int) -> int:
	var r := 1
	for i in MASTERY.size():
		if xp >= MASTERY[i]: r = i + 1
	return r
static func grade_of(rank: int) -> int:   # 원본 masteryVisualGrade
	return 3 if rank >= 8 else (2 if rank >= 4 else 1)

## 멈칫(히트스톱)과 파고들기. 이동은 glide 신호로 알리고, self_move 면 스스로 움직인다
var self_move := false
var _stop := 0.0
var pace := 1.0             # 이번 동작의 빠르기(적이 예고 시간에 맞출 때). play 하면 1로 돌아간다
func _tempo() -> void:
	if not anim or not is_act(_state): return
	var d := get_process_delta_time()
	_stop = maxf(0.0, _stop - d)
	var sp := pace
	if _wind_at >= 0.0:   # 예고: 빠르게 몸을 감고 → 그대로 버티다 → 제 빠르기로 터뜨린다(늘어지지 않게)
		_wind_left -= d
		var p := anim.current_animation_position
		if p >= _wind_at: _wind_at = -1.0
		elif p < _wind_at * 0.55: sp = 1.0
		elif _wind_left > (_wind_at - p) / 1.2: sp = 0.05
		else: sp = 1.2
	anim.speed_scale = 0.06 if _stop > 0.0 else sp

var _wind_at := -1.0
var _wind_left := 0.0
## 지금 동작의 타격이 secs 초 뒤에 닿게 한다
func hit_in(secs: float) -> void:
	var g: Dictionary = gait.get(_state, {})
	var sw: Array = g.get("swing", [])
	_wind_at = (float(sw[0]) + float(sw[1])) * 0.5 if sw.size() == 2 else anim.current_animation_length * 0.4
	_wind_left = secs
	pace = 1.0
	if secs < _wind_at:
		pace = clampf(_wind_at / maxf(0.1, secs), 1.0, 1.6)
		_wind_at = -1.0
signal struck(beat: int, last: bool)            # 한 타가 닿는 순간
var chain_to := 0                          # 몇 타까지 이어 갈지
var beat_i := 0
var rank := 1
## 이어 치기: 한 번 부르면 rank 만큼 연속으로, 도중에 멈추면 그 타에서 준비 자세로 돌아간다
func combo(r: int, hits := -1) -> void:
	rank = clampi(r, 1, 10)
	var fam: String = FAMILY.get(look.arms, "")
	if fam == "":
		attack(0)
		return
	chain_to = clampi(hits if hits > 0 else rank, 1, 10)
	beat_i = 0
	play(fam + "_chain", 0.08)

func _beats() -> void:
	if not _state.ends_with("_chain"): return
	var b: Array = gait[_state].beats
	var t := anim.current_animation_position
	while beat_i < chain_to and t >= (float(b[beat_i][1]) + float(b[beat_i][2])) * 0.5:
		beat_i += 1
		_burst(beat_i, beat_i == chain_to)
		_stop = 0.10 if beat_i == chain_to and beat_i > 2 else 0.035
		struck.emit(beat_i, beat_i == chain_to)
	if chain_to < 10 and t >= float(b[chain_to - 1][3]) - 0.01:
		chain_to = 0
		guard()

func attack(n := 0) -> void:
	var a: String = look.arms
	if a.ends_with("pistol") or a == "ottoman_kubur": play("pfire", 0.12)
	elif ARMS[a][3] == "bow": play("fire", 0.12)
	elif ARMS[a][3] == "arch": play("aim", 0.15)
	elif FAMILY.has(a): play("%s_%d" % [FAMILY[a], n % 3 + 1], 0.09)
	else: play("slash1", 0.12)

## 직업별 회피(원본 FieldDodgeStyle 7직업 · 묘기 6종). 첫 번째가 그 직업의 대표 묘기, 이어서 피하면 다음 것
const DODGES := {"warrior": ["dg_roll", "dg_fwd", "dg_slide"], "gunner": ["dg_tumble", "dg_roll", "dg_aerial"], "navigator": ["dg_aerial", "dg_cart", "dg_tumble"], "merchant": ["dg_slide", "dg_roll", "dg_cart"], "doctor": ["dg_cart", "dg_slide", "dg_high"], "clergy": ["dg_high", "dg_slide", "dg_aerial"], "scholar": ["dg_high", "dg_cart", "dg_slide"]}
const DODGE_TINT := {"warrior": Color(0.43, 0.80, 0.96), "gunner": Color(1.0, 0.78, 0.44), "navigator": Color(0.37, 0.90, 0.83), "merchant": Color(1.0, 0.81, 0.38), "doctor": Color(0.44, 0.90, 0.71), "clergy": Color(0.99, 0.85, 0.49), "scholar": Color(0.70, 0.67, 0.96)}
var job := "warrior"
var _dg := 0
## dir: 몸 기준 방향(x 왼쪽 +, z 앞 +). 앞 = 앞구르기, 뒤 = 백덤블링, 옆 = 직업 묘기. 움직일 거리는 부르는 쪽이 정한다
func dodge(dir := Vector3.ZERO) -> String:
	var l: Array = DODGES.get(job, DODGES.warrior)
	var n: String = l[_dg % l.size()]
	if dir.z > 0.7: n = "dg_fwd"
	elif dir.z < -0.7: n = "dg_tumble"
	elif not n in ["dg_fwd", "dg_tumble"] and dir.x < 0.0: n += "_r"
	_dg += 1
	play(n, 0.06)
	var c: Color = DODGE_TINT.get(job, Color.WHITE)
	_ring(global_position + Vector3(0, 0.03, 0), 1.1, Color(0.72, 0.64, 0.52, 0.5), 0.4)
	for i in 3:
		get_tree().create_timer(0.08 + i * 0.09).timeout.connect(func(): _ghost(c, 0.30 - i * 0.06))
	return n

## 상태 이상: 몸빛과 움직임이 달라진다. 지속 시간·피해는 부르는 쪽(원본 규칙)이 정한다
const STATUS := {"stun": Color(1.0, 0.9, 0.5), "freeze": Color(0.55, 0.85, 1.0), "poison": Color(0.55, 0.9, 0.35), "burn": Color(1.0, 0.45, 0.15), "slow": Color(0.6, 0.6, 0.85)}
var _stat := ""
var _stat_t := 0.0
func status(k: String, secs: float) -> void:
	_stat = k
	_stat_t = secs
	if k == "stun": play("stun", 0.15)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/status_skin.gdshader")
	m.set_shader_parameter("tint", STATUS[k])
	m.set_shader_parameter("frost", 1.0 if k == "freeze" else 0.0)
	for n in parts: (parts[n] as MeshInstance3D).material_overlay = m if k != "stun" else null
	if k == "stun":
		var top: float = skel.get_bone_global_pose(skel.find_bone("head")).origin.y + 0.30
		var ring := Node3D.new()
		add_child(ring)
		ring.position = Vector3(0, top, 0.05)
		ring.rotation.x = 0.28
		for i in 5:   # 별빛 다섯이 머리 위를 돈다
			var q := _fx_quad(Vector2(0.17, 0.17) * (1.0 if i % 2 == 0 else 0.65), 2.0, STATUS.stun, secs)
			q.top_level = false
			q.reparent(ring, false)
			q.position = Vector3(cos(i * TAU / 5.0), 0, sin(i * TAU / 5.0)) * 0.24
		var tw := create_tween()
		tw.tween_method(func(x: float): if is_instance_valid(ring): ring.basis = Basis(Vector3.RIGHT, 0.28) * Basis(Vector3.UP, x), 0.0, secs * 5.5, secs)
		tw.tween_callback(ring.queue_free)

func _status_tick(d: float) -> void:
	if _stat == "": return
	_stat_t -= d
	if _stat == "freeze": anim.speed_scale = 0.0
	elif _stat == "slow": anim.speed_scale = 0.5
	if _stat_t <= 0.0:
		for n in parts: (parts[n] as MeshInstance3D).material_overlay = null
		if _stat == "freeze": _sparks(global_position + Vector3(0, 1.0, 0), Vector3.UP, 40, STATUS.freeze, 3.0, "")
		if _stat == "stun": guard()
		_stat = ""
		anim.speed_scale = 1.0

## 맞는 쪽 반응: 때린 무기와 몇 번째 타인지에 따라 다르게(data/weapon_links.json). 판정은 부르는 쪽이 원본 규칙으로
static var _links: Dictionary = {}
static func links() -> Dictionary:
	if _links.is_empty(): _links = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_links.json"))
	return _links

func struck_by(fam: String, beat: int, boss := false, can_fall := true) -> String:
	var w: Dictionary = links().weapons.get(fam, links().weapons.blade)
	var kind: String = w.beats[beat % w.beats.size()]
	var r: String = links().react[kind]
	if r == "knock_down" and not can_fall: r = "stagger"
	if boss and r in ["knock_down", "guard_break"]: r = "kneel"
	if boss and r == "stagger": r = "hit"
	play(r, 0.04)
	hit_mark(w)
	return r

func hit_mark(w: Dictionary) -> void:
	var c := Color(w.tint[0], w.tint[1], w.tint[2])
	var at: Vector3 = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("spine_03"))).origin + global_transform.basis.z * 0.16
	match str(w.hit):
		"cut": _sparks(at, global_transform.basis.x, 14, c, 3.2, "blade")
		"crush":
			_sparks(at, Vector3.UP, 26, c, 2.6, "heavy")
			_ring(at, 0.9, c, 0.35)
		"bash":
			_sparks(at, global_transform.basis.z, 20, c, 3.0, "shield")
			_ring(at, 0.6, c, 0.25)
		"pierce": _sparks(at, -global_transform.basis.z, 18, c, 4.2, "pole")
		_: _sparks(at, global_transform.basis.z, 18, c, 2.4, "")

## 쓰러짐: 맞은 방식대로 고르고, 무기를 떨어뜨린다. 끝나면 fade 로 흩어진다
func die(how := "") -> void:
	var l := ["die_back", "die_front", "die_spin"]
	play(how if how != "" else l[randi() % l.size()], 0.08)

signal faded()
var _gone := false                         # 흩어지는 중
func fade(kind := "dust") -> void:   # dust 사람 · foam 바다 · ash 괴수 · light 망령
	var c: Color = {"dust": Color(0.72, 0.64, 0.52), "foam": Color(0.75, 0.92, 1.0), "ash": Color(1.0, 0.5, 0.2), "light": Color(0.8, 0.9, 1.0)}[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dissolve.gdshader")
	m.set_shader_parameter("tint", c)
	_gone = true
	for x in skel.find_children("*", "MeshInstance3D", true, false):   # 무기도 함께
		if parts.values().has(x): continue
		var am: ShaderMaterial = m.duplicate()
		am.set_shader_parameter("base", Color(0.42, 0.40, 0.38))
		(x as MeshInstance3D).material_override = am
		create_tween().tween_method(func(k: float): am.set_shader_parameter("k", k), 0.0, 1.0, 1.3)
	for n in parts:
		var src: Material = (parts[n] as MeshInstance3D).material_override
		var mm: ShaderMaterial = m.duplicate()
		var col := Color(0.4, 0.3, 0.22)
		if src is StandardMaterial3D:
			col = src.albedo_color
			if src.albedo_texture:
				mm.set_shader_parameter("tex", src.albedo_texture)
				mm.set_shader_parameter("uvs", Vector2(src.uv1_scale.x, src.uv1_scale.y))
		elif src is ShaderMaterial and src.get_shader_parameter("tint") != null:
			col = src.get_shader_parameter("tint")
			if src.get_shader_parameter("uvs") != null and src.get_shader_parameter("tex") != null:
				mm.set_shader_parameter("tex", src.get_shader_parameter("tex"))
				mm.set_shader_parameter("uvs", Vector2.ONE * float(src.get_shader_parameter("uvs")))
		elif n == "body": col = Color(0.72, 0.52, 0.42)
		mm.set_shader_parameter("base", col)
		(parts[n] as MeshInstance3D).material_override = mm
		create_tween().tween_method(func(x: float): mm.set_shader_parameter("k", x), 0.0, 1.0, 1.3)
	for i in 5:
		get_tree().create_timer(0.1 + i * 0.2).timeout.connect(func(): _sparks(skel.global_transform * skel.get_bone_global_pose(skel.find_bone(["pelvis", "spine_03", "head", "thigh_l", "thigh_r"][i])).origin, Vector3.UP, 16, c, 1.2, "pole" if kind == "light" else ""))
	get_tree().create_timer(1.6).timeout.connect(func():
		visible = false
		faded.emit())

func parry_ok() -> void:   # 완벽 방어 성공: 번쩍 + 튕김
	play("parry", 0.03)
	if blade_at:
		var at: Vector3 = blade_at.global_transform * Vector3(0, float(edge[1]) * 0.55, 0)
		_sparks(at, global_basis.z, 34, Color(1.0, 0.9, 0.62), 5.0, "")
		_ring(at, 0.9, Color(1.0, 0.92, 0.7, 0.9), 0.22, true)

## 필살기: 기 모으기 → 도약·돌진 → 연속 회전 → 대폭발
func ultimate() -> bool:
	var fam: String = FAMILY.get(look.arms, "")
	if fam == "" or not anim.has_animation("ult_" + fam): return false
	rank = maxi(rank, 8)
	_ult = 0
	play("ult_" + fam, 0.08)
	return true
var _ult := -1
signal slammed()
func _ult_fx() -> void:
	if not _state.begins_with("ult_") or _ult < 0: return
	var i: Dictionary = gait[_state]
	var t := anim.current_animation_position
	var c: Color = AURA[FAMILY[look.arms]]
	var ch := float(i.charge)
	var sl := float(i.slam)
	if _ult == 0:
		_ult = 1
		_pillar(c, ch + 0.25)
	while _ult < 5 and t > ch * _ult / 5.0:   # 기 모으기: 안으로 조여드는 고리
		_ring(global_position + Vector3(0, 0.05 + 0.25 * _ult, 0), 1.5 - 0.2 * _ult, Color(c, 0.9), 0.35)
		_ult += 1
	if _ult >= 5 and _ult < 40 and t > ch + (_ult - 5) * 0.11 and t < sl - 0.1:
		_ghost(c, 0.34)
		if _ult % 2 == 0 and blade_at: _sparks(blade_at.global_transform * Vector3(0, float(edge[1]), 0), global_basis.z, 14, c, 3.6, FAMILY[look.arms])
		_ult += 1
	if _ult < 90 and t >= sl - 0.03:
		_ult = 99
		var at := global_position + global_basis.z.normalized() * 0.9
		for k in 3: get_tree().create_timer(k * 0.07 + 0.001).timeout.connect(func(): _ring(at + Vector3(0, 0.04 + k * 0.02, 0), 2.6 + k * 1.3, Color(c, 0.95), 0.6))
		_ring(at + Vector3(0, 1.0, 0), 2.8, Color(c, 0.9), 0.4, true)
		_crack(at, c)
		_sparks(at + Vector3(0, 0.2, 0), Vector3(0, 1, 0), 70, c, 7.0, FAMILY[look.arms])
		_sparks(at + Vector3(0, 0.1, 0), Vector3(0, 1, 0), 36, Color(0.75, 0.68, 0.58), 4.5, "")
		_flash(at + Vector3(0, 1.2, 0), c, 12.0, 0.5)
		slammed.emit()

func _flash(at: Vector3, c: Color, e: float, secs: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = 9.0
	l.top_level = true
	add_child(l)
	l.global_position = at
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, secs).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)

func _fx_quad(size: Vector2, mode: float, c: Color, secs: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ult_fx.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", c)
	mi.material_override = m
	add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(x: float): m.set_shader_parameter("k", x), 0.0, 1.0, secs)
	tw.tween_callback(mi.queue_free)
	return mi

func _crack(at: Vector3, c: Color) -> void:   # 땅이 갈라지며 빛이 샌다
	_fx_quad(Vector2(5.2, 5.2), 0.0, c, 1.5).global_position = at + Vector3(0, 0.02, 0)

func _pillar(c: Color, secs: float) -> void:   # 기 모을 때 몸을 감고 오르는 빛
	for i in 2:
		var q := _fx_quad(Vector2(1.7, 2.6), 1.0, c, secs)
		q.global_basis = Basis(Vector3.UP, i * PI * 0.5 + 0.4) * Basis(Vector3(1, 0, 0), PI * 0.5)
		q.global_position = global_position + Vector3(0, 1.3, 0)

func guard() -> void:
	play(str(FAMILY.get(look.arms, "")) + "_guard" if FAMILY.has(look.arms) else "idle", 0.25)

func is_act(s: String) -> bool:
	return s in ONCE or s in REACT or (s.length() > 2 and s.substr(s.length() - 2) in ["_1", "_2", "_3"]) or s.ends_with("_stab") or s.ends_with("_chain") or s.begins_with("dg_") or s.begins_with("ult_")

## 날이 지나간 자리: 휘두르는 동안 날 두 점을 모아 얇은 빛 띠를 만든다
const TRAIL := {"blade": Color(0.85, 0.92, 1.0), "katana": Color(0.75, 0.88, 1.0), "dagger": Color(0.95, 0.95, 0.9), "shield": Color(1.0, 0.82, 0.58), "heavy": Color(1.0, 0.66, 0.36), "pole": Color(0.80, 1.0, 0.86)}
var trail: MeshInstance3D
var edge := [0.1, 0.8]
static var _path := {}
func _path_of(st: String) -> Array:
	if not _path.has(look.sex):
		var f := FileAccess.open(DIR + "swing_%s.json" % look.sex, FileAccess.READ)
		_path[look.sex] = JSON.parse_string(f.get_as_text())
	return (_path[look.sex] as Dictionary).get(st, [])

func _edge_at(p: Array, t: float, far: bool) -> Vector3:   # 60장/초 자료를 사이값까지 부드럽게
	var n: int = p.size() / 6
	var x := clampf(t * 60.0, 0.0, n - 1.001)
	var i := int(x)
	var pt := func(j: int) -> Vector3:
		var k := clampi(j, 0, n - 1) * 6
		var o := Vector3(p[k], p[k + 1], p[k + 2]) * 0.001
		return o + Vector3(p[k + 3], p[k + 4], p[k + 5]) * 0.001 * (float(edge[1]) if far else float(edge[0]))
	return (pt.call(i) as Vector3).cubic_interpolate(pt.call(i + 1), pt.call(i - 1), pt.call(i + 2), x - i)

func _trail(_d: float) -> void:
	if trail == null:
		trail = MeshInstance3D.new()
		trail.mesh = ImmediateMesh.new()
		trail.extra_cull_margin = 4.0
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/blade_trail.gdshader")
		trail.material_override = m
		add_child(trail)
	var im: ImmediateMesh = trail.mesh
	im.clear_surfaces()
	var fam: String = FAMILY.get(look.arms, "")
	if fam == "" or not is_act(_state): return
	var p := _path_of(_state)
	if p.is_empty(): return
	var g := 3 if _state.begins_with("ult_") else grade_of(rank)
	var life: float = [0.12, 0.17, 0.24][g - 1]
	var t := anim.current_animation_position
	var wins: Array = []
	if _state.ends_with("_chain"):
		for i in mini(chain_to, 10): wins.append([float(gait[_state].beats[i][1]) - 0.05, float(gait[_state].beats[i][2]) + 0.04])
	else: wins = [gait[_state].get("swing", [])]
	var tm: ShaderMaterial = trail.material_override
	tm.set_shader_parameter("tint", (TRAIL.get(fam, Color.WHITE) as Color).lerp(AURA.get(fam, Color.WHITE), [0.0, 0.45, 1.0][g - 1]))
	tm.set_shader_parameter("grade", float(g))
	for w in wins:
		if w.size() < 2: continue
		var a := maxf(t - life, float(w[0]))
		var b := minf(t, float(w[1]))
		if b - a < 0.012: continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := int(ceil((b - a) * 150.0)) + 1
		for i in n + 1:
			var x := lerpf(a, b, float(i) / n)
			var age := clampf((t - x) / life, 0.0, 1.0)
			for e in 2:
				im.surface_set_uv(Vector2(age, e))
				im.surface_add_vertex(_edge_at(p, x, e == 1))
		im.surface_end()
var blade_at: Node3D

## 숙련 등급별 타격 효과. 1 = 불꽃 몇 점, 2 = 불꽃 + 발밑 먼지 고리 + 잔상, 3 = 무기 고유 색의 큰 터짐
const AURA := {"blade": Color(0.42, 0.74, 1.0), "katana": Color(1.0, 0.36, 0.42), "dagger": Color(0.72, 0.45, 1.0), "shield": Color(1.0, 0.78, 0.32), "heavy": Color(1.0, 0.46, 0.14), "pole": Color(0.42, 1.0, 0.72)}
func _burst(n: int, last: bool) -> void:
	if blade_at == null or not is_inside_tree(): return
	var g := grade_of(rank)
	var fam: String = FAMILY.get(look.arms, "blade")
	var c: Color = Color(1.0, 0.86, 0.62).lerp(AURA[fam], [0.0, 0.5, 1.0][g - 1])
	var tip: Vector3 = blade_at.global_transform * Vector3(0, float(edge[1]) * 0.85, 0)
	var fw := global_basis.z.normalized()
	var big := last and n >= 3
	_sparks(tip, fw, [6, 14, 26][g - 1] * (2 if big else 1), c, [2.2, 3.2, 4.4][g - 1] * (1.4 if big else 1.0), fam if g == 3 else "")
	if g >= 2: _ring(global_position + fw * 0.5 + Vector3(0, 0.03, 0), [0.0, 0.9, 1.4][g - 1] * (1.7 if big else 1.0), Color(0.72, 0.64, 0.52, 0.5) if g == 2 else Color(c, 0.8), 0.45)
	if g >= 2 and (n % 2 == 0 or g == 3): _ghost(c, 0.16 if g == 2 else 0.30)
	if g == 3 and big:
		_ring(global_position + fw * 0.7 + Vector3(0, 0.9, 0), 1.9, c, 0.34, true)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 5.0
		l.omni_range = 6.0
		l.top_level = true
		add_child(l)
		l.global_position = tip
		create_tween().tween_property(l, "light_energy", 0.0, 0.30).set_ease(Tween.EASE_OUT)
		get_tree().create_timer(0.4).timeout.connect(l.queue_free)

func _sparks(at: Vector3, dir: Vector3, n: int, c: Color, v: float, fam: String) -> void:
	var p := CPUParticles3D.new()
	p.top_level = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = n
	p.lifetime = 0.42 if fam == "" else 0.75
	p.direction = dir + Vector3(0, 0.5, 0)
	p.spread = 62.0
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -5.5 if fam in ["", "heavy", "blade"] else (-1.2 if fam == "katana" else 0.6), 0)
	p.damping_min = 1.5
	p.damping_max = 4.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.angle_max = 360.0
	p.angular_velocity_max = 420.0 if fam == "katana" else 0.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(minf(1, c.r * 1.3 + 0.2), minf(1, c.g * 1.3 + 0.2), minf(1, c.b * 1.3 + 0.2), 1))
	ramp.set_color(1, Color(c, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = {"katana": Vector2(0.045, 0.030), "heavy": Vector2(0.030, 0.030), "pole": Vector2(0.012, 0.14)}.get(fam, Vector2(0.010, 0.075))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hit_spark.gdshader")
	m.set_shader_parameter("petal", 1.0 if fam == "katana" else 0.0)
	q.material = m
	p.mesh = q
	p.particle_flag_align_y = fam != "katana"
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)

func _ring(at: Vector3, r: float, c: Color, secs: float, stand := false) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	mi.mesh = pm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hit_ring.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("dust", 0.0 if stand or grade_of(rank) == 3 else 1.0)
	mi.material_override = m
	add_child(mi)
	mi.global_position = at
	mi.global_basis = (global_basis.orthonormalized() * Basis(Vector3(1, 0, 0), PI * 0.5) if stand else Basis.IDENTITY).scaled(Vector3.ONE * r)
	var tw := create_tween()
	tw.tween_method(func(x: float): m.set_shader_parameter("k", x), 0.0, 1.0, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(mi.queue_free)

## 잔상: 지금 자세를 굳혀 옅게 남긴다
func _ghost(c: Color, a: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/after_image.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("alpha", a)
	var h: Skeleton3D = skel.duplicate(0)
	h.top_level = true
	for ch in h.get_children():
		if ch is MeshInstance3D and ch.visible and not (str(ch.name) in ["eyes", "lashes", "brow", "brow2", "brow3", "brow4"]):
			ch.material_override = m
			(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			h.remove_child(ch)
			ch.queue_free()
	add_child(h)
	h.global_transform = skel.global_transform
	var tw := create_tween()
	tw.tween_method(func(x: float): m.set_shader_parameter("alpha", x), a, 0.0, 0.28)
	tw.tween_callback(h.queue_free)

## 손가락: 힘 뺀 손 / 자루를 쥔 손(든 것이 있거나 도구를 쓰는 동작)
const BOTH_HANDS := ["guard", "slash1", "slash2", "slash3", "thrust", "fish_cast", "fish_reel", "chop", "dig", "saw", "row", "sweep", "rope", "climb"]
const GRIP_R := {"rapier": 0.012, "cutlass": 0.013, "dagger": 0.011, "katana": 0.013, "hwando": 0.013, "dao": 0.013, "shamshir": 0.012, "talwar": 0.012, "axe": 0.015, "doubleaxe": 0.015, "mace": 0.015, "warhammer": 0.016, "spear": 0.0145, "staff": 0.0145, "crossbow": 0.0225, "shield": 0.013}
func grip() -> void:
	if skel == null: return
	var l: Array = ARMS[look.arms]
	var two: bool = l[3] == "bow"
	for i in 2:   # 0 = 오른손, 1 = 왼손
		var sd := "r" if i == 0 else "l"
		var thing := str(l[i])
		if i == 1 and two: thing = str(l[0])
		if i == 1 and FAMILY.get(look.arms, "") in ["katana", "heavy", "pole"] and _state.begins_with(str(FAMILY[look.arms])): thing = str(l[0])
		var tool: bool = _state in BOTH_HANDS or (_state == "hammer" and i == 0)
		var armed := thing != "" and thing != "astrolabe"
		var r: float = GRIP_R.get(thing, 0.0205 if ARM_GROUPS.gun.has(thing) else (0.0155 if armed else 0.015))
		if i == 1 and two: r = 0.0215
		var trigger: bool = i == 0 and (two or ARM_GROUPS.gun.has(thing))
		var fist: bool = thing == "" and not tool and _state in ["run", "sprint"]   # 뛸 때는 가볍게 쥔 주먹
		if fist: r = 0.007
		_fingers(sd, i == 0, armed or tool or fist, r, trigger, thing == "astrolabe")

## 한 손의 손가락. 손바닥 쪽을 뼈에서 구해 왼손·오른손이 저절로 갈린다.
## 쥘 때는 마디마다 자루에 닿을 때까지만 굽힌다. 안 쥘 때는 새끼로 갈수록 조금 더 굽은 힘 뺀 손.
func _fingers(sd: String, right: bool, hold: bool, r: float, trigger: bool, pinch: bool) -> void:
	var at := func(n: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(n + "_" + sd)).origin
	var hand: Vector3 = at.call("hand")
	var out: Vector3 = (at.call("index_01") - at.call("pinky_01")).normalized()   # 자루 = 손가락 마디 줄과 나란히
	var ax: Vector3 = at.call("middle_01") - hand
	ax = (ax - out * ax.dot(out)).normalized()
	var back: Vector3 = ax.cross(out) * (1.0 if right else -1.0)   # 손등
	var inn := -back                                              # 손바닥
	var c: Vector3 = hand + (at.call("middle_01") - hand) * 0.82 + inn * (r + 0.0115)   # 자루가 지나는 점, 방향 = out
	var loose := {"index": 0.24, "middle": 0.33, "ring": 0.40, "pinky": 0.46}
	var mid_dir: Vector3 = (at.call("middle_02") - at.call("middle_01")).normalized()
	for f in loose:
		var p: Array = [at.call(f + "_01"), at.call(f + "_02"), at.call(f + "_03")]
		p.append(p[2] + (p[2] - p[1]) * 0.85)
		var axes: Array = []
		for j in 3:   # 이 축으로 + 돌리면 손바닥 쪽
			var x: Vector3 = (p[j + 1] - p[j]).cross(inn).normalized()
			axes.append((x - ax * x.dot(ax)).normalized())
		var a: Array = [loose[f] * 0.8, loose[f] * 1.25, loose[f] * 0.9]
		if pinch: a = [0.55, 0.75, 0.45]
		if hold and r < 0.01: a = [1.20 + loose[f] * 0.2, 1.62, 0.95]   # 맨주먹
		elif hold:   # 세 마디가 함께 굽다가, 닿으면 끝마디만 마저 감는다
			var k := 0.30
			while k < 1.0 and _gap(p, axes, [1.30 * (k + 0.02), 1.55 * (k + 0.02), 0.95 * (k + 0.02)], c, out) > r + 0.0055:
				k += 0.02
			a = [1.30 * k, 1.55 * k, 0.95 * k]
			for j in [1, 2]:
				var lim: float = [0.0, 1.75, 1.05][j]
				while a[j] < lim:
					var b: Array = a.duplicate()
					b[j] += 0.03
					if _gap(p, axes, b, c, out) < r + 0.0045: break
					a = b
			if trigger and f == "index": a = [0.55, 0.85, 0.40]
		var near := Quaternion.IDENTITY   # 벌어진 손가락을 가운뎃손가락 쪽으로 모은다
		if not hold and f != "middle":
			var fd: Vector3 = (p[1] - p[0]).normalized()
			near = Quaternion.IDENTITY.slerp(Quaternion(fd, mid_dir), 0.75)
		for j in 3:
			var qj := Quaternion(axes[j], a[j])
			skel.set_bone_pose_rotation(skel.find_bone("%s_0%d_%s" % [f, j + 1, sd]), qj * near if j == 0 else qj)
	# 엄지: 자루를 사이에 두고 손가락 반대쪽에서 감싼다
	var t: Array = [at.call("thumb_01"), at.call("thumb_02"), at.call("thumb_03")]
	t.append(t[2] + (t[2] - t[1]) * 0.9)
	var tb := Basis.IDENTITY
	for j in 3:
		var seg2: Vector3 = tb * (t[j + 1] - t[j])
		var goal: Vector3 = (inn * 0.9 + ax * 0.25 + out * 0.35) if j == 0 else (ax * 0.85 + inn * 0.15 + out * 0.25)
		if pinch: goal = (ax * 0.8 + inn * 0.7)
		var turn2 := Quaternion.IDENTITY
		var full: float = seg2.angle_to(goal.normalized())
		var amt: float = [0.62, 0.55, 0.60][j] if hold else ([0.55, 0.40, 0.30][j] if pinch else [0.10, 0.10, 0.12][j])
		if full > 0.01:
			turn2 = Quaternion(tb.inverse() * seg2.cross(goal).normalized(), minf(full, amt))
		skel.set_bone_pose_rotation(skel.find_bone("thumb_0%d_%s" % [j + 1, sd]), turn2)
		tb = tb * Basis(turn2)

## 굽힌 손가락과 자루 중심선 사이의 가장 가까운 거리(첫 마디 시작은 뺀다)
func _gap(p: Array, axes: Array, a: Array, c: Vector3, d: Vector3) -> float:
	var turn := Basis.IDENTITY
	var pos: Vector3 = p[0]
	var m := 9.0
	for j in 3:
		turn = turn * Basis(axes[j], a[j])
		var seg: Vector3 = turn * (p[j + 1] - p[j])
		for q in ([0.6, 1.0] if j == 0 else [0.35, 0.7, 1.0]):
			m = minf(m, _off(pos + seg * q, c, d))
		pos += seg
	return m

func _off(p: Vector3, c: Vector3, d: Vector3) -> float:
	var v := p - c
	return (v - d * v.dot(d)).length()

## 실제 이동 속도에 맞춰 서기·걷기·달리기를 고르고 발놀림 빠르기를 맞춘다
func move(speed: float) -> void:
	if speed < 0.12:
		play("idle")
		anim.speed_scale = 1.0
		return
	var edge_speed := (float(gait.walk.speed) + float(gait.run.speed)) * 0.5
	var can_sprint := gait.has("sprint") and str(look.arms) == ""
	var s := "walk" if speed < edge_speed else ("run" if speed < 4.5 or not can_sprint else "sprint")
	# 이동 속도 자체·공격·피격 시간은 그대로. 경계 부근 모션만 유지해 불필요한 교차 전환을 막는다.
	if combat_motion:
		var band := minf(0.18, edge_speed * 0.08)
		if _state == "walk" and s == "run" and speed < edge_speed + band: s = "walk"
		elif _state == "run" and s == "walk" and speed > edge_speed - band: s = "run"
		if can_sprint:
			if _state == "run" and s == "sprint" and speed < 4.68: s = "run"
			elif _state == "sprint" and s == "run" and speed > 4.32: s = "sprint"
	var ph := -1.0
	if _state in ["walk", "run", "sprint"] and _state != s: ph = anim.current_animation_position / maxf(0.01, anim.current_animation_length)
	play(s, 0.3)
	if ph >= 0.0: anim.seek(ph * anim.current_animation_length)   # 같은 발에서 이어진다
	anim.speed_scale = clampf(speed / (float(gait[s].speed) * scale.x), 0.5, 1.8)


## 무기·도구: 손과 허리에 붙인다(tools/people/arms.py 가 만든 실물 크기, 원점 = 쥐는 곳, 날 = +Y)
func _arm() -> void:
	if tool_at: tool_at.queue_free()
	tool_at = null
	tool_now = ""
	for c in skel.get_children():
		if c is BoneAttachment3D:
			skel.remove_child(c)
			c.queue_free()
	var l: Array = ARMS[look.arms]
	for i in 3:
		if l[i] == "":
			continue
		var at := BoneAttachment3D.new()
		skel.add_child(at)
		at.bone_name = ["hand_r", "lowerarm_l" if l[i] == "shield" else "hand_l", "thigh_l"][i]
		var g: Node3D = (load(DIR + "arm_%s.glb" % l[i]) as PackedScene).instantiate()
		at.add_child(g)
		for m in g.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = _arm_mat(str(m.name), l[i])
		_pose(g, str(l[i]), i)
		if i == 0:
			blade_at = g
			var top := 0.1
			for m in g.find_children("*", "MeshInstance3D", true, false):
				top = maxf(top, (m as MeshInstance3D).get_aabb().end.y)
			edge = [top * (0.30 if FAMILY.get(l[i], "") in ["blade", "katana", "dagger"] else 0.72), top]

## 손때 묻은 무기 재질(shaders/arm_worn.gdshader). 총은 총구와 약실이 그을렸다
const ARM_SOOT := {"matchlock_musket": [1.095, 0.13], "tanegashima": [1.055, 0.13], "flintlock_musket": [1.155, 0.13], "wheellock_pistol": [0.475, 0.12], "flintlock_pistol": [0.345, 0.11], "ottoman_kubur": [0.395, 0.11]}
static var _arm_mats := {}
static func worn(k: String, arm := "") -> Material:
	var key := k + (arm if ARM_SOOT.has(arm) else "")
	if _arm_mats.has(key): return _arm_mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/arm_worn.gdshader")
	m.set_shader_parameter("wood", load("res://assets/env/one_wood.webp"))
	m.set_shader_parameter("kind", {"steel": 1, "iron": 2, "brass": 3}.get(k, 0))
	m.set_shader_parameter("base", {"steel": Color(0.50, 0.505, 0.51), "iron": Color(0.27, 0.262, 0.25), "brass": Color(0.44, 0.315, 0.15)}.get(k, Color(0.29, 0.178, 0.10)))
	if ARM_SOOT.has(arm):
		m.set_shader_parameter("soot_y", ARM_SOOT[arm][0])
		m.set_shader_parameter("soot_y2", ARM_SOOT[arm][1])
	_arm_mats[key] = m
	return m

func _arm_mat(k: String, arm := "") -> Material:
	match k:
		"grip": return fabric("leather", Color(0.10, 0.05, 0.03), 1.0)
		"horn": return fabric("satin", Color(0.13, 0.065, 0.03), 0.5)
		"rope": return fabric("linen", Color(0.45, 0.38, 0.26), 1.0)
		"straw": return fabric("linen", Color(0.40, 0.29, 0.13), 2.0)
	return worn(k, arm)

func _pose(g: Node3D, k: String, slot: int) -> void:
	var sd := "r" if slot == 0 else "l"
	var arch: bool = ARM_GROUPS.bow.has(k) and k != "crossbow"
	var hand := skel.get_bone_global_rest(skel.find_bone("hand_" + sd)).origin
	var mid := skel.get_bone_global_rest(skel.find_bone("middle_01_" + sd)).origin
	var out: Vector3 = (skel.get_bone_global_rest(skel.find_bone("index_01_" + sd)).origin - skel.get_bone_global_rest(skel.find_bone("pinky_01_" + sd)).origin).normalized()
	if slot == 2:   # 허리 왼쪽에 비스듬히
		g.basis = Basis(Vector3(1, 0, 0), -2.62) * Basis(Vector3(0, 1, 0), PI * 0.5)
		g.position = Vector3(0.13, 0.075, 0.03)
		return
	var ax := mid - hand                          # 손목 → 손가락
	ax = (ax - out * ax.dot(out)).normalized()    # out = 엄지 쪽 = 날이 나가는 쪽
	var palm := ax.cross(out).normalized() * (1.0 if slot == 0 else -1.0)
	if k == "shield":
		var fore := skel.get_bone_global_rest(skel.find_bone("lowerarm_l")).origin
		var fx := (hand - fore).normalized()
		var nz := (Vector3(1, 0, 0) - fx * fx.x).normalized()
		g.basis = Basis(nz.cross(fx) * -1.0, fx, nz).orthonormalized()
		g.position = fx * (hand - fore).length() * 0.62 + nz * 0.055
		return
	var up := out if k != "astrolabe" else -ax   # 자루는 손가락과 직각으로 쥔다
	var xx := up.cross(palm).normalized()
	g.basis = Basis(xx, up, xx.cross(up)).orthonormalized()
	var rr: float = GRIP_R.get(k, 0.0205 if ARM_GROUPS.gun.has(k) else 0.0155)
	g.position = (mid - hand) * 0.82 + palm * -(rr + 0.0115) + up * float(SLIDE.get(k, 0.0))
	if k == "astrolabe":
		g.position = mid - hand + ax * 0.045
	if arch:   # 시위가 몸 쪽으로 오게
		g.basis = Basis(ax * -1.0, up, (ax * -1.0).cross(up)).orthonormalized()

