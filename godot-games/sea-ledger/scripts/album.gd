extends RefCounted
## 대륙 화첩: 원화가 있는 자연·유적 카드를 대륙 × 종류로 엮는다. 저장 = saga.album {sketch, pages, done, back}
## 자라는 차례: 0 그림자 → 1 밑그림(놀이판) → 2 원화(발견) → 3 금테(이해) → 4 살아난 그림(별 셋). 보상은 모양뿐이다.
const LANDS := ["europe", "africa", "middle_east", "southeast_asia", "east_asia", "new_world"]
const FIELDS := ["Zoology", "Botany", "Mineral", "Site", "Relic", "Geography"]
const MAP := {"americas": "new_world", "red_sea": "middle_east", "south_asia": "southeast_asia", "southeast_asia": "southeast_asia", "east_asia": "east_asia", "west_africa": "africa", "east_africa": "africa"}
## 놀이판 천 빛깔도 대륙마다
const CLOTH := {"europe": Color("0b3340"), "africa": Color("3a2a0c"), "middle_east": Color("0c3a24"), "southeast_asia": Color("16321a"), "east_asia": Color("3c1014"), "new_world": Color("0a3a42"), "lost": Color("222a36")}
static var _b := {}
static var _reg := {}

static func land_of(pid: String) -> String:
	if _reg.is_empty(): _reg = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json"))
	return str(MAP.get(str(_reg.get(pid, "")), "europe"))

static func book() -> Dictionary:   # 대륙 → 분류 → [카드]
	if not _b.is_empty(): return _b
	var Ex = GameState.Explore
	var home := {}
	for s in Ex.data().sites:
		var l := land_of(str(s.port))
		for c in s.pool:
			if not home.has(c): home[c] = {}
			home[c][l] = int(home[c].get(l, 0)) + 1
	for l in LANDS:
		_b[l] = {}
		for f in FIELDS: _b[l][f] = []
	for c in home:
		var d: Dictionary = Ex.data().cards.get(c, {})
		if d.is_empty() or not FIELDS.has(str(d.field)) or not ResourceLoader.exists("res://assets/cards/%s.webp" % c): continue
		var top := ""
		for l in home[c]:
			if top == "" or int(home[c][l]) > int(home[c][top]): top = l
		_b[top][str(d.field)].append(str(c))
	for l in LANDS:
		for f in FIELDS:
			_b[l][f].sort()
			if _b[l][f].is_empty(): _b[l].erase(f)
	return _b

static func st() -> Dictionary:
	var a: Dictionary = GameState.saga.get("album", {})
	for k in ["sketch", "pages", "done"]:
		if not a.get(k) is Dictionary: a[k] = {}
	GameState.saga["album"] = a
	return a

static func known(id: String) -> bool: return GameState.reported.get(id) == true

static func step(id: String) -> int:
	if not GameState.discovered.has(id): return 1 if st().sketch.has(id) else 0
	var n := int(GameState.saga.get("table", {}).get("stars", {}).get(id, 0))
	return 4 if n >= 6 else (3 if known(id) else 2)

static func count(land: String, f := "") -> Array:   # [모은 수, 모두]
	var a := 0
	var b := 0
	for q in book()[land]:
		if f != "" and q != f: continue
		for c in book()[land][q]:
			b += 1
			if GameState.discovered.has(c): a += 1
	return [a, b]

## 놀이판에서 이기면: 그 대륙에서 아직 모르는 카드 한 장의 밑그림 → id("" = 더 없음)
static func sketch(pid: String, rng: RandomNumberGenerator) -> String:
	var l: Array = []
	for f in book()[land_of(pid)]:
		for c in book()[land_of(pid)][f]:
			if step(c) == 0: l.append(c)
	if l.is_empty(): return ""
	var id: String = l[rng.randi() % l.size()]
	st().sketch[id] = GameState.day
	return id

static func hint(id: String) -> String:   # 어디 있는지
	var w: Dictionary = GameState.Explore.where(id)
	return "" if w.is_empty() else L.t("AL_HINT", {"port": GameState.port_name(str(w.port)), "site": GameState.Explore.site_label(w)})

## 새로 다 채운 쪽·권 → [[대륙, 분류]…] (분류 "" = 한 권). 한 번만 알린다
static func fresh() -> Array:
	var out: Array = []
	for l in LANDS:
		var all := true
		for f in book()[l]:
			var n := count(l, f)
			if n[0] < n[1]: all = false
			elif not st().pages.has(l + ":" + f):
				st().pages[l + ":" + f] = GameState.day
				out.append([l, f])
		if all and not st().done.has(l):
			st().done[l] = GameState.day
			out.append([l, ""])
	return out

static func back() -> String:   # 카드 뒷면: 고른 것이 있으면 그것, 없으면 지금 대륙
	var b := str(st().get("back", ""))
	return b if b != "" else land_of(GameState.port_id)

static func whole() -> bool: return LANDS.all(func(l): return st().done.has(l))   # 여섯 권 → 잃어버린 대륙
