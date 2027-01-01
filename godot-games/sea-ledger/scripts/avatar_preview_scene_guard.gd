extends RefCounted
class_name AvatarPreviewSceneGuard
## Defense in depth: approved manifest/source hash remains the trust boundary.
## Preview scenes are visual-only and must not run scripts, signal actions or
## method/audio/value animation tracks. Conservative rejection is intentional.
const TYPES := ["Node3D","Node","Marker3D","MeshInstance3D","Skeleton3D","BoneAttachment3D","AnimationPlayer","MultiMeshInstance3D"]
const TRACKS := [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D,Animation.TYPE_BLEND_SHAPE]
const ALLOWED_RAW := ["tscn","tres","glb","png","jpg","jpeg","webp","ktx","ktx2","svg"]
const MAX_RESOURCES := 1024
const MAX_NODES := 2048
const MAX_DEPTH := 48

## Called BEFORE ResourceLoader.load(): no executable/binary arbitrary
## dependency type or embedded text script inside an approved preview source.
## This does not fetch or accept an arbitrary user/save path.
static func raw_scene_sources_ok(path:String,deps:Dictionary)->bool:
	if not path.get_extension().to_lower() in ["tscn","glb"]:return false
	var files:Array=[path]
	files.append_array(deps.keys())
	for f:Variant in files:
		if not f is String or not f.begins_with("res://") or f.contains("..") or not f.get_extension().to_lower() in ALLOWED_RAW:return false
		var ext:=String(f).get_extension().to_lower()
		if ext in ["tscn","tres"]:
			var file:=FileAccess.open(f,FileAccess.READ)
			if file==null or file.get_length()>16*1024*1024:return false
			var content:=file.get_as_text().to_lower()
			# Deliberately strict; false positive means asset review HOLD.
			if content.contains("gdscript") or content.contains("csharpscript") or content.contains('type="script"') or content.contains("script =") or content.contains("script="):return false
	return true

static func _path_ok(path:NodePath)->bool:
	if path.is_absolute():return false
	for i in path.get_name_count():
		if path.get_name(i)==&"..":return false
	return true

static func _animation_ok(animation:Animation)->bool:
	for i in animation.get_track_count():
		if not animation.track_get_type(i) in TRACKS or not _path_ok(animation.track_get_path(i)):return false
	return true

static func _value_ok(v:Variant,seen:Dictionary,stats:Dictionary,depth:int)->bool:
	if depth>MAX_DEPTH:return false
	if v is Script:return false
	if v is Animation:return _animation_ok(v)
	if v is PackedScene:return _scene_ok(v,seen,stats,depth+1)
	if v is Resource:
		if seen.has(v.get_instance_id()):return true
		seen[v.get_instance_id()]=true
		stats.resources+=1
		if stats.resources>MAX_RESOURCES or v.get_script()!=null:return false
		if v is AnimationLibrary:
			for id in v.get_animation_list():
				if not _animation_ok(v.get_animation(id)):return false
		for p in v.get_property_list():
			var name:String=p.name
			if (p.usage & PROPERTY_USAGE_STORAGE)==0 or name=="resource_path" or name=="resource_name":continue
			if not _value_ok(v.get(name),seen,stats,depth+1):return false
	elif v is Array:
		for x in v:
			if not _value_ok(x,seen,stats,depth+1):return false
	elif v is Dictionary:
		for k in v:
			if not _value_ok(k,seen,stats,depth+1) or not _value_ok(v[k],seen,stats,depth+1):return false
	elif v is Object:
		# Unknown live object in a PackedScene property is not visual data.
		return false
	return true

static func packed_scene_ok(scene:PackedScene)->bool:
	if scene==null:return false
	return _scene_ok(scene,{},{"resources":0,"nodes":0},0)

static func _scene_ok(scene:PackedScene,seen:Dictionary,stats:Dictionary,depth:int)->bool:
	if scene==null or depth>MAX_DEPTH:return false
	if seen.has(scene.get_instance_id()):return true
	seen[scene.get_instance_id()]=true
	stats.resources+=1
	if stats.resources>MAX_RESOURCES:return false
	var state:=scene.get_state()
	if state==null or state.get_node_count()==0 or state.get_connection_count()!=0:return false
	stats.nodes+=state.get_node_count()
	if stats.nodes>MAX_NODES:return false
	for i in state.get_node_count():
		var typ:=String(state.get_node_type(i))
		var instance:=state.get_node_instance(i)
		if instance!=null:
			if not _scene_ok(instance,seen,stats,depth+1):return false
		elif not typ in TYPES:return false
		for j in state.get_node_property_count(i):
			var prop:=String(state.get_node_property_name(i,j))
			var val:Variant=state.get_node_property_value(i,j)
			if prop=="script" and val!=null:return false
			if prop=="autoplay" and val!=null and not String(val).is_empty():return false
			if prop=="root_node":
				if not val is NodePath or not String(val) in [".",".."] or String(state.get_node_path(i))==".":return false
			if not _value_ok(val,seen,stats,depth+1):return false
	return true
