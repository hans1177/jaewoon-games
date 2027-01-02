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

# Combat visuals use the *actual* authored sample and world displacement.
# LandBattle can intentionally shorten/extend a root stride against a target.
# Keep stance contact and the last displayed pose without retiming or moving
# the gameplay root. Allocate only for active grounded combatants.
const BATTLE_JOINTS := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "upperarm_tw_l", "upperarm_tw_r", "lowerarm_tw_l", "lowerarm_tw_r", "elbow_h_l", "elbow_h_r"]
var _battle_ids: Array[int] = []
var _battle_limits := {}
var _battle_world := Vector3.INF
var _battle_last := {}
var _battle_offsets := {}
var _battle_clip := ""
var _battle_pos := -1.0
var _battle_pending := false
var _battle_age := 1.0
var _battle_duration := 0.12
var _battle_hip_offset := Vector3.ZERO
var _battle_last_pelvis := Vector3.ZERO
var _action_feet := {}
var _action_gait := ""
var _action_root := Vector3.INF
var _action_turn := 0.0
var _action_hip := Vector3.ZERO
var _battle_feet := {}
var _battle_raw_yaw := 0.0
var _action_poles := {}

# Idle turns also need a support foot: rotating the character root with
# both feet glued to its local pose otherwise makes them skate in a circle.
var _pivot_root := Vector3.INF
var _pivot_yaw := 0.0
var _pivot_last_t := -1.0
var _pivot_side := ""
var _pivot_angle := 0.0
var _pivot_anchor := Vector3.ZERO
var _pivot_toes := {}
var _pivot_offsets := {"l": Vector3.ZERO, "r": Vector3.ZERO}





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
	if man.combat_motion:
		_battle_capture_feet(st)
		_battle_pose_start(d, st)
		_battle_singularities(d, st, false)
	elif not _battle_feet.is_empty():
		_battle_feet.clear()
		_battle_reset()
	_legs(d)
	_torso(d, st)
	if man.combat_motion:
		_battle_singularities(d, st, true)
		_battle_pose_end(st)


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


func _battle_family_action(st: String) -> bool:
	var fam := st.get_slice("_", 0)
	return POSE_FOCUS.has(fam) and (st.ends_with("_chain") or st.ends_with("_guard") or st.ends_with("_stab") or st.get_slice("_", 1) in ["1", "2", "3"])

func _battle_grounded(st: String) -> bool:
	return man.combat_motion and not man._gone and (_battle_family_action(st) or st in ["idle", "walk", "run", "sprint", "guard", "pfire", "fire", "aim", "block", "block_shield", "parry", "riposte", "hit", "hit_head", "stagger"])

func _battle_reset() -> void:
	_battle_last.clear()
	_battle_offsets.clear()
	_battle_world = Vector3.INF
	_battle_clip = ""
	_battle_pos = -1.0
	_battle_pending = false
	_battle_age = 1.0
	_action_feet.clear()
	_action_poles.clear()
	_action_gait = ""
	_action_root = Vector3.INF
	_action_hip = Vector3.ZERO

# Save the real animated feet before visual pelvis/upper-body carry.
# A body turn must not drag the original ground contact with it.
func _battle_capture_feet(st: String) -> void:
	_battle_feet.clear()
	if not _battle_grounded(st) or st in ["walk", "run", "sprint"]: return
	for side in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + side])
		var ca := sk.get_bone_global_pose(ix["calf_" + side])
		var fo := sk.get_bone_global_pose(ix["foot_" + side])
		var toe := sk.get_bone_global_pose(ix["ball_" + side]).origin
		_battle_feet[side] = [fo, ca.origin - (th.origin + fo.origin) * 0.5, toe]
	var f := sk.get_bone_global_pose(ix.pelvis).basis.z
	_battle_raw_yaw = atan2(f.x, f.z)

