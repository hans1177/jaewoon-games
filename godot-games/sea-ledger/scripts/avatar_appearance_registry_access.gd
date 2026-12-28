extends "res://scripts/avatar_appearance_registry.gd"
class_name AvatarAppearanceRegistryAccess
## Read-only approved assembly/label catalog adapter for customization UI.
## V2 validation, selection mutation and rendering code remain untouched.
## Return copies of labels and approved IDs only, never resource paths/hashes.
func catalog_scope() -> String:
	if not _ready_catalog():return ""
	return DIAGNOSTIC_SCOPE if _diagnostic else REAL_SCOPE

func approved_assemblies(lang:String,country_filter:="")->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	if not lang in LANGS or not _ready_catalog() or (not country_filter.is_empty() and not country_filter in COUNTRIES):return rows
	var ids:Array=_catalog.assemblies.keys()
	ids.sort()
	for id:Variant in ids:
		if not _assembly_ok(id):continue
		var a:Dictionary=_catalog.assemblies[id]
		var selection:Dictionary=a.selection
		if not country_filter.is_empty() and selection.country!=country_filter:continue
		rows.append({"id":id,"label":a.labels[lang],"country":selection.country,"country_label":_catalog.options[selection.country].labels[lang],"body":selection.body,"body_label":_catalog.options[selection.body].labels[lang],"rig":a.rig})
	return rows

func current_option_label(slot:String,lang:String,draft:=true)->String:
	if not slot in selection_slots() or not lang in LANGS:return ""
	var t:=token(draft)
	if t.is_empty():return ""
	return String(_catalog.options[t.selection[slot]].labels[lang])

func current_assembly_label(lang:String,draft:=true)->String:
	if not lang in LANGS:return ""
	var t:=token(draft)
	if t.is_empty():return ""
	return String(_catalog.assemblies[t.id].labels[lang])

func verified_clip_choices(lang:String,draft:=true)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not lang in LANGS:return out
	var t:=token(draft)
	var clips:=preview_clips(t,draft)
	# V2 certifies exact source and fit; expose only additionally localized clips.
	for id:Variant in clips:
		var row:Dictionary=clips[id]
		if _names_ok(row):
			out.append({"id":id,"label":row.labels[lang],"kind":row.kind})
	return out

const SceneGuard=preload("res://scripts/avatar_preview_scene_guard.gd")
func load_preview_scene(t:Dictionary,draft:=true)->PackedScene:
	if _diagnostic or not current_token_matches(t,draft):return null
	var a:Dictionary=_catalog.assemblies[t.id]
	if not SceneGuard.raw_scene_sources_ok(a.scene_path,a.dependencies):return null
	var scene:=super.load_preview_scene(t,draft)
	if not SceneGuard.packed_scene_ok(scene):return null
	return scene
