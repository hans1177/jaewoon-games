# Campaign pilot backend only. Two chapters, exact ten stages, progress + pending first-clear rewards.
extends RefCounted
const Cards=preload("res://scripts/cards.gd")
const Data=preload("res://scripts/campaign_data.gd")
const PATHS=["user://campaign_a.cfg","user://campaign_b.cfg"]
const VERSION=1
const MAX_SAFE_INT=9007199254740991

# Return initial independent progress; no file writes.
static func fresh_state()->Dictionary:
	return {"version":VERSION,"generation":0,"cleared":[],"attempts":{},"rewards":{}}

# Return whether the two injected paths are separate campaign-only user files.
static func _paths_ok(paths:Array)->bool:
	if paths.size()!=2 or paths[0]==paths[1]:return false
	for p in paths:
		if not p is String:return false
		var file:String=p.trim_prefix("user://")
		if not p.begins_with("user://") or file.contains("/") or not file.begins_with("campaign_") or not file.ends_with(".cfg"):return false
	return true

# Receipt/attempt IDs are stable bounded ASCII, no path separators.
static func _id_ok(id:Variant)->bool:
	if not id is String or id.is_empty() or id.length()>128:return false
	for i in range(id.length()):
		var c:int=id.unicode_at(i)
		if not (c>=48 and c<=57 or c>=65 and c<=90 or c>=97 and c<=122 or c in [45,46,95]):return false
	return true

# Expose only valid literal stages from the approved pilot data, with copy isolation.
static func _stage(stage_id:String)->Dictionary:
	if not Data.STAGES.has(stage_id):return {}
	var s:Dictionary=Data.STAGES[stage_id].duplicate(true)
	if C_invalid(s):return {}
	return s

# Verify actual opponent deck/leader on current Cards, no hidden bonuses.
static func C_invalid(s:Dictionary)->bool:
	return Cards.validate(s.opponent_deck,s.opponent_faction)!="" or not Cards.validate_leader(s.opponent_leader,s.opponent_faction)

# Validate a real terminal battle report and return canonical data for durable reward idempotency.
static func _normalize_report(report:Variant)->Dictionary:
	if not report is Dictionary or not report.has_all(["winner","seconds","stages","match_points","decided_act"]):return {}
	if not report.winner is String or not report.stages is Array or not report.match_points is Array:return {}
	var n:int=report.stages.size()
	if n not in [2,3] or report.decided_act!=n or not (report.seconds is int or report.seconds is float) or float(report.seconds)!=float(n*30):return {}
	if report.match_points.size()!=2:return {}
	var points:=[0,0];var stages:Array=[];var h:=0.0;var u:=0.0
	for i in range(n):
		var st:Variant=report.stages[i]
		if not st is Dictionary or not st.has_all(["act","human","undead","act_winner"]):return {}
		if st.act!=i+1 or not (st.human is int or st.human is float) or not (st.undead is int or st.undead is float):return {}
		h=float(st.human);u=float(st.undead)
		if not is_finite(h) or not is_finite(u) or h<0 or u<0:return {}
		var won:int=0 if h>u else (1 if u>h else -1)
		if st.act_winner!=won:return {}
		if won>=0:points[won]+=1
		if points.max()>=2 and i<n-1:return {}
		stages.append({"act":i+1,"human":h,"undead":u,"act_winner":won})
	for i in range(2):
		if not (report.match_points[i] is int or report.match_points[i] is float) or float(report.match_points[i])!=float(points[i]):return {}
	if n==2 and points.max()!=2:return {}
	var winner:String="인간" if points[0]>=2 else ("언데드" if points[1]>=2 else ("인간" if h>u else ("언데드" if u>h else "무승부")))
	if report.winner!=winner:return {}
	return {"winner":winner,"seconds":n*30,"decided_act":n,"match_points":points,"stages":stages}

# Store canonical reports as full-precision JSON strings: ConfigFile truncates raw Variant floats.
static func _report_json(normalized:Dictionary)->String:
	return JSON.stringify(normalized,"",true,true)

# Decode a persisted report string back into normalized validated terminal values.
static func _decode_report(value:Variant)->Dictionary:
	if not value is String or value.is_empty():return {}
	return _normalize_report(JSON.parse_string(value))

