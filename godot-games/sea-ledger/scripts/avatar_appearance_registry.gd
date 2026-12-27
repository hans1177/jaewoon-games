extends RefCounted
class_name AvatarAppearanceRegistry
## Owner-reviewed complete assemblies only. A caller must pin a trusted build-
## time manifest hash, NOT accept a hash/path from the user or from save data.
## No save IO, file writes, network, purchases, or GameState mutations.
## Assets must be byte-verified local resources. Missing raw files in an export
## fail closed; packaging a manifest/raw proof is an integration requirement.
const SLOTS := ["country","body","body_proportion","face","eyes","nose","mouth","brows","skin","hair","hair_color","hair_length","hair_part","hair_bun","beard","moustache","outfit","footwear","headwear","accessories"]
# Schema 1 preserves the existing full-outfit slot; schema 2 uses independently
# selectable upper/lower IDs, but still requires a complete approved assembly.
const MODULAR_SLOTS := ["country","body","body_proportion","face","eyes","nose","mouth","brows","skin","hair","hair_color","hair_length","hair_part","hair_bun","beard","moustache","upperwear","lowerwear","footwear","headwear","accessories"]
const TABS := {"face":["face","eyes","nose","mouth","brows","skin"],"body":["body","body_proportion"],"hair":["hair","hair_color","hair_length","hair_part","hair_bun","beard","moustache"],"outfit":["outfit","footwear","headwear","accessories"]}
# Culture describes an option in schema 2; it does not force a wardrobe.
const FREE_STYLE_SLOTS := ["hair","hair_color","hair_length","hair_part","hair_bun","beard","moustache","upperwear","lowerwear","footwear","headwear","accessories"]
const BODY_SEXES := ["male","female"]
const HAIR_REGIONS := ["hair_crown","hair_side_l","hair_side_r","hair_back","hair_fringe","hair_bun","hair_tail"]
const LANGS := ["ko","en","ja","zh_CN"] # exact existing res://scripts/i18n.gd LANGS
const COUNTRIES := ["england","netherlands","france","portugal","spain","venice","sweden","denmark","ottoman","swahili","malabar","china","korea","japan","new_spain"]
const YEAR := 1517
const REAL_SCOPE := "approved_dressed_avatar"
const DIAGNOSTIC_SCOPE := "diagnostic_nonhuman"

var _catalog: Dictionary = {}
var _manifest_path := ""
var _manifest_sha := ""
var _diagnostic := false
var _committed := ""
var _draft := ""
var _revision := 0

func selection_slots() -> Array:
	return (MODULAR_SLOTS if _catalog.get("schema")==2 else SLOTS).duplicate()

func tab_slots(tab: String) -> Array:
	if tab=="outfit" and _catalog.get("schema")==2:
		return ["upperwear","lowerwear","footwear","headwear","accessories"]
	return TABS.get(tab,[]).duplicate()

static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length()>80:
		return false
	for c: String in value:
		if not "abcdefghijklmnopqrstuvwxyz0123456789_".contains(c):
			return false
	return true

static func _sha(value: Variant) -> bool:
	if not value is String or value.length()!=64:
		return false
	for c: String in value:
		if not "0123456789abcdef".contains(c):
			return false
	return true

static func _local(value: Variant) -> bool:
	return value is String and value.begins_with("res://") and not value.contains("..") and not value.contains("\\") and value.find("://",6)==-1

static func _exact_file(path: Variant, expected: Variant) -> bool:
	return _local(path) and _sha(expected) and FileAccess.file_exists(path) and FileAccess.get_sha256(path)==expected

static func _year_ok(record: Dictionary) -> bool:
	var a: Variant=record.get("start_year")
	var b: Variant=record.get("end_year")
	if not (a is int or a is float) or not (b is int or b is float):
		return false
	return is_finite(float(a)) and is_finite(float(b)) and floorf(float(a))==float(a) and floorf(float(b))==float(b) and float(a)<=YEAR and YEAR<=float(b)

