extends "res://scripts/sequence_more.gd"
func deployment(deck:Array)->Array:
	var stages2:Array=[]
	for a in range(3):
		var slots:Array=deck.slice(a*5,a*5+5)
		var troop:int=0;var hp:float=0.0;var dps:float=0.0;var spells:int=0
		for id in slots:
			var c:Array=Cards.CARDS[id]
			var count:int=int(c[4]);troop+=count
			hp+=float(c[5])*count
			if count==0:spells+=1
			elif float(c[8])>0.0 and c[3]!="heal":dps+=float(c[6])*count/float(c[8])
		stages2.append({"slots":slots,"cost":cost(slots),"troop":troop,"spawn_hp":hp,"raw_dps":dps,"specials":spells})
	return stages2
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var n:int=int(args[0]);var seed:int=int(args[1]);var cells:Array=JSON.parse_string(args[2])
	var records:Array=[];var failed:Array=[]
	for id in cells:
		var f:Dictionary=make_fixture(int(id),n,seed)
		if f.has("error"):failed.append(f.error);continue
		var rows:Array=[]
		for case in f.cases:
			var row:Dictionary={"budget":case[5]}
			for side in [0,1]:
				var own:Array=case[side]
				var names:Array=["base","early","middle","late"]
				var decks2:Array=[own,reorder_plan(own,side,2),reorder_plan(own,side,1),late_deck(own,side)]
				var sidekey:String="h" if side==0 else "u"
				for i in range(decks2.size()):
					var d:Array=decks2[i]
					if Cards.validate(d,side)!="" or not exact_multiset(own,d):failed.append([id,side,names[i]]);continue
					row[sidekey+"_"+names[i]]=deployment(d)
			rows.append(row)
		records.append({"id":id,"hname":f.hname,"uname":f.uname,"hl":f.hl,"ul":f.ul,"fixture_sha256":f.fixture_sha256,"rows":rows})
	var file:=FileAccess.open("res://fixture_audit_"+str(seed)+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"n":n,"seed":seed,"results":records,"failures":failed}));file.close()
	print("FIXTURE AUDIT ",seed," failures=",failed.size())
	quit(0 if failed.is_empty() else 1)
