extends RefCounted
## Actual existing non-marine site settlements and scholar reports only.
const FIELDS := ["Site","Relic","Architecture"]

static func fresh() -> Dictionary:
	return {"finds":[]}

static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and floor(float(v)) == float(v) and v >= 0

static func _site(pid: String, sid: String, card: String) -> Dictionary:
	if not GameState.data.get("Ports", {}).has(pid) or not FIELDS.has(str(GameState.card_def(card).get("field",""))) or GameState.Knowledge.node(card).is_empty(): return {}
	for site in GameState.Explore.at(pid):
		if str(site.id)==sid and site.get("farm")!=true and (site.pool as Array).has(card): return site
	return {}

static func restore(raw: Variant) -> Dictionary:
	var out := fresh()
	if not raw is Dictionary or not raw.get("finds") is Array: return out
	for v in raw.finds:
		if out.finds.size() >= 2: break
		if not v is Dictionary: continue
		if not v.get("card") is String or not v.get("port") is String or not v.get("site") is String or not _whole(v.get("day")) or not _whole(v.get("depart")): continue
		var site := _site(v.port,v.site,v.card)
		if site.is_empty() or v.day != v.depart + int(site.days) or v.day > GameState.day: continue
		if out.finds.any(func(r):return r.port==v.port or r.card==v.card or r.site==v.site or r.day>v.depart): continue
		var row := {"card":v.card,"port":v.port,"site":v.site,"day":int(v.day),"depart":int(v.depart),"report":{}}
		var rp: Variant = v.get("report")
		if rp is Dictionary and rp.get("port") is String and GameState.data.get("Ports",{}).has(rp.port) and _whole(rp.get("day")) and rp.day>=v.day and rp.day<=GameState.day:
			row.report={"port":rp.port,"day":int(rp.day)}
		out.finds.append(row)
	return out

static func st() -> Dictionary:
	if not GameState.saga.has("expedition_specialty"): GameState.saga.expedition_specialty=fresh()
	return GameState.saga.expedition_specialty

static func enabled() -> bool:
	var cp := GameState.career_path()
	return cp.experienced.get("exploration")==true and (cp.exploration_trial.get("result",{}).is_empty() or not cp.exploration_trial.get("followup",{}).is_empty())

static func _entry_used(site: String, card: String) -> bool:
	var trial: Dictionary = GameState.career_path().exploration_trial
	for k in ["result","followup"]:
		var r: Dictionary=trial.get(k,{})
		if not r.is_empty() and (r.get("site")==site or r.get("card")==card): return true
	return false

static func finds() -> Array:
	var out: Array=[]
	if not enabled(): return out
	for row in restore(st()).finds:
		var o: Variant=GameState.card_origins.get(row.card)
		if _entry_used(row.site,row.card) or GameState.discovered.get(row.card)!=true or not o is Dictionary: continue
		if o.get("method")!="explore" or o.get("portId")!=row.port or o.get("siteId")!=row.site or not _whole(o.get("day")) or int(o.day)!=row.day: continue
		if GameState.reported.get(row.card)!=true: row.report={}
		out.append(row)
	return out

static func departure(site: Dictionary, card: String) -> Dictionary:
	if not enabled() or finds().size()>=2 or str(site.port)!=GameState.port_id or _site(str(site.port),str(site.id),card)!=site or _entry_used(str(site.id),card): return {}
	if finds().any(func(r):return r.port==site.port or r.card==card or r.site==site.id): return {}
	return {"site":str(site.id),"card":card,"port":GameState.port_id,"day":GameState.day,"supplies":GameState.supplies}

static func settled(run: Dictionary, card: String, depart: int, supplies_before: int) -> bool:
	var w: Variant=run.get("expedition_specialty")
	if not w is Dictionary or not enabled() or w.get("card")!=card or w.get("port")!=GameState.port_id or w.get("day")!=depart or w.get("supplies")!=supplies_before or w.get("site")!=run.site.get("id"): return false
	var site:=_site(str(w.port),str(w.site),card)
	if site.is_empty() or site!=run.site or _entry_used(w.site,card) or GameState.day!=depart+int(site.days) or GameState.supplies!=supplies_before-GameState.explore_need(site): return false
	var o: Variant=GameState.card_origins.get(card)
	if GameState.discovered.get(card)!=true or not o is Dictionary or o.get("method")!="explore" or o.get("siteId")!=w.site or o.get("portId")!=w.port or o.get("day")!=GameState.day: return false
	var rows:=finds()
	if rows.size()>=2 or rows.any(func(r):return r.port==w.port or r.card==card or r.site==w.site): return false
	rows.append({"port":w.port,"site":w.site,"card":card,"day":GameState.day,"depart":depart,"report":{}})
	st().finds=rows
	return true

static func scholar_report(card: String) -> bool:
	if not enabled() or GameState.reported.get(card)!=true or not GameState.has_scholar(GameState.port_id): return false
	var rows:=finds()
	for r in rows:
		if r.card!=card or not r.report.is_empty(): continue
		r.report={"port":GameState.port_id,"day":GameState.day}
		st().finds=rows
		return true
	return false

static func next_site() -> Dictionary:
	var rows:=finds()
	if rows.size()>=2:return {}
	for local in [true,false]:
		for s in GameState.Explore.data().sites:
			if (s.port==GameState.port_id)!=local or not GameState.Saga.is_open(str(s.port),GameState.year()) or not GameState.site_block(s).is_empty() or rows.any(func(r):return r.port==s.port or r.site==s.id):continue
			if GameState.explore_left(s).any(func(card):return not _entry_used(str(s.id),str(card)) and not _site(str(s.port),str(s.id),str(card)).is_empty()):return s
	return {}
