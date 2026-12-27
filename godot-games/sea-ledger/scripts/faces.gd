extends RefCounted
## 얼굴 분류표(data/portraits.json, tools/portraits.py): hero 주인공 · crew 동료 · cast 나라별 주역 · npc 항구 인물(문화권·직업·성별·나이).
## 같은 이름은 어디서나 같은 얼굴이 나온다.

const DIR := "res://assets/portraits/"      # 옛 그림: 액자·벽보·앨범에만 쓴다
const DIR3 := "res://assets/portraits3d/"  # 게임 속 3D 인물을 찍은 얼굴(tools/people/booth.gd, 누구인지는 scripts/persona.gd)
const CAST := {"mentor": 0, "creditor": 1, "rival": 2, "keeper": 3}
const CULTURE := {"americas": "new_world", "mediterranean": "europe", "north_sea": "europe", "atlantic_europe": "europe", "red_sea": "middle_east", "south_asia": "middle_east",
	"southeast_asia": "east_asia", "east_asia": "east_asia", "west_africa": "africa", "east_africa": "africa"}
# 이름에 든 말 → 직업
const JOB := [["사제", "rel"], ["신부", "rel"], ["수사", "rel"], ["수도사", "rel"], ["승려", "rel"], ["주지", "rel"], ["순례", "rel"], ["현자", "sch"], ["학자", "sch"], ["학회", "sch"], ["서기", "sch"], ["기록", "sch"], ["공증", "sch"], ["통역", "sch"], ["교관", "nav"], ["지도", "sch"], ["인쇄", "art"],
	["항해", "nav"], ["도선", "nav"], ["선장", "nav"], ["사략", "nav"], ["해적", "nav"], ["선원", "wrk"], ["뱃", "nav"], ["등대", "nav"], ["길잡이", "nav"], ["안내", "nav"], ["선주", "mer"],
	["상인", "mer"], ["장수", "mer"], ["중개", "mer"], ["무역", "mer"], ["환전", "mer"], ["보석", "mer"], ["목재상", "mer"], ["행상", "mer"], ["대표", "mer"], ["길드", "mer"],
	["총독", "nob"], ["귀족", "nob"], ["관리", "nob"], ["사자", "nob"], ["후원", "nob"], ["상관", "nob"], ["감독", "nob"], ["밀사", "nob"], ["수집", "nob"], ["직원", "sch"], ["장로", "nob"],
	["기사", "mil"], ["포병", "mil"], ["경비", "mil"], ["요새", "mil"], ["무사", "mil"], ["파수", "mil"], ["의사", "med"], ["정원", "bot"], ["배우", "mus"],
	["장인", "art"], ["직공", "art"], ["목수", "art"], ["대장장이", "art"], ["주조", "art"], ["석공", "art"], ["도공", "art"], ["세공", "art"], ["조선공", "art"], ["농장주", "mer"], ["농부", "wrk"]]

static var _d: Dictionary = {}
static var _names: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/portraits.json", FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text()) if f else {"hero": {}, "crew": {}, "cast": {}, "npc": []}
		for c in GameState.Saga.data().companions:
			_names[str(c.name)] = str(_d.crew.get(str(c.id), ""))
	return _d


## 옛 유화 초상
static func painting(f: String) -> Texture2D:
	return load(DIR + f) as Texture2D if f != "" and ResourceLoader.exists(DIR + f) else null

static func _tex(f: String) -> Texture2D:
	if f != "" and ResourceLoader.exists(DIR3 + f): return load(DIR3 + f) as Texture2D
	return load(DIR + f) as Texture2D if f != "" and ResourceLoader.exists(DIR + f) else null


static func heroes(nid: String) -> Array:
	return data().hero.get(nid, [])

static func hero() -> Texture2D:
	var mine: Texture2D = load("res://scripts/captain_look.gd").portrait   # 꾸민 선장의 사진
	if mine != null and not GameState.saga.get("look", {}).is_empty(): return mine
	var a: Array = heroes(GameState.nation_id)
	return _tex(str(a[clampi(int(GameState.saga.get("face", 0)), 0, a.size() - 1)])) if not a.is_empty() else null

static func crew(id: String) -> Texture2D:
	return _tex(str(data().crew.get(id, "")))

static func cast(role: String, nid := "") -> Texture2D:
	var a: Array = data().cast.get(nid if nid != "" else GameState.nation_id, [])
	return _tex(str(a[CAST[role]])) if CAST.has(role) and a.size() == 4 else null


## 항구 인물: 정해진 인물이면 그 얼굴, 아니면 문화권·직업·성별·나이에 맞는 얼굴 중 이름으로 고정
static func npc(name: String, pid: String, words := "") -> Texture2D:
	data()
	if _names.get(name, "") != "":
		return _tex(_names[name])
	var n: Dictionary = GameState.Saga.nation()
	for role in CAST:
		if name.begins_with(str(n.get(role, "?"))) and not name.contains("심부름꾼"):
			return cast(role)
	var region := ""
	var f := FileAccess.open("res://data/port_regions.json", FileAccess.READ)
	if _regions.is_empty() and f:
		var g := FileAccess.open("res://data/port_kits.json", FileAccess.READ)
		var kits: Dictionary = (JSON.parse_string(g.get_as_text()) as Dictionary).get("kits", {}) if g else {}
		for k in kits:
			_regions[k] = str(kits[k].get("region", ""))
	region = _regions.get(pid, "mediterranean")
	var cul: String = CULTURE.get(region, "europe")
	if pid in ["tahiti", "sydney", "auckland", "hobart"]:
		cul = "oceania"
	if pid == "cape_town" or name.contains("포르투갈") or name.contains("스페인") or name.contains("총독"):
		cul = "europe"
	var job := "wrk"
	for r in JOB:
		if name.contains(r[0]):
			job = r[1]
			break
	var sex := "f" if words.contains("그녀") or words.contains("여인") or words.contains("노파") else "m"
	var old := ["늙은", "노학자", "장로", "옛 ", "퇴역", "주지", "현자"].any(func(w): return name.contains(w))
	var best: Array = []
	var top := -1
	for p in _d.npc:
		if str(p.c) != cul:
			continue
		var s := (8 if str(p.j) == job else 0) + (4 if str(p.s) == sex else 0) + (2 if (str(p.a) == "o") == old else 0)
		if s > top:
			top = s
			best = []
		if s == top:
			best.append(str(p.f))
	return _tex(best[absi((name + pid).hash()) % best.size()]) if not best.is_empty() else null

static var _regions: Dictionary = {}
