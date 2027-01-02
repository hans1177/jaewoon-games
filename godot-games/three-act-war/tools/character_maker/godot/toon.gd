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
	KNEE = o.get("plant", false)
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
			var was := t; t += maxf(0.2, sp2) / FPS
			if was < tp + 0.02 and t >= tp + 0.02: for h in int(o.get("stop", 3)): map.append(was)   # 맞는 순간 잠깐 멈칫
			map.append(minf(t, L))
		o["peak"] = tp
	else:
		var n0 := maxi(8, int(round(L / o.get("speed", 1.0) * FPS)))
		for i in n0 + 1: map.append(L * i / n0)
	var n := map.size(); var Q := []; var PP := []; var ft := [[], []]; var legs := [["thigh_l", "calf_l", "foot_l"], ["thigh_r", "calf_r", "foot_r"]]
	for b in nb: Q.append([]); PP.append([])
	for i in n:
		ap.seek(map[i], true); load("res://taw/soldier.gd").leg(H)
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
	if loop and o.get("level", 0.35) < 1.0:   # 골반 세우기: 앞으로 지나치게 기운 골반만 줄이고 윗몸과 다리 방향은 그대로 둔다(허리가 꺾이고 엉덩이가 빠져 보이지 않게)
		var par: int = sk.get_bone_parent(pel); var Pq: Quaternion = (sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()).get_rotation_quaternion(); var Rq: Quaternion = sk.get_bone_global_rest(pel).basis.orthonormalized().get_rotation_quaternion(); var kids := []
		for kn: String in ["spine_01", "thigh_l", "thigh_r"]:
			if sk.find_bone(kn) >= 0 and sk.get_bone_parent(sk.find_bone(kn)) == pel: kids.append(sk.find_bone(kn))
		var t_sum := 0.0; var t_max := 0.0
		for i in n:
			var q0: Quaternion = Q[pel][i]; var wv: Vector3 = (Pq * q0 * Rq.inverse()) * Vector3.UP; var tilt: float = atan2(wv.z, wv.y); t_max = maxf(t_max, tilt); var lim: float = deg_to_rad(3.0)
			if tilt <= lim: continue
			var cut: float = (tilt - lim) * (1.0 - float(o.get("level", 0.35))); t_sum += cut; var q1: Quaternion = (Pq.inverse() * Quaternion(Vector3.RIGHT, -cut) * Pq * q0).normalized(); var back: Quaternion = q1.inverse() * q0; Q[pel][i] = q1
			for kb: int in kids: Q[kb][i] = (back * (Q[kb][i] as Quaternion)).normalized()
		print("골반 세움 %s: 가장 기운 각 %.0f도, 평균 %.0f도 줄임" % [src, rad_to_deg(t_max), rad_to_deg(t_sum / n)])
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
	var WG := []; var keep := {}; var need := [[], []]; var arm := [sk.find_bone("upperarm_l"), sk.find_bone("upperarm_r")]; var PG := [[], []]; var skirt: Dictionary = o.get("skirt", {})
	for nm in ['pelvis', 'spine_03', 'thigh_l', 'calf_l', 'foot_l', 'thigh_r', 'calf_r', 'foot_r', 'neck_01']: keep[nm] = sk.find_bone(nm)
	for i in n:
		for b in nb:
			sk.set_bone_pose_rotation(b, Q[b][i])
			if b != pel: sk.set_bone_pose_position(b, PP[b][i])
		var p: Vector3 = PS[i]; p += world_up * (p - pm).dot(world_up) * (o.get("bounce", 1.35) - 1.0) - world_up * o.get("low", 0.012)
		if o.get("center", 0.0) > 0.0:   # 골반을 두 발 가운데 위로: 활을 당길 때 뒤로 눕지 않게
			var pr := sk.get_bone_parent(pel); var PB: Transform3D = sk.get_bone_global_pose(pr) if pr >= 0 else Transform3D(); var ro := func(nm3: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(nm3)).origin
			var dg: Vector3 = (ft[0][i].origin + ft[1][i].origin) * 0.5 + ro.call("pelvis") - (ro.call("foot_l") + ro.call("foot_r")) * 0.5 - PB * p; dg.y = 0.0; p += PB.basis.inverse() * dg * float(o.center)
		sk.set_bone_pose_position(pel, p); sk.force_update_all_bone_transforms()
		for s in 2:   # 발이 바닥에 파묻히면 들어 올린다
			var g: Transform3D = ft[s][i]; var bl := sk.find_bone(["ball_l", "ball_r"][s]); var tip := (g * sk.get_bone_pose(bl)).origin.y
			if o.get("plant", false):   # 쏘는 동안 두 발은 바닥에 평평하게
				var fr: Transform3D = sk.get_bone_global_rest(sk.find_bone(legs[s][2])); var f0: Vector3 = fr.basis * sk.get_bone_rest(bl).origin; var f1: Vector3 = g.basis * sk.get_bone_rest(bl).origin; f0.y = 0.0; f1.y = 0.0
				g.basis = Basis(Vector3.UP, f0.signed_angle_to(f1, Vector3.UP)) * fr.basis; g.origin.y = fr.origin.y; g.origin.z = lerpf(g.origin.z, (ft[0][i].origin.z + ft[1][i].origin.z) * 0.5 + [0.19, -0.19][s], float(o.get("stance", 1.0))); tip = 1.0   # 쏘는 방향으로 두 발을 벌린다
			if tip < 0.006: g.origin.y += 0.006 - tip
			ik(sk, legs[s], g)
		if o.get("plant", false):   # 당긴 손은 턱 높이로: 화살이 활 손잡이로 곧게 지나가게
			var hg: Transform3D = sk.get_bone_global_pose(sk.find_bone("hand_r")); var gp: Vector3 = sk.get_bone_global_pose(sk.find_bone("hand_l")).origin; var dy: float = hg.origin.y - gp.y - 0.035; var wd: float = smoothstep(0.30, 0.50, hg.origin.distance_to(gp))
			if dy > 0.0 and wd > 0.0: hg.origin.y -= dy * wd; ik(sk, ["upperarm_r", "lowerarm_r", "hand_r"], hg)
		if loop:   # 고개 바로: 턱을 쳐들면 턱이 길고 튀어나와 보인다. 위로 든 각과 옆으로 기운 각만 줄인다(고개 숙임은 그대로)
			var hb := sk.find_bone("head"); var HG: Basis = sk.get_bone_global_pose(hb).basis.orthonormalized(); var D: Basis = HG * sk.get_bone_global_rest(hb).basis.orthonormalized().inverse(); var hf: Vector3 = D * Vector3(0, 0, 1); var hs: Vector3 = D * Vector3(1, 0, 0)
			var rise: float = maxf(0.0, asin(clampf(hf.y, -1.0, 1.0)) + deg_to_rad(float(o.get("chin_down", 2.0)))) * 0.85; var roll: float = asin(clampf(hs.y, -1.0, 1.0)); var ex: float = signf(roll) * maxf(0.0, absf(roll) - deg_to_rad(2.0)) * 0.75
			var flat := Vector3(hf.x, 0, hf.z).normalized(); var side := Vector3.UP.cross(flat).normalized(); setg(sk, hb, Basis(flat, -ex) * Basis(side, rise) * HG)
		var fg := {}; for nm in keep: fg[nm] = sk.get_bone_global_pose(keep[nm])
		WG.append(fg)
		if not skirt.is_empty():
			for s in 2: need[s].append(clear(sk, skirt, s, arm[s])); PG[s].append(sk.get_bone_global_pose(sk.get_bone_parent(arm[s])).basis)
		for b in nb: out.rotation_track_insert_key(tr[b], i / FPS, sk.get_bone_pose_rotation(b))
		out.position_track_insert_key(tp2, i / FPS, p)
		# 눌림·늘어남: 몸이 오르내리는 빠르기를 따라
		var j0 := posmod(i - 1, n - 1) if loop else maxi(0, i - 1); var j1 := posmod(i + 1, n - 1) if loop else mini(n - 1, i + 1)
		var vy: float = (PS[j1] - PS[j0]).dot(world_up) * FPS * 0.5; var want := clampf(vy * o.get("squash", 0.06), -0.045, 0.055)
		if hit: want += 0.035 * gw(map[i] - o.peak, 0.06) - 0.030 * gw(map[i] - (o.peak - 0.2), 0.09) - 0.025 * gw(map[i] - (o.peak + 0.14), 0.07)
		var y := 1.0 + want; out.scale_track_insert_key(ts, i / FPS, Vector3(1.0 / sqrt(y), y, 1.0 / sqrt(y)))
	if not skirt.is_empty():   # 늘어뜨린 팔이 치마를 뚫지 않게 어깨에서 조금 벌린다
		for s in 2:
			var mx: float = need[s].max()
			if OS.get_environment("DBG") != "": print("벌림 ", src, " ", s, " ", mx)
			if mx < 0.004: continue
			for i in n:
				var a := 0.0; var ws := 0.0
				for k in range(-14, 15):
					var j := posmod(i + k, n - 1) if loop else clampi(i + k, 0, n - 1); var pkv := 0.0
					for k2 in range(-4, 5): pkv = maxf(pkv, need[s][posmod(j + k2, n - 1) if loop else clampi(j + k2, 0, n - 1)])
					var w := gw(k, 6.0); a += pkv * w; ws += w
				a /= ws; var B: Basis = PG[s][i].orthonormalized(); var q: Quaternion = out.track_get_key_value(tr[arm[s]], i)
				out.track_set_key_value(tr[arm[s]], i, (Quaternion(B.inverse() * Basis(Vector3(0, 0, 1), a * (1.0 if s == 0 else -1.0)) * B) * q).normalized())
	if sk.find_bone("bow_str") >= 0: bow(H, sk, out, base, n, hit, Q, PP, pel)
	var ch: Dictionary = o.get("chains", {})
	for k in ch:
		var rot := cloth(sk, k, ch[k], WG, loop, o.get("wind", 0.0))
		for j in rot.size():
			var b := sk.find_bone("%s_%d" % [k, j + 1])
			for i in n: out.track_set_key_value(tr[b], i, rot[j][i])
	if loop:
		for b in nb: out.rotation_track_insert_key(tr[b], out.length, out.track_get_key_value(tr[b], 0))
	return out
