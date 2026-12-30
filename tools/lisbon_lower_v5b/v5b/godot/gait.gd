extends RefCounted
class_name LisbonPrivateGownWalk
## Original private procedural gait for the exact 65-joint female modular rig.
## Flat-ground +Z gait, in-place root, actor speed contract. No toe roll/cloth
## simulation or gameplay integration; this is not a production animation.
const PERIOD := 1.2
const SPEED := 0.60
const STANCE := 0.62
const LIFT := 0.095
const SAMPLE_COUNT := 72
# Measured directly from the exact Godot 4.3 imported female torso GLB.
# Original source SHA256 892ecb4092f55ffa32f14a894ee296be5d2766ecc1947b084a9c1b7dab4ec777.
# Float-normalized diagnostic derivative SHA256 ea89a59a425c0916438181f0739bf77546aa1d461ba4b2a8685e11418c9931a6.
# 65 ordered names, parent IDs, 12 local rest matrix components (basis columns
# then origin), rounded to 7 decimals. Tolerance accommodates float precision,
# not edits to anatomy. Source license/intake/hash must still be verified by caller.
const REST_EPSILON := 0.00002
const FEMALE_REST_SIGNATURE := [
	["root", -1, [1.0000000, 0.0, 0.0, 0.0, 0.0, -1.0000000, 0.0, 1.0000000, 0.0, 0.0, 0.0, 0.0]],
	["pelvis", 0, [1.0000000, 0.0, 0.0, 0.0, -0.2417923, 0.9703281, 0.0, -0.9703281, -0.2417923, 0.0, 0.0457000, 0.9318000]],
	["spine_01", 1, [1.0000000, -0.0000128, -0.0000992, 0.0, 0.9918255, -0.1276016, 0.0001000, 0.1276016, 0.9918255, 0.0, 0.1265551, 0.0]],
	["spine_02", 2, [1.0000000, 0.0, 0.0001000, 0.0000111, 0.9937887, -0.1112839, -0.0000994, 0.1112839, 0.9937887, 0.0, 0.1103449, 0.0]],
	["spine_03", 3, [1.0000000, 0.0, 0.0, 0.0, 0.9795989, -0.2009623, 0.0, 0.2009623, 0.9795989, 0.0, 0.1264015, 0.0]],
	["neck_01", 4, [1.0000000, 0.0, 0.0, 0.0, 0.8092389, 0.5874798, 0.0, -0.5874798, 0.8092389, 0.0, 0.1981559, 0.0]],
	["Head", 5, [1.0000000, 0.0, 0.0, 0.0, 0.9162165, -0.4006835, 0.0, 0.4006835, 0.9162165, 0.0, 0.0711912, 0.0]],
	["clavicle_l", 4, [0.4884557, -0.1713233, 0.8556047, 0.8725884, 0.0950956, -0.4791099, 0.0007184, 0.9806147, 0.1959447, 0.0293000, 0.1337032, 0.0448194]],
	["upperarm_l", 7, [0.0001675, 0.0007329, -0.9999996, 0.4720322, 0.8815810, 0.0007252, 0.8815812, -0.4720321, -0.0001984, -0.0016046, 0.1410660, -0.0122859]],
	["lowerarm_l", 8, [1.0000000, 0.0000002, -0.0001642, 0.0000076, 0.9988669, 0.0475908, 0.0001640, -0.0475908, 0.9988669, 0.0, 0.2403421, 0.0]],
	["hand_l", 9, [1.0000000, 0.0, 0.0000045, 0.0000002, 0.9989986, -0.0447409, -0.0000045, 0.0447409, 0.9989986, 0.0, 0.2493040, 0.0]],
	["index_01_l", 10, [-0.0000081, -0.0093597, -0.9999563, 0.0, 0.9999562, -0.0093597, 1.0000000, -0.0000001, -0.0000081, 0.0042000, 0.0882365, 0.0362050]],
	["index_02_l", 11, [0.9999908, -0.0042805, -0.0000003, 0.0042805, 0.9999908, 0.0, 0.0000003, 0.0, 1.0000000, 0.0, 0.0317101, 0.0]],
	["index_03_l", 12, [0.9999999, -0.0002666, 0.0, 0.0002666, 0.9999999, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0271118, 0.0]],
	["index_04_leaf_l", 13, [-1.0000000, 0.0, -0.0000073, 0.0, 1.0000000, 0.0, 0.0000073, 0.0, -1.0000000, 0.0, 0.0235105, 0.0]],
	["middle_01_l", 10, [-0.0000081, -0.0225692, -0.9997453, 0.0, 0.9997453, -0.0225692, 1.0000000, -0.0000002, -0.0000081, 0.0018999, 0.0863416, 0.0106717]],
	["middle_02_l", 15, [0.9999701, 0.0077353, -0.0000003, -0.0077353, 0.9999701, -0.0000001, 0.0000003, 0.0000001, 1.0000000, 0.0, 0.0364270, 0.0000001]],
	["middle_03_l", 16, [0.9999792, -0.0064379, 0.0, 0.0064379, 0.9999792, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0293138, 0.0]],
	["middle_04_leaf_l", 17, [-1.0000000, 0.0, -0.0000073, 0.0, 1.0000000, 0.0, 0.0000073, 0.0, -1.0000000, 0.0, 0.0296205, 0.0000001]],
	["pinky_01_l", 10, [-0.0000082, -0.0295476, -0.9995634, 0.0, 0.9995634, -0.0295476, 1.0000000, -0.0000002, -0.0000082, 0.0038000, 0.0699484, -0.0339941]],
	["pinky_02_l", 19, [0.9999941, -0.0034100, -0.0000003, 0.0034100, 0.9999941, 0.0, 0.0000003, 0.0, 1.0000000, 0.0, 0.0308319, -0.0000001]],
	["pinky_03_l", 20, [0.9999832, 0.0057977, 0.0, -0.0057977, 0.9999832, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0266317, -0.0000001]],
	["pinky_04_leaf_l", 21, [-1.0000000, 0.0, -0.0000073, 0.0, 1.0000000, 0.0, 0.0000073, 0.0, -1.0000000, 0.0, 0.0209193, -0.0000002]],
	["ring_01_l", 10, [-0.0000081, 0.0073000, -0.9999732, 0.0, 0.9999734, 0.0073000, 1.0000000, 0.0000001, -0.0000081, 0.0022000, 0.0804296, -0.0138253]],
	["ring_02_l", 23, [0.9999878, 0.0049482, -0.0000003, -0.0049482, 0.9999878, 0.0, 0.0000003, 0.0, 1.0000000, 0.0, 0.0350012, -0.0000002]],
	["ring_03_l", 24, [0.9999757, -0.0069769, 0.0, 0.0069769, 0.9999757, 0.0000001, 0.0, -0.0000001, 1.0000000, 0.0, 0.0276002, -0.0000001]],
	["ring_04_leaf_l", 25, [-1.0000000, 0.0000001, -0.0000073, 0.0000001, 1.0000000, 0.0, 0.0000073, 0.0, -1.0000000, 0.0, 0.0283016, 0.0]],
	["thumb_01_l", 10, [-0.8569970, 0.5149686, 0.0190667, 0.4829562, 0.7897167, 0.3782867, 0.1797484, 0.3333989, -0.9254920, 0.0100000, -0.0028758, 0.0299581]],
	["thumb_02_l", 27, [0.9999995, -0.0008962, -0.0003860, 0.0008977, 0.9999923, 0.0038255, 0.0003826, -0.0038258, 0.9999926, 0.0000001, 0.0358211, 0.0]],
	["thumb_03_l", 28, [0.9999999, 0.0005081, -0.0001169, -0.0005084, 0.9999966, -0.0025633, 0.0001156, 0.0025634, 0.9999967, 0.0000002, 0.0356203, 0.0]],
	["thumb_04_leaf_l", 29, [0.5287908, 0.0000003, -0.8487521, -0.0000004, 1.0000000, 0.0000002, 0.8487521, 0.0000002, 0.5287908, -0.0000001, 0.0312726, 0.0]],
	["clavicle_r", 4, [0.4884557, 0.1713233, -0.8556047, -0.8725884, 0.0950956, -0.4791099, -0.0007184, 0.9806147, 0.1959447, -0.0293000, 0.1337032, 0.0448194]],
	["upperarm_r", 31, [0.0001675, -0.0007329, 0.9999996, -0.4720322, 0.8815810, 0.0007252, -0.8815812, -0.4720321, -0.0001984, 0.0016046, 0.1410660, -0.0122859]],
	["lowerarm_r", 32, [1.0000000, -0.0000002, 0.0001642, -0.0000076, 0.9988669, 0.0475908, -0.0001640, -0.0475908, 0.9988669, 0.0, 0.2403421, 0.0]],
	["hand_r", 33, [1.0000000, 0.0, -0.0000045, -0.0000002, 0.9989986, -0.0447409, 0.0000045, 0.0447409, 0.9989986, 0.0, 0.2493040, 0.0]],
	["index_01_r", 34, [-0.0000081, 0.0093597, 0.9999563, 0.0, 0.9999562, -0.0093597, -1.0000000, -0.0000001, -0.0000081, -0.0042000, 0.0882365, 0.0362050]],
	["index_02_r", 35, [0.9999908, 0.0042805, 0.0000003, -0.0042805, 0.9999908, 0.0, -0.0000003, 0.0, 1.0000000, 0.0, 0.0317101, 0.0]],
	["index_03_r", 36, [0.9999999, 0.0002666, 0.0, -0.0002666, 0.9999999, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0271118, 0.0]],
	["index_04_leaf_r", 37, [-1.0000000, 0.0, 0.0000073, 0.0, 1.0000000, 0.0, -0.0000073, 0.0, -1.0000000, 0.0, 0.0235105, 0.0]],
	["middle_01_r", 34, [-0.0000081, 0.0225692, 0.9997453, 0.0, 0.9997453, -0.0225692, -1.0000000, -0.0000002, -0.0000081, -0.0018999, 0.0863416, 0.0106717]],
	["middle_02_r", 39, [0.9999701, -0.0077353, 0.0000003, 0.0077353, 0.9999701, -0.0000001, -0.0000003, 0.0000001, 1.0000000, 0.0, 0.0364270, 0.0000001]],
	["middle_03_r", 40, [0.9999792, 0.0064379, 0.0, -0.0064379, 0.9999792, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0293138, 0.0]],
	["middle_04_leaf_r", 41, [-1.0000000, 0.0, 0.0000073, 0.0, 1.0000000, 0.0, -0.0000073, 0.0, -1.0000000, 0.0, 0.0296205, 0.0000001]],
	["pinky_01_r", 34, [-0.0000082, 0.0295476, 0.9995634, 0.0, 0.9995634, -0.0295476, -1.0000000, -0.0000002, -0.0000082, -0.0038000, 0.0699484, -0.0339941]],
	["pinky_02_r", 43, [0.9999941, 0.0034100, 0.0000003, -0.0034100, 0.9999941, 0.0, -0.0000003, 0.0, 1.0000000, 0.0, 0.0308319, -0.0000001]],
	["pinky_03_r", 44, [0.9999832, -0.0057977, 0.0, 0.0057977, 0.9999832, 0.0, 0.0, 0.0, 1.0000000, 0.0, 0.0266317, -0.0000001]],
	["pinky_04_leaf_r", 45, [-1.0000000, 0.0, 0.0000073, 0.0, 1.0000000, 0.0, -0.0000073, 0.0, -1.0000000, 0.0, 0.0209193, -0.0000002]],
	["ring_01_r", 34, [-0.0000081, -0.0073000, 0.9999732, 0.0, 0.9999734, 0.0073000, -1.0000000, 0.0000001, -0.0000081, -0.0022000, 0.0804296, -0.0138253]],
	["ring_02_r", 47, [0.9999878, -0.0049482, 0.0000003, 0.0049482, 0.9999878, 0.0, -0.0000003, 0.0, 1.0000000, 0.0, 0.0350012, -0.0000002]],
	["ring_03_r", 48, [0.9999757, 0.0069769, 0.0, -0.0069769, 0.9999757, 0.0000001, 0.0, -0.0000001, 1.0000000, 0.0, 0.0276002, -0.0000001]],
	["ring_04_leaf_r", 49, [-1.0000000, -0.0000001, 0.0000073, -0.0000001, 1.0000000, 0.0, -0.0000073, 0.0, -1.0000000, 0.0, 0.0283016, 0.0]],
	["thumb_01_r", 34, [-0.8569970, -0.5149686, -0.0190667, -0.4829562, 0.7897167, 0.3782867, -0.1797484, 0.3333989, -0.9254920, -0.0100000, -0.0028758, 0.0299581]],
	["thumb_02_r", 51, [0.9999995, 0.0008962, 0.0003861, -0.0008977, 0.9999923, 0.0038255, -0.0003827, -0.0038258, 0.9999926, -0.0000001, 0.0358211, 0.0]],
	["thumb_03_r", 52, [0.9999999, -0.0005081, 0.0001168, 0.0005084, 0.9999966, -0.0025633, -0.0001155, 0.0025634, 0.9999967, -0.0000001, 0.0356204, 0.0]],
	["thumb_04_leaf_r", 53, [0.5287908, -0.0000003, 0.8487521, 0.0000004, 1.0000000, 0.0000001, -0.8487521, 0.0000002, 0.5287908, 0.0000001, 0.0312727, 0.0]],
	["thigh_l", 1, [1.0000000, 0.0, 0.0, 0.0, -0.9577259, 0.2876831, 0.0, -0.2876831, -0.9577259, 0.1114000, 0.0104601, -0.0088930]],
	["calf_l", 55, [1.0000000, 0.0, 0.0, 0.0, 0.9898546, 0.1420841, 0.0, -0.1420841, 0.9898546, 0.0, 0.4098642, 0.0]],
	["foot_l", 56, [1.0000000, 0.0, 0.0, 0.0, 0.2851321, -0.9584883, 0.0, 0.9584883, 0.2851321, 0.0, 0.4661003, 0.0]],
	["ball_l", 57, [-1.0000005, -0.0001294, -0.0003202, 0.0, 0.9271299, -0.3747403, 0.0003454, -0.3747403, -0.9271301, 0.0, 0.1491698, 0.0]],
	["ball_leaf_l", 58, [0.9999999, 0.0, -0.0003454, 0.0, 1.0000000, 0.0, 0.0003454, 0.0, 0.9999999, 0.0, 0.0680999, 0.0]],
	["thigh_r", 1, [1.0000000, 0.0, 0.0, 0.0, -0.9577259, 0.2876831, 0.0, -0.2876831, -0.9577259, -0.1114000, 0.0104601, -0.0088930]],
	["calf_r", 60, [1.0000000, 0.0, 0.0, 0.0, 0.9898546, 0.1420841, 0.0, -0.1420841, 0.9898546, 0.0, 0.4098642, 0.0]],
	["foot_r", 61, [1.0000000, 0.0, 0.0, 0.0, 0.2851321, -0.9584883, 0.0, 0.9584883, 0.2851321, 0.0, 0.4661003, 0.0]],
	["ball_r", 62, [-1.0000005, -0.0001294, -0.0003202, 0.0, 0.9271299, -0.3747403, 0.0003454, -0.3747403, -0.9271301, 0.0, 0.1491698, 0.0]],
	["ball_leaf_r", 63, [0.9999999, 0.0, -0.0003454, 0.0, 1.0000000, 0.0, 0.0003454, 0.0, 0.9999999, 0.0, 0.0680999, 0.0]],
]

