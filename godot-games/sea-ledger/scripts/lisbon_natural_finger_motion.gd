extends "res://scripts/lisbon_finger_pose_prototype.gd"
## Private source-specific optional motions on the exact verified original 65-bone rig.
## Controlled local finger rotations only; call after body animation in a reviewed integration.
## No object interaction or gameplay claim. No mesh changes.
const WALK_PERIOD := 1.2
const WALK_JOINT_WEIGHTS := [1.0,0.65,0.40]
const WALK_DIGIT_AMPLITUDE := [1.15,1.35,1.55,1.65,0.65]
const DIGIT_PHASE := [0.0,0.20,0.36,0.52,-0.21]
## The partial grip closes the fingers softly, with the little/ring fingers following first,
## thumb last. Hold and release are eased. No full fist or physical contact simulation.
const CLOSE_START := [0.04,0.025,0.01,0.0,0.07] # seconds
const CLOSE_DURATION := [0.38,0.39,0.40,0.41,0.37]
const RELEASE_START := [0.72,0.73,0.745,0.76,0.68]
const RELEASE_DURATION := [0.41,0.40,0.39,0.39,0.44]
const GESTURE_DURATION := 1.2
var _sides:Dictionary={}
func configure(sk:Skeleton3D)->bool:
 _sides.clear()
 if not super.configure(sk):return false
 for bn:int in _rot:
  _sides[bn]=1 if sk.get_bone_name(bn).ends_with("_r") else 0
 return _sides.size()==30
static func _smooth(t:float)->float:
 var x:=clampf(t,0.0,1.0)
 return x*x*(3.0-2.0*x)
func _active(value:float,activation:float)->bool:
 return is_instance_valid(_sk) and _sides.size()==30 and is_finite(value) and is_finite(activation) and activation>=0.0 and activation<=1.0
func walk_pose(phase:float,activation:float=1.0)->bool:
 if not _active(phase,activation):return false
 var angle:=TAU*fposmod(phase,1.0)
 for bn:int in _rot:
  var d:int=_digit[bn];var k:int=_joint[bn]
  var a:float=angle+float(_sides[bn])*PI+float(DIGIT_PHASE[d])
  # Small, alternating hand articulation; no conspicuous rhythmic clenching.
  var degrees:float=RELAX[d][k]+sin(a)*WALK_DIGIT_AMPLITUDE[d]*WALK_JOINT_WEIGHTS[k]
  _sk.set_bone_pose_rotation(bn,_rot[bn]*Quaternion(_axis[bn],deg_to_rad(degrees*activation)))
 _sk.force_update_all_bone_transforms()
 return true
func gesture_pose(time_seconds:float,activation:float=1.0)->bool:
 if not _active(time_seconds,activation) or time_seconds<0.0 or time_seconds>GESTURE_DURATION:return false
 for bn:int in _rot:
  var d:int=_digit[bn];var k:int=_joint[bn]
  var close_ease:=_smooth((time_seconds-CLOSE_START[d])/CLOSE_DURATION[d])
  var release_ease:=_smooth((time_seconds-RELEASE_START[d])/RELEASE_DURATION[d])
  var amount:=close_ease*(1.0-release_ease)
  var degrees:=lerpf(RELAX[d][k],GRIP[d][k],amount)*activation
  _sk.set_bone_pose_rotation(bn,_rot[bn]*Quaternion(_axis[bn],deg_to_rad(degrees)))
 _sk.force_update_all_bone_transforms()
 return true
