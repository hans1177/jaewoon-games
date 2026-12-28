extends "res://scripts/body_layer.gd"
## 움직임 엔진(바이브 공용). 녹화 동작 위에 「언제·어디에」로 몸을 부린다.
##  - 줄(Line): 시각마다 값을 적으면 지금 자세와 빠르기에서 끊김 없이 이어지는 곡선이 된다 → 어떤 동작으로도 툭 끊기지 않고 옮겨 간다
##  - 발: 디딘 발은 세계 자리에 못 박히고, 몸이 가면 번갈아 발을 옮긴다. 다리가 모자라면 뒤꿈치가 들린다
##  - 손: 정한 순간에 정한 자리에 정확히 닿는다. 팔꿈치 방향·손바닥 방향·어깨 으쓱임까지 푼다
##  - 뜀: 진짜 포물선. 뛰기 전에 웅크리고 내려앉으며 무릎이 받는다
##  - 무게: 빠르기가 바뀌면 몸이 기울고, 골반은 디딘 발 쪽으로 옮겨 간다
const G := 9.8

class Line extends RefCounted:   # 시각 → 값(Vector3) 곡선. 처음과 끝에서 속도까지 이어진다
	var k: Array = []            # [시각, 값, 속도 또는 null]
	var rest: Vector3
	func _init(v := Vector3.ZERO) -> void: rest = v
	func at(t: float) -> Vector3:
		if k.is_empty(): return rest
		if t <= k[0][0]: return k[0][1]
		if t >= k[-1][0]: return k[-1][1]
		var i := 0
		while t > k[i + 1][0]: i += 1
		var h: float = k[i + 1][0] - k[i][0]
		var u: float = (t - k[i][0]) / h
		var a: Vector3 = _slope(i) * h
		var b: Vector3 = _slope(i + 1) * h
		var u2 := u * u
		var u3 := u2 * u
		return (2.0 * u3 - 3.0 * u2 + 1.0) * (k[i][1] as Vector3) + (u3 - 2.0 * u2 + u) * a + (-2.0 * u3 + 3.0 * u2) * (k[i + 1][1] as Vector3) + (u3 - u2) * b
	func _slope(i: int) -> Vector3:
		if k[i][2] != null: return k[i][2]
		if i == 0 or i == k.size() - 1: return Vector3.ZERO
		var a: Vector3 = (k[i][1] - k[i - 1][1]) / (k[i][0] - k[i - 1][0])
		var b: Vector3 = (k[i + 1][1] - k[i][1]) / (k[i + 1][0] - k[i][0])
		var out := Vector3.ZERO   # 넘치지 않는 기울기(축마다)
		for x in 3:
			if a[x] * b[x] > 0.0: out[x] = 2.0 * a[x] * b[x] / (a[x] + b[x])
		return out
	func vel(t: float) -> Vector3: return (at(t + 0.004) - at(t - 0.004)) / 0.008
	func to(t: float, keys: Array) -> void:   # 지금부터 새 줄: [[시각, 값(, 속도)]…]
		var v := vel(t)
		var n: Array = [[t, at(t), v]]
		for q in keys:
			if q[0] > n[-1][0] + 0.012: n.append([q[0], q[1], q[2] if q.size() > 2 else null])
		k = n

