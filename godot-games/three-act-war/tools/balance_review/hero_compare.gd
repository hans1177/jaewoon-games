extends SceneTree
const Cards=preload("res://scripts/cards_retreat_candidate.gd")
const Parent=preload("res://scripts/battle_affinity_candidate.gd")
const Candidate=preload("res://scripts/battle_hero_candidate.gd")
const SEED:=20270111
const N_PER:=15
const H_LEADERS:=["marshal","ironwall","high_priest"]
const U_LEADERS:=["immortal","arch_necro","plague"]

func shuffle_deck(faction:int,budget:int,rng:RandomNumberGenerator)->Array:
	var pool:=[]
	for id in Cards.CARDS:
		var c:Array=Cards.CARDS[id]
		if int(c[0])==faction or int(c[0])==Cards.NEUTRAL:
			for i in range(1 if int(c[2])>=7 else 2):pool.append(id)
	for attempt in range(10000):
		var a:=pool.duplicate()
		for i in range(a.size()-1,0,-1):
			var j:=rng.randi_range(0,i);var t=a[i];a[i]=a[j];a[j]=t
		a=a.slice(0,15)
		var cost:=0
		for id in a:cost+=int(Cards.CARDS[id][2])
		if cost==budget and Cards.validate(a,faction)=="" and ("leon" if faction==0 else "morden") in a:return a
	return []
func phase_cost(deck:Array)->Array:
	var c:=[0,0,0]
	for i in range(15):c[int(i/5)]+=int(Cards.CARDS[deck[i]][2])
	return c
func nohero(deck:Array,faction:int)->Array:
	var hero:String="leon" if faction==0 else "morden"
	var index:int=deck.find(hero)
	if index<0:return []
	var before:=phase_cost(deck)
	var best:=[]
	var best_gap:int=999
	for id in Cards.CARDS:
		var c:Array=Cards.CARDS[id]
		if id==hero or int(c[0])!=faction or int(c[4])<=0 or int(c[2])>=10:continue
		var diff:int=10-int(c[2])
		for j in range(15):
			if j==index:continue
			var old:Array=Cards.CARDS[deck[j]]
			for k in Cards.CARDS:
				var newc:Array=Cards.CARDS[k]
				if k==hero or int(newc[0]) not in [faction,Cards.NEUTRAL]:continue
				if (int(newc[4])>0)!=(int(old[4])>0):continue
				if int(newc[2])!=int(old[2])+diff:continue
				var a:=deck.duplicate();a[index]=id;a[j]=k
				if Cards.validate(a,faction)!="":continue
				var now:=phase_cost(a);var gap:int=0
				for q in range(3):gap+=absi(now[q]-before[q])
				if gap<best_gap:best=a;best_gap=gap
				if gap==0:return best
	return best
func placement(deck:Array,faction:int,act:int)->Array:
	var a:=deck.duplicate()
	var hero:String="leon" if faction==0 else "morden"
	var index:int=a.find(hero)
	if index<0 or int(index/5)==act:return a
	var target:int=-1
	var best:int=999
	for i in range(act*5,act*5+5):
		if int(Cards.CARDS[a[i]][4])<=0:continue
		var gap:int=absi(10-int(Cards.CARDS[a[i]][2]))
		if gap<best:best=gap;target=i
	if target<0:return []
	a[index]=a[target];a[target]=hero
	return a
func side(h:float,u:float)->int:return 0 if h>u else (1 if u>h else 2)
func settings(b,row:Array)->void:
	b.test_order_speed=true;b.test_human_links=true;b.test_undead_links=true;b.test_human_special=true
	b.test_leader_h=row[5];b.test_leader_u=row[6];b.test_human_support=true;b.test_leader_broad=true;b.test_revive_cost=3;b.test_revive_per_act_cap=3;b.test_cohesion_guard=0.15;b.test_leader_affinity=true
