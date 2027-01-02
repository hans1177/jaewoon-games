extends RefCounted
## Fishing-only circular game control. All values are display-only samples
## of the same existing haul/flight state; it never changes fishing rules.
const START := PI * 0.75
const SWEEP := PI * 1.5
const TOLERANCE := 0.17

static func state(phase: String, progress: float, tension: float, zone: float, flying: float, has_school: bool, time: float, reduced: bool) -> Dictionary:
	var mode := "haul" if phase == "haul" and has_school else ("empty" if phase == "haul" else phase)
	var p := clampf(progress, 0.0, 1.0)
	var open := 1.0
	match mode:
		"aim": open = 1.0 if reduced else 0.97 + 0.03 * sin(time * 3.0)
		"fly": open = smoothstep(0.05, 0.85, clampf(flying, 0.0, 1.0))
		"haul", "empty": open = lerpf(1.0, 0.24, clampf(p * 2.4 + 0.2, 0.0, 1.0))
	var value := clampf(tension, 0.0, 1.0)
	var center := clampf(zone, 0.0, 1.0)
	return {"mode": mode, "progress": p, "open": open, "value": value, "zone_low": maxf(0.0, center - TOLERANCE), "zone_high": minf(1.0, center + TOLERANCE), "valid": mode == "haul" and absf(tension - zone) < TOLERANCE, "low": tension < zone}

static func angle(value: float) -> float: return START + SWEEP * clampf(value, 0.0, 1.0)

static func paint(on: CanvasItem, c: Vector2, r: float, d: Dictionary) -> void:
	var rim := Color("d4b274")
	var deep := Color("11232d")
	var gold := Color("f2d29a")
	var green := Color("9be38c")
	var mode := str(d.mode)
	var stroke := maxf(1.3, r * 0.035)
	on.draw_circle(c, r + stroke, Color(0.035, 0.045, 0.055, 0.88))
	on.draw_circle(c, r, deep)
	on.draw_circle(c, r * 0.77, Color("1a3440"))
	on.draw_arc(c, r - stroke * 0.5, 0.0, TAU, 40, rim, stroke, true)
	on.draw_arc(c, r * 0.78, 0.0, TAU, 32, Color("6a847e"), stroke * 0.55, true)
	# Woven silhouette opens with the actual flight and contracts with actual
	# haul progress. The decorative spokes don't represent physics or equipment.
	var net_r := r * 0.59 * lerpf(0.30, 1.0, clampf(float(d.open), 0.0, 1.0))
	var thread := gold.lerp(Color("b9d0c9"), 0.40 if mode in ["haul", "empty"] else 0.10)
	for ring in range(1, 4):
		var rad := net_r * float(ring) / 3.0
		var pts := PackedVector2Array()
		for i in 13: pts.append(c + Vector2.from_angle(TAU * float(i) / 12.0 + PI * 0.08 * (ring % 2)) * rad)
		on.draw_polyline(pts, Color(thread, 0.58 if ring < 3 else 0.95), stroke * (0.60 if ring < 3 else 1.0), true)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var at := c + Vector2.from_angle(a) * net_r
		on.draw_line(c, at, Color(thread, 0.63), stroke * 0.58, true)
		on.draw_circle(at, maxf(1.0, stroke * 0.65), rim)
	on.draw_circle(c, maxf(1.7, stroke), gold)
	if mode != "haul": return
	# Green band and current needle share the exact original [zone±0.17] rule.
	# A green needle means acceptable tension, never a successful catch.
	var ar := r * 0.88
	var w := maxf(3.6, r * 0.10)
	on.draw_arc(c, ar, START, START + SWEEP, 40, Color("784f3b"), w, true)
	on.draw_arc(c, ar, angle(float(d.zone_low)), angle(float(d.zone_high)), 19, green, w, true)
	for v in [0.0, 1.0]:
		var side := Vector2.from_angle(angle(v))
		on.draw_line(c + side * r * 0.79, c + side * r * 0.96, gold, stroke, true)
	var mark := Vector2.from_angle(angle(float(d.value)))
	var mc := green if bool(d.valid) else (Color("f4d278") if bool(d.low) else Color("f19a89"))
	on.draw_circle(c + mark * ar, maxf(3.8, w * 0.90), Color("101b22"))
	on.draw_circle(c + mark * ar, maxf(2.8, w * 0.62), mc)
	on.draw_line(c + mark * r * 0.69, c + mark * r * 0.80, mc, stroke, true)
