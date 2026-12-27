extends RefCounted
## Exact carrack source blob 448ca87c… / SHA256 54334e8794… only.
## No prefix guess or generic material inference; unknown pairs HOLD.
const VERIFIED_SOURCE_SHA256 := "54334e879450822c7b329638ecc855db2534810dc4e10e3aa782797d0761985d"
static func supports_source(sha256: String) -> bool:
	return sha256.to_lower() == VERIFIED_SOURCE_SHA256

enum Role {LEGACY, HULL_PLANK, SAIL_CLOTH, ROPE, TRIM, FLAG_CLOTH, FITTING, KEEP, MAST_WOOD, RAISED_DECK, DECOR, WINDOW, HULL_TAR}
const EXACT := {
"carrack_hull_darkwood": ["darkwood",Role.HULL_PLANK],
"carrack_hull_hull": ["hull",Role.HULL_PLANK],
"carrack_hull_hull2": ["hull2",Role.HULL_PLANK],
"carrack_hull_seam": ["seam",Role.HULL_TAR],
"carrack_hull_bronze": ["bronze",Role.KEEP],
"carrack_hull_wood": ["wood",Role.HULL_PLANK],
"carrack_hull_pale": ["pale",Role.HULL_PLANK],
"carrack_hull_decklight": ["decklight",Role.HULL_PLANK],
"carrack_hull_deck": ["deck",Role.HULL_PLANK],
"carrack_cannons_black": ["black",Role.FITTING],
"carrack_cannons_bronze": ["bronze",Role.KEEP],
"carrack_cannons_iron": ["iron",Role.KEEP],
"carrack_deck_hull2": ["hull2",Role.RAISED_DECK],
"carrack_deck_decklight": ["decklight",Role.RAISED_DECK],
"carrack_deck_gold": ["gold",Role.KEEP],
"carrack_deck_wood": ["wood",Role.RAISED_DECK],
"carrack_deck_darkwood": ["darkwood",Role.RAISED_DECK],
"carrack_deck_window": ["window",Role.WINDOW],
"carrack_railings_wood": ["wood",Role.TRIM],
"carrack_fittings_darkwood": ["darkwood",Role.TRIM],
"carrack_fittings_wood": ["wood",Role.TRIM],
"carrack_fittings_seam": ["seam",Role.TRIM],
"carrack_fittings_rope": ["rope",Role.ROPE],
"carrack_fittings_iron": ["iron",Role.KEEP],
"carrack_fittings_window": ["window",Role.WINDOW],
"carrack_fittings_gold": ["gold",Role.KEEP],
"carrack_masts_darkwood": ["darkwood",Role.MAST_WOOD],
"carrack_masts_bronze": ["bronze",Role.KEEP],
"carrack_masts_wood": ["wood",Role.MAST_WOOD],
"carrack_masts_rope": ["rope",Role.ROPE],
"carrack_masts_rig": ["rig",Role.ROPE],
"carrack_sails_sail": ["sail",Role.SAIL_CLOTH],
"carrack_rigging_wood": ["wood",Role.TRIM],
"carrack_rigging_rope": ["rope",Role.ROPE],
"carrack_rigging_sailshade": ["sailshade",Role.SAIL_CLOTH],
"carrack_rigging_red": ["red",Role.DECOR],
"carrack_sails_sailbright": ["sailbright",Role.SAIL_CLOTH],
"carrack_flags_wood": ["wood",Role.MAST_WOOD],
"carrack_flags_red": ["red",Role.FLAG_CLOTH],
"carrack_flags_gold": ["gold",Role.KEEP],
"carrack_windows_gold": ["gold",Role.KEEP],
}
static func classify(node_name:String, material_name:String)->int:
	var row:Array=EXACT.get(node_name,[])
	return int(row[1]) if row.size()==2 and row[0]==material_name else Role.LEGACY

## Source-local X drawn from exact connected sail components. Four square
## components end <=1.185025; lateen starts >=1.29. Shade strips likewise have
## no crossing faces. Never infer this split for other files or materials.
static func sail_profile(node_name:String, role:int)->int:
	if role!=Role.SAIL_CLOTH:return 0
	if node_name=="carrack_sails_sailbright":return 2
	if node_name in ["carrack_sails_sail","carrack_rigging_sailshade"]:return 1
	return 0

static func uses_source_skin(role:int, surface_format:int, original_has_texture:bool)->bool:
	return true if role==Role.LEGACY else ((surface_format & Mesh.ARRAY_FORMAT_TEX_UV)!=0 and original_has_texture)
static func uses_source_normals(role:int, surface_format:int)->bool:
	return true if role==Role.LEGACY else (surface_format & Mesh.ARRAY_FORMAT_NORMAL)!=0
static func source_tint(role:int,sample_skin:bool,original:Color,processed:Color)->Color:
	return processed if role==Role.LEGACY or sample_skin else original.srgb_to_linear()