# Compare canonical restored result semantics, allowing only floating round-trip noise in power values.
static func _same_report(a:Dictionary,b:Dictionary)->bool:
	if a.is_empty() or b.is_empty() or a.winner!=b.winner or a.seconds!=b.seconds or a.match_points!=b.match_points or a.stages.size()!=b.stages.size():return false
	for i in range(a.stages.size()):
		var x:Dictionary=a.stages[i];var y:Dictionary=b.stages[i]
		if x.act!=y.act or x.act_winner!=y.act_winner:return false
		for side in ["human","undead"]:
			if absf(float(x[side])-float(y[side]))>1e-9*maxf(1.0,absf(float(y[side]))):return false
	return true

# Return the stable first-clear collection receipt ID for this stage (single local profile).
static func reward_id(stage_id:String)->String:
	return "campaign-"+stage_id+"-first"

# Return whether a state is canonical, prerequisite-consistent, and all earned rewards have ledgers.
static func _state_ok(value:Variant)->bool:
	if not value is Dictionary or value.size()!=5 or not value.has_all(["version","generation","cleared","attempts","rewards"]):return false
	if not value.version is int or value.version!=VERSION or not value.generation is int or value.generation<0 or value.generation>MAX_SAFE_INT:return false
	if not value.cleared is Array or not value.attempts is Dictionary or not value.rewards is Dictionary:return false
	var seen:Dictionary={}
	for id in value.cleared:
		if not id is String or not Data.STAGES.has(id) or seen.has(id):return false
		var s:Dictionary=Data.STAGES[id]
		if s.previous!="" and not seen.has(s.previous):return false
		seen[id]=true
	if value.rewards.size()!=seen.size():return false
	for id in value.rewards:
		if not seen.has(id):return false
		var item:Variant=value.rewards[id]
		if not item is Dictionary or not item.has_all(["receipt_id","report","claimed"]) or not item.claimed is bool or item.receipt_id!=reward_id(id):return false
		var report:=_decode_report(item.report)
		if report.is_empty() or report.winner!=["인간","언데드"][Data.STAGES[id].player_faction]:return false
	for id in value.attempts:
		if not _id_ok(id):return false
		var a:Variant=value.attempts[id]
		if not a is Dictionary or not a.has_all(["stage_id","deck","leader","status","report"]) or not a.stage_id is String or not Data.STAGES.has(a.stage_id) or not a.deck is Array or not a.leader is String:return false
		var faction:int=Data.STAGES[a.stage_id].player_faction
		if Cards.validate(a.deck,faction)!="" or not Cards.validate_leader(a.leader,faction):return false
		if a.status=="active":
			if a.report!="":return false
		elif a.status=="finished":
			var report:=_decode_report(a.report)
			if report.is_empty():return false
		else:return false
	return true

# Compute snapshot integrity checksum; it detects torn/corrupt data, not malicious edits.
static func _fingerprint(value:Variant)->String:
	return JSON.stringify(value,"",true,true).sha256_text()

# Load a single verified generation, or empty on corruption.
static func _read(path:String)->Dictionary:
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return {}
	var state:Variant=cfg.get_value("campaign","state",null)
	var hash_:Variant=cfg.get_value("campaign","sha256",null)
	if not _state_ok(state) or state.generation<1 or not hash_ is String or hash_!=_fingerprint(state):return {}
	return state

# Load latest valid campaign generation, never silently reset existing bad files.
static func load_progress(paths:Array=PATHS)->Dictionary:
	if not _paths_ok(paths):return {"ok":false,"error":"invalid_paths"}
	var a:=_read(paths[0]);var b:=_read(paths[1]);var ga:=int(a.get("generation",0));var gb:=int(b.get("generation",0))
	if ga==0 and gb==0:
		if FileAccess.file_exists(paths[0]) or FileAccess.file_exists(paths[1]):return {"ok":false,"error":"both_generations_invalid"}
		return {"ok":true,"status":"fresh","state":fresh_state()}
	if ga==gb and a!=b:return {"ok":false,"error":"generation_conflict"}
	var state:Dictionary=a if ga>=gb else b
	var recovered:bool=(FileAccess.file_exists(paths[0]) and ga==0) or (FileAccess.file_exists(paths[1]) and gb==0)
	return {"ok":true,"status":"recovered" if recovered else "saved","state":state.duplicate(true)}

