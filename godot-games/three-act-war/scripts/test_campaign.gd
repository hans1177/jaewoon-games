# Standalone campaign Godot4.3 contract. Test paths only; optional verified Collection module callback if installed.
extends SceneTree
const C=preload("res://scripts/cards.gd")
const B=preload("res://scripts/battle.gd")
const S=preload("res://scripts/campaign.gd")
const D=preload("res://scripts/campaign_data.gd")
const POLICY={"win":3,"loss":0,"draw":0} # TEST ONLY, not approved game reward.
var checks:Dictionary={}
var collection
var cp:Array=[]
var mock_receipts:Dictionary={}
var callback_calls:=0
var actual_results:Dictionary={}
func check(k:String,ok:bool)->void:checks[k]=ok
func paths(prefix:String,tag:String)->Array:
	var stem:="user://"+prefix+"_test_campaign_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"_"+tag
	return [stem+"_a.cfg",stem+"_b.cfg"]
func corrupt(path:String)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("[campaign]\nstate = {");f.close()
func newest(p:Array)->String:
	var a:=S._read(p[0]);var b:=S._read(p[1])
	return p[0] if int(a.get("generation",0))>=int(b.get("generation",0)) else p[1]
func cleanup(p:Array)->void:
	for f in p:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
# Test callback mirrors supervisor contract; actual Collection grant is used when available.
func grant(receipt:String,report:Dictionary,side:int)->Dictionary:
	callback_calls+=1
	if collection!=null:return collection.grant_match_reward(receipt,report,side,POLICY,cp)
	if mock_receipts.has(receipt):return {"ok":true,"status":"already_granted"}
	mock_receipts[receipt]=true
	return {"ok":true,"status":"saved"}
func grant_then_interrupt(receipt:String,report:Dictionary,side:int)->Dictionary:
	var got:=grant(receipt,report,side)
	if got.ok:return {"ok":false,"error":"simulated_interruption_after_grant"}
	return got
func grant_count()->int:
	if collection!=null:
		var loaded:Dictionary=collection.load_collection(cp)
		return int(loaded.state.materials) / 3 if loaded.ok else -1
	return mock_receipts.size()
# Valid deterministic score-only fixture for progression loss/draw/win branches; not actual recorded battle.
func terminal_fixture(winner:int)->Dictionary:
	var n:=3 if winner<0 else 2;var stages:Array=[]
	for i in range(n):
		stages.append({"act":i+1,"human":1.0 if winner==0 else 0.0,"undead":1.0 if winner==1 else 0.0,"act_winner":winner})
	return {"winner":"무승부" if winner<0 else ["인간","언데드"][winner],"seconds":n*30,"decided_act":n,"match_points":[2 if winner==0 else 0,2 if winner==1 else 0],"stages":stages}
