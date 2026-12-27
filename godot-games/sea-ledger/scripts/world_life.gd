extends RefCounted
## 세상 살이 — 재해·호황(원판 Services/World.luau·WorldEvents), 떠도는 항해자 스물과 라이벌 칼레브(원판 Services/Diplomacy.luau·Specialties.Voyagers), 전쟁 물자 값(1.18배).
## 숫자는 모두 원판 그대로: 20일마다 80%, 같은 종류가 잇따르면 0.6배, 같은 사건 180일 쉼, 피해 = 가진 돈의 비율(상한), 대비(지식 2%씩 50%·항구 학문 6%씩 24%) 최대 80%, 구호 150 → 명성 8.
## 서막이 끝나 세상이 켜진 뒤(Race.live)에만 돈다. 주사위는 저장마다 정해져 있어 다시 불러도 같은 결과.
const ROLL := 20
const CHANCE := 0.8
const AID := 150
const WAR := 1.18
const WAR_GOODS := ["iron", "timber", "coal", "cloth"]
const RIVAL_GAP := 10
const RIVAL_LINES := 5
static var _d := {}
static var _by := {}

static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_life.json"))
		for e in _d.events: _by[str(e.id)] = e
	return _d

static func event(id: String) -> Dictionary:
	data()
	return _by.get(id, {})

static func st() -> Dictionary:
	if (GameState.saga.get("world", {}) as Dictionary).is_empty():
		var seed := absi(hash("%s|%d|%s" % [GameState.nation_id, GameState.day, GameState.captain_name()])) % 2147483646 + 1
		GameState.saga["world"] = {"rng": seed, "next": GameState.day + 15, "cool": {}, "active": [], "queue": [], "done": {}, "last": "", "aided": 0, "met": {}, "rival": 0, "rival_day": -99, "n": 0}
	return GameState.saga.world

static func _rand() -> float:   # 원판의 저장되는 난수(16807)
	var w := st()
	w.rng = int(w.rng) * 16807 % 2147483647
	return float(w.rng) / 2147483647.0

static func region(pid := "") -> String: return str(GameState.Saga.data().regions.get(pid if pid != "" else GameState.port_id, ""))
static func reg_name(r: String) -> String: return L.t("REG_" + r.to_upper())
static func title(e: Dictionary, r: String) -> String: return str(e.title if L.lang == "ko" else e.en).replace("{r}", reg_name(r))
static func year_f() -> float: return 1517.0 + GameState.day / 365.0

## 대비: 알아 둔 지식과 이 항구 학자들의 연구가 피해를 줄인다
static func guard(disc: String) -> float:
	return minf(0.8, minf(0.24, GameState.Academy.level(GameState.port_id, disc) * 0.06) + minf(0.5, GameState.Academy.understood(disc) * 0.02))

static func active() -> Array: return (st().active as Array).filter(func(a): return int(a.end) >= GameState.day)

# ---------- 재해와 호황 ----------
static func tick(out: Array) -> void:
	if not GameState.Race.live: return
	var w := st()
	w.active = active()
	for e in data().events:   # 실제 역사: 그해가 되면 한 번
		if not e.has("year") or w.done.has(e.id): continue
		if year_f() < float(e.year) + (float(e.get("month", 6)) - 1.0) / 12.0: continue
		w.done[e.id] = true
		if float(e.year) + 1.0 >= year_f(): _fire(e, str(e.regions[0]), out)   # 한참 지난 일은 쏟아내지 않는다
	var due: Array = (w.queue as Array).filter(func(q): return int(q.day) <= GameState.day)
	w.queue = (w.queue as Array).filter(func(q): return int(q.day) > GameState.day)
	for q in due:
		if not (w.active as Array).any(func(a): return a.id == q.id and a.reg == q.reg): _fire(event(str(q.id)), str(q.reg), out)
	var n := 0
	while GameState.day >= int(w.next) and n < 3:
		w.next = int(w.next) + ROLL
		n += 1
		if _rand() < CHANCE: _roll(out)
	if GameState.day >= int(w.next): w.next = GameState.day + ROLL

