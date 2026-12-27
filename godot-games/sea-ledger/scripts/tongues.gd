extends RefCounted
## 언어학 — 말 갈래 열한 가지(data/tongues.json). 항구에 머물고, 사람과 말하고, 낱말을 맞히며 는다.
## 얻는 것은 돈이 아니라 정보와 선택지: 값·보상 수치는 건드리지 않는다.
## 단계: 0 몸짓 · 1 인사 · 2 장사 말 · 3 술집 말 · 4 글 읽기 · 5 토박이

const NEED := [0, 8, 24, 50, 90, 140]
const KNOWN := [0, 30, 55, 78, 93, 100]   # 단계마다 알아듣는 낱말 비율(%)
static var _d := {}
static var _of := {}

static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/tongues.json"))
		for t in _d.tongues:
			for c in _d.tongues[t].countries: _of[c] = t
	return _d

static func st() -> Dictionary:
	if not GameState.saga.has("tongues"): GameState.saga["tongues"] = {"xp": {}, "day": {}}
	return GameState.saga.tongues

static func of_port(pid: String) -> String:
	data()
	return str(_d.ports.get(pid, _of.get(str(GameState.port(pid).get("country", "")), "romance")))

static func label(t: String) -> String:
	return str(data().tongues[t].names.get(L.lang, data().tongues[t].names.ko))

static func native() -> String:
	return str(data().native.get(GameState.nation_id, "romance"))

## 배운 언어 지식(이해한 카드)이 보태는 몫
static func bonus(t: String) -> int:
	var n := 0
	for c in data().cards:
		if GameState.reported.get(c) == true: n += int(_d.cards[c].get(t, _d.cards[c].get("*", 0)))
	return n

static func xp(t: String) -> int:
	return NEED[5] if t == native() else int(st().xp.get(t, 0)) + bonus(t)

static func level(t: String) -> int:
	var x := xp(t)
	var l := 0
	for i in NEED.size():
		if x >= NEED[i]: l = i
	return l

static func gain(t: String, n: int) -> Array:   # → 알림
	if t == native() or n <= 0: return []
	var was := level(t)
	var k := 1.0
	for c in data().speed:
		if GameState.reported.get(c) == true: k += 0.25
	st().xp[t] = int(st().xp.get(t, 0)) + int(ceil(n * k))
	GameState.save_game()
	var now := level(t)
	return [["TG_UP", {"t": label(t), "lv": L.t("TG_LV_%d" % now)}]] if now > was else []

## 입항: 그 나라 말을 귀동냥(같은 갈래는 사흘에 한 번)
static func arrive(pid: String, out: Array) -> void:
	var t := of_port(pid)
	var key := "in:" + t
	if GameState.day - int(st().day.get(key, -99)) < 3: return
	st().day[key] = GameState.day
	var n := 2
	for id in GameState.saga.companions:   # 그 나라 동료가 통역해 주면 더 빨리 는다
		var c: Dictionary = GameState.Saga.comp(str(id))
		if c.get("nation") != null and str(data().native.get(str(c.nation), "")) == t: n += 1
	out.append_array(gain(t, n))
	if level(t) >= 3: _overhear(pid, 1 if level(t) < 5 else 3, out)

## 술집 말이 트이면: 가까운 항구의 요즘 시세를 귀동냥한다(정보만)
static func _overhear(pid: String, n: int, out: Array) -> void:
	var a: Dictionary = GameState.port(pid)
	var l: Array = GameState.data.Ports.keys().filter(func(x): return x != pid and GameState.Saga.is_open(x, GameState.year()) and GameState.day - int(GameState.price_seen.get(x, {}).get("day", -99)) > 20)
	l.sort_custom(func(x, y): return _km(a, x) < _km(a, y))
	var got: Array = []
	for x in l.slice(0, n):
		if _km(a, x) > 2500.0: break
		GameState.remember_prices(x)
		got.append(GameState.port_name(x))
	if not got.is_empty(): out.append(["TG_HEARD", {"ports": ", ".join(got)}])

static func _km(a: Dictionary, pid: String) -> float:
	var b: Dictionary = GameState.port(pid)
	return Voyage.distance_km(float(a.lat), float(a.lon), float(b.lat), float(b.lon))

## 모르는 낱말을 그 나라 소리로 바꾼 글(RichText). 같은 낱말은 늘 같은 소리로 들린다.
static func hear(text: String, t: String, lv := -1) -> String:
	if lv < 0: lv = level(t)
	if KNOWN[lv] >= 100: return text
	var words: Array = data().tongues[t].words
	var out := PackedStringArray()
	var last := -1
	for w in _cut(text):
		if w.strip_edges() == "" or absi(hash(w + t)) % 100 < KNOWN[lv]: out.append(w)
		else:
			var k := absi(hash(t + w)) % words.size()
			if k == last: k = (k + 5) % words.size()   # 같은 소리가 잇따르지 않게
			last = k
			out.append("[color=#8a4b1c][i]%s[/i][/color]" % str(words[k]).trim_suffix("?"))
	return (" " if text.contains(" ") else "").join(out)

