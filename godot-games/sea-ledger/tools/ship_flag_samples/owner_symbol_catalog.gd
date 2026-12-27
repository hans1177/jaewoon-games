extends RefCounted
## Shared source-only owner-symbol catalog for opt-in review only.
## Existing 9 regional art and final six provisional V2 assets #22393.
## Creative regional emblems, never a claim of historical maritime flags.
## Do not choose by ship type, nearest port or default country.
const PINS := {
    "china": "97a74b2c6d3d45dc8f57d99abbd7e75dc22afcbb29ad8d62cede3e87b92f665d",
    "denmark": "cf5efb8fa53c3957bb2bfdd26727c6836a7d6cfe458f45d417f33bff1184f40a",
    "england": "3e430bd93bbe945938787986ba5c0a1e740411f1f152d22f674f1e145fce88e0",
    "france": "484f8176f28bf57a66943af2e7a5d60d44f7da4b325948ba6509b5c733d4081e",
    "japan": "8c5bd856f0cfef67ff0009d2deea2ecfc6c118e10106864b482c0f8ff94e3b49",
    "korea": "2a59446d90c5954cc6f7e7d45f83ade835ab589d91f23bb7c9d5740074e6460d",
    "malabar": "1bb2327f614cbeecaa63084bea2885e087fa3c9be2026e17e1390f8c09141c84",
    "netherlands": "2e2aa2714e9ff68773f2177250cc7e4a80e535cdf35f5c3110a58f16b6813e49",
    "new_spain": "0e3c92679f33383021cbad1fa60720887f6bcf9760a538b4215c768b036e4625",
    "ottoman": "fe470b5c18cabe6b5b3f983ef2f623337ed68c4c3dea0824c85b2070e74ed96a",
    "portugal": "ca174833278e8d7735200284d1d4b0a2be88a91dece4e239db7ae286ff253a8b",
    "spain": "4684fadbab7a64cbd0c38cfe935124ee4de4d4760adf6867e857af18e21f5329",
    "swahili": "50284463405658d71793469648380ef371ea285b59bb02295dec6bb24e26df48",
    "sweden": "061394faf1e82a71b5c0aa5659321058d30968e1f3804e5a1898c56e48bc4c55",
    "venice": "6bfbf9721603ac14e0641882cddbc33f368df00eafeedc417349a3a33bd814af",
}
static func texture_for_owner(owner_nation: String, is_player_owner: bool) -> Texture2D:
    if not is_player_owner or not PINS.has(owner_nation):
        return null
    var path := "res://assets/ui/flags/%s.png" % owner_nation
    if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != PINS[owner_nation]:
        return null
    if not ResourceLoader.exists(path):
        return null
    var tex := load(path) as Texture2D
    if tex == null or tex.get_width() != 480 or tex.get_height() != 320:
        return null
    return tex

## Supply the actual GameState singleton from an already verified player vessel
## caller; this helper does not infer vessel ownership or mutate the state.
static func texture_for_player_state(state: Object, is_player_owner: bool) -> Texture2D:
    if not is_player_owner or state == null:
        return null
    var props: Dictionary = {}
    for p in state.get_property_list():
        props[p.name] = true
    if not props.has("nation_id") or not props.has("data"):
        return null
    var oid: Variant = state.get("nation_id")
    var data: Variant = state.get("data")
    if typeof(oid) != TYPE_STRING or typeof(data) != TYPE_DICTIONARY:
        return null
    var nations: Variant = data.get("Nations")
    if typeof(nations) != TYPE_DICTIONARY or not nations.has(oid):
        return null
    return texture_for_owner(oid, true)