## 시위와 화살: 오른손이 시위에 닿은 순간부터 손을 따라 당겨지고, 놓으면 튕겨 돌아온다. 화살은 그동안만 보인다
static func bow(H, sk: Skeleton3D, out: Animation, base: String, n: int, shoot: bool, Q: Array, PP: Array, pel: int) -> void:
	const SC := 1.34   # 손을 키운 배율
	var bs := sk.find_bone("bow_str"); var ba := sk.find_bone("bow_arrow"); var g: Transform3D = H.get_meta("bow")[0]; var S0: Vector3 = sk.get_bone_rest(bs).origin; var hl := sk.find_bone("hand_l"); var hr := sk.find_bone("hand_r"); var L := []
	for i in n:
		for b in sk.get_bone_count():
			var tk := out.find_track(NodePath(base + ":" + sk.get_bone_name(b)), Animation.TYPE_ROTATION_3D)
			if tk >= 0 and b != bs and b != ba: sk.set_bone_pose_rotation(b, out.track_get_key_value(tk, i))
		sk.set_bone_pose_position(pel, out.track_get_key_value(out.find_track(NodePath(base + ":pelvis"), Animation.TYPE_POSITION_3D), i)); sk.force_update_all_bone_transforms()
		var A: Transform3D = sk.get_bone_global_pose(hl).orthonormalized(); var h: Vector3 = sk.get_bone_global_pose(hr).origin; var f: Vector3 = (sk.get_bone_global_pose(sk.find_bone("index_02_r")).origin + sk.get_bone_global_pose(sk.find_bone("middle_02_r")).origin) * 0.5
		L.append((A.affine_inverse() * (h + (f - h) * SC)) / SC)
	var ax: Vector3 = (g.basis * Vector3(1, 0, 0)).normalized(); var far := 0; var mx := 0.0; var i0 := n; var i1 := -1
	if shoot:
		for i in n:
			var x: float = (L[i] - S0).dot(ax)
			if x > mx: mx = x; far = i
		i0 = far
		while i0 > 0 and (L[i0] - S0).dot(ax) > 0.01 and ((L[i0] - S0) - ax * (L[i0] - S0).dot(ax)).length() < 0.16: i0 -= 1
		i1 = far
		while i1 < n - 1 and (L[i1] - S0).dot(ax) > mx * 0.90: i1 += 1
		print("시위 당김: %.0fmm, 장면 %d~%d / %d" % [mx * SC * 1000.0, i0, i1, n])
	var tp := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(tp, base + ":bow_str"); var ta := out.add_track(Animation.TYPE_POSITION_3D); out.track_set_path(ta, base + ":bow_arrow"); var ts := out.add_track(Animation.TYPE_SCALE_3D); out.track_set_path(ts, base + ":bow_arrow"); var tr := out.find_track(NodePath(base + ":bow_arrow"), Animation.TYPE_ROTATION_3D)
	for i in n:
		var p := S0; var on := i >= i0 and i <= i1
		if on: p = S0.lerp(L[i], clampf((i - i0) / 4.0, 0.0, 1.0))
		elif shoot and i > i1 and i < i1 + 14: var t := float(i - i1); p = S0 + (L[i1] - S0) * cos(t * 1.9) * exp(-t * 0.55) * 0.5
		var to: Vector3 = g * Vector3(0, 0.045, 0); var d := (to - p).normalized(); var x0 := (g.basis * Vector3(-1, 0, 0)).normalized(); var R := Basis(Quaternion(x0, d)) * g.basis.orthonormalized()
		out.position_track_insert_key(tp, i / FPS, p); out.position_track_insert_key(ta, i / FPS, p); out.scale_track_insert_key(ts, i / FPS, Vector3.ONE if on else Vector3.ONE * 0.001); out.track_set_key_value(tr, i, R.get_rotation_quaternion())
