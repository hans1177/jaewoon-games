extends RefCounted
## 몸 덧입힘: 녹화 동작 위에 매 순간 얹는 살아 있는 몸놀림(동작 자료는 그대로).
## 1) 너무 주저앉은 자세를 일으키고 2) 두 발을 실제 땅 높이에 디디고 3) 머리·가슴이 상대를 바라보고 4) 맞은 방향으로 몸이 밀렸다 돌아오고 5) 숨을 쉰다.
## 다리는 두 마디를 다시 풀어서(엉덩이·무릎·발목) 발이 미끄러지거나 뜨지 않는다. 구르기·눕기·쓰러짐에서는 스스로 꺼진다.
# Baked toe-height envelopes sampled on the existing male/female rigs.
# Extra hysteresis on lift keeps heel roll continuous; the ball of the foot
# is the contact marker, not the ankle, which rises during push-off.
const CONTACT_HEIGHT := {"walk": 0.085, "run": 0.075, "sprint": 0.055, "carry_walk": 0.045}
const CONTACT_CAP := 0.045   # maximum horizontal visual correction, in rig metres
const LOOSE := ["down", "knock_down", "get_up", "kneel", "duck", "jump", "leap", "climb", "stun"]
var man: Node3D
var ground: Callable                 # (x, z) → 땅 높이. 없으면 평지
var gaze := Vector3.INF               # 바라볼 곳(세계 좌표)
var rise := 0.0                       # 주저앉은 만큼을 이만큼 일으킨다
var tired := 0.0                      # 숨찬 정도 0~1
var on := 1.0
var sway := Vector3.ZERO                # 골반을 옮긴 만큼(짝다리)
var look := Vector2.ZERO
var lift := Vector2.ZERO
var sink := 0.0
var jolt := Vector3.ZERO
var jolt_v := Vector3.ZERO
var t := 0.0
var sk: Skeleton3D
var ix := {}
var rest := {}
var _prev_root := Vector3.INF
var _prev_yaw := 0.0
var _prev_local_v := Vector3.ZERO
var _motion_lean := Vector3.ZERO
var _contact := {}   # side -> previous authored toe, planted world anchor, offset and weight
var _last_motion_t := -1.0
# Secondary pose attenuation follows the authored action rather than snapping
# from its locomotion/idle value. -1 means no grounded transition history.
var _action_overlay := -1.0
# Per authored pose family, preserve the intentional shoulder/chest silhouette.
# These are purely visual overlay strengths; clip and game timing are unchanged.
const POSE_FOCUS := {"blade": 0.74, "dagger": 0.82, "katana": 0.44, "heavy": 0.40, "shield": 0.62, "pole": 0.46}
var _pose_focus := 1.0



func _init(m: Node3D) -> void:
	man = m
	sk = m.skel
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r", "hip_h_l", "hip_h_r", "knee_h_l", "knee_h_r", "ankle_h_l", "ankle_h_r"]:
		ix[n] = sk.find_bone(n)
		rest[n] = sk.get_bone_global_rest(ix[n]).origin
	t = randf() * 10.0


## 맞음: dir = 세계에서 밀리는 쪽
func hit(dir: Vector3, power := 1.0) -> void:
	var l := man.global_basis.orthonormalized().inverse() * dir.normalized()
	jolt_v += Vector3(l.z, l.x * 0.7, -l.x) * 5.5 * power


func tick(d: float) -> void:
	if sk == null or not is_instance_valid(sk) or d <= 0.0: return
	d = minf(d, 0.05)
	t += d
	var st: String = man._state
	var loose: bool = st in LOOSE or st.begins_with("die_") or st.begins_with("dg_") or st.begins_with("ult_") or man._gone
	if loose: _action_overlay = -1.0
	on = move_toward(on, 0.0 if loose else 1.0, d * (9.0 if loose else 4.0))
	jolt_v += (-jolt * 130.0 - jolt_v * 13.0) * d
	jolt += jolt_v * d
	if on < 0.01:
		_reset_contact()
		return
	_legs(d)
	_torso(d, st)