static func _color(value: Variant) -> bool:
	if not value is String or value.length()!=7 or not value.begins_with("#"):
		return false
	for c:String in value.substr(1).to_lower():
		if not "0123456789abcdef".contains(c):return false
	return true

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func _parameter_ok(o:Dictionary) -> bool:
	var kind:Variant=o.get("option_kind")
	if not kind in ["scene_asset","approved_preset","approved_color","verified_morph_preset"]:
		return false
	if o.slot in ["skin","hair_color"]:
		return kind=="approved_color" and _color(o.get("color_hex"))
	if kind=="approved_color":
		return false
	if kind=="verified_morph_preset":
		# Discrete authored morph preset only. No unverified sliders.
		var target:Variant=o.get("morph_target")
		var lo:Variant=o.get("morph_min")
		var hi:Variant=o.get("morph_max")
		var value:Variant=o.get("morph_value")
		return _id(target) and _exact_file(o.get("morph_provider_path"),o.get("morph_provider_sha256")) and _exact_file(o.get("morph_review_receipt_path"),o.get("morph_review_receipt_sha256")) and _number(lo) and _number(hi) and _number(value) and float(lo)>=-1.0 and float(hi)<=1.0 and float(lo)<=float(value) and float(value)<=float(hi)
	return true

static func _names_ok(record: Dictionary) -> bool:
	var labels: Variant=record.get("labels")
	if not labels is Dictionary:
		return false
	for lang: String in LANGS:
		var label: Variant=labels.get(lang)
		if not label is String or label.strip_edges().is_empty() or label.length()>120:
			return false
	return true

func _scope_ok(record: Dictionary) -> bool:
	var required := DIAGNOSTIC_SCOPE if _diagnostic else REAL_SCOPE
	return record.get("approval_scope")==required and record.get("review_state")=="approved" and _exact_file(record.get("review_receipt_path"),record.get("review_receipt_sha256")) and _exact_file(record.get("license_path"),record.get("license_sha256")) and record.get("ownership") in ["owner_original","cc0"] and record.get("license_ref") is String and not String(record.get("license_ref")).is_empty()

func clear() -> void:
	_catalog.clear()
	_manifest_path=""
	_manifest_sha=""
	_diagnostic=false
	_committed=""
	_draft=""
	_revision+=1

## Diagnostic data is a separate explicit mode in debug binaries only; never
## exports a player selection or unlocks real preview/portrait rendering.
func open_catalog(path: String, pinned_sha: String, diagnostic := false) -> bool:
	clear()
	if diagnostic and not OS.is_debug_build():
		return false
	if not _exact_file(path,pinned_sha):
		return false
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:
		return false
	var parsed: Variant=JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary or (parsed.get("schema")!=1 and parsed.get("schema")!=2) or parsed.get("scope")!=(DIAGNOSTIC_SCOPE if diagnostic else REAL_SCOPE):
		return false
	if not parsed.get("options") is Dictionary or not parsed.get("assemblies") is Dictionary or parsed.options.is_empty() or parsed.assemblies.is_empty():
		return false
	_diagnostic=diagnostic
	_catalog=parsed
	_manifest_path=path
	_manifest_sha=pinned_sha
	# Strict initial schema: every listed option and complete assembly is vetted.
	# HOLD options belong in a separate authoring queue, not in a player catalog.
	for id: Variant in _catalog.options:
		if not _id(id) or not _option_ok(id,{}):
			clear()
			return false
	var combos: Dictionary={}
	for id: Variant in _catalog.assemblies:
		if not _id(id) or not _assembly_ok(id):
			clear()
			return false
		var key:=_combo_key(_catalog.assemblies[id].selection)
		if combos.has(key):
			clear()
			return false
		combos[key]=true
	return true

func _ready_catalog() -> bool:
	return not _catalog.is_empty() and _exact_file(_manifest_path,_manifest_sha)

func _option_ok(id: Variant, context: Dictionary) -> bool:
	if not _id(id) or not _catalog.options.has(id):
		return false
	var o:Variant=_catalog.options[id]
	if not o is Dictionary or not o.get("slot") in selection_slots() or not _scope_ok(o) or not _year_ok(o) or not _names_ok(o):
		return false
	if not _parameter_ok(o):
		return false
	if not o.get("countries") is Array or o.countries.is_empty() or not o.get("rigs") is Array or o.rigs.is_empty() or not o.get("body_sexes") is Array or o.body_sexes.is_empty():
		return false
	for c:Variant in o.countries:
		if not c in COUNTRIES:
			return false
	for r:Variant in o.rigs:
		if not _id(r):
			return false
	for sex:Variant in o.body_sexes:
		if not sex in BODY_SEXES:return false
	if o.slot=="body" and (not o.get("body_sex") in BODY_SEXES or o.body_sexes!=[o.body_sex]):
		return false
	if o.slot=="hair":
		if not o.get("authored_occlusion_regions") is Array:return false
		for region:Variant in o.authored_occlusion_regions:
			if not region in HAIR_REGIONS:return false
	var freely_selectable:bool=_catalog.get("schema")==2 and o.slot in FREE_STYLE_SLOTS
	if freely_selectable and o.has("culture_origins"):
		var origins:Variant=o.culture_origins
		if not origins is Array or origins.is_empty():return false
		var unique:Dictionary={}
		for origin:Variant in origins:
			if not origin in COUNTRIES or unique.has(origin):return false
			unique[origin]=true
	if not context.is_empty():
		# Only schema-2 style choices can cross cultures; rig, body sex and
		# exact pre-approved complete scene/fit receipts remain mandatory.
		if not context.rig in o.rigs or not context.sex in o.body_sexes:return false
		if not freely_selectable and not context.country in o.countries:return false
	if o.slot=="country" and (not id in COUNTRIES or o.countries!=[id]):
		return false
	return _exact_file(o.get("resource_path"),o.get("resource_sha256"))

