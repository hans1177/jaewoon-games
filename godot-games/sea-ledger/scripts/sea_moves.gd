extends RefCounted
## 긴 바다 괴물 다섯의 몸짓: 쉬는 자세도, 네 공격(원판 Bosses.Patterns 의 이름 그대로)도 저마다 다르다.
## 피해·넓이·간격은 전투 규칙(sea_battle_view._legend)이 정하고, 여기서는 모습만 만든다.
## 모든 자리는 괴물 앞이 -z(내 배 쪽)인 제 좌표. h = 공격 진행(0 예고 → 1 닿음 → 2 끝), u = 머리 0 → 꼬리 1
const N := 24
var b: Node3D            # sea_beast
var S := Vector3(0, 0, -27)   # 내 배
var H := Vector3(0, 0, -27)   # 예고된 자리
var h := -1.0
var st := 1
var t := 0.0
var look := Vector3(0, 0, -1)
var lw := 0.7            # 머리가 look 을 따르는 정도(나머지는 몸이 가는 쪽)
var mouth := 0.05
var rate := 8.0          # 몸이 새 자세로 옮겨 가는 빠르기
var fired := {}

static func w(x: float, a: float, c: float, d: float, e: float) -> float:
	return smoothstep(a, c, x) * (1.0 - smoothstep(d, e, x))

static func bez(a: Vector3, c: Vector3, d: Vector3, e: Vector3, x: float) -> Vector3:
	var y := 1.0 - x
	return a * y * y * y + c * 3.0 * y * y * x + d * 3.0 * y * x * x + e * x * x * x

## 한 번만: 공격마다 정해진 때에 효과를 터뜨린다
func once(k: String, at: float) -> bool:
	if h < at or fired.has(k): return false
	fired[k] = true
	return true

func begin(stage: int) -> void:
	st = stage
	fired.clear()

func pose() -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(N)
	look = (S + Vector3(0, 3.0, 0))
	lw = 0.70
	mouth = 0.05 + 0.04 * sin(t * 0.9)
	rate = 7.0
	for i in N:
		var u := float(i) / (N - 1)
		match b.kind:
			"sea_serpent": p[i] = _serpent(i, u)
			"imugi": p[i] = _imugi(i, u)
			"sea_dragon_king": p[i] = _dragon(i, u)
			"leviathan": p[i] = _leviathan(i, u)
			_: p[i] = _makara(i, u)
	return p

## 백조처럼 세운 목: hd 머리 자리, base 물에 들어가는 자리
func _neck(k: float, hd: Vector3, base: Vector3) -> Vector3:
	var up := hd.y - base.y
	return bez(hd, Vector3(hd.x * 0.6 + base.x * 0.4, hd.y + up * 0.10, lerpf(hd.z, base.z, 0.75)), base + Vector3(0, up * 0.45, -1.5), base, k)

## 물에서 솟구쳐 at 을 내리치는 꼬리(k 0 = 뿌리 → 1 = 끝)
func _tail(k: float, root: Vector3, at: Vector3, tall: float) -> Vector3:
	var s := smoothstep(0.70, 0.98, h)
	var up := smoothstep(0.0, 0.55, h) * (1.0 - smoothstep(1.35, 1.9, h))
	var out := root - at
	out.y = 0.0
	out = out.normalized()
	var m2 := (root + out * 3.0 + Vector3(0, tall * 1.25, 0)).lerp(at + out * 4.0 + Vector3(0, 6.0, 0), s)
	var e := (root + out * 9.0 + Vector3(0, tall, 0)).lerp(at + Vector3(0, 0.4, 0), s)
	return bez(root, root + Vector3(0, tall * 0.7, 0), m2, e, k) - Vector3(0, (1.0 - up) * (tall + 6.0), 0)

## 뛰어넘기: from 에서 솟아 top 을 지나 to 로. 몸은 머리가 간 길을 그대로 따라간다
func _leap(u: float, from: Vector3, top: Vector3, to: Vector3, a: float, c: float, body: float) -> Vector3:
	var x := lerpf(0.0, 1.0 + body, clampf((h - a) / (c - a), 0.0, 1.0)) - u * body
	if x < 0.0: return from + (from - top).normalized() * (-x) * 20.0 * Vector3(1, 0, 1) + Vector3(0, x * 12.0, 0)
	if x > 1.0: return to + Vector3(0, -(x - 1.0) * 30.0, 0) + (to - from).normalized() * (x - 1.0) * 8.0
	return bez(from, from.lerp(top, 0.75) + Vector3(0, top.y * 0.55, 0), to.lerp(top, 0.75) + Vector3(0, top.y * 0.55, 0), to, x)