# Save into older slot, preserving latest valid generation; verify complete state after write.
static func _commit(next:Dictionary,expected:Dictionary,paths:Array)->Dictionary:
	var loaded:=load_progress(paths)
	if not loaded.ok:return loaded
	if loaded.state!=expected:return {"ok":false,"error":"generation_conflict"}
	if not _state_ok(next) or int(expected.generation)>=MAX_SAFE_INT:return {"ok":false,"error":"invalid_state"}
	var state:=next.duplicate(true);state.generation=int(expected.generation)+1
	var a:=_read(paths[0]);var b:=_read(paths[1])
	var path:String=paths[0] if int(a.get("generation",0))<=int(b.get("generation",0)) else paths[1]
	var cfg:=ConfigFile.new();cfg.set_value("campaign","state",state);cfg.set_value("campaign","sha256",_fingerprint(state))
	if cfg.save(path)!=OK:return {"ok":false,"error":"save_failed"}
	if _read(path)!=state:return {"ok":false,"error":"verification_failed"}
	return {"ok":true,"status":"saved","state":state}

# Initialize fresh campaign state; an existing save is returned as-is.
static func ensure_initialized(paths:Array=PATHS)->Dictionary:
	var loaded:=load_progress(paths)
	if not loaded.ok or loaded.status!="fresh":return loaded
	return _commit(loaded.state,loaded.state,paths)

# Return whether a known stage can be entered: each faction's first stage independent, then sequential.
static func is_unlocked(state:Dictionary,stage_id:String)->bool:
	if not Data.STAGES.has(stage_id):return false
	var previous:String=Data.STAGES[stage_id].previous
	return previous=="" or previous in state.get("cleared",[])

# Return one chapter's map/dialogues/clear status only; do not expose full opponent deck.
static func chapter_view(faction:int,paths:Array=PATHS)->Dictionary:
	if faction not in [0,1]:return {"ok":false,"error":"invalid_faction"}
	var loaded:=load_progress(paths)
	if not loaded.ok:return loaded
	var stages:Array=[];var count:=0;var name_:String="";var title:String=""
	for id in Data.STAGE_IDS:
		var s:=_stage(id)
		if s.is_empty():return {"ok":false,"error":"invalid_stage_data"}
		if s.player_faction!=faction:continue
		name_=s.campaign_name;title=s.chapter_title;s.erase("opponent_deck");s.erase("act_costs");s.erase("unit_cards_per_act");s.erase("cost")
		s["unlocked"]=is_unlocked(loaded.state,id);s["cleared"]=id in loaded.state.cleared
		if s.cleared:count+=1
		s["reward_pending"]=loaded.state.rewards.has(id) and not loaded.state.rewards[id].claimed
		stages.append(s)
	return {"ok":true,"campaign_name":name_,"chapter_title":title,"faction":faction,"stages":stages,"cleared_count":count,"chapter_complete":count==5,"next_chapter_available":false}

# Return arguments for Battle.begin from an already accepted attempt and exact fixed opponent fixture.
static func _battle_args(a:Dictionary)->Dictionary:
	var s:=_stage(a.stage_id)
	if s.player_faction==0:return {"human_deck":a.deck.duplicate(),"undead_deck":s.opponent_deck.duplicate(),"human_leader":a.leader,"undead_leader":s.opponent_leader}
	return {"human_deck":s.opponent_deck.duplicate(),"undead_deck":a.deck.duplicate(),"human_leader":s.opponent_leader,"undead_leader":a.leader}

