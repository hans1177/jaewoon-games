extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const SEED := 20270103
const N_PER := 200
func make_deck(faction: int, cost_target: int, rng: RandomNumberGenerator) -> Array:
	var pool := []
	for card in Cards.CARDS:
		var c: Array = Cards.CARDS[card]
		if int(c[0]) == faction or int(c[0]) == Cards.NEUTRAL:
			for i in range(1 if c[2] >= 7 else 2):
				pool.append(card)
	for attempt in range(10000):
		var a := pool.duplicate()
		for i in range(a.size()-1,0,-1):
			var j := rng.randi_range(0,i)
			var t = a[i]
			a[i] = a[j]
			a[j] = t
		a = a.slice(0,15)
		var cost := 0
		for card in a: cost += Cards.CARDS[card][2]
		if cost == cost_target and Cards.validate(a,faction) == "":
			return a
	return []
func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var strata := []
	var rows := []
	for budget in [75,80,85]:
		var wins := [0,0,0]
		var stage_gap := [0.0,0.0,0.0]
		var invalid := 0
		var max_peak := 0
		var usage := [{},{}]
		for i in range(N_PER):
			var h := make_deck(0,budget,rng)
			var u := make_deck(1,budget,rng)
			var b := Battle.new()
			if h.is_empty() or u.is_empty() or b.begin(h,u) != "":
				invalid += 1
				continue
			for side in range(2):
				for card in [h,u][side]:
					usage[side][card] = int(usage[side].get(card,0))+1
			while not b.finished: b.step()
			var rr: Dictionary = b.result()
			if rr.winner == "인간": wins[0]+=1
			elif rr.winner == "언데드": wins[1]+=1
			else: wins[2]+=1
			for j in range(3): stage_gap[j] += rr.stages[j].human-rr.stages[j].undead
			max_peak = maxi(max_peak,b.peak_units)
			rows.append({"budget":budget,"human":h,"undead":u,"winner":rr.winner,"scores":[rr.human,rr.undead]})
		for j in range(3): stage_gap[j] /= maxf(1.0,N_PER-invalid)
		strata.append({"budget":budget,"wins_h_u_tie":wins,"invalid":invalid,"avg_stage_h_minus_u":stage_gap,"usage":usage,"max_peak":max_peak})
	var f := FileAccess.open("/tmp/triwar_balance_check/equal_rows.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows)); f.close()
	print(JSON.stringify({"seed":SEED,"n_per":N_PER,"strata":strata}))
	quit(0)