# ---------- 바다뱀: 내 배를 빙 둘러 감고 낮게 헤엄친다 ----------
func _serpent(i: int, u: float) -> Vector3:
	var d := Vector2(S.x, S.z).length()
	var ph0 := 0.30 * sin(t * 0.33) - 0.12
	var ph := ph0 + u * 2.5
	var r := lerpf(d, 19.0, smoothstep(0.05, 0.45, u))
	var y := sin(u * 22.0 - t * 1.9) * 2.7 - 0.7
	if h >= 0.0 and h < 1.7 and st == 2:   # 몸통 휘감기: 배 둘레로 두 바퀴 좁혀 든다
		var c := smoothstep(0.1, 0.95, h) * (1.0 - smoothstep(1.35, 1.7, h))
		var a := u * 11.0 + h * 2.6
		rate = 11.0
		var q := H + Vector3(sin(a) * lerpf(22.0, 11.5 + u * 2.0, c), lerpf(-1.0, 6.5 * (1.0 - u) + 0.5, c), cos(a) * lerpf(22.0, 11.5 + u * 2.0, c))
		look = H + Vector3(0, 5, 0)
		mouth = 0.45 * c
		return (S + Vector3(sin(ph) * r, y, cos(ph) * r)).lerp(q, smoothstep(0.0, 0.3, h))
	if h >= 0.0 and h < 1.75 and st == 3:   # 잠수 돌격: 사라졌다가 배를 뛰어넘는다
		if h < 0.62: return S + Vector3(sin(ph) * r, y - 14.0 * smoothstep(0.0, 0.45, h), cos(ph) * r)
		rate = 26.0
		lw = 0.0
		mouth = 0.6
		if once("up", 0.80): b.gush(H + Vector3(-5, 0, 15), 1.7)
		if once("dn", 1.35): b.gush(H + Vector3(4, 0, -16), 1.7)
		return _leap(u, H + Vector3(-5, -4, 16), H + Vector3(0, 15, 0), H + Vector3(4, -4, -17), 0.72, 1.72, 1.5)
	var p := S + Vector3(sin(ph) * r, y, cos(ph) * r)
	if i < 6:   # 낮게 쳐든 머리
		var v := 1.0 - i / 6.0
		var hd := S + Vector3(sin(ph0) * d, 6.6 + 1.2 * sin(t * 0.8), cos(ph0) * d) + (S - p).normalized() * 6.0
		if h >= 0.0 and st == 4:   # 연속 물기: 두 번 덥석
			var bite := w(h, 0.26, 0.42, 0.46, 0.60) * 0.7 + w(h, 0.80, 0.98, 1.05, 1.30)
			hd = hd.lerp(H + Vector3(0, 5.0, 3.0), bite * 0.85)
			mouth = 0.75 * w(h, 0.05, 0.3, 0.44, 0.48) + 0.8 * w(h, 0.55, 0.85, 1.0, 1.05) + 0.05
			rate = 20.0
		p = p.lerp(_neck(i / 6.0, hd, S + Vector3(sin(ph0 + 0.62) * d, -1.8, cos(ph0 + 0.62) * d)), smoothstep(0.0, 0.3, v) if i > 4 else 1.0)
	elif h >= 0.0 and st == 1 and u > 0.52:   # 꼬리 휘두르기
		rate = 13.0
		p = p.lerp(_tail((u - 0.52) / 0.48, H + Vector3(9, -2, 9), H, 15.0), w(h, 0.0, 0.25, 1.6, 1.95))
	return p


