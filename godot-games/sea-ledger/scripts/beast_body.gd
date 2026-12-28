extends RefCounted
## 네발 짐승의 몸놀림(움직임 엔진). 녹화 동작 위에 얹는다:
##  - 네 발은 땅에 박아 두고 몸통만 움직인다 → 숨 쉬고, 무게를 옮기고, 웅크리고, 털어도 발이 미끄러지지 않는다
##  - 비탈·계단에서는 발마다 제 땅 높이를 딛는다
##  - 빨라질 때 뒤로, 멈출 때 앞으로 쏠리고, 돌 때 안쪽으로 기운다
##  - 맞은 쪽으로 밀렸다 돌아오고, 다치면 절뚝인다
##  - 귀는 저마다 까딱이고, 꼬리는 기분대로 흔들린다
##  - 짓(ACTS): 몸 털기·기지개·망보기·땅 긁기·앞발 들기·깡충·들이받기 … 줄 몇 개로 새 짓을 더한다
## 길이는 골반 높이를 1 로 본다. 각은 x + 가 숙임, y + 가 왼쪽, z + 가 왼쪽으로 기욺.
const Core = preload("res://scripts/motion_core.gd")
const LEG := {"hl": ["hip_l", "knee_l", "hock_l", "hpaw_l"], "hr": ["hip_r", "knee_r", "hock_r", "hpaw_r"], "fl": ["shl_l", "elb_l", "wri_l", "fpaw_l"], "fr": ["shl_r", "elb_r", "wri_r", "fpaw_r"]}
## p 몸통 옮김 · r 몸통 돌림 · s 등 휨 · n 목 · h 머리 · jaw 입(x) · tail 꼬리(들기, 옆) · ear 귀(뒤로) · fl fr hl hr 발 옮김
const ACTS := {
	"point": {"len": 2.6, "fr": [[0,0,0,0],[0.2,0,0.16,0.08],[0.80,0,0.16,0.08],[1,0,0,0]], "n": [[0,0,0,0],[0.2,-0.13,0,0],[0.8,-0.13,0,0],[1,0,0,0]], "p": [[0,0,0,0],[0.2,-0.025,0,0.025],[0.8,-0.025,0,0.025],[1,0,0,0]]},
	"nuzzle": {"len": 1.5, "n": [[0,0,0,0],[0.3,0.23,-0.14,0],[0.6,0.19,0.14,0],[1,0,0,0]], "h": [[0,0,0,0],[0.3,-0.10,0,0.12],[0.6,-0.08,0,-0.10],[1,0,0,0]], "mood": "happy"},
	"stretch": {"len": 3.2, "p": [[0, 0, 0, 0], [0.30, 0, -0.10, -0.16], [0.62, 0, -0.12, -0.18], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.30, 0.34, 0, 0], [0.62, 0.38, 0, 0], [1, 0, 0, 0]], "s": [[0, 0, 0, 0], [0.35, -0.28, 0, 0], [0.62, -0.34, 0, 0], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.35, -0.5, 0, 0], [0.62, -0.7, 0, 0], [1, 0, 0, 0]],
		"jaw": [[0.30, 0, 0, 0], [0.48, 0.62, 0, 0], [0.62, 0.5, 0, 0], [0.76, 0, 0, 0]], "tail": [[0, 0, 0, 0], [0.4, 0.5, 0, 0], [1, 0, 0, 0]], "fl": [[0, 0, 0, 0], [0.12, 0, 0.12, 0.16], [0.22, 0, 0, 0.36], [0.72, 0, 0, 0.36], [0.82, 0, 0.12, 0.16], [0.92, 0, 0, 0]], "fr": [[0.06, 0, 0, 0], [0.18, 0, 0.12, 0.16], [0.28, 0, 0, 0.32], [0.78, 0, 0, 0.32], [0.88, 0, 0.12, 0.16], [0.98, 0, 0, 0]]},
	"scan": {"len": 4.6, "n": [[0, 0, 0, 0], [0.10, -0.34, 0.10, 0], [0.24, -0.36, 0.52, 0], [0.42, -0.36, 0.55, 0], [0.54, -0.38, -0.50, 0], [0.74, -0.36, -0.54, 0], [0.90, -0.18, 0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.10, 0.16, 0, 0], [0.20, 0.18, 0.40, 0], [0.42, 0.18, 0.36, 0.05], [0.50, 0.18, -0.42, 0], [0.74, 0.18, -0.36, -0.05], [1, 0, 0, 0]], "tail": [[0, 0, 0, 0], [0.12, 0.35, 0, 0], [0.8, 0.3, 0, 0], [1, 0, 0, 0]], "ear": [[0, 0, 0, 0], [0.1, -0.2, 0, 0], [0.85, -0.2, 0, 0], [1, 0, 0, 0]]},
	"groom": {"len": 4.0, "s": [[0, 0, 0, 0], [0.18, 0, 0.42, 0.06], [0.84, 0, 0.42, 0.06], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.20, 0.18, 1.0, 0], [0.84, 0.2, 1.0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.22, 0.3, 0.85, 0.3], [0.32, 0.05, 0.85, 0.3], [0.42, 0.32, 0.9, 0.3], [0.52, 0.05, 0.85, 0.3], [0.62, 0.32, 0.9, 0.3], [0.72, 0.05, 0.85, 0.3], [0.82, 0.3, 0.85, 0.3], [1, 0, 0, 0]], "jaw": [[0.22, 0.06, 0, 0], [0.32, 0.2, 0, 0], [0.42, 0.05, 0, 0], [0.52, 0.2, 0, 0], [0.62, 0.05, 0, 0], [0.72, 0.2, 0, 0], [0.82, 0, 0, 0]], "p": [[0, 0, 0, 0], [0.2, -0.05, -0.02, 0], [0.84, -0.05, -0.02, 0], [1, 0, 0, 0]]},
	"yawn": {"len": 2.4, "n": [[0, 0, 0, 0], [0.45, -0.30, 0, 0], [0.62, -0.30, 0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.45, -0.38, 0, 0.08], [0.62, -0.36, 0, 0.10], [1, 0, 0, 0]], "jaw": [[0.08, 0, 0, 0], [0.45, 0.80, 0, 0], [0.60, 0.74, 0, 0], [0.76, 0, 0, 0]], "ear": [[0, 0, 0, 0], [0.4, 0.55, 0, 0], [0.7, 0.4, 0, 0], [1, 0, 0, 0]]},
	"paw": {"len": 2.0, "p": [[0, 0, 0, 0], [0.12, 0.04, -0.05, -0.06], [0.88, 0.04, -0.07, -0.08], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.12, 0.07, 0, 0], [0.88, 0.10, 0, 0], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.14, 0.42, 0, 0], [0.30, 0.50, 0.08, 0], [0.55, 0.44, -0.08, 0], [0.88, 0.52, 0, 0], [1, 0, 0, 0]], "ear": [[0, 0, 0, 0], [0.1, 0.6, 0, 0], [0.9, 0.6, 0, 0], [1, 0, 0, 0]], "tail": [[0, 0, 0, 0], [0.12, 0.6, 0.2, 0], [0.4, 0.6, -0.3, 0], [0.7, 0.6, 0.3, 0], [1, 0, 0, 0]],
		"fr": [[0.06, 0, 0, 0], [0.16, 0, 0.16, 0.24], [0.24, 0, 0.0, 0.18], [0.33, 0, 0.0, -0.22], [0.40, 0, 0.16, 0.05], [0.47, 0, 0.0, 0.20], [0.56, 0, 0.0, -0.24], [0.63, 0, 0.16, 0.05], [0.70, 0, 0.0, 0.20], [0.79, 0, 0.0, -0.24], [0.88, 0, 0.10, -0.05], [0.95, 0, 0, 0]]},
	"rear": {"len": 2.3, "hit": 0.72, "p": [[0, 0, 0, 0], [0.12, 0, -0.10, -0.06], [0.34, 0, 0.02, -0.10], [0.58, 0, 0.03, -0.08], [0.72, 0, -0.10, 0.06], [0.84, 0, -0.06, 0.02], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.12, 0.10, 0, 0], [0.34, -0.72, 0, 0], [0.58, -0.80, 0, 0], [0.72, 0.10, 0, 0], [0.84, 0.05, 0, 0], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.34, 0.25, 0, 0], [0.58, 0.30, 0, 0], [0.72, 0.35, 0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.4, 0.25, 0, 0], [0.6, 0.25, 0, 0], [1, 0, 0, 0]], "jaw": [[0.20, 0, 0, 0], [0.40, 0.55, 0, 0], [0.62, 0.45, 0, 0], [0.8, 0, 0, 0]], "ear": [[0, 0, 0, 0], [0.2, 0.6, 0, 0], [0.8, 0.6, 0, 0], [1, 0, 0, 0]],
		"fl": [[0.12, 0, 0, 0], [0.34, 0, 0.78, -0.10], [0.46, 0, 0.72, 0.10], [0.58, 0, 0.82, 0.0], [0.72, 0, 0, 0.06], [1, 0, 0, 0]], "fr": [[0.10, 0, 0, 0], [0.34, 0, 0.72, 0.05], [0.46, 0, 0.82, -0.08], [0.58, 0, 0.76, 0.06], [0.72, 0, 0, 0.04], [1, 0, 0, 0]]},
	"butt": {"len": 1.15, "hit": 0.48, "p": [[0, 0, 0, 0], [0.30, 0, -0.10, -0.22], [0.48, 0, -0.04, 0.26], [0.62, 0, -0.03, 0.16], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.30, 0.10, 0, 0], [0.48, 0.02, 0, 0], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.30, 0.62, 0, 0], [0.48, 0.48, 0, 0], [0.62, -0.25, 0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.30, 0.50, 0, 0], [0.48, 0.42, 0, 0], [0.62, -0.2, 0, 0], [1, 0, 0, 0]], "ear": [[0, 0, 0, 0], [0.2, 0.7, 0, 0], [0.7, 0.5, 0, 0], [1, 0, 0, 0]], "fl": [[0.36, 0, 0, 0], [0.43, 0, 0.10, 0.12], [0.50, 0, 0, 0.22], [0.76, 0, 0, 0.22], [0.86, 0, 0.09, 0.1], [0.96, 0, 0, 0]]},
	"hop": {"len": 0.78, "air": true, "p": [[0, 0, 0, 0], [0.24, 0, -0.16, 0], [0.34, 0, 0.04, 0], [0.55, 0, 0.44, 0], [0.76, 0, 0.02, 0], [0.86, 0, -0.14, 0], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.30, -0.16, 0, 0], [0.55, 0.0, 0.10, 0.08], [0.76, 0.12, 0, 0], [1, 0, 0, 0]], "s": [[0.3, 0, 0, 0], [0.55, -0.15, 0.22, 0], [0.8, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.24, 0.12, 0, 0], [0.5, -0.22, 0, 0], [1, 0, 0, 0]], "tail": [[0.2, 0, 0, 0], [0.55, 0.8, 0, 0], [0.9, 0, 0, 0]]},
	"bow": {"len": 1.7, "p": [[0, 0, 0, 0], [0.18, 0, -0.10, -0.12], [0.40, 0, -0.05, -0.10], [0.55, 0, -0.12, -0.13], [0.76, 0, -0.08, -0.1], [1, 0, 0, 0]], "r": [[0, 0, 0, 0], [0.18, 0.40, 0, 0.05], [0.40, 0.32, 0, -0.06], [0.55, 0.42, 0, 0.06], [0.76, 0.36, 0, 0], [1, 0, 0, 0]], "n": [[0, 0, 0, 0], [0.2, -0.62, 0.15, 0], [0.5, -0.62, -0.15, 0], [0.76, -0.6, 0, 0], [1, 0, 0, 0]], "jaw": [[0.1, 0, 0, 0], [0.25, 0.3, 0, 0], [0.75, 0.3, 0, 0], [0.9, 0, 0, 0]], "fl": [[0, 0, 0, 0], [0.10, 0, 0.08, 0.1], [0.18, 0, 0, 0.26], [0.80, 0, 0, 0.26], [0.9, 0, 0.1, 0.1], [1, 0, 0, 0]], "fr": [[0, 0, 0, 0], [0.10, 0, 0.10, 0.1], [0.18, 0, 0, 0.24], [0.80, 0, 0, 0.24], [0.9, 0, 0.1, 0.1], [1, 0, 0, 0]], "mood": "happy"},
	"stomp": {"len": 0.85, "hl": [[0.05, 0, 0, 0], [0.32, 0, 0.26, 0.06], [0.50, 0, 0, 0], [1, 0, 0, 0]], "p": [[0, 0, 0, 0], [0.3, -0.05, -0.02, 0], [0.55, -0.01, -0.03, 0], [1, 0, 0, 0]], "tail": [[0, 0, 0, 0], [0.22, 0.3, 0.9, 0], [0.5, 0.2, -0.9, 0], [0.8, 0, 0.3, 0], [1, 0, 0, 0]]},
	"call": {"len": 1.9, "n": [[0, 0, 0, 0], [0.22, -0.30, 0, 0], [0.75, -0.34, 0, 0], [1, 0, 0, 0]], "h": [[0, 0, 0, 0], [0.22, -0.16, 0, 0], [0.75, -0.2, 0, 0], [1, 0, 0, 0]], "jaw": [[0.18, 0, 0, 0], [0.30, 0.34, 0, 0], [0.62, 0.28, 0, 0], [0.78, 0, 0, 0]], "p": [[0, 0, 0, 0], [0.2, 0, 0.01, 0], [0.4, 0, -0.03, 0], [0.75, 0, -0.02, 0], [1, 0, 0, 0]], "ear": [[0.1, 0, 0, 0], [0.4, 0.3, 0, 0], [0.9, 0, 0, 0]]},
	"shake": {"len": 1.5},
}
const HOOF := ["cow", "sheep", "goat", "reindeer", "pig", "deer", "horse", "moose", "ox", "bison", "buffalo", "zebra", "boar"]
const NO_FEET := ["die", "knock_down", "get_up", "lie", "sit", "sit_loop", "lick", "pounce"]   # 발을 박지 않는 동작
var b: Node3D
var sk: Skeleton3D
var ix := {}
var rest := {}
var u := 1.0                    # 골반 높이
var t := 0.0
var ground := Callable()        # (x, z) → 땅 높이
var mood := "calm"              # calm happy afraid angry
var hurt := 0.0                 # 0~1 다친 만큼 절뚝임
var low := 0.0                  # 0~1 웅크려 노리기
var act_n := ""
var act_t := 0.0
var wind := 0.0                 # 숨찬 정도
var vel := Vector3.ZERO
var acc := Vector2.ZERO
var last := Vector3.INF
var jolt := Vector3.ZERO
var jolt_v := Vector3.ZERO
var ears := [[2.0, 0.0], [3.5, 0.0]]
var swat := [4.0, 0.0]
var shift := Vector3.ZERO
var shift_to := Vector3.ZERO
var shift_t := 0.0
var mine := {}
var base := {}
var lift := {"fl": 0.0, "fr": 0.0, "hl": 0.0, "hr": 0.0}
var tail_up := 0.0
var _low := 0.0
static var _ln := {}
signal beat(name: String)       # 짓이 닿는 순간(들이받기·앞발 내리찍기)

