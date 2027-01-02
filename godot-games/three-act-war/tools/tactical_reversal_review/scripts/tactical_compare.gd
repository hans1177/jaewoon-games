extends "res://scripts/counter_compare.gd"
const BaseBattle=preload("res://scripts/battle_base.gd")
func diag(h:Array,u:Array,hl:String,ul:String,area:int=0,cap:int=3,original:bool=false,area_side:int=-1,area_card:String="")->Dictionary:
	var b:RefCounted=BaseBattle.new() if original else B.new()
	if not original:
		b.diagnostic_revive_cap=cap
		b.diagnostic_area_min=area
		b.diagnostic_area_side=area_side
		b.diagnostic_area_card=area_card
	if b.begin(h,u,hl,ul)!="":return {"ok":false}
	while not b.finished:b.step()
	var rr:Dictionary=b.result()
	var acts:Array=[]
	for s in rr.stages:acts.append(0 if s.act_winner==0 else (1 if s.act_winner==1 else 2))
	var w:int=win(rr.winner)
	var casts:Dictionary={}
	var area_values:Dictionary={}
	var active:Array=[0,0]
	var deploy:Array=[0,0]
	var revive_count:int=0
	var leader_revived:int=0
	var revive_acts:Array=[]
	var contested_limit:int=240 if rr.decided_act==2 else 360
	var actual_deploy:Array=[0,0]
	for e in b.events:
		if e.kind=="deploy":actual_deploy[e.side]+=1
		if e.tick>=contested_limit:continue
		if e.kind=="spell":
			var key:String=str(e.side)+":"+e.card
			casts[key]=int(casts.get(key,0))+1
		if e.kind=="diagnostic_area_targets":
			var key:String=str(e.side)+":"+e.card
			var values:Array=area_values.get(key,[])
			values.append(int(e.value))
			area_values[key]=values
		if e.kind=="leader_active":
			active[e.side]+=1
			if e.card=="immortal":leader_revived+=int(e.value)
		if e.kind=="deploy":deploy[e.side]+=1
		if e.kind=="revive":
			revive_count+=1
			revive_acts.append(int(e.tick/120))
	var effective_cap:int=cap if ul=="immortal" else 3
	var contested_revives:Array=b.test_revived_in_act.duplicate()
	if contested_limit==240:contested_revives[2]=0
	var ok:bool=rr.seconds==90.0 and rr.stages.size()==3 and actual_deploy==[15,15] and deploy==([10,10] if contested_limit==240 else [15,15]) and active[0]<=1 and active[1]<=1 and b.souls>=0 and b.souls<=20 and b.peak_units<=80 and b.test_revived_in_act.max()<=effective_cap and rr.match_points.max()<=2 and w==(0 if acts.count(0)>=2 else (1 if acts.count(1)>=2 else 2))
	if area>0:
		var target_key:String=str(area_side)+":"+area_card
		for v in area_values.get(target_key,[]):
			if int(v)<area:ok=false
	return {"ok":ok,"w":w,"acts":acts,"cast":casts,"area":area_values,"active":active,"revive":revive_count,"leader_revived":leader_revived,"revive_per_act":contested_revives,"peak":b.peak_units,"souls":b.souls,"decided_act":rr.decided_act}
func same_diag(a:Dictionary,b:Dictionary)->bool:
	for k in ["w","acts","cast","active","revive","leader_revived","revive_per_act","peak","souls"]:
		if a[k]!=b[k]:return false
	return true
