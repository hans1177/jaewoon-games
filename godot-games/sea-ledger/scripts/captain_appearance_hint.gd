extends RefCounted
## Optional v1 save hint. Syntax validation only, never ownership or asset
## approval. Saved IDs cannot select a manifest path, unlock an item or load a
## portrait. Caller separately revalidates exact trusted catalog and owned IDs.
static func sanitize(value:Variant)->Dictionary:
	if not value is Dictionary or value.size()!=2:return {}
	var id:Variant=value.get("appearance_id")
	var hash:Variant=value.get("appearance_catalog_sha256")
	if not id is String or id.is_empty() or id.length()>80 or not hash is String or hash.length()!=64:return {}
	for c:String in id:
		if not "abcdefghijklmnopqrstuvwxyz0123456789_".contains(c):return {}
	for c:String in hash:
		if not "0123456789abcdef".contains(c):return {}
	return {"appearance_id":id,"appearance_catalog_sha256":hash}

static func matches_owned(value:Variant, trusted_sha:String, owned:Array)->bool:
	var hint:=sanitize(value)
	return not hint.is_empty() and hint.appearance_catalog_sha256==trusted_sha and hint.appearance_id in owned

# A free starter look can be restored only when the *current trusted offer
# catalog* explicitly lists that exact assembly as free. The save is a hint,
# never a paid entitlement, and an unreviewed/removed offer stays locked.
static func reviewed_free_starter(id:String, starter:Array, reviewed_offers:Array)->bool:
	if not id in starter:return false
	for row:Variant in reviewed_offers:
		if row is Dictionary and row.get("assembly_id")==id and row.get("access_kind")=="starter_free" and row.get("effect_kind")=="appearance_only":return true
	return false
