extends RefCounted
## Eight broad career interests are narrative intentions, not the three
## existing XP careers, ten family origins, or seven academy disciplines.
## No equipment, coin, perk, skill or gameplay access is granted by this state.
const ORDER := ["combat", "exploration", "seafaring_trade", "research", "engineering_crafting", "livelihood", "arts", "management"]
const LANGS := ["ko", "en", "ja", "zh_CN"]
const RESEARCH_METHODS := ["explore", "fishery", "fish_observation"]
const MAX_RESEARCH_OBSERVATIONS := 128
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
	"arts": ["growth_tree", "nation_race"],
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
	return {"interest": sanitize(interest_id), "experienced": {}, "chosen": "", "research_trial": {}, "trade_trial": {}, "craft_trial": {}, "exploration_trial": {}, "livelihood_trial": {}, "management_trial": {}, "arts_trial": {}, "combat_trial": {}}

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
	out.research_trial = _research_restore(value.get("research_trial"), out.experienced.get("research") == true)
	out.trade_trial = _trade_restore(value.get("trade_trial"), out.experienced.get("seafaring_trade") == true)
	out.craft_trial = _craft_restore(value.get("craft_trial"), out.experienced.get("engineering_crafting") == true)
	out.exploration_trial = _exploration_restore(value.get("exploration_trial"), out.experienced.get("exploration") == true)
	out.livelihood_trial = _livelihood_restore(value.get("livelihood_trial"), out.experienced.get("livelihood") == true)
	out.management_trial = _management_restore(value.get("management_trial"), out.experienced.get("management") == true)
	out.arts_trial = _arts_restore(value.get("arts_trial"), out.experienced.get("arts") == true)
	out.combat_trial = _combat_restore(value.get("combat_trial"), out.experienced.get("combat") == true)
	return out

## Optional research trial is saved inside the existing career path. Legacy saves
## simply have no trial, and malformed records never reset the broader save.
static func _day(value: Variant) -> int:
	if not (value is int or value is float): return -1
	var d := float(value)
	return int(d) if is_finite(d) and d >= 0 and d <= 2147483647 and floor(d) == d else -1

static func _key(value: Variant) -> String:
	if not value is String or value.is_empty() or value.length() > 128: return ""
	for i in value.length():
		var code: int = value.unicode_at(i)
		if not (code >= 97 and code <= 122 or code >= 65 and code <= 90 or code >= 48 and code <= 57 or code in [45, 95]): return ""
	return value

static func _research_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "observations": {}, "result": {}}
	var observations: Variant = value.get("observations")
	if observations is Dictionary:
		for key in observations:
			if out.observations.size() >= MAX_RESEARCH_OBSERVATIONS: break
			var id := _key(key)
			var row: Variant = observations[key]
			if id == "" or not row is Dictionary: continue
			var method: Variant = row.get("method")
			var port := _key(row.get("port"))
			var day := _day(row.get("day"))
			var site := _key(row.get("site"))
			if not RESEARCH_METHODS.has(method) or port == "" or day < start or (method == "explore" and site == ""): continue
			out.observations[id] = {"method": method, "port": port, "day": day, "site": site}
	var result: Variant = value.get("result")
	if experienced and result is Dictionary:
		var id := _key(result.get("card"))
		var port := _key(result.get("report_port"))
		var day := _day(result.get("report_day"))
		if out.observations.has(id) and port != "" and day >= int(out.observations[id].day):
			out.result = {"card": id, "report_port": port, "report_day": day}
	return out

## Seafaring trial remembers one freshly purchased, unmixed cargo lot. Existing
## cargo is fungible, so any subsequent quantity/basis change invalidates the lot.
static func _trade_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "lot": {}, "result": {}}
	var lot: Variant = value.get("lot")
	if not lot is Dictionary: return out
	var good := _key(lot.get("good"))
	var from := _key(lot.get("buy_port"))
	var buy_day := _day(lot.get("buy_day"))
	var qty := _day(lot.get("qty"))
	var cost: Variant = lot.get("basis")
	if good == "" or from == "" or buy_day < start or qty <= 0 or not (cost is int or cost is float) or not is_finite(float(cost)) or float(cost) <= 0: return out
	var arrived := _key(lot.get("arrival_port"))
	var arrive_day := _day(lot.get("arrival_day"))
	if arrived == from or arrive_day <= buy_day:
		arrived = ""
		arrive_day = -1
	out.lot = {"good": good, "buy_port": from, "buy_day": buy_day, "qty": qty, "basis": float(cost), "arrival_port": arrived, "arrival_day": arrive_day}
	var result: Variant = value.get("result")
	if experienced and result is Dictionary:
		var sold := _day(result.get("quantity"))
		var sold_day := _day(result.get("sold_day"))
		if arrived != "" and result.get("sell_port") == arrived and sold > 0 and sold <= qty and sold_day >= arrive_day:
			out.result = {"good": good, "buy_port": from, "sell_port": arrived, "sold_day": sold_day, "quantity": sold}
	return out

# A craft report is retained only with the completed experience and a bounded
# result from the original workshop transaction. Legacy paths have no trial.
static func _craft_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}}
	var result: Variant = value.get("result")
	if experienced and result is Dictionary:
		var recipe := _key(result.get("recipe"))
		var good := _key(result.get("good"))
		var port := _key(result.get("port"))
		var made_day := _day(result.get("day"))
		var qty := _day(result.get("quantity"))
		if recipe != "" and good != "" and port != "" and made_day >= start and qty > 0 and qty <= 5:
			out.result = {"recipe": recipe, "good": good, "port": port, "day": made_day, "quantity": qty}
	return out

