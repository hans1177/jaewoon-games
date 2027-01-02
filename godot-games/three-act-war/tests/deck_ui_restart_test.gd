# Run only with an isolated Godot user data directory.
extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Store = preload("res://scripts/deck_store.gd")
func _initialize() -> void:
	if OS.get_environment("TRIWAR_ISOLATED_TEST") != "1":
		push_error("Run the restart test with isolated user data and TRIWAR_ISOLATED_TEST=1.")
		quit(2)
		return
	call_deferred("_run")
func _run() -> void:
	var ui = load("res://scenes/main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var ok: bool = ui.title_page.visible
	if "--write" in OS.get_cmdline_user_args():
		ui._switch_side(0)
		ui._select_slot(0)
		ui._begin_swap()
		ui._select_slot(1)
		ok = ok and Store.load_draft().get("decks",[]) == ui.decks
		ui._open_card_detail("sword","deck")
		ui._apply_detail_to_deck()
		ok = ok and ui.decks[0][1] == "sword" and Store.load_draft().get("decks",[]) == ui.decks
		ui._switch_side(1)
		ui._select_slot(0)
		ui.replace_button.pressed.emit()
		ok=ok and ui.catalog_replace_mode and ui.catalog_ids.has("morden") and not ui.catalog_ids.has("leon")
		ui.catalog_tiles[ui.catalog_ids.find("morden")].pressed.emit()
		ok = ok and not Cards.validate(ui.decks[1],1).is_empty()
	else:
		ok = ok and ui.decks[0][0] == "spear" and ui.decks[0][1] == "sword" and ui.decks[1][0] == "morden" and ui.side == 1
		ui._switch_side(0)
		ok = ok and ui.start_button.disabled and ui.detail.text.begins_with(tr("상대 덱"))
		ui._switch_side(1)
		ui._reset_deck()
		ok = ok and not ui.start_button.disabled and Store.load_draft().get("decks",[]) == ui.decks
	print("DECK_UI_RESTART=",ok)
	quit(0 if ok else 1)
