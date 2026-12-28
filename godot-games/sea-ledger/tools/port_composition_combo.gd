extends RefCounted
## Developer-only composition of existing native port producers. Does not attach
## previews, hide source nodes, change visibility or touch the active game.
## Explicit recipe needed, canonical layout/level verified by near producer.
const FAR_PATH:="res://tools/port_terrain_composer.gd"
const NEAR_PATH:="res://tools/port_near_surface_composer.gd"

static func _dispose(result:Dictionary)->void:
	for key in ["preview","roadPreview"]:
		var n:Variant=result.get(key)
		if is_instance_valid(n) and n is Node and n.get_parent()==null:n.free()

static func stage(port_root:Node3D,pid:String,level:int,recipe:Dictionary)->Dictionary:
	if not recipe.get("far") is Dictionary or not recipe.get("near") is Dictionary:return {"decision":"HOLD_EXPLICIT_RECIPE_REQUIRED"}
	if not ResourceLoader.exists(FAR_PATH) or not ResourceLoader.exists(NEAR_PATH):return {"decision":"HOLD_EXISTING_PRODUCER_UNAVAILABLE"}
	if not port_root.has_meta("land") or level<1 or level>5 or int(port_root.get_meta("lv",-1))!=level:return {"decision":"HOLD_CURRENT_NATIVE_PORT_UNVERIFIED"}
	var land:Variant=port_root.get_meta("land")
	var plans:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/port_plots.json"))
	if not plans.get("ports",{}).has(pid) or land.data!=plans.ports[pid]:return {"decision":"HOLD_CANONICAL_LAYOUT_MISMATCH"}
	var city:=port_root.get_node_or_null("ProceduralCity")
	if not city is Node3D:return {"decision":"HOLD_NATIVE_PORT_NOT_BUILT"}
	var far_tool:Script=load(FAR_PATH)
	var near_tool:Script=load(NEAR_PATH)
	var count:=city.get_child_count()
	var far_nodes:=city.get_children().filter(func(n):return far_tool._far_mesh(n))
	if far_nodes.size()!=1:return {"decision":"HOLD_NO_UNIQUE_FAR_SOURCE"}
	var far_source:MeshInstance3D=far_nodes[0]
	var t0:=Time.get_ticks_usec()
	var far:Dictionary=far_tool.compose(city,recipe.far)
	var t1:=Time.get_ticks_usec()
	if far.get("decision")!="STAGED_GEOMETRY_REVIEW_ONLY":return {"decision":"HOLD_FAR_PRODUCER","farDecision":far.get("decision")}
	var near:Dictionary=near_tool.compose(port_root,pid,level,recipe.near)
	var t2:=Time.get_ticks_usec()
	if near.get("decision")!="STAGED_NEAR_MATERIAL_ONLY" or near.get("roadDecision")!="STAGED_EXACT_ROAD_MATERIAL_ONLY":
		_dispose(far);_dispose(near)
		return {"decision":"HOLD_NEAR_PRODUCER","nearDecision":near.get("decision"),"roadDecision":near.get("roadDecision")}
	var far_sources:Array=[far_source]
	if int(far.get("existingForest",0))>0:
		var idx:=far_source.get_index()+1
		if idx>=city.get_child_count() or not city.get_child(idx) is MultiMeshInstance3D:
			_dispose(far);_dispose(near);return {"decision":"HOLD_FOREST_SOURCE_MISMATCH"}
		far_sources.append(city.get_child(idx))
	var near_sources:Array=[near.sourceNode,near.roadSource]
	if near_sources[0]==near_sources[1] or far_sources.any(func(n):return near_sources.has(n)) or city.get_child_count()!=count:
		_dispose(far);_dispose(near)
		return {"decision":"HOLD_SOURCE_INTERSECTION_OR_MUTATION"}
	var previews:Array=[far.preview,near.preview,near.roadPreview]
	if previews.any(func(n):return n.get_parent()!=null):
		_dispose(far);_dispose(near);return {"decision":"HOLD_PREVIEW_ATTACHED"}
	return {"decision":"STAGED_COMBINED_REVIEW_ONLY","port":pid,"level":level,"farSources":far_sources,"nearSources":near_sources,"farPreviews":[far.preview],"nearPreviews":[near.preview,near.roadPreview],"far":far,"near":near,"farMs":float(t1-t0)/1000.0,"nearMs":float(t2-t1)/1000.0,"totalMs":float(Time.get_ticks_usec()-t0)/1000.0,"sourceIntersections":0,"sourceChildCount":count,"noActivation":true}