static func clear(sk: Skeleton3D, S: Dictionary, s: int, ab: int) -> float:   # 손이 치마 속에 있으면 꺼내는 데 필요한 벌림 각도
	var g := 1.0 if s == 0 else -1.0; var sf: String = ["_l", "_r"][s]; var pel := sk.find_bone("pelvis"); var d := sk.get_bone_global_pose(pel).origin - sk.get_bone_global_rest(pel).origin; var sh := sk.get_bone_global_pose(ab).origin; var mx := 0.0
	for nm in ["hand", "middle_01", "middle_03", "thumb_02", "index_02"]:
		var b := sk.find_bone(nm + sf)
		if b < 0: continue
		var p := sk.get_bone_global_pose(b).origin; var l := p - d; var k := int(round((l.y - float(S.y0)) / float(S.dy)))
		if k < 0 or k >= S.w.size(): continue
		var w: Array = S.w[k]; if float(w[0]) < 0.05: continue
		var zc := (float(w[1]) + float(w[2])) * 0.5; var zr := (float(w[2]) - float(w[1])) * 0.5 + 0.03; var r := (l.z - zc) / zr
		if absf(r) >= 1.0: continue
		var want := float(w[0]) * pow(1.0 - r * r, 0.35) + 0.052; var x := l.x * g
		if x < want: mx = maxf(mx, (want - x) / maxf(sh.y - p.y, 0.25))
	return minf(mx, 0.55)
