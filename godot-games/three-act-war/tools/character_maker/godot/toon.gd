extends RefCounted
## 바다의 장부 원본 동작을 카툰답게: 떨림 펴기 · 과장 · 힘 모으기/빠른 휘두름/여운 · 따라오는 머리 · 눌림과 늘어남 · 발은 제자리
const FPS := 60.0
static func gw(a: float, s: float) -> float: return exp(-a * a / (2.0 * s * s))
static func smooth_q(A: Array, s: float, loop: bool) -> Array:
	var n := A.size(); var r := int(ceil(s * 2.5)); var out := []
	for i in n:
		var c: Quaternion = A[i]; var v := Vector4.ZERO
		for k in range(-r, r + 1):
			var j := posmod(i + k, n - 1) if loop else clampi(i + k, 0, n - 1)
			var q: Quaternion = A[j]; var w := gw(k, s)
			if c.dot(q) < 0.0: w = -w
			v += Vector4(q.x, q.y, q.z, q.w) * w
		v = v.normalized(); out.append(Quaternion(v.x, v.y, v.z, v.w))
	return out
static func mean_q(A: Array) -> Quaternion:
	var v := Vector4.ZERO; var c: Quaternion = A[0]
	for q: Quaternion in A: v += Vector4(q.x, q.y, q.z, q.w) * (1.0 if c.dot(q) >= 0.0 else -1.0)
	v = v.normalized(); return Quaternion(v.x, v.y, v.z, v.w)
static func more(m: Quaternion, q: Quaternion, k: float) -> Quaternion:
	var d := (m.inverse() * q).normalized()
	if d.w < 0.0: d = -d
	var a := d.get_angle()
	return q if a < 0.0005 else (m * Quaternion(d.get_axis().normalized(), a * k)).normalized()
static func spring_q(A: Array, f: float, z: float, loop: bool) -> Array:   # 늦게 따라와 살짝 넘친다
	var x: Quaternion = A[0]; var v := Vector3.ZERO; var out := []; var w := TAU * f; var h := 1.0 / FPS / 4.0
	for lap in (3 if loop else 1):
		out.clear()
		for q: Quaternion in A:
			for s in 4:
				var d := (x.inverse() * q).normalized()
				if d.w < 0.0: d = -d
				var e := Vector3.ZERO if d.get_angle() < 0.0003 else d.get_axis().normalized() * d.get_angle()
				v += (e * w * w - v * 2.0 * z * w) * h
				var st := v * h
				if st.length() > 0.00001: x = (x * Quaternion(st.normalized(), st.length())).normalized()
			out.append(x)
	return out
