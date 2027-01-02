extends SceneTree
const Cards = preload("res://scripts/cards.gd")
const Battle = preload("res://scripts/battle.gd")
const Candidate = preload("res://scripts/battle_tactical_candidate.gd")
const TacticCards = preload("res://scripts/cards_tactical_candidate.gd")
const SEED := 20270103
const N_PER := 10
const HUMAN_LEADERS := ["marshal","ironwall","high_priest"]
const UNDEAD_LEADERS := ["immortal","arch_necro","plague"]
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
			if h.is_empty() or u.is_empty(): quit(1); return
			cases.append([budget,h,u])
	var results := {}
	var fails := []
	var rows := []
	var control_mismatch:=0
	for row in cases:
		var b := Candidate.new()
		var a := Battle.new()
		b.begin(row[1],row[2]);a.begin(row[1],row[2])
		while not b.finished:b.step()
		while not a.finished:a.step()
		if a.result()!=b.result() or a.events!=b.events:control_mismatch+=1
	for mode in ["existing_specials","human_substitutions","both_substitutions"]:
		var mode_summary := {}
		var total := [0,0,0]
		var active_counts := {}
		var tactic_counts := {}
		for hl in HUMAN_LEADERS:
			for ul in UNDEAD_LEADERS:
				var outcome := [0,0,0]
				var majority := [0,0,0]
				var first2 := 0
				var comebacks := [0,0]
				for row in cases:
					var b:=Candidate.new()
					b.test_order_speed=true
					b.test_human_links=true
					b.test_undead_links=true
					b.test_leader_h=hl; b.test_leader_u=ul
					b.test_human_special = true
					var h_deck: Array = row[1].duplicate()
					var u_deck: Array = row[2].duplicate()
					if mode != "existing_specials":
						for i in range(15):
							h_deck[i] = {"bless":"ironwall_formation","order":"kings_command","cleanse":"emergency_healing"}.get(h_deck[i],h_deck[i])
					if mode == "both_substitutions":
						for i in range(15):
							u_deck[i] = {"mist":"soul_shield","revive":"death_pact","cleanse":"life_drain"}.get(u_deck[i],u_deck[i])
					if b.begin(h_deck,u_deck)!="": 
						printerr("substitution invalid");quit(1);return
					while not b.finished:b.step()
					var rr:Dictionary=b.result()
					var win:=side(rr.human,rr.undead)
					outcome[win]+=1; total[win]+=1
					var acts: Array=[]
					for st in rr.stages:acts.append(side(st.human,st.undead))
					majority[side(acts.count(0),acts.count(1))]+=1
					if acts[0]==acts[1] and acts[0]!=2:first2+=1
					if acts==[1,0,0]:comebacks[0]+=1
					if acts==[0,1,1]:comebacks[1]+=1
					var active_per_side := [0,0]
					var deploys := [0,0]
					for e in b.events:
						if e.kind=="deploy":deploys[e.side]+=1
						if e.kind=="spell": tactic_counts[e.card]=int(tactic_counts.get(e.card,0))+1
						if e.kind=="leader_active":
							active_per_side[e.side]+=1
							active_counts[e.card]=int(active_counts.get(e.card,0))+1
					if active_per_side[0]>1 or active_per_side[1]>1 or b.souls<0 or b.souls>20 or b.peak_units>80 or rr.seconds!=90.0 or deploys!=[15,15] or b.test_undead_damage_scale!=1.0 or b.test_undead_hp_scale!=1.0:
						fails.append({"mode":mode,"h":hl,"u":ul,"active":active_per_side})
					rows.append({"mode":mode,"h_leader":hl,"u_leader":ul,"budget":row[0],"h":h_deck,"u":u_deck,"winner":win,"acts":acts})
				mode_summary[hl+"__"+ul]={"final_h_u_tie":outcome,"stage_h_u_tie":majority,"first2":first2,"comeback_h_u":comebacks}
		results[mode]={"pairs":cases.size()*9,"total_h_u_tie":total,"matchups":mode_summary,"leader_active_counts":active_counts,"spell_counts":tactic_counts}
	var f:=FileAccess.open("/tmp/triwar_link_review/tactical_rows.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows)); f.close()
	print(JSON.stringify({"seed":SEED,"deck_pairs":cases.size(),"control_mismatch":control_mismatch,"failures":fails,"results":results}))
	quit(0 if fails.is_empty() and control_mismatch==0 else 1)
