extends RefCounted
## 우편함 — 의뢰가 먼저 찾아온다. 크기 다섯: 1 쪽지(이웃) · 2 편지(골목) · 3 길드 봉인(항구) · 4 왕실(나라 사업) · 5 두루마리(나라 사이).
## 원판 의뢰는 편지로 알려 주기만 하고(보상·조건은 원판 그대로 의뢰판에서), 새 글은 data/post.json. 새 글에는 돈 보상이 없다.
## 나라 사업의 물건은 항구에 제값으로 판 것으로 친다(GameState.sell 그대로). 다른 사람들도 조금씩 보태므로 놔두어도 느리게 완성된다.

const MAX := 40
const EVERY := 4            # 새 이웃 편지 사이의 날 수
const HELP_DAYS := 15       # 다른 사람들이 물건 하나를 보태는 날 수
static var _d := {}
static var _i18n := {}

static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/post.json"))
		if FileAccess.file_exists("res://data/post_i18n.json"): _i18n = JSON.parse_string(FileAccess.get_file_as_string("res://data/post_i18n.json"))
	return _d

static func tr_(ko: String) -> String:   # 번역은 한국어 원문을 열쇠로 찾는다
	data()
	return str(_i18n.get(ko, {}).get(L.lang, ko)) if L.lang != "ko" else ko

static func st() -> Dictionary:
	var s: Dictionary = GameState.saga.get("post", {})
	for k in {"box": [], "flags": {}, "bond": {}, "works": {}, "sent": {}}:
		if not s.has(k) or typeof(s[k]) != typeof({"box": [], "flags": {}, "bond": {}, "works": {}, "sent": {}}[k]): s[k] = {"box": [], "flags": {}, "bond": {}, "works": {}, "sent": {}}[k]
	s.box = (s.box as Array).filter(func(b): return b is Dictionary and b.has("id") and b.has("k") and b.has("st"))
	GameState.saga["post"] = s
	return s

static func letter(id: String) -> Dictionary:
	for l in data().letters:
		if l.id == id: return l
	return {}

static func fresh_count() -> int:
	return st().box.filter(func(b): return int(b.st) == 0).size()

static func _put(k: String, id: String, port: String, tier: int) -> void:
	var s := st()
	s.sent[k + ":" + id] = GameState.day
	s.box.push_front({"k": k, "id": id, "port": port, "tier": tier, "day": GameState.day, "st": 0})
	while s.box.size() > MAX:   # 끝난 것부터 치운다
		var cut: int = s.box.size() - 1
		for i in range(s.box.size() - 1, -1, -1):
			if int(s.box[i].st) >= 2:
				cut = i
				break
		s.box.remove_at(cut)

static func prologue_done() -> bool:
	return GameState.quests_done.has("pr_%s_4" % GameState.nation_id)

## 입항: 새 편지 배달. 이웃 편지 하나 + 원판 의뢰 하나 + (있으면) 나라 사업
static func arrive(pid: String) -> int:
	var s := st()
	var before := fresh_count()
	_grow_works()
	var last := -99
	for k in s.sent:
		if str(k).begins_with("n:"): last = maxi(last, int(s.sent[k]))
	if GameState.day - last >= EVERY:
		var pool: Array = data().letters.filter(func(l): return not s.sent.has("n:" + l.id) and int(l.tier) <= _reach() and (l.need.is_empty() or s.flags.has(l.need.flag)))
		if not pool.is_empty():
			var low: int = pool.map(func(l): return int(l.tier)).min()   # 이어지는 이야기 먼저, 그다음 작은 일부터
			var next: Array = pool.filter(func(l): return not l.need.is_empty())
			if next.is_empty(): next = pool.filter(func(l): return int(l.tier) <= low + 1)
			var l: Dictionary = next[absi(hash(pid + str(s.sent.size()))) % next.size()]
			_put("n", str(l.id), pid, int(l.tier))
	var q := _quest_for(pid)
	if not q.is_empty(): _put("q", str(q.id), pid, tier_of(q))
	for nid in data().works:
		if GameState.start_port(nid) == pid and prologue_done() and not s.sent.has("w:" + nid):
			_put("w", str(nid), pid, 4)
	return fresh_count() - before