func _init(m: Node3D) -> void:
	b = m
	sk = m.skel
	for i in sk.get_bone_count():
		var n := str(sk.get_bone_name(i))
		if n.begins_with("jaw"): n = "jaw"
		ix[n] = i
		rest[n] = sk.get_bone_global_rest(i).origin
	u = (rest.pelvis as Vector3).y
	t = randf() * 20.0

func act(n: String) -> bool:   # 짓 하나를 시작한다. 이미 하고 있으면 거절
	if act_n != "" or not ACTS.has(n) or not (b._state in ["idle", "guard", "graze"] or n in ["shake", "call"]): return false
	act_n = n
	act_t = 0.0
	return true

func hit(dir: Vector3, power := 1.0) -> void:   # dir = 세계에서 밀리는 쪽
	var l := b.global_basis.orthonormalized().inverse() * dir.normalized()
	jolt_v += Vector3(l.x, -0.35, l.z) * 3.4 * power

func _ch(ch: String) -> Vector3:
	if act_n == "" or not ACTS[act_n].has(ch): return Vector3.ZERO
	var id := act_n + ch
	if not _ln.has(id):
		var l: RefCounted = Core.Line.new()
		l.k = (ACTS[act_n][ch] as Array).map(func(q): return [float(q[0]), Vector3(q[1], q[2], q[3]), null])
		_ln[id] = l
	return _ln[id].at(act_t)