static func _cut(text: String) -> PackedStringArray:
	if text.contains(" "): return text.split(" ")
	var out := PackedStringArray()   # 일본어·중국어: 두세 자씩
	var i := 0
	while i < text.length():
		var n := 2 + absi(hash(text.substr(i, 2))) % 2
		out.append(text.substr(i, n))
		i += n
	return out

## 하루에 세 사람까지 말을 걸 수 있다. 이야기는 모두 지금 형편에서 나온 참말이다.
static func talks_left(pid: String) -> int:
	var d: Array = st().day.get("talk", [-1, "", 0])
	return 3 - (int(d[2]) if int(d[0]) == GameState.day and str(d[1]) == pid else 0)

static func talk(pid: String, rng: RandomNumberGenerator) -> Dictionary:
	if talks_left(pid) <= 0: return {}
	st().day["talk"] = [GameState.day, pid, 4 - talks_left(pid)]
	var t := of_port(pid)
	var l := tips(pid)
	var said: Dictionary = l[rng.randi_range(0, l.size() - 1)]
	return {"who": said.who, "text": said.text, "msgs": gain(t, 2)}

static func tips(pid: String) -> Array:
	var p: Dictionary = GameState.port(pid)
	var pn: String = GameState.port_name(pid)
	var out: Array = [{"who": "TG_WHO_CHILD", "text": L.t("TG_SAY_HELLO", {"port": pn})}]
	if pid == GameState.start_port(GameState.nation_id) and str(GameState.saga.get("family", "")) != "":
		out.append({"who": "TG_WHO_SAILOR", "text": L.t("TG_SAY_FAMILY", {"f": GameState.Post.tr_(str(GameState.Post.family().name)), "thing": GameState.Post.tr_(str(GameState.Post.family().thing))})})
	var dm: Array = p.get("demands", [])
	if not dm.is_empty(): out.append({"who": "TG_WHO_PORTER", "text": L.t("TG_SAY_WANT", {"good": GameState.good_name(str(dm[GameState.day % dm.size()]))})})
	var pr: Array = p.get("produces", [])
	if not pr.is_empty(): out.append({"who": "TG_WHO_SELLER", "text": L.t("TG_SAY_MAKE", {"good": GameState.good_name(str(pr[GameState.day % pr.size()]))})})
	out.append({"who": "TG_WHO_MONK", "text": L.t("TG_SAY_SCHOLAR" if GameState.has_scholar(pid) else "TG_SAY_NOSCHOLAR")})
	for s in GameState.Explore.at(pid):
		if s.get("farm") != true and not GameState.explore_left(s).is_empty():
			out.append({"who": "TG_WHO_HUNTER", "text": L.t("TG_SAY_SITE", {"site": GameState.Explore.site_label(s)})})
			break
	var w: Dictionary = Voyage.weather(GameState.day + 1, pid)
	out.append({"who": "TG_WHO_SAILOR", "text": L.t("TG_SAY_SKY", {"w": L.t("W_" + str(w.id).to_upper())})})
	return out

## 장사 말: 상인의 혼잣말. 지금 아는 시세로 이 항구에서 가장 많이 남는 물건(없으면 "")
static func mutter(pid: String) -> String:
	if level(of_port(pid)) < 2: return ""
	var best := ""
	var top := 0
	for g in GameState.port(pid).get("produces", []):
		for x in GameState.price_seen:
			if x == pid or not GameState.buy_lock(pid, str(g)).is_empty(): continue
			var gain_: int = GameState.sell_price(x, str(g)) - GameState.buy_price(pid, str(g))
			if gain_ > top:
				top = gain_
				best = L.t("TG_MUTTER", {"good": GameState.good_name(str(g)), "port": GameState.port_name(x)})
	return best

## 글 읽기: 탐험지 비문에서 읽어 낸, 남은 발견물 이름
static func read_site(s: Dictionary) -> String:
	if level(of_port(str(s.port))) < 4: return ""
	var l: Array = GameState.explore_left(s).slice(0, 3).map(func(x): return GameState.card_name(str(x)))
	return L.t("TG_READ", {"names": ", ".join(l)}) if not l.is_empty() else ""

## 낱말 맞추기: 다섯 낱말. 하루 한 번, 맞힌 만큼 는다.
static func quiz_ready(pid: String) -> bool:
	return of_port(pid) != native() and int(st().day.get("quiz:" + of_port(pid), -1)) != GameState.day

static func quiz(pid: String, rng: RandomNumberGenerator) -> Array:   # [[소리, 뜻 번호], …] 다섯
	var ids := range(12)
	for i in 5:
		var j := rng.randi_range(i, 11)
		var x: int = ids[i]
		ids[i] = ids[j]
		ids[j] = x
	return ids.slice(0, 5).map(func(i): return [str(data().tongues[of_port(pid)].words[i]), i])

static func mean(i: int) -> String:
	return str(data().means.get(L.lang, data().means.ko)[i])

static func quiz_done(pid: String, right: int) -> Array:
	st().day["quiz:" + of_port(pid)] = GameState.day
	return [["TG_QUIZ_DONE", {"n": right}]] + gain(of_port(pid), right)