var rest: Dictionary = {}
var stride_gain:float=1.0
var turn_angle:float=0.0

static func matches_source_rest(sk: Skeleton3D) -> bool:
	if not is_instance_valid(sk) or sk.get_bone_count() != FEMALE_REST_SIGNATURE.size():
		return false
	for i in FEMALE_REST_SIGNATURE.size():
		var row: Array = FEMALE_REST_SIGNATURE[i]
		if String(sk.get_bone_name(i)) != row[0] or sk.get_bone_parent(i) != row[1]:
			return false
		var t:=sk.get_bone_rest(i)
		if not t.is_finite():
			return false
		var actual: Array = [t.basis.x.x,t.basis.x.y,t.basis.x.z,
			t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,
			t.origin.x,t.origin.y,t.origin.z]
		for j in 12:
			if absf(float(actual[j])-float(row[2][j]))>REST_EPSILON:
				return false
	return true

func configure(sk: Skeleton3D) -> bool:
	rest.clear()
	if not matches_source_rest(sk):
		return false
	for name in ["root","pelvis","spine_01","spine_02","spine_03","neck_01","Head",
		"thigh_l","calf_l","foot_l","ball_l","thigh_r","calf_r","foot_r","ball_r",
		"upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r"]:
		var bone:=sk.find_bone(name)
		if bone < 0:
			return false
		var g:=sk.get_bone_global_rest(bone)
		if not g.is_finite():
			return false
		rest[name]=g
	# Verify the actual known geometry rather than applying arbitrary axes.
	return (float(rest.root.origin.length()) < .001
		and rest.ball_l.origin.z > rest.foot_l.origin.z
		and rest.ball_r.origin.z > rest.foot_r.origin.z
		and rest.thigh_l.origin.x > 0.0 and rest.thigh_r.origin.x < 0.0
		and rest.thigh_l.origin.y > rest.calf_l.origin.y
		and rest.calf_l.origin.y > rest.foot_l.origin.y
		and rest.thigh_r.origin.y > rest.calf_r.origin.y
		and rest.calf_r.origin.y > rest.foot_r.origin.y)

