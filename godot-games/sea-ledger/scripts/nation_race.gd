extends RefCounted
## 나라별 기술 나무와 경쟁(data/nation_tech.json). 오너 2026-12-27 「국가별 기술나무 공유 · 항구/국가 발전도 연계 · 국가간 경쟁」
##  1) 나라 힘 = 그 나라 항구들의 활력(원본 HarborGrow.vit0) × 발전도. 투자해서 항구를 키우면 그 나라 연구가 빨라진다.
##  2) 연구는 날마다 쌓이고, 이웃 나라가 이미 아는 기술은 절반의 품으로 배운다(퍼짐).
##  3) 선장은 외국 항구에서 기술 하나를 배워 두었다가 다른 나라 항구에 전할 수 있다(공유).
##  4) 가장 먼저 익힌 나라가 연대기에 남는다.
##  5) 정치·경제·군사·문화·예술·기술 여섯 점수(0~100)로 겨루고, 점수가 높으면 나라 힘이 커져 다시 기술이 빨라진다(순환 고리).
##  6) 통치자가 미는 분야를 먼저 익힌다. 기술과 발전도가 함께 차면 건물이 서고 그 일을 하는 주민이 부두에 나온다.
## 값·보상·세금은 건드리지 않는다. 같은 저장이면 늘 같은 결과(주사위 없음).
## 한 번에 켜고 끄는 스위치: 나라 연구·사건·외교·전쟁·연구 생산·학회·박람회. 오너 2026-12-27 15:25 「추후 구현, 일단 정리 먼저」
static var live := false
## 서막을 마치면 세상이 움직인다(오너 2026-12-27 20:42 "내 지시사항 미구현 구현시켜"). 그날부터 센다: 지나간 날은 거슬러 셈하지 않는다
static func wake(out: Array = []) -> void:
	live = GameState.quests_done.has("pr_%s_4" % GameState.nation_id)
	if live and not st().has("on"):
		st()["on"] = GameState.day
		st().day = GameState.day
		out.append(["RACE_WAKE", {}])
const COST := 2200.0         # 뿌리 기술 하나에 드는 품(힘 1인 나라가 하루에 1). 앞선 나라가 대략 3년에 하나
const SPREAD := 0.5
const LEARN_TONGUE := 3      # 학문 카드가 없어도 그 나라 말이 술집 말만큼 트였으면 배울 수 있다
const FIELDS := ["agri", "craft", "commerce", "sea", "medicine", "politics", "art", "culture", "learning"]
static var _d := {}
static var _t := {}
static var _b := {}

static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/nation_tech.json"))
		for t in _d.techs: _t[t.id] = t
	return _d

static func tech(id: String) -> Dictionary:
	data()
	return _t.get(id, {})

static func tech_name(id: String) -> String:
	var n: Dictionary = tech(id).get("name", {})
	return str(n.get(L.lang, n.get("ko", id)))

static func st() -> Dictionary:
	if (GameState.saga.get("race", {}) as Dictionary).is_empty():
		GameState.saga["race"] = {"day": GameState.day, "pts": {}, "add": {}, "seed": {}, "aim": "", "book": "", "gave": 0, "news": []}
	return GameState.saga.race

static func nation_of(pid: String) -> String:
	var c := str(GameState.port(pid).get("country", ""))
	return c if data().nations.has(c) else ""

static func knows(nid: String, tid: String) -> bool:
	return data().nations.has(nid) and ((_d.nations[nid].know as Array).has(tid) or (st().add.get(nid, {}) as Dictionary).has(tid))

static func count(nid: String, field := "") -> int:
	var n := 0
	for t in data().techs:
		if (field == "" or t.field == field) and knows(nid, t.id): n += 1
	return n

static func open_for(nid: String, tid: String) -> bool:   # 앞선 기술을 다 아는가
	for a in tech(tid).after:
		if not knows(nid, a): return false
	return true

