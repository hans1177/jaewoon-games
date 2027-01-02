extends SceneTree
const Cards=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const H_NAMES=["wall","charge","holy"]
const U_NAMES=["revive","summon","plague"]
const H_LEADERS=["ironwall","marshal","high_priest"]
const U_LEADERS=["immortal","arch_necro","plague"]
const H_CORE={
 "wall":["shield","shield","royal","priest","ironwall_formation","bless"],
 "charge":["cavalry","cavalry","leon","standard","cavalry_charge","order"],
 "holy":["priest","priest","shield","shield","bless","cleanse"]
}
const U_CORE={
 "revive":["necromancer","revive","revive","soul","bones","bone_shield"],
 "summon":["skeleton_legion","necromancer","soul","bones","bones","bone_shield"],
 "plague":["zombie","zombie","lich","mist","plague_spread"]
}
# [targeted H concept index, U concept index, side whose counter slot changes, off card, on card]
const COUNTERS=[
 [0,2,1,"mist","plague_spread"],
 [1,1,1,"mist","bone_prison"],
 [2,2,1,"bone_archer","silence"],
 [2,0,0,"archer","silence"],
 [0,1,0,"bless","fire"],
 [2,2,0,"archer","cleanse"],
 [0,0,1,"mist","earthquake"],
 [0,0,0,"bless","arrow_rain"]
]
var dp_cache:={}
var failures: Array=[]
func cost(a:Array)->int:
	var z:=0
	for id in a:z+=int(Cards.CARDS[id][2])
	return z