func _global_basis(sk:Skeleton3D,i:int,basis:Basis)->void:
	var p:=sk.get_bone_parent(i)
	var rel:=basis if p<0 else sk.get_bone_global_pose(p).basis.inverse()*basis
	sk.set_bone_pose_rotation(i,rel.orthonormalized().get_rotation_quaternion())
	sk.force_update_all_bone_transforms()

func _global_origin(sk:Skeleton3D,i:int,origin:Vector3)->void:
	var p:=sk.get_bone_parent(i)
	var o:=origin if p<0 else sk.get_bone_global_pose(p).affine_inverse()*origin
	sk.set_bone_pose_position(i,o)
	sk.force_update_all_bone_transforms()

func _aim(sk:Skeleton3D,idx:int,child:int,direction:Vector3)->void:
	var pose:=sk.get_bone_global_pose(idx)
	var orig:Vector3=sk.get_bone_global_pose(child).origin-pose.origin
	var delta:=Quaternion(orig.normalized(),direction.normalized())
	_global_basis(sk,idx,Basis(delta)*pose.basis)

func _ankle(name:String, phase:float)->Vector3:
	var base:Vector3=rest["foot_"+name].origin
	var p:=fposmod(phase+(0.5 if name=="r" else 0.0),1.0)
	var travel:=SPEED*PERIOD*STANCE
	if p<=STANCE:
		base.z+=travel*.5-SPEED*PERIOD*p
	else:
		var t:float=(p-STANCE)/(1.0-STANCE)
		var t2:=t*t;var t3:=t2*t
		# Hermite interpolation preserves horizontal velocity at both contact
		# boundaries. Vertical sin² lift is zero with zero velocity at each end.
		var slope:float=-SPEED*PERIOD*(1.0-STANCE)
		base.z+=(2*t3-3*t2+1)*(-travel*.5)+(t3-2*t2+t)*slope 			+(-2*t3+3*t2)*(travel*.5)+(t3-t2)*slope
		base.y+=LIFT*pow(sin(PI*t),2.0)
	var rest_ankle:Vector3=rest["foot_"+name].origin
	base=rest_ankle.lerp(base,stride_gain)
	return Basis(Vector3.UP,turn_angle)*base

