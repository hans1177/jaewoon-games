extends RefCounted
## 학회 — 연구 → 논문 공동 발표 → 기술이 되는 길. 원판 Services/Knowledge.luau JointPresent 숫자 그대로(기여 점수·명성 4+점수·지원금 20×점수·45일 쉼·기술 단계 6/16/32/60).
## 다른 점: 1517년에는 원판 실존 학자가 아직 없어, 서재가 있는 항구에는 이름 없는 고장 학자가 학문 셋을 맡는다. 단계가 오르면 그 나라가 관련 기술을 익힌다(nation_race).
## 아직 없는 것: 완료한 지식 의뢰 점수, 동료 연구 도움.
const MarineSpecialty = preload("res://scripts/marine_specialty.gd")
const STEPS := [6, 16, 32, 60]
const WAIT := 45
const BASIC := ["astronomy", "physics", "chemistry", "botany", "zoology", "mineralogy", "geography", "medicine", "architecture", "shipbuilding", "linguistics", "history", "philosophy", "commerce", "mathematics", "art"]

static func st() -> Dictionary:
	if (GameState.saga.get("academy", {}) as Dictionary).is_empty(): GameState.saga["academy"] = {"last": {}, "tech": {}, "papers": []}
	return GameState.saga.academy

static func points(pid: String, disc: String) -> int:
	return int((st().tech.get(pid, {}) as Dictionary).get(disc, 0))

static func level(pid: String, disc: String) -> int:
	var n := 0
	for i in STEPS.size(): if points(pid, disc) >= STEPS[i]: n = i + 1
	return n

static func tech_sum(pid: String) -> int:
	var n := 0
	for d in st().tech.get(pid, {}): n += level(pid, d)
	return n

static func disc_name(d: String) -> String:
	if L.t("DISC_" + d) != "DISC_" + d: return L.t("DISC_" + d)
	for x in GameState.Knowledge.data().disciplines: if str(x.id) == d: return str(x.name)
	return d

## 지금 이 항구의 학자들 [{name, disc:[], line}]
static func scholars(pid: String) -> Array:
	if not GameState.has_scholar(pid): return []
	var y: int = GameState.year()
	var l: Array = (GameState.Diplo.data().scholars as Array).filter(func(s): return s.port == pid and y >= int(s["from"]) and y <= int(s.to))
	if l.is_empty():
		var h := absi(hash(pid + "scholar"))
		var ds: Array = []
		for i in 3: ds.append(BASIC[(h + i * 5) % BASIC.size()])
		l = [{"id": "", "name": L.t("AC_LOCAL"), "disc": ds, "line": ""}]
	return l

static func understood(disc: String) -> int:
	var n := 0
	for x in GameState.Knowledge.data().nodes: if str(x.disc) == disc and GameState.reported.get(str(x.id)) == true: n += 1
	return n

static func block(pid: String, disc: String) -> Array:
	if not scholars(pid).any(func(s): return (s.disc as Array).has(disc)): return ["AC_NEED_LIB", {}]
	if understood(disc) < 1: return ["AC_NEED_CARD", {"d": disc_name(disc)}]
	var left: int = (30 if built(pid, "hall") else WAIT) - (GameState.day - int(st().last.get(pid + ":" + disc, -999)))
	return ["AC_WAIT", {"n": left}] if left > 0 else []

static func present(disc: String) -> Array:
	var pid := GameState.port_id
	var b := block(pid, disc)
	if not b.is_empty(): return [b]
	var sc: Dictionary = scholars(pid).filter(func(s): return (s.disc as Array).has(disc))[0]
	var pts := understood(disc) * 2
	var gave := PackedStringArray()
	for g in GameState.Diplo.data().goods.get(disc, []):   # 관련 물건 견본: 가진 만큼 셋까지
		var n := mini(3, int(GameState.cargo.get(g, 0)))
		if n <= 0: continue
		GameState.cargo[g] = int(GameState.cargo[g]) - n
		if int(GameState.cargo[g]) <= 0: GameState.cargo.erase(g)
		pts += n
		gave.append("%s %d" % [GameState.good_name(g), n])
	if built(pid, "hall"): pts = int(floor(pts * 1.5))   # 학술원(원판 jointMult)
	var was := level(pid, disc)
	var before_points := points(pid, disc)
	var s := st()
	var before_papers := (s.papers as Array).size()
	s.last[pid + ":" + disc] = GameState.day
	if not s.tech.has(pid): s.tech[pid] = {}
	s.tech[pid][disc] = points(pid, disc) + pts
	(s.papers as Array).append([GameState.day, pid, disc])
	GameState.fame += 4 + pts
	GameState.coins += 20 * pts
	var out: Array = [["AC_DONE", {"name": sc.name, "d": disc_name(disc), "fame": 4 + pts, "coins": 20 * pts}]]
	if not gave.is_empty(): out.append(["AC_GAVE", {"l": ", ".join(gave)}])
	out.append(["AC_POINTS", {"port": GameState.port_name(pid), "d": disc_name(disc), "n": pts, "lv": level(pid, disc)}])
	GameState.Saga.add_affinity(2, out)
	var technology := {}
	if level(pid, disc) > was:
		technology = _use(pid, disc, out)
		GameState.Race.sync(out)
	if MarineSpecialty.record_paper(pid, disc, before_points, before_papers, technology):
		out.append(["MARINE_MILESTONE_ADVANCED", {}])
	GameState.save_game()
	return out

