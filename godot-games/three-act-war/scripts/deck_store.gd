# Local deck drafts. The battle rules remain in Cards.validate().
extends RefCounted

const Cards = preload("res://scripts/cards.gd")
const PATHS = ["user://decks_a.cfg", "user://decks_b.cfg"]

# Allow an unfinished draft (e.g. over budget), but never unknown or
# foreign-faction cards, because the editor indexes the card dictionary.
static func _safe_decks(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false
	for faction in range(2):
		var deck: Variant = value[faction]
		if not deck is Array or deck.size() != 15:
			return false
		for id in deck:
			if not id is String or not Cards.CARDS.has(id):
				return false
			var owner: int = Cards.CARDS[id][0]
			if owner != faction and owner != Cards.NEUTRAL:
				return false
	return true

static func _read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section_key("deck", "cards"):
		return {}
	var generation: Variant = cfg.get_value("deck", "generation", -1)
	var data: Variant = cfg.get_value("deck", "cards", null)
	var faction: Variant = cfg.get_value("deck", "side", -1)
	if not generation is int or generation < 1 or not faction is int or faction not in [0, 1] or not _safe_decks(data):
		return {}
	return {"generation": generation, "decks": data, "side": faction}

static func load_draft(paths: Array = PATHS) -> Dictionary:
	var a := _read(paths[0])
	var b := _read(paths[1])
	if int(a.get("generation",0)) >= int(b.get("generation",0)):
		return a
	return b

# Alternate files, preserving the last usable generation if the next write
# is interrupted. Never delete or replace any other player files.
static func save_draft(data: Array, faction: int, paths: Array = PATHS) -> bool:
	if not _safe_decks(data) or faction not in [0,1]:
		return false
	var a := _read(paths[0])
	var b := _read(paths[1])
	var ga := int(a.get("generation", 0))
	var gb := int(b.get("generation", 0))
	var generation := maxi(ga, gb) + 1
	var path: String = paths[0] if ga <= gb else paths[1]
	var cfg := ConfigFile.new()
	cfg.set_value("deck", "generation", generation)
	cfg.set_value("deck", "cards", data)
	cfg.set_value("deck", "side", faction)
	if cfg.save(path) != OK:
		return false
	var verified := _read(path)
	return verified.get("generation",0) == generation and verified.get("decks",[]) == data and verified.get("side",-1) == faction