func _q(n: String, e: Vector3) -> void:   # 뼈를 제 부모 축으로 더 돌린다(쉬는 자세가 곧다)
	if not ix.has(n) or e.length_squared() < 0.000001: return
	var i: int = ix[n]
	sk.set_bone_pose_rotation(i, (Quaternion.from_euler(e) * sk.get_bone_pose_rotation(i)).normalized())

const TOUCH := ["pelvis", "spine1", "spine2", "chest", "neck1", "neck2", "head", "jaw", "ear_l", "ear_r", "tail1", "tail2", "tail3", "tail4", "tail5", "hip_l", "knee_l", "hock_l", "hip_r", "knee_r", "hock_r", "shl_l", "elb_l", "wri_l", "shl_r", "elb_r", "wri_r"]
func _clean() -> void:   # 동작이 새로 쓰지 않은 뼈는 내가 얹기 전으로 되돌린다(쌓이지 않게)
	for n in TOUCH:
		if not ix.has(n): continue
		var i: int = ix[n]
		var r := sk.get_bone_pose_rotation(i)
		if mine.has(i) and r.is_equal_approx(mine[i]):
			r = base[i]
			sk.set_bone_pose_rotation(i, r)
		base[i] = r
	var p: int = ix.pelvis
	var at := sk.get_bone_pose_position(p)
	if mine.has("p") and at.is_equal_approx(mine.p):
		at = base.p
		sk.set_bone_pose_position(p, at)
	base.p = at

