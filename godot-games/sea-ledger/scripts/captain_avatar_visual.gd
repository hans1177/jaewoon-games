extends Node3D
## Script-free captain visual attachment for a future existing movement actor.
## This node never spawns an actor, moves its parent, changes collision or
## gameplay state, accepts save paths, or assembles individual clothing meshes.
## Call install_from_router on appearance/session changes; call movement
## methods on state transitions (not every frame, as source hashes revalidate).
const Guard=preload("res://scripts/avatar_preview_scene_guard.gd")
const Hint=preload("res://scripts/captain_appearance_hint.gd")
const ROUTER_PATH:="res://scripts/wardrobe_access_router.gd"
var _avatar:Node3D
var _installed:Dictionary={}
var _fingerprint:=""
var _walk:Dictionary={}
var _playing:AnimationPlayer
var _playing_id:=""

## Only a real route script can provide a gameplay bundle. Never receive a
## caller-supplied scene, source path, or save record as a production install.
func _bundle(router:Control)->Dictionary:
	if not is_instance_valid(router) or router.get_script()!=load(ROUTER_PATH):return {}
	var result:Dictionary=router.active_avatar_visual_bundle()
	if result.is_empty():return {}
	var identity:=Hint.sanitize(result.get("appearance"))
	var fingerprint:Variant=result.get("fingerprint")
	if identity.is_empty() or not fingerprint is String or fingerprint.length()!=64 or not result.get("scene") is PackedScene or not result.get("walk_clips") is Dictionary:return {}
	for c:String in fingerprint:
		if not "0123456789abcdef".contains(c):return {}
	return result

## Structural helper returns an UNATTACHED visual instance, never an approval.
## Used by the actual install after trusted route validation, and by private
## tests of nonhuman fixtures. Reject executable nodes before instantiation.
static func inspect_unattached(scene:PackedScene,walk:Dictionary)->Node3D:
	if not Guard.packed_scene_ok(scene):return null
	var node:=scene.instantiate()
	if not node is Node3D:
		if node!=null:node.free()
		return null
	var candidate:=node as Node3D
	if not _live_visual_ok(candidate) or not _walk_contract_ok(candidate,walk):
		candidate.free()
		return null
	return candidate

static func _live_visual_ok(root:Node)->bool:
	if root.get_script()!=null or not root.get_class() in Guard.TYPES:return false
	for child:Node in root.get_children():
		if not _live_visual_ok(child):return false
	return true

static func _player(root:Node3D,path:Variant)->AnimationPlayer:
	if not path is String or path.is_empty() or path.begins_with("/") or path.contains("..") or path.contains(":"):return null
	var player:=root.get_node_or_null(NodePath(path)) as AnimationPlayer
	if player==null or not root.is_ancestor_of(player):return null
	var anim_root:=player.get_node_or_null(player.root_node)
	if anim_root==null or (anim_root!=root and not root.is_ancestor_of(anim_root)):return null
	return player

static func _walk_contract_ok(root:Node3D,walk:Dictionary)->bool:
	for id:Variant in walk:
		var c:Variant=walk[id]
		if not id is String or id.is_empty() or not c is Dictionary or c.get("kind")!="walk" or not c.get("animation") is String or c.animation.is_empty() or c.animation=="RESET":return false
		var player:=_player(root,c.get("player_path"))
		# Only the exact reviewed walk animation and its authored RESET pose
		# from the same guarded source may play. No arbitrary clip names.
		if player==null or not player.has_animation(c.animation) or not player.has_animation("RESET"):return false
	return true

func clear_visual()->void:
	_playing=null
	_playing_id=""
	_installed={}
	_fingerprint=""
	_walk={}
	if is_instance_valid(_avatar):
		remove_child(_avatar)
		_avatar.queue_free()
	_avatar=null

func installed_identity()->Dictionary:
	return _installed.duplicate(true)

func installed_fingerprint()->String:
	return _fingerprint

func _same(bundle:Dictionary)->bool:
	return not bundle.is_empty() and is_instance_valid(_avatar) and _installed==bundle.get("appearance") and _fingerprint==bundle.get("fingerprint")

func install_from_router(router:Control)->bool:
	var bundle:=_bundle(router)
	if bundle.is_empty():
		# Old visual cannot remain visible if active trust/ownership is lost.
		clear_visual()
		return false
	if _same(bundle):return true
	var next:=inspect_unattached(bundle.scene,bundle.walk_clips)
	if next==null:
		clear_visual()
		return false
	# Validate before swapping; no intermediate incomplete avatar or rewrite
	# of authored model/bind data. The outer movement actor owns transform.
	next.visible=false
	add_child(next)
	clear_visual()
	_avatar=next
	_installed=bundle.appearance.duplicate(true)
	_fingerprint=String(bundle.fingerprint)
	_walk=bundle.walk_clips.duplicate(true)
	_avatar.visible=true
	return true

func _current(router:Control)->bool:
	var result:=_bundle(router)
	if not _same(result):
		clear_visual()
		return false
	return true

func _reset_player(player:AnimationPlayer)->void:
	if not is_instance_valid(player) or not player.has_animation("RESET"):return
	player.stop()
	player.play("RESET")
	player.seek(0.0,true)
	player.advance(0.0)
	player.stop(true)

func play_walk_from_router(router:Control,clip_id:String)->bool:
	if not _current(router) or not _walk.has(clip_id):return false
	var c:Dictionary=_walk[clip_id]
	var player:=_player(_avatar,c.player_path)
	if player==null or not player.has_animation(c.animation) or not player.has_animation("RESET"):
		clear_visual()
		return false
	if _playing==player and _playing_id==clip_id and player.is_playing():return true
	if is_instance_valid(_playing):_reset_player(_playing)
	_playing=player
	_playing_id=clip_id
	player.play(c.animation)
	return true

func reset_pose_from_router(router:Control)->bool:
	if not _current(router):return false
	if is_instance_valid(_playing):_reset_player(_playing)
	_playing=null
	_playing_id=""
	return true