static func _reach() -> int:   # 이름이 알려질수록 큰일이 온다
	var n: int = st().flags.size()
	return 5 if st().flags.has("work") else (3 if n >= 3 or prologue_done() else (2 if n >= 1 else 1))

## 이 항구에 걸린 원판 의뢰 가운데 아직 편지로 알리지 않은 것 하나
static func _quest_for(pid: String) -> Dictionary:
	if not prologue_done(): return {}
	var s := st()
	for q in GameState.Quests.all():
		if str(q.get("portId", "")) == pid and str(q.get("strand", "")) != "main" and not s.sent.has("q:" + str(q.id)) and not GameState.quests_active.has(str(q.id)) and GameState.quest_visible(q) == "":
			return q
	return {}

static func tier_of(q: Dictionary) -> int:
	if q.get("rewardPermit") != null: return 3
	if str(q.kind) in ["order_patrol", "war_clear", "sea_boss"]: return 4
	return 2 if int(q.get("rewardCoins", 0)) >= 300 else 1

## 고르기에 필요한 것: "" = 됨, 아니면 [글 열쇠, 채울 값]
static func lack(need: Dictionary) -> Array:
	for k in need:
		var v: Variant = need[k]
		match str(k):
			"lv":
				var t: String = GameState.Tongues.of_port(GameState.port_id)
				if GameState.Tongues.level(t) < int(v): return ["PO_N_LV", {"t": GameState.Tongues.label(t), "lv": L.t("TG_LV_%d" % int(v))}]
			"field":
				var n := fields(str(v[0]))
				if n < int(v[1]): return ["PO_N_FIELD", {"f": GameState.field_name(str(v[0])), "n": n, "m": int(v[1])}]
			"good":
				if int(GameState.cargo.get(str(v[0]), 0)) < int(v[1]): return ["PO_N_GOOD", {"good": GameState.good_name(str(v[0])), "n": int(GameState.cargo.get(str(v[0]), 0)), "m": int(v[1])}]
			"supplies":
				if GameState.supplies < int(v): return ["PO_N_SUP", {"m": int(v)}]
			"coins":
				if GameState.coins < int(v): return ["PO_N_COIN", {"m": int(v)}]
			"visited":
				if GameState.visited.size() < int(v): return ["PO_N_VISIT", {"n": GameState.visited.size(), "m": int(v)}]
			"recipes":
				if GameState.saga.recipes.size() < int(v): return ["PO_N_RECIPE", {"m": int(v)}]
			"tongues":
				var c: int = GameState.Tongues.data().tongues.keys().filter(func(t): return GameState.Tongues.level(t) >= 1).size()
				if c < int(v): return ["PO_N_TONGUES", {"n": c, "m": int(v)}]
	return []

## 드는 것 한 줄("생선 2", "하루")
static func price(need: Dictionary) -> String:
	var out := PackedStringArray()
	for k in need:
		var v: Variant = need[k]
		match str(k):
			"good": out.append("%s %d" % [GameState.good_name(str(v[0])), int(v[1])])
			"supplies": out.append(L.t("PO_C_SUP", {"n": int(v)}))
			"coins": out.append(L.t("PO_C_COIN", {"n": int(v)}))
			"days": out.append(L.t("PO_C_DAY", {"n": int(v)}))
			"lv": out.append(L.t("TG_LV_%d" % int(v)))
			"field": out.append("%s %d" % [GameState.field_name(str(v[0])), int(v[1])])
	return " · ".join(out)

static func fields(f: String) -> int:
	return GameState.discovered.keys().filter(func(id): return str(GameState.card_def(str(id)).get("field", "")) == f).size()