# Only an observed root displacement can plant a foot; in-place previews,
# airborne states, action clips and teleports retain the authored motion.
func _reset_contact() -> void:
	_contact.clear()
	_prev_root = Vector3.INF
	_prev_local_v = Vector3.ZERO
	_motion_lean = Vector3.ZERO
	_last_motion_t = -1.0

func _motion_sample(d: float) -> bool:
	var st: String = man._state
	if not CONTACT_HEIGHT.has(st) or man._gone:
		_reset_contact()
		return false
	var root := man.global_position
	var forward := man.global_basis.orthonormalized().z
	var yaw := atan2(forward.x, forward.z)
	var prev := _prev_root
	var elapsed := t - _last_motion_t
	var turn := wrapf(yaw - _prev_yaw, -PI, PI)
	_prev_root = root
	_prev_yaw = yaw
	_last_motion_t = t
	if prev == Vector3.INF or elapsed > 0.12 or root.distance_to(prev) > maxf(0.4, 8.0 * d):
		_contact.clear()
		_prev_local_v = Vector3.ZERO
		_motion_lean = Vector3.ZERO
		return false
	var delta := root - prev
	delta.y = 0.0
	var local_v := man.global_basis.orthonormalized().inverse() * delta / d
	var accel := ((local_v - _prev_local_v) / d).limit_length(8.0)
	_prev_local_v = local_v
	# Torso counter-turn and weight transfer are visual only; movement and
	# facing are still fully controlled by the original caller.
	var want := Vector3(clampf(local_v.z * 0.012 + accel.z * 0.005, -0.055, 0.09), clampf(-turn / d * 0.025, -0.09, 0.09), clampf(-local_v.x * 0.018 - accel.x * 0.006, -0.08, 0.08))
	_motion_lean = _motion_lean.lerp(want, 1.0 - exp(-d * 9.0))
	if delta.length() <= d * 0.10: return false
	# The original playback already matches normal straight walk/run speed.
	# Correct only residual speed/turn mismatch (or fast sprint contact), so
	# an already planted, almost-straight knee is not disturbed needlessly.
	var expected: float = float(man.gait.get(st, {}).get("speed", 0.0)) * man.anim.speed_scale * absf(man.scale.x) if man.anim else 0.0
	return st == "sprint" or absf(local_v.z - expected) > maxf(0.12, expected * 0.06) or absf(local_v.x) > 0.12 or absf(turn / d) > 1.0

func _contact_shift(s: String, d: float, moving: bool) -> Vector3:
	if not CONTACT_HEIGHT.has(man._state) or man._gone: return Vector3.ZERO
	var toe := sk.get_bone_global_pose(ix["ball_" + s]).origin
	var world_toe := sk.global_transform * toe
	var c: Dictionary = _contact.get(s, {"prev": toe, "anchor": world_toe, "offset": Vector3.ZERO, "w": 0.0, "planted": false})
	var back := (toe.z - float(c.prev.z)) / d
	var ht: float = CONTACT_HEIGHT[man._state]
	var planted: bool = c.planted
	var low := toe.y < ht + (0.018 if planted else 0.0)
	var desired := world_toe
	if moving and low and back < (-0.05 if planted else -0.15):
		if not planted: c.anchor = world_toe
		desired = c.anchor
		planted = true
	else:
		planted = false
	var drift: Vector3 = sk.global_basis.inverse() * (desired - world_toe)
	drift.y = 0.0
	# Slide the anchor only to the edge of its correction budget. Abruptly
	# dropping it here produces a visible skid on sustained speed mismatch.
	# Swing release still fades naturally below.
	var cap := CONTACT_CAP * (0.67 if man._state == "carry_walk" else 1.0)
	if drift.length() > cap:
		drift = drift.limit_length(cap)
		c.anchor = world_toe + sk.global_basis * drift
	var target_w := 1.0 if planted else 0.0
	c.w = move_toward(float(c.w), target_w, d * (12.0 if planted else 8.0))
	c.offset = (c.offset as Vector3).move_toward(drift, d * 0.24)
	c.prev = toe
	c.planted = planted
	_contact[s] = c
	return (c.offset as Vector3).limit_length(cap) * float(c.w) * on

