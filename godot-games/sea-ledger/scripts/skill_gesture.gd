extends RefCounted
## Fictional support/command gestures only, formed from the game's actual
## authored humanoid clips. The caller retains the original logical action,
## duration, hit clocks, root motion, weapon pose data and skill effects.
const LIB := "mare_skill_gesture"
const PROFILES := {
	"heal": ["give", 0.0, 1.0],
	"armor": ["block_shield", 0.0, 1.0],
	"rally": ["victory", 0.14, 0.70],
	"luck": ["talk", 0.16, 0.86],
	"read": ["idle_fold", 0.0, 0.95],
	"boss_rally": ["talk", 0.05, 0.75],
	"boss_frenzy": ["victory", 0.16, 0.72],
}
const TRACKS := [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]
static var _shared := {}

static func _track_map(a: Animation, sk: Skeleton3D) -> Dictionary:
	var out := {}
	for i in a.get_track_count():
		var typ := a.track_get_type(i)
		var path := a.track_get_path(i)
		if not typ in TRACKS or a.track_get_key_count(i) == 0 or path.get_subname_count() != 1: continue
		var bone := sk.find_bone(str(path.get_subname(0)))
		if bone < 0: continue
		out[str(path) + "|" + str(typ)] = [i, path, typ, bone]
	return out

static func _sample(a: Animation, i: int, t: float, typ: int, fallback: Variant) -> Variant:
	if i < 0: return fallback
	match typ:
		Animation.TYPE_POSITION_3D: return a.position_track_interpolate(i, t)
		Animation.TYPE_ROTATION_3D: return a.rotation_track_interpolate(i, t)
		Animation.TYPE_SCALE_3D: return a.scale_track_interpolate(i, t)
	return fallback

static func _make(base: Animation, source: Animation, sk: Skeleton3D, profile: Array) -> Animation:
	var bm := _track_map(base, sk)
	var sm := _track_map(source, sk)
	if bm.size() < 20 or bm.size() != sm.size(): return null
	for key in bm:
		if not sm.has(key): return null
	var union := bm
	var clip := Animation.new()
	clip.length = base.length
	clip.loop_mode = Animation.LOOP_NONE
	# Native linear/quaternion interpolation between samples remains smooth
	# at display FPS; build once per actual rig/source pair, not per frame.
	var n := maxi(2, int(ceil(clip.length * 30.0)) + 1)
	for key in union:
		var info: Array = union[key]
		var typ: int = info[2]
		var rest := sk.get_bone_rest(info[3])
		var fallback: Variant = rest.origin if typ == Animation.TYPE_POSITION_3D else (rest.basis.orthonormalized().get_rotation_quaternion() if typ == Animation.TYPE_ROTATION_3D else rest.basis.get_scale())
		var bi: int = bm[key][0] if bm.has(key) else -1
		var si: int = sm[key][0] if sm.has(key) else -1
		var k := clip.add_track(typ)
		clip.track_set_path(k, info[1])
		clip.track_set_interpolation_type(k, Animation.INTERPOLATION_LINEAR)
		clip.track_set_interpolation_loop_wrap(k, false)
		for x in n:
			var u := float(x) / float(n - 1)
			var t := u * clip.length
			var weight := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.70, 1.0, u))
			var phase := lerpf(float(profile[1]), float(profile[2]), u)
			var a: Variant = _sample(base, bi, t, typ, fallback)
			var b: Variant = _sample(source, si, phase * source.length, typ, fallback)
			if typ == Animation.TYPE_ROTATION_3D:
				clip.rotation_track_insert_key(k, t, (a as Quaternion).normalized().slerp((b as Quaternion).normalized(), weight))
			elif typ == Animation.TYPE_POSITION_3D:
				clip.position_track_insert_key(k, t, (a as Vector3).lerp(b, weight))
			else:
				clip.scale_track_insert_key(k, t, (a as Vector3).lerp(b, weight))
	return clip