func tick(d: float) -> void:
	d = minf(d, 0.05)
	t += d
	_clean()
	var st: String = b._state
	var here := b.global_position
	if last == Vector3.INF: last = here
	var v := (here - last) / d
	last = here
	if v.length() > 14.0: v = Vector3.ZERO
	var a := (v - vel) / d
	vel = vel.lerp(v, 1.0 - exp(-10.0 * d))
	var fw := b.global_basis.z.normalized()
	acc = acc.lerp(Vector2(clampf(a.dot(fw), -9.0, 9.0), clampf(b._turn * vel.length(), -9.0, 9.0)), 1.0 - exp(-5.0 * d))
	wind = move_toward(wind, 1.0 if st == "run" else (0.45 if st == "trot" or hurt > 0.5 else 0.0), d * (0.35 if st == "run" else 0.10))
	jolt_v += (-jolt * 120.0 - jolt_v * 11.0) * d
	jolt += jolt_v * d
	var planted: bool = not st in NO_FEET
	var paws := {}
	if planted:
		for k in LEG: paws[k] = [sk.get_bone_global_pose(ix[LEG[k][2]]), sk.get_bone_global_pose(ix[LEG[k][0]]).origin, sk.get_bone_global_pose(ix[LEG[k][1]]).origin]
	b._supple(d)
	var die: bool = st in ["die", "knock_down"]
	if act_n != "":
		var was := act_t
		act_t += d / float(ACTS[act_n].len)
		var ht := float(ACTS[act_n].get("hit", -1.0))
		if ht > 0.0 and was < ht and act_t >= ht: beat.emit(act_n)
		if act_t >= 1.0 or die or st in ["hit", "stagger", "run"]: act_n = ""
	var calm: bool = st in ["idle", "guard", "graze", "sniff"]
	# 무게 옮기기
	shift_t -= d
	if shift_t <= 0.0:
		shift_t = randf_range(3.0, 7.5)
		shift_to = Vector3(randf_range(-0.055, 0.055), randf_range(-0.03, 0.0), randf_range(-0.03, 0.03)) if calm else Vector3.ZERO
	shift = shift.lerp(shift_to if calm else Vector3.ZERO, 1.0 - exp(-1.6 * d))
	_low = lerpf(_low, low if not die else 0.0, 1.0 - exp(-5.0 * d))
	var br := sin(t * lerpf(1.5, 8.0, wind))
	var ba := lerpf(0.014, 0.034, wind)
	# 몸통
	var p := _ch("p") + shift + jolt * 0.55 + Vector3(0, -0.26 * _low, 0.0) + Vector3(0, br * ba * 0.25, 0)
	var r := _ch("r") + Vector3(-acc.x * 0.010, 0, -shift.x * 0.8) + Vector3(jolt.z * 0.5, 0, -jolt.x * 0.9)
	var lean := clampf(-acc.y * 0.022, -0.20, 0.20)
	r.z += lean
	if hurt > 0.05 and st in ["walk", "trot", "run"]:   # 아픈 앞발을 디딜 때 고개와 어깨를 치켜 무게를 던다
		var c: float = b.anim.current_animation_position / maxf(0.01, b.anim.current_animation_length)
		var limp := maxf(0.0, sin(TAU * c)) * hurt
		p.y -= (1.0 - limp) * 0.05 * hurt
		r.x -= limp * 0.13
		r.z += limp * 0.09
		_q("neck1", Vector3(-limp * 0.22, 0, 0))
	if act_n == "shake":   # 털기: 머리에서 시작해 꼬리로 넘어간다
		var i := 0
		for n in ["head", "neck2", "neck1", "chest", "spine2", "spine1", "pelvis", "tail1", "tail2", "tail3"]:
			var e := clampf((act_t - i * 0.055) / 0.12, 0.0, 1.0) * clampf((0.62 + i * 0.045 - act_t) / 0.2, 0.0, 1.0)
			_q(n, Vector3(0, 0, sin(TAU * 7.2 * act_t * 1.5 - i * 0.55) * e * (0.34 if i < 3 else 0.13)))
			i += 1
	if not die:
		var pb: int = ix.pelvis
		sk.set_bone_pose_position(pb, sk.get_bone_pose_position(pb) + p * u)
		_q("pelvis", r)
		var s := _ch("s")
		for n in ["spine1", "spine2", "chest"]: _q(n, s * 0.34 + Vector3(-br * ba * 0.5, 0, 0) + Vector3(jolt.z * 0.12, jolt.x * 0.20, 0))
		var nk := _ch("n") + Vector3(0.35 * _low, 0, 0) - Vector3(r.x * 0.5, 0, r.z * 0.7)
		_q("neck1", nk * 0.5 + Vector3(jolt.z * 0.35, -jolt.x * 0.5, 0))
		_q("neck2", nk * 0.5 + Vector3(jolt.z * 0.35, -jolt.x * 0.5, 0))
		_q("head", _ch("h") + Vector3(-0.30 * _low + br * ba * 0.9, 0, 0))
		_q("jaw", Vector3(_ch("jaw").x + maxf(0.0, wind - 0.5) * (0.22 + 0.06 * br), 0, 0))
	_ears(d, st)
	_tail(d, st)
	if planted: _legs(d, paws, st)
	for n in TOUCH: if ix.has(n): mine[ix[n]] = sk.get_bone_pose_rotation(ix[n])
	mine["p"] = sk.get_bone_pose_position(ix.pelvis)

