extends RefCounted
## Drive only the visual locomotion of existing humanoid rigs from the
## displacement actually performed by the caller. Navigation, collision,
## AI, action timing, animation library and movement speed are untouched.
const Human = preload("res://scripts/human.gd")
const MOVING := ["walk", "run", "sprint", "carry_walk"]

static func actual_speed(moved: Vector3, d: float, requested: float) -> float:
	if d <= 0.0 or not moved.is_finite() or not is_finite(requested): return 0.0
	var dist := Vector2(moved.x, moved.z).length()
	# Teleports/collision recovery are not steps: use the existing request
	# only for a displacement beyond the ordinary frame-motion envelope.
	if dist > maxf(0.65, maxf(requested, 0.0) * d * 3.0): return maxf(requested, 0.0)
	return dist / d

static func travel(man: Node3D, moved: Vector3, d: float, requested: float, battle := false) -> void:
	# Animals and their independent gait engines never enter this policy.
	if not (man is Human):
		man.move(requested)
		return
	var real := actual_speed(moved, d, requested)
	var moving: bool = man._state in MOVING
	if real < (0.075 if moving else 0.14):
		if battle: man.guard()
		else: man.move(0.0)
		return
	# Keep the original Human.move phase continuity. An already moving
	# resident can finish a very slow step without toggling idle every frame.
	var choose := maxf(0.12, real)
	if not man.combat_motion and man.gait.has("walk") and man.gait.has("run"):
		var edge := (float(man.gait.walk.speed) + float(man.gait.run.speed)) * 0.5
		var band := minf(0.16, edge * 0.07)
		if man._state == "walk" and choose >= edge and choose < edge + band: choose = edge - 0.01
		elif man._state == "run" and choose < edge and choose > edge - band: choose = edge + 0.01
	man.move(choose)
	var st: String = man._state
	if not st in MOVING or man.anim == null or not man.gait.has(st): return
	var nominal := float(man.gait[st].speed) * absf(man.scale.x)
	if nominal <= 0.01: return
	# Existing maximum stays unchanged. Relax its 0.5 minimum only for an
	# actual slow displacement so feet do not run while the body crawls.
	man.anim.speed_scale = clampf(real / nominal, 0.08, 1.8)
