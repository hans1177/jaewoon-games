extends SceneTree
const Cards = preload("res://scripts/cards_tactical_candidate.gd")
const Battle = preload("res://scripts/battle_leader_broad_candidate.gd")
const Candidate = preload("res://scripts/battle_cohesion_candidate.gd")
const SEED := 20270106
const N_PER := 30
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


func set_profile(b, row: Array) -> void:
	b.test_order_speed=true
	b.test_human_links=true
	b.test_undead_links=true
	b.test_human_special=true
	b.test_leader_h=row[3]; b.test_leader_u=row[4]
func _initialize() -> void:
	var cases := []
	var rng:=RandomNumberGenerator.new()
	rng.seed=SEED
	for budget in [75,80,85]:
		for i in range(N_PER):
			var h:=make_deck(0,budget,rng)
			var u:=make_deck(1,budget,rng)
			if h.is_empty() or u.is_empty(): quit(1);return
			var idx:int=cases.size()
			cases.append([budget,h,u,HUMAN_LEADERS[idx%3],UNDEAD_LEADERS[int(idx/3)%3]])
	var modes:=["control","cohesion10","cohesion20","cohesion20_milder"]
	var summaries:={}
	var rows:=[]
	var fails:=[]
	var mismatches:=0
	for mode in modes:
		var wins:=[0,0,0]
		var act_wins:=[0,0,0]
		var first_two:=0
		var comeback:=[0,0]
		var first_loss:=[0,0]
		var revive_total:=0
		var effects:={}
		var matchup:={}
		var by_budget:={}
		for row in cases:
			var b:=Candidate.new();set_profile(b,row)
			b.test_human_support=true
			b.test_leader_broad=true
			b.test_revive_cost=4;b.test_revive_per_act_cap=2
			if mode=="cohesion20_milder":b.test_revive_cost=3;b.test_revive_per_act_cap=3
			if mode=="cohesion10":b.test_cohesion_guard=0.10
			if mode in ["cohesion20","cohesion20_milder"]:b.test_cohesion_guard=0.20
			if b.begin(row[1],row[2])!="":quit(1);return
			while not b.finished:b.step()
			var rr:Dictionary=b.result()
			var win:int=side(rr.human,rr.undead)
			wins[win]+=1
			var acts:=[]
			for st in rr.stages:acts.append(side(st.human,st.undead))
			act_wins[side(acts.count(0),acts.count(1))]+=1
			if acts[0]==acts[1] and acts[0]!=2:first_two+=1
			if acts[0]==1:first_loss[0]+=1
			if acts[0]==0:first_loss[1]+=1
			if acts==[1,0,0]:comeback[0]+=1
			if acts==[0,1,1]:comeback[1]+=1
			var key:String=row[3]+"__"+row[4]
			if not matchup.has(key):matchup[key]=[0,0,0]
			matchup[key][win]+=1
			if not by_budget.has(row[0]):by_budget[row[0]]=[0,0,0]
			by_budget[row[0]][win]+=1
			var active:=[0,0]
			var deploy:=[0,0]
			for e in b.events:
				if e.kind=="revive":revive_total+=1
				if e.kind=="leader_active":active[e.side]+=1
				if e.kind=="deploy":deploy[e.side]+=1
				if e.kind in ["spell","shield_cover","sword_cooperate","soul_collected","morden_group_revive","leader_passive_heal","cohesion_guard"]:effects[e.kind]=int(effects.get(e.kind,0))+1
			if active[0]>1 or active[1]>1 or b.souls<0 or b.souls>20 or b.peak_units>80 or deploy!=[15,15] or rr.seconds!=90.0 or b.test_undead_hp_scale!=1.0 or b.test_undead_damage_scale!=1.0 or b.test_revived_in_act.max()>b.test_revive_per_act_cap:
				fails.append({"mode":mode,"row":row})
			if mode=="control":
				var a:=Battle.new();set_profile(a,row);a.test_human_support=true;a.test_leader_broad=true;a.test_revive_cost=4;a.test_revive_per_act_cap=2;a.begin(row[1],row[2])
				while not a.finished:a.step()
				if a.result()!=rr or a.events!=b.events:mismatches+=1
			rows.append({"mode":mode,"budget":row[0],"h_leader":row[3],"u_leader":row[4],"h":row[1],"u":row[2],"winner":win,"acts":acts})
		summaries[mode]={"wins":wins,"act_wins":act_wins,"first_two_decided":first_two,"first_loss_h_u":first_loss,"comeback_h_u":comeback,"revive_total":revive_total,"effects":effects,"matchup":matchup,"by_budget":by_budget}
	var f:=FileAccess.open("/tmp/triwar_link_review/cohesion_rows.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	print(JSON.stringify({"seed":SEED,"cases":cases.size(),"summaries":summaries,"invariant_failures":fails,"control_mismatch":mismatches}))
	quit(0 if fails.is_empty() and mismatches==0 else 1)