# ---------- 이무기: 회오리 물기둥을 감고 올라 정면으로 내려다본다 ----------
func _imugi(i: int, u: float) -> Vector3:
	var c := Vector3(0, 0, 2.0)
	var tall := 17.5 + 1.2 * sin(t * 0.5)
	var hit := h >= 0.0
	if hit and st == 2:   # 물기둥 승천: 배 밑에서 기둥째 솟는다
		c = c.lerp(H + Vector3(0, 0, 7.0), smoothstep(0.05, 0.75, h) * (1.0 - smoothstep(1.5, 1.95, h)))
		tall *= 1.0 - 0.95 * w(h, 0.0, 0.3, 0.72, 0.95) + 0.45 * w(h, 0.9, 1.1, 1.3, 1.8)
		rate = 13.0
		mouth = 0.7 * w(h, 0.8, 1.0, 1.4, 1.7)
	b.spout_at(c, clampf(tall / 17.0, 0.15, 1.5))
	var a := u * 10.5 + t * 0.55
	var r := 4.4 + 2.6 * u * u
	var y := tall * (1.0 - u * 1.22)
	var p := c + Vector3(sin(a) * r, y, cos(a) * r)
	var hd := c + Vector3(sin(t * 0.6) * 1.8, tall + 1.0, -8.0)
	lw = 0.92
	if hit and st == 3:   # 번개 부르기: 하늘을 향해 울부짖는다
		var k := w(h, 0.0, 0.35, 0.95, 1.4)
		hd += Vector3(0, 4.5, 3.0) * k
		look = look.lerp(hd + Vector3(0, 20, -9), k)
		mouth = 0.8 * k
		if once("bolt", 0.97): b.bolt(H)
		if once("bolt2", 1.12): b.bolt(H + Vector3(5, 0, 6))
	if hit and st == 4:   # 여의주 섬광
		if once("orb", 0.96): b.ray(H)
		mouth = 0.5 * w(h, 0.1, 0.5, 1.2, 1.6)
	if i < 5: return bez(hd, hd + Vector3(0, 1.6, 4.5), c + Vector3(sin(0.21 * 10.5 + t * 0.55) * 5.5, tall * 0.98, cos(0.21 * 10.5 + t * 0.55) * 5.5), c + Vector3(sin(0.217 * 10.5 + t * 0.55) * 4.5, tall * (1.0 - 0.217 * 1.22), cos(0.217 * 10.5 + t * 0.55) * 4.5), i / 5.0)
	if hit and st == 1 and u > 0.5:   # 꼬리 휘감기: 물 위를 훑어 배 둘레를 감는다
		var k := (u - 0.5) / 0.5
		var c2 := w(h, 0.1, 0.9, 1.4, 1.9)
		var an := 0.4 + k * 5.6 * smoothstep(0.2, 1.0, h)
		rate = 11.0
		return p.lerp(H + Vector3(sin(an) * 12.0, 1.6 + 1.5 * sin(k * 9.0), cos(an) * 12.0).lerp(c + Vector3(0, -2, -6), smoothstep(0.28, 0.0, k)), c2)
	return p


# ---------- 용왕: 하늘을 날아다닌다 ----------
func _sky(s: float) -> Vector3:   # 구름 사이를 도는 길
	return Vector3(17.0 * sin(s) - 3.0, 15.0 + 3.6 * sin(s * 2.0 + 0.7) + 1.6 * sin(s * 3.1), 1.0 + 8.0 * cos(s) + 2.5 * sin(s * 2.3))

