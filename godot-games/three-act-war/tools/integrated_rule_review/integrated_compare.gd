extends SceneTree
const Original=preload("res://scripts/cards_original.gd")
const Base=preload("res://scripts/battle_original.gd")
const Cards=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const HL=["marshal","ironwall","high_priest"]
const UL=["immortal","arch_necro","plague"]
var dp_cache:={}
var failures: Array=[]
func cost(a:Array)->int:
	var s:=0
	for id in a:s+=int(Cards.CARDS[id][2])
	return s
func shuf(a:Array,rng:RandomNumberGenerator)->void:
	for i in range(a.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var x=a[i];a[i]=a[j];a[j]=x
func shuffle_valid(a:Array,side:int,rng:RandomNumberGenerator)->Array:
	for attempt in range(200):
		var x:=a.duplicate();shuf(x,rng)
		if Original.validate(x,side)=="":return x
	return []
func pool_for(core:Array,side:int)->Array:
	var pool:=[]
	for id in Original.CARDS:
		var c:Array=Original.CARDS[id]
		if int(c[0]) in [side,Original.NEUTRAL]:
			for i in range((1 if int(c[2])>=7 else 2)-core.count(id)):pool.append(id)
	return pool
func arch_deck(core:Array,side:int,budget:int,rng:RandomNumberGenerator)->Array:
	var key:=str(side)+":"+JSON.stringify(core)
	var need:=15-core.size()
	var sum_need:=budget-cost(core)
	if not dp_cache.has(key):
		var pool:=pool_for(core,side)
		var suffix:Array=[]
		for i in range(pool.size()+1):
			var row:Array=[]
			for k in range(need+1):row.append({})
			suffix.append(row)
		suffix[pool.size()][0][0]=1.0
		for j in range(pool.size()-1,-1,-1):
			var v:int=int(Original.CARDS[pool[j]][2])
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
			var v:int=int(Original.CARDS[pool[j]][2])
			var skip:float=float(suff[j+1][n].get(left,0.0))
			var take:float=float(suff[j+1][n-1].get(left-v,0.0))
			if skip+take<=0.0:break
			if rng.randf()*(skip+take)<take:
				picked.append(pool[j]);n-=1;left-=v
		if n!=0 or left!=0:continue
		var legal:=shuffle_valid(picked,side,rng)
		if not legal.is_empty():return legal
	return []
func legal_budget(core:Array,side:int)->Dictionary:
	var need:=15-core.size()
	var table:Array=[]
	for i in range(need+1):table.append({})
	table[0][0]=true
	for id in pool_for(core,side):
		for i in range(need,0,-1):
			for before in table[i-1]:
				table[i][int(before)+int(Original.CARDS[id][2])]=true
	var legal:={}
	for c in table[need]:
		var total:int=int(c)+cost(core)
		if total>=74 and total<=86:legal[total]=true
	return legal

func phase_costs(deck:Array)->Array:
	var p:=[0,0,0]
	for i in range(15):p[int(i/5)]+=int(Cards.CARDS[deck[i]][2])
	return p
func late_order(deck:Array,side:int,rng:RandomNumberGenerator)->Array:
	var best:=deck.duplicate();var c:=phase_costs(best)
	var high:int=c[1]+2*c[2]
	for i in range(80):
		var x:=deck.duplicate();shuf(x,rng)
		if Cards.validate(x,side)!="":continue
		c=phase_costs(x)
		var v:int=c[1]+2*c[2]
		if v>high:high=v;best=x
	return best
func change_one(deck:Array,side:int,index:int)->Dictionary:
	var x:=deck.duplicate()
	var choices:Array=[["bless","ironwall_formation"],["order","kings_command"],["cleanse","emergency_healing"],["cleanse","tactical_retreat"]] if side==0 else [["mist","soul_shield"],["revive","death_pact"],["cleanse","life_drain"],["cleanse","tactical_retreat"]]
	var pair:Array=choices[index%4]
	for i in range(15):
		if x[i]!=pair[0] or (pair[1]=="tactical_retreat" and i>=10):continue
		x[i]=pair[1]
		if Cards.validate(x,side)=="" and cost(x)==cost(deck):return {"deck":x,"change":pair[1],"slot":i}
		x[i]=pair[0]
	return {"deck":deck.duplicate(),"change":"","slot":-1}
func winner_from_str(w:String)->int:return 0 if w=="인간" else (1 if w=="언데드" else 2)
func majority(acts:Array)->int:return 0 if acts.count(0)>=2 else (1 if acts.count(1)>=2 else 2)
func play(h:Array,u:Array,h_leader:String,u_leader:String,control:bool)->Dictionary:
	var b
	if control:b=Base.new()
	else:b=B.new()
	var error:String=b.begin(h,u) if control else b.begin(h,u,h_leader,u_leader)
	if error!="":return {"error":error}
	while not b.finished:b.step()
	var r:Dictionary=b.result();var acts:=[];var deploy:=[0,0];var active:=[0,0];var events:={};var revived:=0
	var max_revived:=0;var rev_per_act:=[0,0,0];var visual_count:=0
	for s in r.stages:acts.append(0 if s.human>s.undead else (1 if s.undead>s.human else 2))
	for e in b.events:
		if e.kind=="deploy":deploy[e.side]+=1
		if e.kind=="leader_active":active[e.side]+=1
		if e.kind=="revive":rev_per_act[clampi(int(e.tick/120),0,2)]+=1
		if e.kind=="visual_only_act":visual_count+=1
		if e.kind in ["leader_active","leader_passive","leader_passive_heal","leon_chain","morden_group_revive","retreat_withdraw","retreat_return","cohesion_guard","soul_collected","shield_cover","sword_cooperate","spell","expire"]:
			var key:String=e.kind+":"+str(e.side)+":"+str(e.card) if e.kind.begins_with("leader") or e.kind in ["spell","expire"] else e.kind+":"+str(e.side)
			events[key]=int(events.get(key,0))+1
	max_revived=rev_per_act.max()
	var outcome:=majority(acts)
	var locked2:bool=acts[0]==acts[1] and acts[0]!=2
	var ok:bool=r.seconds==90.0 and r.stages.size()==3 and deploy==[15,15] and b.peak_units<=80 and b.souls>=0 and b.souls<=20
	if not control:
		ok=ok and active[0]<=1 and active[1]<=1 and max_revived<=3 and b.retreat_peak_total<=80 and int(r.visual_act_count)==(1 if locked2 else 0) and visual_count==(1 if locked2 else 0) and winner_from_str(r.winner)==outcome and r.match_points.max()<=2 and b.test_leon_chain_count<=2 and b.withdrawn.is_empty()
	return {"match":outcome,"final":winner_from_str(r.winner) if control else winner_from_str(r.survivor_winner_diagnostic),"acts":acts,"first2":locked2,"comeback_h":acts==[1,0,0],"comeback_u":acts==[0,1,1],"first_h_loss":acts[0]==1,"first_u_loss":acts[0]==0,"events":events,"peak":b.peak_units,"max_revived":max_revived,"ok":ok}
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var name:String=args[0];var n:int=int(args[1]);var seed:int=int(args[2]);var budget:int=int(args[3])
	var rng:=RandomNumberGenerator.new();rng.seed=seed+budget*100
	var order_rng:=RandomNumberGenerator.new();order_rng.seed=seed+budget*100+99999
	var fixtures:=[]
	for i in range(n):
		var h:=arch_deck([],0,budget,rng);var u:=arch_deck([],1,budget,rng)
		if h.is_empty() or u.is_empty():printerr("invalid budget fixture");quit(1);return
		var hl:String=HL[i%3];var ul:String=UL[int(i/3)%3]
		var ht:=change_one(h,0,i);var ut:=change_one(u,1,int(i/4))
		fixtures.append({"h":h,"u":u,"hl":hl,"ul":ul,"ht":ht,"ut":ut,"lateh":late_order(h,0,order_rng),"lateu":late_order(u,1,order_rng)})
	var modes:=["original","B","B_special","B_lateH","B_lateU"]
	var summary:={}
	var rows:={}
	for mode in modes:
		var match_w:=[0,0,0];var final:=[0,0,0];var first_loss:=[0,0];var comeback:=[0,0];var first2:=0;var event_sum:={};var games:={};var max_peak:=0;var max_revived:=0;var by_leader:={};var changes:={}
		var phase_h:=[0.0,0.0,0.0];var phase_u:=[0.0,0.0,0.0];var detail:=[]
		for i in range(fixtures.size()):
			var f:Dictionary=fixtures[i]
			var h:Array=f.h;var u:Array=f.u
			if mode=="B_special":
				h=f.ht.deck;u=f.ut.deck
				if f.ht.change!="":changes["H:"+str(f.ht.change)]=int(changes.get("H:"+str(f.ht.change),0))+1
				if f.ut.change!="":changes["U:"+str(f.ut.change)]=int(changes.get("U:"+str(f.ut.change),0))+1
			elif mode=="B_lateH":h=f.lateh
			elif mode=="B_lateU":u=f.lateu
			var r:=play(h,u,f.hl,f.ul,mode=="original")
			if not r.get("ok",false):failures.append([mode,i,r]);continue
			match_w[int(r.match)]+=1;final[int(r.final)]+=1
			if r.first2:first2+=1
			if r.first_h_loss:first_loss[0]+=1
			if r.first_u_loss:first_loss[1]+=1
			if r.comeback_h:comeback[0]+=1
			if r.comeback_u:comeback[1]+=1
			max_peak=maxi(max_peak,int(r.peak));max_revived=maxi(max_revived,int(r.max_revived))
			for k in r.events:
				event_sum[k]=int(event_sum.get(k,0))+int(r.events[k]);games[k]=int(games.get(k,0))+1
			var key:String=f.hl+"__"+f.ul
			if not by_leader.has(key):by_leader[key]=[0,0,0]
			by_leader[key][int(r.match)]+=1
			var hc:=phase_costs(h);var uc:=phase_costs(u)
			for j in 3:phase_h[j]+=hc[j];phase_u[j]+=uc[j]
			detail.append([r.match,r.final,r.acts,f.hl,f.ul,f.ht.change if mode=="B_special" else "",f.ut.change if mode=="B_special" else ""])
		for j in 3:phase_h[j]/=n;phase_u[j]/=n
		summary[mode]={"match":match_w,"final":final,"first_loss_h_u":first_loss,"comeback_h_u":comeback,"first_two_decided":first2,"events":event_sum,"event_games":games,"peak":max_peak,"max_revived":max_revived,"leader_matchup":by_leader,"phase_cost_h":phase_h,"phase_cost_u":phase_u,"changes":changes}
		rows[mode]=detail
	var payload={"name":name,"n":n,"seed":seed,"budget":budget,"fixture_sha256":JSON.stringify(fixtures).sha256_text(),"summary":summary,"rows":rows,"failures":failures}
	var file:=FileAccess.open("res://"+name+".json",FileAccess.WRITE);file.store_string(JSON.stringify(payload));file.close()
	var small:={}
	for mode in summary:
		var q:Dictionary=summary[mode];small[mode]={"match":q.match,"final":q.final,"loss":q.first_loss_h_u,"comeback":q.comeback_h_u,"first2":q.first_two_decided,"changes":q.changes}
	print(JSON.stringify({"name":name,"seed":seed,"budget":budget,"n":n,"summary":small,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