func _leg(sk:Skeleton3D, side:String, phase:float)->bool:
	var thigh:=sk.find_bone("thigh_"+side)
	var calf:=sk.find_bone("calf_"+side)
	var foot:=sk.find_bone("foot_"+side)
	var hip:=sk.get_bone_global_pose(thigh).origin
	var target:=_ankle(side,phase)
	var l1:float=rest["thigh_"+side].origin.distance_to(rest["calf_"+side].origin)
	var l2:float=rest["calf_"+side].origin.distance_to(rest["foot_"+side].origin)
	var axis:=target-hip
	var d:=axis.length()
	if d<absf(l1-l2)+.0001 or d>l1+l2-.0001:
		print("REACH ",side," phase=",phase," d=",d," max=",l1+l2," hip=",hip," ankle=",target)
		return false
	axis/=d
	var pole:=Vector3(0,0,1)-axis*axis.dot(Vector3(0,0,1))
	if pole.length()<.001:return false
	pole=pole.normalized()
	var along:float=(l1*l1-l2*l2+d*d)/(2*d)
	var bend:=sqrt(maxf(0.0,l1*l1-along*along))
	var knee:=hip+axis*along+pole*bend
	_aim(sk,thigh,calf,knee-hip)
	var k:=sk.get_bone_global_pose(calf).origin
	_aim(sk,calf,foot,target-k)
	_global_basis(sk,foot,rest["foot_"+side].basis)
	return sk.get_bone_global_pose(foot).origin.distance_to(target)<.001