## 나라 힘: 항구가 많다고 곱절로 세지지 않게 항구 수의 제곱근으로 나눈다
static func power(nid: String) -> float:
	var sum := 0.0
	var ps: Array = data().nations[nid].ports
	var vit: Dictionary = GameState.data.get("HarborGrow", {}).get("vit0", {})
	for p in ps:
		var v: Variant = HarborGrow.at_year(vit.get(p, []), GameState.year())
		sum += (float(v) if v != null else 1.0) * (1.0 + 0.5 * (GameState.harbor_level(p) - 1))
	return sum / sqrt(maxf(1.0, ps.size())) * (0.7 + 0.6 * total(nid) / 100.0) * mood(nid) * GameState.Ties.mult(nid)

static func cost(nid: String, tid: String) -> float:
	if (st().seed.get(nid, {}) as Dictionary).has(tid): return 0.0
	var c := COST * float(tech(tid).tier)
	var best := 1.0
	for m in data().nations[nid].near:
		if knows(str(m), tid) and not GameState.Ties.at_war(nid, str(m)): best = minf(best, 0.35 if GameState.Ties.pact(nid, str(m)) else SPREAD)   # 약조를 맺은 사이는 더 빨리, 싸우는 사이는 막힌다
	return c * best

## 지금 익히는 기술: 우리 나라는 권한 것, 다른 나라는 품이 적은 것부터(잘하는 분야는 더 먼저)
static func target(nid: String) -> String:
	if nid == GameState.nation_id and st().aim != "" and not knows(nid, st().aim) and open_for(nid, st().aim): return st().aim
	var best := ""
	var bc := INF
	var gap := behind(nid)
	for t in data().techs:
		if knows(nid, t.id) or not open_for(nid, t.id): continue
		var c := cost(nid, t.id) * (0.6 if t.field == ruler(nid).lean else (0.8 if t.field == _d.nations[nid].lean else 1.0)) * (0.7 if gap.has(t.id) else 1.0)
		if c < bc:
			bc = c
			best = t.id
	return best

## 맞수: 오가는 이웃 가운데 종합 점수가 바로 위인 나라(없으면 바로 아래). 스스로 따라잡으려 든다
static func rival(nid: String) -> String:
	if not _memo.has("r:" + nid): _memo["r:" + nid] = _rival(nid)
	return _memo["r:" + nid]

static func _rival(nid: String) -> String:
	var mine := total(nid)
	var up := ""
	var dn := ""
	for m in data().nations[nid].near:
		var v := total(m)
		if v >= mine and (up == "" or v < total(up)): up = m
		elif v < mine and (dn == "" or v > total(dn)): dn = m
	return up if up != "" else dn

static func behind(nid: String) -> Dictionary:   # 맞수는 알고 나는 모르는 기술
	var o := {}
	var r := rival(nid)
	if r != "": for t in _d.techs: if knows(r, t.id) and not knows(nid, t.id): o[t.id] = true
	return o

static func days_left(nid: String) -> int:
	var t := target(nid)
	return -1 if t == "" else maxi(1, ceili((cost(nid, t) - float(st().pts.get(nid, 0.0))) / maxf(0.01, power(nid))))

static func progress(nid: String) -> float:
	var t := target(nid)
	return 0.0 if t == "" else clampf(float(st().pts.get(nid, 0.0)) / maxf(1.0, cost(nid, t)), 0.0, 1.0)

## 입항할 때: 지나간 날만큼 모든 나라가 한 걸음씩(날짜 순서대로 익힌다)
static func arrive(out: Array) -> void:
	if not live: wake(out)
	if not live: return
	_memo.clear()
	var s := st()
	var from := int(s.day)
	var n := clampi(GameState.day - from, 0, 3650)
	s.day = maxi(from, GameState.day)
	_reign(from, out)
	var pw := {}
	var left := n
	while left > 0:
		var step := mini(left, maxi(5, ceili(n / 8.0)))   # 긴 항해도 여덟 번 안에 센다(휴대폰에서 멈칫하지 않게)
		left -= step
		var moved := happen(GameState.day - left, out)
		moved = luck(GameState.day - left, out) or moved
		moved = GameState.Ties.step(GameState.day - left, out) or moved
		if moved or pw.is_empty():   # 사건이 있으면 나라 힘을 다시 잰다
			for nid in data().nations: pw[nid] = power(nid)
		for nid in _d.nations:
			var t := target(nid)
			if t == "": continue
			s.pts[nid] = float(s.pts.get(nid, 0.0)) + float(pw[nid]) * step
			var c := cost(nid, t)
			if float(s.pts[nid]) >= c:
				s.pts[nid] = float(s.pts[nid]) - c
				_gain(nid, t, GameState.day - left, out)
	sync(out)