func _ears(d: float, st: String) -> void:
	var back := _ch("ear").x + (0.65 if mood in ["afraid", "angry"] or st in ["growl", "bite", "snap", "hit", "stagger"] else (0.35 if st == "run" else 0.0))
	for i in 2:
		var e: Array = ears[i]
		e[0] -= d
		if e[0] <= 0.0: e[0] = randf_range(1.2, 6.5)
		var f := maxf(0.0, 1.0 - absf(e[0] - 0.16) / 0.12) if e[0] < 0.30 else 0.0   # 까딱
		e[1] = lerpf(e[1], back, 1.0 - exp(-7.0 * d))
		var sg := 1.0 if i == 0 else -1.0
		_q("ear_l" if i == 0 else "ear_r", Vector3(-e[1] * 0.8 - f * 0.45, -sg * (e[1] * 0.3 + f * 0.35), -sg * (e[1] * 0.35 + f * 0.25)))

func _tail(d: float, st: String) -> void:
	var up := _ch("tail").x
	var side := _ch("tail").y
	match mood:
		"happy": up += 0.35
		"afraid": up -= 0.55
		"angry": up += 0.25
	if st in ["guard", "growl"]: up += 0.2
	tail_up = lerpf(tail_up, up, 1.0 - exp(-6.0 * d))
	swat[0] -= d
	if swat[0] <= 0.0:   # 파리 쫓기(굽 있는 짐승) · 꼬리 끝 까딱(그 밖)
		swat = [randf_range(2.5, 9.0), 1.0]
	swat[1] = maxf(0.0, float(swat[1]) - d / 1.3)
	var hoof: bool = b.id in HOOF
	for i in 5:
		var w := sin(t * 0.9 - i * 0.5) * 0.05
		if mood == "happy" or (act_n != "" and ACTS[act_n].get("mood", "") == "happy"): w += sin(t * 15.0 - i * 0.55) * 0.20
		elif swat[1] > 0.0: w += sin((1.0 - float(swat[1])) * TAU * 1.5 - i * 0.6) * sin(PI * float(swat[1])) * ((0.42 if hoof else 0.10) + (0.14 * i if not hoof else 0.0))
		_q("tail%d" % (i + 1), Vector3(tail_up * (0.5 if i == 0 else 0.14), side * 0.34 + w, 0))

