extends RefCounted
## 서막의 마을 한 바퀴 「그날 밤」: 여덟 이웃의 일을 거들며 배가 불탄 밤의 단서를 모은다(data/village.json, 원고 = tools/village_data.py).
## 배우는 동안에는 물건·돈·기록이 생기지 않는다. 저장 = saga.village {on, at, got}. 새로 시작한 이야기에서만 켜진다.
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/village.json"))
	return _d

static func st() -> Dictionary:
	var v: Variant = GameState.saga.get("village", {})
	return v if v is Dictionary else {}

static func begin() -> void:
	GameState.saga["village"] = {"on": true, "at": 0, "got": {}}
	GameState.save_game()

static func live() -> bool: return bool(st().get("on", false))
static func at() -> int: return clampi(int(st().get("at", 0)), 0, steps().size())
static func steps() -> Array: return data().steps
static func got(id: String) -> bool: return bool(st().get("got", {}).get(id, false))

static func learn(id: String, really: bool) -> void:   # 거들었으면 단서가 남고, 건너뛰면 칸만 넘어간다
	if really: st().got[id] = true
	st()["at"] = at() + 1
	GameState.save_game()

static func leave() -> void:
	st()["on"] = false
	GameState.save_game()

## 이름 + 조사: {mentor}가 → "주앙 페레이라가", "한스 빙에가", "토머스 레인이"
static func say(ko: String) -> String:
	var s: String = GameState.Post.tr_(ko)
	var n: Dictionary = GameState.Saga.nation()
	if L.lang == "ko":
		for k in ["mentor", "ship", "keeper", "creditor", "rival", "keepsake"]:
			var v := str(n.get(k, ""))
			var c := v.unicode_at(v.length() - 1) if v != "" else 0
			var end := c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0
			for j in [["가", "이", "가"], ["를", "을", "를"], ["는", "은", "는"], ["와", "과", "와"]]:
				s = s.replace("{%s}%s" % [k, j[0]], v + (j[1] if end else j[2]))
	return GameState.Saga.fill(s)

static func ui(k: String) -> String: return say(str(data().ui[k]))

static func face(id: String) -> Texture2D:
	var l: String = load("res://scripts/album.gd").land_of(GameState.port_id)
	var c := "east_asia" if l in ["east_asia", "southeast_asia"] else l
	if str(GameState.port(GameState.port_id).get("country", "")) == "malabar": c = "middle_east"
	for p in ["res://assets/portraits/village/%s_%s.webp" % [c, id], "res://assets/portraits/npc/%s.webp" % str(data().faces.get(c, data().faces.europe).get(id, ""))]:
		if ResourceLoader.exists(p): return load(p)
	return null

## 이야기 장면으로: after = 거든 뒤
static func scene(step: Dictionary, after: bool) -> Dictionary:
	var F = load("res://scripts/faces.gd")
	var n: Dictionary = GameState.Saga.nation()
	var pages: Array = []
	for p in step["after" if after else "before"]:
		var q := {"text": say(str(p.text)), "who": "", "face": null, "mood": str(step.get("mood", "calm"))}
		if str(p.who) == "npc":
			q.who = say(str(step.who[0]))
			q.role = say(str(step.place))
			q.face = face(str(step.id))
		elif str(p.who) != "":
			q.who = str(n.get(p.who, ""))
			q.face = F.cast(str(p.who))
		for k in ["sfx", "cine"]:
			if p.has(k): q[k] = p[k]
		pages.append(q)
	return {"title": say(str(step.title)), "chapter": ui("book"), "mood": str(step.get("mood", "calm")), "cine": "port", "pages": pages, "choices": [], "last": ui("go") if not after else L.t("OK")}

static func farewell() -> Dictionary:
	var e: Dictionary = data().end
	var s := scene({"before": e.pages, "who": ["", "", ""], "title": e.title, "place": "", "mood": e.mood}, false)
	s["cine"] = "farewell"
	s["chapter"] = L.t("VL_DAWN")
	s["last"] = L.t("OP_SAIL")
	return s

## 거드는 일: [화면 스크립트, open 에 줄 것]
static func job(id: String) -> Array:
	var Lf = GameState.Life
	var none := func() -> Array: return ["", {}]
	match id:
		"catch":
			var h: Dictionary = Lf.here()
			return ["fishing_view", {"seed": 1, "schools": [3, 3, 4], "sea": h.sea, "kinds": h.kinds, "duration": 75.0, "lesson": true}]
		"hunt":
			var l: Array = Lf.here().common.filter(Lf.has_beast)
			for q in ["deer", "rabbit", "boar"]:
				if l.is_empty() and Lf.data().species.has(q) and Lf.has_beast(q): l = [q]
			return ["hunt_view", {"ground": Lf.here().ground, "spawns": range(5).map(func(i): return l[i % l.size()]), "duration": 90.0, "lesson": true}]
		"cook":
			return ["work_view", {"kind": "cook", "good": "", "ings": ["fish", "salt"], "title": L.t("VL_J_COOK"), "life": "cook", "lesson": 5, "done": none}]
		"farm":
			var g := "potato"
			for f in Lf.farm_sites():
				if str(f.good) != "apple": g = str(f.good)
			return ["work_view", {"kind": "plant", "good": g, "title": L.t("VL_J_FARM"), "life": "harvest", "lesson": 5, "done": none}]
		"orchard":
			return ["work_view", {"kind": "orchard", "good": "apple", "title": L.t("VL_J_ORCHARD"), "life": "harvest", "lesson": 5, "done": none}]
		"craft":
			return ["work_view", {"kind": "craft", "good": "iron", "from": "iron", "title": L.t("VL_J_CRAFT"), "life": "craft", "lesson": 6, "done": none}]
		"herd": return ["herd_view", {}]
	return ["table_duel", {}]