static func bake(H, src: String, o := {}) -> Animation:
	var sk: Skeleton3D = H.skel; var ap: AnimationPlayer = H.anim; var A := ap.get_animation(src); var loop: bool = o.get("loop", false)
	var hit: bool = o.get("attack", false); var nb := sk.get_bone_count(); var L := A.length; var ns := int(round(L * 120.0)) + 1
	ap.play(src)
	# 1) 휘두르는 순간 찾기 → 시간 늘이고 줄이기
	var map: Array = []   # 새 장면 → 원본 시각
	if hit:
		var b := sk.find_bone("hand_r"); var sp := []; var prev := Vector3.ZERO
		for i in ns:
			ap.seek(L * i / (ns - 1), true); var p := sk.get_bone_global_pose(b).origin
			sp.append((p - prev).length() if i > 0 else 0.0); prev = p
		var pk := 0; var best := -1.0
		for i in range(6, ns - 6):
			var s := 0.0
			for k in range(-5, 6): s += sp[i + k]
			if s > best: best = s; pk = i
		var tp := L * pk / (ns - 1); var t := 0.0; map.append(0.0)
		while t < L:
			var sp2: float = o.get("speed", 1.0) * (1.0 - 0.52 * gw(t - (tp - 0.24), 0.10) + 0.75 * gw(t - tp, 0.07) - 0.50 * gw(t - (tp + 0.17), 0.075))
			t += maxf(0.2, sp2) / FPS; map.append(minf(t, L))
		o["peak"] = tp
	else:
		var n0 := maxi(8, int(round(L / o.get("speed", 1.0) * FPS)))
		for i in n0 + 1: map.append(L * i / n0)
	var n := map.size(); var Q := []; var PP := []; var ft := [[], []]; var legs := [["thigh_l", "calf_l", "foot_l"], ["thigh_r", "calf_r", "foot_r"]]
	for b in nb: Q.append([]); PP.append([])
	for i in n:
		ap.seek(map[i], true)
		for b in nb: Q[b].append(sk.get_bone_pose_rotation(b)); PP[b].append(sk.get_bone_pose_position(b))
		for s in 2: ft[s].append(sk.get_bone_global_pose(sk.find_bone(legs[s][2])))
	var pel := sk.find_bone("pelvis")
	# 2) 떨림 펴기 + 과장
	for b in nb:
		var nm := sk.get_bone_name(b); var finger := nm.contains("_0") and not nm.begins_with("spine") and not nm.begins_with("neck")
		if finger:
			if o.get("fingers", {}).has(b): for i in n: Q[b][i] = o.fingers[b]   # 무기를 쥔 손 그대로
			continue
		Q[b] = smooth_q(Q[b], float(o.get("smooth", 1.6)) * FPS / 30.0, loop)
		var k := 1.0
		if nm.begins_with("spine"): k = o.get("body", 1.3)
		elif nm in ["neck_01", "head"]: k = 1.15
		elif nm in ["upperarm_r", "lowerarm_r", "clavicle_r"]: k = o.get("arm", 1.25)
		elif nm in ["upperarm_l", "clavicle_l"]: k = o.get("shield", 1.0)
		if k != 1.0:
			var m := mean_q(Q[b]); for i in n: Q[b][i] = more(m, Q[b][i], k)
	for nm in [["spine_03", 5.5, 0.75], ["head", 3.6, 0.55], ["lowerarm_r", 7.0, 0.7]]:
		var b := sk.find_bone(nm[0]); Q[b] = spring_q(Q[b], nm[1], nm[2], loop)
	var pm := Vector3.ZERO
	for p in PP[pel]: pm += p
	pm /= n
	var PS := []
	for i in n:
		var v := Vector3.ZERO; var ws := 0.0
		for k in range(-8, 9):
			var j := posmod(i + k, n - 1) if loop else clampi(i + k, 0, n - 1); var w := gw(k, 3.0); v += PP[pel][j] * w; ws += w
		PS.append(v / ws)
	# 3) 다시 세우고 발은 원래 자리에 꽂는다
	var out := Animation.new(); out.length = (n - 1) / FPS; out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var base := str(ap.get_node(ap.root_node).get_path_to(sk)); var tr := []
	for b in nb:
		var t := out.add_track(Animation.TYPE_ROTATION_3D); out.track_set_path(t, base + ":" + sk.get_bone_name(b)); tr.append(t)
	var tp2 := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(tp2, base + ":pelvis")
	var ts := out.add_track(Animation.TYPE_SCALE_3D); out.track_set_path(ts, base + ":" + sk.get_bone_name(0))
	var up := (sk.get_bone_global_rest(pel).basis.inverse() * sk.get_bone_global_pose(pel).basis); var sq := 0.0; var sv := 0.0
	var world_up := sk.get_bone_global_rest(sk.get_bone_parent(pel)).basis.inverse() * Vector3.UP if sk.get_bone_parent(pel) >= 0 else Vector3.UP
	for i in n:
		for b in nb:
			sk.set_bone_pose_rotation(b, Q[b][i])
			if b != pel: sk.set_bone_pose_position(b, PP[b][i])
		var p: Vector3 = PS[i]; p += world_up * (p - pm).dot(world_up) * (o.get("bounce", 1.35) - 1.0) - world_up * o.get("low", 0.012)
		sk.set_bone_pose_position(pel, p); sk.force_update_all_bone_transforms()
		for s in 2:   # 발이 바닥에 파묻히면 들어 올린다
			var g: Transform3D = ft[s][i]; var bl := sk.find_bone(["ball_l", "ball_r"][s]); var tip := (g * sk.get_bone_pose(bl)).origin.y
			if tip < 0.006: g.origin.y += 0.006 - tip
			ik(sk, legs[s], g)
		for b in nb: out.rotation_track_insert_key(tr[b], i / FPS, sk.get_bone_pose_rotation(b))
		out.position_track_insert_key(tp2, i / FPS, p)
		# 눌림·늘어남: 몸이 오르내리는 빠르기를 따라
		var j0 := posmod(i - 1, n - 1) if loop else maxi(0, i - 1); var j1 := posmod(i + 1, n - 1) if loop else mini(n - 1, i + 1)
		var vy: float = (PS[j1] - PS[j0]).dot(world_up) * FPS * 0.5; var want := clampf(vy * o.get("squash", 0.06), -0.045, 0.055)
		if hit: want += 0.035 * gw(map[i] - o.peak, 0.06) - 0.030 * gw(map[i] - (o.peak - 0.2), 0.09) - 0.025 * gw(map[i] - (o.peak + 0.14), 0.07)
		var y := 1.0 + want; out.scale_track_insert_key(ts, i / FPS, Vector3(1.0 / sqrt(y), y, 1.0 / sqrt(y)))
	if loop:
		for b in nb: out.rotation_track_insert_key(tr[b], out.length, out.track_get_key_value(tr[b], 0))
	return out
