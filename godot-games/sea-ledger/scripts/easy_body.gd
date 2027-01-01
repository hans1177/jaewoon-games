extends "res://scripts/motion_core.gd"
## 가만히 선 사람의 살아 있는 몸: 무게를 이 발 저 발로 옮기고, 손을 저마다 다른 곳에 두고, 말 상대나 지나가는 이를 바라본다.
## 움직임 엔진의 손·골반만 빌려 쓴다(자리는 부르는 쪽이 정한다). 걷거나 일하는 동안은 손을 놓고 숨과 눈길만 남긴다.
## 자세: [왼손 자리, 왼손끝, 왼손바닥, 오른손…] — 몸 기준, x 는 바깥쪽이 +
const POSES := {
	"side": [[Vector3(0.27, 0.80, 0.05), Vector3(0.05, -1, 0.16), Vector3(-1, 0, 0.1)], [Vector3(0.27, 0.80, 0.03), Vector3(0.05, -1, 0.12), Vector3(-1, 0, 0.1)]],
	"front": [[Vector3(0.055, 0.93, 0.21), Vector3(-0.62, -0.75, 0.16), Vector3(0.1, 0, -1)], [Vector3(0.075, 0.955, 0.175), Vector3(-0.62, -0.75, 0.16), Vector3(0.1, 0, -1)]],
	"back": [[Vector3(0.05, 0.96, -0.20), Vector3(-0.72, -0.66, -0.1), Vector3(0, 0, -1)], [Vector3(0.07, 0.98, -0.165), Vector3(-0.72, -0.66, -0.1), Vector3(0, 0, -1)]],
	"hip": [[Vector3(0.255, 1.03, 0.02), Vector3(-0.55, -0.55, 0.62), Vector3(-0.8, 0.1, -0.6)], [Vector3(0.27, 0.80, 0.04), Vector3(0.05, -1, 0.14), Vector3(-1, 0, 0.1)]],
	"belt": [[Vector3(0.14, 1.02, 0.20), Vector3(-0.72, -0.62, 0.22), Vector3(-0.1, 0.1, -1)], [Vector3(0.27, 0.80, 0.03), Vector3(0.05, -1, 0.12), Vector3(-1, 0, 0.1)]],
	"wrist": [[Vector3(0.27, 0.80, 0.05), Vector3(0.05, -1, 0.16), Vector3(-1, 0, 0.1)], [Vector3(-0.12, 0.93, 0.19), Vector3(-0.85, -0.45, 0.2), Vector3(0, 0, -1)]],
	"chin": [[Vector3(0.02, 1.12, 0.24), Vector3(-0.95, 0.05, 0.1), Vector3(0, 0, -1)], [Vector3(0.05, 1.40, 0.18), Vector3(-0.3, 0.93, -0.1), Vector3(0, 0.1, -1)]],
}
var ways: Array = ["side", "hip", "belt", "front", "back"]
var next := 0.0
var glance := 0.0
var friend: Node3D            # 말 상대
var flip := false
var armed := false
var wide := 0.0      # 품이 넓은 옷이면 손을 조금 벌린다

func _init(m: Node3D) -> void:
	super(m)
	armed = str(m.look.get("arms", "")) != ""
	flip = randf() < 0.5 and not armed
	wide = 0.035 if m._full() else 0.0
	next = 0.0

func pose(k: String, sec := 0.9) -> void:
	var p: Array = POSES[k]
	for i in 2:
		var s: String = "lr"[i] if not flip else "rl"[i]
		var q: Array = p[i]
		var at: Vector3 = q[0]
		if at.x > 0.2: at.x += wide
		if at.z > 0.12 and at.y < 1.1: at.z += wide
		hand[s].to(clock, [[clock + sec, _side(s, at + Vector3(randf_range(-0.012, 0.012), randf_range(-0.015, 0.015), 0))]])
		fing[s].to(clock, [[clock + sec, _side(s, q[1])]])
		palm[s].to(clock, [[clock + sec, _side(s, q[2])]])
		pole[s] = _side(s, Vector3(0.75, -0.25, -0.62))

func tick(d: float) -> void:
	if sk == null or not is_instance_valid(sk) or d <= 0.0: return
	d = minf(d, 0.05)
	clock += d
	t += d
	var st: String = man._state
	var idle: bool = st == "idle" and man.tool_now == ""
	if clock >= glance:   # 가끔 다른 곳을 본다
		glance = clock + randf_range(2.5, 6.0)
		gaze = Vector3.INF
		if friend and is_instance_valid(friend) and randf() < 0.75: gaze = friend.global_transform * Vector3(0, 1.55, 0)
		elif randf() < 0.45: gaze = man.global_transform * Vector3(randf_range(-4, 4), randf_range(1.0, 2.0), 5.0)
	if idle and clock >= next:
		next = clock + randf_range(5.0, 11.0)
		if hold.l.at(clock).x < 0.5: weigh([[clock + 0.8, 1.0, 0.0]], ["l"] if armed else ["l", "r"])   # 무기를 쥔 손은 그대로 둔다
		pose(ways[randi() % ways.size()], randf_range(0.8, 1.4))
		var side := (1.0 if hip.at(clock).x <= 0.0 else -1.0) * randf_range(0.022, 0.042)   # 짝다리: 무게를 반대쪽 발로
		hip.to(clock, [[clock + randf_range(0.9, 1.5), Vector3(side, -0.012, randf_range(-0.01, 0.012))]])
		twist.to(clock, [[clock + 1.3, Vector3(randf_range(-0.03, 0.03), randf_range(-0.12, 0.12), side * 1.1)]])
	elif not idle and hold.l.at(clock + 1.0).x > 0.5:
		weigh([[clock + 0.35, 0.0, 0.0]])
		hip.to(clock, [[clock + 0.4, Vector3.ZERO]])
		twist.to(clock, [[clock + 0.4, Vector3.ZERO]])
		next = clock + 0.6
	sway = hip.at(clock)
	jolt_v += (-jolt * 130.0 - jolt_v * 13.0) * d
	jolt += jolt_v * d
	on = move_toward(on, 0.0 if st in LOOSE else 1.0, d * 4.0)
	_legs(d)
	_body(d)
	_torso(d, st)
	for s in ["l", "r"]: _arm(s)
