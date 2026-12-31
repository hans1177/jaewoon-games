extends RefCounted
## Eight broad career interests are narrative intentions, not the three
## existing XP careers, ten family origins, or seven academy disciplines.
## No equipment, coin, perk, skill or gameplay access is granted by this state.
const ORDER := ["combat", "exploration", "seafaring_trade", "research", "engineering_crafting", "livelihood", "arts", "management"]
const LANGS := ["ko", "en", "ja", "zh_CN"]
const LABELS := {
	"": ["선택 안 함", "Undecided", "未選択", "尚未选择"],
	"combat": ["전투", "Combat", "戦闘", "战斗"],
	"exploration": ["모험·탐험", "Adventure & exploration", "冒険・探検", "冒险与探索"],
	"seafaring_trade": ["항해·교역", "Seafaring & trade", "航海・交易", "航海与贸易"],
	"research": ["연구", "Research", "研究", "研究"],
	"engineering_crafting": ["공학·제작", "Engineering & crafting", "工学・制作", "工程与制作"],
	"livelihood": ["생활", "Livelihood", "生活", "生活"],
	"arts": ["예술", "Arts", "芸術", "艺术"],
	"management": ["경영", "Management", "経営", "经营"]
}
const DESCRIPTIONS := {
	"": ["서막 체험 후 진로를 정할 수 있습니다.", "You can choose a path after the prologue experiences.", "序章の体験後に進路を決められます。", "序章体验后可以决定发展方向。"],
	"combat": ["전투와 호위에 관심을 둡니다.", "Explore combat and escort work.", "戦闘と護衛に興味を持ちます。", "关注战斗与护卫。"],
	"exploration": ["내륙과 바다의 미지에 관심을 둡니다.", "Explore unknown lands and seas.", "未知の陸地と海に興味を持ちます。", "关注未知陆地与海洋。"],
	"seafaring_trade": ["항해와 시장 교류에 관심을 둡니다.", "Explore voyages and market exchange.", "航海と市場交流に興味を持ちます。", "关注航海与市场交易。"],
	"research": ["관찰·지식·발견에 관심을 둡니다.", "Explore observation, knowledge and discovery.", "観察・知識・発見に興味を持ちます。", "关注观察、知识与发现。"],
	"engineering_crafting": ["재료·공방·제작에 관심을 둡니다.", "Explore materials, workshops and crafting.", "素材・工房・制作に興味を持ちます。", "关注材料、工坊与制作。"],
	"livelihood": ["어업·농업·요리 등 생활에 관심을 둡니다.", "Explore fishing, farming, cooking and everyday life.", "漁業・農業・料理などの生活に興味を持ちます。", "关注渔业、农业、烹饪与生活。"],
	"arts": ["그림·문화·창작에 관심을 둡니다.", "Explore painting, culture and creativity.", "絵画・文化・創作に興味を持ちます。", "关注绘画、文化与创作。"],
	"management": ["동료·시설·항구 운영에 관심을 둡니다.", "Explore crew, facility and port management.", "仲間・施設・港の運営に興味を持ちます。", "关注同伴、设施与港口经营。"]
}
## Existing systems associated with future experiences. This is guidance data
## only. It never marks an experience complete, unlocks professions, or
## claims that a professional pathway is already implemented.
const EXISTING_ROUTES := {
	"combat": ["battle", "land_battle", "personal_equipment"],
	"exploration": ["adventure", "explore"],
	"seafaring_trade": ["trade", "voyage"],
	"research": ["knowledge", "academy"],
	"engineering_crafting": ["workshop", "refit"],
	"livelihood": ["life", "farm"],
	"arts": [],
	"management": ["fleet", "homes", "harbor"]
}
static func sanitize(id: Variant) -> String:
	return id if id is String and ORDER.has(id) else ""

static func _localized(row: Array) -> String:
	var i := LANGS.find(L.lang)
	return str(row[i if i >= 0 else 0])

static func name(id: Variant) -> String:
	return _localized(LABELS[sanitize(id)])

static func description(id: Variant) -> String:
	return _localized(DESCRIPTIONS[sanitize(id)])

static func existing_routes(id: Variant) -> Array:
	return (EXISTING_ROUTES.get(sanitize(id), []) as Array).duplicate()

static func fresh(interest_id: Variant = "") -> Dictionary:
	return {"interest": sanitize(interest_id), "experienced": {}, "chosen": ""}

## Only actual eight-profession trial completion should call record_experience.
## Village.learn() records separate everyday tutorial lessons; do not alias them.
static func restore(value: Variant) -> Dictionary:
	var out := fresh()
	if not value is Dictionary:
		return out
	out.interest = sanitize(value.get("interest"))
	var experienced: Variant = value.get("experienced")
	if experienced is Dictionary:
		for id in ORDER:
			if experienced.get(id) is bool and experienced[id]:
				out.experienced[id] = true
	if all_experienced(out):
		out.chosen = sanitize(value.get("chosen"))
	return out

static func all_experienced(path: Dictionary) -> bool:
	var experienced: Variant = path.get("experienced")
	return experienced is Dictionary and ORDER.all(func(id): return experienced.get(id) == true)

static func record_experience(path: Dictionary, id: Variant) -> bool:
	var valid_id := sanitize(id)
	if valid_id == "" or not path.get("experienced") is Dictionary:
		return false
	if path.experienced.get(valid_id) == true:
		return false
	path.experienced[valid_id] = true
	return true

## Future end-of-prologue choice. Not invoked automatically by old village
## lessons. The choice is advisory and does not lock any gameplay or gear.
static func choose(path: Dictionary, id: Variant) -> bool:
	var valid_id := sanitize(id)
	if valid_id == "" or not all_experienced(path):
		return false
	path.chosen = valid_id
	return true
