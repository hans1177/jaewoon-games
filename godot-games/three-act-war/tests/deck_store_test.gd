extends SceneTree
const Store = preload("res://scripts/deck_store.gd")
const Cards = preload("res://scripts/cards.gd")
func _initialize() -> void:
	var paths = ["user://test_draft_a.cfg","user://test_draft_b.cfg"]
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var decks: Array = [Cards.HUMAN_DECK.duplicate(), Cards.UNDEAD_DECK.duplicate()]
	var ok := Store.load_draft(paths).is_empty()
	ok = ok and Store.save_draft(decks,0,paths)
	var first := decks.duplicate(true)
	decks[0][0] = "leon" # invalid budget/duplicate draft must remain editable
	ok = ok and not Cards.validate(decks[0],0).is_empty()
	ok = ok and Store.save_draft(decks,1,paths)
	var latest := Store.load_draft(paths)
	ok = ok and latest.decks == decks and latest.side == 1
	var bad := decks.duplicate(true)
	bad[1][0] = "shield"
	ok = ok and not Store.save_draft(bad,1,paths)
	var f := FileAccess.open(paths[1], FileAccess.WRITE)
	f.store_line("corrupted partial write")
	f.close()
	var recovered := Store.load_draft(paths)
	ok = ok and recovered.decks == first and recovered.side == 0
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("DECK_STORE_DRAFT_RECOVERY=",ok)
	quit(0 if ok else 1)