static func _gain(nid: String, tid: String, day: int, out: Array) -> void:
	_memo.clear()
	var s := st()
	var first: bool = not data().nations.keys().any(func(m): return knows(m, tid))
	if not s.add.has(nid): s.add[nid] = {}
	s.add[nid][tid] = day
	if s.aim == tid and nid == GameState.nation_id: s.aim = ""
	(s.news as Array).push_front([day, nid, tid, first])
	if s.news.size() > 40: s.news.resize(40)
	if nid == GameState.nation_id or first or nid == nation_of(GameState.port_id):
		out.append(["RACE_FIRST" if first else "RACE_GOT", {"nation": GameState.nation_name(nid), "tech": tech_name(tid)}])

# ---------- 통치자 ----------
static func ruler(nid: String, y := -1) -> Dictionary:
	if y < 0: y = GameState.year()
	var r: Array = data().nations[nid].rulers[0]
	for q in _d.nations[nid].rulers: if y >= int(q[0]): r = q
	return {"from": int(r[0]), "name": (str(r[1]) if L.lang == "ko" else str(r[2])) if r[1] != "" else L.t("RACE_RULER"), "lean": str(r[3])}

static func _reign(from_day: int, out: Array) -> void:   # 우리 나라와 지금 이 항구 나라의 임금이 바뀌면 소식
	var was := 1517 + int(floor(from_day / 365.0))
	for nid in data().nations:
		var a := ruler(nid, was)
		var b := ruler(nid)
		if a.from == b.from: continue
		(st().news as Array).push_front([GameState.day, nid, "*", false])
		if nid in [GameState.nation_id, nation_of(GameState.port_id)]: out.append(["RACE_REIGN", {"nation": GameState.nation_name(nid), "name": b.name, "f": L.t("RACE_F_" + str(b.lean).to_upper())}])

# ---------- 여섯 점수(0~100) ----------
const SCORES := ["politics", "economy", "army", "culture", "art", "tech"]
const OF := {"politics": ["council", "port_law", "ledger", "academy", "waterwork", "hygiene"], "economy": ["ledger", "port_law", "crane", "watermill", "spice", "granary", "sugar", "polder"],
	"army": ["forge", "furnace", "powder", "carvel", "squadron"], "culture": ["academy", "printing", "dome", "council", "anatomy", "star_nav"], "art": ["carving", "jewel", "kiln", "dye", "glass", "cabinet", "sericulture", "perfume"]}

static func _share(nid: String, l: Array) -> float:
	var n := 0
	for t in l: if knows(nid, t): n += 1
	return float(n) / l.size()

static func score(nid: String, k: String) -> int:
	var ps: Array = data().nations[nid].ports
	var lv := 0.0
	var yards := 0
	var live := 0.0
	var vit: Dictionary = GameState.data.get("HarborGrow", {}).get("vit0", {})
	for p in ps:
		var g := (GameState.harbor_level(p) - 1) / 4.0
		lv += g
		if GameState.port(p).get("shipyard", false): yards += 1
		var v: Variant = HarborGrow.at_year(vit.get(p, []), GameState.year())
		live += (float(v) if v != null else 1.0) * (1.0 + g * 2.0)
	lv /= maxf(1.0, ps.size())
	var x := 0.0
	match k:
		"tech": x = count(nid) / float(data().techs.size())
		"politics": x = 0.60 * _share(nid, OF.politics) + 0.22 * lv + 0.18 * clampf((GameState.year() - int(ruler(nid).from)) / 8.0, 0.0, 1.0)   # 새 임금 아래서는 자리가 잡힐 때까지 흔들린다
		"economy": x = 0.45 * _share(nid, OF.economy) + 0.55 * (1.0 - exp(-live / 9.0))
		"army": x = 0.60 * _share(nid, OF.army) + 0.25 * (1.0 - exp(-yards / 2.0)) + 0.15 * lv
		_: x = 0.72 * _share(nid, OF[k]) + 0.28 * lv
	return roundi(clampf(x, 0.0, 1.0) * 100.0)

