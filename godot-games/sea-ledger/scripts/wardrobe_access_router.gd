extends Control
## The real game receives only a trusted, pinned production catalog and
## explicit starter/owned/merchant assembly IDs from a separately reviewed caller.
## Without that handoff all entry points stay hidden. This router never changes
## money, ownership, player saves or GameState. Port locations are preview-only
## until a reviewed acquisition system is connected.
signal availability_changed
signal active_portrait_changed(texture:Texture2D)
signal pending_portrait_changed(texture:Texture2D)
signal selection_requested(location: String, selection: Dictionary, portrait: Dictionary)
const AppearanceHint=preload("res://scripts/captain_appearance_hint.gd")
const Recapture=preload("res://scripts/avatar_turntable_preview_safe.gd")
const PortraitSession=preload("res://scripts/captain_portrait_session.gd")
const Registry = preload("res://scripts/wardrobe_location_registry.gd")
const PortAccess = preload("res://scripts/wardrobe_port_access.gd")
const Offers = preload("res://scripts/wardrobe_offer_catalog.gd")
const PanelUI = preload("res://scripts/avatar_customization_panel.gd")
const START := "start"
const TAILOR := "tailor"
const BARBER := "barber"
const COBBLER := "cobbler"
const CABIN := "cabin"
const PORT_ROUTES := [TAILOR, BARBER, COBBLER]
const LABELS := {
	START: ["외형 미리 꾸미기 (선택)", "Customize appearance (optional)", "外見を設定（任意）", "自定义外观（可选）"],
	TAILOR: ["의상점", "Tailor", "仕立屋", "裁缝店"],
	BARBER: ["이발소", "Barber", "理髪店", "理发店"],
	COBBLER: ["구두점", "Cobbler", "靴屋", "鞋匠铺"],
	CABIN: ["선장실 옷장", "Captain's wardrobe", "船長室の衣装棚", "船长室衣柜"],
	"visit": ["둘러보기", "Browse", "見る", "浏览"],
	"session_apply": ["적용 시 초상화와 외형 식별자가 반영됩니다. 이어하기 시 승인된 보유 외형만 다시 촬영합니다.", "Apply updates the portrait and appearance identity. Continue recaptures only approved owned looks.", "適用で肖像と外見IDを更新。続行時は承認済み所有外見を再撮影。", "应用更新肖像和外观标识；继续时仅重新拍摄已审核且拥有的外观。"],
	"new_only": ["새 항해에만 적용될 초상화", "Portrait for a new voyage only", "新規航海専用の肖像", "仅用于新航程的肖像"],
	"preview": ["미리보기 전용 · 구매 또는 착용 저장은 아직 지원되지 않습니다.", "Preview only · purchasing and saving appearances are not yet available.", "試着プレビューのみ・購入と保存は未対応です。", "仅供预览·暂不支持购买或保存外观。"],
}
var _catalog_path := ""
var _catalog_sha := ""
var _starter: Array = []
var _owned: Array = []
var _merchant: Dictionary = {}
var _offer_rows: Array = []
var _diagnostic := false
var _panel: Control
var _registry: Registry
var _initial_id := ""
var _active_location := ""
var _return_focus: Control
var _portraits:=PortraitSession.new()
# Explicit New may grant this free starter look in memory, not a purchased SKU.
var _session_starter_id:=""
var _restore_generation:=0

static func facility_id(route: String) -> String:
	return PortAccess.facility_id(route)

static func label(key: String, lang: String) -> String:
	if not LABELS.has(key): return ""
	return LABELS[key][maxi(0, Registry.LANGS.find(lang))]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()

