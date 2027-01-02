extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const Candidate = preload("res://scripts/battle_candidate.gd")
const SEED := 20270103
const N_PER := 50
const MODES := ["baseline_control","order_only","human_links","both_links","both_links_power_sensitivity"]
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
func side(h: float,u: float) -> int:
	return 0 if h>u else (1 if u>h else 2)
func _initialize() -> void:
	var cases := []
	var rng := RandomNumberGenerator.new()
	rng.seed=SEED
	for budget in [75,80,85]:
		for i in range(N_PER):
			var h := make_deck(0,budget,rng)
			var u := make_deck(1,budget,rng)
			if h.is_empty() or u.is_empty():
				printerr("deck generation failed"); quit(1); return
			cases.append([budget,h,u])
	var totals: Dictionary = {}
	var invariants: Array = []
	var rows := []
	for mode in MODES:
		var by_budget := {}
		var effect_counts := {}
		var total_wins := [0,0,0]
		var stage_wins := [0,0,0]
		var comebacks := [0,0]
		var first2 := 0
		var compare_mismatch := 0
		for row in cases:
			var b := Candidate.new()
			b.test_order_speed = mode!="baseline_control"
			b.test_human_links = mode in ["human_links","both_links","both_links_power_sensitivity"]
			b.test_undead_links = mode in ["both_links","both_links_power_sensitivity"]
			if mode=="both_links_power_sensitivity":
				b.test_undead_hp_scale = 0.9
				b.test_undead_damage_scale = 0.9
			if b.begin(row[1],row[2])!="":
				printerr("candidate begin failed"); quit(1); return
			while not b.finished: b.step()
			var result: Dictionary = b.result()
			var win: int = side(result.human,result.undead)
			total_wins[win]+=1
			if not by_budget.has(row[0]): by_budget[row[0]]=[0,0,0]
			by_budget[row[0]][win]+=1
			var act_w: Array = []
			for stage in result.stages: act_w.append(side(stage.human,stage.undead))
			var count_h: int = act_w.count(0)
			var count_u: int = act_w.count(1)
			stage_wins[side(count_h,count_u)]+=1
			if act_w[0] == act_w[1] and act_w[0] != 2: first2+=1
			if act_w == [1,0,0]: comebacks[0]+=1
			if act_w == [0,1,1]: comebacks[1]+=1
			var deploys := [0,0]
			var morden_count:=0
			for e in b.events:
				if e.kind=="deploy": deploys[e.side]+=1
				if e.kind=="morden_group_revive": morden_count+=1
				if e.kind in ["sword_cooperate","shield_cover","soul_collected","morden_group_revive","revive","heal","spell","expire"]:
					effect_counts[e.kind]=int(effect_counts.get(e.kind,0))+1
			if b.souls<0 or b.souls>20 or b.peak_units>80 or morden_count>1 or deploys!=[15,15] or result.seconds!=90.0:
				invariants.append({"mode":mode,"case":row[0],"souls":b.souls,"peak":b.peak_units,"morden":morden_count,"deploys":deploys,"seconds":result.seconds})
			if mode=="baseline_control":
				var a:=Battle.new()
				a.begin(row[1],row[2])
				while not a.finished:a.step()
				if a.result()!=result or a.events!=b.events: compare_mismatch+=1
			rows.append({"mode":mode,"budget":row[0],"human":row[1],"undead":row[2],"winner":win,"acts":act_w,"scores":[result.human,result.undead]})
		totals[mode]={"final_wins_h_u_tie":total_wins,"stage_2of3_h_u_tie":stage_wins,"first_two_decided":first2,"comeback_h_u":comebacks,"by_budget":by_budget,"effects":effect_counts,"exact_control_mismatch":compare_mismatch}
	var f := FileAccess.open("/tmp/triwar_link_review/compare_rows.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	print(JSON.stringify({"seed":SEED,"pairs":cases.size(),"modes":totals,"invariant_failures":invariants}))
	quit(0 if invariants.is_empty() and totals["baseline_control"]["exact_control_mismatch"]==0 else 1)
