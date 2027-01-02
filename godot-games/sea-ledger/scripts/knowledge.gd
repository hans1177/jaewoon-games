extends RefCounted
## 지식 이해 — 원판 KnowledgeTree.luau(status·disciplineOpen·fusionReadiness·eraIndex) 그대로. 데이터 data/knowledge.json(원판 추출).

static var _d: Dictionary = {}
static var _by: Dictionary = {}
static var _disc: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/knowledge.json", FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text()) if f else {"nodes": [], "disciplines": []}
		for n in _d.nodes:
			_by[str(n.id)] = n
		for x in _d.disciplines:
			_disc[str(x.id)] = x
	return _d


static func node(id: String) -> Dictionary:
	data()
	return _by.get(id, {})


static func belongs(n: Dictionary, disc: String) -> bool:
	if str(n.disc) == disc:
		return true
	return (data().get("belongs", {}).get(str(n.id), []) as Array).has(disc)


## 원판 fusionReadiness
static func fusion_ready(reported: Dictionary, reqs: Array) -> Dictionary:
	var used_d := {}
	var used_c := {}
	var complete := 0
	var valid := reqs.size() >= 2
	for need in reqs:
		var cards: Array = need.cards
		var total := cards.size()
		var rep := 0
		var bv: bool = _disc.has(str(need.discipline)) and not used_d.has(str(need.discipline)) and total > 0
		used_d[str(need.discipline)] = true
		for id in cards:
			var n := node(str(id))
			if n.is_empty() or used_c.has(str(id)) or not belongs(n, str(need.discipline)):
				bv = false
			elif reported.get(str(id)) == true:
				rep += 1
			used_c[str(id)] = true
		valid = valid and bv
		if bv and rep == total:
			complete += 1
	return {"open": valid and complete == reqs.size()}


## 원판 disciplineOpen
static func discipline_open(reported: Dictionary, disc: String) -> bool:
	data()
	var fu: Dictionary = _d.get("fused", {})
	if fu.has(disc):
		return bool(fusion_ready(reported, fu[disc].prerequisites).open)
	var dd: Dictionary = _disc.get(disc, {})
	if dd.is_empty() or dd.get("openAt") == null:
		return true
	var parent_done := 0
	var own_done := 0
	for n in _d.nodes:
		if reported.get(str(n.id)) == true:
			if str(n.disc) == str(dd.get("parent", "")):
				parent_done += 1
			elif str(n.disc) == disc:
				own_done += 1
	return parent_done >= int(dd.openAt) or own_done > 0


## 원판 status: done / locked / closed / blocked / ready
static func status(reported: Dictionary, discovered: Dictionary, id: String) -> String:
	if reported.get(id) == true:
		return "done"
	if not discovered.has(id):
		return "locked"
	var n := node(id)
	if n.is_empty():
		return "locked"
	if not discipline_open(reported, str(n.disc)):
		return "closed"
	for need in n.needs:
		if reported.get(str(need)) != true:
			return "blocked"
	return "ready"


static func understood_count(reported: Dictionary) -> int:
	var c := 0
	for id in reported:
		if reported[id] == true and not node(str(id)).is_empty():
			c += 1
	return c


static func era_index(reported: Dictionary) -> int:
	var n := understood_count(reported)
	var idx := 1
	var i := 0
	for e in data().eras:
		i += 1
		if n >= int(e.need):
			idx = i
	return idx
