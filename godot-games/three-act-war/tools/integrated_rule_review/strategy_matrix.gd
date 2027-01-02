extends SceneTree
const Cards=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const H_NAMES=["charge","defense","ranged","swarm","hero","attrition","cleanse","fireball"]
const U_NAMES=["swarm","revive","plague","defense","ranged","hero"]
const H_LEADERS=["marshal","ironwall","marshal","marshal","ironwall","high_priest","high_priest","marshal"]
const U_LEADERS=["immortal","arch_necro","plague","immortal","plague","immortal"]
const H_CORE={
 "charge":["cavalry","cavalry","leon","order","kings_command","standard","standard"],
 "defense":["shield","shield","royal","priest","priest","bless","ironwall_formation"],
 "ranged":["archer","archer","shield","shield","priest","priest"],
 "swarm":["spear","spear","sword","sword","archer","archer","standard","standard","order"],
 "hero":["leon","paladin","royal","bless","ironwall_formation"],
 "attrition":["priest","priest","sword","sword","shield","shield","emergency_healing","bless"],
 "cleanse":["cleanse","cleanse","priest","shield","sword","archer"],
 "fireball":["fire","fire","archer","archer","standard","bless"]
}
const U_CORE={
 "swarm":["bones","bones","ghoul","ghoul","zombie","zombie","bone_archer"],
 "revive":["necromancer","necromancer","revive","revive","soul","soul"],
 "plague":["zombie","zombie","lich","mist","mist"],
 "defense":["bone_shield","bone_shield","zombie","zombie","necromancer","soul_shield"],
 "ranged":["bone_archer","bone_archer","bone_shield","bone_shield","lich"],
 "hero":["knight","lich","morden","fire","death_pact"]
}
var dp_cache:={}
var failures: Array=[]
func cost(d:Array)->int:
	var total:=0
	for id in d:total+=int(Cards.CARDS[id][2])
	return total
