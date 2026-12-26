extends RefCounted
## 인물 도감: 초상 이름(hero/… crew/… npc/…) → 3D 겉모습. 대화창 얼굴과 돌아다니는 몸이 같은 사람이 되게 한다. 겉모습만 다룬다.
const Human = preload("res://scripts/human.gd")
const HERO_F := {"malabar": [1, 3, 5]}
const NATIONS := {"europe": ["portugal", "spain", "england", "netherlands", "france", "venice", "denmark", "sweden"], "middle_east": ["ottoman", "ottoman", "malabar"], "east_asia": ["china", "korea", "japan"],
	"africa": ["swahili"], "new_world": ["new_spain"], "oceania": ["malabar"]}
# 이름난 동료: [나라, 성별, 머리, 머리빛, 수염, 나이, 옷, 모자]
const CREW := {
	"c_merian": ["netherlands", "f", "braid01", "brown", "", 0.45, "wife", "coif"], "c_halley": ["england", "m", "long01", "brown", "", 0.25, "merchant", ""],
	"c_leeuwenhoek": ["netherlands", "m", "long01", "chestnut", "mous", 0.5, "merchant", ""], "c_linnaeus": ["sweden", "m", "short02", "brown", "", 0.4, "voyager", "wide"],
	"c_boyle": ["england", "m", "long01", "chestnut", "", 0.35, "merchant", ""], "c_newton": ["england", "m", "long01", "gray", "", 0.55, "voyager", ""],
	"c_huygens": ["netherlands", "m", "long01", "dark", "mous", 0.3, "merchant", ""], "c_harrison": ["england", "m", "short01", "gray", "", 0.75, "voyager", ""],
	"c_banks": ["england", "m", "short04", "brown", "", 0.15, "voyager", ""], "c_lind": ["england", "m", "ponytail01", "gray", "", 0.4, "voyager", ""],
	"c_wren": ["england", "m", "long01", "brown", "", 0.35, "merchant", "beret"], "c_franklin": ["england", "m", "long01", "gray", "", 0.8, "voyager", ""],
	"c_galileo": ["venice", "m", "short01", "gray", "full", 0.85, "merchant", "cap"], "c_papin": ["france", "m", "ponytail01", "dark", "goat", 0.3, "voyager", ""],
	"t_priest": ["portugal", "m", "short01", "gray", "", 0.65, "caftan", ""], "t_nun": ["portugal", "f", "bob01", "dark", "", 0.3, "wife", "veil"],
	"t_monk": ["japan", "m", "", "black", "", 0.4, "ming_work", ""], "t_bhikkhuni": ["korea", "f", "sohatsu", "black", "", 0.35, "joseon_work", "veil"],
	"t_scribe": ["ottoman", "m", "short02", "black", "full", 0.45, "caftan", "turban"], "t_pilgrim": ["ottoman", "m", "short02", "gray", "long", 0.6, "kurta", "cap"],
	"t_navigator": ["venice", "m", "short04", "dark", "goat", 0.25, "voyager", "beret"], "t_gunner": ["spain", "f", "ponytail01", "dark", "", 0.1, "pirate", "bandana"],
	"t_purser": ["netherlands", "m", "short02", "blond", "mous", 0.35, "merchant", "beret"], "t_surgeon": ["venice", "f", "braid01", "chestnut", "", 0.2, "hunter", ""],
	"t_helmsman": ["spain", "m", "ponytail01", "black", "full", 0.3, "sailor", "bandana"], "t_mate": ["france", "f", "ponytail01", "brown", "", 0.15, "voyager", "wide"],
	"t_boatswain": ["portugal", "m", "short01", "dark", "full", 0.5, "pirate", ""], "t_master_gunner": ["spain", "f", "short02", "dark", "", 0.4, "hunter", "knit"],
	"h_england": ["england", "f", "braid01", "chestnut", "", 0.1, "voyager", ""], "h_netherlands": ["netherlands", "m", "short04", "blond", "goat", 0.2, "merchant", "wide"],
	"h_france": ["france", "f", "long01", "brown", "", 0.1, "voyager", "beret"], "h_ottoman": ["ottoman", "f", "long01", "black", "", 0.1, "caftan", "veil"],
	"h_swahili": ["swahili", "m", "short01", "black", "goat", 0.2, "kurta", "turban"], "h_malabar": ["malabar", "m", "short02", "black", "mous", 0.2, "lungi", "turban"],
	"h_japan": ["japan", "f", "suihatsu", "black", "", 0.0, "edo", ""], "h_new_spain": ["new_spain", "m", "short04", "black", "mous", 0.35, "hunter", "wide"],
	"h_portugal": ["portugal", "f", "ponytail01", "dark", "", 0.0, "voyager", "beret"], "n_japan": ["japan", "m", "chonmage", "black", "", 0.25, "edo", ""],
	"n_china": ["china", "m", "ming", "black", "wisp", 0.2, "ming_work", ""], "n_korea": ["korea", "m", "sangtu", "black", "wisp", 0.25, "joseon", ""]}
static var _npc: Dictionary = {}


static func id_of(f: String) -> String:
	return f.get_file().get_basename()

