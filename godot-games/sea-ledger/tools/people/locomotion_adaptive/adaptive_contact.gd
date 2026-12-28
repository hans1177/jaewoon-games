extends RefCounted
## Review candidate: horizontal support-foot anchoring over existing two-joint IK.
## No clip, rig, speed, combat or ground height changes.
const PROFILE_PATH="res://data/human_contact_profile.json"
static var _profile: Dictionary={}
static var _guard: Dictionary={}
var man: Node3D
var sk: Skeleton3D
var _last:=Vector3.INF
var _state: String=""
var _anchor: Array[Vector3]=[Vector3.INF,Vector3.INF]
var _offset: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _previous_goal: Array[Vector3]=[Vector3.INF,Vector3.INF]
var _soft_release:=false
var _weight: Vector2=Vector2.ZERO
var _lock_weight: Vector2=Vector2.ZERO
var _active:=false
var _dt:=0.0
var _cap:=.075
var _rate:=.65
var review_cap:float=-1.0
var review_rate:float=-1.0
var review_pelvis_cap:float=0.0
var _pelvis_shift:float=0.0
var _last_speed:float=0.0
var _stable_time:float=0.0
func _init(m: Node3D)->void:
	man=m
	sk=m.skel
	if _profile.is_empty() and FileAccess.file_exists(PROFILE_PATH):
		var doc=JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		if doc is Dictionary and doc.get("schema","")=="sea-ledger-native-human-contact-profile-v1": _profile=doc
	if _guard.is_empty() and FileAccess.file_exists("res://data/transition_guard.json"):
		var g=JSON.parse_string(FileAccess.get_file_as_string("res://data/transition_guard.json"))
		if g is Dictionary and g.get("schema","")=="sea-ledger-native-transition-guard-v1":_guard=g
func reset()->void:
	_anchor=[Vector3.INF,Vector3.INF]
	_weight=Vector2.ZERO
	_lock_weight=Vector2.ZERO
	_active=false
func frame(d:float)->void:
	var pos:Vector3=man.global_position
	_dt=d
	var v:=Vector3.ZERO if _last==Vector3.INF else (pos-_last)/maxf(d,.0001)
	_last=pos
	var s:String=man._state
	var clip:String=man.anim.current_animation
	var fwd:Vector3=man.global_basis.z.normalized()
	var horizontal:=Vector3(v.x,0,v.z)
	var speed:=horizontal.length()
	var accel:=absf(speed-_last_speed)/maxf(d,.0001)
	_last_speed=speed
	if _state==s and accel<.25:_stable_time+=d
	else:_stable_time=0.0
	_soft_release=s in ["idle","walk","run"] and clip==s and str(man.look.arms)==""
	var eligible:bool=(s in ["walk","run"] and clip==s and str(man.look.arms)=="" and speed>.12 and horizontal.dot(fwd)>speed*.70 and speed<6.0 and d<=.05 and _stable_time>=.30)
	if not eligible:
		reset()
		_state=s
		return
	var sex:String=man.look.sex
	_cap=0.0 if sex=="f" else (.035 if s=="run" else .075)
	_rate=0.0 if sex=="f" else (.30 if s=="run" else .65)
	if review_cap>=0.0:_cap=clampf(review_cap,0,.1)
	if review_rate>=0.0:_rate=clampf(review_rate,0,1.0)
	var data:Dictionary=_profile.get("sexes",{}).get(sex,{}).get(s,{})
	if data.is_empty() or absf(float(data.get("dur",0))-man.anim.current_animation_length)>.015:
		reset()
		return
	if _state!=s: reset()
	_state=s
	var phase:=fposmod(man.anim.current_animation_position/maxf(.01,man.anim.current_animation_length),1.0)*120.0
	var k:=int(floor(phase))%120
	for i in 2:
		var a:Array=data.get("left" if i==0 else "right",{}).get("weight",[])
		if a.size()!=120:
			reset()
			return
		_weight[i]=lerpf(float(a[k]),float(a[(k+1)%120]),phase-floor(phase))
		_lock_weight[i]=_weight[i]
		if sex=="f":
			_lock_weight[i]=minf(_weight[i],minf(float(a[(k+10)%120]),float(a[(k+117)%120])))
	_active=true
func correct(i:int,goal:Vector3)->Vector3:
	if not _soft_release:
		_offset[i]=Vector3.ZERO
		_previous_goal[i]=Vector3.INF
		return goal
	if _cap==0.0:
		_offset[i]=Vector3.ZERO
		_previous_goal[i]=Vector3.INF
		return goal
	var w:Vector3=sk.global_transform*goal
	var raw_step:=Vector3.ZERO if _previous_goal[i]==Vector3.INF else w-_previous_goal[i]
	raw_step.y=0
	_previous_goal[i]=w
	var desired:=Vector3.ZERO
	if _active:
		if _lock_weight[i]>.60 and _anchor[i]==Vector3.INF:
			_anchor[i]=w+_offset[i]
		if _anchor[i]!=Vector3.INF:
			var delta:=Vector3(_anchor[i].x-w.x,0,_anchor[i].z-w.z)
			if _lock_weight[i]<.25 or delta.length()>.16:
				_anchor[i]=Vector3.INF
			else:
				desired=delta.limit_length(_cap)*_lock_weight[i]
	var step:Vector3=(desired-_offset[i]).limit_length(_rate*minf(_dt,.05))
	if _active and _weight[i]>.65 and step.length_squared()>.00000001:
		var projection:=raw_step.dot(step)
		step*=clampf(-1.8*projection/step.length_squared(),0,1)
	_offset[i]+=step
	var correction:Vector3=sk.global_transform.basis.inverse()*_offset[i]
	return goal+Vector3(correction.x,0,correction.z)
func transfer_phase(old:String,next:String,phase:float)->float:
	var data:Dictionary=_profile.get("sexes",{}).get(str(man.look.sex),{})
	var table:Array=data.get(old+"_to_"+next,[])
	if table.size()!=120 or str(man.look.arms)!="":return phase
	var gaps:Array=_guard.get("fallback",{}).get(str(man.look.sex),{}).get(old+"_to_"+next,[])
	for q in gaps:
		var distance:=absf(fposmod(phase-float(q)+.5,1.0)-.5)
		if distance<float(_guard.get("phase_radius",.045)):return phase
	return float(table[int(fposmod(phase,1.0)*120.0)%120])

func support_shift(hold:Dictionary,pb:int)->Vector3:
	# Lateral pelvis proxy toward dominant measured support; not physical mass or force.
	if not _soft_release:
		_pelvis_shift=0.0
		return Vector3.ZERO
	var target:=0.0
	if _active and review_pelvis_cap>0.0:
		var total:=_weight.x+_weight.y
		var dominance:=absf(_weight.x-_weight.y)
		if total>.65 and dominance>.4:
			var l:Vector3=(hold["l"][0] as Transform3D).origin
			var r:Vector3=(hold["r"][0] as Transform3D).origin
			var center:float=(l.x*_weight.x+r.x*_weight.y)/total
			var p:Vector3=sk.get_bone_global_pose(pb).origin
			target=clampf((center-p.x)*.16*dominance,-review_pelvis_cap,review_pelvis_cap)
	_pelvis_shift=move_toward(_pelvis_shift,target,.08*minf(_dt,.05))
	var parent:=sk.get_bone_parent(pb)
	return sk.get_bone_global_pose(parent).basis.inverse()*Vector3(_pelvis_shift,0,0)