func _arm(sk:Skeleton3D, side:String, angle:float)->void:
	var upper:=sk.find_bone("upperarm_"+side)
	var lower:=sk.find_bone("lowerarm_"+side)
	var hand:=sk.find_bone("hand_"+side)
	var sign_x:=1.0 if side=="l" else -1.0
	_aim(sk,upper,lower,Vector3(.39*sign_x,-cos(angle),sin(angle)))
	var bent:float=angle+.24
	_aim(sk,lower,hand,Vector3(.32*sign_x,-cos(bent),sin(bent)))

func pose(sk:Skeleton3D, phase:float)->bool:
	phase=fposmod(phase,1.0)
	for i in sk.get_bone_count():
		sk.reset_bone_pose(i)
	sk.force_update_all_bone_transforms()
	var swing:=sin(TAU*phase)*stride_gain
	var pelvis:=sk.find_bone("pelvis")
	var pelvic:Vector3=rest.pelvis.origin+Vector3(.018*swing,-.050-.036*stride_gain-.018*cos(2*TAU*phase)*stride_gain,0.0)
	_global_origin(sk,pelvis,pelvic)
	_global_basis(sk,pelvis,Basis(Vector3.UP,.041*swing)*Basis(Vector3.FORWARD,.024*swing)*rest.pelvis.basis)
	if not _leg(sk,"l",phase) or not _leg(sk,"r",phase):
		return false
	var chest:=sk.find_bone("spine_03")
	_global_basis(sk,chest,Basis(Vector3.UP,-.055*swing)*Basis(Vector3.RIGHT,.035)*rest.spine_03.basis)
	var shoulder_swing:=.30*cos(TAU*phase)*stride_gain
	_arm(sk,"l",-shoulder_swing)
	_arm(sk,"r",shoulder_swing)
	_global_basis(sk,sk.find_bone("Head"),rest.Head.basis)
	return true