## 천: 뼈 사슬을 무게·바람·다리 부딪힘으로 흔든다. 반복 동작은 세 바퀴 돌려 이음매를 없앤다
static func cloth(sk: Skeleton3D, k: String, c: Dictionary, WG: Array, loop: bool, wind: float) -> Array:
	var R0 := sk.get_bone_global_rest(sk.find_bone(c.root)); var rp := []; for p in c.pts + [c.end]: rp.append(Vector3(p[0], p[1], p[2]))
	var m := rp.size(); var D := []; var ln := []; for j in m - 1: D.append(rp[j + 1] - rp[j]); ln.append((rp[j + 1] - rp[j]).length())
	var P := []; var PP := []; var out := []; for j in m - 1: out.append([])
	var n := WG.size(); var h := 1.0 / FPS / 2.0; var back: bool = rp[0].z < 0.0; var stiff: Array = [0.16, 0.07, 0.035] if k != "cape" else [0.10, 0.035, 0.015]
	for lap in (4 if loop else 2):   # 한 번짜리는 첫 장면에서 먼저 가라앉힌다
		for o in out: o.clear()
		for i0 in (n if loop or lap == 1 else 40):
			var i: int = i0 if loop or lap == 1 else 0; var G: Transform3D = WG[i][c.root]; var B := G.basis.orthonormalized() * R0.basis.orthonormalized().inverse(); var at: Vector3 = G * (R0.affine_inverse() * rp[0])
			if P.is_empty(): for j in m: P.append(at + B * (rp[j] - rp[0])); PP.append(P[j])
			for s in 2:
				P[0] = at; PP[0] = at
				for j in range(1, m):
					var v: Vector3 = (P[j] - PP[j]) * 0.965; PP[j] = P[j]; P[j] += v + (Vector3(0, -6.5, 0) + Vector3(0, 0.25 * wind, -wind) * (1.0 + 0.35 * sin(i * TAU * 3.0 / n + j))) * h * h
					P[j] = (P[j] as Vector3).lerp(P[j - 1] + B * D[j - 1], stiff[j - 1])
				for it in 2:
					for j in range(1, m):
						for q in [["thigh_l", "calf_l", 0.115], ["thigh_r", "calf_r", 0.115], ["calf_l", "foot_l", 0.10], ["calf_r", "foot_r", 0.10], ["pelvis", "spine_03", 0.150]]:
							var a: Vector3 = WG[i][q[0]].origin; var e: Vector3 = WG[i][q[1]].origin; var u := clampf((P[j] - a).dot(e - a) / (e - a).length_squared(), 0.0, 1.0); var d: Vector3 = P[j] - (a + (e - a) * u); d.y *= 0.3
							var w := Vector3(0, 0, -1.0 if back else 1.0); d = d + w * 0.02
							if d.length() < q[2]: P[j] += (d.normalized() * 0.5 + w * 0.5).normalized() * (q[2] - d.length())
						if P[j].y < 0.04: P[j].y = 0.04
						P[j] = P[j - 1] + (P[j] - P[j - 1]).normalized() * ln[j - 1]
			var pg := G.basis.orthonormalized(); var g := Basis()
			for j in m - 1:
				g = Basis(Quaternion((B * D[j]).normalized(), (P[j + 1] - P[j]).normalized())) * B; out[j].append((pg.inverse() * g).get_rotation_quaternion()); pg = g
	for j in out.size(): out[j] = smooth_q(out[j], 2.0, loop)
	return out
