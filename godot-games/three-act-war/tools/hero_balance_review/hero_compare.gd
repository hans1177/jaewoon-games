extends SceneTree
const BaseCards=preload("res://scripts/cards.gd")
const BaseBattle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards_heroes.gd")
const HeroBattle=preload("res://scripts/battle_heroes.gd")
const HEROES=["elysia","arden","valen","kyle","nechron","vermos","karmoth","mortia"]
const HERO_CAPS={"elysia_cast":12,"valen_counter":8,"kyle_survive":1,"kyle_counter":1,"nechron_summon":2,"vermos_spread":2,"mortia_soul":5}
func shuffle_valid(base:Array,faction:int,rng:RandomNumberGenerator)->Array:
	for attempts in range(1000):
		var a:=base.duplicate()
		for i in range(a.size()-1,0,-1):
			var z:=rng.randi_range(0,i)
			var t=a[i];a[i]=a[z];a[z]=t
		if BaseCards.validate(a,faction)=="":return a
	return []
func run(b,h:Array,u:Array)->Dictionary:
	var error: String=b.begin(h,u)
	if error!="":return {"invalid":error}
	while not b.finished:b.step()
	var rr: Dictionary=b.result()
	var deploy:=[0,0]
	for e in b.events:
		if e.kind=="deploy":deploy[e.side]+=1
	var winners:=[] 
	for a in rr.stages:
		winners.append(0 if a.human>a.undead else (1 if a.human<a.undead else 2))
	return {"winner":0 if rr.human>rr.undead else (1 if rr.human<rr.undead else 2),"scores":[rr.human,rr.undead],"acts":winners,"ok":rr.seconds==90.0 and rr.stages.size()==3 and deploy==[15,15] and b.peak_units<=80 and b.souls>=0 and b.souls<=20,"peak":b.peak_units}
func cfg_mode(key:String,scale:float)->Dictionary:
	return {"hp_scale":scale,"dmg_scale":scale}
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var mode: String=args[0] if args.size()>0 else "smoke"
	var n: int=int(args[1]) if args.size()>1 else 20
	var seed: int=int(args[2]) if args.size()>2 else 20270102
	var hero: String=args[3] if args.size()>3 else "all"
	var scale: float=float(args[4]) if args.size()>4 else 1.0
	var offset: int=int(args[5]) if args.size()>5 else 0
	var custom: Dictionary={}
	if args.size()>6:
		var parsed=JSON.parse_string(args[6])
		if not parsed is Dictionary:printerr("bad parameter JSON");quit(1);return
		custom=parsed
	var start_usec:=Time.get_ticks_usec()
	var rng:=RandomNumberGenerator.new();rng.seed=seed
	var cases:=[]
	for i in range(n+offset):
		var h:=shuffle_valid(BaseCards.HUMAN_DECK,0,rng)
		var u:=shuffle_valid(BaseCards.UNDEAD_DECK,1,rng)
		if h.is_empty() or u.is_empty():printerr("invalid shuffle");quit(1);return
		if i>=offset:cases.append([h,u])
	var base_rows:=[]
	var tested:=[]
	if hero=="all":tested=HEROES.duplicate()
	elif hero!="baseline":tested=[hero]
	var mismatch:=0
	var failures:=[]
	var baseline:=[0,0,0]
	var aggregate:={}
	for id in tested:
		aggregate[id]={"wins":[0,0,0],"paired":[0,0,0,0],"act_by_slot":[[0,0,0,0],[0,0,0,0],[0,0,0,0]],"metrics":{},"metrics_games":{},"peak":0,"sum_margin":0.0,"rows":[]}
	for ci in range(cases.size()):
		var pair:Array=cases[ci]
		var h:Array=pair[0]; var u:Array=pair[1]
		var base=BaseBattle.new()
		var control:=run(base,h,u)
		if not control.get("ok",false):failures.append(["base",ci])
		baseline[int(control.winner)]+=1
		if mode.begins_with("smoke") or mode.begins_with("baseline") or hero=="baseline":
			var unchanged=HeroBattle.new()
			var check:=run(unchanged,h,u)
			if check!=control or unchanged.events!=base.events or unchanged.result()!=base.result():mismatch+=1
		base_rows.append({"h":h,"u":u,"w":control.winner})
		for id in tested:
			var side:int=int(Cards.CARDS[id][0])
			var hh:Array=h.duplicate();var uu:Array=u.duplicate()
			var slot:int=hh.find("leon") if side==0 else uu.find("morden")
			if side==0:hh[slot]=id
			else:uu[slot]=id
			var new=HeroBattle.new()
			new.params=custom.get(id,cfg_mode(id,scale))
			var r:=run(new,hh,uu)
			if not r.get("ok",false):failures.append([id,ci,r]);continue
			var ag:Dictionary=aggregate[id]
			ag.wins[int(r.winner)]+=1; ag.peak=maxi(ag.peak,int(r.peak))
			var bw:int=1 if control.winner==side else 0
			var hw:int=1 if r.winner==side else 0
			ag.paired[2*bw+hw]+=1
			ag.act_by_slot[int(slot/5)][2*bw+hw]+=1
			ag.sum_margin+=float(r.scores[side]-r.scores[1-side])-float(control.scores[side]-control.scores[1-side])
			for k in new.metrics:
				ag.metrics[k]=float(ag.metrics.get(k,0.0))+float(new.metrics[k])
				if float(new.metrics[k])>0.0:ag.metrics_games[k]=int(ag.metrics_games.get(k,0))+1
				if HERO_CAPS.has(k) and float(new.metrics[k])>float(HERO_CAPS[k]):failures.append([id,ci,k,new.metrics[k]])
			if int(new.state.karmoth_layers)>5:failures.append([id,ci,"layers"])
			ag.rows.append([slot,control.winner,r.winner,control.acts,r.acts,control.scores,r.scores])
	for id in aggregate:aggregate[id].avg_margin_delta=aggregate[id].sum_margin/n
	var summary={"fixture_sha256":JSON.stringify(cases).sha256_text(),"offset":offset,"params":custom,"mode":mode,"n":n,"seed":seed,"hero":hero,"scale":scale,"baseline":baseline,"regression_mismatch":mismatch,"failures":failures,"heroes":aggregate,"elapsed_s":(Time.get_ticks_usec()-start_usec)/1000000.0}
	var fn: String="res://"+mode+"_"+hero+"_"+str(scale)+"_"+str(offset)+".json"
	var f:=FileAccess.open(fn,FileAccess.WRITE)
	f.store_string(JSON.stringify(summary)); f.close()
	var small:=summary.duplicate(true)
	for id in small.heroes:small.heroes[id].erase("rows")
	print(JSON.stringify(small))
	quit(0 if failures.is_empty() and mismatch==0 else 1)