func create_animation(sk:Skeleton3D, skeleton_path:String)->Animation:
	if not configure(sk):return null
	var clip:=Animation.new()
	clip.length=PERIOD
	clip.loop_mode=Animation.LOOP_LINEAR
	var bones:=["pelvis","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r",
		"spine_03","upperarm_l","lowerarm_l","upperarm_r","lowerarm_r","Head"]
	var pos_track:=clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(pos_track,NodePath(skeleton_path+":pelvis"))
	var tracks:Dictionary={}
	for name:String in bones:
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath(skeleton_path+":"+name))
		tracks[name]=track
	for frame in SAMPLE_COUNT+1:
		var phase:float=float(frame)/SAMPLE_COUNT
		if not pose(sk,phase):
			print("WALK_REACH_FAIL frame=",frame)
			for i in sk.get_bone_count():sk.reset_bone_pose(i)
			return null
		var t:float=phase*PERIOD
		clip.position_track_insert_key(pos_track,t,sk.get_bone_pose_position(sk.find_bone("pelvis")))
		for name:String in bones:
			clip.rotation_track_insert_key(tracks[name],t,sk.get_bone_pose_rotation(sk.find_bone(name)))
	for i in sk.get_bone_count():sk.reset_bone_pose(i)
	sk.force_update_all_bone_transforms()
	return clip