var clock := 0.0
var root := Line.new()          # 세계 자리(x, 뜀은 따로, z)
var yaw := Line.new()           # x = 바라보는 각
var hip := Line.new()           # 골반을 얼마나 옮기나(몸 기준)
var twist := Line.new()         # 상체 (앞숙임, 돌림, 옆기움)
var hand := {"l": Line.new(), "r": Line.new()}      # 손 자리(몸 기준)
var hold := {"l": Line.new(), "r": Line.new()}      # x = 손을 부리는 세기 0~1, y = 손가락 펴기
var fing := {"l": Line.new(Vector3(0, 0, 1)), "r": Line.new(Vector3(0, 0, 1))}   # 손끝 방향
var palm := {"l": Line.new(Vector3(0, -1, 0)), "r": Line.new(Vector3(0, -1, 0))} # 손바닥 방향
var pole := {"l": Vector3(0.6, -0.6, -0.5), "r": Vector3(-0.6, -0.6, -0.5)}      # 팔꿈치가 향할 쪽
var air := {"l": Line.new(), "r": Line.new()}       # 공중에서 발 자리(몸 기준)
var hop := []                   # [도약 시각, 착지 시각, 처음 빠르기]
var feet := {}                  # 디딘 발
var stance := 0.17              # 발 벌림
var step_w := 1.0               # 1 = 발을 스스로 디딤, 0 = 녹화된 달리기
var hand0 := {}
var lean := Vector3.ZERO
var lean_v := Vector3.ZERO
var last_v := Vector3.ZERO
var last_step := -9.0
signal stepped(side: String, at: Vector3)

func _init(m: Node3D) -> void:
	super(m)
	for s in ["l", "r"]:
		for n in ["upperarm_", "lowerarm_", "hand_", "elbow_h_", "shoulder_h_", "wrist_h_", "forearm_tw_", "upperarm_tw_"]:
			ix[n + s] = sk.find_bone(n + s)
			if ix[n + s] >= 0: rest[n + s] = sk.get_bone_global_rest(ix[n + s]).origin
		var o := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n + "_" + s)).origin
		var out: Vector3 = (o.call("index_01") - o.call("pinky_01")).normalized()
		var f: Vector3 = o.call("middle_01") - rest["hand_" + s]
		hand0[s + "len"] = f.length()
		f = (f - out * f.dot(out)).normalized()
		hand0[s] = Basis(out, f, out.cross(f) if s == "r" else f.cross(out))
		hand0[s + "f"] = []
		for n in ["index", "middle", "ring", "pinky", "thumb"]:
			for z in 3: hand0[s + "f"].append(sk.find_bone("%s_%02d_%s" % [n, z + 1, s]))
	root.rest = Vector3(m.position.x, 0, m.position.z)
	yaw.rest = Vector3(m.rotation.y, 0, 0)
	for s in ["l", "r"]:
		hand[s].rest = _side(s, Vector3(0.24, 0.92, 0.16))
		air[s].rest = _side(s, Vector3(0.11, 0.08, -0.02))
	for s in ["l", "r"]: feet[s] = {"p": _stand_at(s, 0.0), "yaw": m.rotation.y, "t0": -1.0, "dur": 0.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "y0": 0.0, "y1": 0.0, "h": 0.0}

static func _side(s: String, v: Vector3) -> Vector3: return Vector3(v.x if s == "l" else -v.x, v.y, v.z)
func y_at(t_: float) -> float:   # 뜀 높이
	if hop.is_empty() or t_ <= hop[0] or t_ >= hop[1]: return 0.0
	var u: float = t_ - hop[0]
	return hop[2] * u - 0.5 * G * u * u
func xf(t_: float) -> Transform3D:   # 그 시각에 서 있을 자리
	var p := root.at(t_)
	return Transform3D(Basis(Vector3.UP, yaw.at(t_).x), Vector3(p.x, y_at(t_), p.z))
func _stand_at(s: String, ahead: float) -> Vector3:
	return xf(clock + ahead) * _side(s, Vector3(stance, 0, -0.01)) * Vector3(1, 0, 1)

# ---------- 부리는 말 ----------
func go(to: Vector3, by: float, face := INF) -> void:   # by 시각까지 그 자리로
	root.to(clock, [[by, Vector3(to.x, 0, to.z)]])
	if face != INF: turn(face, by)
func turn(to: float, by: float) -> void:
	var a := yaw.at(clock).x
	yaw.to(clock, [[by, Vector3(a + wrapf(to - a, -PI, PI), 0, 0)]])
