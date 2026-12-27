extends RefCounted
## 그림 짝 맞추기 규칙(창작 규칙). 화면 없음.
## 분류 열둘 가운데 판마다 장면 넷(= 분류 여덟)을 뽑는다. 여덟 × 네 장 = 32. 손 6 · 바닥 6 · 더미 14. 같은 분류끼리 짝지어 가져온다.
## 장면 = 분류 두 개. 두 분류에서 두 장씩 모으면 3점, 여섯 장이면 5점, 여덟 장이면 8점.
const GROUPS := ["Zoology", "Geography", "Botany", "Medicine", "Mineral", "Goods", "Site", "Relic", "Astronomy", "Navigation", "Weather", "Philosophy"]
const KAN := ["land", "herb", "treasure", "lost", "star", "sky"]   # 장면 i = 분류 2i, 2i+1

const ENOUGH := 6     # 이만큼 모여야 멈출 수 있다

static func group(c: int) -> int: return c / 4

static func deal(rng: RandomNumberGenerator) -> Dictionary:
	while true:
		var ks := range(6)
		for i in range(5, 0, -1):
			var j := rng.randi_range(0, i)
			var x: int = ks[i]
			ks[i] = ks[j]
			ks[j] = x
		ks = ks.slice(0, 4)
		ks.sort()
		var d: Array = []
		for k in ks: d.append_array(range(k * 8, k * 8 + 8))
		for i in range(31, 0, -1):
			var j := rng.randi_range(0, i)
			var x: int = d[i]
			d[i] = d[j]
			d[j] = x
		var st := {"kan": ks, "hand": [d.slice(0, 6), d.slice(6, 12)], "floor": d.slice(12, 18), "pile": d.slice(18), "got": [[], []], "go": [0, 0], "extra": [0, 0], "last": [0, 0]}
		if range(12).all(func(g): return same(st.floor, g * 4).size() < 3): return st
	return {}

static func same(floor_: Array, c: int) -> Array:
	return floor_.filter(func(x): return group(x) == group(c))

## 바닥에 낸다. pick = 두 장 가운데 고른 것(-1 이면 앞의 것). 가져온 패들을 돌려준다(없으면 바닥에 남는다)
static func drop(st: Dictionary, who: int, c: int, pick := -1) -> Array:
	var m := same(st.floor, c)
	if m.is_empty():
		st.floor.append(c)
		return []
	var take: Array = m if m.size() == 3 else [pick if m.has(pick) else m[0]]
	for x in take: st.floor.erase(x)
	take.append(c)
	st.got[who].append_array(take)
	return take

static func count(got: Array, g: int) -> int:
	return got.filter(func(c): return group(c) == g).size()

static func kans(got: Array) -> Dictionary:   # {마당 번호: 점수}
	var out := {}
	for k in 6:
		var a := count(got, k * 2)
		var b := count(got, k * 2 + 1)
		if a >= 2 and b >= 2: out[k] = {4: 3, 6: 5}.get(a + b, 8)
	return out

static func points(got: Array) -> int:
	var n := 0
	for v in kans(got).values(): n += int(v)
	return n

## 멈췄을 때 받는 점수: 더 간 만큼 곱하고, 상대가 더 갔다가 졌으면 두 배
static func final(st: Dictionary, who: int) -> int:
	return (points(st.got[who]) + int(st.extra[who])) * (1 + int(st.go[who])) * (2 if int(st.go[1 - who]) > 0 else 1)

# ---------- 상대 머리 ----------
static func _want(st: Dictionary, who: int, g: int) -> float:   # 이 분류가 나에게 얼마나 값진가
	var mine := count(st.got[who], g)
	var pair := count(st.got[who], g ^ 1)
	var foe := count(st.got[1 - who], g ^ 1)
	return (2.0 if mine < 2 else 0.8) + (3.0 if pair >= 2 and mine < 2 else 0.0) + (2.2 if foe >= 2 and count(st.got[1 - who], g) < 2 else 0.0)

static func think(st: Dictionary, who: int, rng: RandomNumberGenerator, wit := 1.0) -> Array:   # → [낼 패, 고를 패]
	var best := [-1, -1]
	var top := -INF
	for c in st.hand[who]:
		var m := same(st.floor, c)
		var g := group(c)
		var v := rng.randf() * (2.6 - 2.0 * wit)
		if not m.is_empty(): v += _want(st, who, g) + 0.5 * m.size()
		else:   # 줄 게 없으면 상대에게 덜 이로운 것을 버린다
			var mine: int = st.hand[who].filter(func(x): return group(x) == g).size()
			v -= _want(st, 1 - who, g) * (0.4 if mine > 1 else 1.0)
		if v > top:
			top = v
			best = [c, m[0] if not m.is_empty() else -1]
	return best

static func goes_on(st: Dictionary, who: int, rng: RandomNumberGenerator) -> bool:
	if st.hand[who].size() < 2 or points(st.got[1 - who]) > 0: return false
	var near := 0   # 상대가 한 걸음 앞둔 마당 수
	for k in st.kan:
		var a := count(st.got[1 - who], k * 2)
		var b := count(st.got[1 - who], k * 2 + 1)
		if (a >= 2) != (b >= 2): near += 1
	return rng.randf() < 0.75 - 0.22 * near


## 한 장만 더 있으면 완성되는 장면들
static func nearly(got: Array, ks: Array) -> Array:
	return ks.filter(func(k):
		var a := count(got, k * 2)
		var b := count(got, k * 2 + 1)
		return (a >= 2 and b == 1) or (a == 1 and b >= 2))
