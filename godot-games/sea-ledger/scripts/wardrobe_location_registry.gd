extends "res://scripts/avatar_appearance_registry_access.gd"
## A route is an allowlist of *complete* vetted assemblies, never arbitrary mesh
## combinations. Restriction applies at source validation, options and mutations.
var _restricted := false
var _allowed: Dictionary = {}

func open_location_catalog(path: String, pinned_sha: String, ids: Array, diagnostic := false) -> bool:
	_restricted = false
	_allowed.clear()
	if not super.open_catalog(path, pinned_sha, diagnostic):
		return false
	for id: Variant in ids:
		if not id is String or not super._assembly_ok(id):
			clear()
			return false
		_allowed[id] = true
	_restricted = true
	if _allowed.is_empty():
		clear()
		return false
	return true

func _assembly_ok(id: Variant) -> bool:
	return (not _restricted or _allowed.has(id)) and super._assembly_ok(id)

## Called only after the route has opened an exact single allowed production
## assembly from the trusted active session. Return the existing guarded full
## scene, source fingerprint and minimal vetted walk clip details. No asset
## path, arbitrary mesh splicing, change of ownership or gameplay controller.
func committed_visual_bundle()->Dictionary:
	if catalog_scope()!=REAL_SCOPE:return {}
	var t:=token(false)
	if t.is_empty() or not current_token_matches(t,false):return {}
	var scene:=load_preview_scene(t,false)
	if scene==null or not current_token_matches(t,false):return {}
	var a:Dictionary=_catalog.assemblies[t.id]
	var fingerprint:=visual_fingerprint(t.catalog_sha256,t.id,a.scene_sha256,a.dependencies)
	if fingerprint.is_empty():return {}
	var walk:Dictionary={}
	for id:Variant in preview_clips(t,false):
		var c:Dictionary=a.preview_clips[id]
		if c.kind=="walk":
			walk[id]={"player_path":String(c.player_path),"animation":String(c.animation),"kind":"walk"}
	return {"appearance":export_for_game(),"scene":scene,"fingerprint":fingerprint,"walk_clips":walk}

## Deterministic source-identity fingerprint, not a production approval by
## itself. Exact source/dependency verification happens before this helper.
static func visual_fingerprint(catalog_sha:String,id:String,scene_sha:String,deps:Dictionary)->String:
	if not _sha(catalog_sha) or not _id(id) or not _sha(scene_sha):return ""
	var parts:=PackedStringArray([catalog_sha,id,scene_sha])
	var paths:Array=deps.keys()
	for p:Variant in paths:
		if not _local(p) or not _sha(deps[p]):return ""
	paths.sort()
	for p:String in paths:parts.append(p+":"+String(deps[p]))
	return "\n".join(parts).sha256_text()
