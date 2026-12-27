extends RefCounted
## 두 장 승부 규칙(창작 규칙). 지식 분야 열 × 두 장 = 스무 장. 분야가 곧 숫자다.
## 하늘의 열쇠(유물 3 + 천문 8) > 같은 분야 한 쌍 > 이야기 짝 여섯 > 끗(합의 끝자리) > 빈손. 걸린 것은 놀이 말뿐이다.
const FIELDS := ["Navigation", "Weather", "Relic", "Geography", "Zoology", "Mineral", "Botany", "Astronomy", "Goods", "Site"]   # 1~10
const MATCH := [[1, 2], [1, 4], [1, 9], [1, 10], [4, 10], [4, 6]]   # 센 것부터: 순풍 · 새 항로 · 만선 · 위대한 발견 · 잃어버린 도시 · 금맥

static func num(c: int) -> int: return c / 2 + 1

static func rank(a: int, b: int) -> Dictionary:   # {v 세기, k 종류, n 수}
	var x := mini(num(a), num(b))
	var y := maxi(num(a), num(b))
	if x == 3 and y == 8: return {"v": 1000, "k": "legend", "n": 38}
	if x == y: return {"v": 500 + x, "k": "pair", "n": x}
	for i in MATCH.size():
		if MATCH[i][0] == x and MATCH[i][1] == y: return {"v": 200 - i, "k": "match", "n": i}
	var e := (x + y) % 10
	return {"v": e, "k": "end" if e > 0 else "bust", "n": e}

## 이길 가능성(남은 패를 모두 세어 본다). b < 0 이면 첫 장만 본 때
static func chance(a: int, b: int) -> float:
	var win := 0.0
	var all := 0.0
	var deck := range(20).filter(func(c): return c != a and c != b)
	var second: Array = [b] if b >= 0 else deck
	for s in second:
		var me: int = rank(a, s).v
		for i in deck.size():
			if deck[i] == s: continue
			for j in range(i + 1, deck.size()):
				if deck[j] == s: continue
				var foe: int = rank(deck[i], deck[j]).v
				all += 1.0
				win += 1.0 if me > foe else (0.5 if me == foe else 0.0)
	return win / all

## 상대의 결정: "fold" · "call" · "raise". 가끔 허세를 부린다.
static func think(p: float, owe: int, pot: int, rng: RandomNumberGenerator, nerve: float) -> String:
	var bluff := rng.randf() < 0.10 + 0.12 * nerve
	if p > 0.68 or bluff: return "raise"
	if owe <= 0: return "raise" if p > 0.58 and rng.randf() < 0.5 else "call"
	return "call" if p > float(owe) / maxf(1.0, pot + owe) + 0.06 - 0.08 * nerve else "fold"

## 얼굴에 드러나는 빛: 대개 참이지만 셋에 하나쯤은 거짓말이다
static func face(p: float, rng: RandomNumberGenerator, nerve: float) -> String:
	var f := "smile" if p > 0.66 else ("tense" if p < 0.36 else "calm")
	if rng.randf() < 0.18 + 0.22 * nerve: f = ["calm", "smile", "tense"][rng.randi() % 3]
	return f