func arms(l: Array, r: Array) -> void:
	hand.l.to(clock, l)
	hand.r.to(clock, r)
func weigh(keys: Array, sides := ["l", "r"]) -> void:
	for s in sides: hold[s].to(clock, keys.map(func(q): return [q[0], Vector3(q[1], q[2] if q.size() > 2 else 0.0, 0)]))
## 도약: take 시각에 발이 떨어지고 high 만큼 솟는다. 웅크림과 착지 받침이 저절로 붙는다 → 착지 시각
func jump(take: float, high: float, deep := 0.30) -> float:
	var v := sqrt(2.0 * G * high)
	hop = [take, take + 2.0 * v / G, v]
	hip.to(clock, [[take - 0.24, Vector3(0, -deep, -0.06)], [take, Vector3(0, 0.035, 0.03)], [take + 0.12, Vector3(0, 0.0, 0.02)], [hop[1] - 0.03, Vector3(0, -0.03, 0.0)], [hop[1] + 0.13, Vector3(0, -deep * 0.86, -0.05)], [hop[1] + 0.52, Vector3(0, -0.04, 0)], [hop[1] + 0.8, Vector3.ZERO]])
	return hop[1]
func land_for(ground_t: float, high: float) -> float: return ground_t + 2.0 * sqrt(2.0 * high / G)

# ---------- 매 순간 ----------
func tick(d: float) -> void:
	if sk == null or not is_instance_valid(sk) or d <= 0.0: return
	d = minf(d, 0.05)
	clock += d
	t += d
	var w := xf(clock)
	man.position = w.origin
	man.rotation.y = yaw.at(clock).x
	var v := root.vel(clock)
	var a := (v - last_v) / d
	last_v = v
	var want := Vector3(a.z, 0, -a.x).limit_length(9.0) * 0.022 + Vector3(v.z, 0, -v.x) * 0.018   # 속도를 얻을 때 앞으로, 멈출 때 뒤로
	lean_v += ((want - lean) * 90.0 - lean_v * 15.0) * d
	lean += lean_v * d
	jolt_v += (-jolt * 130.0 - jolt_v * 13.0) * d
	jolt += jolt_v * d
	var flying: bool = not hop.is_empty() and clock > hop[0] and clock < hop[1]
	# 다리는 녹화된 발걸음(앞으로 달릴 때) 또는 스스로 디디기
	var fw := man.global_basis.z.normalized()
	var sp := v.length()
	var run: bool = sp > 1.5 and v.normalized().dot(fw) > 0.72 and not flying and (hop.is_empty() or clock < hop[0] - 0.30 or clock > hop[1])
	step_w = move_toward(step_w, 0.0 if run else 1.0, d * 6.0)
	if run: man.move(sp)
	elif not man._state in ["idle", "idle_b", "victory", "taunt"]: man.play("idle", 0.25)
	_pelvis(d, flying)
	_feet(d, flying, v)
	_body(d)
	_torso(d, man._state)
	for s in ["l", "r"]: _arm(s)

func _pelvis(_d: float, flying: bool) -> void:
	var pb: int = ix.pelvis
	var pp := sk.get_bone_pose_position(pb)
	var h := hip.at(clock)
	var inv := man.global_transform.affine_inverse()
	var mid: Vector3 = inv * ((feet.l.p + feet.r.p) * 0.5)
	var sh := Vector3(clampf(mid.x, -0.16, 0.16), 0, clampf(mid.z, -0.16, 0.16)) * 0.45 * (0.0 if flying else step_w)
	_keep = {}
	for s in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + s])
		var fo := sk.get_bone_global_pose(ix["foot_" + s])
		_keep[s] = [fo, sk.get_bone_global_pose(ix["calf_" + s]).origin - (th.origin + fo.origin) * 0.5]
	sk.set_bone_pose_position(pb, pp + h + sh)
	var l := man.global_basis.orthonormalized().inverse() * lean
	_turn("pelvis", Quaternion.from_euler(Vector3(l.x * 0.5 + twist.at(clock).x * 0.22, twist.at(clock).y * 0.25, l.z * 0.5)))