static var KNEE := false   # 두 발을 딛고 서 있을 때만: 달릴 때 뒷다리는 발끝이 아래를 보므로 이 규칙을 쓰면 꺾인다
static func ik(sk: Skeleton3D, l: Array, want: Transform3D) -> void:
	var a := sk.find_bone(l[0]); var b := sk.find_bone(l[1]); var c := sk.find_bone(l[2])
	var A := sk.get_bone_global_pose(a); var B := sk.get_bone_global_pose(b); var C := sk.get_bone_global_pose(c)
	var l1 := A.origin.distance_to(B.origin); var l2 := B.origin.distance_to(C.origin); var d := want.origin - A.origin; var dist := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9985); var dir := d.normalized()
	var pole := (B.origin - A.origin); pole = (pole - dir * pole.dot(dir)); if pole.length() < 0.004: pole = Vector3(0, 0, 1) - dir * dir.z
	var bl := sk.find_bone("ball" + str(l[2]).right(2)) if str(l[0]).begins_with("thigh") else -1; var toe: Vector3 = (want * sk.get_bone_rest(bl).origin) - want.origin if bl >= 0 else Vector3(0, 0, 1)   # 무릎은 늘 발끝 쪽으로 굽는다(뒤로 꺾이지 않게)
	toe.y = 0.0; toe = toe - dir * toe.dot(dir)
	if KNEE and bl >= 0 and toe.length() > 0.01:
		toe = toe.normalized(); pole = pole.normalized(); var lead: float = pole.dot(toe)
		if lead < 0.35: pole = (pole + toe * (0.35 - lead) * 2.2); pole = pole - dir * pole.dot(dir)
	pole = pole.normalized(); var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist); var kn := A.origin + dir * x + pole * sqrt(maxf(0.0, l1 * l1 - x * x)); var an := A.origin + dir * dist
	var q1 := Quaternion((B.origin - A.origin).normalized(), (kn - A.origin).normalized()); setg(sk, a, Basis(q1) * A.basis)
	B = sk.get_bone_global_pose(b); C = sk.get_bone_global_pose(c); var q2 := Quaternion((C.origin - B.origin).normalized(), (an - B.origin).normalized()); setg(sk, b, Basis(q2) * B.basis); setg(sk, c, want.basis)