func configure_approved(path: String, sha: String, starter: Array, owned: Array, merchant_by_port: Dictionary, current_id := "", diagnostic := false, offer_records: Array = []) -> bool:
	if visible: return false
	_catalog_path = ""; _catalog_sha = ""; _starter = []; _owned = []; _merchant = {}; _offer_rows = []; _initial_id = ""
	clear_appearance_session()
	availability_changed.emit()
	_diagnostic = diagnostic and OS.is_debug_build()
	if diagnostic and not _diagnostic: return false
	var probe := Registry.new()
	if not probe.open_catalog(path, sha, _diagnostic): return false
	var known := {}
	for row: Dictionary in probe.approved_assemblies("en"): known[row.id] = true
	for ids in [starter, owned]:
		for id: Variant in ids:
			if not known.has(id): return false
	var validated_merchants: Dictionary = {}
	for port: Variant in merchant_by_port:
		if not port is String or not PortAccess.open_at_1517(port) or not merchant_by_port[port] is Dictionary: return false
		var routes: Dictionary = {}
		for loc: Variant in merchant_by_port[port]:
			if not loc is String or not loc in PORT_ROUTES: return false
			var record: Variant = merchant_by_port[port][loc]
			# Legacy lists are diagnostic-only for the original Lisbon test. A
			# production service must be explicitly reviewed and level-gated.
			if record is Array:
				if not _diagnostic or port != "lisbon": return false
				for id: Variant in record:
					if not known.has(id): return false
				routes[loc] = {"legacy_diagnostic_ids": record.duplicate()}
				continue
			if not PortAccess.valid_record(loc, record, known, starter): return false
			routes[loc] = record.duplicate(true)
		validated_merchants[port] = routes
	if current_id != "" and not current_id in owned: return false
	var offers := Offers.validate(probe, offer_records, starter)
	if not offers.get("ok",false): return false
	_catalog_path = path; _catalog_sha = sha
	_starter = starter.duplicate(); _owned = owned.duplicate()
	_merchant = validated_merchants; _initial_id = current_id
	_offer_rows = offers.rows
	availability_changed.emit()
	return true

func _ids(location: String, port_id: String, at_title: bool, session_active: bool, docked: bool, port_state: Dictionary) -> Array:
	if _catalog_path.is_empty() or FileAccess.get_sha256(_catalog_path) != _catalog_sha: return []
	if location == START: return _starter if at_title and not session_active else []
	if at_title or not session_active: return []
	if location == CABIN: return _effective_owned()
	if location in PORT_ROUTES and docked:
		var record: Dictionary = _merchant.get(port_id, {}).get(location, {})
		if record.is_empty(): return []
		if _diagnostic and record.has("legacy_diagnostic_ids"):
			return record.legacy_diagnostic_ids if port_id == "lisbon" else []
		return PortAccess.available_ids(record, port_id, port_state)
	return []

func available(location: String, port_id := "", at_title := false, session_active := false, docked := false, port_state: Dictionary = {}) -> bool:
	return not _ids(location, port_id, at_title, session_active, docked, port_state).is_empty()

func open_location(location: String, lang: String, portrait: Texture2D, port_id := "", at_title := false, session_active := false, docked := false, port_state: Dictionary = {}, initial_free_only := false) -> bool:
	if visible or not available(location, port_id, at_title, session_active, docked, port_state): return false
	_restore_generation+=1
	var ids := _ids(location, port_id, at_title, session_active, docked, port_state)
	if initial_free_only:
		if location!=START:return false
		ids=_initial_free_ids()
		if ids.is_empty():return false
	_registry = Registry.new()
	if not _registry.open_location_catalog(_catalog_path, _catalog_sha, ids, _diagnostic): return false
	var first: String = _initial_id if _initial_id in ids else String(ids[0])
	if not _registry.begin_from(first): return false
	_active_location = location
	_return_focus = get_viewport().gui_get_focus_owner()
	var panel := PanelUI.new()
	_panel = panel
	var session_apply:=not _diagnostic and location in [START,CABIN] and _registry.catalog_scope()==Registry.REAL_SCOPE
	panel.configure(_registry, portrait, lang, _diagnostic)
	panel.set_preview_only(true, label("session_apply" if session_apply else "preview", lang))
	panel.set_verified_session_apply(session_apply)
	var equipped:=_portraits.active_identity()
	var equipped_id:=String(equipped.get("appearance_id","")) if equipped.get("appearance_catalog_sha256")==_catalog_sha else ""
	panel.set_shop_offers(Offers.rows_for(_offer_rows, ids, _effective_owned()),equipped_id)
	panel.canceled.connect(close_location)
	panel.apply_requested.connect(func(selection: Dictionary, captured: Dictionary):
		if not session_apply or not visible or _active_location!=location or _panel!=panel:return
		if not _portraits.accept_explicit(location,_registry,selection,captured,ids,panel.dispatched_verified_capture(captured)):return
		if location==START:pending_portrait_changed.emit(_portraits.pending_texture())
		else:
			_initial_id=String(selection.appearance_id)
			active_portrait_changed.emit(_portraits.active_texture())
		selection_requested.emit(location,selection,captured)
		close_location())
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show()
	return true