## f = 초상 파일 이름. 같은 이름은 언제나 같은 사람.
static func look(f: String) -> Dictionary:
	var id := id_of(f)
	var r := RandomNumberGenerator.new()
	r.seed = hash(f)
	if f.begins_with("hero/"): return _hero(id.left(id.rfind("_")), int(id.get_slice("_", id.get_slice_count("_") - 1)), r)
	if CREW.has(id):
		var q: Array = CREW[id]
		var l := _of(q[0], q[1], r)
		l.merge({"hair": q[2], "hair_col": q[3], "beard": q[4], "age": q[5], "outfit": q[6], "hat": q[7]}, true)
		return l
	if f.begins_with("crew/"):
		var nid := id.get_slice("_", 1) if not id.ends_with("new_spain") else "new_spain"
		var l2 := _of(nid if Human.NATION.has(nid) else "portugal", "m", r)
		l2.outfit = {"swahili": "kurta", "malabar": "lungi", "ottoman": "caftan"}.get(nid, "sailor")
		l2.beard = ["full", "mous", "goat"][r.randi() % 3]
		return l2
	return _towns(f, id, r)

static func _of(nid: String, sex: String, r: RandomNumberGenerator) -> Dictionary:
	var b: Dictionary = Human.DEFAULT.duplicate(true)
	b.sex = sex
	var l: Dictionary = Human.nation_look(nid, b)
	Human.nation_face(l, nid, r.randi() % 24, r)
	l.build = r.randf_range(-0.3, 0.4)
	l.skin = clampi(int(l.skin) + r.randi_range(-1, 1), 0, 7)
	return l

## 주인공 여섯: 나라마다 얼굴본·머리·옷이 모두 다르다
static func _hero(nid: String, i: int, r: RandomNumberGenerator) -> Dictionary:
	var sex := "f" if i in HERO_F.get(nid, [1, 2, 3]) else "m"
	var b: Dictionary = Human.DEFAULT.duplicate(true)
	b.sex = sex
	var l: Dictionary = Human.nation_look(nid, b)
	Human.nation_face(l, nid, i - 1)
	l.age = [0.0, 0.1, 0.35, 0.05, 0.3, 0.55][i - 1]
	l.build = [-0.1, 0.1, -0.2, -0.15, 0.25, 0.1][i - 1]
	l.strong = [0.1, 0.1, 0.35, 0.3, 0.6, 0.45][i - 1]
	var east: bool = l.type == "east_asia"
	if not east:
		l.hair = (["braid01", "long01", "ponytail01", "short04", "short02", "ponytail01"])[i - 1] if sex == ("f" if i < 4 else "m") else Human.HAIRS[sex][i % 3]
		if i in [2, 4]: l.hat = ""
	else:
		l.outfit = {"korea": "joseon", "china": "ming", "japan": "edo"}[nid]
		l.hat = ""
		l.acc = []
		l.dye = {}
	return l

static func _towns(f: String, id: String, r: RandomNumberGenerator) -> Dictionary:
	if _npc.is_empty():
		var d: Dictionary = load("res://scripts/faces.gd").data()
		for q in d.npc: _npc[str(q.f)] = q
		for nid in d.cast:
			for c in d.cast[nid]:
				if _npc.has(str(c)) and not _npc[str(c)].has("n"): _npc[str(c)]["n"] = nid
	var e: Dictionary = _npc.get(f, {"c": "europe", "j": "wrk", "s": "m", "a": "m"})
	var pool: Array = NATIONS.get(str(e.c), NATIONS.europe)
	if id.contains("_med_"): pool = ["portugal", "spain", "venice"]
	var nid2: String = str(e.get("n", pool[r.randi() % pool.size()]))
	var job := str(e.j)
	var l: Dictionary
	if job in ["wrk", "art", "bot", "mus", "med"]:   # 일하는 사람은 항구 주민 차림표에서
		var pf = load("res://scripts/port_folk.gd").new()
		pf.kin = "se_asia" if str(e.c) == "oceania" else nid2
		pf.rng.seed = r.seed
		pf.hero = {}
		for t in 12:
			l = pf.look(t, "talk")
			if str(l.sex) == str(e.s): break
		pf.free()
	else:
		l = _of(nid2, str(e.s), r)
		if false: l.beard = (["wisp", "goat", ""] if l.type == "east_asia" else ["full", "mous", "goat", "full"])[r.randi() % (3 if l.type == "east_asia" else 4)]
		if l.type != "east_asia": l.hair = Human.HAIRS[l.sex][r.randi() % (5 if l.sex == "m" else 3)]
		if job == "mil": l.outfit = "soldier"
		elif job == "nav" and l.type in ["med", "north"]: l.outfit = ["voyager", "pirate", "hunter"][r.randi() % 3]
		elif job == "rel" and l.type in ["med", "north"]: l.outfit = "caftan"
		elif l.type == "east_asia": l.outfit = {"korea": "joseon", "china": "ming", "japan": "edo"}[nid2]
	l.age = {"y": r.randf_range(0.0, 0.15), "m": r.randf_range(0.25, 0.55), "o": r.randf_range(0.75, 1.0)}.get(str(e.a), 0.3)
	if str(e.a) == "o": l.hair_col = "gray"
	l.arms = ""
	return l