static func under(disc: String, need: String) -> bool:   # 야금학은 광물학 갈래처럼, 세부 학문은 부모를 거슬러 올라가 맞춘다
	var by := {}
	for x in GameState.Knowledge.data().disciplines: by[str(x.id)] = str(x.get("parent", ""))
	var d := need
	for i in 6:
		if d == disc: return true
		d = str(by.get(d, ""))
		if d == "": return false
	return false

static func _use(pid: String, disc: String, out: Array) -> Dictionary:   # 단계가 오른 논문은 기술이 된다
	var R = GameState.Race
	var nid: String = R.nation_of(pid)
	if nid == "": return {}
	var wait := ""
	for t in R.data().techs:
		if R.knows(nid, t.id) or not (t.needs as Array).any(func(n): return under(disc, str(n))): continue
		if R.open_for(nid, t.id):
			out.append(["AC_TECH", {"tech": R.tech_name(t.id)}])
			R._gain(nid, t.id, GameState.day, out)
			return {"id": str(t.id), "kind": "known"}
		if wait == "" and not (R.st().seed.get(nid, {}) as Dictionary).has(t.id): wait = t.id
	if wait != "":
		if not R.st().seed.has(nid): R.st().seed[nid] = {}
		R.st().seed[nid][wait] = true
		out.append(["AC_SEED", {"tech": R.tech_name(wait)}])
		return {"id": wait, "kind": "seed"}
	return {}

# ---------- 박람회 — 원판 Knowledge.luau expoPieces·Expo 숫자 그대로(자리 3+발전도, 값 4/8/16/32/64, 첫 전시 1.5배, 표본1·박제1.3(30)·생체1.7(80), 메달 25/60/120, 상금 점수×6, 명성 점수÷4+3×발전도, 90일) ----------
## 아직 없는 것: 개량 교역품 점수(지식 효과가 물건 값을 올리는 규칙이 고도판에 없다).
const EXPO_WAIT := 90
const FORMS := {"specimen": [1.0, 0], "taxidermy": [1.3, 30], "live": [1.7, 80]}
const WORTH := {"Common": 4, "Uncommon": 8, "Rare": 16, "Epic": 32, "Legendary": 64}
const NO_LIVE := ["고래", "돌고래", "상어", "문어", "오징어", "해파리", "산호"]
const MEDALS := [[120, "GOLD"], [60, "SILVER"], [25, "BRONZE"]]

static func expo_quote(pid: String, form: String) -> Dictionary:
	var lv := GameState.harbor_level(pid)
	var shown: Dictionary = st().get("shown", {})
	var l: Array = []
	for id in GameState.discovered:
		var c := GameState.card_def(str(id))
		if c.is_empty() or not str(c.get("field", "")) in ["Zoology", "Botany", "Mineral", "Relic"]: continue
		var f: Array = FORMS.specimen
		if c.field == "Zoology":
			if form == "live" and not NO_LIVE.any(func(w): return str(c.get("name", "")).contains(w)): f = FORMS.live
			elif form != "specimen": f = FORMS.taxidermy
		l.append([str(id), int(floor(float(WORTH.get(str(c.get("rarity", "Common")), 4)) * float(f[0]) * (1.0 if shown.has(str(id)) else 1.5))), int(f[1])])
	l.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	l = l.slice(0, 3 + lv + (2 if built(pid, "museum") else 0))
	var score := 0
	var fee := 0
	for q in l:
		score += int(q[1])
		fee += int(q[2])
	if built(pid, "museum"): score = int(floor(score * 1.15))
	var medal := ""
	for m in MEDALS:
		if score >= int(m[0]):
			medal = m[1]
			break
	return {"pieces": l, "score": score, "fee": fee, "medal": medal, "coins": score * 6, "fame": int(floor(score / 4.0)) + 3 * lv}

static func expo_block(pid: String, form := "specimen") -> Array:
	if GameState.harbor_level(pid) < 2: return ["EX2_LEVEL", {}]
	var left := EXPO_WAIT - (GameState.day - int(st().last.get("expo:" + pid, -999)))
	if left > 0: return ["EX2_WAIT", {"n": left}]
	var q := expo_quote(pid, form)
	if (q.pieces as Array).is_empty(): return ["EX2_NONE", {}]
	return ["DP_COINS", {"n": q.fee}] if int(q.fee) > GameState.coins else []

