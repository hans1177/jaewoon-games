extends RefCounted
class_name MaleHeadPoseTransfer
## Exact-source rigid rest-relative transfer for the Quaternius CC0 modular male
## peasant torso and separate male head. Only the 5 actually weighted head
## joints and their 4 other ancestors are driven; other 56 joints remain untouched.
## Never changes Skin, inverse binds, mesh, hierarchy, rest or visibility.
## Source provenance must be independently verified by caller. Matching the
## measured import signature is not cryptographic authentication of arbitrary GLBs.
## Original sources: male_peasant_body.glb SHA256
## 7214f8092a91f77ca0fe52d85859cfe4ff74caad926c808b840775a66b2dd332
## head_m.glb SHA256
## 55d1e522a69a2adf04252229f6a285c61c15b38ab323f764f3675fea3c430231
## The private float-normalized test derivatives retain source skin/rest/nodes.
## CC0 credits: https://quaternius.com/packs/modularcharacteroutfitsfantasy.html
## and https://quaternius.com/packs/universalbasecharacters.html .
## Does NOT establish rendered face, face/hair fit, collision, garment or game approval.
const EPS := 0.00002
const RIGID_EPS := 0.0002
const DRIVEN := [0, 1, 2, 3, 4, 5, 6, 7, 31]
const WEIGHTED := [&"spine_03", &"neck_01", &"Head", &"clavicle_l", &"clavicle_r"]
var _driver: Skeleton3D
var _head: Skeleton3D
var _head_root: Node
var _mesh_nodes: Array[MeshInstance3D] = []
var _mesh_refs: Array[Mesh] = []
var _skins: Array[Skin] = []
var _mesh_frames: Array[Transform3D] = []

static func _live(n: Variant) -> bool:
	return is_instance_valid(n) and n is Node and n.is_inside_tree() and not n.is_queued_for_deletion()

static func _near(a: Transform3D,b: Transform3D, eps: float = EPS) -> bool:
	return a.is_finite() and b.is_finite() and a.origin.distance_to(b.origin)<=eps and a.basis.x.distance_to(b.basis.x)<=eps and a.basis.y.distance_to(b.basis.y)<=eps and a.basis.z.distance_to(b.basis.z)<=eps

static func _rigid(t: Transform3D) -> bool:
	return t.is_finite() and absf(t.basis.determinant()-1.0)<=RIGID_EPS and t.basis.x.distance_to(t.basis.orthonormalized().x)<=RIGID_EPS and t.basis.y.distance_to(t.basis.orthonormalized().y)<=RIGID_EPS and t.basis.z.distance_to(t.basis.orthonormalized().z)<=RIGID_EPS

static func _mat(v: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(v[0],v[1],v[2]),Vector3(v[3],v[4],v[5]),Vector3(v[6],v[7],v[8])),Vector3(v[9],v[10],v[11]))

static func _bone_ok(sk: Skeleton3D, i: int, row: Array) -> bool:
	return sk.get_bone_name(i)==row[0] and sk.get_bone_parent(i)==row[1] and _near(sk.get_bone_rest(i),_mat(row[2]))

static func _bind_name(s: Skin, sk: Skeleton3D, i: int) -> StringName:
	var b := s.get_bind_bone(i)
	if b<0:
		b=sk.find_bone(s.get_bind_name(i))
	if b<0 or b>=sk.get_bone_count():
		return &""
	return sk.get_bone_name(b)

static func _binds_ok(s: Skin, sk: Skeleton3D, rows: Array) -> bool:
	if s==null or s.get_bind_count()!=65:
		return false
	for row: Array in rows:
		if _bind_name(s,sk,row[0])!=row[1] or not _near(s.get_bind_pose(row[0]),_mat(row[2])):
			return false
	return true

func clear() -> void:
	_driver=null
	_head=null
	_head_root=null
	_mesh_nodes.clear()
	_mesh_refs.clear()
	_skins.clear()
	_mesh_frames.clear()