static func setg(sk: Skeleton3D, b: int, g: Basis) -> void:
	var p := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis
	sk.set_bone_pose_rotation(b, (p.orthonormalized().inverse() * g.orthonormalized()).get_rotation_quaternion()); sk.force_update_all_bone_transforms()
## 무기 묶음마다 쓸 원본 동작. 설정 파일의 motion.family 로 고른다
const FAMILY := {"shield": ["idle_shield", "walk_shield", "run_shield", "block_shield", ["shield_1", "shield_2", "shield_3"]], "blade": ["idle_blade", "walk_blade", "run_blade", "parry", ["blade_1", "blade_2", "blade_3"]], "pole": ["idle_pole", "walk_pole", "run_pole", "block", ["pole_1", "pole_2", "pole_3"]], "heavy": ["idle_blade", "walk_blade", "run_blade", "block", ["heavy_1", "heavy_2", "heavy_3"]], "bow": ["idle_arch", "walk_arch", "run_arch", "block", ["aim"]]}
const BASE := {"idle": {"loop": true, "speed": 1.15, "body": 1.6, "arm": 1.3, "bounce": 2.2, "squash": 0.12}, "walk": {"wind": 2.6, "loop": true, "body": 1.55, "arm": 1.3, "bounce": 1.5, "squash": 0.085}, "run": {"wind": 7.5, "loop": true, "body": 1.4, "arm": 1.3, "bounce": 1.4, "squash": 0.06}, "block": {"body": 1.3, "arm": 1.2, "smooth": 1.3}, "attack": {"attack": true, "body": 1.15, "arm": 1.12, "smooth": 1.0}, "hit": {"body": 1.4, "arm": 1.3, "smooth": 1.1}, "death": {"smooth": 1.3}}
static func plan(rc: Dictionary) -> Dictionary:   # 설정 → 이름: [원본, 설정]
	var m: Dictionary = rc.get("motion", {}); var f: Array = FAMILY[m.get("family", "shield")]; var s: float = m.get("strength", 1.0); var out := {}
	var src := {"idle": f[0], "walk": f[1], "run": f[2], "block": f[3], "hit": "hit", "death": "die_back"}
	for i in f[4].size(): src["attack" + ("" if i == 0 else str(i + 1))] = f[4][i]
	src.merge(m.get("clips", {}), true)
	for k in src:
		var o: Dictionary = (BASE.get(str(k).rstrip("0123456789"), {}) as Dictionary).duplicate()
		for p in ["body", "arm", "bounce"]: if o.has(p): o[p] = 1.0 + (float(o[p]) - 1.0) * s
		if o.has("squash"): o.squash = float(o.squash) * s
		if m.get("family", "") == "bow" and o.has("attack"): o.merge({"center": 0.9, "plant": true, "low": 0.022, "body": 1.0, "arm": 1.0, "stop": 0}, true)
		o.merge((m.get("tune", {}) as Dictionary).get(k, {}), true); out[k] = [src[k], o]
	return out