func _dragon(i: int, u: float) -> Vector3:
	var go := t * 0.42
	var p := _sky(go - u * 2.75)
	lw = 0.38
	if h < 0.0: return p
	match st:
		1:   # 폭풍 부르기: 배 위 높은 하늘에서 똬리를 틀고 벼락을 떨군다
			var a := h * 4.2 - u * 7.5
			var k := w(h, 0.0, 0.4, 1.4, 1.95)
			mouth = 0.65 * k
			if once("b1", 0.94): b.bolt(H)
			if once("b2", 1.06): b.bolt(H + Vector3(-7, 0, 4))
			if once("b3", 1.18): b.bolt(H + Vector3(6, 0, -5))
			return p.lerp(H + Vector3(sin(a) * 13.0, 21.0 + 2.0 * sin(a * 2.0) - u * 3.0, 6.0 + cos(a) * 11.0), k)
		2:   # 해일: 바다로 꽂혀 들어가 물의 벽을 밀어 올린다
			rate = 15.0
			lw = 0.0
			if once("in", 0.36): b.gush(Vector3(-3, 0, 4), 2.0)
			if once("wave", 0.42): b.wave(H, 0.55)
			return p.lerp(_leap(u, Vector3(-16, 18, 6), Vector3(-8, 21, 5), Vector3(-2, -5, 4), 0.0, 1.0, 1.6), smoothstep(0.0, 0.2, h) * (1.0 - smoothstep(1.2, 1.8, h)))
		3:   # 용의 숨결: 허공에 멈춰 서서 내뿜는다
			var hd := H + Vector3(7.0, 13.0, 21.0)
			var k := w(h, 0.0, 0.45, 1.5, 1.95)
			look = look.lerp(H, k)
			lw = lerpf(0.38, 0.96, k)
			mouth = 0.85 * w(h, 0.55, 0.8, 1.45, 1.7)
			if once("br", 0.78): b.breath(H)
			return p.lerp(hd + Vector3(sin(u * 8.0 + t) * 5.0 * smoothstep(0.0, 0.3, u), 3.5 * sin(u * 6.0) + u * 3.0, u * 30.0), k)
		_:   # 비늘 돌격: 하늘에서 배를 스쳐 꿰뚫는다
			rate = 22.0
			lw = 0.0
			mouth = 0.6 * w(h, 0.2, 0.6, 1.2, 1.5)
			if once("sw", 0.98): b.gush(H, 1.4)
			return p.lerp(_leap(u, Vector3(9, 23, 18), H + Vector3(3, 3.0, 2), H + Vector3(-12, 17, -26), 0.30, 1.75, 1.3) if h > 0.30 else p.lerp(Vector3(9, 23, 18) + Vector3(sin(u * 6.0) * 5.0, u * 4.0, u * 22.0), smoothstep(0.0, 0.3, h)), smoothstep(0.0, 0.3, h) * (1.0 - smoothstep(1.6, 1.95, h)))


# ---------- 리바이어던: 섬만 한 머리가 정면에서 다가온다 ----------
func _leviathan(i: int, u: float) -> Vector3:
	var hd := Vector3(-3.5 + sin(t * 0.23) * 2.0, 4.6 + 0.9 * sin(t * 0.5), -5.0 + 1.5 * sin(t * 0.31))
	mouth = 0.16 + 0.14 * sin(t * 0.7)
	lw = 0.80
	look = S + Vector3(0, 1.0, 0)
	var back := Vector3(sin(u * 3.0 + t * 0.3) * 6.0 * u, lerpf(1.0, 2.6 * sin(u * 9.5 - t * 0.6) - 1.6, smoothstep(0.1, 0.3, u)), u * 48.0)
	var p := hd + back - Vector3(0, 0.5 * i * (0.35 if i < 4 else 0.0), 0)
	if i >= 3: p.y = back.y
	if h < 0.0: return p
	match st:
		1:   # 꼬리 내려치기: 머리는 가라앉고 산 같은 꼬리가 선다
			p.y -= 5.0 * w(h, 0.0, 0.4, 1.3, 1.9) * (1.0 - smoothstep(0.3, 0.5, u))
			rate = 11.0
			if u > 0.42: return p.lerp(_tail((u - 0.42) / 0.58, H + Vector3(5, -3, 15), H, 25.0), w(h, 0.0, 0.2, 1.7, 1.98))
			return p
		2:   # 거대 파도: 온몸으로 솟았다가 물을 때린다
			rate = 16.0
			lw = 0.1
			if once("w", 0.50): b.wave(H, 0.5)
			if once("g", 0.30): b.gush(Vector3(-6, 0, -2), 2.4)
			if once("g2", 1.0): b.gush(Vector3(10, 0, -4), 2.6)
			return p.lerp(_leap(u, Vector3(-14, -8, 4), Vector3(0, 13, -2), Vector3(15, -8, -4), 0.05, 1.35, 1.1), smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(1.4, 1.9, h)))
		3:   # 물 뿜기: 등에서 솟은 물이 배 위로 쏟아진다
			var k := w(h, 0.0, 0.4, 1.2, 1.7)
			look = look.lerp(hd + Vector3(0, 9, -14), k * 0.7)
			mouth = 0.55 * k
			if once("sp", 0.30): b.fountain(hd + Vector3(0, 4.0, 1.0), H)
			return p
		_:   # 잠수 들이받기: 사라졌다가 배 뒤에서 입을 벌리고 솟는다
			if h < 0.62: return p - Vector3(0, 17.0 * smoothstep(0.0, 0.5, h), 0)
			rate = 22.0
			var y := lerpf(-16.0, 15.0, smoothstep(0.66, 1.05, h)) - 24.0 * smoothstep(1.25, 1.9, h)
			lw = 0.55
			look = H + Vector3(0, 26, -14)
			mouth = 0.95 * w(h, 0.7, 0.95, 1.15, 1.35)
			if once("g", 0.84): b.gush(H + Vector3(0, 0, 9), 2.6)
			return H + Vector3(0, y - u * 34.0, 10.0 + u * u * 10.0)


