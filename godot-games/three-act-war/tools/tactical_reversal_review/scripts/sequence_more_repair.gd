extends "res://scripts/tactical_compare.gd"
func reorder_plan(deck:Array,side:int,sacrifice:int)->Array:
	var d:Array=deck.duplicate()
	for step in range(10):
		var best:int=0;var bi:int=-1;var bj:int=-1
		for i in range(sacrifice*5,sacrifice*5+5):
			for j in range(15):
				if int(j/5)==sacrifice:continue
				var gain:int=int(Cards.CARDS[d[i]][2])-int(Cards.CARDS[d[j]][2])
				if gain<=best:continue
				var probe:Array=d.duplicate();var item:Variant=probe[i];probe[i]=probe[j];probe[j]=item
				if Cards.validate(probe,side)!="":continue
				best=gain;bi=i;bj=j
		if best<=0:break
		var item:Variant=d[bi];d[bi]=d[bj];d[bj]=item
	return d
func exact_multiset(a:Array,b:Array)->bool:
	var aa:Array=a.duplicate();var bb:Array=b.duplicate();aa.sort();bb.sort()
	return aa==bb and cost(a)==cost(b)
func canonical_diag(a:Dictionary,b:Dictionary)->bool:
	for key in ["w","acts","cast","active","revive","leader_revived","revive_per_act","peak","souls","decided_act"]:
		if JSON.stringify(a.get(key))!=JSON.stringify(b.get(key)):return false
	return true
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var n:int=int(args[0]);var seed:int=int(args[1]);var cells:Array=JSON.parse_string(args[2])
	var earlier:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://sequence_"+str(seed)+".json"))
	var incomplete:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://sequence_more_"+str(seed)+".json"))
	var output:Array=[];var fail:Array=[];var exact:int=0
	if incomplete.failures.size()!=cells.size()*3:
		printerr("unexpected failure count");quit(2);return
	for err in incomplete.failures:
		if err.size()!=3 or int(err[1]) not in [0,1,2] or err[2]!="baseline parity":
			printerr("unexpected earlier error ",err);quit(2);return
	for id in cells:
		var f:Dictionary=make_fixture(int(id),n,seed)
		var prior:Dictionary={}
		for rr in earlier.results:
			if rr.id==id:prior=rr;break
		var partial:Dictionary={}
		for rr in incomplete.results:
			if rr.id==id:partial=rr;break
		if partial.is_empty() or partial.rows.size()!=n-3 or partial.fixture_sha256!=f.fixture_sha256:
			fail.append([id,"partial mismatch"]);continue
		if f.has("error") or prior.is_empty() or prior.fixture_sha256!=f.fixture_sha256 or prior.rows.size()!=n:
			fail.append([id,"fixture parity"]);continue
		var rows:Array=[]
		for i in range(3):
			var case:Array=f.cases[i];var prior_row:Dictionary=prior.rows[i]
			var a:Dictionary=prior_row.base
			if i<3:
				var check:Dictionary=diag(case[0],case[1],f.hl,f.ul)
				if not check.ok or not canonical_diag(a,check):fail.append([id,i,"baseline parity"]);continue
				exact+=1
			var row:Dictionary={"base":a,"late_h":prior_row.late_h,"late_u":prior_row.late_u,"early_cost_h":prior_row.early_cost_h,"early_cost_u":prior_row.early_cost_u,"budget":case[5]}
			var valid:bool=true
			for side in [0,1]:
				var own:Array=case[side]
				for sacrifice in [2,1]:
					var reordered:Array=reorder_plan(own,side,sacrifice)
					if not exact_multiset(own,reordered) or Cards.validate(reordered,side)!="":
						fail.append([id,i,side,sacrifice,"illegal"]);valid=false;continue
					var v:Dictionary=diag(reordered,case[1],f.hl,f.ul) if side==0 else diag(case[0],reordered,f.hl,f.ul)
					if not v.ok:fail.append([id,i,side,sacrifice,"battle"]);valid=false;continue
					var key:String=("sweep_" if sacrifice==2 else "middle_sacrifice_")+("h" if side==0 else "u")
					row[key]=v
					row["cost_"+key]=[cost(own.slice(sacrifice*5,sacrifice*5+5)),cost(reordered.slice(sacrifice*5,sacrifice*5+5))]
			if valid:rows.append(row)
		rows.append_array(partial.rows)
		output.append({"id":id,"hname":f.hname,"uname":f.uname,"hl":f.hl,"ul":f.ul,"side":-1,"fixture_sha256":f.fixture_sha256,"rows":rows})
		print("DONE CELL ",id," rows ",rows.size())
	var result:Dictionary={"mode":"sequence_more","n":n,"seed":seed,"results":output,"failures":fail,"exact_parity_checks":exact}
	var file:=FileAccess.open("res://sequence_more_repaired_"+str(seed)+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result));file.close()
	print("RESULT sequence_more ",seed," parity=",exact," failures=",fail.size())
	quit(0 if fail.is_empty() else 1)