static var _memo := {}
static func total(nid: String) -> int:
	if not _memo.has(nid): _memo[nid] = _total(nid)
	return _memo[nid]

static func _total(nid: String) -> int:
	var n := 0
	for k in SCORES: n += score(nid, k)
	return roundi(n / 6.0)

## 순위 [[나라, 점수, 맨 먼저 익힌 수, 힘]]. k 가 비면 종합
static func ranking(k := "") -> Array:
	var l: Array = []
	for nid in data().nations: l.append([nid, total(nid) if k == "" else score(nid, k), firsts(nid), power(nid)])
	l.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else (a[2] > b[2] if a[2] != b[2] else (a[3] > b[3] if a[3] != b[3] else a[0] < b[0])))
	return l

static func firsts(nid: String) -> int:
	var n := 0
	for t in st().add.get(nid, {}):
		var d := int(s_day(nid, t))
		if not data().nations.keys().any(func(m): return m != nid and ((_d.nations[m].know as Array).has(t) or s_day(m, t) < d or (s_day(m, t) == d and _d.nations.keys().find(m) < _d.nations.keys().find(nid)))): n += 1
	return n

static func s_day(nid: String, tid: String) -> int:
	return int((st().add.get(nid, {}) as Dictionary).get(tid, 99999999))

# ---------- 배워 두기 · 전하기 ----------
static func understands(tid: String) -> bool:   # 필요한 학문 가운데 하나의 카드라도 찾아 두었는가
	if _b.is_empty():
		var k = load("res://scripts/knowledge.gd")
		for n in k.data().nodes:
			for d in [str(n.disc)] + (k.data().belongs.get(str(n.id), []) as Array):
				if not _b.has(d): _b[d] = []
				_b[d].append(str(n.id))
	for d in tech(tid).needs:
		for c in _b.get(str(d), []):
			if GameState.discovered.has(c): return true
	return false

static func learn_block(tid: String) -> Array:
	var nid := nation_of(GameState.port_id)
	if nid == "" or not knows(nid, tid): return ["RACE_NO_HERE", {}]
	if st().book == tid: return ["RACE_HAVE", {}]
	if nid != GameState.nation_id and not understands(tid) and GameState.Tongues.level(GameState.Tongues.of_port(GameState.port_id)) < LEARN_TONGUE:
		return ["RACE_NEED", {"d": ", ".join((tech(tid).needs as Array).map(func(d): return L.t("DISC_" + str(d))))}]
	return []

static func learn(tid: String) -> Array:
	var b := learn_block(tid)
	if not b.is_empty(): return [b]
	st().book = tid
	GameState.save_game()
	return [["RACE_LEARNED", {"tech": tech_name(tid)}]]

static func give_block() -> Array:
	var nid := nation_of(GameState.port_id)
	var tid: String = st().book
	if nid == "" or tid == "": return ["RACE_NO_BOOK", {}]
	if knows(nid, tid) or (st().seed.get(nid, {}) as Dictionary).has(tid): return ["RACE_KNOWN", {}]
	return []

static func give() -> Array:
	var b := give_block()
	if not b.is_empty(): return [b]
	var nid := nation_of(GameState.port_id)
	var tid: String = st().book
	var out: Array = [["RACE_GAVE", {"nation": GameState.nation_name(nid), "tech": tech_name(tid)}]]
	st().book = ""
	st().gave = int(st().gave) + 1
	if not st().has("bond"): st()["bond"] = {}
	GameState.Ties.add(GameState.nation_id, nid, 10)
	st().bond[nid] = int(st().bond.get(nid, 0)) + 1   # 나눈 만큼 우의가 쌓인다
	if open_for(nid, tid):
		_gain(nid, tid, GameState.day, out)
		sync(out)
	else:
		if not st().seed.has(nid): st().seed[nid] = {}
		st().seed[nid][tid] = true
		out.append(["RACE_SEED", {}])
	GameState.save_game()
	return out

static func aim(tid: String) -> void:
	st().aim = "" if st().aim == tid else tid
	GameState.save_game()

