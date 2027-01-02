# Self-running Godot 4.3 collection contract. Only isolated collection_test_* files.
extends SceneTree
const C=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const S=preload("res://scripts/collection.gd")
const POLICY={"win":7,"loss":3,"draw":5} # TEST ONLY; not game rewards.
const PACKS={"test_alpha":["shield","earthquake","silence"],"test_beta":["earthquake","arrow_rain"],"bad_unknown":["unknown"],"bad_duplicate":["shield","shield"]} # TEST ONLY; not commercial catalog.
const DUP=2 # TEST ONLY.
var checks:Dictionary={}
var records:Array=[]
func check(name:String,ok:bool)->void:checks[name]=ok
func paths(prefix:String)->Array:
	var stem:="user://collection_test_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"_"+prefix
	return [stem+"_a.cfg",stem+"_b.cfg"]
func corrupt(path:String)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("[collection]\nstate = {");f.close()
func newest(p:Array)->String:
	var a:=S._read(p[0]);var b:=S._read(p[1])
	return p[0] if int(a.get("generation",0))>=int(b.get("generation",0)) else p[1]
func cleanup(p:Array)->void:
	for f in p:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
func _initialize()->void:
	var p:=paths("main")
	var q:=paths("restore")
	var r:=paths("bad")
	var fresh:=S.load_collection(p)
	var union:Dictionary={}
	for id in C.HUMAN_DECK+C.UNDEAD_DECK:union[id]=true
	check("starter exact union 26 and no save before initialization",fresh.ok and fresh.status=="fresh" and fresh.state.owned.size()==26 and union.size()==26 and not FileAccess.file_exists(p[0]) and not FileAccess.file_exists(p[1]))
	var locked_ok:=true
	for id in C.CARDS:
		locked_ok=locked_ok and S.owns(fresh.state,id)==union.has(id)
	check("new eight locked and future hero unknown locked",locked_ok and not S.owns(fresh.state,"nechron") and not S.owns(fresh.state,"elysia"))
	check("starter owned legal duplicate slots",S.validate_owned_deck(fresh.state,C.HUMAN_DECK,0)=="" and S.validate_owned_deck(fresh.state,C.UNDEAD_DECK,1)=="")
	var locked_deck:=C.HUMAN_DECK.duplicate();locked_deck[3]="earthquake"
	check("legal deck containing locked card denied",C.validate(locked_deck,0)=="" and S.validate_owned_deck(fresh.state,locked_deck,0)!="")
	var init:=S.ensure_initialized(p)
	check("first write verified generation1",init.ok and init.state.generation==1 and S.load_collection(p).state==init.state and FileAccess.file_exists(p[0]) and not FileAccess.file_exists(p[1]))
	check("initialize idempotent",S.ensure_initialized(p).state==init.state)
	var b:=B.new();var er:=b.begin(C.HUMAN_DECK,C.UNDEAD_DECK)
	while not b.finished:b.step()
	var report:=b.result()
	check("actual native finished battle",er=="" and report.winner in ["인간","언데드"] and report.seconds==60.0 and report.stages.size()==2)
	var winner_side:int=0 if report.winner=="인간" else 1
	var reward:=S.grant_match_reward("actual-match-001",report,winner_side,POLICY,p)
	check("actual match win grants exactly policy amount",reward.ok and reward.outcome=="win" and reward.materials_added==7 and reward.state.materials==7 and reward.state.generation==2)
	check("rotating second generation",FileAccess.file_exists(p[1]) and S._read(p[0]).generation==1 and S._read(p[1]).generation==2)
	var replay:=S.grant_match_reward("actual-match-001",report,winner_side,POLICY,p)
	check("match replay no duplicate and no new generation",replay.ok and replay.status=="already_granted" and replay.state==reward.state)
	var restored_report:Dictionary=JSON.parse_string(JSON.stringify(report,"",true,true))
	var serialized_reward:=S.grant_match_reward("actual-match-001",restored_report,winner_side,POLICY,p)
	check("serialized identical match receipt idempotent",serialized_reward.ok and serialized_reward.get("state",{})==reward.state)
	if not serialized_reward.ok:print("serialized receipt diagnostic: ",serialized_reward)
	check("same match ID conflict rejected",not S.grant_match_reward("actual-match-001",report,1-winner_side,POLICY,p).ok and S.load_collection(p).state==reward.state)
	check("malformed terminal report cannot grant",not S.grant_match_reward("invalid-match",{"winner":"진행중"},0,POLICY,p).ok)
	check("not an approved policy if incomplete",not S.grant_match_reward("bad-policy",report,0,{"win":5},p).ok)
	var pack:=S.grant_fixed_pack("receipt-alpha-1","test_alpha",PACKS,DUP,p)
	check("fixed pack exact locked cards unlock, owned duplicate materials",pack.ok and pack.state.materials==9 and pack.new_cards==["earthquake","silence"] and pack.materials_added==2 and pack.state.owned.size()==28 and S.owns(pack.state,"earthquake") and S.validate_owned_deck(pack.state,locked_deck,0)=="")
	check("fixed pack no duplicate grant",S.grant_fixed_pack("receipt-alpha-1","test_alpha",PACKS,DUP,p).state==pack.state)
	check("receipt conflict and catalog duplicate/unknown fail atomically",not S.grant_fixed_pack("receipt-alpha-1","test_beta",PACKS,DUP,p).ok and not S.grant_fixed_pack("invalid-card","bad_unknown",PACKS,DUP,p).ok and not S.grant_fixed_pack("dupe-list","bad_duplicate",PACKS,DUP,p).ok and S.load_collection(p).state==pack.state)
	# Torn newest generation leaves exact previous state, not a fresh collection.
	var broken:=newest(p);corrupt(broken)
	var recovered:=S.load_collection(p)
	check("actual torn write recovers older generation and receipt ledger",recovered.ok and recovered.status=="recovered" and recovered.state==reward.state)
	check("older reward still idempotent across recovery",S.grant_match_reward("actual-match-001",report,winner_side,POLICY,p).state==reward.state)
	var replay_pack:=S.grant_fixed_pack("receipt-alpha-1","test_alpha",PACKS,DUP,p)
	check("lost torn pack can be replayed exactly once",replay_pack.ok and replay_pack.state==pack.state and S.grant_fixed_pack("receipt-alpha-1","test_alpha",PACKS,DUP,p).state==pack.state)
	# Valid ConfigFile with corrupted checksum also falls back.
	var cfg:=ConfigFile.new();var path:=newest(p);cfg.load(path);cfg.set_value("collection","sha256","bogus");cfg.save(path)
	check("checksum corruption rejected",S.load_collection(p).state==reward.state)
	var repaired:=S.grant_fixed_pack("receipt-alpha-1","test_alpha",PACKS,DUP,p)
	check("checksum recovery regrant no duplicate",repaired.ok and repaired.state==pack.state)
	var lose:=S.grant_match_reward("actual-match-loss-002",report,1-winner_side,POLICY,p)
	check("loss deterministic no RNG",lose.ok and lose.outcome=="loss" and lose.materials_added==3 and lose.state.materials==12)
	var draw_report={"winner":"무승부","seconds":90,"decided_act":3,"match_points":[0,0],"stages":[{"act":1,"human":1,"undead":1,"act_winner":-1},{"act":2,"human":2,"undead":2,"act_winner":-1},{"act":3,"human":0,"undead":0,"act_winner":-1}]}
	var draw:=S.grant_match_reward("test-draw-003",draw_report,0,POLICY,p)
	check("draw deterministic no RNG",draw.ok and draw.outcome=="draw" and draw.materials_added==5 and draw.state.materials==17)
	var receipts=[{"receipt_id":"r-alpha","pack_id":"test_alpha"},{"receipt_id":"r-beta","pack_id":"test_beta"},{"receipt_id":"r-alpha","pack_id":"test_alpha"}]
	var restored:=S.restore_packs(receipts,PACKS,DUP,q)
	check("restore prior receipts on fresh install exactly once",restored.ok and restored.restored==2 and restored.materials_added==4 and restored.state.owned.size()==29 and restored.state.materials==4 and restored.state.generation==1)
	check("restore idempotent across reload, no write",S.restore_packs(receipts,PACKS,DUP,q).state==restored.state and S.load_collection(q).state==restored.state)
	var invalid_batch=[{"receipt_id":"unapplied","pack_id":"test_beta"},{"receipt_id":"bad","pack_id":"missing"}]
	check("restore invalid later receipt atomic",not S.restore_packs(invalid_batch,PACKS,DUP,q).ok and S.load_collection(q).state==restored.state)
	check("restore conflicting prior receipt atomic",not S.restore_packs([{"receipt_id":"r-alpha","pack_id":"test_beta"}],PACKS,DUP,q).ok and S.load_collection(q).state==restored.state)
	check("restore and direct grant share receipt id namespace",S.grant_fixed_pack("r-alpha","test_alpha",PACKS,DUP,q).state==restored.state)
	# Both damaged files: block reset/restore/reward and preserve data.
	corrupt(r[0]);corrupt(r[1])
	var before0:=FileAccess.get_file_as_string(r[0]);var before1:=FileAccess.get_file_as_string(r[1])
	check("both corrupt no silent reset",not S.load_collection(r).ok and not S.ensure_initialized(r).ok and not S.restore_packs(receipts,PACKS,DUP,r).ok and not S.grant_match_reward("match-004",report,winner_side,POLICY,r).ok and FileAccess.get_file_as_string(r[0])==before0 and FileAccess.get_file_as_string(r[1])==before1)
	check("path isolation rejects same/unrelated paths",not S.load_collection(["user://decks_a.cfg","user://decks_b.cfg"]).ok and not S.load_collection([p[0],p[0]]).ok)
	records.append({"actual_battle":{"winner":report.winner,"seconds":report.seconds,"points":report.match_points},"initial_generation":init.state.generation,"reward_generation":reward.state.generation,"pack_generation":pack.state.generation,"recovered_generation":recovered.state.generation,"restored_generation":restored.state.generation,"material_final":draw.state.materials,"restored_material":restored.state.materials})
	var fail:Array=[]
	for k in checks:
		if not checks[k]:fail.append(k)
	var proof={"pass":fail.is_empty(),"checks":checks,"failures":fail,"records":records,"policy":"test-only; no real pricing/catalog/purchase"}
	print(JSON.stringify(proof))
	if DirAccess.dir_exists_absolute("res://output"):
		var f:=FileAccess.open("res://output/collection_receipt.json",FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(proof,"  "));f.close()
	for pp in [p,q,r]:cleanup(pp)
	quit(0 if fail.is_empty() else 1)