func _initialize()->void:
	if ResourceLoader.exists("res://scripts/collection.gd"):collection=load("res://scripts/collection.gd")
	cp=paths("collection","grant")
	var p:=paths("campaign","progress");var bad:=paths("campaign","bad")
	var fresh:=S.load_progress(p)
	check("fresh empty progress",fresh.ok and fresh.status=="fresh" and fresh.state.cleared.is_empty())
	var hv:=S.chapter_view(0,p);var uv:=S.chapter_view(1,p)
	check("two actual chapter titles and five stages each",hv.ok and uv.ok and hv.campaign_name=="무너지는 왕국" and hv.chapter_title=="불탄 서약" and uv.campaign_name=="죽음의 왕좌" and uv.chapter_title=="침묵한 이름들" and hv.stages.size()==5 and uv.stages.size()==5)
	check("first stage each faction independent, remaining locked",hv.stages[0].unlocked and uv.stages[0].unlocked and hv.stages.slice(1).all(func(x):return not x.unlocked) and uv.stages.slice(1).all(func(x):return not x.unlocked))
	var no_peek:=true
	for s in hv.stages+uv.stages:no_peek=no_peek and not s.has("opponent_deck") and s.before.size()==2 and s.victory.size()==2 and not s.defeat.is_empty() and s.dialogue_skippable
	check("review story 2 before 2 after one defeat skippable, visible map omits opponent deck",no_peek)
	var tests:Array=[];var costs=[63,67,70,73,80,66,69,70,80,76]
	for i in range(D.STAGE_IDS.size()):
		var id:String=D.STAGE_IDS[i];var s:Dictionary=D.STAGES[id]
		var valid:bool=C.validate(s.opponent_deck,s.opponent_faction)=="" and C.validate_leader(s.opponent_leader,s.opponent_faction) and s.cost==costs[i]
		var total:=0
		for card in s.opponent_deck:total+=int(C.CARDS[card][2])
		valid=valid and total==s.cost
		check(id+" exact fixture deck/leader/cost",valid)
		var b:=B.new()
		var e:String=b.begin(C.HUMAN_DECK,s.opponent_deck,"marshal",s.opponent_leader) if s.player_faction==0 else b.begin(s.opponent_deck,C.UNDEAD_DECK,s.opponent_leader,"immortal")
		if e=="":
			while not b.finished:b.step()
			var report:=b.result()
			actual_results[id]=report
			var ok:bool=report.seconds in [60.0,90.0] and report.stages.size() in [2,3] and not S._normalize_report(report).is_empty()
			tests.append({"id":id,"cost":total,"winner":report.winner,"seconds":report.seconds,"points":report.match_points,"ok":ok})
			check(id+" native fixture battle ended",ok)
		else:check(id+" native fixture battle ended",false)
	check("all ten exact opponents actual native battles",tests.size()==10 and tests.all(func(x):return x.ok))
	var init:=S.ensure_initialized(p)
	check("initial saved generation1",init.ok and init.state.generation==1 and S.ensure_initialized(p).state==init.state)
	check("locked later stage cannot start",not S.start_stage("H02","locked1",C.HUMAN_DECK,"marshal",p).ok)
	check("wrong faction deck or leader rejected",not S.start_stage("H01","bad1",C.UNDEAD_DECK,"immortal",p).ok and not S.start_stage("H01","bad2",C.HUMAN_DECK,"immortal",p).ok)
	var attempt:=S.start_stage("H01","h01-a",C.HUMAN_DECK,"marshal",p)
	check("stage begins exact native arguments",attempt.ok and attempt.battle.human_deck==C.HUMAN_DECK and attempt.battle.undead_deck==D.STAGES.H01.opponent_deck and attempt.battle.undead_leader=="immortal")
	check("stable attempt retry no new generation",S.start_stage("H01","h01-a",C.HUMAN_DECK,"marshal",p).status=="already_started" and S.load_progress(p).state.generation==2)
	check("attempt conflict and malformed completion rejected",not S.start_stage("H01","h01-a",C.HUMAN_DECK,"ironwall",p).ok and not S.finish_stage("h01-a",{"winner":"진행중"},p).ok and not S.finish_stage("unknown",terminal_fixture(0),p).ok)
	var hreport:Dictionary=actual_results.H01
	var used_real:bool=hreport.winner=="인간"
	if not used_real:hreport=terminal_fixture(0)
	var first:=S.finish_stage("h01-a",hreport,p)
	if not first.ok:print("first clear diagnostic: ",first)
	check("first victory opens next once and queues reward",first.ok and first.first_clear and first.outcome=="win" and first.reward_pending and first.next_stage=="H02" and S.chapter_view(0,p).stages[1].unlocked and S.chapter_view(0,p).cleared_count==1)
	var replay_finish:=S.finish_stage("h01-a",hreport,p)
	check("same actual completion replay no extra save or credit",replay_finish.ok and replay_finish.get("status","")=="already_finished" and S.load_progress(p).state.generation==3 and S.chapter_view(0,p).cleared_count==1)
	var serialized:Dictionary=JSON.parse_string(JSON.stringify(hreport,"",true,true))
	var serialized_finish:=S.finish_stage("h01-a",serialized,p)
	check("serialized completed report remains idempotent",serialized_finish.ok and serialized_finish.get("status","")=="already_finished" and S.load_progress(p).state.generation==3)
	check("completed attempt conflict rejected",not S.finish_stage("h01-a",terminal_fixture(1),p).ok and not S.start_stage("H01","h01-a",C.HUMAN_DECK,"marshal",p).ok)
	check("unearned first clear callback not invoked",not S.claim_first_clear("H02",Callable(self,"grant"),p).ok and callback_calls==0)
	var lost:=S.claim_first_clear("H01",Callable(self,"grant_then_interrupt"),p)
	check("actual grant-before-ack interruption leaves pending only",not lost.ok and lost.error=="reward_pending" and grant_count()==1 and S.chapter_view(0,p).stages[0].reward_pending)
	var claimed:=S.claim_first_clear("H01",Callable(self,"grant"),p)
	check("same stable receipt retries once and acknowledges",claimed.ok and claimed.receipt_id=="campaign-H01-first" and grant_count()==1 and not S.chapter_view(0,p).stages[0].reward_pending)
	var prev_calls:=callback_calls
	check("already claimed avoids callback",S.claim_first_clear("H01",Callable(self,"grant"),p).status=="already_claimed" and callback_calls==prev_calls and grant_count()==1)
	# Actual corruption after acknowledgement must recover pending generation, with external ledger still idempotent.
	corrupt(newest(p))
	var back:=S.load_progress(p)
	check("torn campaign latest generation falls back to pending reward",back.ok and back.status=="recovered" and back.state.generation==3 and not back.state.rewards.H01.claimed)
	check("repeat receipt after crash never double grants",S.claim_first_clear("H01",Callable(self,"grant"),p).ok and grant_count()==1)
	# Replay H01 via new attempt remains free and never creates new first reward.
	var again:=S.start_stage("H01","h01-b",C.HUMAN_DECK,"marshal",p)
	var replay:=S.finish_stage("h01-b",hreport,p)
	check("stage replay allowed but no material/progress double reward",again.ok and replay.ok and not replay.first_clear and S.chapter_view(0,p).cleared_count==1 and S.load_progress(p).state.rewards.size()==1)
	# Independent campaign loss and draw never unlock next stage or reward.
	var uattempt:=S.start_stage("U01","u01-loss",C.UNDEAD_DECK,"immortal",p)
	var loss:=S.finish_stage("u01-loss",terminal_fixture(0),p)
	check("loss leaves progression locked",uattempt.ok and loss.ok and loss.outcome=="loss" and not loss.first_clear and not S.chapter_view(1,p).stages[1].unlocked)
	var ud:=S.start_stage("U01","u01-draw",C.UNDEAD_DECK,"immortal",p)
	var udraw:=S.finish_stage("u01-draw",terminal_fixture(-1),p)
	check("draw leaves progression locked",ud.ok and udraw.ok and udraw.outcome=="draw" and not S.chapter_view(1,p).stages[1].unlocked)
	var uw:=S.start_stage("U01","u01-win",C.UNDEAD_DECK,"immortal",p)
	var win:=S.finish_stage("u01-win",terminal_fixture(1),p)
	check("independent U first win unlocks U02 only",uw.ok and win.ok and win.first_clear and S.chapter_view(1,p).stages[1].unlocked and S.chapter_view(0,p).cleared_count==1)
	var chapter_ok:=true
	for i in range(2,6):
		var id:String="H%02d"%i;var attempt_id:String="progress-"+id
		var a1:=S.start_stage(id,attempt_id,C.HUMAN_DECK,"marshal",p)
		var f1:=S.finish_stage(attempt_id,terminal_fixture(0),p)
		chapter_ok=chapter_ok and a1.ok and f1.ok and f1.first_clear
	var completed:=S.chapter_view(0,p)
	check("all five clear complete chapter, no fabricated next chapter",chapter_ok and completed.chapter_complete and completed.cleared_count==5 and not completed.next_chapter_available)
	check("six deterministic first-clear credits across campaigns, no automatic monetary grant",S.load_progress(p).state.cleared.size()==6 and S.load_progress(p).state.rewards.size()==6 and grant_count()==1)
	corrupt(bad[0]);corrupt(bad[1])
	var before0:=FileAccess.get_file_as_string(bad[0]);var before1:=FileAccess.get_file_as_string(bad[1])
	check("both corrupt block initialization and attempts, preserve files",not S.ensure_initialized(bad).ok and not S.start_stage("H01","unsafe",C.HUMAN_DECK,"marshal",bad).ok and FileAccess.get_file_as_string(bad[0])==before0 and FileAccess.get_file_as_string(bad[1])==before1)
	check("path safety no access to deck or collection",not S.load_progress(["user://decks_a.cfg","user://decks_b.cfg"]).ok and not S.load_progress(cp).ok)
	var fails:Array=[]
	for k in checks:
		if not checks[k]:fails.append(k)
	var proof={"pass":fails.is_empty(),"checks":checks,"failures":fails,"actual_battles":tests,"first_clear_used_real_H01":used_real,"reward_callback":"actual collection module" if collection!=null else "test-only idempotent mock","progression_score_only_fixtures":"explicit synthetic loss/draw/U win and H02-05, not actual victories","actual_material_grants":grant_count(),"scope":"functionality, not campaign difficulty or map/UI approval"}
	print(JSON.stringify(proof))
	if DirAccess.dir_exists_absolute("res://output"):
		var f:=FileAccess.open("res://output/campaign_receipt.json",FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(proof,"  "));f.close()
	for files in [p,bad,cp]:cleanup(files)
	quit(0 if fails.is_empty() else 1)