func shuf(a:Array,rng:RandomNumberGenerator)->void:
	for i in range(a.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var x=a[i];a[i]=a[j];a[j]=x
func shuffle_valid(a:Array,side:int,rng:RandomNumberGenerator)->Array:
	for attempt in range(200):
		var x:=a.duplicate();shuf(x,rng)
		if Cards.validate(x,side)=="":return x
	return []
func pool_for(core:Array,side:int,banned:String="")->Array:
	var pool:=[]
	for id in Cards.CARDS:
		if id==banned or (banned=="ALL_SPECIALS" and int(Cards.CARDS[id][4])==0):continue
		var c:Array=Cards.CARDS[id]
		if int(c[0]) in [side,Cards.NEUTRAL]:
			for i in range((1 if int(c[2])>=7 else 2)-core.count(id)):pool.append(id)
	return pool
func arch_deck(core:Array,side:int,budget:int,rng:RandomNumberGenerator,banned:String="",reserve_neutral:bool=false)->Array:
	var key:=str(side)+":"+JSON.stringify(core)+":"+banned
	var need:=15-core.size()
	var sum_need:=budget-cost(core)
	if not dp_cache.has(key):
		var pool:=pool_for(core,side,banned)
		var suffix:Array=[]
		for i in range(pool.size()+1):
			var row:Array=[]
			for k in range(need+1):row.append({})
			suffix.append(row)
		suffix[pool.size()][0][0]=1.0
		for j in range(pool.size()-1,-1,-1):
			var v:int=int(Cards.CARDS[pool[j]][2])
			for k in range(need+1):
				suffix[j][k]=suffix[j+1][k].duplicate()
				if k>0:
					for s in suffix[j+1][k-1]:
						var total:int=int(s)+v
						suffix[j][k][total]=float(suffix[j][k].get(total,0.0))+float(suffix[j+1][k-1][s])
		dp_cache[key]={"pool":pool,"suffix":suffix}
	var src:Dictionary=dp_cache[key]
	var pool:Array=src.pool
	var suff:Array=src.suffix
	for attempt in range(80):
		var n:=need;var left:=sum_need
		var picked:Array=core.duplicate()
		for j in range(pool.size()):
			if n==0:break
			var v:int=int(Cards.CARDS[pool[j]][2])
			var skip:float=float(suff[j+1][n].get(left,0.0))
			var take:float=float(suff[j+1][n-1].get(left-v,0.0))
			if skip+take<=0.0:break
			if rng.randf()*(skip+take)<take:
				picked.append(pool[j]);n-=1;left-=v
		if n!=0 or left!=0:continue
		var legal:=shuffle_valid(picked,side,rng)
		if not legal.is_empty():
			var neutral_count:=0
			for item in legal:
				if int(Cards.CARDS[item][0])==Cards.NEUTRAL:neutral_count+=1
			if not reserve_neutral or neutral_count<5:return legal
	return []
func legal_budget(core:Array,side:int,banned:String="")->Dictionary:
	var need:=15-core.size()
	var table:Array=[]
	for i in range(need+1):table.append({})
	table[0][0]=true
	for id in pool_for(core,side,banned):
		for i in range(need,0,-1):
			for before in table[i-1]:
				table[i][int(before)+int(Cards.CARDS[id][2])]=true
	var legal:={}
	for c in table[need]:
		var total:int=int(c)+cost(core)
		if total>=74 and total<=86:legal[total]=true
	return legal

func make_fixture(id:int,n:int,seed:int)->Dictionary:
	var hi:int=id/3 if id<9 else int(COUNTERS[id-9][0])
	var ui:int=id%3 if id<9 else int(COUNTERS[id-9][1])
	var hname:String=H_NAMES[hi];var uname:String=U_NAMES[ui]
	var hc:Array=H_CORE[hname].duplicate();var uc:Array=U_CORE[uname].duplicate()
	var hl:String=H_LEADERS[hi];var ul:String=U_LEADERS[ui]
	var side:int=-1;var off:String="";var on:String=""
	if id>=9:
		side=int(COUNTERS[id-9][2]);off=COUNTERS[id-9][3];on=COUNTERS[id-9][4]
		var own:Array=hc if side==0 else uc
		while on in own:own.erase(on)
		if off not in own:own.append(off)
		if Cards.CARDS[off][2]!=Cards.CARDS[on][2]:return {"error":"cost mismatch"}
	var hb:=legal_budget(hc,0,on if side==0 else "")
	var ub:=legal_budget(uc,1,on if side==1 else "")
	var budgets:=[]
	for c in [75,80,85]:
		if hb.has(c) and ub.has(c):budgets.append(c)
	if budgets.is_empty():return {"error":"no common budget"}
	var rng:=RandomNumberGenerator.new();rng.seed=seed+id*10007
	var cases:=[]
	for i in range(n):
		var budget:int=budgets[i%budgets.size()]
		var reserve_neutral:bool=side>=0 and int(Cards.CARDS[on][0])==Cards.NEUTRAL and int(Cards.CARDS[off][0])!=Cards.NEUTRAL
		var h:=arch_deck(hc,0,budget,rng,on if side==0 else "",reserve_neutral and side==0)
		var u:=arch_deck(uc,1,budget,rng,on if side==1 else "",reserve_neutral and side==1)
		if h.is_empty() or u.is_empty():return {"error":"unreachable "+str(id)+" "+str(i)}
		if Cards.validate(h,0)!="" or Cards.validate(u,1)!="" or cost(h)!=budget or cost(u)!=budget:return {"error":"bad fixture"}
		var hh:=h.duplicate();var uu:=u.duplicate();var slot:=-1
		if side>=0:
			var own:Array=hh if side==0 else uu
			# Swap on a legal act, preserving card count, cost, and all other positions.
			for attempt in range(200):
				var original:Array=h if side==0 else u
				var found:=-1
				for j in range(15):
					if original[j]!=off:continue
					var probe:=original.duplicate()
					probe[j]=on
					if Cards.validate(probe,side)=="":found=j;break
				if found>=0:
					slot=found
					break
				var reshuffled:=shuffle_valid(original,side,rng)
				if reshuffled.is_empty():continue
				if side==0:h=reshuffled;hh=h.duplicate()
				else:u=reshuffled;uu=u.duplicate()
				own=hh if side==0 else uu
			if on in own:return {"error":"counter already in off deck"}
			if slot<0:return {"error":"off absent"}
			own[slot]=on
			var changes:=0
			for j in 15:
				if hh[j]!=h[j]:changes+=1
				if uu[j]!=u[j]:changes+=1
			if changes!=1 or Cards.validate(hh,0)!="" or Cards.validate(uu,1)!="" or cost(hh)!=cost(h) or cost(uu)!=cost(u):return {"error":"not exact one-slot"}
		cases.append([h,u,hh,uu,slot,budget])
	return {"id":id,"hname":hname,"uname":uname,"hl":hl,"ul":ul,"side":side,"off":off,"on":on,"cases":cases,"budgets":budgets,"fixture_sha256":JSON.stringify(cases).sha256_text()}
func win(w:String)->int:return 0 if w=="인간" else (1 if w=="언데드" else 2)
func play(h:Array,u:Array,hl:String,ul:String)->Dictionary:
	var b:=B.new()
	if b.begin(h,u,hl,ul)!="":return {"ok":false}
	while not b.finished:b.step()
	var rr:Dictionary=b.result();var acts:=[]
	for s in rr.stages:acts.append(0 if s.act_winner==0 else (1 if s.act_winner==1 else 2))
	var w:=win(rr.winner);var active:=[0,0];var deploy:=[0,0];var events:={};var cast:={}
	for e in b.events:
		if e.kind=="leader_active":active[e.side]+=1
		if e.kind=="deploy":deploy[e.side]+=1
		if e.kind=="spell":cast[str(e.side)+":"+e.card]=int(cast.get(str(e.side)+":"+e.card,0))+1
		if e.kind in ["special_effect","spell_delayed_silence","leader_active","leon_chain","morden_group_revive","revive"]:
			var key:String=e.kind+":"+str(e.side)+":"+str(e.card) if e.kind in ["special_effect","spell_delayed_silence","leader_active"] else e.kind+":"+str(e.side)
			events[key]=int(events.get(key,0))+1
	var ok:bool=rr.seconds==90.0 and rr.stages.size()==3 and deploy==[15,15] and active[0]<=1 and active[1]<=1 and b.souls>=0 and b.souls<=20 and b.peak_units<=80 and b.test_revived_in_act.max()<=3 and rr.match_points.max()<=2 and w==(0 if acts.count(0)>=2 else (1 if acts.count(1)>=2 else 2))
	return {"ok":ok,"w":w,"acts":acts,"final":win(rr.survivor_winner_diagnostic),"events":events,"cast":cast,"peak":b.peak_units}
func summarize(rows:Array,who:int)->Dictionary:
	var wins:=[0,0,0];var final:=[0,0,0];var first2:=0;var losses:=[0,0];var comeback:=[0,0];var peak:=0;var casts:={};var any:={};var events:={}
	for r in rows:
		wins[r.w]+=1;final[r.final]+=1;peak=maxi(peak,int(r.peak))
		if r.acts[0]==r.acts[1] and r.acts[0]!=2:first2+=1
		if r.acts[0]==1:losses[0]+=1
		if r.acts[0]==0:losses[1]+=1
		if r.acts==[1,0,0]:comeback[0]+=1
		if r.acts==[0,1,1]:comeback[1]+=1
		for k in r.cast:
			casts[k]=int(casts.get(k,0))+int(r.cast[k]);any[k]=int(any.get(k,0))+1
		for k in r.events:events[k]=int(events.get(k,0))+int(r.events[k])
	return {"wins":wins,"final":final,"first2":first2,"losses":losses,"comeback":comeback,"peak":peak,"casts":casts,"cast_games":any,"events":events}

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var name:String=args[0];var n:int=int(args[1]);var seed:int=int(args[2]);var side:int=int(args[3])
	var rng:=RandomNumberGenerator.new();rng.seed=seed+side*130007
	var common=["fire","fire","earthquake","earthquake","cleanse"]
	var races=["bless","ironwall_formation"] if side==0 else ["mist","plague_spread"]
	var leader="ironwall" if side==0 else "plague"
	var rows:=[];var mixed_rows:=[];var common_rows:=[];var pairs:=[0,0,0,0];var cases:=[]
	var actual_by_opponent:={}
	for i in range(n):
		var opp_idx:int=i%3
		var opp_core:Array=U_CORE[U_NAMES[opp_idx]] if side==0 else H_CORE[H_NAMES[opp_idx]]
		var opp_leader:String=U_LEADERS[opp_idx] if side==0 else H_LEADERS[opp_idx]
		var budget:int=75+5*(int(i/3)%3)
		var common_deck:=arch_deck(common,side,budget,rng,"ALL_SPECIALS")
		var opp_deck:=arch_deck(opp_core,1-side,budget,rng)
		if common_deck.is_empty() or opp_deck.is_empty():
			failures.append([i,"fixture"]);continue
		var mixed:=common_deck.duplicate();mixed[mixed.find("fire")]=races[0];mixed[mixed.find("earthquake")]=races[1]
		if Cards.validate(mixed,side)!="" or Cards.validate(common_deck,side)!="" or cost(common_deck)!=budget or cost(mixed)!=budget:
			failures.append([i,"illegal pair"]);continue
		var a:=play(common_deck,opp_deck,leader,opp_leader) if side==0 else play(opp_deck,common_deck,opp_leader,leader)
		var b:=play(mixed,opp_deck,leader,opp_leader) if side==0 else play(opp_deck,mixed,opp_leader,leader)
		if not a.ok or not b.ok:failures.append([i,"battle"]);continue
		var aw:int=1 if a.w==side else 0;var bw:int=1 if b.w==side else 0
		pairs[aw*2+bw]+=1
		var stats:Array=actual_by_opponent.get(str(opp_idx),[0,0,0]);stats[0]+=1;stats[1]+=aw;stats[2]+=bw;actual_by_opponent[str(opp_idx)]=stats
		common_rows.append(a);mixed_rows.append(b);rows.append([budget,opp_idx,a.w,b.w,a.acts,b.acts]);cases.append([common_deck,mixed,opp_deck])
	var result={"name":name,"n":n,"seed":seed,"side":side,"leader":leader,"common":summarize(common_rows,side),"mixed":summarize(mixed_rows,side),"paired":pairs,"by_opponent":actual_by_opponent,"rows":rows,"fixture_sha256":JSON.stringify(cases).sha256_text(),"failures":failures}
	var f:=FileAccess.open("res://"+name+".json",FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
	print(JSON.stringify({"side":side,"seed":seed,"pair":pairs,"failures":failures,"oppon":actual_by_opponent}))
	quit(0 if failures.is_empty() else 1)
