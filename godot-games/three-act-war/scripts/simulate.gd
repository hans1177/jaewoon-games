# simulate.gd — 오프라인 전투 계산 및 기본 검증
extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")

func run_decks(human: Array, undead: Array) -> RefCounted:
	var battle = Battle.new()
	var error: String = battle.begin(human, undead)
	if error != "": printerr(error); return null
	while not battle.finished: battle.step()
	return battle

func _initialize() -> void:
	var battle = run_decks(Cards.HUMAN_DECK, Cards.UNDEAD_DECK)
	var replay = run_decks(Cards.HUMAN_DECK, Cards.UNDEAD_DECK)
	if battle == null or replay == null: quit(1); return
	var counts := {}
	var deploys := [0,0]
	for e in battle.events:
		counts[e.kind] = int(counts.get(e.kind,0)) + 1
		if e.kind == "deploy": deploys[e.side] += 1
	var invalid: Array = Cards.HUMAN_DECK.duplicate()
	invalid[0] = "bones"
	var swapped: Array = Cards.UNDEAD_DECK.duplicate()
	for i in range(5):
		var temp = swapped[i]
		swapped[i] = swapped[i+10]
		swapped[i+10] = temp
	var alternate = run_decks(Cards.HUMAN_DECK, swapped)
	var actual_acts:int=battle.stages.size()
	var terminal_ok:bool=actual_acts in [2,3] and (actual_acts==3 or (battle.result().match_points.max()==2 and battle.result().match_points.min()==0))
	var passed: bool = terminal_ok and battle.result().seconds == 30.0*actual_acts and deploys == [actual_acts*5,actual_acts*5] and battle.peak_units <= Battle.CAP and battle.events == replay.events and Cards.validate(invalid, Cards.HUMAN) != "" and Cards.validate([], Cards.HUMAN) != "" and int(counts.get("revive",0)) > 0 and int(counts.get("spell",0)) > 0 and alternate != null and alternate.stages != battle.stages
	print(JSON.stringify({"result":battle.result(),"counts":counts,"deploys":deploys,"alternate":alternate.result() if alternate != null else {},"checks_passed":passed}))
	quit(0 if passed else 1)