static func ensure(ap: AnimationPlayer, sk: Skeleton3D, id: String, base_name: String) -> String:
	if ap == null or sk == null or base_name != "taunt" or not PROFILES.has(id) or not ap.has_animation(base_name): return ""
	var profile: Array = PROFILES[id]
	var source_name: String = profile[0]
	if not ap.has_animation(source_name): return ""
	var full := LIB + "/" + id
	if ap.has_animation(full): return full
	var base := ap.get_animation(base_name)
	var source := ap.get_animation(source_name)
	var key := "%s:%s:%s:%s:%s" % [id, base.get_instance_id(), source.get_instance_id(), sk.get_bone_count(), sk.motion_scale]
	var clip: Animation = _shared.get(key)
	if clip == null:
		clip = _make(base, source, sk, profile)
		if clip == null: return ""
		if _shared.size() >= 24: _shared.erase(_shared.keys()[0])
		_shared[key] = clip
	if not ap.has_animation_library(LIB):
		if ap.add_animation_library(LIB, AnimationLibrary.new()) != OK: return ""
	var bank := ap.get_animation_library(LIB)
	if bank.add_animation(id, clip) != OK: return ""
	return full

## Existing weapon skill hit & trail samples are protected. A distinct
## theatrical recovery is appended only after both existing event windows:
## blend back through the already-authored family stance. No timing or
## root motion keys are added or moved, and no new attack event exists.
static func ensure_recovery(ap: AnimationPlayer, sk: Skeleton3D, id: String, base_name: String, gait: Dictionary) -> String:
	if ap == null or sk == null or not id in ["heavy", "sweep"] or not ap.has_animation(base_name): return ""
	var family := base_name.get_slice("_", 0)
	if not family in ["blade", "katana", "heavy", "shield", "dagger", "pole"] or not base_name.ends_with("_1" if id == "heavy" else "_3"): return ""
	var guard := family + "_guard"
	if not ap.has_animation(guard): return ""
	var base := ap.get_animation(base_name)
	var source := ap.get_animation(guard)
	var swing: Array = gait.get("swing", [])
	if swing.size() != 2: return ""
	# 0.40 is the existing mastery skill resolution clock. Existing trail
	# persistence never exceeds 0.24 s, so even its final sample is unchanged.
	var start := maxf(0.53, float(swing[1]) + 0.28)
	var end := base.length - 0.08
	if end - start < 0.20: return ""
	var local_name := "active_" + id + "_" + base_name
	var full := LIB + "/" + local_name
	if ap.has_animation(full): return full
	var key := "%s:%s:%s:%s:%s" % [local_name, base.get_instance_id(), source.get_instance_id(), start, sk.motion_scale]
	var clip: Animation = _shared.get(key)
	if clip == null:
		clip = base.duplicate(true) as Animation
		clip.loop_mode = Animation.LOOP_NONE
		var bm := _track_map(base, sk)
		var sm := _track_map(source, sk)
		var edited := 0
		for tk in bm:
			if not sm.has(tk): continue
			var x: Array = bm[tk]
			var bi: int = x[0]
			var si: int = sm[tk][0]
			var typ: int = x[2]
			var bone := str(x[1].get_subname(0))
			# No root translation change, no scaling. Only existing skeletal
			# rotation tracks can be eased toward the authored ready posture.
			if typ != Animation.TYPE_ROTATION_3D or bone == "root" or base.track_is_compressed(bi): continue
			for k in base.track_get_key_count(bi):
				var t := base.track_get_key_time(bi, k)
				if t <= start or t >= end or k < 2 or base.track_get_key_time(bi, k - 2) <= start: continue
				var u := (t - start) / (end - start)
				var phase := (0.12 + 0.22 * u) if id == "heavy" else (0.72 + 0.20 * u)
				var weight := pow(sin(PI * u), 2.0) * (0.54 if id == "heavy" else 0.43)
				var a: Quaternion = base.track_get_key_value(bi, k)
				var b := source.rotation_track_interpolate(si, phase * source.length)
				clip.track_set_key_value(bi, k, a.normalized().slerp(b.normalized(), weight))
				edited += 1
		if edited == 0: return ""
		if _shared.size() >= 24: _shared.erase(_shared.keys()[0])
		_shared[key] = clip
	if not ap.has_animation_library(LIB):
		if ap.add_animation_library(LIB, AnimationLibrary.new()) != OK: return ""
	if ap.get_animation_library(LIB).add_animation(local_name, clip) != OK: return ""
	return full