func _combo_key(selection: Dictionary) -> String:
	var v:=PackedStringArray()
	for slot:String in selection_slots():
		v.append(String(selection.get(slot,"")))
	return "|".join(v)

## Verify the complete import dependency closure. Manifest pins every local
## external dependency; missing or UID-only resolution is a fail-closed HOLD.
func _dependencies_ok(root: String, declared: Variant) -> bool:
	if not declared is Dictionary:
		return false
	var seen: Dictionary={}
	var todo: Array[String]=[root]
	while not todo.is_empty():
		var path: String=todo.pop_back()
		for dependency: String in ResourceLoader.get_dependencies(path):
			var parts:=dependency.split("::")
			var dep:=String(parts[parts.size()-1])
			if not _local(dep) or dep==root or not declared.has(dep) or not _exact_file(dep,declared[dep]):
				return false
			if not seen.has(dep):
				seen[dep]=true
				todo.append(dep)
	# Manifest must not contain unrelated paths or unchecked extras.
	return seen.size()==declared.size()

func _preview_clips_ok(clips: Variant) -> bool:
	if not clips is Dictionary:return false
	for id:Variant in clips:
		var c:Variant=clips[id]
		if not _id(id) or not c is Dictionary or not c.get("kind") in ["expression","walk"] or not c.get("animation") is String or c.animation.is_empty() or c.animation.length()>120 or not c.get("player_path") is String or c.player_path.begins_with("/") or c.player_path.contains("..") or not _exact_file(c.get("clip_review_receipt_path"),c.get("clip_review_receipt_sha256")) or not _exact_file(c.get("motion_source_path"),c.get("motion_source_sha256")):
			return false
	return true

func _assembly_ok(id: Variant) -> bool:
	if not _id(id) or not _catalog.assemblies.has(id):
		return false
	var a:Variant=_catalog.assemblies[id]
	if not a is Dictionary or not _scope_ok(a) or not _year_ok(a) or not _names_ok(a) or not _id(a.get("rig")):
		return false
	if not a.get("selection") is Dictionary or a.selection.size()!=selection_slots().size() or not a.selection.get("country") in COUNTRIES:
		return false
	if a.get("coverage")!=("diagnostic_nonhuman" if _diagnostic else "verified_fully_clothed") or not _exact_file(a.get("fit_receipt_path"),a.get("fit_receipt_sha256")):
		return false
	var b:Variant=_catalog.options.get(a.selection.get("body"))
	if not b is Dictionary or not b.get("body_sex") in BODY_SEXES:return false
	var context:Dictionary={"country":a.selection.country,"rig":a.rig,"sex":b.body_sex}
	for slot:String in selection_slots():
		var selected:Variant=a.selection.get(slot)
		if not _option_ok(selected,context) or _catalog.options[selected].slot!=slot:
			return false
	# This is a pre-certified complete combination, not runtime mesh splicing.
	# Headwear/accessories may only occlude explicit authored hair regions.
	if a.get("occlusion_policy")!="authored_hair_regions_only" or not a.get("hair_mask_regions") is Array or not _exact_file(a.get("mask_review_receipt_path"),a.get("mask_review_receipt_sha256")):
		return false
	var allowed:Array=_catalog.options[a.selection.hair].authored_occlusion_regions
	if _catalog.options[a.selection.headwear].get("headwear_none",false)==true and not a.hair_mask_regions.is_empty():return false
	for region:Variant in a.hair_mask_regions:
		if not region in HAIR_REGIONS or not region in allowed:return false
	if not _preview_clips_ok(a.get("preview_clips")):
		return false
	var path:Variant=a.get("scene_path")
	if not _exact_file(path,a.get("scene_sha256")) or not ResourceLoader.exists(path,"PackedScene") or not _dependencies_ok(path,a.get("dependencies")):
		return false
	return true