static func _roll(out: Array) -> void:
	var w := st()
	var y := year_f()
	var pool: Array = []
	var total := 0.0
	for e in data().events:
		if e.has("year") or y < float(e.frm) or y > float(e.to) or GameState.day - int(w.cool.get(e.id, -999)) < 180: continue
		var wt := float(e.w) * (0.6 if str(w.last) == str(e.kind) else 1.0)
		total += wt
		pool.append([e, wt])
	if pool.is_empty(): return
	var r := _rand() * total
	var pick: Dictionary = pool[-1][0]
	for q in pool:
		r -= float(q[1])
		if r <= 0.0:
			pick = q[0]
			break
	_fire(pick, str(pick.regions[mini(int(_rand() * pick.regions.size()), pick.regions.size() - 1)]), out)

static func _fire(e: Dictionary, reg: String, out: Array) -> void:
	if e.is_empty(): return
	var w := st()
	var bad: bool = e.kind == "disaster"
	w.n = int(w.n) + 1
	w.last = str(e.kind)
	w.cool[str(e.id)] = GameState.day
	w.active.append({"id": str(e.id), "reg": reg, "start": GameState.day, "end": GameState.day + int(e.days), "wid": int(w.n), "bad": bad, "aided": false})
	if float(e.mult) != 1.0:
		var fx: Array = GameState.saga.history.fx
		fx.append({"goods": e.goods, "regions": [reg], "mult": float(e.mult), "until": GameState.day + int(e.days), "title": title(e, reg), "wid": int(w.n)})
		while fx.size() > 40: fx.pop_front()
	for f in e.get("follow", []):
		if _rand() < float(f.p): w.queue.append({"id": str(f.id), "day": GameState.day + int(f.after), "reg": reg})
	GameState.Race.feel(e, reg)
	var here: bool = (GameState.port_id == str(e.port)) if e.has("port") else region() == reg
	out.append(["RACE_BAD" if bad else "RACE_GOOD", {"t": title(e, reg)}])
	if not here: return
	if bad:
		var cut := guard(str(e.guard))
		var loss := maxi(0, mini(int(floor(GameState.coins * float(e.pct) * (1.0 - cut))), int(e.mx)))
		GameState.coins -= loss
		out.append(["WL_LOSS", {"n": loss, "p": int(round(cut * 100.0))}])
	else:
		var k: int = GameState.Academy.understood("commerce")
		var gain := mini(int(floor((GameState.coins * float(e.pct) + 60.0) * (1.0 + minf(0.3, k * 0.01)))), int(e.mx))
		GameState.coins += gain
		GameState.fame += int(e.get("fame", 0))
		out.append(["WL_GAIN", {"n": gain, "f": int(e.get("fame", 0))}])

## 구호: 재해를 겪는 지역 항구에서 돈을 내면 명성이 오르고 재해가 절반으로 짧아진다
static func can_aid(a: Dictionary) -> bool:
	return a.bad and not a.aided and event(str(a.id)).get("aid", true) != false and region() == str(a.reg)

static func aid(wid: int) -> Array:
	for a in st().active:
		if int(a.wid) != wid or not can_aid(a): continue
		if GameState.coins < AID: return [["DP_COINS", {"n": AID}]]
		GameState.coins -= AID
		GameState.fame += 8
		a.aided = true
		var left := maxi(1, (int(a.end) - GameState.day) / 2)
		a.end = GameState.day + left
		for f in GameState.saga.history.fx:
			if int(f.get("wid", -1)) == wid: f.until = mini(int(f.until), GameState.day + left)
		st().aided = int(st().aided) + 1
		GameState.save_game()
		return [["WL_AIDED", {"t": title(event(str(a.id)), str(a.reg)), "n": left}]]
	return [["WL_NO_AID", {}]]