func shuf(a:Array,rng:RandomNumberGenerator)->void:
	for i in range(a.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var x=a[i];a[i]=a[j];a[j]=x
func shuffle_valid(a:Array,side:int,rng:RandomNumberGenerator)->Array:
	for attempt in range(200):
		var x:=a.duplicate();shuf(x,rng)
		if Cards.validate(x,side)=="":return x
	return []
func pool_for(core:Array,side:int)->Array:
	var pool:=[]
	for id in Cards.CARDS:
		var c:Array=Cards.CARDS[id]
		if int(c[0]) in [side,Cards.NEUTRAL]:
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
				table[i][int(before)+int(Cards.CARDS[id][2])]=true
	var legal:={}
	for c in table[need]:
		var total:int=int(c)+cost(core)
		if total>=74 and total<=86:legal[total]=true
	return legal
func fixture(cell:int,n:int,seed:int)->Dictionary:
	var hi:int=cell/6; var ui:int=cell%6
	var hname:String=H_NAMES[hi] if cell<48 else ("default" if cell==48 else "random")
	var uname:String=U_NAMES[ui] if cell<48 else ("default" if cell==48 else "random")
	var hc:Array=H_CORE[hname] if cell<48 else []
	var uc:Array=U_CORE[uname] if cell<48 else []
	var budgets:=[]
	if cell!=48:
		var hb:=legal_budget(hc,0);var ub:=legal_budget(uc,1)
		for c in [75,78,80,83,85]:
			if hb.has(c) and ub.has(c):budgets.append(c)
		if budgets.is_empty():return {"error":"no common budget "+hname+" "+uname}
	var rng:=RandomNumberGenerator.new();rng.seed=seed+cell*10007
	var cases:=[]
	for i in range(n):
		var h:Array;var u:Array
		if cell==48:
			h=shuffle_valid(Cards.HUMAN_DECK,0,rng);u=shuffle_valid(Cards.UNDEAD_DECK,1,rng)
		else:
			var budget:int=budgets[i%budgets.size()]
			h=arch_deck(hc,0,budget,rng);u=arch_deck(uc,1,budget,rng)
		if h.is_empty() or u.is_empty():return {"error":"unreachable "+str(cell)+" "+str(i)}
		if Cards.validate(h,0)!="" or Cards.validate(u,1)!="" or (cell!=48 and cost(h)!=cost(u)):return {"error":"invalid pairing"}
		cases.append([h,u,cost(h),cost(u)])
	return {"cell":cell,"human":hname,"undead":uname,"budgets":budgets,"cases":cases,"fixture_sha256":JSON.stringify(cases).sha256_text()}

func win(w:String)->int:return 0 if w=="인간" else (1 if w=="언데드" else 2)
func play(h:Array,u:Array,hl:String,ul:String)->Dictionary:
	var b:=B.new()
	if b.begin(h,u,hl,ul)!="":return {"ok":false}
	while not b.finished:b.step()
	var rr:Dictionary=b.result(); var acts:=[]
	for s in rr.stages:acts.append(0 if s.act_winner==0 else (1 if s.act_winner==1 else 2))
	var w:=win(rr.winner);var active:=[0,0];var deploy:=[0,0];var events:={}
	for e in b.events:
		if e.kind=="leader_active":active[e.side]+=1
		if e.kind=="deploy":deploy[e.side]+=1
		if e.kind in ["spell","leader_active","leon_chain","morden_group_revive","retreat_withdraw","retreat_return","revive"]:
			var key:String=e.kind+":"+str(e.side)+":"+str(e.card) if e.kind in ["spell","leader_active"] else e.kind+":"+str(e.side)
			events[key]=int(events.get(key,0))+1
	var ok:bool=rr.seconds==90.0 and rr.stages.size()==3 and deploy==[15,15] and active[0]<=1 and active[1]<=1 and b.souls>=0 and b.souls<=20 and b.peak_units<=80 and b.retreat_peak_total<=80 and b.test_revived_in_act.max()<=3 and rr.match_points.max()<=2 and w==(0 if acts.count(0)>=2 else (1 if acts.count(1)>=2 else 2)) and b.withdrawn.is_empty()
	return {"ok":ok,"w":w,"acts":acts,"final":win(rr.survivor_winner_diagnostic),"events":events,"peak":b.peak_units}
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var name:String=args[0];var n:int=int(args[1]);var seed:int=int(args[2]);var cells:Array=JSON.parse_string(args[3])
	var results:=[]
	for cell in cells:
		var data:=fixture(int(cell),n,seed)
		if data.has("error"):failures.append(data);continue
		var hi:int=int(cell)/6;var ui:int=int(cell)%6
		var hl:String=H_LEADERS[hi];var ul:String=U_LEADERS[ui]
		var wins:=[0,0,0];var final:=[0,0,0];var first2:=0;var losses:=[0,0];var comeback:=[0,0];var peak:=0;var rows:=[];var ev:={}
		for p in data.cases:
			var r:=play(p[0],p[1],hl,ul)
			if not r.get("ok",false):failures.append([cell,r]);continue
			wins[r.w]+=1;final[r.final]+=1;peak=maxi(peak,int(r.peak))
			if r.acts[0]==r.acts[1] and r.acts[0]!=2:first2+=1
			if r.acts[0]==1:losses[0]+=1
			if r.acts[0]==0:losses[1]+=1
			if r.acts==[1,0,0]:comeback[0]+=1
			if r.acts==[0,1,1]:comeback[1]+=1
			for k in r.events:ev[k]=int(ev.get(k,0))+int(r.events[k])
			rows.append([r.w,r.final,r.acts,p[2],p[3]])
		results.append({"cell":cell,"human":data.human,"undead":data.undead,"h_leader":hl,"u_leader":ul,"budgets":data.budgets,"fixture_sha256":data.fixture_sha256,"wins":wins,"final":final,"first2":first2,"losses":losses,"comeback":comeback,"peak":peak,"events":ev,"rows":rows})
	var f:=FileAccess.open("res://"+name+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"name":name,"seed":seed,"n":n,"results":results,"failures":failures}));f.close()
	var small:=[]
	for r in results:small.append([r.cell,r.wins,r.comeback])
	print(JSON.stringify({"name":name,"n":n,"seed":seed,"cells":small,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