## The expedition record is independent of a scholar report.
static func _exploration_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}, "followup": {}}
	var result: Variant = value.get("result")
	if experienced and result is Dictionary:
		var site := _key(result.get("site"))
		var port := _key(result.get("port"))
		var card := _key(result.get("card"))
		var depart := _day(result.get("depart_day"))
		var finish := _day(result.get("day"))
		if site != "" and port != "" and card != "" and depart >= start and finish > depart:
			out.result = {"site": site, "port": port, "card": card, "depart_day": depart, "day": finish}
			var second: Variant = value.get("followup")
			if second is Dictionary:
				var site2 := _key(second.get("site"))
				var port2 := _key(second.get("port"))
				var card2 := _key(second.get("card"))
				var depart2 := _day(second.get("depart_day"))
				var day2 := _day(second.get("day"))
				if site2 != "" and site2 != site and port2 != "" and card2 != "" and card2 != card and depart2 >= finish and day2 > depart2:
					out.followup = {"site": site2, "port": port2, "card": card2, "depart_day": depart2, "day": day2}
	return out

## Actual fish settlement followed by a new fish recipe; no duplicated reward.
static func _livelihood_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}, "followup": {}}
	var result: Variant = value.get("result")
	if not experienced or not result is Dictionary: return out
	var port := _key(result.get("port"))
	var day := _day(result.get("day"))
	var qty := _day(result.get("quantity"))
	if port == "" or day < start or qty < 1 or qty > 24: return out
	out.result = {"port": port, "day": day, "quantity": qty}
	var second: Variant = value.get("followup")
	if not second is Dictionary: return out
	var p2 := _key(second.get("port"))
	var d2 := _day(second.get("day"))
	var key: Variant = second.get("recipe")
	if p2 == "" or d2 < day or not key is String or key.length() > 512: return out
	var parts: PackedStringArray = key.split("|")
	if parts.size() != 2 or not parts[1] in ["boil", "roast"]: return out
	var ings: PackedStringArray = parts[0].split("+")
	if ings.size() < 2 or ings.size() > 4 or not ings.has("fish"): return out
	var sorted := ings.duplicate()
	sorted.sort()
	if sorted != ings: return out
	for ing in ings:
		if _key(ing.trim_prefix("game:")) == "": return out
	out.followup = {"recipe": key, "port": p2, "day": d2}
	return out

## Actual personnel decision followed by a personally funded harbor stage rise.
static func _management_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}, "followup": {}}
	var r: Variant = value.get("result")
	if not experienced or not r is Dictionary: return out
	var id := _key(r.get("companion"))
	var method: Variant = r.get("method")
	var station := _key(r.get("station"))
	var p := _key(r.get("port"))
	var d := _day(r.get("day"))
	if id == "" or p == "" or d < start or not method in ["recruit", "assign"] or (method == "assign" and station == ""): return out
	out.result = {"companion": id, "method": method, "station": station, "port": p, "day": d}
	var f: Variant = value.get("followup")
	if not f is Dictionary: return out
	var port := _key(f.get("port"))
	var day := _day(f.get("day"))
	var amount := _day(f.get("amount"))
	var before := _day(f.get("from_level"))
	var after := _day(f.get("to_level"))
	if port != "" and day >= d and amount > 0 and before >= 1 and after > before and after <= 5:
		out.followup = {"port": port, "day": day, "amount": amount, "from_level": before, "to_level": after}
	return out

static func _arts_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}, "followup": {}}
	var r: Variant = value.get("result")
	if not experienced or not r is Dictionary: return out
	var tech := _key(r.get("tech"))
	var nation := _key(r.get("nation"))
	var port := _key(r.get("port"))
	var d := _day(r.get("day"))
	if tech == "" or nation == "" or port == "" or d < start: return out
	out.result = {"tech": tech, "nation": nation, "port": port, "day": d}
	var f: Variant = value.get("followup")
	if not f is Dictionary: return out
	var dest := _key(f.get("nation"))
	var p := _key(f.get("port"))
	var day := _day(f.get("day"))
	if dest != "" and dest != nation and p != "" and day >= d and f.get("tech") == tech and f.get("kind") in ["known", "seed"]:
		out.followup = {"tech": tech, "nation": dest, "port": p, "day": day, "kind": f.kind}
	return out

static func _combat_restore(value: Variant, experienced: bool) -> Dictionary:
	if not value is Dictionary: return {}
	var start := _day(value.get("started_day"))
	if start < 0: return {}
	var out := {"started_day": start, "result": {}, "followup": {}}
	var r: Variant = value.get("result")
	if not experienced or not r is Dictionary: return out
	var wins := _day(r.get("wins"))
	var port := _key(r.get("port"))
	var d := _day(r.get("day"))
	if wins < 1 or port == "" or d < start or r.get("kind") != "naval": return out
	out.result = {"wins": wins, "port": port, "day": d, "kind": "naval"}
	var f: Variant = value.get("followup")
	if not f is Dictionary: return out
	var later := _day(f.get("wins"))
	var p := _key(f.get("port"))
	var day := _day(f.get("day"))
	if later > wins and p != "" and day >= d and f.get("kind") == "naval":
		out.followup = {"wins": later, "port": p, "day": day, "kind": "naval"}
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