func late_deck(deck:Array,side:int)->Array:
	# Greedy legal swaps only. Same multiset and total budget, no new resources,
	# no changed timing/tempo/units. Sorted by maximum cost reduction and deterministic indexes.
	var d:Array=deck.duplicate()
	for step in range(10):
		var best:int=0;var bi:int=-1;var bj:int=-1
		for i in range(5):
			for j in range(5,15):
				var gain:int=int(Cards.CARDS[d[i]][2])-int(Cards.CARDS[d[j]][2])
				if gain<=best:continue
				var probe:Array=d.duplicate()
				var item:Variant=probe[i];probe[i]=probe[j];probe[j]=item
				if Cards.validate(probe,side)!="":continue
				best=gain;bi=i;bj=j
		if best<=0:break
		var item:Variant=d[bi];d[bi]=d[bj];d[bj]=item
	return d
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var mode:String=args[0];var n:int=int(args[1]);var seed:int=int(args[2])
	var cells:Array=JSON.parse_string(args[3])
	var output:Array=[]
	var failures2:Array=[]
	var exact_checks:int=0
	for id in cells:
		var f:Dictionary=make_fixture(int(id),n,seed)
		if f.has("error"):
			failures2.append([id,f.error]);continue
		var rows:Array=[]
		var i:int=0
		for case in f.cases:
			var a:Dictionary=diag(case[0],case[1],f.hl,f.ul)
			if not a.ok:failures2.append([id,i,"baseline"]);continue
			if i<3:
				var orig:Dictionary=diag(case[0],case[1],f.hl,f.ul,0,3,true)
				if not orig.ok or not same_diag(a,orig):failures2.append([id,i,"instrumentation parity"]);continue
				exact_checks+=1
			var row:Dictionary={"base":a,"budget":case[5]}
			if mode in ["area","area_targeted"]:
				var current:Dictionary=diag(case[2],case[3],f.hl,f.ul)
				var gate:Dictionary=diag(case[2],case[3],f.hl,f.ul,3,3,false,f.side,f.on)
				if not current.ok or not gate.ok:failures2.append([id,i,"area"]);continue
				row["current"]=current;row["gate3"]=gate;row["slot"]=case[4]
			elif mode=="revive":
				var c4:Dictionary=diag(case[0],case[1],f.hl,f.ul,0,4)
				var c5:Dictionary=diag(case[0],case[1],f.hl,f.ul,0,5)
				if not c4.ok or not c5.ok:failures2.append([id,i,"revive"]);continue
				row["cap4"]=c4;row["cap5"]=c5
			elif mode=="sequence":
				var hh:Array=late_deck(case[0],0);var uu:Array=late_deck(case[1],1)
				var tmp_h:Array=hh.duplicate();var tmp_u:Array=uu.duplicate();var base_h:Array=case[0].duplicate();var base_u:Array=case[1].duplicate()
				tmp_h.sort();tmp_u.sort();base_h.sort();base_u.sort()
				if tmp_h!=base_h or tmp_u!=base_u or Cards.validate(hh,0)!="" or Cards.validate(uu,1)!="":failures2.append([id,i,"sequence fixture"]);continue
				var late_h:Dictionary=diag(hh,case[1],f.hl,f.ul)
				var late_u:Dictionary=diag(case[0],uu,f.hl,f.ul)
				if not late_h.ok or not late_u.ok:failures2.append([id,i,"sequence"]);continue
				row["late_h"]=late_h;row["late_u"]=late_u
				row["early_cost_h"]=[cost(case[0].slice(0,5)),cost(hh.slice(0,5))]
				row["early_cost_u"]=[cost(case[1].slice(0,5)),cost(uu.slice(0,5))]
			rows.append(row);i+=1
		output.append({"id":id,"hname":f.hname,"uname":f.uname,"hl":f.hl,"ul":f.ul,"side":f.side,"on":f.on,"off":f.off,"fixture_sha256":f.fixture_sha256,"rows":rows})
		print("DONE CELL ",id," rows ",rows.size())
	var result:Dictionary={"mode":mode,"n":n,"seed":seed,"results":output,"failures":failures2,"exact_parity_checks":exact_checks}
	var file:=FileAccess.open("res://"+mode+"_"+str(seed)+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result));file.close()
	print("RESULT ",mode," ",seed," parity=",exact_checks," failures=",failures2.size())
	quit(0 if failures2.is_empty() else 1)