func _legs(d: float, paws: Dictionary, st: String) -> void:
	var inv := sk.global_transform
	var back := inv.affine_inverse()
	var moving: bool = st in ["walk", "trot", "run"]
	var fly := maxf(0.0, _ch("p").y) * u if act_n != "" and ACTS[act_n].get("air", false) else 0.0
	for k in LEG:
		var q: Array = LEG[k]
		var h: Transform3D = paws[k][0]
		var goal := h.origin + _ch(k) * u
		if fly > 0.0: goal.y += fly * (1.15 if k.begins_with("f") else 0.95)
		if ground.is_valid():
			var w := inv * goal
			var flat: float = (inv * Vector3(goal.x, 0, goal.z)).y
			var g := clampf(float(ground.call(w.x, w.z)) - flat, -0.35 * u * b.scale.y, 0.35 * u * b.scale.y)
			lift[k] = lerpf(lift[k], g, 1.0 - exp(-(18.0 if moving else 9.0) * d))
			goal = back * (w + Vector3(0, lift[k], 0))
		_leg(q, goal, h.basis, paws[k])

func _leg(q: Array, goal: Vector3, foot: Basis, was: Array) -> void:
	var i0: int = ix[q[0]]
	var i1: int = ix[q[1]]
	var i2: int = ix[q[2]]
	var l1: float = (rest[q[0]] as Vector3).distance_to(rest[q[1]])
	var l2: float = (rest[q[1]] as Vector3).distance_to(rest[q[2]])
	var a := sk.get_bone_global_pose(i0).origin
	var v := goal - a
	var dd := clampf(v.length(), absf(l1 - l2) + 0.01 * u, (l1 + l2) * 0.998)
	var dir := v.normalized()
	var bend: Vector3 = (was[2] as Vector3) - ((was[1] as Vector3) + (was[0] as Transform3D).origin) * 0.5   # 무릎이 꺾이던 쪽을 지킨다
	bend = bend - dir * bend.dot(dir)
	if bend.length() < 0.004 * u: bend = Vector3(0, 0, 1.0 if str(q[0]).begins_with("hip") else -1.0)
	bend = (bend - dir * bend.dot(dir)).normalized()
	var h := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
	_aim(i0, i1, a + dir * h + bend * sqrt(maxf(0.0, l1 * l1 - h * h)))
	_aim(i1, i2, a + dir * dd)
	sk.set_bone_pose_rotation(i2, (sk.get_bone_global_pose(i1).basis.orthonormalized().inverse() * foot.orthonormalized()).get_rotation_quaternion())

func _aim(i: int, child: int, at: Vector3) -> void:
	var g := sk.get_bone_global_pose(i)
	var now := (sk.get_bone_global_pose(child).origin - g.origin).normalized()
	var to := (at - g.origin).normalized()
	if now.cross(to).length() < 0.0001: return
	var par := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (par.inverse() * Basis(Quaternion(now, to)) * g.basis.orthonormalized()).get_rotation_quaternion())