func _initialize()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=SEED
	var cases:=[]
	for budget in [70,75,80]:
		var attempts:=0
		while cases.size()<(int((budget-70)/5)+1)*N_PER:
			attempts+=1
			if attempts>2000:printerr("insufficient matched case budget="+str(budget)+" n="+str(cases.size()));quit(1);return
			var h:=shuffle_deck(0,budget,rng);var u:=shuffle_deck(1,budget,rng)
			if h.is_empty() or u.is_empty():continue
			var hn:=nohero(h,0);var un:=nohero(u,1)
			if hn.is_empty() or un.is_empty():continue
			var idx:int=cases.size()
			cases.append([budget,h,u,hn,un,H_LEADERS[idx%3],U_LEADERS[int(idx/3)%3]])
	var modes:=["control_both","chain_both","human_nohero","undead_nohero","neither","early_early","late_late","early_late","late_early"]
	var totals:={};var failures:=[];var rows:=[];var regression:=0
	var phase_matched:=[0,0]
	for row in cases:
		if phase_cost(row[1])==phase_cost(row[3]):phase_matched[0]+=1
		if phase_cost(row[2])==phase_cost(row[4]):phase_matched[1]+=1
	for mode in modes:
		var wins:=[0,0,0];var majority:=[0,0,0];var chain:=0;var morden:=0;var first2:=0;var comeback:=[0,0]
		for row in cases:
			var h:Array=row[1];var u:Array=row[2]
			if mode in ["human_nohero","neither"]:h=row[3]
			if mode in ["undead_nohero","neither"]:u=row[4]
			if mode in ["early_early","early_late"]:h=placement(h,0,0)
			if mode in ["late_late","late_early"]:h=placement(h,0,2)
			if mode in ["early_early","late_early"]:u=placement(u,1,0)
			if mode in ["late_late","early_late"]:u=placement(u,1,2)
			var b:=Candidate.new();settings(b,row);b.test_leon_chain=mode!="control_both"
			if b.begin(h,u)!="":quit(1);return
			while not b.finished:b.step()
			var rr:Dictionary=b.result()
			wins[side(rr.human,rr.undead)]+=1
			var acts:=[]
			for s in rr.stages:acts.append(side(s.human,s.undead))
			majority[side(acts.count(0),acts.count(1))]+=1
			if acts[0]==acts[1] and acts[0]!=2:first2+=1
			if acts==[1,0,0]:comeback[0]+=1
			if acts==[0,1,1]:comeback[1]+=1
			var leon_count:=0;var morden_count:=0;var deploy:=[0,0]
			for e in b.events:
				if e.kind=="leon_chain":leon_count+=1
				if e.kind=="morden_group_revive":morden_count+=1
				if e.kind=="deploy":deploy[e.side]+=1
			chain+=leon_count;morden+=morden_count
			if leon_count>2 or morden_count>1 or b.souls<0 or b.souls>20 or b.peak_units>80 or rr.seconds!=90.0 or deploy!=[15,15]:failures.append({"mode":mode,"budget":row[0]})
			if mode=="control_both":
				var a:=Parent.new();settings(a,row);a.begin(h,u)
				while not a.finished:a.step()
				if a.result()!=rr or a.events!=b.events:regression+=1
			rows.append({"mode":mode,"budget":row[0],"h":h,"u":u,"h_leader":row[5],"u_leader":row[6],"winner":side(rr.human,rr.undead),"acts":acts,"leon_chain":leon_count,"morden":morden_count})
		totals[mode]={"final":wins,"majority":majority,"first_two_decided":first2,"comeback":comeback,"leon_chain":chain,"morden_group_revive":morden}
	var f:=FileAccess.open("/tmp/triwar_hero_review/hero_rows.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows));f.close()
	print(JSON.stringify({"seed":SEED,"cases":cases.size(),"phase_cost_matched_h_u":phase_matched,"regression":regression,"failures":failures,"modes":totals}))
	quit(0 if failures.is_empty() and regression==0 else 1)
