extends RefCounted
## Roblox 원본 Specialties.Origins / Weapons.originWeapon / originSidearm.
## 시작 출신은 중막의 Post.family (여섯 집안 이야기)와 별개다.
## 원본의 장비는 기본 장비이며 소유/독점 권한을 뜻하지 않는다. 전문 스킬은 원본에서 별도 전문 레벨로 열린다.
const ORDER := ["farmer", "noble", "merchant", "sailor", "soldier", "scholar", "cook", "doctor", "craftsman", "clergy"]
const DEFAULT := "merchant"
const DATA := {
	"farmer": {"coins": 0, "fame": 0, "supplies": 15, "perk": {"healMult": 0.08}, "primary": "axe", "secondary": "bow"},
	"noble": {"coins": 400, "fame": 12, "supplies": 0, "perk": {}, "primary": "sword", "secondary": "crossbow"},
	"merchant": {"coins": 100, "fame": 0, "supplies": 0, "perk": {"sellBonus": 0.04}, "primary": "dagger", "secondary": "bow"},
	"sailor": {"coins": 0, "fame": 0, "supplies": 0, "perk": {"speedMult": 0.04}, "primary": "sword", "secondary": "bow"},
	"soldier": {"coins": 0, "fame": 0, "supplies": 0, "perk": {"cannonMult": 0.08}, "primary": "crossbow", "secondary": "sword"},
	"scholar": {"coins": 0, "fame": 5, "supplies": 0, "perk": {"discoverFields": ["Botany", "Zoology", "Geography"], "discoverBonus": 0.10}, "primary": "bow", "secondary": "dagger"},
	"cook": {"coins": 0, "fame": 0, "supplies": 25, "perk": {"healMult": 0.10}, "primary": "dagger", "secondary": "bow"},
	"doctor": {"coins": 0, "fame": 0, "supplies": 0, "perk": {"healMult": 0.20}, "primary": "mace", "secondary": "bow"},
	"craftsman": {"coins": 150, "fame": 0, "supplies": 0, "perk": {"speedMult": 0.02, "cannonMult": 0.03}, "primary": "mace", "secondary": "crossbow"},
	"clergy": {"coins": 0, "fame": 8, "supplies": 0, "perk": {"healMult": 0.08}, "primary": "fist", "secondary": "bow"},
}
static func valid(id: String) -> bool: return DATA.has(id)
static func get_info(id: String) -> Dictionary: return DATA.get(id, {})
static func name_of(id: String) -> String:
	return L.t("FO_NAME_" + id.to_upper()) if valid(id) else L.t("FO_NONE")
static func benefit(id: String) -> String:
	return L.t("FO_PERK_" + id.to_upper()) if valid(id) else L.t("FO_NONE")
static func gear(id: String, year_: int) -> Array:
	if not valid(id): return []
	var o: Dictionary = DATA[id]
	return ["flintlock_musket" if id == "soldier" and year_ >= 1680 else str(o.primary), str(o.secondary)]
static func gear_name(id: String) -> String:
	if id in ["sword", "bow", "axe", "mace", "fist"]: return L.t("FO_GEAR_" + id.to_upper())
	return L.t("HR_W_" + id.to_upper())
static func visual(id: String, nation: String, year_: int) -> String:
	# Only existing Godot visual aliases; this does not create inventory or change combat stats.
	var H = load("res://scripts/human.gd")
	var arm := id
	match id:
		"sword": arm = H.NATION_SWORD.get(nation, "rapier")
		"bow": arm = H.NATION_BOW.get(nation, "english_longbow")
		"fist": arm = ""
	if not H.ARMS.has(arm) or int(H.ARMS[arm][4]) > year_: return ""
	return arm

static func perk(id: String, key: String, field := "", fields_key := "") -> float:
	var p: Dictionary = get_info(id).get("perk", {})
	if not p.has(key) or (field != "" and not (p.get(fields_key) is Array and p[fields_key].has(field))): return 0.0
	return float(p[key])