func _legs(d: float) -> void:
	var moving := _motion_sample(d)
	var pb: int = ix.pelvis
	var pp := sk.get_bone_pose_position(pb)
	var hold := {}
	for s in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + s])
		var ca := sk.get_bone_global_pose(ix["calf_" + s])
		var fo := sk.get_bone_global_pose(ix["foot_" + s])
		hold[s] = [fo, (ca.origin - (th.origin + fo.origin) * 0.5), _contact_shift(s, d, moving)]
	var inv := sk.global_transform
	var g := Vector2.ZERO
	if ground.is_valid():
		for i in 2:
			var w: Vector3 = inv * (hold["lr"[i]][0] as Transform3D).origin
			g[i] = clampf((float(ground.call(w.x, w.z)) - man.global_position.y) / man.scale.y, -0.32, 0.32)
	lift = lift.lerp(g, 1.0 - exp(-d * 16.0))
	var drop: float = maxf(0.0, float(rest.pelvis.y) * float(man.skel.motion_scale) - pp.y - 0.02)
	sink = lerpf(sink, drop * rise + minf(0.0, minf(lift.x, lift.y)) * 0.85, 1.0 - exp(-d * 14.0))
	pp.y += sink * on
	pp += sway * on
	sk.set_bone_pose_position(pb, pp)
	for i in 2:
		var s: String = "lr"[i]
		var fo: Transform3D = hold[s][0]
		var goal: Vector3 = fo.origin + Vector3(0, lift[i] * on, 0) + hold[s][2]
		_leg(s, goal, hold[s][1], fo.basis, lift[1 - i] - lift[i])


func _leg(s: String, goal: Vector3, pole: Vector3, foot: Basis, _tilt: float) -> void:
	var th: int = ix["thigh_" + s]
	var ca: int = ix["calf_" + s]
	var fo: int = ix["foot_" + s]
	var l1: float = (rest["thigh_" + s] as Vector3).distance_to(rest["calf_" + s])
	var l2: float = (rest["calf_" + s] as Vector3).distance_to(rest["foot_" + s])
	var a := sk.get_bone_global_pose(th).origin
	var v := goal - a
	var dd := clampf(v.length(), 0.15, (l1 + l2) * 0.997)
	var dir := v.normalized()
	var h := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
	var p := pole - dir * pole.dot(dir)
	if p.length() < 0.02: p = Vector3(0, 0, 1) - dir * dir.z
	var knee := a + dir * h + p.normalized() * sqrt(maxf(0.0, l1 * l1 - h * h))
	_aim(th, ca, knee)
	_aim(ca, fo, a + dir * dd)
	var pb := sk.get_bone_global_pose(ca).basis
	sk.set_bone_pose_rotation(fo, (pb.inverse() * foot).get_rotation_quaternion())
	for q in [["hip_h_", "thigh_"], ["knee_h_", "calf_"], ["ankle_h_", "foot_"]]:   # 살이 접히지 않게 하는 반 뼈
		if ix[q[0] + s] >= 0: sk.set_bone_pose_rotation(ix[q[0] + s], Quaternion.IDENTITY.slerp(sk.get_bone_pose_rotation(ix[q[1] + s]), 0.5))


func _aim(b: int, child: int, at: Vector3) -> void:
	var g := sk.get_bone_global_pose(b)
	var now := (sk.get_bone_global_pose(child).origin - g.origin).normalized()
	var to := (at - g.origin).normalized()
	if now.cross(to).length() < 0.0001: return
	var par := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis
	sk.set_bone_pose_rotation(b, (par.inverse() * Basis(Quaternion(now, to)) * g.basis).get_rotation_quaternion())


## 뼈를 골격 좌표 축으로 더 돌린다
func _turn(n: String, q: Quaternion) -> void:
	var b: int = ix[n]
	var par := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.orthonormalized()
	var g := sk.get_bone_global_pose(b).basis.orthonormalized()
	sk.set_bone_pose_rotation(b, (par.inverse() * Basis(q) * g).get_rotation_quaternion())