func close_location() -> void:
	if is_instance_valid(_panel) and _panel.is_capture_busy():return
	if is_instance_valid(_panel):
		remove_child(_panel)
		_panel.queue_free()
	_panel = null
	_registry = null
	_active_location = ""
	hide()
	if is_instance_valid(_return_focus): _return_focus.grab_focus()
	_return_focus = null

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_location()
		get_viewport().set_input_as_handled()

## Quick choices are suggestions only. They never change the committed look.
func quick_choices(lang: String) -> Array[Dictionary]:
	if not visible or not is_instance_valid(_registry): return []
	return _registry.approved_assemblies(lang)

func preview_quick_choice(id: String) -> bool:
	if not visible or not is_instance_valid(_panel): return false
	return _panel.stage_preview_preset(id)

func preview_random_choice(lang: String, rng: RandomNumberGenerator) -> bool:
	if rng == null: return false
	var rows := quick_choices(lang)
	if rows.is_empty(): return false
	return preview_quick_choice(rows[rng.randi_range(0, rows.size() - 1)].id)

func pending_portrait_or(fallback:Texture2D)->Texture2D:
	var texture:=_portraits.pending_texture()
	return texture if texture!=null else fallback

func active_portrait_or(fallback:Texture2D)->Texture2D:
	var texture:=_portraits.active_texture()
	return texture if texture!=null else fallback

# Explicit New activates the staged portrait; Continue must not attach an
# appearance to an unrelated saved voyage. No save writer/loader changes.
func _effective_owned()->Array:
	var result:=_owned.duplicate()
	if not _session_starter_id.is_empty() and _session_starter_id in _starter and not _session_starter_id in result:
		result.append(_session_starter_id)
	return result

func begin_new_appearance_session()->void:
	_restore_generation+=1
	_session_starter_id=""
	var pending:=_portraits.pending_identity()
	var valid:bool=not _diagnostic and not _catalog_path.is_empty() and FileAccess.get_sha256(_catalog_path)==_catalog_sha and pending.get("appearance_catalog_sha256")==_catalog_sha and pending.get("appearance_id") in _starter
	if valid:
		_portraits.begin_new()
		_session_starter_id=String(pending.appearance_id)
	else:_portraits.clear()
	var active:=_portraits.active_identity()
	_initial_id=String(active.get("appearance_id","")) if active.get("appearance_id","") in _effective_owned() else ""
	pending_portrait_changed.emit(null)
	active_portrait_changed.emit(_portraits.active_texture())

func clear_appearance_session()->void:
	_restore_generation+=1
	_initial_id=""
	_session_starter_id=""
	_portraits.clear()
	pending_portrait_changed.emit(null)
	active_portrait_changed.emit(null)

func active_appearance_hint()->Dictionary:
	return AppearanceHint.sanitize(_portraits.active_identity())

