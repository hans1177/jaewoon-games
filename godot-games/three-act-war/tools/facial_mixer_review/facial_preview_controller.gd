extends RefCounted
## Review-only facial mixer; writes only the six already-authored morph weights.
## Capped shield geometry already contains each expression amplitude cap.
## [0,1] weights address that geometry directly; do not multiply those caps again.
const PROFILE := {
	"neutral_cc0": ["blink_left", "blink_right", "brow_down_left", "brow_down_right", "smile_corner_pull", "mouth_open"],
	"shield_capped": ["review_eye_left_closure", "review_eye_right_closure", "review_eyebrows_left_down", "review_eyebrows_right_down", "review_mouth_corner_puller", "review_mouth_open"]
}
const MOODS := {"idle":Vector2(0.06,0.0),"happy":Vector2(0.75,0.0),"alert":Vector2(0.0,0.65),"neutral":Vector2.ZERO}
const MOOD_TIME := 0.24
const JAW_TIME := 0.16
# Irregular deterministic blinks: fixed intervals, not a metronome. No randomness
# or frame counting; absolute seconds produce the same result at 30/60 Hz.
const BLINK_STARTS := [0.85,3.03,6.42,8.19,11.91,14.60]
const BLINK_PERIOD := 16.0
var _mesh: MeshInstance3D
var _indices: Array[int] = []
var _time := 0.0
var _active := false
var _mood_name := "neutral"
var _mood_from := Vector2.ZERO
var _mood_to := Vector2.ZERO
var _mood_start := 0.0
var _jaw_from := 0.0
var _jaw_to := 0.0
var _jaw_start := 0.0

func bind(mesh: MeshInstance3D, profile: String) -> bool:
	if mesh == null or not PROFILE.has(profile) or mesh.mesh == null:
		return false
	if mesh.get_blend_shape_count()!=6:
		return false
	var indices: Array[int] = []
	for name in PROFILE[profile]:
		var index := mesh.find_blend_shape_by_name(StringName(name))
		if index<0 or indices.has(index):
			return false
		indices.append(index)
	_mesh = mesh
	_indices = indices
	reset()
	return true

static func _ease(u: float) -> float:
	var x := clampf(u,0.0,1.0)
	return x*x*(3.0-2.0*x)

func _mood_at() -> Vector2:
	return _mood_from.lerp(_mood_to,_ease((_time-_mood_start)/MOOD_TIME))

func _jaw_at() -> float:
	return lerpf(_jaw_from,_jaw_to,_ease((_time-_jaw_start)/JAW_TIME))

func set_mood(name: String) -> bool:
	if not is_instance_valid(_mesh) or not MOODS.has(name):
		return false
	_active=true
	if _mood_name!=name:
		_mood_from=_mood_at()
		_mood_to=MOODS[name]
		_mood_start=_time
		_mood_name=name
	return true

## Explicit user/caller input only. No autonomously invented speech or lip sync.
func set_jaw(value: float) -> bool:
	if not is_instance_valid(_mesh) or not is_finite(value):
		return false
	var q:=clampf(value,0.0,1.0)
	if q!=_jaw_to:
		_jaw_from=_jaw_at()
		_jaw_to=q
		_jaw_start=_time
	return true

func _blink(offset: float) -> float:
	if not _active:
		return 0.0
	var at:=fposmod(_time-offset,BLINK_PERIOD)
	for start in BLINK_STARTS:
		var d:=at-float(start)
		if d>=0.0 and d<=0.27:
			if d<=0.10:
				return _ease(d/0.10)
			if d<=0.12:
				return 1.0
			return 1.0-_ease((d-0.12)/0.15)
	return 0.0

func tick(dt: float) -> bool:
	if not is_instance_valid(_mesh) or not is_finite(dt) or dt<0.0:
		return false
	_time+=dt
	var mood:=_mood_at()
	var jaw:=_jaw_at()
	var l:=_blink(0.0)
	var r:=_blink(0.006)
	# Conservative overlap budget of mouth channels; jaw input has priority.
	# This is a mixer constraint, not a second geometry amplitude cap.
	var smile:=minf(mood.x,1.0-jaw)
	# Brow and blink can coexist, but avoid aggressive combined eye-area weights.
	var values: Array[float]=[l,r,minf(mood.y,1.0-0.35*l),minf(mood.y,1.0-0.35*r),smile,jaw]
	for i in _indices.size():
		_mesh.set_blend_shape_value(_indices[i],clampf(values[i],0.0,1.0))
	return true

func weights() -> Array[float]:
	var values: Array[float]=[]
	if is_instance_valid(_mesh):
		for i in _indices:
			values.append(_mesh.get_blend_shape_value(i))
	return values

## Explicit stop/reset neutral. Does not touch an AnimationPlayer or skeleton.
func reset() -> void:
	_time=0.0
	_active=false
	_mood_name="neutral"
	_mood_from=Vector2.ZERO
	_mood_to=Vector2.ZERO
	_mood_start=0.0
	_jaw_from=0.0
	_jaw_to=0.0
	_jaw_start=0.0
	if is_instance_valid(_mesh):
		for i in _indices:
			_mesh.set_blend_shape_value(i,0.0)
