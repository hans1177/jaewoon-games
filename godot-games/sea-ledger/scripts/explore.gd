
extends RefCounted
## 탐험 자료(data/explore.json — 원판 Sites·KnowledgeCards 에서 자동 추출)와 발견물 갈래.
static var _d: Dictionary = {}
static var _by_port: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/explore.json", FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text()) if f else {"sites": [], "cards": {}, "names": {}}
		var more: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/study_sites.json"))
		if more is Dictionary: _d.sites.append_array(more.sites)   # 유럽 밖 고향에서도 첫 학문을 배울 자리
		for s in _d.sites:
			if not _by_port.has(s.port):
				_by_port[s.port] = []
			_by_port[s.port].append(s)
	return _d


static func at(pid: String) -> Array:
	data()
	return _by_port.get(pid, [])


static func card_label(id: String) -> String:
	var c: Dictionary = data().cards.get(id, {})
	return L.name_of("card", id, str(c.get("name", data().names.get(id, id))))


## 학문 분야 → [아이콘, 까닭 문구]. 분야는 원판 card.field 그대로.
const FIELD := {"Botany": ["leaf", "WHY_BOT"], "Zoology": ["paw", "WHY_ZOO"], "Mineral": ["gem", "WHY_MIN"], "Relic": ["urn", "WHY_RELIC"], "Site": ["column", "WHY_SITE"], "Architecture": ["column", "WHY_SITE"],
	"Geography": ["compass", "WHY_GEO"], "Weather": ["cloud", "WHY_GEO"], "Navigation": ["map", "WHY_BOOK"], "Astronomy": ["star", "WHY_AST"], "Myth": ["mask", "WHY_MYTH"], "Mystery": ["mask", "WHY_MYTH"], "Lost": ["map", "WHY_MYTH"],
	"Military": ["swords", "WHY_MIL"], "Medicine": ["flask", "WHY_BOOK"], "Chemistry": ["flask", "WHY_BOOK"], "Goods": ["crate", "WHY_BOOK"], "Art": ["quest", "WHY_BOOK"], "Language": ["talk", "WHY_BOOK"], "Philosophy": ["book", "WHY_BOOK"], "Physics": ["trade", "WHY_BOOK"], "Shipbuilding": ["ship", "WHY_BOOK"]}

static func kind(id: String) -> Array:
	return FIELD.get(str(GameState.card_def(id).get("field", "")), ["book", "WHY_BOOK"])


## 카드 그림: 원화가 연결돼 있으면 원화, 아니면 분야 아이콘
static func art(id: String) -> Texture2D:
	var p := "res://assets/cards/%s.webp" % id
	return load(p) as Texture2D if ResourceLoader.exists(p) else UISkin.icon(kind(id)[0])


static func why_at(id: String, site_name: String) -> String:
	return L.t(kind(id)[1], {"site": site_name})


## 도감에 다시 보여 줄 "얻은 까닭"
static func why(id: String, origin: Dictionary) -> String:
	if str(origin.get("method", "")) == "fishery": return L.t("WHY_FISH_CATCH")
	if str(origin.get("method", "")) == "fish_observation": return L.t("WHY_FISH_OBSERVE")
	if str(origin.get("method", "")) == "voyage":
		return L.t("CARD_GULF_WHY") if id == "geo_gulfstream" else L.t("WHY_SEA")
	if origin.has("title"):
		return L.t("WHY_QUEST" if str(origin.get("method", "")) == "quest" else "WHY_EVENT", {"t": str(origin.title)})
	for s in data().sites:
		if str(s.id) == str(origin.get("siteId", "")):
			return why_at(id, str(s.name))
	return ""


static func site_label(s: Dictionary) -> String:
	return str((s.get("names", {}) as Dictionary).get(L.lang, s.name))

static func site_name(id: String) -> String:
	for s in data().sites:
		if str(s.id) == id:
			return str(s.name)
	return id


## 카드가 나오는 첫 장소(도감의 "어디서 찾을까" 힌트)
static var _where: Dictionary = {}
static func where(id: String) -> Dictionary:
	if _where.is_empty():
		for s in data().sites:
			for c in s.pool:
				if not _where.has(c):
					_where[c] = s
	return _where.get(id, {})


static func total() -> int:
	var n: int = data().cards.size()
	for id in Voyage.sea_data().get("cards", {}):
		if not data().cards.has(id):
			n += 1
	return n
