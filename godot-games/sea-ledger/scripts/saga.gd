extends RefCounted
## 이야기 엔진 — 시작 드라마(OpeningDrama)·동료(Specialties/Perk)·항구 이야기(Story)·역사 사건(History)·인물(People)·길잡이.
## 글·값·조건은 원판에서 뽑은 data/story.json 그대로. 상태는 GameState.saga 하나에 모아 저장한다(옛 저장은 빈 값으로 시작).

const Quests = preload("res://scripts/quests.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const Explore = preload("res://scripts/explore.gd")
const CareerInterest = preload("res://scripts/career_interest.gd")
const PERKS := ["discoverBonus", "coinMult", "speedMult", "sellBonus", "cannonMult", "healMult"]

static var _d: Dictionary = {}
static var _comp: Dictionary = {}
static var _story: Dictionary = {}
static var _hist: Dictionary = {}
static var _open_year: Dictionary = {}
static var _fallback: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/story.json", FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text()) if f else {}
		for c in _d.get("companions", []):
			_comp[str(c.id)] = c
		for e in _d.get("story", []):
			_story[str(e.id)] = e
		for e in _d.get("history", []):
			_hist[str(e.id)] = e
		var g := FileAccess.open("res://data/port_eras_1517.json", FileAccess.READ)
		var pe: Dictionary = JSON.parse_string(g.get_as_text()) if g else {}
		_fallback = pe.get("startFallback", {})
		for pid in pe.get("ports", {}):
			var y: Variant = pe.ports[pid].get("sinceYear")
			_open_year[pid] = 0 if y == null else int(y)
	return _d


static func fresh() -> Dictionary:
	return {"captain": "", "companions": [], "stations": {}, "affinity": {}, "talked": {}, "chatted": {}, "seen": {}, "story": {}, "drama": {},
		"choices": {}, "history": {"seen": {}, "fx": [], "pending": ""}, "people_talked": {}, "people_claimed": {}, "auto": "", "auto_port": "", "explored": 0, "face": 0, "tour": {},
		"life": {}, "life_day": {}, "life_first": {}, "neighbors": {}, "neighbor_done": {}, "hunted": {}, "recipes": [], "workshop": {}, "farm": {"xp": 0, "permit": {}, "parcels": {}, "studies": {}},
		"fleet": {"ships": [], "escorts": 0, "form": "wedge"}, "legends": {}, "refit": {"cannon": "basic", "plating": 0}, "look": {}, "mastery": {}, "equipment": {}, "tongues": {"xp": {}, "day": {}}, "post": {}, "origin": "", "family": "", "pet": {}, "table": {}, "village": {}, "album": {}, "wars": {}, "race": {}, "academy": {}, "diplo": {}, "world": {}, "fest": {}, "led": {}, "homes": {}, "tastes": {}, "career_path": CareerInterest.fresh(), "trade_specialty": preload("res://scripts/trade_specialty.gd").fresh(), "craft_specialty": preload("res://scripts/craft_specialty.gd").fresh()}


## 저장에서 되살리기: 모양이 틀린 칸만 새 값으로 바꾼다(본 저장은 살린다)
static func restore(v: Variant) -> Dictionary:
	var out := fresh()
	data()
	if not v is Dictionary:
		return out
	for k in out:
		if v.has(k) and typeof(v[k]) == typeof(out[k]):
			out[k] = v[k]
		elif v.has(k) and out[k] is int and v[k] is float:
			out[k] = int(v[k])
	out.career_path = CareerInterest.restore(out.career_path)
	out.trade_specialty = preload("res://scripts/trade_specialty.gd").restore(out.trade_specialty)
	out.craft_specialty = preload("res://scripts/craft_specialty.gd").restore(out.craft_specialty)
	out.captain = str(out.captain).substr(0, 12)
	var ms := {}
	for k in out.mastery:   # 무기 숙련: 무기 이름 → 0~9999
		var x: Variant = out.mastery[k]
		if k is String and k.length() < 32 and (x is float or x is int) and is_finite(float(x)): ms[k] = clampi(int(x), 0, 9999)
	out.mastery = ms
	if not load("res://scripts/post.gd").home().families.has(out.family): out.family = ""
	if not load("res://scripts/origin.gd").valid(str(out.origin)): out.origin = ""
	for k in ["xp", "day"]:
		if not out.tongues.get(k) is Dictionary: out.tongues[k] = {}
	if not out.look.is_empty(): out.look = load("res://scripts/captain_look.gd").pack(out.look)
	out.companions = (out.companions as Array).filter(func(id): return _comp.has(str(id)))
	for st in (out.stations as Dictionary).keys():
		if not out.companions.has(out.stations[st]):
			out.stations.erase(st)
	var h: Dictionary = out.history
	if not h.get("seen") is Dictionary: h["seen"] = {}
	if not h.get("fx") is Array: h["fx"] = []
	h["fx"] = (h.fx as Array).filter(func(f): return f is Dictionary and f.get("goods") is Array and f.get("regions") is Array and f.has("mult") and f.has("until"))
	if not _hist.has(str(h.get("pending", ""))): h["pending"] = ""
	if not _story.has(str(out.auto)): out.auto = ""
	for k in ["permit", "parcels", "studies"]:
		if not out.farm.get(k) is Dictionary: out.farm[k] = {}
	if not out.workshop.is_empty() and str(out.workshop.get("stage", "")) == "licensed" and not (out.workshop.get("ports") is Array and out.workshop.get("studies") is Dictionary):
		out.workshop = {}
	return out


static func is_open(pid: String, year: int) -> bool:
	data()
	return year >= int(_open_year.get(pid, 0))


# ---------- 동료 — 원판 Perk.luau ----------
static func comp(id: String) -> Dictionary:
	data()
	return _comp.get(id, {})

static func affinity(id: String) -> int:
	return int(GameState.saga.affinity.get(id, 0))

static func tier(a: int) -> int:
	return 3 if a >= 70 else (2 if a >= 30 else 1)

static func aff_mult(a: int) -> float:
	return 1.3 if a >= 70 else (1.15 if a >= 30 else 1.0)

static func slots() -> int:
	var c := int(GameState.ship_def().get("class", 1))
	return 6 if c >= 4 else (5 if c == 3 else (4 if c == 2 else 2))

static func seat_of(id: String) -> String:
	for st in GameState.saga.stations:
		if str(GameState.saga.stations[st]) == id:
			return str(st)
	return ""

## 이 동료 효과의 세기: 호감 × 자리(맞으면 1.2, 아니면 0.6)
static func strength(id: String) -> float:
	var fit := 1.2 if seat_of(id) != "" and seat_of(id) == str(data().seat.get(id, "")) else 0.6
	return aff_mult(affinity(id)) * fit

static func perk(key: String, field := "", fields_key := "") -> float:
	var t: float = load("res://scripts/origin.gd").perk(str(GameState.saga.get("origin", "")), key, field, fields_key)
	for id in GameState.saga.companions:
		var p: Dictionary = comp(str(id)).get("perk", {})
		if p.get(key) == null or (field != "" and not (p.get(fields_key) is Array and p[fields_key].has(field))):
			continue
		t += float(p[key]) * strength(str(id))
	return t + load("res://scripts/homes.gd").perk(key, field, fields_key) + load("res://scripts/personal_equipment.gd").perk(key, field, fields_key)   # exact owned/equipped voyage gear

static func _vacant(station: String) -> float:
	return -0.02 if int(GameState.ship_def().get("class", 1)) >= 2 and not GameState.saga.stations.has(station) else 0.0

static func speed_mult() -> float:
	return 1.0 + _vacant("helm") + perk("speedMult")

static func cannon_bonus() -> float:
	return _vacant("gunner") + perk("cannonMult")

static func heal() -> float:
	return minf(0.8, perk("healMult"))

## 영입 못 하는 까닭([] = 가능)
static func recruit_block(c: Dictionary) -> Array:
	var s: Dictionary = GameState.saga
	var id := str(c.id)
	if s.companions.has(id):
		return ["CR_HAVE", {}]
	if s.companions.size() >= slots():
		return ["CR_FULL", {"n": slots()}]
	if c.get("nation") != null and str(c.nation) != GameState.nation_id:
		return ["CR_OTHER", {}]
	var rule: Variant = data().recruit.get(id)
	if rule is Dictionary:
		if affinity(id) <= 0:
			if c.get("requiresStory") == null or not s.story.has(str(c.requiresStory)):
				return ["CR_STORY", {"port": GameState.port_name(str(c.get("homePort", "")))}]
			if not GameState.quests_done.has(str(rule.questId)):
				return ["CR_QUEST", {"name": str(Quests.by_id(str(rule.questId)).get("name", ""))}]
		if GameState.port_id != str(c.get("homePort", "")):
			return ["CR_AT", {"port": GameState.port_name(str(c.homePort))}]
	elif c.get("requiresStory") != null and not s.story.has(str(c.requiresStory)):
		return ["CR_STORY", {"port": GameState.port_name(str(c.get("homePort", "")))}]
	if str(c.get("scholarId", "")) != "":
		return ["CR_SCHOLAR", {}]
	if GameState.fame < int(c.minFame):
		return ["CR_FAME", {"n": int(c.minFame)}]
	if GameState.coins < int(c.fee):
		return ["CR_COIN", {"n": int(c.fee)}]
	return []

static func recruit(id: String) -> Array:
	var c := comp(id)
	if c.is_empty():
		return ["Q_CANT", {}]
	var why := recruit_block(c)
	if not why.is_empty():
		return why
	var before_coins := GameState.coins
	var before_count: int = GameState.saga.companions.size()
	GameState.coins -= int(c.fee)
	GameState.saga.companions.append(id)
	var st := _seat_for(id)
	GameState._complete_management_recruit(id, before_count, before_coins, int(c.fee))
	GameState.save_game()
	return ["CR_JOIN", {"name": str(c.name), "seat": station_name(st)}]

static func station_name(id: String) -> String:
	for st in data().stations:
		if str(st.id) == id:
			return L.t("ST_" + id.to_upper())
	return "-"

static func _seat_for(id: String) -> String:
	var want := str(data().seat.get(id, "boatswain"))
	var seats: Dictionary = GameState.saga.stations
	if not seats.has(want):
		seats[want] = id
		return want
	for st in data().stations:
		if not seats.has(str(st.id)):
			seats[str(st.id)] = id
			return str(st.id)
	return want

## 자리 옮기기: 앉은 사람이 있으면 서로 바꾼다
static func seat(id: String, to: String) -> void:
	var seats: Dictionary = GameState.saga.stations
	var from := seat_of(id)
	if from == to or not GameState.saga.companions.has(id):
		return
	var before_strength := strength(id)
	var other: Variant = seats.get(to)
	seats[to] = id
	GameState.saga.tour["seat"] = true
	if from != "":
		if other == null: seats.erase(from)
		else: seats[from] = other
	GameState._complete_management_assignment(id, from, to, before_strength)
	GameState.save_game()

static func add_affinity(n: int, msgs: Array) -> void:
	for id in GameState.saga.companions:
		_bond(str(id), n, msgs)

static func _bond(id: String, n: int, msgs: Array) -> void:
	var a := affinity(id)
	var b := mini(100, a + n)
	GameState.saga.affinity[id] = b
	if tier(b) > tier(a):
		msgs.append(["CR_BOND", {"name": str(comp(id).name), "x": "%.2f" % aff_mult(b)}])

## 대화(하루 한 번 호감 +2, 단계가 오르면 개인 이야기 한 번) → {line, msgs, ask}
static func talk(id: String, rng: Callable) -> Dictionary:
	var s: Dictionary = GameState.saga
	var t := tier(affinity(id))
	var pool: Array = data().talk[id][t - 1]
	var out := {"line": str(pool[mini(pool.size() - 1, int(floor(rng.call() * pool.size())))]), "msgs": [], "ask": {}, "deep": false}
	if int(s.talked.get(id, -1)) != GameState.day:
		s.talked[id] = GameState.day
		out.msgs.append(["CR_TALK2", {}])
		_bond(id, 2, out.msgs)
	else:
		out.msgs.append(["CR_TALKED", {}])
	for k in range(2, t + 1):
		var key := "%s_%d" % [id, k]
		var st: Variant = _story_of(id, k)
		if st is Dictionary and not s.seen.has(key):
			s.seen[key] = true
			out.line = str(st.line)
			out.deep = true
			_gain(st, out.msgs)
			break
	var ch: Variant = data().talkChoices.get(id)
	if ch is Dictionary and int(s.chatted.get(id, -1)) != GameState.day:
		out.ask = ch
	GameState.save_game()
	return out

static func _story_of(id: String, k: int) -> Variant:
	var m: Variant = data().talkStories.get(id)
	if m is Dictionary:
		return m.get(str(k))
	if m is Array and m.size() >= k:
		return m[k - 1]
	return null

static func _gain(fx: Dictionary, msgs: Array) -> void:
	if fx.get("coins") != null and int(fx.coins) != 0:
		GameState.coins = maxi(0, GameState.coins + int(fx.coins))
		msgs.append(["FX_COIN", {"n": ("+%d" if int(fx.coins) > 0 else "%d") % int(fx.coins)}])
	if fx.get("fame") != null and int(fx.fame) != 0:
		GameState.fame = maxi(0, GameState.fame + int(fx.fame))
		msgs.append(["FX_FAME", {"n": ("+%d" if int(fx.fame) > 0 else "%d") % int(fx.fame)}])
	if fx.get("morale") != null:
		GameState.morale = mini(100, GameState.morale + int(fx.morale))
		msgs.append(["FX_MORALE", {"n": int(fx.morale)}])

static func talk_choice(id: String, i: int) -> Dictionary:
	var s: Dictionary = GameState.saga
	var ch: Variant = data().talkChoices.get(id)
	if not ch is Dictionary or int(s.chatted.get(id, -1)) == GameState.day or not s.companions.has(id):
		return {}
	var o: Dictionary = ch.opts[i]
	s.chatted[id] = GameState.day
	var msgs: Array = []
	if str(o.kind) == "bond":
		_bond(id, int(o.amount), msgs)
		msgs.push_front(["FX_BOND", {"n": int(o.amount)}])
	else:
		_gain({str(o.kind): o.amount}, msgs)
	GameState.save_game()
	return {"line": str(o.reply), "msgs": msgs}


# ---------- 시작 드라마 — 원판 OpeningDrama·Core(OpeningChoice/PayDebt) ----------
static func nation(nid := "") -> Dictionary:
	return data().opening.nations.get(nid if nid != "" else GameState.nation_id, data().opening.nations.portugal)

static func fill(text: String) -> String:
	var n := nation()
	for k in ["mentor", "mentorRole", "ship", "keepsake", "creditor", "creditorTitle", "rival", "keeper"]:
		text = text.replace("{" + k + "}", str(n.get(k, "")))
	text = text.replace("{news}", str(data().opening.news.get(GameState.nation_id, "")))
	return text.replace("{port}", GameState.port_name(GameState.start_port(GameState.nation_id)))

static func drama() -> Dictionary:
	return GameState.saga.drama

static func drama_start(choice: String) -> void:
	if not drama().is_empty():
		return
	var n := nation()
	GameState.saga.drama = {"choice": choice, "debt": int(n.debt), "deadline": GameState.day + int(n.days), "clues": 1 if choice == "who" else 0,
		"rival": -1 if choice == "who" else 0, "honor": 1 if choice == "repay" else 0, "port": GameState.port_id, "base_wins": GameState.battles_won,
		"first_profit": 0, "rewarded": {}, "events": {}, "pending": [], "paid": false, "failed": false, "late": false}
	GameState.save_game()

## 빚 기간에 해 볼 일 네 가지(원판 STAGES)
static func stages() -> Array:
	var d := drama()
	var out: Array = []
	for st in data().opening.stages:
		var id := str(st.id)
		var done := false
		if id == "trade": done = int(d.get("first_profit", 0)) > 0
		elif id == "battle": done = GameState.battles_won > int(d.get("base_wins", 0))
		elif id == "gather": done = GameState.Life.count("catch") + GameState.Life.count("hunt") > 0
		elif id == "make": done = GameState.Life.count("craft") + GameState.Life.count("cook") > 0
		out.append({"id": id, "text": str(st.text), "why": str(st.why), "reward": int(st.reward), "done": done})
	return out

## 매 행동 뒤: 끝난 단계 보상·날짜 사건·기한 지남
static func settle() -> Array:
	var d := drama()
	var out: Array = []
	if d.is_empty():
		return out
	for st in stages():
		if st.done and not d.rewarded.has(st.id):
			d.rewarded[st.id] = true
			if not d.paid:
				GameState.coins += st.reward
				out.append(["DR_STAGE", {"what": st.text, "who": str(nation().keeper), "n": st.reward}])
	if not d.paid:
		var begin := int(d.deadline) - int(nation().days)
		for e in data().opening.plan.get(GameState.nation_id, []):
			if not d.events.has(str(e.id)) and GameState.day >= begin + int(e.day) and GameState.day <= int(d.deadline):
				d.events[str(e.id)] = true
				d.pending.append(str(e.id))
				d.clues = int(d.clues) + int(data().opening.events[str(e.id)].get("clue", 0))
		if not d.failed and GameState.day > int(d.deadline):
			d.failed = true
			out.append(["DR_FAILED", {"who": str(nation().creditor)}])
	return out

static func pay_block() -> Array:
	var d := drama()
	if d.is_empty() or d.paid:
		return ["Q_CANT", {}]
	if GameState.port_id != str(d.port):
		return ["DR_PAY_PORT", {"port": GameState.port_name(str(d.port))}]
	if GameState.coins < int(d.debt):
		return ["DR_PAY_COIN", {"n": int(d.debt)}]
	return []

static func pay() -> Array:
	var why := pay_block()
	if not why.is_empty():
		return why
	var d := drama()
	GameState.coins -= int(d.debt)
	d.paid = true
	d.late = GameState.day > int(d.deadline)
	GameState.save_game()
	return ["DR_LATE" if d.late else "DR_PAID", {}]


# ---------- 항구 이야기 — 원판 Services/Story.luau ----------
static func event(id: String) -> Dictionary:
	data()
	return _story.get(id, {})

static func story_block(e: Dictionary) -> String:
	var s: Dictionary = GameState.saga
	if s.story.has(str(e.id)) or e.get("special") == true:
		return "seen"
	if e.get("nation") != null and str(e.nation) != GameState.nation_id:
		return "nation"
	var home := str(e.port)
	if not is_open(home, GameState.year()):
		home = str(_fallback.get(home, home))
	if home != GameState.port_id:
		return "port"
	if e.get("minFame") != null and GameState.fame < int(e.minFame):
		return "fame"
	if e.get("minYear") != null and GameState.year() < int(e.minYear):
		return "year"
	for r in e.get("requires", []) if e.get("requires") is Array else []:
		if not s.story.has(str(r.id)) or (r.get("choice") != null and int(s.story[str(r.id)]) != int(r.choice)):
			return "requires"
	for c in e.get("requiresCards", []) if e.get("requiresCards") is Array else []:
		if not GameState.discovered.has(str(c)):
			return "card"
	return ""

static func stories_here() -> Array:
	return data().story.filter(func(e): return story_block(e) == "")

## 고르기(0부터) → {ok, result, msgs}. 원판 순서: 값 → 돈·명성 → 카드 → 호감
static func story_choose(id: String, i: int) -> Dictionary:
	var e := event(id)
	if e.is_empty() or story_block(e) != "" or i < 0 or i >= e.choices.size():
		return {"ok": false, "why": ["Q_CANT", {}]}
	var c: Dictionary = e.choices[i]
	if c.get("minFame") != null and GameState.fame < int(c.minFame):
		return {"ok": false, "why": ["CR_FAME", {"n": int(c.minFame)}]}
	if c.get("cost") != null and GameState.coins < int(c.cost):
		return {"ok": false, "why": ["CR_COIN", {"n": int(c.cost)}]}
	var msgs: Array = []
	var fx: Dictionary = c.effect if c.get("effect") is Dictionary else {}
	var got := ""
	if c.get("cost") != null:
		GameState.coins -= int(c.cost)
		msgs.append(["FX_COIN", {"n": "-%d" % int(c.cost)}])
	_gain({"coins": fx.get("coins"), "fame": fx.get("fame")}, msgs)
	if fx.get("cardId") != null and GameState.grant_card(str(fx.cardId), "event", msgs, "", str(e.title)):
		got = str(fx.cardId)
	if fx.get("affinity") != null:
		add_affinity(int(fx.affinity), msgs)
	GameState.saga.story[id] = i + 1
	if str(GameState.saga.auto) == id:
		GameState.saga.auto = ""
	GameState.save_game()
	return {"ok": true, "result": str(c.result), "msgs": msgs, "card": got}

## 항구에 닿으면 60%로 중요 인물이 말을 걸어온다(항구 이름·날짜로 정해지는 원판 계산)
static func auto_story() -> String:
	var s: Dictionary = GameState.saga
	if str(s.auto) != "" and story_block(event(str(s.auto))) == "":
		return str(s.auto)
	s.auto = ""
	var sum := 0
	var b := GameState.port_id.to_utf8_buffer()
	for i in b.size():
		sum += b[i] * (i + 4)
	if (sum + GameState.day * 13) % 10 >= 6:
		return ""
	for e in data().story:
		if story_block(e) == "":
			s.auto = str(e.id)
			break
	return str(s.auto)


# ---------- 역사 사건 — 원판 Services/History.luau ----------
static func hist_event(id: String) -> Dictionary:
	data()
	return _hist.get(id, {})

static func hist_day(e: Dictionary) -> int:
	return (int(e.year) - 1517) * 365 + (int(e.get("month", 6)) - 1) * 30

static func hist_tick() -> String:
	var h: Dictionary = GameState.saga.history
	h.fx = (h.fx as Array).filter(func(f): return int(f.until) >= GameState.day)
	if str(h.pending) != "":
		return str(h.pending)
	if str(GameState.saga.auto_port) == GameState.port_id:
		return ""
	var best := ""
	var best_day := 1 << 40
	for e in data().history:
		if int(e.year) >= 1517 and not h.seen.has(str(e.id)):
			var d := hist_day(e)
			if d <= GameState.day and d < best_day:
				best = str(e.id)
				best_day = d
	if best != "":
		h.pending = best
		GameState.saga.auto_port = GameState.port_id
	return best

static func price_mult(pid: String, gid: String) -> float:
	var m := 1.0
	for f in GameState.saga.history.fx:
		if int(f.until) >= GameState.day and f.goods.has(gid) and f.regions.has(str(data().regions.get(pid, ""))):
			m *= float(f.mult)
	return m

## 고를 수 있는 줄: [{label, hint, cost, lock, i}] — 마지막은 이해한 지식을 쓰는 줄
static func hist_options(e: Dictionary) -> Array:
	var out: Array = []
	for i in e.choices.size():
		var c: Dictionary = e.choices[i]
		out.append({"label": str(c.label), "hint": str(c.get("hint", "")), "cost": maxi(0, -int(c.get("coins", 0))), "lock": "", "i": i})
	if e.get("insight") is Dictionary:
		var ins: Dictionary = e.insight
		var known: bool = GameState.reported.get(str(ins.node)) == true
		out.append({"label": "★ " + str(ins.label), "hint": str(ins.get("hint", "")), "cost": maxi(0, -int(ins.get("coins", 0))), "lock": "" if known else GameState.card_name(str(ins.node)), "i": e.choices.size()})
	return out

static func hist_choose(i: int, rng: Callable) -> Dictionary:
	var h: Dictionary = GameState.saga.history
	var e := hist_event(str(h.pending))
	if e.is_empty():
		return {"ok": false, "why": ["Q_CANT", {}]}
	var c: Dictionary
	var insight := false
	if i >= 0 and i < e.choices.size():
		c = e.choices[i]
	elif i == e.choices.size() and e.get("insight") is Dictionary and GameState.reported.get(str(e.insight.node)) == true:
		c = (e.insight as Dictionary).duplicate()
		insight = true
	else:
		return {"ok": false, "why": ["Q_CANT", {}]}
	var msgs: Array = []
	if insight:
		var who := event_person(e)
		if who != "":
			if int(c.get("coins", 0)) > 0: c.coins = int(floor(int(c.coins) * 1.25))
			if int(c.get("fame", 0)) > 0: c.fame = int(ceil(int(c.fame) * 1.25))
			msgs.append(["HI_BOND", {"name": who}])
	if maxi(0, -int(c.get("coins", 0))) > GameState.coins:
		return {"ok": false, "why": ["CR_COIN", {"n": -int(c.coins)}]}
	_gain({"coins": c.get("coins"), "fame": c.get("fame")}, msgs)
	if c.get("chance") is Dictionary:
		var win: bool = rng.call() < float(c.chance.p)
		msgs.append(["HI_WIN" if win else "HI_LOSE", {}])
		_gain(c.chance.win if win else c.chance.lose, msgs)
	var got := ""
	for id in c.get("cards", []) if c.get("cards") is Array else []:
		# 원판: 역사 보상 카드는 도감과 출처만 적고 카드의 돈·명성은 주지 않는다
		if not GameState.discovered.has(str(id)) and not GameState.card_def(str(id)).is_empty():
			GameState.discovered[str(id)] = true
			GameState.card_origins[str(id)] = {"portId": GameState.port_id, "day": GameState.day, "method": "event", "title": str(e.title)}
			msgs.append(["HI_CARD", {"name": GameState.card_name(str(id))}])
			got = str(id)
	if c.get("price") is Dictionary:
		var p: Dictionary = c.price
		h.fx.append({"goods": p.goods, "regions": p.regions, "mult": float(p.mult), "until": GameState.day + int(p.days), "title": str(e.title)})
		msgs.append(["HI_PRICE_UP" if float(p.mult) > 1.0 else "HI_PRICE_DOWN", {"goods": ", ".join((p.goods as Array).map(func(g): return GameState.good_name(str(g)))), "days": int(p.days)}])
	h.seen[str(e.id)] = i + 1
	h.pending = ""
	GameState.saga.auto_port = GameState.port_id
	GameState.save_game()
	return {"ok": true, "result": str(c.label), "msgs": msgs, "card": got}


# ---------- 인물 — 원판 Services/People.luau (학자 만남은 아직 없어 항구·사건으로만 알게 된다) ----------
static func knows(p: Dictionary) -> bool:
	var v: Dictionary = p.get("via", {}) if p.get("via") is Dictionary else {}
	if v.get("event") != null and GameState.saga.history.seen.has(str(v.event)):
		return true
	return v.get("port") != null and GameState.visited.has(str(v.port)) and 1517.0 + GameState.day / 365.0 >= float(p.get("born", 0) if p.get("born") != null else 0) + 25.0

static func people_known(cat := "") -> Array:
	return data().people.filter(func(p): return (cat == "" or str(p.cat) == cat) and knows(p))

static func event_person(e: Dictionary) -> String:
	for p in data().people:
		var linked: bool = (p.get("events") is Array and p.events.has(str(e.id))) or (p.get("via") is Dictionary and str(p.via.get("event", "")) == str(e.id))
		if linked and knows(p):
			return str(p.name)
	return ""

## 인연: 이어진 교역품 값 +1%/명(최대 8%)
static func people_goods(gid: String) -> float:
	var n := 0
	for p in data().people:
		if p.get("goods") is Array and p.goods.has(gid) and p.get("ref") == null and knows(p):
			n += 1
	return 1.0 + minf(0.08, 0.01 * n)

static func people_talk(id: String) -> Array:
	for p in data().people:
		if str(p.id) == id and knows(p) and not GameState.saga.people_talked.has(id):
			GameState.saga.people_talked[id] = true
			GameState.coins += 40
			GameState.fame += 1
			GameState.save_game()
			return [["FX_COIN", {"n": "+40"}], ["FX_FAME", {"n": "+1"}]]
	return []

static func people_claim() -> Array:
	var n := people_known().size()
	for t in data().peopleTiers:
		var k := str(int(t.need))
		if n >= int(t.need) and not GameState.saga.people_claimed.has(k):
			GameState.saga.people_claimed[k] = true
			GameState.coins += int(t.coins)
			GameState.fame += int(t.fame)
			GameState.save_game()
			return ["PP_TIER", {"n": int(t.need), "coins": int(t.coins), "fame": int(t.fame)}]
	return []


# ---------- 의뢰 선택 갈래 — 원판 StoryKit ----------
static func choice_met(need: String) -> bool:
	var kv := need.split("=")
	return kv.size() == 2 and str(GameState.saga.choices.get(kv[0], "")) == kv[1]


# 길잡이 표시 이름만 번역한다. 저장·인물 ID·이야기 판정에는 원문을 유지한다.
const GUIDE_NAME_LANGS := ["en", "ja", "zh_CN"]
const GUIDE_PERSON_NAMES := {
	"겐": ["Gen","ゲン","源"],
	"겐지": ["Genji","ゲンジ","源治"],
	"구스타프 렌": ["Gustav Ren","グスタフ・レン","古斯塔夫·伦"],
	"길드 서기": ["Guild clerk","ギルド書記","行会书记"],
	"닐스": ["Niels","ニールス","尼尔斯"],
	"도현": ["Do-hyeon","ドヒョン","道贤"],
	"돈 페르난도": ["Don Fernando","ドン・フェルナンド","堂·费尔南多"],
	"두아르트 코엘류": ["Duarte Coelho","ドゥアルテ・コエリョ","杜阿尔特·科埃略"],
	"뒤발": ["Duval","デュヴァル","迪瓦尔"],
	"라마": ["Rama","ラーマ","拉玛"],
	"로드리고 데 메나": ["Rodrigo de Mena","ロドリゴ・デ・メナ","罗德里戈·德·梅纳"],
	"로랑": ["Laurent","ローラン","洛朗"],
	"로렌초 단돌로": ["Lorenzo Dandolo","ロレンツォ・ダンドロ","洛伦佐·丹多洛"],
	"린": ["Lin","リン","林"],
	"마르코": ["Marco","マルコ","马尔科"],
	"마사": ["Martha","マーサ","玛莎"],
	"미라": ["Mira","ミラ","米拉"],
	"바스쿠 로부": ["Vasco Lobo","ヴァスコ・ロボ","瓦斯科·洛博"],
	"베르트": ["Bert","ベルト","贝尔特"],
	"베아트리스": ["Beatriz","ベアトリス","贝阿特丽丝"],
	"브로디": ["Brodie","ブロディ","布罗迪"],
	"비토": ["Vito","ヴィト","维托"],
	"세빔 아아": ["Sevim Agha","セヴィム・アー","塞维姆阿迦"],
	"아룬": ["Arun","アルン","阿伦"],
	"아흐메드 알 바르와니": ["Ahmed al-Barwani","アフメド・アルバルワニ","艾哈迈德·巴尔瓦尼"],
	"알론소": ["Alonso","アロンソ","阿隆索"],
	"얀센": ["Jansen","ヤンセン","扬森"],
	"에드먼드 크레인": ["Edmund Crane","エドマンド・クレイン","埃德蒙·克兰"],
	"에리크": ["Erik","エリク","埃里克"],
	"엘레나": ["Elena","エレナ","埃莱娜"],
	"왕 대인": ["Master Wang","王大人","王大人"],
	"왕궁 서기관": ["Palace scribe","王宮書記官","王宫书记官"],
	"요도야": ["Yodoya","ヨドヤ","淀屋"],
	"은행원": ["Bank clerk","銀行員","银行职员"],
	"이사벨": ["Isabel","イサベル","伊莎贝尔"],
	"이츠엘": ["Itzel","イツェル","伊策尔"],
	"잉그리드": ["Ingrid","イングリッド","英格丽德"],
	"장비 담당자": ["Equipment steward","装備係","装备管理员"],
	"제독": ["Admiral","提督","海军上将"],
	"조선공": ["Shipwright","造船職人","造船工"],
	"주마": ["Juma","ジュマ","朱马"],
	"주점 주인": ["Tavern keeper","酒場の主人","酒馆老板"],
	"카드 교관": ["Card instructor","カード指南役","卡牌教官"],
	"카심": ["Qasim","カシム","卡西姆"],
	"탐험 교관": ["Exploration instructor","探検指南役","探险教官"],
	"판 데르 베일": ["Van der Veil","ファン・デル・ヴェイル","范德韦尔"],
	"페데르 스코우": ["Peder Skou","ペーダー・スコウ","佩德尔·斯科乌"],
	"페레이라": ["Pereira","ペレイラ","佩雷拉"],
	"하루": ["Haru","ハル","春"],
	"학자": ["Scholar","学者","学者"],
	"허 첨지": ["Cheomji Heo","ホ・チョムジ","许佥知"],
	"헨드릭 보스": ["Hendrik Bos","ヘンドリク・ボス","亨德里克·博斯"],
}

static func _guide_person(name: String) -> String:
	var index := GUIDE_NAME_LANGS.find(L.lang)
	if index == -1 or not GUIDE_PERSON_NAMES.has(name):
		return name
	return str(GUIDE_PERSON_NAMES[name][index])

# ---------- 길잡이: 지금 이야기에서 할 일 하나 ----------
## {who, text, port, tab, quest} — 이미 있는 의뢰·빚 상태에서만 계산한다(가짜 목표 없음)
static func guide() -> Dictionary:
	var d := drama()
	var n := nation()
	if not d.is_empty() and not d.paid:
		var who := _guide_person(str(n.keeper))
		var pid := str(d.port)
		var left := maxi(0, int(d.debt) - GameState.coins)
		var days := maxi(0, int(d.deadline) - GameState.day)
		var status := L.t("GD_DEBT_OVERDUE" if GameState.day > int(d.deadline) else "GD_DEBT_STATUS", {"n": int(d.debt), "have": GameState.coins, "left": left, "days": days})
		var g: Dictionary = {}
		if left == 0:
			var home: bool = GameState.port_id == pid
			g = {"who": who, "text": L.t("GD_PAY_HERE" if home else "GD_PAY_GO", {"who": _guide_person(str(n.creditor)), "port": GameState.port_name(pid)}), "port": pid, "tab": "people", "quest": "", "action": "creditor" if home else "route"}
		else:
			for row in GameState.quest_board():   # 입문 의뢰를 끝냈으면 보상부터(빚에 보탠다)
				if row.ready and row.here and row.q.get("starterGiver") != null:
					g = _guide_quest(row)
					break
			if g.is_empty():
				for st in stages():
					if not st.done:
						g = _guide_stage(str(st.id), who)
						break
			if g.is_empty(): g = _guide_stage("trade", who)
		g["text"] = status + "\n" + str(g.text)
		g["debt"] = true
		return g
	# 서막과 그 뒤 본편: 우리 나라 큰 줄기 → 진행 중인 의뢰 → 이 항구에서 할 수 있는 의뢰
	var pick: Dictionary = {}
	for row in GameState.quest_board():
		var q: Dictionary = row.q
		if str(q.kind) == "starter_home":  # 기존 afterPrologue 조건을 통과한 집안 의뢰만 안내
			var pid := GameState.start_port(GameState.nation_id)
			var here: bool = GameState.port_id == pid
			return {"who": _guide_person(str(n.keeper)), "text": L.t("GD_HOME_READY" if here else "GD_HOME_RETURN", {"port": GameState.port_name(pid)}), "port": pid, "tab": "quest", "quest": str(q.id), "action": "home_quest" if here else "route"}
		# 집이 있는 항구에서는 다음 살림 목표를, 다른 항구에서는 달성한 단계만 안내한다.
		if str(q.id).begins_with("hm_noble_") and (row.ready or GameState.Homes.owned(GameState.port_id)):
			var mail: Variant = GameState.saga.get("post", {}).get("route_mail", {})
			if not (mail is Dictionary and not mail.is_empty()):
				var home_goal := _guide_quest(row)
				home_goal["action"] = "home_quest"
				if not row.ready:
					var step := int(str(q.id).get_slice("_", 2))
					var hint := str(home_goal.text)
					if str(q.kind) == "home_facility" and GameState.Homes.here(GameState.port_id).get("type") == "father":
						hint = L.t("Q_HOME_UPGRADE")
					elif str(q.kind) == "home":
						hint = L.t("Q_HOME_SECOND")
					home_goal.text = L.t("Q_HOME_STEP", {"step": step, "name": str(home_goal.title)}) + " · " + hint
				return home_goal
		var score := 0
		if row.ready and row.here: score = 120
		elif row.active and row.here: score = 110
		elif str(q.get("strand", "")) == "main" and q.get("nation") != null: score = 100
		elif row.ready: score = 40
		elif row.active: score = 60
		elif q.get("starterGiver") != null: score = 55
		elif str(q.get("strand", "")) == "main": score = 50
		elif row.here: score = 20
		if score > int(pick.get("score", 0)):
			pick = {"score": score, "row": row}
	var growth := _growth_goal(_guide_person(str(n.keeper)))
	if not growth.is_empty() and not growth.has("blocked"):
		return growth
	if pick.is_empty():
		return growth.get("fallback", {})
	var next := _guide_quest(pick.row)
	if growth.has("blocked"):
		next.text = str(growth.blocked) + "\n" + str(next.text)
	return next

## 첫 집에서 본편 첫 장까지, 이미 있는 실제 행동만 한 가지씩 연결한다.
## 이전에 완료한 상태(동료·추천 직책·개조·교역 이익)는 다시 강제하지 않는다.
static func _growth_goal(who: String) -> Dictionary:
	if not GameState.quests_done.has("hm_noble_1") or not GameState.quests_done.has("pr_%s_4" % GameState.nation_id) or GameState.quests_done.has("sc_%s_1" % GameState.nation_id):
		return {}
	# 선장이 편지에서 직접 지정한 목적지는 다른 추천으로 빼앗지 않는다.
	var tracked: Variant = GameState.saga.get("post", {}).get("route_mail", {})
	if tracked is Dictionary and not tracked.is_empty():
		return {}
	var pid: String = GameState.port_id
	if GameState.saga.companions.is_empty():
		var choices: Array = []
		for c in data().companions:
			if str(c.get("scholarId", "")) != "" or (c.get("nation") != null and str(c.nation) != GameState.nation_id): continue
			if recruit_block(c).is_empty(): choices.append(c)
		choices.sort_custom(func(a, b): return int(a.fee) < int(b.fee) or (int(a.fee) == int(b.fee) and str(a.id) < str(b.id)))
		if not choices.is_empty():
			var c: Dictionary = choices[0]
			return {"who": who, "text": L.t("GD_GROW_CREW", {"name": str(c.name), "n": int(c.fee)}), "port": pid, "tab": "people", "quest": "", "action": "growth_crew", "crew_name": str(c.name)}
		return {}
	var good_seat := false
	for id in GameState.saga.companions:
		if seat_of(str(id)) != "" and seat_of(str(id)) == str(data().seat.get(str(id), "")):
			good_seat = true
			break
	if not good_seat:
		for id in GameState.saga.companions:
			var want := str(data().seat.get(str(id), ""))
			if want == "": continue
			var c := comp(str(id))
			if c.is_empty(): continue
			return {"who": who, "text": L.t("GD_GROW_SEAT", {"name": str(c.name), "seat": station_name(want)}), "port": pid, "tab": "people", "quest": "", "action": "growth_board", "crew_id": str(id)}
	var rf = GameState.Refit
	var fitted: Dictionary = rf.st()
	if int(fitted.plating) == 0 and str(fitted.cannon) == "basic":
		var plates: Array = Combat.load_data().get("Plating", [])
		if not plates.is_empty():
			var plate: Dictionary = plates[0]
			var price := int(plate.price)
			var over: bool = rf._over(str(fitted.cannon), 1)
			var why: Array = rf.plate_block()
			if why.is_empty() and not over:
				return {"who": who, "text": L.t("GD_GROW_REFIT", {"n": price}), "port": pid, "tab": "refit", "quest": "", "action": "growth_refit", "plate": true}
			var rows := _near(true)
			if not over and plate.get("techReq") == null and not bool(GameState.port(pid).get("shipyard", false)):
				for row in rows:
					var dst: String = row.port
					if dst == pid or not bool(GameState.port(dst).get("shipyard", false)) or price + int(row.bill) > GameState.coins: continue
					return {"who": who, "text": L.t("GD_GROW_REFIT_GO", {"port": GameState.port_name(dst), "n": price, "bill": int(row.bill)}), "port": dst, "tab": "map", "quest": "", "action": "route"}
			var reason := ""
			if over: reason = L.t("FL_CARGO")
			elif plate.get("techReq") != null: reason = L.t("RF_TECH")
			elif price > GameState.coins: reason = L.t("FL_COINS", {"n": price})
			elif not bool(GameState.port(pid).get("shipyard", false)):
				reason = L.t("GD_GROW_REFIT_ROUTE_BLOCK")
			elif not why.is_empty(): reason = L.t(why[0], why[1])
			var note := L.t("GD_GROW_REFIT_BLOCK", {"why": reason})
			var trade := _guide_stage("trade", who, rows)
			if trade.get("trade", false):
				trade.text = note + "\n" + str(trade.text)
				return trade
			if over:
				return {"who": who, "text": note + "\n" + L.t("GD_GROW_CARGO"), "port": pid, "tab": "goods", "quest": "", "action": "growth_goods"}
			return {"blocked": note, "fallback": {"who": who, "text": note, "port": pid, "tab": "refit", "quest": "", "action": "growth_refit"}}
	var first := Quests.by_id("intro_guild_2")
	if not first.is_empty() and not GameState.quests_done.has(str(first.id)) and GameState.total_profit() < int(first.amount):
		var trade := _guide_stage("trade", who, _near(true))
		if trade.get("trade", false): return trade
	return {}

static func _guide_stage(id: String, who: String, rows_: Array = []) -> Dictionary:
	if id == "trade":
		var rows := _near(true) if rows_.is_empty() else rows_
		var sale_choices: Array = []
		for gid in GameState.cargo:
			var b := best_sale(str(gid), rows)
			if not b.is_empty(): sale_choices.append({"good": str(gid), "sale": b})
		sale_choices.sort_custom(func(a, b): return a.sale.distance < b.sale.distance)
		for choice in sale_choices:
			var gid: String = choice.good
			var b: Dictionary = choice.sale
			if not b.is_empty() and int(b.gain) > 0:
				var here: bool = str(b.port) == GameState.port_id
				return {"who": who, "text": L.t("GD_SELL_HERE" if here else "GD_SELL_GO", {"good": GameState.good_name(str(gid)), "port": GameState.port_name(str(b.port))}), "port": str(b.port), "tab": "goods" if here else "map", "quest": "", "action": "growth_good" if here else "route", "good": gid, "trade": true}
		if GameState.cargo_used() >= GameState.cargo_cap():
			return {"who": who, "text": L.t("ERR_CARGO"), "port": GameState.port_id, "tab": "goods", "quest": ""}
		var p := best_trade(rows)
		if not p.is_empty():
			return {"who": who, "text": L.t("GD_BUY", {"good": p.good_name, "port": GameState.port_name(str(p.port))}), "port": GameState.port_id, "tab": "goods", "quest": "", "good": p.good, "action": "growth_good", "trade": true}
		if rows.size() < 2:
			return {"who": who, "text": L.t("MAP_NO_NEXT"), "port": "", "tab": "map", "quest": ""}
		return {"who": who, "text": L.t("GD_LOOK"), "port": str(rows[1].port), "tab": "map", "quest": ""}
	if id == "gather":
		return {"who": who, "text": L.t("GD_GATHER"), "port": "", "tab": "life", "quest": ""}
	if id == "make":
		return {"who": who, "text": L.t("GD_MAKE"), "port": "", "tab": "life", "quest": ""}
	return {"who": who, "text": L.t("GD_BATTLE"), "port": "", "tab": "map", "quest": "", "intro_stage": id}

static func _guide_quest(row: Dictionary) -> Dictionary:
	var q: Dictionary = row.q
	var who := _guide_person(str(q.speaker)) if q.get("speaker") != null else (_guide_person(str(nation().keeper)) if q.get("nation") != null else "")
	var pid := str(q.portId) if q.get("portId") != null else ""
	var pn: String = GameState.port_name(pid) if pid != "" else ""
	var name: String = Quests.text(q, "name")
	var out := {"who": who, "port": pid, "tab": "quest", "quest": str(q.id), "title": name, "text": Quests.text(q, "summary")}
	if row.ready:
		out.text = L.t("GD_CLAIM", {"q": name}) if row.here else L.t("GD_CLAIM_GO", {"q": name, "port": pn})
	elif str(q.kind) == "understand":   # 아무 데나 뒤지면 헛걸음: 지금 이해할 수 있는 지식이 나오는 자리를 알려 준다
		if not GameState.knowledge_ready().is_empty():
			var here_ok: bool = GameState.has_scholar(GameState.port_id)
			out.text = L.t("GD_REPORT" if here_ok else "GD_REPORT_GO", {"n": GameState.knowledge_ready().size()})
			out.tab = "people"
		else:
			var tg: Array = GameState.study_targets(1)
			if not tg.is_empty():
				out.text = L.t("GD_STUDY", {"site": Explore.site_label(tg[0].site), "port": GameState.port_name(str(tg[0].site.port)), "card": GameState.card_name(str(tg[0].card)), "have": int(row.prog), "need": int(q.amount)})
				out.port = str(tg[0].site.port)
				out.tab = "explore"
	elif str(q.kind) == "deliver":
		var left := int(q.amount) - int(row.prog)
		var have := int(GameState.cargo.get(str(q.goodId), 0))
		var gn: String = GameState.good_name(str(q.goodId))
		if have > 0:
			out.text = L.t("GD_DELIVER" if row.here else "GD_DELIVER_GO", {"good": gn, "n": left, "port": pn})
		else:
			out.text = L.t("GD_FIND", {"good": gn, "n": left, "port": pn})
			out.tab = "goods"
			for route in _near():
				var src: String = route.port
				if (GameState.port(src).get("produces", []) as Array).has(str(q.goodId)) and GameState.buy_lock(src, str(q.goodId)).is_empty() and GameState.buy_price(src, str(q.goodId)) + int(route.bill) <= GameState.coins and GameState.cargo_used() < GameState.cargo_cap():
					out.text += " " + L.t("GD_FIND_AT", {"port": GameState.port_name(src)})
					out.port = src
					break
	elif str(q.kind) == "visit":
		out.text = L.t("GD_VISIT", {"n": int(q.amount) - int(row.prog)})
		out.tab = "map"
	elif str(q.kind) in ["understand", "understand_card"]:
		out.text = L.t("GD_LEARN", {"n": int(q.amount) - int(row.prog)})
		out.tab = "explore" if GameState.knowledge_ready().is_empty() else "port"
	elif GameState.Life.KINDS.has(str(q.kind)):
		out.tab = "life" if row.active else "quest"
	elif q.get("exploreSite") != null:
		out.text = L.t("GD_EXPLORE" if row.here else "GD_EXPLORE_GO", {"port": pn, "site": Explore.site_name(str(q.exploreSite))})
		out.tab = "explore"
	return out

## 항구를 먼저 고른다. 실제 해도 항해 계획과 같은 길이·보급 규칙을 쓴다.
static func route_plan(pid: String) -> Dictionary:
	var a := GameState.port(GameState.port_id)
	var b := GameState.port(pid)
	# 로블록스판 Sailing.luau 와 같이 원판 항로 길이(SeaRoutes.lengthKm, GPT #21850 디코더)를 쓴다. 항로가 없으면 직선×1.25.
	var dist := SeaRoutes.length_km(GameState.port_id, pid, GameState.data.get("Ports", {}))
	if dist <= 0.0:
		dist = Voyage.distance_km(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var w := Voyage.weather(GameState.day, GameState.port_id)
	var band := Voyage.route_wind_mult(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var sd := GameState.ship_def()
	# 원판 Sailing: 배 속도 × 나라 보정 × 동료 보정
	var speed: float = GameState.Fleet.speed(float(sd.get("speed", 7))) * float(GameState.data.get("Nations", {}).get(GameState.nation_id, {}).get("speedMult", 1.0)) * GameState.Saga.speed_mult()
	speed *= 1.0 + GameState.Academy.speed()   # 천문대
	var p: Dictionary
	# Rowed wind clamp and steam fuel are later parity stages; retain their existing plan.
	if bool(sd.get("rowed", false)) or bool(sd.get("steam", false)):
		p = Voyage.plan(speed, GameState.crew + GameState.Fleet.crew(), dist, float(w.wind) * band)
	else:
		p = Voyage.ship_plan(speed, GameState.crew + GameState.Fleet.crew(), dist, float(w.wind), band, sd.get("trait", {}))
	p["weather"] = w
	p["band"] = band
	return p

## 알려진 항구만, 보급 한도·예산 안에서 가까운 길부터. 현재 항구도 판매/납품에 포함한다.
static func _near(native_only := false) -> Array:
	var rows: Array = [{"port": GameState.port_id, "distance": 0.0, "bill": 0}]
	for pid in GameState.data.Ports:
		if pid == GameState.port_id or not is_open(pid, GameState.year()): continue
		if GameState.knowledge(pid) not in ["visited", "known"]: continue
		if native_only and not SeaRoutes.has_native_route(GameState.port_id, str(pid)): continue
		var plan := route_plan(str(pid))
		var need := maxi(0, int(plan.supplies) - GameState.supplies)
		var bill: int = need * GameState.svc_cost(GameState.SUPPLY_COST)
		if int(plan.supplies) > GameState.MAX_SUPPLIES or bill > GameState.coins: continue
		rows.append({"port": str(pid), "distance": float(plan.distance), "bill": bill})
	rows.sort_custom(func(a, b): return a.distance < b.distance)
	return rows

## 지금 화물: 가까운 실수익 가능한 곳(관세·이번 항해 보급 비용 고려).
static func best_sale(gid: String, rows: Array = []) -> Dictionary:
	var cost := float(GameState.basis.get(gid, 0.0))
	var n := int(GameState.cargo.get(gid, 0))
	if n <= 0: return {}
	if rows.is_empty(): rows = _near()
	for row in rows:
		var pid: String = row.port
		var gross := GameState.sell_price(pid, gid)
		var g := float(gross) - floorf(float(gross) * GameState.tariff_rate(pid)) - cost
		if g > 0.0 and g * n > float(row.bill):
			return {"port": pid, "gain": int(ceilf(g)), "distance": row.distance}
	return {}

## 가까운 항구부터: 한 개 살 돈+보급, 화물 여유, 허가, 양의 예상 이익. 실제 매매는 기존 규칙.
static func best_trade(rows: Array = []) -> Dictionary:
	if GameState.cargo_used() >= GameState.cargo_cap(): return {}
	if rows.is_empty(): rows = _near()
	for row in rows:
		var pid: String = row.port
		if pid == GameState.port_id: continue
		var best := {}
		for gid in GameState.port(GameState.port_id).get("produces", []):
			if not GameState.buy_lock(GameState.port_id, str(gid)).is_empty(): continue
			var cost: int = GameState.buy_price(GameState.port_id, str(gid))
			if cost <= 0 or cost + int(row.bill) > GameState.coins: continue
			var gross := GameState.sell_price(pid, str(gid))
			var g := gross - int(floorf(float(gross) * GameState.tariff_rate(pid))) - cost
			var count := mini(GameState.cargo_cap() - GameState.cargo_used(), int(floorf(float(GameState.coins - int(row.bill)) / cost)))
			if g > int(best.get("gain", 0)) and g * count > int(row.bill):
				best = {"gain": g, "good": str(gid), "good_name": GameState.good_name(str(gid)), "port": pid}
		if not best.is_empty():
			best["text"] = L.t("GD_BUY", {"good": best.good_name, "port": GameState.port_name(best.port)})
			return best
	return {}
