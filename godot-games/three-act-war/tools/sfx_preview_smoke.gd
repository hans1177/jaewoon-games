# Native Godot 4.3 test using the game's main scene, real UI and battle engine.
# Run: godot --headless --path . --script res://tools/sfx_preview_smoke.gd
extends SceneTree
const Battle = preload("res://scripts/battle.gd")
const Cards = preload("res://scripts/cards.gd")
const Preview = preload("res://scripts/sfx_preview.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	print("SFX_CHECK ", label, "=", condition)
	if not condition: failures += 1

func _run() -> void:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.title_start.pressed.emit()
	var waits := 0
	while app.loading and waits < 1000:
		await process_frame
		waits += 1
	check(not app.loading and app.load_failed.is_empty(), "real title/loading")
	if app.current_locale == "ko":
		app.lobby_battle.pressed.emit()
	else:
		app.faction_buttons[0].pressed.emit()
		app.start_button.pressed.emit()
	app.set_process(false)
	var v = app.sfx_preview
	check(app.running and app.battle_page.visible and not v.enabled, "normal start default OFF")
	app._process(0.25)
	check(app.battle.events.size() > 0 and app.event_cursor == app.battle.events.size() and not v.player.playing, "muted real events consumed")
	app.controls_button.pressed.emit()
	app.battle_deck_tabs[0].pressed.emit()
	await process_frame
	check(app.sfx_button.visible and app.get_viewport_rect().encloses(app.sfx_button.get_global_rect()), "toggle in expanded HUD bounds")
	check(app.get_viewport_rect().encloses(app.battle_command_rail.get_global_rect()), "expanded command rail fits")
	app.sfx_button.pressed.emit()
	check(v.enabled and not v.player.playing, "ON does not replay events")
	for i in range(150):
		app._process(0.25)
		if v.player.playing: break
	check(v.player.playing and v.player.stream != null, "real main event plays")
	await create_timer(0.09).timeout
	check(v.player.get_stream_playback() != null and v.player.get_playback_position() > 0.0, "audio playback advances")
	app.pause_button.pressed.emit()
	check(app.paused and not v.player.playing, "pause stops effect")
	app.pause_button.pressed.emit()
	app.sfx_button.pressed.emit()
	check(not v.enabled and not v.player.playing, "OFF stops effect")
	for i in range(360):
		if app.running: app._process(0.25)
	check(app.battle.finished and app.results_page.visible and not v.player.playing, "real 90s result stops effect")
	var expected = Battle.new()
	expected.begin(app.decks[0], app.decks[1])
	while not expected.finished: expected.step()
	check(expected.result() == app.battle.result() and expected.events == app.battle.events, "combat outcome and event log unchanged")
	# Collect actual generated engine events. Alternate valid deck makes cleanse
	# present in act 1 so the existing mist can trigger it.
	var samples := {}
	for b in [expected, _cleanse_match(), _heal_match()]:
		for e in b.events:
			var c: Dictionary = v._candidate(e)
			if not c.is_empty() and not samples.has(c.key): samples[c.key] = e
	print("REAL_EVENT_KEYS=", samples.keys())
	check(samples.size() == Preview.CLIPS.size(), "all ten SFX map to real engine events")
	v.set_enabled(true)
	for key in Preview.CLIPS:
		if not samples.has(key): continue
		v.reset_battle()
		v.offer([samples[key]], 0)
		check(v.player.playing and v.player.stream.resource_path.ends_with("/" + key + ".ogg"), "mapped " + key)
		# Repeated same event cannot overlap or restart the current sound.
		var audible: AudioStream = v.player.stream
		v.offer([samples[key]], 0)
		check(v.player.stream == audible and v.player.max_polyphony == 1, "single player " + key)
		v.stop_fx()
		v.offer([samples[key]], 0)
		check(not v.player.playing, "wall-clock throttle " + key)
	if samples.has("metal_hit") and samples.has("bless"):
		v.reset_battle()
		v.offer([samples["metal_hit"]],0)
		v.offer([samples["bless"]],0)
		check(v.player.playing and v.current_priority == 3 and v.player.stream.resource_path.ends_with("/bless.ogg"), "real shield spell supersedes impact")
		v.offer([samples["metal_hit"]],0)
		check(v.player.stream.resource_path.ends_with("/bless.ogg"), "hit cannot interrupt special")
	v.reset_battle()
	v.offer([{"kind":"spawn","side":0,"card":"shield","tick":0},{"kind":"deploy","side":0,"card":"shield","tick":0},{"kind":"expire","side":0,"card":"bless","tick":2},{"kind":"death","side":1,"card":"bones","tick":3},{"kind":"block","side":0,"card":"shield","tick":4}],0)
	check(not v.player.playing, "no duplicate spawn or nonexistent block trigger")
	app._reset_battle()
	check(not v.player.playing and v.current_priority == 0 and v.last_side == -1 and app.deck_page.visible and app.event_cursor == 0, "reset clears effect state")
	print("SFX_PREVIEW_FAILURES=", failures)
	quit(0 if failures == 0 else 1)

func _cleanse_match() -> RefCounted:
	var b = Battle.new()
	var h: Array = Cards.HUMAN_DECK.duplicate()
	h[3] = "cleanse"
	h[9] = "bless"
	check(b.begin(h, Cards.UNDEAD_DECK.duplicate()) == "", "legal cleanse test deck")
	while not b.finished: b.step()
	return b

func _heal_match() -> RefCounted:
	var b = Battle.new()
	var h := ["spear","fire","bless","archer","paladin","leon","cavalry","priest","cleanse","shield","shield","order","standard","royal","sword"]
	var u := ["lich","knight","bone_shield","bones","bone_archer","mist","revive","revive","soul","bones","ghoul","zombie","morden","necromancer","fire"]
	check(b.begin(h,u) == "", "legal healing test decks")
	while not b.finished: b.step()
	return b
