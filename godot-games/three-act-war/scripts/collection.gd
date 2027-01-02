# Collection: screen-free, local ownership and idempotent rewards. No payment/catalog policy is defined here.
extends RefCounted

const Cards=preload("res://scripts/cards.gd")
const PATHS=["user://collection_a.cfg","user://collection_b.cfg"]
const VERSION=1
# Stable schema-1 starter union (exact e48dd9dc default decks); change only with explicit migration.
const STARTER_IDS=["archer","bless","bone_archer","bone_shield","bones","cavalry","cleanse","fire","ghoul","knight","leon","lich","mist","morden","necromancer","order","paladin","priest","revive","royal","shield","soul","spear","standard","sword","zombie"]
const MAX_SAFE_INT=9007199254740991

# Return a new schema-1 starter snapshot; no file is touched.
static func starter_state()->Dictionary:
	return {"version":VERSION,"generation":0,"owned":STARTER_IDS.duplicate(),"materials":0,"receipts":{}}

# Return whether a card identity is owned; deck copy caps remain Cards.validate().
static func owns(state:Dictionary,id:String)->bool:
	return Cards.CARDS.has(id) and id in state.get("owned",[])

# Validate deck rules first, then collection ownership; empty string means legal.
static func validate_owned_deck(state:Dictionary,deck:Array,faction:int)->String:
	var error:=Cards.validate(deck,faction)
	if error!="":return error
	for id in deck:
		if not owns(state,id):return "미보유 카드: "+id
	return ""

# Check two separate collection-only user paths, never deck or unrelated files.
static func _valid_paths(paths:Array)->bool:
	if paths.size()!=2 or paths[0]==paths[1]:return false
	for p in paths:
		if not p is String:return false
		var name_:String=p.trim_prefix("user://")
		if not p.begins_with("user://") or name_.contains("/") or not name_.begins_with("collection_") or not name_.ends_with(".cfg"):return false
	return true

# Return whether a bounded receipt identifier consists only of stable printable ASCII.
static func _valid_id(id:Variant)->bool:
	if not id is String or id.is_empty() or id.length()>128:return false
	for i in range(id.length()):
		var c:int=id.unicode_at(i)
		if not (c>=48 and c<=57 or c>=65 and c<=90 or c>=97 and c<=122 or c in [45,46,95]):return false
	return true

# Return whether a value is an exact safe nonnegative material/generation integer.
static func _valid_amount(value:Variant)->bool:
	return value is int and value>=0 and value<=MAX_SAFE_INT

# Return SHA-256 of canonical JSON; checksum detects corruption, not malicious local edits.
static func _fingerprint(value:Variant)->String:
	return JSON.stringify(value,"",true,true).sha256_text()

# Validate stored schema, all card IDs, stable starter ownership, and receipt fingerprints.
static func _valid_state(value:Variant)->bool:
	if not value is Dictionary or value.size()!=5 or not value.has_all(["version","generation","owned","materials","receipts"]):return false
	if not value.version is int or value.version!=VERSION or not _valid_amount(value.generation) or not _valid_amount(value.materials):return false
	if not value.owned is Array or not value.receipts is Dictionary:return false
	var seen:Dictionary={}
	for id in value.owned:
		if not id is String or not Cards.CARDS.has(id) or seen.has(id):return false
		seen[id]=true
	for id in STARTER_IDS:
		if not seen.has(id):return false
	for key in value.receipts:
		if not key is String or not (key.begins_with("match:") or key.begins_with("pack:")) or key.get_slice_count(":")!=2 or not _valid_id(key.get_slice(":",1)):return false
		var digest:Variant=value.receipts[key]
		if not digest is String or digest.length()!=64:return false
		for i in range(64):
			if not digest[i] in "0123456789abcdef":return false
	return true

# Load one verified generation or empty on invalid/torn data; never write.
static func _read(path:String)->Dictionary:
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return {}
	var state:Variant=cfg.get_value("collection","state",null)
	var checksum:Variant=cfg.get_value("collection","sha256",null)
	if not _valid_state(state) or state.generation<1 or not checksum is String or checksum!=_fingerprint(state):return {}
	return state

# Read newest valid generation; fresh install is distinguished from damaged files.
static func load_collection(paths:Array=PATHS)->Dictionary:
	if not _valid_paths(paths):return {"ok":false,"error":"invalid_paths"}
	var a:=_read(paths[0]);var b:=_read(paths[1])
	var ga:=int(a.get("generation",0));var gb:=int(b.get("generation",0))
	if ga==0 and gb==0:
		if FileAccess.file_exists(paths[0]) or FileAccess.file_exists(paths[1]):return {"ok":false,"error":"both_generations_invalid"}
		return {"ok":true,"state":starter_state(),"status":"fresh"}
	if ga==gb and ga>0 and a!=b:return {"ok":false,"error":"generation_conflict"}
	var state:Dictionary=a if ga>=gb else b
	var recovery:bool=(FileAccess.file_exists(paths[0]) and ga==0) or (FileAccess.file_exists(paths[1]) and gb==0)
	return {"ok":true,"state":state.duplicate(true),"status":"recovered" if recovery else "saved"}

