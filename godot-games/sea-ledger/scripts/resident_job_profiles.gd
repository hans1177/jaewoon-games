extends RefCounted
class_name ResidentJobProfiles
## Source-equivalent visual subjob selection only; strict local eligibility
## additionally requires actual reviewed job id and verified worksite role.
## No employment, spawning or game economy mutation.
var _data: Dictionary = {}

func load_profiles(path: String = "res://data/resident_job_profiles.json") -> bool:
	_data.clear()
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return false
	var candidate: Variant=JSON.parse_string(f.get_as_text())
	if not candidate is Dictionary or not candidate.get("jobs") is Dictionary or not candidate.get("jobOrder") is Array:
		return false
	if candidate.jobOrder.size()!=5:return false
	_data=candidate
	return true

func scheduled_order(level: int) -> Array:
	if _data.is_empty() or level<1 or level>5:return []
	return _data.jobOrder[level-1].duplicate()

## Original subjobForWorksites path for the explicit set of worksites. Source
## stage-1 exemptions are preserved in this reference function, not a spawn permission.
func select_reference(job: String, level: int, seed: float, worksites: Dictionary) -> Dictionary:
	return _choose(job,level,seed,worksites,{},false)

## Real visual assignment demands an approved site AND period/port-reviewed
## subjob, including stage 1. An empty map is HOLD, not a generic fallback.
func select_local(job: String, level: int, seed: float, worksites: Dictionary, approved_subjobs: Dictionary) -> Dictionary:
	return _choose(job,level,seed,worksites,approved_subjobs,true)

func _choose(job: String, level: int, seed: float, sites: Dictionary, approved: Dictionary, strict: bool) -> Dictionary:
	if _data.is_empty() or level<1 or level>5 or not is_finite(seed) or absf(seed)>9007199254740991.0:return {}
	var rows: Variant=_data.jobs.get(job)
	if not rows is Array:return {}
	var weighted: Array[Dictionary]=[]
	for v in rows:
		if not v is Dictionary: continue
		var stage:=int(v.get("stage",0))
		if stage<1 or stage>level:continue
		var site_ok: bool=sites.get(String(v.get("worksite","")),false)==true
		if strict:
			if not site_ok or approved.get(String(v.get("id","")),false)!=true:continue
		elif stage!=1 and not site_ok:
			continue
		for k in (2 if stage>=level-1 else 1):
			weighted.append(v)
	if weighted.is_empty():return {}
	var h:=absi(int(floor(seed)))
	return weighted[floori(float(h)/19.0)%weighted.size()].duplicate(true)