## Continue only: a saved hint cannot grant ownership. Rebuild an exact
## complete approved avatar using one temporary viewport, then accept only the
## actual committed capture. Never show or apply placeholder/fallback pixels.
func restore_saved_appearance(hint:Variant)->bool:
	var clean:=AppearanceHint.sanitize(hint)
	if visible or _diagnostic or clean.is_empty() or _catalog_path.is_empty():return false
	# Free eligibility is independently re-established by the current reviewed
	# starter offer, not by the saved ID. Never add a paid/merchant entitlement.
	var id:String=clean.appearance_id
	var free_starter:=AppearanceHint.reviewed_free_starter(id,_starter,_offer_rows)
	var allowed:=_owned.duplicate()
	if free_starter and not id in allowed:allowed.append(id)
	if FileAccess.get_sha256(_catalog_path)!=_catalog_sha or not AppearanceHint.matches_owned(clean,_catalog_sha,allowed):return false
	# Revalidate catalog/source hashes before creating the temporary scene.
	var registry:=Registry.new()
	if not registry.open_location_catalog(_catalog_path,_catalog_sha,[id]) or not registry.begin_from(id):return false
	var generation:=_restore_generation
	var recapture:=Recapture.new()
	add_child(recapture)
	if not recapture.renderer_available() or not recapture.show_selection(registry,false):
		remove_child(recapture);recapture.queue_free()
		return false
	var capture:Dictionary=await recapture.capture_committed_portrait(registry)
	var current:=generation==_restore_generation and not visible and FileAccess.get_sha256(_catalog_path)==_catalog_sha
	var valid:=current and recapture.renderer_available() and recapture.has_display_avatar() and _portraits.restore_owned(registry,clean,capture,allowed,true)
	remove_child(recapture);recapture.queue_free()
	if not valid:return false
	_initial_id=id
	if free_starter: _session_starter_id=id
	active_portrait_changed.emit(_portraits.active_texture())
	return true

## Initial nation-pick step is optional and only offers the current trusted,
## explicitly reviewed free starter records. Legacy title menu remains.
func _initial_free_ids()->Array:
	if _catalog_path.is_empty() or FileAccess.get_sha256(_catalog_path)!=_catalog_sha:return []
	var result:Array=[]
	for id:String in _starter:
		if AppearanceHint.reviewed_free_starter(id,_starter,_offer_rows):result.append(id)
	return result

func initial_free_available()->bool:
	return not _initial_free_ids().is_empty()

func has_pending_free_starter()->bool:
	var pending:=_portraits.pending_identity()
	return pending.get("appearance_catalog_sha256")==_catalog_sha and pending.get("appearance_id") in _initial_free_ids()

func discard_pending_appearance()->void:
	_portraits.clear_pending()
	pending_portrait_changed.emit(null)

func open_initial_free(lang:String,fallback:Texture2D,quick:=false)->bool:
	if not initial_free_available() or not open_location(START,lang,pending_portrait_or(fallback),"",true,false,false,{},true):return false
	if quick:preview_random_choice(lang,RandomNumberGenerator.new())
	return true

## Gameplay visual handoff for the future harbor movement controller only.
## The live accepted portrait session supplies the identity; saved hints,
## previews, merchants, pending starter choices and diagnostic fixtures do not.
func active_avatar_visual_bundle()->Dictionary:
	if _diagnostic or _catalog_path.is_empty() or _portraits.active_texture()==null:return {}
	if FileAccess.get_sha256(_catalog_path)!=_catalog_sha:return {}
	var identity:=active_appearance_hint()
	if not AppearanceHint.matches_owned(identity,_catalog_sha,_effective_owned()):return {}
	var id:String=identity.appearance_id
	var registry:=Registry.new()
	if not registry.open_location_catalog(_catalog_path,_catalog_sha,[id]) or not registry.begin_from(id):return {}
	if registry.export_for_game()!=identity:return {}
	var result:=registry.committed_visual_bundle()
	if result.get("appearance")!=identity or active_appearance_hint()!=identity or FileAccess.get_sha256(_catalog_path)!=_catalog_sha:return {}
	return result

func real_wardrobe_capture_available()->bool:
	return not _diagnostic and initial_free_available()

func focus_real_wardrobe_capture()->bool:
	return visible and _active_location==START and not _diagnostic and is_instance_valid(_panel) and _panel.focus_full_body_capture()

func real_wardrobe_capture_receipt()->Dictionary:
	if not visible or _active_location!=START or _diagnostic or not is_instance_valid(_panel) or not real_wardrobe_capture_available():return {}
	var receipt:Dictionary=_panel.full_body_capture_receipt()
	if receipt.is_empty():return {}
	var token:Dictionary=receipt.token
	if token.get("id") not in _initial_free_ids() or token.get("catalog_sha256")!=_catalog_sha:return {}
	return receipt