static func ik(sk: Skeleton3D, l: Array, want: Transform3D) -> void:
	var a := sk.find_bone(l[0]); var b := sk.find_bone(l[1]); var c := sk.find_bone(l[2])
	var A := sk.get_bone_global_pose(a); var B := sk.get_bone_global_pose(b); var C := sk.get_bone_global_pose(c)
	var l1 := A.origin.distance_to(B.origin); var l2 := B.origin.distance_to(C.origin); var d := want.origin - A.origin; var dist := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9985); var dir := d.normalized()
	var pole := (B.origin - A.origin); pole = (pole - dir * pole.dot(dir)); if pole.length() < 0.004: pole = Vector3(0, 0, 1) - dir * dir.z
	pole = pole.normalized(); var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist); var kn := A.origin + dir * x + pole * sqrt(maxf(0.0, l1 * l1 - x * x)); var an := A.origin + dir * dist
	var q1 := Quaternion((B.origin - A.origin).normalized(), (kn - A.origin).normalized()); setg(sk, a, Basis(q1) * A.basis)
	B = sk.get_bone_global_pose(b); C = sk.get_bone_global_pose(c); var q2 := Quaternion((C.origin - B.origin).normalized(), (an - B.origin).normalized()); setg(sk, b, Basis(q2) * B.basis); setg(sk, c, want.basis)
static func setg(sk: Skeleton3D, b: int, g: Basis) -> void:
	var p := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis
	sk.set_bone_pose_rotation(b, (p.orthonormalized().inverse() * g.orthonormalized()).get_rotation_quaternion()); sk.force_update_all_bone_transforms()
