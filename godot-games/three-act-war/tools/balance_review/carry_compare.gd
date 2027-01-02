extends SceneTree
const Cards = preload("res://scripts/cards_tactical_candidate.gd")
const Battle = preload("res://scripts/battle_leader_broad_candidate.gd")
const Candidate = preload("res://scripts/battle_carry_candidate.gd")
const SEED := 20270108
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

func phase_costs(deck: Array) -> Array:
	var c:=[0,0,0]
	for i in range(15):c[int(i/5)]+=int(Cards.CARDS[deck[i]][2])
	return c
func orders(deck:Array,faction:int,rng:RandomNumberGenerator)->Dictionary:
	var e:=deck.duplicate();var l:=deck.duplicate();var b:=deck.duplicate()
	var base:=phase_costs(deck)
	var min_late:int=base[1]+2*base[2]
	var max_late:int=min_late
	var min_spread:int=base.max()-base.min()
	for attempt in range(80):
		var a:=deck.duplicate()
		for i in range(14,0,-1):
			var x:=rng.randi_range(0,i);var t=a[i];a[i]=a[x];a[x]=t
		if Cards.validate(a,faction)!="":continue
		var c:=phase_costs(a)
		var weighted:int=c[1]+2*c[2]
		var spread:int=c.max()-c.min()
		if weighted<min_late:e=a.duplicate();min_late=weighted
		if weighted>max_late:l=a.duplicate();max_late=weighted
		if spread<min_spread:b=a.duplicate();min_spread=spread
	return {"early":e,"late":l,"balanced":b}
func _initialize() -> void:
	var cases:=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=SEED
	for budget in [75,80,85]:
		for i in range(N_PER):
			var h:=make_deck(0,budget,rng);var u:=make_deck(1,budget,rng)
			if h.is_empty() or u.is_empty():quit(1);return
			var idx:int=cases.size()
			cases.append([budget,orders(h,0,rng),orders(u,1,rng),HUMAN_LEADERS[idx%3],UNDEAD_LEADERS[int(idx/3)%3]])
	var modes:=[["balanced","balanced",0.20],["early","early",0.20],["early","late",0.20],["late","early",0.20],["late","late",0.20],["balanced","balanced",0.35],["early","early",0.35],["early","late",0.35],["late","early",0.35],["late","late",0.35]]
	var summaries:={}
	var rows:=[]
	var fails:=[]
	for mode in modes:
		var key:String=mode[0]+"__"+mode[1]+"__"+str(mode[2])
		var final:=[0,0,0]
		var majority:=[0,0,0]
		var first_loss:=[0,0]
		var come:=[0,0]
		var first2:=0
		var sum_h:=[0.0,0.0,0.0];var sum_u:=[0.0,0.0,0.0]
		var patterns:={}
		for row in cases:
			var h:Array=row[1][mode[0]];var u:Array=row[2][mode[1]]
			var hc:=phase_costs(h);var uc:=phase_costs(u)
			for i in range(3):sum_h[i]+=hc[i];sum_u[i]+=uc[i]
			var b:=Candidate.new();set_profile(b,row)
			b.test_human_support=true;b.test_leader_broad=true;b.test_revive_cost=3;b.test_revive_per_act_cap=3;b.test_cohesion_guard=0.15;b.test_carryover_fatigue=mode[2]
			if b.begin(h,u)!="":quit(1);return
			while not b.finished:b.step()
			var rr:Dictionary=b.result()
			final[side(rr.human,rr.undead)]+=1
			var acts:=[]
			for st in rr.stages:acts.append(side(st.human,st.undead))
			majority[side(acts.count(0),acts.count(1))]+=1
			var p:String=str(acts[0])+str(acts[1])+str(acts[2])
			patterns[p]=int(patterns.get(p,0))+1
			if acts[0]==acts[1] and acts[0]!=2:first2+=1
			if acts[0]==1:first_loss[0]+=1
			if acts[0]==0:first_loss[1]+=1
			if acts==[1,0,0]:come[0]+=1
			if acts==[0,1,1]:come[1]+=1
			if b.souls<0 or b.souls>20 or b.peak_units>80 or rr.seconds!=90.0 or b.test_revived_in_act.max()>3 or b.test_undead_hp_scale!=1.0 or b.test_undead_damage_scale!=1.0:fails.append({"mode":key,"budget":row[0]})
			rows.append({"mode":key,"budget":row[0],"h":h,"u":u,"h_leader":row[3],"u_leader":row[4],"act_winners":acts,"final_winner":side(rr.human,rr.undead),"h_phase_costs":hc,"u_phase_costs":uc})
		for i in range(3):sum_h[i]/=cases.size();sum_u[i]/=cases.size()
		summaries[key]={"final":final,"majority":majority,"first_two_decided":first2,"first_loss":first_loss,"comeback":come,"phase_cost_h":sum_h,"phase_cost_u":sum_u,"patterns":patterns}
	var f:=FileAccess.open("/tmp/triwar_link_review/carry_rows.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows));f.close()
	print(JSON.stringify({"seed":SEED,"cases":cases.size(),"summaries":summaries,"failures":fails}))
	quit(0 if fails.is_empty() else 1)