# Only secondary torso/head/breath/shoulder pose is blended. The authored
# animation's playback, action events, hands, legs and root are not retimed.
# Grounded actions gain attention quickly, then ease back after recovery.
func _action_weight(d: float, st: String, act: bool) -> float:
	var target := 1.0 if act else 0.0
	if st in LOOSE or st == "dodge" or st.begins_with("die_") or st.begins_with("dg_") or st.begins_with("ult_") or man._gone:
		# Deliberate loose/airborne clips retain their existing overlay.
		_action_overlay = -1.0
		return target
	if _action_overlay < 0.0:
		_action_overlay = target
	else:
		var rate := 15.0 if target > _action_overlay else 7.0
		_action_overlay = lerpf(_action_overlay, target, 1.0 - exp(-d * rate))
		if absf(_action_overlay - target) < 0.001: _action_overlay = target
	return _action_overlay

# Pure temporal weighting: this never reads or advances the AnimationPlayer.
static func pose_focus_value(previous: float, d: float, st: String, battle: bool, gone: bool) -> float:
	# Civilian/work/ordinary preview poses retain the earlier overlay.
	if not battle or gone or st in LOOSE or st in ["dodge", "hit", "hit_head", "stagger"] or st.begins_with("die_") or st.begins_with("dg_") or st.begins_with("ult_"):
		return 1.0
	var target := 1.0
	var family := st.get_slice("_", 0)
	if POSE_FOCUS.has(family) and (st.ends_with("_guard") or st.ends_with("_chain") or st.ends_with("_stab") or st.get_slice("_", 1) in ["1", "2", "3"]):
		target = float(POSE_FOCUS[family])
	elif st in ["aim", "fire", "pfire"]:
		target = 0.55 if st == "pfire" else 0.42
	var weight := lerpf(previous, target, 1.0 - exp(-d * (14.0 if target < previous else 8.0)))
	return target if absf(weight - target) < 0.001 else weight

func _pose_focus_weight(d: float, st: String) -> float:
	_pose_focus = pose_focus_value(_pose_focus, d, st, man.combat_motion, man._gone)
	return _pose_focus

func _torso(d: float, st: String) -> void:
	var want := Vector2.ZERO
	if gaze != Vector3.INF:
		var hd := sk.get_bone_global_pose(ix.head)
		var l := sk.global_transform.affine_inverse() * gaze - hd.origin
		var cur := hd.basis.z
		want.x = clampf(wrapf(atan2(l.x, l.z) - atan2(cur.x, cur.z), -PI, PI), -0.9, 0.9)
		want.y = clampf(atan2(l.y, Vector2(l.x, l.z).length()) - asin(clampf(cur.y, -1.0, 1.0)), -0.55, 0.62)
	look = look.lerp(want, 1.0 - exp(-d * 7.0))
	var act: bool = man.is_act(st)
	var mix := _action_weight(d, st, act)
	var focus := _pose_focus_weight(d, st)
	var yaw := look.x * on * lerpf(1.0, 0.45, mix)
	var pit := look.y * on
	var br := sin(t * lerpf(1.7, 4.2, tired)) * lerpf(0.012, 0.045, tired) * lerpf(1.0, 0.3, mix)
	var rock := sin(t * 0.63) * 0.014 * (1.0 - mix)
	for q in [["spine_02", 0.14, 0.16, 0.45], ["spine_03", 0.18, 0.20, 0.55], ["neck_01", 0.26, 0.26, -0.25], ["head", 0.34, 0.34, -0.45]]:
		var x := Vector3(cos(yaw), 0, -sin(yaw))
		var f := focus if q[0] in ["spine_02", "spine_03"] else 1.0
		var r := Quaternion(Vector3.UP, (yaw * q[1] + rock) * f) * Quaternion(x, (-pit * q[2] - br * q[3]) * f)
		if CONTACT_HEIGHT.has(st):
			r = Quaternion.from_euler(_motion_lean * float(q[1]) * on) * r
		var j: Vector3 = jolt * float(q[3]) * on
		if j.length() > 0.0005: r = Quaternion(j.normalized(), minf(j.length(), 0.6)) * r
		_turn(q[0], r)
	for s in ["l", "r"]:   # 숨 쉴 때 어깨가 함께 오르내린다
		_turn("clavicle_" + s, Quaternion(Vector3(0, 0, 1), (1.0 if s == "l" else -1.0) * maxf(0.0, br) * 1.2 * focus))
