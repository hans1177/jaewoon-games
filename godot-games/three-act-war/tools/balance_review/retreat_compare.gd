extends SceneTree
const Cards = preload("res://scripts/cards_tactical_candidate.gd")
const Battle = preload("res://scripts/battle_cohesion_candidate.gd")
const Candidate = preload("res://scripts/battle_retreat_candidate.gd")
const RetreatCards = preload("res://scripts/cards_retreat_candidate.gd")
const SEED := 20270109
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


func slot_for(deck:Array,faction:int)->int:
	for i in range(5):
		if deck[i] in ["cleanse","emergency_healing","life_drain"]:
			var a:=deck.duplicate();a[i]="tactical_retreat"
			if RetreatCards.validate(a,faction)=="":return i
	return -1
func choose_order(faction:int,budget:int,late:bool,rng:RandomNumberGenerator)->Array:
	for attempt in range(100):
		var deck:=make_deck(faction,budget,rng)
		if deck.is_empty():continue
		var best:=[]
		var best_score:int=-9999 if late else 9999
		for j in range(60):
			var a:=deck.duplicate()
			for i in range(14,0,-1):
				var idx:=rng.randi_range(0,i);var v=a[i];a[i]=a[idx];a[idx]=v
			if Cards.validate(a,faction)!="" or slot_for(a,faction)<0:continue
			var sc:int=0
			for k in range(15):sc+=int(Cards.CARDS[a[k]][2])*int(k/5)
			if (late and sc>best_score) or (not late and sc<best_score):best=a.duplicate();best_score=sc
		if not best.is_empty():return best
	return []
func _initialize()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=SEED
	var cases:=[]
	for budget in [75,80,85]:
		for i in range(N_PER):
			var human_late:bool=cases.size()%2==0
			var h:=choose_order(0,budget,human_late,rng);var u:=choose_order(1,budget,not human_late,rng)
			if h.is_empty() or u.is_empty():printerr("no legal matched retreat deck");quit(1);return
			var idx:int=cases.size()
			cases.append([budget,h,u,HUMAN_LEADERS[idx%3],UNDEAD_LEADERS[int(idx/3)%3],slot_for(h,0),slot_for(u,1),"human_late" if human_late else "undead_late"])
	var summaries:={}
	var rows:=[]
	var failures:=[]
	var control_mismatch:=0
	for mode in ["control","human_retreat","undead_retreat","both_retreat"]:
		var final:=[0,0,0];var majority:=[0,0,0];var first_loss:=[0,0];var comeback:=[0,0];var first2:=0
		var active:=[0,0];var withdraw_count:=[0,0];var return_count:=[0,0]
		var by_strategy:={}
		for row in cases:
			var h:Array=row[1].duplicate();var u:Array=row[2].duplicate()
			if mode in ["human_retreat","both_retreat"]:h[row[5]]="tactical_retreat"
			if mode in ["undead_retreat","both_retreat"]:u[row[6]]="tactical_retreat"
			var b:=Candidate.new();set_profile(b,row)
			b.test_human_support=true;b.test_leader_broad=true;b.test_revive_cost=3;b.test_revive_per_act_cap=3;b.test_cohesion_guard=0.15
			if b.begin(h,u)!="":printerr("invalid retreat deck");quit(1);return
			while not b.finished:b.step()
			var rr:Dictionary=b.result()
			var win:int=side(rr.human,rr.undead);final[win]+=1
			var acts:=[]
			for st in rr.stages:acts.append(side(st.human,st.undead))
			majority[side(acts.count(0),acts.count(1))]+=1
			if acts[0]==acts[1] and acts[0]!=2:first2+=1
			if acts[0]==1:first_loss[0]+=1
			if acts[0]==0:first_loss[1]+=1
			if acts==[1,0,0]:comeback[0]+=1
			if acts==[0,1,1]:comeback[1]+=1
			if not by_strategy.has(row[7]):by_strategy[row[7]]={"final":[0,0,0],"majority":[0,0,0],"comeback":[0,0]}
			by_strategy[row[7]]["final"][win]+=1
			by_strategy[row[7]]["majority"][side(acts.count(0),acts.count(1))]+=1
			if acts==[1,0,0]:by_strategy[row[7]]["comeback"][0]+=1
			if acts==[0,1,1]:by_strategy[row[7]]["comeback"][1]+=1
			var w:=[0,0];var ret:=[0,0];var deploy:=[0,0];var flash:=[0,0]
			for e in b.events:
				if e.kind=="deploy":deploy[e.side]+=1
				if e.kind=="spell" and e.card=="tactical_retreat":flash[e.side]+=1
				if e.kind=="retreat_withdraw":w[e.side]+=1
				if e.kind=="retreat_return":ret[e.side]+=1
			for i in range(2):active[i]+=flash[i];withdraw_count[i]+=w[i];return_count[i]+=ret[i]
			var ids:={}
			for unit in b.units:ids[unit.id]=true
			if w!=ret or b.withdrawn.size()!=0 or b.retreated_ids.size()!=w[0]+w[1] or ids.size()!=b.units.size() or b.retreat_peak_total>80 or b.souls<0 or b.souls>20 or deploy!=[15,15] or rr.seconds!=90.0:
				failures.append({"mode":mode,"w":w,"return":ret,"withdrawn":b.withdrawn.size(),"peak":b.retreat_peak_total})
			if mode=="control":
				var a:=Battle.new();set_profile(a,row);a.test_human_support=true;a.test_leader_broad=true;a.test_revive_cost=3;a.test_revive_per_act_cap=3;a.test_cohesion_guard=0.15
				a.begin(h,u)
				while not a.finished:a.step()
				if a.result()!=rr or a.events!=b.events:control_mismatch+=1
			rows.append({"mode":mode,"budget":row[0],"h":h,"u":u,"strategy":row[7],"winner":win,"acts":acts,"withdraw":w,"return":ret})
		summaries[mode]={"final":final,"majority":majority,"first_loss":first_loss,"comeback":comeback,"first_two_decided":first2,"retreat_cast":active,"withdraw":withdraw_count,"returned":return_count,"by_strategy":by_strategy}
	var f:=FileAccess.open("/tmp/triwar_link_review/retreat_rows.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows));f.close()
	print(JSON.stringify({"seed":SEED,"cases":cases.size(),"control_mismatch":control_mismatch,"failures":failures,"summaries":summaries}))
	quit(0 if failures.is_empty() and control_mismatch==0 else 1)
