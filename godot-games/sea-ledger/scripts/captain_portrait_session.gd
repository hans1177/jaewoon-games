extends RefCounted
## Ephemeral, verified generated captain portrait. Not a save or entitlement
## system. Existing saves are untouched; never accept fallback pixels.
const Access=preload("res://scripts/avatar_appearance_registry_access.gd")
const Capture=preload("res://scripts/avatar_turntable_preview.gd")
var _pending:Dictionary={}
var _active:Dictionary={}

## Pure structural boundary. A diagnostic fixture can test a valid shape,
## but acceptance separately requires a live approved production registry.
static func payload_matches(selection:Dictionary, capture:Dictionary, token:Dictionary)->bool:
	if selection.size()!=2 or not Access._id(selection.get("appearance_id")) or not Access._sha(selection.get("appearance_catalog_sha256")):return false
	if token.is_empty() or token.get("id")!=selection.appearance_id or token.get("catalog_sha256")!=selection.appearance_catalog_sha256:
		return false
	if capture.get("ok")!=true or capture.get("generated")!=true or capture.get("appearance")!=selection or capture.get("token")!=token:return false
	var texture:Variant=capture.get("texture")
	if not texture is ImageTexture or texture.get_size()!=Vector2(Capture.PORTRAIT_SIZE):return false
	return Capture.transparent_portrait_has_content(texture.get_image())

func accept_explicit(route:String, registry:Access, selection:Dictionary, capture:Dictionary, allowed:Array, verified_renderer:bool)->bool:
	if not route in ["start","cabin"] or not verified_renderer or registry==null or registry.catalog_scope()!=Access.REAL_SCOPE:return false
	var token:=registry.token(false)
	if token.get("scope")!=Access.REAL_SCOPE or not registry.current_token_matches(token,false) or selection!=registry.export_for_game():return false
	if not selection.get("appearance_id") in allowed or not payload_matches(selection,capture,token):return false
	var record:Dictionary={"appearance":selection.duplicate(true),"texture":capture.texture}
	if route=="start":_pending=record
	else:_active=record
	return true

func pending_texture()->Texture2D:
	return _pending.get("texture")

func active_texture()->Texture2D:
	return _active.get("texture")

func pending_identity()->Dictionary:
	return _pending.get("appearance",{}).duplicate(true)

func active_identity()->Dictionary:
	return _active.get("appearance",{}).duplicate(true)

func begin_new()->void:
	_active=_pending
	_pending={}

func clear_pending()->void:
	_pending={}

func clear()->void:
	_pending={};_active={}

# Continue is a separate, trusted-catalog owned restoration. The exact capture
# still requires a real production registry and verified renderer; the save
# hint is not proof and cannot create an entitlement.
func restore_owned(registry:Access, selection:Dictionary, capture:Dictionary, owned:Array, verified_renderer:bool)->bool:
	return accept_explicit("cabin",registry,selection,capture,owned,verified_renderer)