func _battle_pose_start(d: float, st: String) -> void:
	if not _battle_grounded(st) or man.anim == null or not man.anim.is_playing():
		_battle_reset()
		return
	if _battle_ids.is_empty():
		for n in BATTLE_JOINTS:
			var b := sk.find_bone(n)
			if b < 0: continue
			_battle_ids.append(b)
			# Angular limits are deliberately generous; only singular samples
			# (arm/hip flips) outside the recorded motion's normal range catch.
			var upper: bool = n.begins_with("upperarm") or n.begins_with("lowerarm") or n.begins_with("hand") or n.begins_with("elbow")
			_battle_limits[b] = deg_to_rad(1200.0 if upper else (900.0 if n.begins_with("pelvis") or n.begins_with("spine") else 1050.0))
			# Human._step_anim restores the base pose when playback pauses.
			ix[n] = b
	var here := man.global_position
	if _battle_world != Vector3.INF and here.distance_to(_battle_world) > maxf(0.55, 14.0 * d): _battle_reset()
	_battle_world = here
	var pos: float = man.anim.current_animation_position
	var clip: String = str(man.anim.current_animation)
	var changed: bool = clip != _battle_clip or (man.is_act(st) and pos < _battle_pos - 0.005)
	_battle_clip = clip
	_battle_pos = pos
	if changed:
		_battle_offsets.clear()
		_battle_pending = not _battle_last.is_empty()
		_battle_age = 1.0
		# _beats can change clip after _step_anim has sampled the old pose.
		# Wait for the *new* actual sample instead of freezing the old one.
	if _battle_pending and pos > 0.0005:
		_battle_pending = false
		_battle_duration = 0.11 if man.is_act(st) else 0.15
		_battle_age = 0.0
		for b in _battle_ids:
			if not _battle_last.has(b): continue
			var before: Quaternion = _battle_last[b]
			var now := sk.get_bone_pose_rotation(b)
			var offset := before * now.inverse()
			var angle := Quaternion.IDENTITY.angle_to(offset)
			if angle > 0.008:
				# Bound carry; opposed poses must still articulate immediately.
				_battle_offsets[b] = Quaternion.IDENTITY.slerp(offset, minf(1.0, 0.90 / angle))
		_battle_hip_offset = (_battle_last_pelvis - sk.get_bone_pose_position(ix.pelvis)).limit_length(0.075)
	if _battle_offsets.is_empty() or _battle_age >= _battle_duration: return
	_battle_age += d
	# Preserve instantaneous anticipation and all authored hit keyframes.
	var u := clampf(_battle_age / _battle_duration, 0.0, 1.0)
	var w := 0.90 * (1.0 - u * u * (3.0 - 2.0 * u))
	for b in _battle_offsets:
		var q: Quaternion = _battle_offsets[b]
		sk.set_bone_pose_rotation(b, Quaternion.IDENTITY.slerp(q, w) * sk.get_bone_pose_rotation(b))
	sk.set_bone_pose_position(ix.pelvis, sk.get_bone_pose_position(ix.pelvis) + _battle_hip_offset * w)


# Clip transitions alone cannot fix a discontinuous native sample inside an
# attack. Catch only exceptional frame-to-frame local rotations (a knee,
# wrist or pelvis can flip as the authored IK branch changes). Ordinary
# arcs are untouched. Bound both the correction and its per-second rate;
# no animation seek, speed, event or damage clock is changed.
func _battle_singularities(d: float, st: String, upper_only: bool) -> void:
	if not _battle_grounded(st) or man.anim == null or not man.anim.is_playing() or _battle_last.is_empty(): return
	if not man.is_act(st) and _battle_age >= _battle_duration: return
	# Do not damp the authored airborne pose or spin apex.
	var high := minf(sk.get_bone_global_pose(ix.ball_l).origin.y, sk.get_bone_global_pose(ix.ball_r).origin.y)
	if high > 0.13 * float(sk.motion_scale): return
	var contact_weight := 1.0
	var t_now: float = man.anim.current_animation_position
	var g: Dictionary = man.gait.get(st, {})
	if st.ends_with("_chain"):
		for beat in g.get("beats", []):
			var mid := (float(beat[1]) + float(beat[2])) * 0.5
			contact_weight = minf(contact_weight, smoothstep(0.012, 0.07, absf(t_now - mid)))
	else:
		var swing: Array = g.get("swing", [])
		if swing.size() == 2:
			contact_weight = smoothstep(0.012, 0.07, absf(t_now - (float(swing[0]) + float(swing[1])) * 0.5))
	for b in _battle_ids:
		if not _battle_last.has(b): continue
		var name := sk.get_bone_name(b)
		var upper: bool = name.begins_with("upperarm") or name.begins_with("lowerarm") or name.begins_with("hand") or name.begins_with("elbow")
		if upper != upper_only: continue
		if not upper and (name.begins_with("thigh") or name.begins_with("calf") or name.begins_with("foot") or name.begins_with("ball")): continue
		var prev: Quaternion = _battle_last[b]
		var q := sk.get_bone_pose_rotation(b)
		var angle := prev.angle_to(q)
		var limit: float = float(_battle_limits[b]) * d
		if angle <= limit: continue
		var excess := angle - limit
		# One singular frame may carry a very large turn. Limit the
		# visual correction so fast authored accents still read as such.
		var carry := minf(excess, 0.85) * contact_weight
		sk.set_bone_pose_rotation(b, prev.slerp(q, 1.0 - carry / angle))

