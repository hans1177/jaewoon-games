extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const SEED := 20270102
const N := 1000
func shuffle_valid(base: Array, faction: int, rng: RandomNumberGenerator) -> Array:
	for attempts in range(1000):
		var a := base.duplicate()
		for i in range(a.size()-1,0,-1):
			var z := rng.randi_range(0,i)
			var t = a[i]
			a[i] = a[z]
			a[z] = t
		if Cards.validate(a,faction) == "":
			return a
	return []
func cost(deck: Array) -> int:
	var c := 0
	for id in deck: c += Cards.CARDS[id][2]
	return c
func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var wins := [0,0,0]
	var stages := [0.0,0.0,0.0]
	var events_by_side := [{},{}]
	var invalid := 0
	var max_peak := 0
	var rows := []
	for i in range(N):
		var h := shuffle_valid(Cards.HUMAN_DECK,0,rng)
		var u := shuffle_valid(Cards.UNDEAD_DECK,1,rng)
		var b := Battle.new()
		if h.is_empty() or u.is_empty() or b.begin(h,u) != "":
			invalid += 1
			continue
		while not b.finished: b.step()
		var res: Dictionary = b.result()
		if res.winner == "인간": wins[0] += 1
		elif res.winner == "언데드": wins[1] += 1
		else: wins[2] += 1
		for j in range(3): stages[j] += res.stages[j].human-res.stages[j].undead
		for e in b.events:
			if e.kind in ["spell","revive","expire","heal","death"]:
				var t: Dictionary = events_by_side[e.side]
				t[e.kind] = int(t.get(e.kind,0))+1
		max_peak = maxi(max_peak,b.peak_units)
		rows.append({"human":h,"undead":u,"result":res.winner,"scores":[res.human,res.undead],"stages":res.stages})
	for i in range(3): stages[i] /= float(N-invalid)
	var f := FileAccess.open("/tmp/triwar_balance_check/baseline_rows.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print(JSON.stringify({"seed":SEED,"games":N,"invalid":invalid,"wins_h_u_tie":wins,"avg_stage_h_minus_u":stages,"event_counts_by_side":events_by_side,"human_cost":cost(Cards.HUMAN_DECK),"undead_cost":cost(Cards.UNDEAD_DECK),"max_peak":max_peak}))
	quit(0)