func _find(selection: Dictionary) -> String:
	if selection.size()!=selection_slots().size() or not _ready_catalog():
		return ""
	for slot:String in selection_slots():
		if not _id(selection.get(slot)):
			return ""
	for a:String in _catalog.assemblies:
		if _catalog.assemblies[a].selection==selection and _assembly_ok(a):
			return a
	return ""

func begin_from(assembly_id: String) -> bool:
	if not _ready_catalog() or not _assembly_ok(assembly_id):
		return false
	_committed=assembly_id
	_draft=assembly_id
	_revision+=1
	return true

func stage_assembly(assembly_id: String) -> bool:
	if _committed.is_empty() or not _ready_catalog() or not _assembly_ok(assembly_id):
		return false
	_draft=assembly_id
	_revision+=1
	return true

## Multiple slots may change atomically when country/body/rig require it.
## No partial compatibility splice and no unknown accessory set.
func stage_options(changes: Dictionary) -> bool:
	if _draft.is_empty() or not _ready_catalog() or not _assembly_ok(_draft):
		return false
	var selection:Dictionary=_catalog.assemblies[_draft].selection.duplicate()
	for slot:Variant in changes:
		if not slot in selection_slots() or not _id(changes[slot]):
			return false
		selection[slot]=changes[slot]
	var id:=_find(selection)
	if id.is_empty():
		return false
	_draft=id
	_revision+=1
	return true

func commit() -> bool:
	if _draft.is_empty() or not _ready_catalog() or not _assembly_ok(_draft):
		return false
	_committed=_draft
	_revision+=1
	return true

func rollback() -> bool:
	if _committed.is_empty() or not _ready_catalog() or not _assembly_ok(_committed):
		return false
	_draft=_committed
	_revision+=1
	return true

func token(draft := true) -> Dictionary:
	var id:=_draft if draft else _committed
	if id.is_empty() or not _ready_catalog() or not _assembly_ok(id):
		return {}
	return {"id":id,"revision":_revision,"selection":_catalog.assemblies[id].selection.duplicate(true),"rig":_catalog.assemblies[id].rig,"scope":DIAGNOSTIC_SCOPE if _diagnostic else REAL_SCOPE,"catalog_sha256":_manifest_sha}

## Only these values may later be persisted by a separately reviewed caller.
## Legacy saves or unknown/mismatched IDs must display existing portrait fallback.
func export_for_game() -> Dictionary:
	if _diagnostic:
		return {}
	var t:=token(false)
	if t.is_empty():
		return {}
	return {"appearance_id":t.id,"appearance_catalog_sha256":t.catalog_sha256}

func current_token_matches(t: Dictionary, draft := true) -> bool:
	return not t.is_empty() and t==token(draft)

func preview_clips(t:Dictionary,draft:=true) -> Dictionary:
	if _diagnostic or not current_token_matches(t,draft):return {}
	return _catalog.assemblies[t.id].preview_clips.duplicate(true)

func options_for(slot: String, lang: String) -> Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not slot in selection_slots() or not lang in LANGS or _draft.is_empty() or not _ready_catalog() or not _assembly_ok(_draft):
		return out
	var current:Dictionary=_catalog.assemblies[_draft].selection
	var seen:Dictionary={}
	for id:String in _catalog.assemblies:
		var selection:Dictionary=_catalog.assemblies[id].selection
		var compatible:=true
		for k:String in selection_slots():
			if k!=slot and selection[k]!=current[k]:
				compatible=false
				break
		if not compatible or not _assembly_ok(id) or seen.has(selection[slot]):
			continue
		seen[selection[slot]]=true
		var option:Dictionary=_catalog.options[selection[slot]]
		var row:Dictionary={"id":selection[slot],"label":option.labels[lang]}
		if _catalog.get("schema")==2 and slot in FREE_STYLE_SLOTS:
			row["culture_origins"]=option.get("culture_origins",option.countries).duplicate()
		out.append(row)
	return out

## Only the vetted complete assembly can create a real render.
## Diagnostic scopes may test a synthetic scene in a private test harness, but
## this production preview API will never return it.
func load_preview_scene(t: Dictionary, draft := true) -> PackedScene:
	if _diagnostic or not current_token_matches(t,draft):
		return null
	var a:Dictionary=_catalog.assemblies[t.id]
	# CACHE_MODE_IGNORE_DEEP is not present in all early Godot 4.x builds.
	# Check again after loading; no unchecked dynamic ID path interpolation.
	var scene:=ResourceLoader.load(a.scene_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not current_token_matches(t,draft):
		return null
	return scene