func _battle_pose_end(st: String) -> void:
	if not _battle_grounded(st) or man.anim == null or not man.anim.is_playing(): return
	_battle_last.clear()
	for b in _battle_ids: _battle_last[b] = sk.get_bone_pose_rotation(b)
	_battle_last_pelvis = sk.get_bone_pose_position(ix.pelvis)

# The source's root displacement is nominal; actual battle stride can be
# scaled by collision/target distance. Classify support against the nominal
# toe trajectory, then use the visible world toe as the anchor.
func _action_sample(d: float) -> bool:
	var st: String = man._state
	if not _battle_grounded(st) or not (_battle_family_action(st) and not st.ends_with("_guard")) or man.anim == null:
		_action_feet.clear()
		_action_gait = ""
		_action_root = Vector3.INF
		_action_hip = Vector3.ZERO
		return false
	var now := man.global_position
	var yaw := _battle_raw_yaw if not _battle_feet.is_empty() else atan2(sk.get_bone_global_pose(ix.pelvis).basis.z.x, sk.get_bone_global_pose(ix.pelvis).basis.z.z)
	var valid := _action_gait == st and _action_root != Vector3.INF and now.distance_to(_action_root) <= maxf(0.45, 12.0 * d) and absf(wrapf(yaw - _action_turn, -PI, PI)) < d * 4.5
	if not valid:
		_action_feet.clear()
		_action_poles.clear()
	_action_gait = st
	_action_root = now
	_action_turn = yaw
	return valid

func _action_shift(s: String, d: float, valid: bool) -> Vector3:
	if _action_gait == "": return Vector3.ZERO
	var toe: Vector3 = _battle_feet[s][2] if _battle_feet.has(s) else sk.get_bone_global_pose(ix["ball_" + s]).origin
	var world_toe := sk.global_transform * toe
	var nominal := toe + Vector3(0, 0, man._go)
	var c: Dictionary = _action_feet.get(s, {"prev": nominal, "anchor": world_toe, "offset": Vector3.ZERO, "w": 0.0, "planted": false})
	var delta: Vector3 = nominal - c.prev
	var speed := Vector2(delta.x, delta.z).length() / d
	var planted: bool = c.planted
	var support := valid and toe.y < float(sk.motion_scale) * (0.092 if planted else 0.075) and speed < (0.85 if planted else 0.55)
	if support and not planted: c.anchor = world_toe
	var drift := sk.global_basis.inverse() * ((c.anchor as Vector3) - world_toe) if support else Vector3.ZERO
	drift.y = 0.0
	if drift.length() < 0.008: drift = Vector3.ZERO
	# Shoulder/torso articulation comes from the recorded clip; do not
	# wrench a planted leg past a short, recoverable stance correction.
	var cap := 0.105
	if drift.length() > cap:
		drift = drift.limit_length(cap)
		c.anchor = world_toe + sk.global_basis * drift
	c.w = move_toward(float(c.w), 1.0 if support else 0.0, d * (14.0 if support else 10.0))
	c.offset = (c.offset as Vector3).move_toward(drift, d * 0.75)
	c.prev = nominal
	c.planted = support
	_action_feet[s] = c
	return (c.offset as Vector3).limit_length(cap) * float(c.w) * on


func _pivot_reset() -> void:
	_pivot_root = Vector3.INF
	_pivot_side = ""
	_pivot_angle = 0.0
	_pivot_toes.clear()
	_pivot_offsets.l = Vector3.ZERO
	_pivot_offsets.r = Vector3.ZERO

func _pivot_idle(st: String) -> bool:
	return st in ["idle", "idle_b", "idle_fold", "talk", "guard"] or st.ends_with("_guard")

