extends RefCounted
## 퀘스트 — 원판 Quests.luau(데이터) + Services/Quest.luau(공개 조건·진행도·납품·완수) 그대로.
## 고도판이 가진 시스템으로 판정할 수 있는 종류만 연다. 나머지(연구 등)는 '미이식'으로 잠근다(가짜 진행 없음).

const KINDS := ["deliver", "visit", "win", "order_patrol", "discover", "discover_card", "field", "understand", "understand_card", "choice", "quests_done", "history", "people", "people_talk", "war_clear", "duel_leader",
	"catch", "hunt", "harvest", "craft", "cook",
	"starter_gear", "starter_crew", "starter_pet", "starter_home", "home", "home_facility", "home_decor", "starter_station", "starter_support", "starter_cargo", "starter_profit", "starter_repair", "starter_supply", "starter_explore", "starter_fame", "starter_title", "starter_event"]
# 원판 AUTO_KINDS 중 고도판 종류: 수락 없이 상태로 진행도 계산
const AUTO := ["visit", "order_patrol", "discover", "discover_card", "field", "understand", "understand_card", "quests_done", "history", "people", "people_talk", "war_clear", "duel_leader"]
# 원판 ACTION_BOUND: 실제 행동으로 시작해야 진행이 쌓임
const ACTION := ["deliver", "win", "catch", "hunt", "harvest", "craft", "cook"]
const LIFE := ["catch", "hunt", "harvest", "craft", "cook"]
# 고도판에 없는 시스템에 걸린 필드(있으면 미이식 잠금)
const NEEDS := ["cardAcquisitionRegion", "storyEventAfter", "courtLetter", "fieldBossRoom", "paused"]

static var new_world: Dictionary = {}
static var _all: Array = []
static var _by: Dictionary = {}
static var followups: Dictionary = {}
static var _i18n: Dictionary = {}
static var _i18n_loaded := false


## 이름·사연·결말을 지금 언어로(번역부 data/quests_i18n.json, 없으면 원판 한국어)
static func text(q: Dictionary, field: String) -> String:
	var ko := str(q.get(field, "")) if q.get(field) != null else ""
	if L.lang == "ko":
		return L.josa(ko)
	if swap().has(str(q.get("id", ""))) and _swap[str(q.id)].get(L.lang, {}).has(field): return str(_swap[str(q.id)][L.lang][field])
	if not _i18n_loaded:
		_i18n_loaded = true
		var f := FileAccess.open("res://data/quests_i18n.json", FileAccess.READ)
		if f:
			_i18n = JSON.parse_string(f.get_as_text())
	return str(_i18n.get(str(q.get("id", "")), {}).get(L.lang, {}).get(field, ko))


## 스팀판에서 이야기만 바꾼 의뢰(data/quest_swap.json). 보상과 차례는 원판 그대로
static var _swap: Dictionary = {}
static func swap() -> Dictionary:
	if _swap.is_empty(): _swap = JSON.parse_string(FileAccess.get_file_as_string("res://data/quest_swap.json"))
	return _swap


static func all() -> Array:
	if _all.is_empty():
		var f := FileAccess.open("res://data/quests.json", FileAccess.READ)
		var d: Dictionary = JSON.parse_string(f.get_as_text()) if f else {}
		_all = d.get("quests", [])
		followups = d.get("followups", {})
		new_world = d.get("newWorld", {})
		for q in _all:
			if swap().has(str(q.id)): (q as Dictionary).merge(_swap[str(q.id)].ko, true)
			_by[str(q.id)] = q
	return _all


static func by_id(id: String) -> Dictionary:
	all()
	return _by.get(id, {})


## 고도판이 판정할 수 있는 퀘스트인가("" = 가능, 아니면 미이식 이유 키)
static func unported(q: Dictionary) -> String:
	if not KINDS.has(str(q.kind)) or (str(q.kind) == "starter_event" and str(q.id) != "intro_haggle_1"):
		return "Q_UNPORTED_KIND"
	if str(q.kind) == "hunt" and not GameState.Life.data().species.keys().any(GameState.Life.has_beast):
		return "Q_UNPORTED_KIND"   # 짐승 모델이 합격할 때까지 사냥이 닫혀 있다
	for k in NEEDS:
		var v: Variant = q.get(k)
		if v != null and not (v is bool and v == false):
			return "Q_UNPORTED_SYS"
	return ""


static func choice_key(q: Dictionary) -> String:
	return str(q.choiceKey) if q.get("choiceKey") != null else str(q.id)