var _keep := {}

func _feet(d: float, flying: bool, v: Vector3) -> void:
	var to_sk := sk.global_transform.affine_inverse()
	var up: float = (rest.foot_l as Vector3).y
	for i in 2:
		var s: String = "lr"[i]
		var o: String = "rl"[i]
		var f: Dictionary = feet[s]
		var clip: Transform3D = sk.global_transform * (_keep[s][0] as Transform3D)
		if flying:
			var p: Vector3 = man.global_transform * air[s].at(clock)
			f.p = Vector3(p.x, 0, p.z)
			f.yaw = man.rotation.y
			f.t0 = -1.0
			var tip := clampf((clock - hop[0]) / 0.12, 0.0, 1.0) * clampf((hop[1] - clock) / 0.10, 0.0, 1.0)
			_plant(s, p + Vector3(0, up, 0) * 0.0, man.rotation.y, 0.75 * tip, to_sk)
			continue
		if step_w < 0.5:   # 달리는 동안은 녹화된 발을 따라가고, 멈출 때 그 자리에서 이어받는다
			f.p = Vector3(clip.origin.x, 0, clip.origin.z)
			f.t0 = -1.0
			f.yaw = man.rotation.y
		var home := _stand_at(s, 0.0)
		if f.t0 < 0.0:
			var gap: float = Vector2(f.p.x - home.x, f.p.z - home.z).length()
			var turnd := absf(wrapf(f.yaw - man.rotation.y, -PI, PI))
			var rush: bool = not hop.is_empty() and clock > hop[0] - 0.36 and clock < hop[0]   # 뛰기 직전에는 두 발을 재빨리 모아 딛는다
			var other: bool = feet[o].t0 >= 0.0 and clock - feet[o].t0 < feet[o].dur * (0.35 if rush else 0.62)
			var og: float = Vector2(feet[o].p.x - _stand_at(o, 0.0).x, feet[o].p.z - _stand_at(o, 0.0).z).length()
			if not other and step_w >= 0.5 and (gap > 0.13 + 0.02 * v.length() or turnd > 0.42) and gap >= og - 0.02 and (hop.is_empty() or clock < hop[0] - 0.04 or clock > hop[1]):
				f.t0 = clock
				f.dur = clampf(0.30 - 0.035 * v.length(), 0.17, 0.30) if not rush else clampf(hop[0] - 0.05 - clock, 0.10, 0.17)
				f.from = f.p
				f.y0 = f.yaw
				f.to = _stand_at(s, f.dur + 0.10 if not rush else hop[0] - clock)
				f.y1 = f.y0 + wrapf(yaw.at(clock + f.dur).x - f.y0, -PI, PI)
				f.h = clampf(0.05 + 0.10 * f.from.distance_to(f.to), 0.05, 0.14)
		var y := 0.0
		var tilt := 0.0
		if f.t0 >= 0.0:
			var u: float = clampf((clock - f.t0) / f.dur, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			if u < 0.6 and (hop.is_empty() or clock > hop[0] or clock < hop[0] - 0.4): f.to = f.to.lerp(_stand_at(s, f.dur * (1.0 - u) + 0.08), 1.0 - exp(-d * 20.0))   # 공중에서 디딜 자리를 고친다
			f.p = (f.from as Vector3).lerp(f.to, e)
			f.yaw = lerpf(f.y0, f.y1, e)
			y = sin(PI * pow(u, 0.85)) * f.h
			tilt = 0.55 * sin(PI * minf(1.0, u * 1.6)) * (1.0 - u) - 0.16 * sin(PI * clampf(u * 2.0 - 1.0, 0.0, 1.0))
			if u >= 1.0:
				f.t0 = -1.0
				last_step = clock
				stepped.emit(s, f.p)
		var goal: Vector3 = f.p + Vector3(0, up + y, 0)
		if step_w < 1.0: goal = clip.origin.lerp(goal, step_w)
		_plant(s, goal, f.yaw, tilt, to_sk, clip.basis if step_w < 1.0 else null)

## 발목을 그 자리에. 다리가 모자라면 발끝을 축으로 뒤꿈치를 든다
func _plant(s: String, goal: Vector3, ya: float, tilt: float, to_sk: Transform3D, clip_b: Variant = null) -> void:
	var hipw: Vector3 = sk.global_transform * sk.get_bone_global_pose(ix["thigh_" + s]).origin
	var reach: float = ((rest["thigh_" + s] as Vector3).distance_to(rest["calf_" + s]) + (rest["calf_" + s] as Vector3).distance_to(rest["foot_" + s])) * 0.992
	var fw := Vector3(sin(ya), 0, cos(ya))
	var toe: Vector3 = goal + fw * 0.13 + Vector3(0, -(rest["foot_" + s] as Vector3).y + 0.01, 0)
	var x := Vector3(cos(ya), 0, -sin(ya))
	var a := tilt
	var ank := goal
	for i in 5:
		ank = toe + Basis(x, a) * (goal - toe)
		var over := hipw.distance_to(ank) - reach
		if over <= 0.0 or a > 1.0: break
		a += clampf(over * 5.0, 0.04, 0.3)
	var b := Basis(x, a) * Basis(Vector3.UP, ya)
	if clip_b != null: b = Basis((clip_b as Basis).get_rotation_quaternion().slerp(b.get_rotation_quaternion(), step_w))
	var sb := to_sk.basis.orthonormalized()
	_leg(s, to_sk * ank, sb * (fw * 0.95 + x * (0.16 if s == "l" else -0.16)), sb * b, 0.0)

func _body(_d: float) -> void:
	var w := twist.at(clock)
	var l := man.global_basis.orthonormalized().inverse() * lean
	for q in [["spine_01", 0.22], ["spine_02", 0.26], ["spine_03", 0.30]]:
		_turn(q[0], Quaternion.from_euler(Vector3(w.x * q[1] + l.x * 0.16, w.y * q[1], w.z * q[1] + l.z * 0.16)))

static func _part(q: Quaternion, k: float) -> Quaternion: return Quaternion.IDENTITY.slerp(q if q.w >= 0.0 else -q, k)
static func _twist_of(q: Quaternion, ax: Vector3) -> Quaternion:
	var p := ax * Vector3(q.x, q.y, q.z).dot(ax)
	var o := Quaternion(p.x, p.y, p.z, q.w)
	return o.normalized() if o.length() > 0.0001 else Quaternion.IDENTITY

func _arm(s: String) -> void:
	var w := clampf(hold[s].at(clock).x, 0.0, 1.0)
	if w < 0.004: return
	var ids: Array = ["clavicle_", "upperarm_", "lowerarm_", "hand_"].map(func(n): return ix[n + s])
	var was: Array = ids.map(func(b): return sk.get_bone_pose_rotation(b))
	var m2s := sk.global_transform.affine_inverse() * man.global_transform
	var goal: Vector3 = m2s * hand[s].at(clock)
	var sg := 1.0 if s == "l" else -1.0
	# 어깨: 높이 뻗으면 으쓱, 앞으로 뻗으면 앞으로
	sk.set_bone_pose_rotation(ids[0], Quaternion.IDENTITY)
	var c := sk.get_bone_global_pose(ids[0])
	var chest := sk.get_bone_global_pose(sk.get_bone_parent(ids[0])).basis.orthonormalized()
	var dl: Vector3 = chest.inverse() * (goal - sk.get_bone_global_pose(ids[1]).origin)
	var far := dl.normalized()
	sk.set_bone_pose_rotation(ids[0], Quaternion(Vector3(0, 0, 1), sg * (0.52 * smoothstep(0.0, 0.95, far.y) - 0.06 * smoothstep(0.2, 0.9, -far.y))) * Quaternion(Vector3.UP, -sg * 0.34 * smoothstep(0.1, 0.9, far.z) + sg * 0.30 * smoothstep(0.1, 0.8, -far.z)))
	c = sk.get_bone_global_pose(ids[0])
	var ro: Vector3 = rest["upperarm_" + s]
	var re: Vector3 = rest["lowerarm_" + s]
	var rh: Vector3 = rest["hand_" + s]
	var l1 := ro.distance_to(re)
	var l2 := re.distance_to(rh)
	var a: Vector3 = c * (ro - (rest["clavicle_" + s] as Vector3))
	var v := goal - a
	var dd := clampf(v.length(), 0.12, (l1 + l2) * 0.996)
	var dir := v.normalized()
	var h := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
	var pl: Vector3 = chest * (pole[s] as Vector3)
	pl = (pl - dir * pl.dot(dir)).normalized()
	var el := a + dir * h + pl * sqrt(maxf(0.0004, l1 * l1 - h * h))
	var ha := a + dir * dd
	var f0 := _frame(re - ro, rh - re)
	var u := Basis(_frame(el - a, ha - el) * f0.inverse())
	sk.set_bone_pose_rotation(ids[1], (c.basis.inverse() * u).get_rotation_quaternion())
	var g0 := _frame2(re - ro, rh - re)
	var lo := Basis(_frame2(el - a, ha - el) * g0.inverse())
	sk.set_bone_pose_rotation(ids[2], (u.inverse() * lo).get_rotation_quaternion())
	# 손목: 손끝과 손바닥이 향할 쪽
	var fd: Vector3 = (m2s.basis * fing[s].at(clock)).normalized()
	var pd: Vector3 = m2s.basis * palm[s].at(clock)
	pd = (pd - fd * pd.dot(fd)).normalized()
	var od := fd.cross(pd) if s == "r" else pd.cross(fd)
	var hb := Basis(od, fd, pd) * (hand0[s] as Basis).inverse()
	sk.set_bone_pose_rotation(ids[3], (lo.inverse() * hb).get_rotation_quaternion())
	if w < 0.999:
		for i in 4: sk.set_bone_pose_rotation(ids[i], (was[i] as Quaternion).slerp(sk.get_bone_pose_rotation(ids[i]), w))
	# 도우미 뼈: 접힌 자리는 반만, 손목 비틀림은 아래팔에 나눠
	var qu := sk.get_bone_pose_rotation(ids[1])
	var ql := sk.get_bone_pose_rotation(ids[2])
	var qh := sk.get_bone_pose_rotation(ids[3])
	for q in [["shoulder_h_", _part(qu, 0.5)], ["elbow_h_", _part(ql, 0.5)], ["wrist_h_", _part(qh, 0.5)], ["forearm_tw_", _part(_twist_of(qh, (rh - re).normalized()), 0.7)], ["upperarm_tw_", qu * _twist_of(qu, (re - ro).normalized()).inverse()]]:
		if ix[q[0] + s] >= 0: sk.set_bone_pose_rotation(ix[q[0] + s], q[1])
	var op := clampf(hold[s].at(clock).y, 0.0, 1.0) * w
	if op > 0.01:
		for b in hand0[s + "f"]: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(Quaternion.IDENTITY, op))

static func _frame(u: Vector3, f: Vector3) -> Basis:   # 위팔 방향과 팔이 접히는 면
	var x := u.normalized()
	var n := u.cross(f).normalized()
	return Basis(x, n, x.cross(n))
static func _frame2(u: Vector3, f: Vector3) -> Basis:
	var x := f.normalized()
	var n := u.cross(f).normalized()
	return Basis(x, n, x.cross(n))
