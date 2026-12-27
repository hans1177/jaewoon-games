extends RefCounted
## 생활 디테일(원판 LifeDetail.luau): 계절·날씨 손맛, 도구 손때, 첫 기록 일지, 이웃 주문서, 장터의 날, 동물 성격, 리듬 칭찬.
## 보상·가격·수확량은 바꾸지 않는다(표시·기록·관계만). 글은 data/life_detail.json(원판 그대로), 번역은 data/life_detail_i18n.json 이 있으면 쓴다.
const Life = preload("res://scripts/life.gd")
const FIELDS := ["hunt", "catch", "harvest", "craft", "cook"]
static var _d := {}
static var _i := {}


static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/life_detail.json"))
		if FileAccess.file_exists("res://data/life_detail_i18n.json"):
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/life_detail_i18n.json"))
			if j is Dictionary: _i = j
	return _d

static func tr_(key: String, ko: String) -> String:
	return str(_i.get(key, {}).get(L.lang, _i.get(key, {}).get(str(L.lang).substr(0, 2), ko))) if L.lang != "ko" else ko

static func season(day: int) -> int:
	return floori(maxi(0, day) / float(data().days)) % 4

static func flavor(kind: String, day: int, weather := "") -> String:
	var a: Array = data().season_notes.get(kind, [])
	if a.is_empty(): return ""
	var s := season(day)
	var out := tr_("season_notes.%s.%d" % [kind, s], str(a[s]))
	var w: Dictionary = data().weather_notes.get(weather, {})
	return out + (" · " + tr_("weather_notes.%s.%s" % [weather, kind], str(w[kind])) if w.has(kind) else "")

static func _tier(rows: Array, n: int) -> int:
	var at := 0
	for i in rows.size():
		if n >= int(rows[i].need): at = i
	return at

static func tool_name(kind: String, n := -1) -> String:
	var i := _tier(data().tool_tiers, Life.count(kind) if n < 0 else n)
	return tr_("tool_tiers.%d" % i, str(data().tool_tiers[i].name)) + " " + tr_("tools." + kind, str(data().tools[kind]))

static func praise(combo: int) -> String:
	for k in ["8", "6", "4"]:
		if combo >= int(k): return tr_("praise." + k, str(data().praise[k]))
	return ""

## 활동 뒤에 부른다: 첫 기록 · 도구 승급 · 계절 손맛 줄
static func notes(kind: String, before: Dictionary, weather := "") -> Array:
	var out: Array = []
	var row: Dictionary = Life.log_().get(kind, {})
	var first: Dictionary = GameState.saga.life_first
	for g in row:
		if g != "*" and int(before.get(g, 0)) <= 0 and not first.has(kind + ":" + g) and first.size() < 300:
			first[kind + ":" + g] = GameState.day
			out.append(L.t("LD_FIRST", {"good": GameState.good_name(g) if GameState.data.Goods.has(g) else g}))
	var a := _tier(data().tool_tiers, int(before.get("*", 0)))
	var b := _tier(data().tool_tiers, int(row.get("*", 0)))
	if b > a: out.append(L.t("LD_TOOL_UP", {"tool": tool_name(kind)}))
	out.append(flavor(kind, GameState.day, weather))
	return out

static func _hash(s: String) -> int:
	var h := 5381
	for c in s.to_utf8_buffer(): h = (h * 33 + c) % 2147483647
	return h

static func trait_of(id: String) -> Dictionary:
	var a: Array = data().traits
	var q: Dictionary = a[_hash(id) % a.size()]
	var o := {"id": q.id}
	for k in ["name", "line", "field"]: o[k] = tr_("traits.%s.%s" % [q.id, k], str(q[k]))
	return o

static func bond(n: int) -> String:
	var i := _tier(data().bond, n)
	return tr_("bond.%d" % i, str(data().bond[i].name))

## 이웃 주문서: 내가 직접 만든 적 있는 물건만. 하루 두 건, 항구마다 다르다.
static func orders() -> Array:
	var pool: Array = []
	for k in FIELDS:
		for g in Life.log_().get(k, {}):
			if g != "*" and int(Life.log_()[k][g]) > 0 and GameState.data.Goods.has(g): pool.append(g)
	if pool.is_empty(): return []
	pool.sort()
	var sd := _hash("%s:%d" % [GameState.port_id, GameState.day])
	var out: Array = []
	var done: Dictionary = GameState.saga.neighbor_done
	for i in range(1, mini(2, pool.size()) + 1):
		var g: String = pool[(sd + i * 7919) % pool.size()]
		if i == 2 and out[0].good == g: g = pool[(sd + 3) % pool.size()]
		if not out.is_empty() and out[0].good == g: break
		var n := (floori(sd / 7.0) + i * 3) % (data().neighbors as Array).size()
		var key := "%s:%d" % [GameState.port_id, n + 1]
		out.append({"id": str(i), "npc": tr_("neighbors.%d" % n, str(data().neighbors[n])), "key": key, "good": g, "qty": 1 + floori(sd / float(i * 13)) % 3, "bond": int(GameState.saga.neighbors.get(key, 0)),
			"done": int(done.get("day", -1)) == GameState.day and str(done.get("port", "")) == GameState.port_id and (done.get("ids", {}) as Dictionary).has(str(i))})
	return out

## 건네기: 돈은 받지 않고 단골 관계만 쌓인다(원판 DeliverNeighborOrder)
static func deliver(o: Dictionary) -> Array:
	if o.done: return ["LD_DONE", {}]
	if int(GameState.cargo.get(o.good, 0)) < int(o.qty): return ["LD_NEED", {"good": GameState.good_name(o.good), "n": o.qty}]
	Life.take(o.good, int(o.qty))
	var d: Dictionary = GameState.saga.neighbor_done
	if int(d.get("day", -1)) != GameState.day or str(d.get("port", "")) != GameState.port_id:
		d = {"day": GameState.day, "port": GameState.port_id, "ids": {}}
		GameState.saga.neighbor_done = d
	d.ids[str(o.id)] = true
	var was := int(GameState.saga.neighbors.get(o.key, 0))
	GameState.saga.neighbors[o.key] = was + 1
	GameState.save_game()
	return ["LD_GAVE_UP" if bond(was) != bond(was + 1) else "LD_GAVE", {"npc": o.npc, "good": GameState.good_name(o.good), "n": o.qty, "times": was + 1, "bond": bond(was + 1)}]

## 장터의 날: 7일마다, 가장 많이 직접 만든 물건 셋의 품평
static func market_day() -> bool:
	return GameState.day % 7 == 6

static func market() -> Array:
	var a: Array = []
	for k in FIELDS:
		for g in Life.log_().get(k, {}):
			if g != "*" and GameState.data.Goods.has(g): a.append({"good": g, "n": int(Life.log_()[k][g])})
	a.sort_custom(func(x, y): return x.n > y.n or (x.n == y.n and x.good < y.good))
	a = a.slice(0, 3)
	for e in a:
		var i := _tier(data().critique, e.n)
		e["say"] = tr_("critique.%d" % i, str(data().critique[i].name))
	return a
