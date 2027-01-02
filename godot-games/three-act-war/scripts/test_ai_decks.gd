# Self-running actual Godot 4.3 AI-deck catalogue contract; no balance sweep or real save data.
extends SceneTree
const C=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const A=preload("res://scripts/ai_decks.gd")
var checks:Dictionary={}
var runs:Array=[]
const CORE={"wall":["ironwall_formation"],"charge":["cavalry","cavalry_charge","order"],"holy":["priest","bless","cleanse"],"revive":["necromancer","revive"],"summon":["necromancer","skeleton_legion"],"plague":["zombie","mist","plague_spread"]}
func check(k:String,ok:bool)->void:checks[k]=ok
func _initialize()->void:
	var all:=A.list_concepts()
	check("six concepts and three per faction",all.size()==6 and A.list_concepts(0).size()==3 and A.list_concepts(1).size()==3)
	check("three exact difficulty labels",A.DIFFICULTIES==["easy","normal","hard"])
	var seen:Dictionary={}
	for info in all:
		var old_cost:=0
		for difficulty in A.DIFFICULTIES:
			var d:=A.get_deck(info.id,difficulty)
			var key:String=info.id+":"+difficulty
			check(key+" valid deck and fixed leader",d.ok and d.deck.size()==15 and C.validate(d.deck,d.faction)=="" and C.validate_leader(d.leader,d.faction) and d.leader==info.leader)
			var total:=0;var act_ok:=true
			for i in range(3):
				var units:=0;var soldiers:=0;var cost:=0;var specials:Array=[]
				for id in d.deck.slice(i*5,i*5+5):
					var row:Array=C.CARDS[id];cost+=int(row[2]);soldiers+=int(row[4])
					if int(row[4])>0:units+=1
					else:specials.append(id)
				act_ok=act_ok and units>=2 and specials.size()<=3 and d.acts[i].unit_cards==units and d.acts[i].cost==cost and d.acts[i].soldiers==soldiers and d.acts[i].specials==specials
				total+=cost
			check(key+" exact metrics and tier cost progression",act_ok and total==d.total_cost and total<=90 and total>old_cost)
			old_cost=total
			var core_ok:=true
			for id in CORE[info.id]:core_ok=core_ok and id in d.deck
			check(key+" concept defining cards",core_ok)
			var fp:=JSON.stringify(d.deck).sha256_text()
			check(key+" distinct order/composition",not seen.has(fp))
			seen[fp]=true
			# Native engine accepts actual AI deck/leader against a fixed opposite starter.
			var b:=B.new()
			var error:String=b.begin(d.deck,C.UNDEAD_DECK,d.leader,"immortal") if d.faction==0 else b.begin(C.HUMAN_DECK,d.deck,"marshal",d.leader)
			var ok:=error==""
			if ok:
				while not b.finished:b.step()
				var result:=b.result()
				ok=ok and result.seconds in [60.0,90.0] and result.stages.size() in [2,3] and b.events[-1].kind=="match_decided" and b.peak_units<=B.CAP
				runs.append({"concept":info.id,"difficulty":difficulty,"faction":d.faction,"leader":d.leader,"cost":d.total_cost,"act_costs":d.acts.map(func(x):return x.cost),"seconds":result.seconds,"points":result.match_points,"winner":result.winner,"ok":ok})
			check(key+" native actual battle finished",ok)
	var x:=A.get_deck("wall","easy");var immutable:Array=x.deck.duplicate()
	x.deck[0]="bones";x.acts[0].cost=-1
	check("caller mutation does not change catalogue",A.get_deck("wall","easy").deck==immutable and A.get_deck("wall","easy").acts[0].cost>0)
	var seed_ok:=true;var selection:={}
	for faction in [0,1]:
		for difficulty in A.DIFFICULTIES:
			for seed in [10,11,42,20270103]:
				var p:=A.pick(faction,difficulty,seed);var q:=A.pick(faction,difficulty,seed)
				seed_ok=seed_ok and p.ok and p==q and p.faction==faction and p.difficulty==difficulty
				selection[p.concept]=true
	check("seed deterministic pick with no player argument",seed_ok)
	check("all selected concepts within six known",selection.keys().all(func(k):return k in A.CONCEPT_IDS))
	check("reject invalid faction/difficulty/concept",A.list_concepts(3).is_empty() and not A.pick(3,"easy",0).ok and not A.get_deck("none","easy").ok and not A.get_deck("wall","impossible").ok)
	check("18 unique native runs no stat mutation",runs.size()==18 and seen.size()==18 and runs.all(func(r):return r.ok))
	var fails:Array=[]
	for k in checks:
		if not checks[k]:fails.append(k)
	var proof={"pass":fails.is_empty(),"checks":checks,"failures":fails,"runs":runs,"scope":"functional 18 matches vs fixed opposite starter, not win-rate or difficulty superiority proof"}
	print(JSON.stringify(proof))
	if DirAccess.dir_exists_absolute("res://output"):
		var f:=FileAccess.open("res://output/ai_decks_receipt.json",FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(proof,"  "));f.close()
	quit(0 if fails.is_empty() else 1)