# ---------- 사건(data/nation_events.json): 실제 역사대로 흐르되, 조건이 맞으면 다른 결말로 ----------
static var _ev: Array = []
static func events() -> Array:
	if _ev.is_empty(): _ev = JSON.parse_string(FileAccess.get_file_as_string("res://data/nation_events.json"))
	return _ev

static func bond(nid: String) -> int:   # 우의 = 나눈 기술 수 + 나라 호감 25마다 하나
	return int((st().get("bond", {}) as Dictionary).get(nid, 0)) + maxi(0, GameState.Diplo.rep_of(nid)) / 25

static func met(c: Array) -> bool:
	match str(c[0]):
		"bond": return bond(c[1]) >= int(c[2])
		"tech": return knows(c[1], c[2])
	return score(c[1], c[2]) >= int(c[3])

## 그날까지 벌어진 사건을 처리. 벌어진 것이 있으면 참. 이야기 시작 전의 일은 역사대로 지나간 것으로 본다
static func happen(day: int, out: Array) -> bool:
	var s := st()
	if not s.has("past"): s["past"] = {}
	var any := false
	for e in events():
		if int(e.day) > day: break
		if s.past.has(e.id): continue
		var other: bool = not (e["if"] as Array).is_empty() and (e["if"] as Array).all(met)
		s.past[e.id] = other
		any = true
		for f in (e.alt_do if other else e["do"]):
			if f[0] == "tech":
				if not knows(f[1], f[2]): _gain(f[1], f[2], int(e.day), out)
			else:
				if not s.has("mood"): s["mood"] = []
				(s.mood as Array).append([f[1], float(f[2]), int(e.day) + int(f[3])])
		(s.news as Array).push_front([int(e.day), str(e.nations[0]), "!" + str(e.id), other])
		var i := 0 if L.lang == "ko" else 1
		out.append(["RACE_EVENT_ALT" if other else "RACE_EVENT", {"t": e.title[i], "x": (e.alt if other else e.text)[i]}])
	if s.has("mood"): s.mood = (s.mood as Array).filter(func(m): return int(m[2]) >= day)
	return any

# ---------- 재해와 호황(원본 WorldEvents 이름·지역·날수·막아 주는 학문). 돈 손해·값 변화는 아직 옮기지 않았다 ----------
const LUCK_GAP := 45
const LAND := {"portugal": "europe", "spain": "europe", "england": "europe", "france": "europe", "netherlands": "europe", "denmark": "europe", "sweden": "europe", "venice": "europe", "ottoman": "europe", "china": "far_east", "korea": "far_east", "japan": "far_east", "malabar": "indian", "swahili": "indian", "new_spain": "new_world"}

static func luck(day: int, out: Array) -> bool:   # 마흔닷새마다 한 지역에 한 가지. 이야기마다 순서가 다르고, 같은 저장이면 같다
	var s := st()
	var n := day / LUCK_GAP
	if int(s.get("luck", n if day < LUCK_GAP else n - 1)) >= n:
		if not s.has("luck"): s["luck"] = n
		return false
	s["luck"] = n
	var y := 1517 + day / 365
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%s|%d" % [GameState.nation_id, s.get("start", s.day), n])
	var l: Array = GameState.Diplo.data().events.filter(func(q): return y >= int(q.frm) and y <= int(q.to))
	var e: Dictionary = l[r.randi() % l.size()]
	var rs: Array = e.regions.filter(func(q): return LAND.values().has(q))
	if rs.is_empty(): return false
	var reg: String = rs[r.randi() % rs.size()]
	var bad: bool = e.kind == "disaster"
	if not s.has("mood"): s["mood"] = []
	for nid in LAND:
		if LAND[nid] != reg: continue
		var ready := false   # 막아 주는 학문을 함께 발표해 둔 항구가 있으면 덜 다친다
		for p in _d.nations[nid].ports: ready = ready or GameState.Academy.level(p, str(e.guard)) > 0
		(s.mood as Array).append([nid, (0.95 if ready else 0.82) if bad else 1.15, day + int(e.days)])
	(s.news as Array).push_front([day, "", "?" + str(e.id) + ":" + reg, bad])
	if reg in [LAND.get(GameState.nation_id, ""), LAND.get(nation_of(GameState.port_id), "")]:
		out.append(["RACE_BAD" if bad else "RACE_GOOD", {"t": luck_title(e, reg)}])
	return true

