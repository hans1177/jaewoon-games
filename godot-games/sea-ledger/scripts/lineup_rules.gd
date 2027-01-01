extends RefCounted
## 줄 세우기 규칙. 가운데 줄에 카드를 알맞은 자리(왼쪽 = 작은 값)에 끼운다. 맞으면 남고, 틀리면 버리고 새로 한 장. 손을 먼저 비우면 이긴다.
const HAND := 4
const THEMES := ["year", "size", "lat"]
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/lineup.json")).themes
	return _d

static func value(theme: String, id: String) -> int: return int(data()[theme][id])

static func deal(theme: String, rng: RandomNumberGenerator) -> Dictionary:
	var l: Array = data()[theme].keys()
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: String = l[i]
		l[i] = l[j]
		l[j] = x
	return {"theme": theme, "hand": [l.slice(0, HAND), l.slice(HAND, HAND * 2)], "line": [l[HAND * 2]], "pile": l.slice(HAND * 2 + 1)}

static func spot(st: Dictionary, id: String) -> int:   # 알맞은 틈(0 = 맨 왼쪽)
	var n := 0
	for x in st.line:
		if value(st.theme, x) < value(st.theme, id): n += 1
	return n

## 끼운다 → 맞았나. 틀리면 새 카드를 받는다(더미가 비면 그냥 버린다)
static func put(st: Dictionary, who: int, id: String, gap: int) -> bool:
	var ok := gap == spot(st, id)
	st.hand[who].erase(id)
	if ok: st.line.insert(gap, id)
	elif not st.pile.is_empty(): st.hand[who].append(st.pile.pop_back())
	return ok

## 상대: 양끝에 가까운 뚜렷한 카드부터. 줄이 길수록 헷갈린다 → [카드, 틈]
static func think(st: Dictionary, who: int, rng: RandomNumberGenerator, wit := 0.72) -> Array:
	var id: String = st.hand[who][rng.randi() % st.hand[who].size()]
	var s := spot(st, id)
	if rng.randf() < wit - 0.03 * st.line.size(): return [id, s]
	var g := clampi(s + (1 if rng.randf() < 0.5 else -1), 0, st.line.size())
	return [id, g if g != s else (s + 1 if s == 0 else s - 1)]

## 아는 카드의 귀띔: 정답이 든 틈 둘(줄이 짧으면 하나 이상)
static func hint(st: Dictionary, id: String, rng: RandomNumberGenerator) -> Array:
	var s := spot(st, id)
	var o := s + 1 if (rng.randf() < 0.5 and s < st.line.size()) or s == 0 else s - 1
	return [mini(s, o), maxi(s, o)]
