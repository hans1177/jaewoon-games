extends SceneTree
const C=preload("res://scripts/cards.gd")
const O=preload("res://scripts/cards_original.gd")
const B=preload("res://scripts/battle.gd")
const V=preload("res://baseline/cards_v2.gd")
var checks:Dictionary={}
func expect(k:String,b:bool)->void:checks[k]=b
func fresh(hl:String="marshal",ul:String="immortal")->RefCounted:
	var b=B.new();b.begin(C.HUMAN_DECK,C.UNDEAD_DECK,hl,ul);return b
func add(b,id:String,side:int,pos:Vector2)->Dictionary:
	var n:int=b.units.size();b.spawn(id,side,2,true,pos)
	var u:Dictionary=b.units[n];u.hp=u.max_hp;u.resurrected=false;return u
func _initialize()->void:
	var oldsame:=true
	for id in O.CARDS:
		if C.CARDS[id]!=O.CARDS[id]:oldsame=false
	var actual:=[]
	for id in C.CARDS:
		if int(C.CARDS[id][4])==0:actual.append(id)
	expect("exact 26 old card rows and 14 initial specials",oldsame and C.CARDS.size()==34 and actual.size()==14 and not C.CARDS.has("tactical_retreat"))
	var ids:=["ironwall_formation","cavalry_charge","arrow_rain","bone_prison","plague_spread","skeleton_legion","earthquake","silence"]
	for id in ids:expect("initial_"+id,id in actual)
	var b:=fresh()
	for id in ids:
		var s:int=int(C.CARDS[id][0]);expect("absent_target_no_cast_"+id,not b.apply_spell(id,0 if s<0 else s))
	var s:=add(b,"shield",0,Vector2.ZERO);var t:=add(b,"sword",0,Vector2(0.5,0.0))
	expect("ironwall existing support",b.apply_spell("ironwall_formation",0) and s.formation==15.0 and t.formation==15.0)
	var mounted:=add(b,"cavalry",0,Vector2(0.6,0.0));var m2:=add(b,"cavalry",0,Vector2(0.8,0.0));var m3:=add(b,"cavalry",0,Vector2(0.1,0.0))
	var enemy:=add(b,"bone_shield",1,Vector2(1.2,0.0));mounted.cool=1.0;m2.cool=1.0;m3.cool=1.0
	expect("cavalry max2 next strike",b.apply_spell("cavalry_charge",0) and mounted.charge_until==32 and m2.charge_until==32 and m3.charge_until<=0 and mounted.cool==0.25)
	expect("prison cancels two recharge and no stacking",b.apply_spell("bone_prison",1) and m2.bound_until==24 and mounted.bound_until==24 and mounted.charge_until==-1 and m2.charge_until==-1)
	b=fresh()
	var front:=add(b,"bone_shield",1,Vector2(0,0));var e1:=add(b,"bone_archer",1,Vector2(4,0));var e2:=add(b,"lich",1,Vector2(4,1))
	var orig:float=front.hp;var hp1:float=e1.hp;var hp2:float=e2.hp
	expect("arrow rain back only",b.apply_spell("arrow_rain",0) and e1.hp==hp1-38.0 and absf(e2.hp-(hp2-38.0))<0.0001 and front.hp==orig)
	b=fresh();s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(3.0,0));var far:=add(b,"sword",0,Vector2(6.0,0));s.poison=3.0
	expect("plague one hop no same-cast recursion",b.apply_spell("plague_spread",1) and t.poison==6.0 and far.poison==0.0)
	b=fresh();b.souls=2
	expect("legion requires3 souls",not b.apply_spell("skeleton_legion",1))
	b.souls=3;expect("legion 3 fresh nonrecyclable original skeletons",b.apply_spell("skeleton_legion",1) and b.units.size()==3 and b.souls==0 and b.dead.is_empty() and b.test_revived_in_act==[0,0,0])
	var every:=true
	for u in b.units:
		if not u.summoned or not u.resurrected or u.hp!=C.CARDS.bones[5] or u.dmg!=C.CARDS.bones[6]:every=false
	expect("summons base stats and no revive passive",every)
	b=fresh();s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(0.5,0.0));s.formation=12.0;t.formation=12.0;s.shield=38.0
	var p:Vector2=t.pos
	expect("earthquake disperses and breaks formation but not shield",b.apply_spell("earthquake",1) and s.formation==0.0 and t.formation==0.0 and t.pos.distance_to(p)>1.9 and s.shield==38.0)
	b=fresh();e1=add(b,"necromancer",1,Vector2(0,1));e2=add(b,"lich",1,Vector2(0,2));var e3:=add(b,"morden",1,Vector2(0,3))
	b.pending.append({"id":"revive","side":1,"expires":120})
	expect("silence two caster 6s + magic4s",b.apply_spell("silence",0) and e1.silenced_until==24 and e2.silenced_until==24 and e3.silenced_until==-1 and b.magic_lock_until[1]==16 and not b.apply_spell("silence",0))
	b.tick=7;b.step()
	expect("magic pending delayed not erased",b.pending.size()==1 and b.events.filter(func(e):return e.kind=="spell_delayed_silence").size()==1)

	# Preserve all old and new V2 card data exactly, not merely ordinary stats.
	var same:=C.CARDS==V.CARDS and C.LEADERS==V.LEADERS and C.RARITY.size()==34
	for id in V.CARDS:
		var c:Array=V.CARDS[id]
		var tier:String="common" if int(c[2])<=4 else ("rare" if int(c[2])<=6 else ("hero" if int(c[2])<=9 else "legendary"))
		same=same and C.RARITY[id]==tier and C.duplicate_limit(id)==(1 if int(c[2])>=7 else 2)
	expect("all 34 card rows, six leaders, explicit fixed rarity and same caps",same)
	var bad:Array=C.HUMAN_DECK.duplicate();bad[0]="bones"
	expect("mixed forbidden",C.validate(bad,0)!="")
	bad=C.HUMAN_DECK.duplicate();bad[0]=42
	expect("wrong id type rejected",C.validate(bad,0)!="")
	expect("deck exactly 15",C.validate([],0)!="" and C.validate(C.HUMAN_DECK.slice(0,14),0)!="")
	bad=C.HUMAN_DECK.duplicate();bad[0]="shield";bad[1]="shield"
	expect("common third copy rejected",C.validate(bad,0)!="")
	bad=C.HUMAN_DECK.duplicate();bad[0]="royal"
	expect("hero duplicate rejected",C.validate(bad,0)!="")
	bad=["shield","spear","bless","fire","cleanse","shield","priest","standard","fire","cleanse","royal","paladin","leon","earthquake","silence"]
	expect("neutral max5",C.validate(bad,0)!="")
	bad=["shield","bless","fire","cleanse","earthquake","shield","priest","standard","cavalry","bless","royal","paladin","leon","fire","order"]
	expect("at least two units and at most three specials/act",C.validate(bad,0)!="")
	bad=["royal","paladin","leon","order","cavalry_charge","cavalry","cavalry","order","cavalry_charge","bless","priest","standard","bless","fire","earthquake"]
	# 91 total, 15 cards, only 2 neutrals and valid copy/act unit counts.
	var total:=0
	for id in bad:total+=int(C.CARDS[id][2])
	expect("cost 90 max",total==91 and C.validate(bad,0)=="편성 비용 또는 중립 제한 초과")
	expect("valid originals and correct leader faction",C.validate(C.HUMAN_DECK,0)=="" and C.validate(C.UNDEAD_DECK,1)=="" and C.validate_leader("marshal",0) and not C.validate_leader("plague",0))
	# Existing six specials, each has one normal success event and absent-target no cast.
	b=fresh();for id in ["bless","order","fire","cleanse","revive","mist"]:
		var side:int=1 if id in ["revive","mist"] else 0
		expect("old absent "+id,not b.apply_spell(id,side) and count_kind(b,"spell")==0)
	b=fresh();s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(1,0));var a3:=add(b,"archer",0,Vector2(2,0))
	expect("old bless",b.apply_spell("bless",0) and s.shield==47.5)
	expect("old order",b.apply_spell("order",0) and s.boost==10.0 and a3.boost==10.0)
	e1=add(b,"bone_archer",1,Vector2(0,1));e2=add(b,"bone_archer",1,Vector2(0,2));hp1=e1.hp
	expect("old fire",b.apply_spell("fire",0) and absf(e1.hp-(hp1-52.0))<0.001)
	expect("old mist",b.apply_spell("mist",1) and s.poison==6.0)
	expect("old cleanse",b.apply_spell("cleanse",0) and s.poison==0.0)
	b.dead.append({"card":"bones","pos":Vector2.ZERO});b.souls=3
	expect("old revive",b.apply_spell("revive",1) and b.souls==0 and b.test_revived_in_act[0]==1)
	expect("exact one spell success event per six old specials",count_kind(b,"spell")==6)
	# Six leaders: trigger their actual unchanged passive and once-per-match active paths.
	b=fresh("marshal","immortal");for i in range(5):add(b,"sword",0,Vector2(float(i)*0.1,0))
	add(b,"bone_shield",1,Vector2(1,0));b.tick=7;b.step();b.test_leader_actives()
	expect("marshal passive and one active",count_card_kind(b,"marshal","leader_passive")>0 and count_card_kind(b,"marshal","leader_active")==1)
	b=fresh("ironwall","immortal");s=add(b,"shield",0,Vector2.ZERO);s.hp=50.0;b.test_leader_actives();b.damage_unit(s,10.0);b.test_leader_actives()
	expect("ironwall passive and one active",count_card_kind(b,"ironwall","leader_passive")>0 and count_card_kind(b,"ironwall","leader_active")==1)
	b=fresh("high_priest","immortal");s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(0.5,0));s.hp=40.0;t.hp=20.0;b.tick=12;b.test_leader_passive_support();b.test_leader_actives();b.test_leader_actives()
	expect("high priest passive and one active",count_card_kind(b,"high_priest","leader_passive_heal")==1 and count_card_kind(b,"high_priest","leader_active")==1)
	b=fresh("marshal","immortal");b.dead.append({"card":"bones","pos":Vector2.ZERO});b.dead.append({"card":"bones","pos":Vector2(1,0)});b.souls=6;b.test_leader_actives();b.test_leader_actives()
	expect("immortal passive and one active",count_card_kind(b,"immortal","leader_passive")==2 and count_card_kind(b,"immortal","leader_active")==1)
	b=fresh("marshal","arch_necro");e1=add(b,"bones",1,Vector2.ZERO);e1.hp=0.0;add(b,"soul",1,Vector2(5,0));add(b,"necromancer",1,Vector2(6,0));b.souls=3;b.tick=7;b.step();b.test_leader_actives()
	expect("arch necro passive and one active",count_card_kind(b,"arch_necro","leader_passive")>0 and count_card_kind(b,"arch_necro","leader_active")==1)
	b=fresh("marshal","plague");s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(0.5,0));s.poison=2.0;t.poison=2.0;add(b,"archer",0,Vector2(0.6,0));add(b,"zombie",1,Vector2(1,0));b.tick=7;b.step();b.test_leader_actives()
	expect("plague passive and one active",count_card_kind(b,"plague","leader_passive")>0 and count_card_kind(b,"plague","leader_active")==1)
	var combinations:=[];var combos:=true
	for a in [-1,0,1]:
		for z in [-1,0,1]:
			for e in [-1,0,1]:
				b=fresh();var vals:=[a,z,e]
				for i in 3:
					if b.finished:break
					b.tick=(i+1)*120;b.record_act(1.0 if vals[i]==0 else 0.0,1.0 if vals[i]==1 else 0.0,i+1)
				var r:Dictionary=b.result()
				var played:int=2 if a==z and a>=0 else 3
				var expected:int=-1
				var points:=[0,0]
				for i in range(played):
					if vals[i]>=0:points[vals[i]]+=1
				if points[0]>=2:expected=0
				elif points[1]>=2:expected=1
				else:expected=e
				var winner:String="인간" if expected==0 else ("언데드" if expected==1 else "무승부")
				var freeze:Array=b.events.duplicate(true);var freeze_tick:int=b.tick
				b.step();b.record_act(133.0,0.0,3);b.emit_event("test_forbidden",0,"sword")
				var ok:bool=r.winner==winner and r.match_points==points and r.seconds==float(played*30) and r.stages.size()==played and r.visual_act_count==0 and b.finished and b.events==freeze and b.tick==freeze_tick and count_kind(b,"act_end")==played and count_kind(b,"match_decided")==1 and b.events[-1].kind=="match_decided"
				combos=combos and ok
				combinations.append({"sequence":vals,"actual_acts":played,"points":r.match_points,"winner":r.winner,"resolution":r.outcome_resolution,"pass":ok})
	expect("27 stage-pattern cases immediate two-win and final-power ties",combos)
	# At actual tick boundary an unusable pending special expires once before the act end.
	b=fresh();b.pending.append({"id":"cleanse","side":0,"expires":120});b.tick=119;b.step()
	expect("pending no target expires exactly once before act end",count_card_kind(b,"cleanse","expire")==1 and count_card_kind(b,"cleanse","spell")==0 and b.pending.is_empty() and b.events[-1].kind=="act_end" and b.events[-2].kind=="expire")
	var real_runs:=[]
	var default_run=play(C.HUMAN_DECK,C.UNDEAD_DECK,"marshal","immortal")
	real_runs.append(default_run)
	var repeated=play(C.HUMAN_DECK,C.UNDEAD_DECK,"marshal","immortal")
	expect("deterministic default replay",default_run==repeated)
	var variants_ok:=true
	var hls=["marshal","ironwall","high_priest"];var uls=["immortal","arch_necro","plague"]
	for seed in [20270103,20270104]:
		var rng:=RandomNumberGenerator.new();rng.seed=seed
		for idx in range(6):
			var hd:=shuffle_legal(C.HUMAN_DECK,0,rng);var ud:=shuffle_legal(C.UNDEAD_DECK,1,rng)
			var rec:=play(hd,ud,hls[idx%3],uls[(idx+int(seed%3))%3]);rec["seed"]=seed;rec["fixture"]=idx
			real_runs.append(rec);variants_ok=variants_ok and rec.ok
	expect("12 representative seeded battle contracts (not balance sweep)",variants_ok)
	expect("real 2:0 and real 3-act both present",real_runs.any(func(r):return r.seconds==60.0) and real_runs.any(func(r):return r.seconds==90.0))
	var fail:=[]
	for k in checks:
		if not checks[k]:fail.append(k)
	var payload={"checks":checks,"failures":fail,"pass":fail.is_empty(),"score_cases":combinations,"native_runs":real_runs}
	var f:=FileAccess.open("res://output/integration_contract.json",FileAccess.WRITE);f.store_string(JSON.stringify(payload,"  "));f.close()
	print(JSON.stringify({"checks":checks,"failures":fail,"pass":fail.is_empty(),"real_runs":real_runs.map(func(r):return [r.seconds,r.points,r.winner,r.ok])}))
	quit(0 if fail.is_empty() else 1)