func _pivot_sample(d: float) -> void:
	var st: String = man._state
	var root := man.global_position
	var f := man.global_basis.orthonormalized().z
	var yaw := atan2(f.x, f.z)
	var prev := _pivot_root
	var turn := wrapf(yaw - _pivot_yaw, -PI, PI)
	var elapsed := t - _pivot_last_t
	if prev == Vector3.INF or elapsed > 0.12 or root.distance_to(prev) > maxf(0.35, 9.0 * d) or man._gone:
		_pivot_reset()
		prev = Vector3.INF
	_pivot_root = root
	_pivot_yaw = yaw
	_pivot_last_t = t
	if man._gone or (not _pivot_idle(st) and not CONTACT_HEIGHT.has(st)):
		_pivot_reset()
		return
	var motion := root - prev if prev != Vector3.INF else Vector3.ZERO
	motion.y = 0.0
	var active := _pivot_idle(st) and prev != Vector3.INF and motion.length() <= d * 0.20 and absf(turn) >= d * 0.14 and absf(turn) < d * 9.0
	var toes := {}
	for side in ["l", "r"]:
		var p: Vector3 = _battle_feet[side][2] if man.combat_motion and _battle_feet.has(side) else sk.get_bone_global_pose(ix["ball_" + side]).origin
		toes[side] = sk.global_transform * p
	var cap := 0.075 * maxf(0.75, float(sk.motion_scale))
	if active:
		if _pivot_side == "":
			_pivot_side = "l" if turn >= 0.0 else "r"
			_pivot_anchor = _pivot_toes.get(_pivot_side, toes[_pivot_side])
			_pivot_angle = 0.0
		_pivot_angle += absf(turn)
		# A short support turn followed by a natural alternate step;
		# never drag an anchored toe beyond the rig's small visual budget.
		var drift: Vector3 = sk.global_basis.inverse() * (_pivot_anchor - (toes[_pivot_side] as Vector3))
		drift.y = 0.0
		if _pivot_angle >= 0.48 or drift.length() > cap:
			_pivot_side = "r" if _pivot_side == "l" else "l"
			_pivot_anchor = toes[_pivot_side]
			_pivot_angle = 0.0
	else:
		_pivot_side = ""
		_pivot_angle = 0.0
	for side in ["l", "r"]:
		var goal := Vector3.ZERO
		if active and side == _pivot_side:
			goal = sk.global_basis.inverse() * (_pivot_anchor - (toes[side] as Vector3))
			goal.y = 0.0
			goal = goal.limit_length(cap)
		elif active:
			goal.y = sin(PI * clampf(_pivot_angle / 0.48, 0.0, 1.0)) * 0.035 * maxf(0.75, float(sk.motion_scale))
		_pivot_offsets[side] = (_pivot_offsets[side] as Vector3).move_toward(goal, d * 0.50)
	_pivot_toes = toes

func _legs(d: float) -> void:
	var moving := _motion_sample(d)
	_pivot_sample(d)
	var action_valid := _action_sample(d) if man.combat_motion else false
	var pb: int = ix.pelvis
	var pp := sk.get_bone_pose_position(pb)
	var hold := {}
	for s in ["l", "r"]:
		var th := sk.get_bone_global_pose(ix["thigh_" + s])
		var ca := sk.get_bone_global_pose(ix["calf_" + s])
		var fo := sk.get_bone_global_pose(ix["foot_" + s])
		var pole := ca.origin - (th.origin + fo.origin) * 0.5
		if _battle_feet.has(s):
			fo = _battle_feet[s][0]
			pole = _battle_feet[s][1]
		var shift: Vector3 = _contact_shift(s, d, moving) + _action_shift(s, d, action_valid) + (_pivot_offsets[s] as Vector3)
		if _action_feet.has(s) and bool(_action_feet[s].planted) and pole.length_squared() > 0.00001:
			var prev: Vector3 = _action_poles.get(s, pole)
			# A nearly extended support knee can flip its solver plane.
			# Keep the previous direction for that singular sample only.
			if prev.normalized().dot(pole.normalized()) < -0.25 and pole.length() < 0.07:
				pole = prev.normalized() * maxf(0.025, pole.length())
			else:
				pole = prev.lerp(pole, 1.0 - exp(-d * 22.0))
			_action_poles[s] = pole
		else: _action_poles.erase(s)
		hold[s] = [fo, pole, shift]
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
	var pivot_hip: Vector3 = ((_pivot_offsets.l as Vector3) + (_pivot_offsets.r as Vector3)) * 0.22
	pivot_hip.y = 0.0
	pp += pivot_hip.limit_length(0.028)
	if _action_gait != "":
		var shift: Vector3 = ((hold.l[2] as Vector3) + (hold.r[2] as Vector3)) * 0.30
		_action_hip = _action_hip.lerp(shift.limit_length(0.045), 1.0 - exp(-d * 16.0))
		pp += _action_hip
	sk.set_bone_pose_position(pb, pp)
	for i in 2:
		var s: String = "lr"[i]
		var fo: Transform3D = hold[s][0]
		var goal: Vector3 = fo.origin + Vector3(0, lift[i] * on, 0) + hold[s][2]
		# On level terrain leave the intended baked knee and twist helpers
		# intact when there is no visual contact/hip correction to solve.
		if _battle_feet.has(s):
			var current := sk.get_bone_global_pose(ix["foot_" + s])
			if goal.distance_squared_to(current.origin) < 0.000001 and current.basis.get_rotation_quaternion().angle_to(fo.basis.get_rotation_quaternion()) < 0.008: continue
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