## 무기 묶음마다 쓸 원본 동작. 설정 파일의 motion.family 로 고른다
const FAMILY := {"shield": ["idle_shield", "walk_shield", "run_shield", "block_shield", ["shield_1", "shield_2", "shield_3"]], "blade": ["idle_blade", "walk_blade", "run_blade", "parry", ["blade_1", "blade_2", "blade_3"]], "pole": ["idle_pole", "walk_pole", "run_pole", "block", ["pole_1", "pole_2", "pole_3"]], "heavy": ["idle_blade", "walk_blade", "run_blade", "block", ["heavy_1", "heavy_2", "heavy_3"]], "bow": ["idle_arch", "walk_arch", "run_arch", "block", ["aim", "fire"]]}
const BASE := {"idle": {"loop": true, "speed": 1.15, "body": 1.6, "arm": 1.3, "bounce": 2.2, "squash": 0.12}, "walk": {"loop": true, "body": 1.55, "arm": 1.3, "bounce": 1.5, "squash": 0.085}, "run": {"loop": true, "body": 1.4, "arm": 1.3, "bounce": 1.4, "squash": 0.06}, "block": {"body": 1.3, "arm": 1.2, "smooth": 1.3}, "attack": {"attack": true, "body": 1.15, "arm": 1.12, "smooth": 1.0}, "hit": {"body": 1.4, "arm": 1.3, "smooth": 1.1}, "death": {"smooth": 1.3}}
static func plan(rc: Dictionary) -> Dictionary:   # 설정 → 이름: [원본, 설정]
	var m: Dictionary = rc.get("motion", {}); var f: Array = FAMILY[m.get("family", "shield")]; var s: float = m.get("strength", 1.0); var out := {}
	var src := {"idle": f[0], "walk": f[1], "run": f[2], "block": f[3], "hit": "hit", "death": "die_back"}
	for i in f[4].size(): src["attack" + ("" if i == 0 else str(i + 1))] = f[4][i]
	src.merge(m.get("clips", {}), true)
	for k in src:
		var o: Dictionary = (BASE.get(str(k).rstrip("0123456789"), {}) as Dictionary).duplicate()
		for p in ["body", "arm", "bounce"]: if o.has(p): o[p] = 1.0 + (float(o[p]) - 1.0) * s
		if o.has("squash"): o.squash = float(o.squash) * s
		o.merge((m.get("tune", {}) as Dictionary).get(k, {}), true); out[k] = [src[k], o]
	return out
## 재기: 떨림(손 움직임의 거칠기), 디딘 발 미끄러짐, 반복 이음매
static func gauge(H, clip: String, loop: bool) -> Dictionary:
	var sk: Skeleton3D = H.skel; var ap: AnimationPlayer = H.anim; var L := ap.get_animation(clip).length; var n := int(L * 60.0); ap.play(clip); var h := []; var f := [[], []]
	for i in n + 1:
		ap.seek(L * i / n, true); h.append(sk.get_bone_global_pose(sk.find_bone("hand_r")).origin)
		for s in 2: f[s].append(sk.get_bone_global_pose(sk.find_bone(["ball_l", "ball_r"][s])).origin)
	var jerk := 0.0; var mv := 0.0
	for i in range(3, n + 1): jerk += (h[i] - h[i-1] * 3.0 + h[i-2] * 3.0 - h[i-3]).length(); mv += (h[i] - h[i-1]).length()
	return {"떨림": snappedf(jerk / maxf(mv, 0.001), 0.001), "이음매mm": snappedf((h[0] - h[n]).length() * 1000.0, 0.1) if loop else 0.0, "발높이mm": snappedf(minf(f[0].map(func(v): return v.y).min(), f[1].map(func(v): return v.y).min()) * 1000.0, 0.1)}
static func all(H, rc := {}, report := false) -> Dictionary:
	var fing := {}; var sk: Skeleton3D = H.skel; if H.has_method("grip"): H.grip()
	for b in sk.get_bone_count():
		var nm := sk.get_bone_name(b)
		if nm.contains("_0") and not nm.begins_with("spine") and not nm.begins_with("neck"): fing[b] = sk.get_bone_pose_rotation(b)
	var lib := AnimationLibrary.new(); var P := plan(rc); var rep := {}
	for k in P:
		var o: Dictionary = P[k][1]; o["fingers"] = fing; lib.add_animation(k, bake(H, P[k][0], o))
	H.anim.add_animation_library("toon", lib)
	if report:
		for k in P: var lp: bool = P[k][1].get("loop", false); rep[k] = {"원본": P[k][0], "전": gauge(H, P[k][0], lp), "후": gauge(H, "toon/" + k, lp)}; print("모션 ", k, " ", rep[k])
	return P