# ---------- 마카라: 악어처럼 떠 있다가 돌고래처럼 뛴다 ----------
func _makara(i: int, u: float) -> Vector3:
	var x := 4.0 + 6.0 * sin(t * 0.36)
	var turn := cos(t * 0.36)
	var hd := Vector3(x, 5.2 + 0.9 * sin(t * 1.1), 4.0)
	lw = 0.72
	# 옆으로 누워 떠 있는 악어 몸 + 치켜든 물고기 꼬리
	var tail := smoothstep(0.62, 1.0, u)
	var p := hd + Vector3(u * 27.0 - turn * 5.0 * u, 0.0, u * 13.0 + sin(u * 6.0 - t * 1.4) * 2.2)
	p.y = lerpf(hd.y, 0.35 + 0.8 * sin(u * 5.0 - t * 1.2), smoothstep(0.02, 0.20, u)) + tail * tail * (10.0 + 1.5 * sin(t * 1.7))
	p.x -= tail * tail * 5.0
	if h < 0.0:
		if fmod(t, 5.2) < 0.05 and not fired.has("idle%d" % int(t / 5.2)):   # 심심하면 코로 물을 뿜는다
			fired["idle%d" % int(t / 5.2)] = true
			b.fountain(Vector3.INF, Vector3(x - 6.0, 0, -13.0))
		return p
	match st:
		1:   # 코 휘두르기: 몸을 세워 크게 휘두른다
			var k := w(h, 0.0, 0.4, 1.3, 1.8)
			var s := lerpf(-1.0, 1.0, smoothstep(0.70, 1.05, h))
			if once("w", 0.88): b.fountain(Vector3.INF, H)
			rate = 14.0
			look = look.lerp(H + Vector3(s * 14.0, 6.0, 0), k)
			if i < 7: return p.lerp(_neck(i / 7.0, H + Vector3(s * 11.0, 11.0 - 2.0 * absf(s), 13.0), Vector3(x + 7.0, -1.0, 3.0)), k)
			return p
		2:   # 물어뜯기: 수면을 가르며 덥석
			var k := smoothstep(0.66, 0.98, h) * (1.0 - smoothstep(1.15, 1.75, h)) - 0.18 * w(h, 0.1, 0.5, 0.62, 0.75)
			mouth = 0.9 * w(h, 0.2, 0.7, 0.98, 1.04) + 0.05
			rate = 17.0
			return p + (H + Vector3(0, 3.6, 8.0) - hd) * k * (1.0 - smoothstep(0.35, 1.0, u))
		3:   # 꼬리 파도
			rate = 12.0
			if once("w", 0.55): b.wave(H, 0.45)
			if u > 0.5: return p.lerp(_tail((u - 0.5) / 0.5, Vector3(8, -2, 3), Vector3(0, 0, -10), 15.0), w(h, 0.0, 0.2, 1.5, 1.9))
			return p
		_:   # 심해 돌진: 돌고래처럼 배를 훌쩍 뛰어넘는다
			rate = 24.0
			lw = 0.0
			mouth = 0.5 * w(h, 0.7, 0.9, 1.3, 1.5)
			if h < 0.45: return p - Vector3(0, 13.0 * smoothstep(0.0, 0.4, h), 0)
			if once("up", 0.62): b.gush(H + Vector3(-13, 0, 11), 2.0)
			if once("dn", 1.32): b.gush(H + Vector3(13, 0, -9), 2.2)
			return _leap(u, H + Vector3(-14, -6, 12), H + Vector3(0, 17, 2), H + Vector3(14, -6, -10), 0.50, 1.65, 1.1)
