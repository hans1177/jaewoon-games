extends RefCounted
## 배마다 다른 손맛: 대포 종류·고유 기술·돛과 노. 원판 NavalBattle(NC·SHIP_CANNON·SKILLS)와 Ships.trait 에서 그대로 가른다.
# 대포: 사거리(스터드)·나는 시간·포물선 높이·탄 크기·재장전
const GUN := {"swivel": [95.0, 0.34, 5.0, 1.0, 0.8], "demi": [140.0, 0.5, 14.0, 1.5, 1.15], "culverin": [200.0, 0.8, 24.0, 1.7, 1.5], "mortar": [130.0, 1.0, 42.0, 2.2, 2.0]}
const SHIP_GUN := {"caravel": "swivel", "fluyt": "swivel", "galley": "demi", "xebec": "demi", "frigate": "culverin", "galleon": "mortar"}

# 장난감처럼 각진 모델 11척은 새 모델이 올 때까지 같은 갈래의 좋은 배가 대신 선다(docs/ART_REQUESTS.md)
const STAND_IN := {"ship-pirate-small": "bermuda_sloop", "brigantine": "atlantic_brigantine", "privateer": "atlantic_brigantine", "corvette": "chesapeake_schooner", "east_indiaman": "galleon", "fluyt": "cog", "galley": "chola_warship",
	"junk": "treasure_ship", "xebec": "pattamar", "frigate": "carrack"}

static func model(id: String) -> String:
	var p := "res://assets/ships/%s.glb" % str(STAND_IN.get(id, id))
	return p if ResourceLoader.exists(p) else "res://assets/ships/carrack-v5.glb"

static func def(id: String) -> Dictionary:
	return GameState.data.get("Ships", {}).get(id, {})

static func perk(id: String, k: String) -> float:
	var t: Variant = def(id).get("trait")
	return float(t.get(k, 0.0)) if t is Dictionary else 0.0

static func gun(id: String) -> String:
	return SHIP_GUN.get(id, "demi")

## 고유 기술 하나: {id, cd, dur, name}
static func special(id: String) -> Dictionary:
	var rowed: bool = def(id).get("rowed", false) == true
	if perk(id, "melee") >= 0.08 or id in ["galley", "kadirga", "privateer", "xebec"]:
		return {"id": "dash", "cd": 22.0, "dur": 2.6, "name": "SF_IRON_DASH" if id == "geobukseon" else ("SF_OAR_DASH" if rowed else "SF_DASH")}
	if perk(id, "cargoGuard") >= 0.08 or id in ["ironclad_frigate", "panokseon", "junk"]:
		return {"id": "guard", "cd": 32.0, "dur": 2.0, "name": "SF_IRON_GUARD" if id == "ironclad_frigate" else ("SF_SHIELD_DECK" if id == "panokseon" else ("SF_HOLD_GUARD" if perk(id, "cargoGuard") >= 0.08 else "SF_GUARD"))}
	if perk(id, "evade") > 0.0 or perk(id, "sail") >= 0.10 or perk(id, "explore") >= 0.08 or id in ["corvette", "brigantine"]:
		return {"id": "evade", "cd": 16.0, "dur": 4.0, "name": "SF_MIST" if id in ["mist_seeker", "flying_dutchman"] else ("SF_OAR_EVADE" if rowed else ("SF_WIND_EVADE" if perk(id, "wind") >= 0.08 else "SF_EVADE"))}
	return {"id": "rapid", "cd": 20.0, "dur": 6.0, "name": {"ship_of_line": "SF_LINE", "galleon": "SF_GALLEON", "frigate": "SF_FRIGATE"}.get(id, "SF_FOCUS" if perk(id, "cannon") >= 0.08 else "SF_RAPID")}

## 바람이 배 속도에 주는 배수. c = 배 방향과 바람 방향의 일치(-1~1). 노 젓는 배는 바람에 잃지 않고, 바람 특성은 원판 Sailing 식대로
static func wind(id: String, c: float) -> float:
	var w := 1.0 + c * 0.32
	w += absf(w - 1.0) * perk(id, "wind")
	return maxf(1.0, w) if def(id).get("rowed", false) == true else w

## 화면 크기(원판: 24 + 선체 × 0.08, 26~44). 큰 배는 크게, 작은 배는 작게
static func length(id: String) -> float:
	return clampf(24.0 + float(def(id).get("hull", 125)) * 0.08, 26.0, 44.0)

## 도는 빠르기: 큰 배일수록 굼뜨고, 노 젓는 배는 제자리에서도 돈다(화면 조작감)
static func turn(id: String) -> float:
	return 0.55 * clampf(34.0 / length(id), 0.75, 1.30) * (1.25 if def(id).get("rowed", false) == true else 1.0)

static func line(id: String) -> String:
	var t: Variant = def(id).get("trait")
	var parts: Array = []
	if t is Dictionary:
		for k in ["cannon", "melee", "sail", "wind", "long", "cargo", "storm", "shallow", "evade", "cargoGuard", "tariff", "explore", "repair", "supplies"]:
			var v := float(t.get(k, 0.0))
			if v != 0.0:
				parts.append(L.t("ST_" + k.to_upper()) + " %+d%%" % roundi(v * 100.0))
	parts.append(L.t("SG_" + gun(id).to_upper()))
	parts.append(L.t(special(id).name))
	if def(id).get("rowed", false) == true:
		parts.append(L.t("ST_ROWED"))
	return " · ".join(parts)