static func expo(form: String) -> Array:
	var pid := GameState.port_id
	var b := expo_block(pid, form)
	if not b.is_empty(): return [b]
	var q := expo_quote(pid, form)
	var s := st()
	if not s.has("shown"): s["shown"] = {}
	for p in q.pieces: s.shown[p[0]] = true
	s.last["expo:" + pid] = GameState.day
	s["expos"] = int(s.get("expos", 0)) + 1
	GameState.coins += int(q.coins) - int(q.fee)
	GameState.fame += int(q.fame)
	var out: Array = [["EX2_OPEN", {"port": GameState.port_name(pid), "l": ", ".join((q.pieces as Array).map(func(p): return GameState.card_name(p[0])))}]]
	if q.medal != "":
		s["medals"] = int(s.get("medals", 0)) + 1
		out.append(["EX2_MEDAL", {"m": L.t("EX2_" + q.medal), "s": q.score}])
	else: out.append(["EX2_SCORE", {"s": q.score}])
	out.append(["EX2_GOT", {"coins": q.coins, "fame": q.fame, "fee": q.fee}])
	GameState.save_game()
	return out

# ---------- 큰 건물 다섯 — 원판 KnowledgeTree.Landmarks·Knowledge.BuildLandmark 숫자 그대로 ----------
## [이름, 짓는 값, 교역소 단계, 학문, 학문 단계, 연구 성과]
const BIG := [["museum", 2500, 3, "any", 1, 0.02], ["observatory", 3000, 3, "astronomy", 1, 0.02], ["laboratory", 3000, 3, "chemistry", 1, 0.04], ["gallery", 2500, 3, "art", 1, 0.04], ["hall", 8000, 4, "any", 2, 0.03]]

static func built(pid: String, id: String) -> bool: return (st().get("built", {}).get(pid, {}) as Dictionary).has(id)

static func big_block(pid: String, q: Array) -> Array:
	if built(pid, q[0]): return ["BG_HAS", {}]
	if GameState.harbor_level(pid) < int(q[2]): return ["BG_LEVEL", {"n": q[2]}]
	var best := 0
	for d in st().tech.get(pid, {}):
		if q[3] == "any" or str(d) == q[3]: best = maxi(best, level(pid, d))
	if best < int(q[4]): return ["BG_TECH", {"d": L.t("BG_ANY") if q[3] == "any" else disc_name(q[3]), "n": q[4]}]
	return ["DP_COINS", {"n": q[1]}] if GameState.coins < int(q[1]) else []

static func build(id: String) -> Array:
	var pid := GameState.port_id
	for q in BIG:
		if q[0] != id: continue
		var b := big_block(pid, q)
		if not b.is_empty(): return [b]
		GameState.coins -= int(q[1])
		if not st().has("built"): st()["built"] = {}
		if not st().built.has(pid): st().built[pid] = {}
		st().built[pid][id] = GameState.day
		GameState.fame += int(q[1]) / 50
		GameState.save_game()
		var m := (Engine.get_main_loop() as SceneTree).current_scene   # 항구에 바로 세운다
		if m and m.has_method("_build_port") and str(m.get("rendered_port_id")) == pid: m._build_port.call_deferred(pid)
		return [["BG_DONE", {"port": GameState.port_name(pid), "b": L.t("BG_" + id.to_upper()), "f": int(q[1]) / 50}]]
	return []

## 천문대: 지은 곳마다 항해가 2% 빨라진다
static func speed() -> float:
	var n := 0
	for p in st().get("built", {}): if built(p, "observatory"): n += 1
	return minf(0.2, 0.02 * n)

## 항구 연구 성과(원판 researchOf): 교역소 단계 3%씩 · 이 항구 학문의 지식 0.5%씩 · 항구 학문 단계 2%씩 · 큰 건물 · 시대 1%씩, 최대 30%. 그 학문과 맞닿은 물건이 그만큼 싸다
static var _sup := {}
static func research(pid: String) -> Array:
	var key := "%s|%d|%d|%d|%s" % [pid, GameState.day, GameState.reported.size(), GameState.harbor_level(pid), str(st().tech.get(pid, {})) + str(st().get("built", {}).get(pid, {}))]
	if _sup.get("key", "") == key: return _sup.v
	var ds := {}
	for s in scholars(pid): for d in s.disc: ds[str(d)] = true
	var r := (GameState.harbor_level(pid) - 1) * 0.03 + 0.01 * (GameState.era - 1)
	for d in ds: r += understood(d) * 0.005 + 0.02 * level(pid, d)
	for q in BIG: if built(pid, q[0]): r += float(q[5])
	_sup = {"key": key, "v": [minf(0.3, r), ds.keys()]}
	return _sup.v

static func supply_mult(pid: String, gid: String) -> float:
	if not GameState.Race.live: return 1.0
	var v := research(pid)
	if float(v[0]) <= 0.0: return 1.0
	for d in v[1]: if (GameState.Diplo.data().goods.get(d, []) as Array).has(gid): return 1.0 - float(v[0])
	return 1.0