static func luck_title(e: Dictionary, reg: String) -> String:
	return str(e.title if L.lang == "ko" else e.en).replace("{r}", L.t("LAND_" + reg.to_upper()))

static func mood(nid: String) -> float:   # 전쟁·재해·평화가 남긴 힘의 오르내림
	var m := 1.0
	for q in st().get("mood", []): if q[0] == nid and int(q[2]) >= GameState.day: m *= float(q[1])
	return clampf(m, 0.4, 1.6)

# ---------- 기술 → 건축물 · 교역품 ----------
## 이 항구에 선 건물과 곧 설 건물 {up:[id], next:[[id, 까닭]]}. 발전도와 나라 기술이 함께 있어야 선다
static func buildings(pid: String) -> Dictionary:
	var nid := nation_of(pid)
	var out := {"up": [], "next": []}
	if nid == "": return out
	var lv := GameState.harbor_level(pid)
	for b in data().buildings:
		var d: Dictionary = _d.buildings[b]
		if not (d.at as Array).has(nid): continue
		var k: bool = knows(nid, d.tech)
		if k and lv >= int(d.min): out.up.append(b)
		elif k or lv >= int(d.min): out.next.append([b, "level" if k else "tech"])
	return out

## 이 항구에서 볼 수 있는 일꾼: 발전도와 그 일을 여는 기술이 함께 있어야 한다. 나라 표에 없는 항구는 발전도만 본다
static func jobs(pid: String) -> Array:
	var nid := nation_of(pid)
	var lv := GameState.harbor_level(pid)
	var out: Array = []
	for j in data().jobs:
		var d: Dictionary = _d.jobs[j]
		if int(d.stage) <= lv and (d.tech == "" or nid == "" or knows(nid, d.tech)): out.append(j)
	return out

static func job_name(j: String) -> String:
	var n: Dictionary = data().jobs[j].name
	return str(n.get(L.lang, n.en))

static func b_name(b: String) -> String: return str(data().buildings[b].name)

# ---------- 연구 → 생산: 원료 + 나라 기술 + 항구 발전도가 차면 그 항구가 가공품을 새로 판다 ----------
## 값은 원본 Goods.basePrice 그대로, 있던 특산품은 건드리지 않는다. 늘어난 것은 저장하지 않고 기술·발전도에서 다시 센다.
static var _grow := {}
static var _base := {}

static func growth() -> Dictionary:
	if _grow.is_empty(): _grow = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_growth.json"))
	return _grow

static func base_goods(pid: String) -> Array:   # 원본 특산품
	return _base.get(pid, GameState.port(pid).get("produces", []))

## 이 항구에서 연구로 새로 만들 수 있는 것 [[교역품, 단계, 기술, 지금 만드나]]
static func crafts(pid: String) -> Array:
	var nid := nation_of(pid)
	var out: Array = []
	if nid == "": return out
	var de: Array = GameState.port(pid).get("demands", [])
	for c in growth().ports.get(pid, {}).get("craft", []):
		var g := "p_" + str(c[0]).substr(2)
		if base_goods(pid).has(g) or de.has(g) or not GameState.data.Goods.has(g): continue
		var t := ""
		for q in data().techs: if (q.goods as Array).has(c[0]): t = q.id
		if t != "": out.append([g, int(c[1]), t, knows(nid, t) and GameState.harbor_level(pid) >= int(c[1])])
	return out

static func sync(out: Array = []) -> void:
	_memo.clear()
	if not live: return
	for nid in data().nations:
		for p in _d.nations[nid].ports:
			var pt: Dictionary = GameState.data.Ports[p]
			if not _base.has(p): _base[p] = (pt.produces as Array).duplicate()
			var l: Array = (_base[p] as Array).duplicate()
			for c in crafts(p):
				if not c[3]: continue
				l.append(c[0])
				if not (pt.produces as Array).has(c[0]) and (nid == GameState.nation_id or p == GameState.port_id):
					out.append(["RACE_MADE", {"port": GameState.port_name(p), "good": GameState.good_name(c[0])}])
			pt.produces = l
