extends RefCounted
## Isolated head LOD review. One live body, one prevalidated alternative Mesh.
## Projected size is an approximate vertical head extent at the animated head
## joint, not an occlusion/visible-pixels or rendering performance measurement.
const HEAD_NAME := "CC0 fitted head"
const ENTER_NEAR_PX := 100.0
const EXIT_NEAR_PX := 80.0
const DWELL_SECONDS := 0.18
var _head:MeshInstance3D
var _skel:Skeleton3D
var _near:Mesh
var _far:Mesh
var _near_active:=true
var _pending:=0.0
var _head_bone:=-1
var _height:=0.0
var swaps:=0

static func _rests(s:Skeleton3D)->Array:
	var data:=[]
	for i in s.get_bone_count():
		data.append([s.get_bone_name(i),s.get_bone_parent(i),s.get_bone_rest(i)])
	return data

static func _binds(s:Skin)->Array:
	var data:=[]
	for i in s.get_bind_count():
		data.append([s.get_bind_bone(i),s.get_bind_name(i),s.get_bind_pose(i)])
	return data

static func _triangles(m:Mesh)->int:
	var total:=0
	for i in m.get_surface_count():
		var a:=m.surface_get_arrays(i)
		if not a[Mesh.ARRAY_INDEX] is PackedInt32Array:return -1
		total+=a[Mesh.ARRAY_INDEX].size()/3
	return total

static func _valid_skin_indices(m:Mesh,s:Skin)->bool:
	for i in m.get_surface_count():
		var a:=m.surface_get_arrays(i)
		if not a[Mesh.ARRAY_BONES] is PackedInt32Array or not a[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
			return false
		var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		if vertices.is_empty() or ids.size()!=weights.size() or ids.size()%vertices.size()!=0:return false
		var stride:=ids.size()/vertices.size()
		if stride!=4 and stride!=8:return false
		for v in vertices.size():
			var total:=0.0
			for j in stride:
				var k:=v*stride+j
				if ids[k]<0 or ids[k]>=s.get_bind_count() or not is_finite(weights[k]) or weights[k]<0.0:return false
				total+=weights[k]
			if absf(total-1.0)>0.002:return false
	return true

## Exact caller-owned mesh resources are supplied from isolated import. This
## validates data compatibility before retaining only the alternative Mesh;
## the donor scene can then be freed, no second live body is needed.
func configure(near_head:MeshInstance3D,near_skel:Skeleton3D,far_head:MeshInstance3D,far_skel:Skeleton3D)->bool:
	if is_instance_valid(_head):return false
	if near_head==null or far_head==null or near_skel==null or far_skel==null:return false
	if near_head.name!=HEAD_NAME or far_head.name!=HEAD_NAME:return false
	if near_head.mesh==null or far_head.mesh==null or near_head.skin==null or far_head.skin==null:return false
	if near_skel.get_bone_count()!=17 or _rests(near_skel)!=_rests(far_skel):return false
	if near_head.skin.get_bind_count()!=17 or _binds(near_head.skin)!=_binds(far_head.skin):return false
	if near_head.get_node_or_null(near_head.skeleton)!=near_skel or far_head.get_node_or_null(far_head.skeleton)!=far_skel:return false
	if near_head.transform!=far_head.transform:return false
	if near_head.mesh.get_surface_count()!=far_head.mesh.get_surface_count():return false
	if near_head.mesh.get_blend_shape_count()!=0 or far_head.mesh.get_blend_shape_count()!=0:return false
	if near_head.material_override!=null or far_head.material_override!=null:return false
	for i in near_head.mesh.get_surface_count():
		if near_head.get_surface_override_material(i)!=null or far_head.get_surface_override_material(i)!=null:return false
	if _triangles(near_head.mesh)!=9056 or _triangles(far_head.mesh)!=7158:return false
	if not _valid_skin_indices(near_head.mesh,near_head.skin) or not _valid_skin_indices(far_head.mesh,far_head.skin):return false
	var idx:=near_skel.find_bone("head")
	if idx<0:return false
	var h:=near_head.mesh.get_aabb().size.y
	if not is_finite(h) or h<=0.0:return false
	_head=near_head
	_skel=near_skel
	_head_bone=idx
	_near=near_head.mesh
	_far=far_head.mesh
	_height=h
	_near_active=true
	_pending=0.0
	swaps=0
	return true

func head_center()->Vector3:
	if not is_instance_valid(_skel):return Vector3.INF
	return _skel.to_global(_skel.get_bone_global_pose(_head_bone).origin)

func head_world_height()->float:
	if not is_instance_valid(_head):return 0.0
	return _height*_head.global_basis.y.length()

func projected_pixels(camera:Camera3D)->float:
	if not is_instance_valid(camera) or not is_instance_valid(_head) or not is_instance_valid(_skel):return -1.0
	var center:=head_center()
	if not center.is_finite() or camera.is_position_behind(center):return -1.0
	var up:=camera.global_basis.y.normalized()*head_world_height()*0.5
	var height:=camera.unproject_position(center+up).distance_to(camera.unproject_position(center-up))
	return height if is_finite(height) else -1.0

func is_near()->bool:return _near_active

## Only the mesh resource is replaced; same original Skin, Skeleton3D,
## transform, body nodes, AnimationPlayer, and animation time.
func tick(camera:Camera3D,dt:float)->bool:
	if not is_instance_valid(_head) or not is_finite(dt) or dt<0.0:return false
	var pixels:=projected_pixels(camera)
	if pixels<0.0:
		_pending=0.0
		return false
	var opposite:=pixels<=EXIT_NEAR_PX if _near_active else pixels>=ENTER_NEAR_PX
	if not opposite:
		_pending=0.0
		return true
	# Don't treat a stalled frame as continuous threshold evidence.
	if dt>0.1:
		_pending=0.0
		return true
	_pending+=dt
	if _pending+0.00000001>=DWELL_SECONDS:
		_near_active=not _near_active
		_head.mesh=_near if _near_active else _far
		_pending=0.0
		swaps+=1
	return true