# Commit one transaction to the older slot only after checking its expected prior snapshot.
static func _commit(state:Dictionary,expected:Dictionary,paths:Array)->Dictionary:
	var latest:=load_collection(paths)
	if not latest.ok:return latest
	if latest.state!=expected:return {"ok":false,"error":"generation_conflict"}
	if not _valid_state(state) or int(expected.generation)>=MAX_SAFE_INT:return {"ok":false,"error":"invalid_state"}
	var next:=state.duplicate(true)
	next.generation=int(expected.generation)+1
	next.owned.sort()
	var a:=_read(paths[0]);var b:=_read(paths[1])
	var path:String=paths[0] if int(a.get("generation",0))<=int(b.get("generation",0)) else paths[1]
	var cfg:=ConfigFile.new()
	cfg.set_value("collection","state",next)
	cfg.set_value("collection","sha256",_fingerprint(next))
	if cfg.save(path)!=OK:return {"ok":false,"error":"save_failed"}
	var actual:=_read(path)
	if actual!=next:return {"ok":false,"error":"verification_failed"}
	return {"ok":true,"state":next,"status":"saved"}

# Persist starter ownership on first initialization; never auto-reset corrupt files.
static func ensure_initialized(paths:Array=PATHS)->Dictionary:
	var loaded:=load_collection(paths)
	if not loaded.ok or loaded.status!="fresh":return loaded
	return _commit(loaded.state,loaded.state,paths)

# Check that a trusted finish report is a real terminal 2- or 3-act outcome.
static func _match_outcome(report:Dictionary,side:int)->String:
	if side not in [0,1] or not report.has_all(["winner","seconds","stages","match_points","decided_act"]):return ""
	if not report.winner is String or not report.stages is Array or not report.match_points is Array:return ""
	var n:int=report.stages.size()
	if n not in [2,3] or report.decided_act!=n:return ""
	if not (report.seconds is int or report.seconds is float) or float(report.seconds)!=float(n*30):return ""
	if report.match_points.size()!=2:return ""
	var points:=[0,0];var final_h:=0.0;var final_u:=0.0
	for i in range(n):
		var st:Variant=report.stages[i]
		if not st is Dictionary or not st.has_all(["act","human","undead","act_winner"]):return ""
		if st.act!=i+1 or not (st.human is int or st.human is float) or not (st.undead is int or st.undead is float):return ""
		final_h=float(st.human);final_u=float(st.undead)
		if not is_finite(final_h) or not is_finite(final_u) or final_h<0 or final_u<0:return ""
		var winner:int=0 if final_h>final_u else (1 if final_u>final_h else -1)
		if st.act_winner!=winner:return ""
		if winner>=0:points[winner]+=1
		if points.max()>=2 and i<n-1:return ""
	for i in range(2):
		if not (report.match_points[i] is int or report.match_points[i] is float) or float(report.match_points[i])!=float(points[i]):return ""
	if n==2 and points.max()!=2:return ""
	var winner_name:String="인간" if points[0]>=2 else ("언데드" if points[1]>=2 else ("인간" if final_h>final_u else ("언데드" if final_u>final_h else "무승부")))
	if report.winner!=winner_name:return ""
	if winner_name=="무승부":return "draw"
	return "win" if winner_name==["인간","언데드"][side] else "loss"