## 편지에 답하기. 성공하면 결과 글
static func choose(box: Dictionary, i: int) -> String:
	var l := letter(str(box.id))
	if l.is_empty() or int(box.st) >= 2 or str(box.port) != GameState.port_id: return ""
	var o: Dictionary = l.options[i]
	if not lack(o.need).is_empty(): return ""
	for k in o.need:
		var v: Variant = o.need[k]
		match str(k):
			"good":
				var left := int(GameState.cargo[str(v[0])]) - int(v[1])
				if left > 0: GameState.cargo[str(v[0])] = left
				else:
					GameState.cargo.erase(str(v[0]))
					GameState.basis.erase(str(v[0]))
			"supplies": GameState.supplies -= int(v)
			"coins": GameState.coins -= int(v)
			"days": GameState.day += int(v)
	var s := st()
	box.st = 2
	box["pick"] = i
	s.flags[str(o.flag)] = GameState.day
	s.bond[str(box.port)] = int(s.bond.get(str(box.port), 0)) + int(l.tier)
	GameState.Tongues.gain(GameState.Tongues.of_port(str(box.port)), 1 + int(l.tier))
	GameState.save_game()
	return str(o.result)

static func refuse(box: Dictionary) -> void:
	box.st = 3
	GameState.save_game()

# ---------- 나라 사업 ----------
static func work(nid: String) -> Dictionary:
	var s := st()
	if not s.works.has(nid): s.works[nid] = {"stage": 0, "got": 0, "day": GameState.day, "mine": 0, "done": -1}
	return s.works[nid]

static func work_need(nid: String) -> Array:   # [물건, 모두 필요한 수] — 끝났으면 []
	var w := work(nid)
	var l: Array = data().works[nid].stages
	return l[int(w.stage)] if int(w.stage) < l.size() else []

static func work_at(pid: String) -> String:   # 이 항구에서 벌어지는 사업의 나라
	for nid in st().works:
		if data().works.has(nid) and GameState.start_port(nid) == pid: return str(nid)
	return ""

## 0~1: 그림과 항구 공사장이 이 값으로 자란다
static func work_part(nid: String) -> float:
	var w := work(nid)
	var l: Array = data().works[nid].stages
	if int(w.stage) >= l.size(): return 1.0
	return (int(w.stage) + float(w.got) / float(l[int(w.stage)][1])) / l.size()

## 그 분야를 깊이 알면 물건 하나가 둘 몫을 한다(더 나은 방법)
static func work_skill(nid: String) -> bool:
	return fields(str(data().works[nid].field)) >= 5

static func work_give(nid: String, n: int) -> Array:
	var need := work_need(nid)
	if need.is_empty() or GameState.start_port(nid) != GameState.port_id: return []
	var w := work(nid)
	var k := 2 if work_skill(nid) else 1
	n = mini(n, mini(int(GameState.cargo.get(str(need[0]), 0)), ceili((int(need[1]) - int(w.got)) / float(k))))
	if n <= 0: return ["PO_W_NONE", {"good": GameState.good_name(str(need[0]))}]
	var c0 := GameState.coins
	GameState.sell(GameState.port_id, str(need[0]), n)
	w.mine = int(w.mine) + n
	_add(nid, n * k)
	GameState.save_game()
	return ["PO_W_GAVE", {"good": GameState.good_name(str(need[0])), "n": n, "coins": GameState.coins - c0}]

static func _add(nid: String, n: int) -> void:
	var w := work(nid)
	var l: Array = data().works[nid].stages
	w.got = int(w.got) + n
	while int(w.stage) < l.size() and int(w.got) >= int(l[int(w.stage)][1]):
		w.got = int(w.got) - int(l[int(w.stage)][1])
		w.stage = int(w.stage) + 1
	if int(w.stage) >= l.size() and int(w.done) < 0:
		w.got = 0
		w.done = GameState.day
		if int(w.mine) > 0: st().flags["work"] = GameState.day

static func _grow_works() -> void:
	for nid in st().works:
		var w: Dictionary = st().works[nid]
		if not data().works.has(nid) or int(w.done) >= 0: continue
		var n := int((GameState.day - int(w.day)) / float(HELP_DAYS))
		if n > 0:
			w.day = int(w.day) + n * HELP_DAYS
			_add(nid, n)