## 재기: 떨림(손 움직임의 거칠기), 디딘 발 미끄러짐, 반복 이음매
static func gauge(H, clip: String, loop: bool) -> Dictionary:
	var sk: Skeleton3D = H.skel; var ap: AnimationPlayer = H.anim; var L := ap.get_animation(clip).length; var n := int(L * 60.0); ap.play(clip); var h := []; var f := [[], []]
	for i in n + 1:
		ap.seek(L * i / n, true); if not clip.begins_with("toon"): load("res://taw/soldier.gd").leg(H)
		h.append(sk.get_bone_global_pose(sk.find_bone("hand_r")).origin)
		for s in 2: f[s].append(sk.get_bone_global_pose(sk.find_bone(["ball_l", "ball_r"][s])).origin)
	var jerk := 0.0; var mv := 0.0
	for i in range(3, n + 1): jerk += (h[i] - h[i-1] * 3.0 + h[i-2] * 3.0 - h[i-3]).length(); mv += (h[i] - h[i-1]).length()
	return {"떨림": snappedf(jerk / maxf(mv, 0.001), 0.001), "이음매mm": snappedf((h[0] - h[n]).length() * 1000.0, 0.1) if loop else 0.0, "발높이mm": snappedf(minf(f[0].map(func(v): return v.y).min(), f[1].map(func(v): return v.y).min()) * 1000.0, 0.1)}
static func all(H, rc := {}, report := false) -> Dictionary:
	var fing := {}; var sk: Skeleton3D = H.skel; if H.has_method("grip"): H.grip()
	load("res://taw/soldier.gd").hold(H)
	for b in sk.get_bone_count():
		var nm := sk.get_bone_name(b)
		if nm.contains("_0") and not nm.begins_with("spine") and not nm.begins_with("neck"): fing[b] = sk.get_bone_pose_rotation(b)
	var lib := AnimationLibrary.new(); var P := plan(rc); var rep := {}; var chains: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(load("res://taw/soldier.gd").DIR + "chains.json"))
	for k in P:
		var o: Dictionary = P[k][1]; o["fingers"] = fing; o["chains"] = chains; if JSON.parse_string(FileAccess.get_file_as_string(load("res://taw/soldier.gd").DIR + "info.json")).has("skirt") and not str(k).begins_with("death"): o["skirt"] = JSON.parse_string(FileAccess.get_file_as_string(load("res://taw/soldier.gd").DIR + "info.json")).skirt
		lib.add_animation(k, bake(H, P[k][0], o))
	H.anim.add_animation_library("toon", lib)
	if report:
		for k in P: var lp: bool = P[k][1].get("loop", false); rep[k] = {"원본": P[k][0], "전": gauge(H, P[k][0], lp), "후": gauge(H, "toon/" + k, lp)}; print("모션 ", k, " ", rep[k])
	return P