## Pass the actual head scene root; every mesh (including eyes & eyebrows)
## must have the measured source signature and observed skin-weight support.
## Configure once after source load. Never configure arbitrary character rigs.
func configure(driver: Skeleton3D,head: Skeleton3D,head_root: Node) -> Dictionary:
	clear()
	if not _live(driver) or not _live(head) or not _live(head_root) or driver==head or (head_root!=head and not head_root.is_ancestor_of(head)):
		return {"ok":false,"reason":"invalid_source"}
	if driver.get_bone_count()!=65 or head.get_bone_count()!=65 or not _near(driver.global_transform,head.global_transform):
		return {"ok":false,"reason":"rig_or_frame_mismatch"}
	for i in 65:
		if not _bone_ok(driver,i,BODY_SIGNATURE[i]) or not _bone_ok(head,i,HEAD_SIGNATURE[i]):
			return {"ok":false,"reason":"rest_signature_mismatch","bone":i}
	var nodes:=head_root.find_children("*","MeshInstance3D",true,false)
	if nodes.size()!=MESH_SIGNATURE.size():
		return {"ok":false,"reason":"mesh_count"}
	var discovered: Dictionary={}
	for node in nodes:
		var m:=node as MeshInstance3D
		if not _live(m) or m.mesh==null or m.get_node_or_null(m.skeleton)!=head or discovered.has(m.name):
			return {"ok":false,"reason":"mesh_binding"}
		discovered[m.name]=m
	var found_union: Dictionary={}
	for spec: Array in MESH_SIGNATURE:
		var m:MeshInstance3D=discovered.get(spec[0])
		if m==null or m.mesh.get_surface_count()!=1 or m.mesh.surface_get_array_len(0)!=spec[1] or not _binds_ok(m.skin,head,spec[2]) or not _near(m.global_transform,head.global_transform):
			clear()
			return {"ok":false,"reason":"mesh_signature"}
		var arr:Array=m.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var bones:PackedInt32Array=arr[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or bones.size()!=weights.size() or bones.size()%verts.size()!=0 or not bones.size()/verts.size() in [4,8]:
			clear()
			return {"ok":false,"reason":"skin_arrays"}
		var used: Dictionary={}
		var ninf:=bones.size()/verts.size()
		for vi in verts.size():
			var sum:=0.0
			for k in ninf:
				var i:=vi*ninf+k
				var w:=weights[i]
				if not is_finite(w) or w<0:
					clear()
					return {"ok":false,"reason":"skin_weights"}
				if w==0.0:continue
				var bi:=bones[i]
				if bi<0 or bi>=m.skin.get_bind_count():
					clear()
					return {"ok":false,"reason":"skin_index"}
				var name:=_bind_name(m.skin,head,bi)
				if not name in WEIGHTED:
					clear()
					return {"ok":false,"reason":"unexpected_weighted_bone"}
				used[name]=true
				found_union[name]=true
				sum+=w
			if absf(sum-1.0)>.001:
				clear()
				return {"ok":false,"reason":"non_unit_weight_sum"}
		if (spec[0]!="SuperHero_Male" and (used.size()!=1 or not used.has(&"Head"))) or (spec[0]=="SuperHero_Male" and used.size()!=5):
			clear()
			return {"ok":false,"reason":"unexpected_weight_support"}
		_mesh_nodes.append(m)
		_mesh_refs.append(m.mesh)
		_skins.append(m.skin)
		_mesh_frames.append(head.global_transform.affine_inverse()*m.global_transform)
	if found_union.size()!=WEIGHTED.size():
		clear()
		return {"ok":false,"reason":"weight_union"}
	_driver=driver
	_head=head
	_head_root=head_root
	return {"ok":true,"driven":DRIVEN.size(),"weighted":WEIGHTED.size()}

## Call after authoritative animation update and before rendering; the head
## must have no independent animation writer. Compute pose deformation
## D = driver_pose_global * inverse(driver_rest_global) and apply D to the
## head's OWN global rest (never copy rest or bind). Convert to local pose
## through the planned parent transform. Validate all writes atomically.
func sync_pose() -> bool:
	if not _live(_driver) or not _live(_head) or not _live(_head_root) or not _near(_driver.global_transform,_head.global_transform) or _driver.get_bone_count()!=65 or _head.get_bone_count()!=65 or _head_root.find_children("*","MeshInstance3D",true,false).size()!=MESH_SIGNATURE.size():
		return false
	for k in _mesh_nodes.size():
		var m:=_mesh_nodes[k]
		if not _live(m) or m.mesh!=_mesh_refs[k] or m.skin!=_skins[k] or m.get_node_or_null(m.skeleton)!=_head or not _near(_head.global_transform.affine_inverse()*m.global_transform,_mesh_frames[k]) or not _binds_ok(m.skin,_head,MESH_SIGNATURE[k][2]):
			return false
	# Godot skeleton global pose uses local-to-skeleton space.
	var targets: Dictionary={}
	var locals: Dictionary={}
	for i: int in DRIVEN:
		if not _bone_ok(_driver,i,BODY_SIGNATURE[i]) or not _bone_ok(_head,i,HEAD_SIGNATURE[i]):
			return false
		var drest:=_driver.get_bone_global_rest(i)
		var hrest:=_head.get_bone_global_rest(i)
		var dpose:=_driver.get_bone_global_pose(i)
		if not _rigid(drest) or not _rigid(hrest) or not _rigid(dpose):
			return false
		var goal:=dpose*drest.affine_inverse()*hrest
		var p:=_head.get_bone_parent(i)
		if p>=0 and not targets.has(p):
			return false
		var local:Transform3D=goal if p<0 else targets[p].affine_inverse()*goal
		if not _rigid(local):
			return false
		targets[i]=goal
		locals[i]=local
	for i: int in DRIVEN:
		var local:Transform3D=locals[i]
		_head.set_bone_pose_position(i,local.origin)
		_head.set_bone_pose_rotation(i,local.basis.orthonormalized().get_rotation_quaternion())
		_head.set_bone_pose_scale(i,Vector3.ONE)
	_head.force_update_all_bone_transforms()
	return true

const BODY_SIGNATURE := [
	["root",-1,[1,0,0,0,0,-1,0,1,0,0,0,0]],
	["pelvis",0,[1,0,0,0,-0.2818279,0.9594648,0,-0.9594648,-0.2818279,0,0.043,0.9491]],
	["spine_01",1,[1,0,0,0,0.9831249,-0.1829357,0,0.1829357,0.9831249,0,0.1280922,0]],
	["spine_02",2,[1,0,0,0,0.996866,-0.0791086,0,0.0791086,0.996866,0,0.1063497,0]],
	["spine_03",3,[1,0,0,0,0.9691542,-0.2464553,0,0.2464553,0.9691542,0,0.1331337,0]],
	["neck_01",4,[1,0,0,0,0.8676354,0.4972009,0,-0.4972009,0.8676354,0,0.2150931,0]],
	["Head",5,[1,0,0,0,0.965115,-0.2618264,0,0.2618264,0.965115,0,0.0828523,0]],
	["clavicle_l",4,[0.4803768,-0.1969446,0.8546642,0.877062,0.1072072,-0.4682616,0.0005954,0.9745355,0.2242324,0.0314,0.1737176,0.0673285]],
	["upperarm_l",7,[7.06e-05,0.000643,-0.9999998,0.4536125,0.8911988,0.0006051,0.891199,-0.4536125,-0.0002286,-0.0096411,0.1883048,-0.039672]],
	["lowerarm_l",8,[1,1e-07,-8.5e-05,5.1e-06,0.9980857,0.0618468,8.49e-05,-0.0618468,0.9980857,0,0.2511149,0]],
	["hand_l",9,[1,0,2.3e-06,1e-07,0.9995002,-0.0316112,-2.3e-06,0.0316112,0.9995002,1e-07,0.2404201,0]],
	["index_01_l",10,[7.1e-06,-0.0275969,-0.9996191,0,0.9996191,-0.0275969,1,2e-07,7.1e-06,0.0094,0.1150001,0.0325]],
	["index_02_l",11,[0.9999993,-0.0010659,1e-07,0.0010659,0.9999993,0,-1e-07,0,1,0,0.0326124,1e-07]],
	["index_03_l",12,[0.9999999,-0.0003714,0,0.0003714,0.9999999,0,0,0,1,0,0.0279115,2e-07]],
	["index_04_leaf_l",13,[-1,0,7.3e-06,0,1,0,-7.3e-06,0,-1,0,0.0241101,2e-07]],
	["middle_01_l",10,[7.2e-06,-0.0373074,-0.9993039,0,0.9993038,-0.0373074,1,3e-07,7.2e-06,0.007,0.1126,0.007]],
	["middle_02_l",15,[0.9999916,0.0041054,1e-07,-0.0041054,0.9999916,0,-1e-07,0,1,0,0.0375262,2e-07]],
	["middle_03_l",16,[0.9999959,-0.0028395,0,0.0028395,0.9999959,0,0,0,1,0,0.0301167,1e-07]],
	["middle_04_leaf_l",17,[-1,0,7.3e-06,0,1,0,-7.3e-06,0,-1,0,0.0305198,0]],
	["pinky_01_l",10,[7.3e-06,-0.0442606,-0.99902,0,0.99902,-0.0442606,1,3e-07,7.3e-06,0.0090001,0.0951001,-0.0425]],
	["pinky_02_l",19,[0.9999951,-0.0031348,1e-07,0.0031348,0.9999951,0,-1e-07,0,1,0,0.031631,1e-07]],
	["pinky_03_l",20,[0.9999996,0.0009318,0,-0.0009318,0.9999996,0,0,0,1,0,0.0274308,0]],
	["pinky_04_leaf_l",21,[-1,0,7.3e-06,0,1,0,-7.3e-06,0,-1,0,0.0215232,-3e-07]],
	["ring_01_l",10,[7.6e-06,-0.0083331,-0.9999652,0,0.9999652,-0.0083331,0.9999999,1e-07,7.6e-06,0.0073,0.1062001,-0.0204]],
	["ring_02_l",23,[0.9999885,0.0047994,1e-07,-0.0047994,0.9999885,0,-1e-07,0,1,0,0.0360013,1e-07]],
	["ring_03_l",24,[0.9999771,-0.0067752,0,0.0067752,0.9999771,0,0,0,1,0,0.0283001,1e-07]],
	["ring_04_leaf_l",25,[-1,0,7.3e-06,0,1,0,-7.3e-06,0,-1,0,0.0291015,0]],
	["thumb_01_l",10,[-0.8149536,0.5777778,0.0449835,0.5408767,0.7304363,0.4170315,0.208094,0.3641919,-0.9077781,0.0214,0.0277001,0.0274]],
	["thumb_02_l",27,[0.9999995,-0.0009783,-7e-05,0.0009784,0.999998,0.0017111,6.83e-05,-0.0017112,0.9999985,-2e-07,0.0395654,0]],
	["thumb_03_l",28,[1,0.0002292,-5.31e-05,-0.0002293,0.9999997,-0.0007454,5.3e-05,0.0007454,0.9999996,0,0.0392277,-1e-07]],
	["thumb_04_leaf_l",29,[0.6332752,-2e-07,-0.7739267,3e-07,1,-1e-07,0.7739267,-2e-07,0.6332752,-1e-07,0.0345996,0]],
	["clavicle_r",4,[0.4803768,0.1969446,-0.8546642,-0.877062,0.1072072,-0.4682616,-0.0005954,0.9745355,0.2242324,-0.0314,0.1737176,0.0673285]],
	["upperarm_r",31,[7.06e-05,-0.000643,0.9999998,-0.4536125,0.8911988,0.0006051,-0.891199,-0.4536125,-0.0002286,0.0096411,0.1883048,-0.039672]],
	["lowerarm_r",32,[1,-2e-07,8.52e-05,-5.1e-06,0.9980857,0.0618468,-8.5e-05,-0.0618468,0.9980857,0,0.2511149,0]],
	["hand_r",33,[1,0,-2.5e-06,-1e-07,0.9995002,-0.0316112,2.5e-06,0.0316112,0.9995002,-1e-07,0.2404201,0]],
	["index_01_r",34,[7.1e-06,0.0275969,0.9996191,0,0.9996191,-0.0275969,-1,2e-07,7.1e-06,-0.0094,0.1150001,0.0325]],
	["index_02_r",35,[0.9999993,0.0010659,-1e-07,-0.0010659,0.9999993,0,1e-07,0,1,0,0.0326124,2e-07]],
	["index_03_r",36,[0.9999999,0.0003714,0,-0.0003714,0.9999999,0,0,0,1,0,0.0279115,2e-07]],
	["index_04_leaf_r",37,[-1,0,-7.3e-06,0,1,0,7.3e-06,0,-1,0,0.0241101,2e-07]],
	["middle_01_r",34,[7.2e-06,0.0373074,0.9993039,0,0.9993038,-0.0373074,-1,3e-07,7.2e-06,-0.007,0.1126,0.007]],
	["middle_02_r",39,[0.9999916,-0.0041054,-1e-07,0.0041054,0.9999916,0,1e-07,0,1,0,0.0375262,1e-07]],
	["middle_03_r",40,[0.9999959,0.0028395,0,-0.0028395,0.9999959,0,0,0,1,0,0.0301167,1e-07]],
	["middle_04_leaf_r",41,[-1,0,-7.3e-06,0,1,0,7.3e-06,0,-1,0,0.0305198,0]],
	["pinky_01_r",34,[7.2e-06,0.0442606,0.99902,0,0.99902,-0.0442606,-1,3e-07,7.2e-06,-0.0090001,0.0951001,-0.0425]],
	["pinky_02_r",43,[0.9999951,0.0031348,-1e-07,-0.0031348,0.9999951,0,1e-07,0,1,0,0.031631,1e-07]],
	["pinky_03_r",44,[0.9999996,-0.0009318,0,0.0009318,0.9999996,0,0,0,1,0,0.0274308,0]],
	["pinky_04_leaf_r",45,[-1,0,-7.3e-06,0,1,0,7.3e-06,0,-1,0,0.0215232,-3e-07]],
	["ring_01_r",34,[7.2e-06,0.0083331,0.9999655,0,0.9999652,-0.0083331,-1.0000002,1e-07,7.2e-06,-0.0073,0.1062001,-0.0204]],
	["ring_02_r",47,[0.9999885,-0.0047994,-1e-07,0.0047994,0.9999885,0,1e-07,0,1,0,0.0360013,1e-07]],
	["ring_03_r",48,[0.9999771,0.0067752,0,-0.0067752,0.9999771,0,0,0,1,0,0.0283001,1e-07]],
	["ring_04_leaf_r",49,[-1,0,-7.3e-06,0,1,0,7.3e-06,0,-1,0,0.0291015,0]],
	["thumb_01_r",34,[-0.8149535,-0.5777777,-0.0449837,-0.5408767,0.7304363,0.4170314,-0.2080937,0.3641919,-0.9077781,-0.0214,0.0277001,0.0274]],
	["thumb_02_r",51,[0.9999995,0.0009783,6.98e-05,-0.0009784,0.999998,0.0017111,-6.82e-05,-0.0017112,0.9999985,-1e-07,0.0395654,0]],
	["thumb_03_r",52,[1,-0.0002292,5.31e-05,0.0002293,0.9999997,-0.0007454,-5.29e-05,0.0007454,0.9999996,-2e-07,0.0392279,0]],
	["thumb_04_leaf_r",53,[0.6332752,3e-07,0.7739267,-3e-07,1,-1e-07,-0.7739267,-2e-07,0.6332752,2e-07,0.0345997,0]],
	["thigh_l",1,[1,0,0,0,-0.9595307,0.2816038,0,-0.2816038,-0.9595307,0.0906,0.0231769,0.0004878]],
	["calf_l",55,[1,0,0,0,0.9937305,0.1118022,0,-0.1118022,0.9937305,0,0.4288,0]],
	["foot_l",56,[1,0,0,0,0.3452474,-0.9385117,0,0.9385117,0.3452474,0,0.4587884,0]],
	["ball_l",57,[-1,0,1e-07,0,0.8939235,-0.4482197,-1e-07,-0.4482197,-0.8939235,0,0.1590737,0]],
	["ball_leaf_l",58,[1,0,0,0,1,0,0,0,1,0,0.0788998,0]],
	["thigh_r",1,[1,0,0,0,-0.9595307,0.2816038,0,-0.2816038,-0.9595307,-0.0906,0.0231769,0.0004878]],
	["calf_r",60,[1,0,0,0,0.9937305,0.1118022,0,-0.1118022,0.9937305,0,0.4288,0]],
	["foot_r",61,[1,0,0,0,0.3452474,-0.9385117,0,0.9385117,0.3452474,0,0.4587884,0]],
	["ball_r",62,[-1,0,1e-07,0,0.8939235,-0.4482197,-1e-07,-0.4482197,-0.8939235,0,0.1590737,0]],
	["ball_leaf_r",63,[1,0,0,0,1,0,0,0,1,0,0.0788998,0]],
]

const HEAD_SIGNATURE := [
	["root",-1,[1,0,0,0,0,-1,0,1,0,0,0,0]],
	["pelvis",0,[1,0,0,0,-0.2818279,0.9594648,0,-0.9594648,-0.2818279,0,0.043,0.9491]],
	["spine_01",1,[1,0,0,0,0.9831249,-0.1829357,0,0.1829357,0.9831249,0,0.1280922,0]],
	["spine_02",2,[1,0,0,0,0.996866,-0.0791086,0,0.0791086,0.996866,0,0.1063497,0]],
	["spine_03",3,[1,0,0,0,0.9691542,-0.2464553,0,0.2464553,0.9691542,0,0.1331337,0]],
	["neck_01",4,[1,0,0,0,0.8676354,0.4972009,0,-0.4972009,0.8676354,0,0.2150931,0]],
	["Head",5,[1,0,0,0,0.965115,-0.2618264,0,0.2618264,0.965115,0,0.0828523,0]],
	["clavicle_l",4,[0.4409096,-0.2015173,0.8746368,0.8975515,0.0983992,-0.4297897,0.0005465,0.9745299,0.2242572,0.0314,0.1737176,0.0673285]],
	["upperarm_l",7,[4.27e-05,0.0005906,-0.9999998,0.4135433,0.9104843,0.0005554,0.9104845,-0.4135432,-0.0002054,-0.0091357,0.205739,-0.0396712]],
	["lowerarm_l",8,[1,1e-07,-8.33e-05,5.1e-06,0.9981111,0.0614354,8.31e-05,-0.0614354,0.9981111,0,0.2511151,0]],
	["hand_l",9,[1,0,8e-07,0,0.9995131,-0.0311995,-8e-07,0.0311995,0.9995131,-2e-07,0.2435942,0]],
	["index_01_l",10,[0.0001481,-0.0141741,-0.9998996,0.0382202,0.9991691,-0.0141581,0.9992694,-0.0382142,0.0006897,0.0071595,0.1174026,0.0406433]],
	["index_02_l",11,[0.9999993,-0.0010661,-9.9e-05,0.0010661,0.9999993,7e-07,9.9e-05,-8e-07,1,0,0.0326124,1e-07]],
	["index_03_l",12,[0.9999999,-0.0003713,1.43e-05,0.0003713,0.9999999,3.9e-06,-1.43e-05,-3.9e-06,1,0,0.0279113,1e-07]],
	["index_04_leaf_l",13,[-0.9992921,0,-0.0376254,0,1,7e-07,0.0376254,7e-07,-0.9992921,0,0.0241101,-1e-07]],
	["middle_01_l",10,[8.5e-06,-0.02389,-0.9997146,0.0382158,0.9989843,-0.0238722,0.9992694,-0.0382047,0.0009215,0.0046825,0.1154388,0.0151134]],
	["middle_02_l",15,[0.9999915,0.0041056,-0.0001568,-0.0041056,0.9999916,1.4e-06,0.0001568,-8e-07,1,0,0.0375261,0]],
	["middle_03_l",16,[0.9999959,-0.0028397,0.0001087,0.0028397,0.9999959,-8e-07,-0.0001087,1.1e-06,1,0,0.0301166,-1e-07]],
	["middle_04_leaf_l",17,[-0.9993019,0,-0.0373531,0,1,1e-07,0.0373531,1e-07,-0.9993019,0,0.0305197,2e-07]],
	["pinky_01_l",10,[8.7e-06,-0.0308513,-0.9995239,0.0382038,0.9987943,-0.0308284,0.9992698,-0.0381853,0.0011873,0.0060377,0.0985414,-0.0346174]],
	["pinky_02_l",19,[0.9999951,-0.0031349,-0.0001907,0.0031349,0.9999951,5e-07,0.0001907,-1.1e-06,1,0,0.031631,-2e-07]],
	["pinky_03_l",20,[0.9999995,0.000932,0.0002749,-0.000932,0.9999996,6.6e-06,-0.0002749,-6.8e-06,0.9999999,0,0.0274308,2e-07]],
	["pinky_04_leaf_l",21,[-0.9993167,0,-0.0369612,0,1,4e-07,0.0369612,4e-07,-0.9993167,0,0.0215233,0]],
	["ring_01_l",10,[0.000262,0.005102,-0.999987,0.0382285,0.9992559,0.0051083,0.999269,-0.0382293,6.68e-05,0.0047518,0.1094006,-0.0123702]],
	["ring_02_l",23,[0.9999883,0.0047995,-0.0004371,-0.0047995,0.9999885,-8.4e-06,0.000437,1.05e-05,0.9999998,0,0.0360012,-1e-07]],
	["ring_03_l",24,[0.9999769,-0.0067751,0.0005059,0.0067751,0.9999771,9.4e-06,-0.000506,-6e-06,0.9999999,0,0.0283002,1e-07]],
	["ring_04_leaf_l",25,[-0.9992741,0,-0.0380926,0,1,1.1e-06,0.0380926,1.1e-06,-0.9992741,0,0.0291017,0]],
	["thumb_01_l",10,[-0.8740051,0.4367554,0.2129782,0.4859137,0.7871104,0.3799275,-0.001702,0.4355476,-0.9001639,0.0274813,0.0338136,0.0410631]],
	["thumb_02_l",27,[1,0,0,0,1,0,0,0,1,-1e-07,0.0395199,0]],
	["thumb_03_l",28,[1,3.4e-06,5.95e-05,-3.4e-06,1,-1e-07,-5.95e-05,1e-07,1,0,0.0354909,0]],
	["thumb_04_leaf_l",29,[0.707068,0,-0.7071456,2e-07,1,2e-07,0.7071456,-3e-07,0.707068,-1e-07,0.0345581,0]],
	["clavicle_r",4,[0.4409096,0.2015173,-0.8746368,-0.8975515,0.0983992,-0.4297897,-0.0005465,0.9745299,0.2242572,-0.0314,0.1737176,0.0673285]],
	["upperarm_r",31,[4.27e-05,-0.0005906,0.9999998,-0.4135433,0.9104843,0.0005554,-0.9104845,-0.4135432,-0.0002054,0.0091357,0.205739,-0.0396712]],
	["lowerarm_r",32,[1,-1e-07,8.34e-05,-5.1e-06,0.9981111,0.0614354,-8.32e-05,-0.0614354,0.9981111,0,0.2511151,0]],
	["hand_r",33,[1,0,-1e-06,0,0.9995131,-0.0311995,1e-06,0.0311995,0.9995131,2e-07,0.2435942,0]],
	["index_01_r",34,[0.0001479,0.0141741,0.9998996,-0.0382202,0.9991691,-0.0141581,-0.9992694,-0.0382142,0.0006896,-0.0071595,0.1174026,0.0406433]],
	["index_02_r",35,[0.9999993,0.0010661,9.87e-05,-0.0010661,0.9999993,7e-07,-9.87e-05,-8e-07,1,0,0.0326124,1e-07]],
	["index_03_r",36,[0.9999999,0.0003713,-1.43e-05,-0.0003713,0.9999999,3.9e-06,1.43e-05,-3.9e-06,1,0,0.0279114,1e-07]],
	["index_04_leaf_r",37,[-0.9992921,0,0.0376254,0,1,7e-07,-0.0376254,7e-07,-0.9992921,0,0.0241101,-1e-07]],
	["middle_01_r",34,[8e-06,0.0238899,0.9997147,-0.0382158,0.9989843,-0.0238722,-0.9992695,-0.0382047,0.000921,-0.0046825,0.1154388,0.0151134]],
	["middle_02_r",39,[0.9999915,-0.0041056,0.0001568,0.0041056,0.9999916,1.4e-06,-0.0001568,-8e-07,1,0,0.037526,0]],
	["middle_03_r",40,[0.9999959,0.0028397,-0.0001087,-0.0028397,0.9999959,-8e-07,0.0001087,1.1e-06,1,0,0.0301166,-1e-07]],
	["middle_04_leaf_r",41,[-0.9993019,0,0.0373531,0,1,1e-07,-0.0373531,1e-07,-0.9993019,0,0.0305197,2e-07]],
	["pinky_01_r",34,[8.3e-06,0.0308513,0.9995239,-0.0382037,0.9987943,-0.0308284,-0.9992698,-0.0381853,0.001187,-0.0060377,0.0985414,-0.0346174]],
	["pinky_02_r",43,[0.9999951,0.0031349,0.0001907,-0.0031349,0.9999951,5e-07,-0.0001907,-1.1e-06,1,0,0.031631,-1e-07]],
	["pinky_03_r",44,[0.9999995,-0.000932,-0.0002749,0.000932,0.9999996,6.6e-06,0.0002749,-6.8e-06,0.9999999,0,0.0274308,2e-07]],
	["pinky_04_leaf_r",45,[-0.9993167,0,0.0369612,0,1,4e-07,-0.0369612,4e-07,-0.9993167,0,0.0215233,0]],
	["ring_01_r",34,[0.0002618,-0.005102,0.999987,-0.0382285,0.9992559,0.0051083,-0.999269,-0.0382293,6.66e-05,-0.0047518,0.1094006,-0.0123702]],
	["ring_02_r",47,[0.9999883,-0.0047995,0.0004371,0.0047995,0.9999885,-8.4e-06,-0.000437,1.05e-05,0.9999998,0,0.0360012,-1e-07]],
	["ring_03_r",48,[0.9999769,0.0067751,-0.0005057,-0.0067751,0.9999771,9.4e-06,0.0005057,-6e-06,0.9999999,0,0.0283002,1e-07]],
	["ring_04_leaf_r",49,[-0.9992741,0,0.0380928,0,1,1.1e-06,-0.0380928,1.1e-06,-0.9992741,0,0.0291016,0]],
	["thumb_01_r",34,[-0.8740051,-0.4367554,-0.2129782,-0.4859137,0.7871104,0.3799275,0.0017019,0.4355476,-0.9001639,-0.0274813,0.0338136,0.0410631]],
	["thumb_02_r",51,[1,0,0,0,1,0,0,0,1,0,0.03952,0]],
	["thumb_03_r",52,[1,-3.4e-06,-5.94e-05,3.4e-06,1,-1e-07,5.94e-05,1e-07,1,0,0.0354908,0]],
	["thumb_04_leaf_r",53,[0.7070679,0,0.7071456,-1e-07,1,2e-07,-0.7071456,-2e-07,0.7070679,0,0.0345581,0]],
	["thigh_l",1,[1,0,0,0,-0.9595307,0.2816038,0,-0.2816038,-0.9595307,0.1143051,0.0231769,0.0004878]],
	["calf_l",55,[1,0,0,0,0.9937305,0.1118022,0,-0.1118022,0.9937305,0,0.4288,0]],
	["foot_l",56,[1,-4e-07,-2e-07,0,0.3452474,-0.9385117,5e-07,0.9385117,0.3452474,0,0.4587884,0]],
	["ball_l",57,[-1,0,-4e-07,2e-07,0.8939235,-0.4482197,3e-07,-0.4482197,-0.8939235,0,0.1590737,0]],
	["ball_leaf_l",58,[1,0,0,0,1,0,0,0,1,0,0.0788998,0]],
	["thigh_r",1,[1,0,0,0,-0.9595307,0.2816038,0,-0.2816038,-0.9595307,-0.1143051,0.0231769,0.0004878]],
	["calf_r",60,[1,0,0,0,0.9937305,0.1118022,0,-0.1118022,0.9937305,0,0.4288,0]],
	["foot_r",61,[1,4e-07,2e-07,0,0.3452474,-0.9385117,-5e-07,0.9385117,0.3452474,0,0.4587884,0]],
	["ball_r",62,[-1,0,4e-07,-2e-07,0.8939235,-0.4482197,-3e-07,-0.4482197,-0.8939235,0,0.1590737,0]],
	["ball_leaf_r",63,[1,0,0,0,1,0,0,0,1,0,0.0788998,0]],
]

const MESH_SIGNATURE := [
	["Eyebrows",646,[[4,"spine_03",[0.0623406,0,0,0,0.0607485,0.0139988,0,-0.0139988,0.0607485,0,0.3736178,0.1566989]],[5,"neck_01",[0.0623406,0,0,0,0.0596678,-0.0180583,0,0.0180583,0.0596678,0,0.2154526,0.0571389]],[6,"Head",[0.0623406,0,0,0,0.0623144,-0.0018058,0,0.0018058,0.0623144,0,0.1130139,0.0898639]],[7,"clavicle_l",[0.0274866,0.0559539,3.41e-05,2e-06,-3.89e-05,0.0623406,0.0559539,-0.0274866,-1.9e-05,0.0240388,-0.0469236,0.2148335]],[31,"clavicle_r",[0.0274866,-0.0559539,-3.41e-05,-2e-06,-3.89e-05,0.0623406,-0.0559539,-0.0274866,-1.9e-05,-0.0240388,-0.0469236,0.2148335]]]],
	["Eyes",556,[[4,"spine_03",[0.0487488,0,0,0,0.0475038,0.0109467,0,-0.0109467,0.0475038,0,0.3645147,0.1445816]],[5,"neck_01",[0.0487488,0,0,0,0.0466587,-0.0141212,0,0.0141212,0.0466587,0,0.2015298,0.0511515]],[6,"Head",[0.0487488,0,0,0,0.0487283,-0.0014121,0,0.0014121,0.0487283,0,0.1011444,0.08044]],[7,"clavicle_l",[0.0214938,0.0437546,2.66e-05,1.6e-06,-3.04e-05,0.0487488,0.0437546,-0.0214938,-1.48e-05,0.015275,-0.0426114,0.2032449]],[31,"clavicle_r",[0.0214938,-0.0437546,-2.66e-05,-1.6e-06,-3.04e-05,0.0487488,-0.0437546,-0.0214938,-1.48e-05,-0.015275,-0.0426114,0.2032449]]]],
	["SuperHero_Male",1559,[[4,"spine_03",[0.1431823,0,0,0,0.1395257,0.0321521,0,-0.0321521,0.1395257,1e-07,0.3493504,0.0693194]],[5,"neck_01",[0.1431823,0,0,0,0.1370435,-0.0414759,0,0.0414759,0.1370435,1e-07,0.1509521,-0.0066089]],[6,"Head",[0.1431823,0,0,0,0.1431222,-0.0041475,0,0.0041474,0.1431222,1e-07,0.0674544,0.011452]],[7,"clavicle_l",[0.0631304,0.1285134,7.82e-05,4.6e-06,-8.94e-05,0.1431822,0.1285135,-0.0631304,-4.36e-05,-0.0474962,-0.0117566,0.1715886]],[31,"clavicle_r",[0.0631304,-0.1285134,-7.82e-05,-4.6e-06,-8.94e-05,0.1431822,-0.1285135,-0.0631304,-4.36e-05,0.0474963,-0.0117567,0.1715886]]]],
]
