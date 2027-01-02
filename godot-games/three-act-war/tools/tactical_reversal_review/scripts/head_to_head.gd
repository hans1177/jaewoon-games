extends "res://scripts/sequence_more_repair.gd"

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var n:int=int(args[0]); var seed:int=int(args[1]); var mode:String=args[2]
	var cells:Array=[0,4,8] if mode=="abc" else [9,10,13,15,16]
	var output:Array=[]; var fail:Array=[]
	var earlier:Dictionary={}
	if mode=="abc":
		earlier=JSON.parse_string(FileAccess.get_file_as_string("res://sequence_more_repaired_"+str(seed)+".json"))
	for id in cells:
		var f:Dictionary=make_fixture(int(id),n,seed)
		if f.has("error"):
			fail.append([id,f.error]);continue
		if mode=="abc":
			var sha:String=""
			for r in earlier.results:
				if r.id==id:sha=r.fixture_sha256
			if sha!=f.fixture_sha256:fail.append([id,"prior fixture sha mismatch"]);continue
		var rows:Array=[]
		for i in range(n):
			var case:Array=f.cases[i]
			var row:Dictionary={"budget":case[5],"case":i}
			var ok:bool=true
			if mode=="abc":
				var h:Array=[reorder_plan(case[0],0,2),reorder_plan(case[0],0,1),late_deck(case[0],0)]
				var u:Array=[reorder_plan(case[1],1,2),reorder_plan(case[1],1,1),late_deck(case[1],1)]
				for j in range(3):
					if not exact_multiset(case[0],h[j]) or not exact_multiset(case[1],u[j]) or Cards.validate(h[j],0)!="" or Cards.validate(u[j],1)!="":
						ok=false
				if ok:
					for j in range(3):
						for k in range(3):
							if j==k:continue
							var v:Dictionary=diag(h[j],u[k],f.hl,f.ul,0,3,true)
							if not v.ok:ok=false
							row["ABC"[j]+"ABC"[k]]=v
					row["human_decks"]=h;row["undead_decks"]=u
			else:
				if Cards.CARDS[f.off][4]!=0 or Cards.CARDS[f.on][4]!=0 or Cards.CARDS[f.off][2]!=Cards.CARDS[f.on][2]:
					ok=false
				if ok:
					var v0:Dictionary=diag(case[0],case[1],f.hl,f.ul,0,3,true)
					var v1:Dictionary=diag(case[2],case[3],f.hl,f.ul,0,3,true)
					if not v0.ok or not v1.ok:ok=false
					row["off"]=v0; row["on"]=v1;row["decks"]=case.slice(0,4);row["slot"]=case[4]
			if ok:rows.append(row)
			else:fail.append([id,i,"invalid"])
		output.append({"id":id,"hname":f.hname,"uname":f.uname,"hl":f.hl,"ul":f.ul,"fixture_sha256":f.fixture_sha256,"side":f.side,"off":f.off,"on":f.on,"rows":rows})
		print("cell ",id," rows ",rows.size())
	var result:Dictionary={"mode":mode,"n":n,"seed":seed,"results":output,"failures":fail}
	var out:=FileAccess.open("res://head_to_head_"+mode+"_"+str(seed)+".json",FileAccess.WRITE)
	out.store_string(JSON.stringify(result));out.close()
	print("RESULT failures=",fail.size())
	quit(0 if fail.is_empty() else 1)