# Persist a stable attempt before starting the real battle; the controller checks collection ownership separately.
static func start_stage(stage_id:String,attempt_id:String,player_deck:Array,leader:String,paths:Array=PATHS)->Dictionary:
	var s:=_stage(stage_id)
	if s.is_empty() or not _id_ok(attempt_id):return {"ok":false,"error":"invalid_stage_or_attempt"}
	var faction:int=s.player_faction
	var error:=Cards.validate(player_deck,faction)
	if error!="":return {"ok":false,"error":"invalid_deck","detail":error}
	if not Cards.validate_leader(leader,faction):return {"ok":false,"error":"invalid_leader"}
	var loaded:=load_progress(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	if not is_unlocked(state,stage_id):return {"ok":false,"error":"stage_locked"}
	var a={"stage_id":stage_id,"deck":player_deck.duplicate(),"leader":leader,"status":"active","report":""}
	if state.attempts.has(attempt_id):
		var prior:Dictionary=state.attempts[attempt_id]
		if prior.status!="active":return {"ok":false,"error":"attempt_finished"}
		if prior!=a:return {"ok":false,"error":"attempt_conflict"}
		return {"ok":true,"status":"already_started","attempt_id":attempt_id,"stage_id":stage_id,"battle":_battle_args(a)}
	state.attempts[attempt_id]=a
	var saved:=_commit(state,loaded.state,paths)
	if not saved.ok:return saved
	return {"ok":true,"status":"started","attempt_id":attempt_id,"stage_id":stage_id,"battle":_battle_args(a)}

# Complete one actual trusted controller battle report; only first victory unlocks next stage and queues one reward.
static func finish_stage(attempt_id:String,report:Dictionary,paths:Array=PATHS)->Dictionary:
	if not _id_ok(attempt_id):return {"ok":false,"error":"invalid_attempt"}
	var normalized:=_normalize_report(report)
	if normalized.is_empty():return {"ok":false,"error":"invalid_terminal_report"}
	var loaded:=load_progress(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	if not state.attempts.has(attempt_id):return {"ok":false,"error":"unknown_attempt"}
	var a:Dictionary=state.attempts[attempt_id];var id:String=a.stage_id;var s:=_stage(id)
	var player:String=["인간","언데드"][s.player_faction]
	var outcome:String="draw" if normalized.winner=="무승부" else ("win" if normalized.winner==player else "loss")
	if a.status=="finished":
		if a.report!=_report_json(normalized) and not _same_report(_decode_report(a.report),normalized):return {"ok":false,"error":"attempt_conflict"}
		return {"ok":true,"status":"already_finished","outcome":outcome,"first_clear":false,"reward_pending":state.rewards.has(id) and not state.rewards[id].claimed,"stage_id":id}
	a.status="finished";a.report=_report_json(normalized);state.attempts[attempt_id]=a
	var first:bool=outcome=="win" and not id in state.cleared
	if first:
		state.cleared.append(id)
		state.rewards[id]={"receipt_id":reward_id(id),"report":_report_json(normalized),"claimed":false}
	var saved:=_commit(state,loaded.state,paths)
	if not saved.ok:return saved
	return {"ok":true,"status":"finished","outcome":outcome,"first_clear":first,"stage_id":id,"next_stage":s.next if outcome=="win" else "","reward_pending":state.rewards.has(id) and not state.rewards[id].claimed}

# Claim pending first-clear via trusted idempotent grant callback(receipt_id, report, player_faction).
# Callback must persist/return ok before acknowledgement; replay same receipt if interruption occurs.
# Caller decides explicit material policy and must not also grant the same campaign reward.
static func claim_first_clear(stage_id:String,grant:Callable,paths:Array=PATHS)->Dictionary:
	if not grant.is_valid():return {"ok":false,"error":"invalid_grant_callback"}
	var loaded:=load_progress(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	if not state.rewards.has(stage_id):return {"ok":false,"error":"first_clear_not_earned"}
	var item:Dictionary=state.rewards[stage_id]
	if item.claimed:return {"ok":true,"status":"already_claimed","receipt_id":item.receipt_id}
	var side:int=Data.STAGES[stage_id].player_faction
	var received:Variant=grant.call(item.receipt_id,_decode_report(item.report),side)
	if not received is Dictionary or received.get("ok",false)!=true:return {"ok":false,"error":"reward_pending","receipt_id":item.receipt_id}
	item.claimed=true;state.rewards[stage_id]=item
	var saved:=_commit(state,loaded.state,paths)
	if not saved.ok:return {"ok":false,"error":"reward_ack_pending","receipt_id":item.receipt_id}
	return {"ok":true,"status":"claimed","receipt_id":item.receipt_id}