func count_kind(b,k:String)->int:return b.events.filter(func(e):return e.kind==k).size()
func count_card_kind(b,id:String,k:String)->int:return b.events.filter(func(e):return e.kind==k and e.card==id).size()
func shuffle_legal(src:Array,side:int,rng:RandomNumberGenerator)->Array:
	for attempt in range(200):
		var a:=src.duplicate()
		for i in range(a.size()-1,0,-1):
			var j:=rng.randi_range(0,i);var tmp=a[i];a[i]=a[j];a[j]=tmp
		if C.validate(a,side)=="":return a
	return src.duplicate()
func play(h:Array,u:Array,hl:String,ul:String)->Dictionary:
	var b=B.new();var valid:bool=b.begin(h,u,hl,ul)==""
	if not valid:return {"ok":false,"seconds":0,"points":[],"winner":"invalid"}
	while not b.finished:b.step()
	var result:Dictionary=b.result();var acts:int=b.stages.size();var deploy=[0,0];var counts:={};var starts:=[];var ends:=[]
	var last_tick:=-1;var schema:=true
	for ev in b.events:
		schema=schema and ev.keys().size()==5 and ev.has_all(["tick","kind","side","card","value"]) and int(ev.tick)>=last_tick
		last_tick=int(ev.tick)
		counts[ev.kind]=int(counts.get(ev.kind,0))+1
		if ev.kind=="deploy":deploy[ev.side]+=1
		if ev.kind=="act_start":starts.append(ev.tick)
		if ev.kind=="act_end":ends.append(ev.tick)
	var before=b.events.duplicate(true);var before_tick:int=b.tick;var before_units=b.units.duplicate(true);var before_pend=b.pending.duplicate(true)
	for i in range(20):b.step()
	var expected_start:=[0,120] if acts==2 else [0,120,240]
	var expected_end:=[120,240] if acts==2 else [120,240,360]
	var ok:bool=acts in [2,3] and result.seconds==acts*30.0 and deploy==[acts*5,acts*5] and starts==expected_start and ends==expected_end and result.visual_act_count==0 and b.events==before and b.tick==before_tick and b.units==before_units and b.pending==before_pend and b.pending.is_empty() and b.peak_units<=B.CAP and schema and b.events[-1].kind=="match_decided" and int(counts.get("match_decided",0))==1 and int(counts.get("leader_active",0))<=2 and b.test_revived_in_act.max()<=3
	if acts==2:ok=ok and result.match_points.max()==2 and result.match_points.min()==0 and result.outcome_resolution=="two_act_wins"
	return {"ok":ok,"seconds":result.seconds,"winner":result.winner,"points":result.match_points,"resolution":result.outcome_resolution,"acts":result.stages,"deploys":deploy,"act_starts":starts,"act_ends":ends,"counts":counts,"h_leader":hl,"u_leader":ul,"h":h,"u":u,"event_hash":JSON.stringify(before).sha256_text(),"final_events_unchanged":b.events==before}