## 전쟁 중인 나라의 항구에서는 철·목재·석탄·천이 비싸다
static func war_mult(pid: String, gid: String) -> float:
	if not GameState.Race.live or not WAR_GOODS.has(gid): return 1.0
	var p: String = GameState.Diplo.power_of(pid)
	if p == "": return 1.0
	for w in GameState.Diplo.wars(year_f()):
		if (w.a as Array).has(p) or (w.b as Array).has(p): return WAR
	return 1.0

# ---------- 떠도는 항해자 ----------
## 날짜만으로 자리가 정해진다: 항구에 stay 일 머물고 leg 일 동안 다음 항구로
static func at(v: Dictionary, day: int) -> Dictionary:
	var c: Array = v.circuit
	var cyc := int(v.stay) + int(v.leg)
	var sd := 0
	var id := str(v.id)
	for i in id.length(): sd += id.unicode_at(i) * (i + 1)
	var t := (day + sd) % (c.size() * cyc)
	var i := t / cyc
	var r := t - i * cyc
	var to := str(c[(i + 1) % c.size()])
	if r < int(v.stay): return {"port": str(c[i]), "prev": str(c[(i - 1 + c.size()) % c.size()]), "to": to}
	return {"port": "", "from": str(c[i]), "to": to, "pct": int(100.0 * (r - int(v.stay)) / float(v.leg))}

static func out_there() -> Array:
	return (data().voyagers as Array).filter(func(v): return year_f() >= float(v.get("from", 0)))

static func here() -> Array:
	return out_there().filter(func(v): return at(v, GameState.day).port == GameState.port_id) if GameState.Race.live else []

static func v_name(v: Dictionary) -> String: return str(v.name if L.lang == "ko" else v.en)
static func role(v: Dictionary) -> String: return L.t("WL_R_" + str(v.role).to_upper())
static func met(v: Dictionary) -> bool: return st().met.has(str(v.id))

static func words(v: Dictionary) -> String:
	if v.get("rival", false): return L.t("WL_CALEB_%d" % (mini(int(st().rival), RIVAL_LINES - 1) + 1))
	var a := at(v, GameState.day)
	var good: Array = GameState.port(str(a.prev)).get("produces", [])
	var s := L.t("WL_SAY_" + str(v.role).to_upper(), {"a": GameState.port_name(str(a.prev)), "b": GameState.port_name(str(a.to)), "g": GameState.good_name(str(good[0])) if not good.is_empty() else L.t("WL_THINGS")})
	var rel := "" if v.power == "none" else GameState.Diplo.relation(GameState.Diplo.mine(), str(v.power))
	return s + (" " + L.t("WL_REL_" + rel.to_upper()) if rel != "" else "")

static func greet(id: String) -> Array:
	var l: Array = here().filter(func(q): return q.id == id)
	if l.is_empty(): return [["WL_GONE", {}]]
	var v: Dictionary = l[0]
	var w := st()
	var out: Array = [["WL_SAID", {"n": v_name(v), "s": words(v)}]]
	if v.get("rival", false):
		if int(w.rival) < RIVAL_LINES and GameState.day - int(w.rival_day) >= RIVAL_GAP:
			w.rival = int(w.rival) + 1
			w.rival_day = GameState.day
			w.met[id] = true
			if int(w.rival) == RIVAL_LINES:
				GameState.fame += 15
				GameState.coins += 400
				out.append(["WL_RIVAL_END", {}])
			else:
				GameState.fame += 1
				out.append(["WL_RIVAL", {"n": w.rival, "m": RIVAL_LINES}])
	elif not w.met.has(id):
		w.met[id] = true
		GameState.fame += 1
		if v.power != "none": GameState.Diplo._add(str(v.power), 2)
		out.append(["WL_MET", {}])
	GameState.save_game()
	return out