# Grant deterministic match materials once per stable caller match ID; reward schedule is explicit trusted policy.
static func grant_match_reward(match_id:String,report:Dictionary,side:int,schedule:Dictionary,paths:Array=PATHS)->Dictionary:
	if not _valid_id(match_id) or schedule.size()!=3 or not schedule.has_all(["win","loss","draw"]):return {"ok":false,"error":"invalid_match_or_policy"}
	for k in ["win","loss","draw"]:
		if not _valid_amount(schedule[k]):return {"ok":false,"error":"invalid_match_or_policy"}
	var outcome:=_match_outcome(report,side)
	if outcome=="":return {"ok":false,"error":"invalid_terminal_report"}
	var loaded:=load_collection(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	var key:="match:"+match_id
	var stage_signatures:Array=[]
	for st in report.stages:stage_signatures.append([int(st.act),int(st.act_winner),float(st.human),float(st.undead)])
	var digest:=_fingerprint([side,report.winner,int(report.seconds),[int(report.match_points[0]),int(report.match_points[1])],stage_signatures,outcome,int(schedule[outcome])])
	if state.receipts.has(key):
		if state.receipts[key]!=digest:return {"ok":false,"error":"receipt_conflict"}
		return {"ok":true,"state":loaded.state,"status":"already_granted","materials_added":0,"outcome":outcome}
	var amount:int=schedule[outcome]
	if amount>MAX_SAFE_INT-int(state.materials):return {"ok":false,"error":"material_overflow"}
	state.materials+=amount;state.receipts[key]=digest
	var saved:=_commit(state,loaded.state,paths)
	if saved.ok:saved["materials_added"]=amount;saved["outcome"]=outcome
	return saved

# Resolve one immutable pack ID in trusted local fixed catalog; no price, RNG, or checkout.
static func _pack_cards(pack_id:String,catalog:Dictionary)->Array:
	if not _valid_id(pack_id) or not catalog.has(pack_id) or not catalog[pack_id] is Array or catalog[pack_id].is_empty():return []
	var ids:Array=[];var seen:Dictionary={}
	for id in catalog[pack_id]:
		if not id is String or not Cards.CARDS.has(id) or seen.has(id):return []
		seen[id]=true;ids.append(id)
	ids.sort()
	return ids

# Apply one trusted receipt to a disposable snapshot; result is never persisted here.
static func _apply_pack(state:Dictionary,receipt_id:String,pack_id:String,catalog:Dictionary,duplicate_materials:int)->Dictionary:
	if not _valid_id(receipt_id) or not _valid_amount(duplicate_materials):return {"ok":false,"error":"invalid_pack_or_policy"}
	var ids:=_pack_cards(pack_id,catalog)
	if ids.is_empty():return {"ok":false,"error":"invalid_pack_or_policy"}
	var key:="pack:"+receipt_id
	var digest:=_fingerprint([pack_id,ids,duplicate_materials])
	if state.receipts.has(key):
		if state.receipts[key]!=digest:return {"ok":false,"error":"receipt_conflict"}
		return {"ok":true,"status":"already_granted","new_cards":[],"materials_added":0}
	var new_cards:Array=[];var amount:=0
	for id in ids:
		if id in state.owned:
			if duplicate_materials>MAX_SAFE_INT-int(state.materials)-amount:return {"ok":false,"error":"material_overflow"}
			amount+=duplicate_materials
		else:new_cards.append(id)
	state.owned.append_array(new_cards);state.owned.sort()
	state.materials+=amount;state.receipts[key]=digest
	return {"ok":true,"status":"granted","new_cards":new_cards,"materials_added":amount}

# Grant a caller-verified fixed pack receipt once; no real payment or restore-provider interface.
static func grant_fixed_pack(receipt_id:String,pack_id:String,catalog:Dictionary,duplicate_materials:int,paths:Array=PATHS)->Dictionary:
	var loaded:=load_collection(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	var applied:=_apply_pack(state,receipt_id,pack_id,catalog,duplicate_materials)
	if not applied.ok:return applied
	if applied.status=="already_granted":
		applied["state"]=loaded.state
		return applied
	var saved:=_commit(state,loaded.state,paths)
	if saved.ok:saved["new_cards"]=applied.new_cards;saved["materials_added"]=applied.materials_added
	return saved

# Atomically restore verified prior pack receipts through the same idempotent fixed-pack path.
static func restore_packs(receipts:Array,catalog:Dictionary,duplicate_materials:int,paths:Array=PATHS)->Dictionary:
	if not _valid_amount(duplicate_materials):return {"ok":false,"error":"invalid_pack_or_policy"}
	var loaded:=load_collection(paths)
	if not loaded.ok:return loaded
	var state:Dictionary=loaded.state.duplicate(true)
	var count:=0;var amount:=0;var cards:Array=[]
	for item in receipts:
		if not item is Dictionary or not item.has_all(["receipt_id","pack_id"]) or not item.receipt_id is String or not item.pack_id is String:return {"ok":false,"error":"invalid_receipt"}
		var applied:=_apply_pack(state,item.receipt_id,item.pack_id,catalog,duplicate_materials)
		if not applied.ok:return applied
		if applied.status=="granted":
			count+=1;amount+=applied.materials_added;cards.append_array(applied.new_cards)
	if count==0:return {"ok":true,"state":loaded.state,"status":"already_granted","restored":0,"new_cards":[],"materials_added":0}
	var saved:=_commit(state,loaded.state,paths)
	if saved.ok:saved["restored"]=count;saved["new_cards"]=cards;saved["materials_added"]=amount
	return saved

