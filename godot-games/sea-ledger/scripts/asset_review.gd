extends ColorRect
## Read-only model catalog. Separate from knowledge discovery and gameplay routing.
const MV = preload("res://scripts/model_view.gd")
const ROLE_REVIEW = preload("res://scripts/role_review.gd")
const REGISTRY = "res://data/native_knowledge_models.json"
const COUNT_SNAPSHOT = "res://data/native_asset_counts.generated.json"
const WORDS = {
	"title": ["3D 자산 검수", "3D asset review", "3D素材確認", "3D资产预览"],
	"search": ["이름 검색", "Search model", "名前検索", "搜索名称"],
	"hold": ["검수 대기 · 게임 미적용", "Review pending · inactive", "確認待ち・未適用", "待检查 · 未应用"],
	"registered": ["베이크 등록", "Proven baked", "ベイク登録", "已验证烘焙"],
	"replacement": ["기존·미확인 (교체 대상)", "Legacy/unverified · replace", "既存・未確認（交換対象）", "旧有／未验证 · 待替换"],
	"background": ["절차형 지형·바다·하늘·조명은 제거 대상 제외", "Procedural terrain, sea, sky, lighting excluded", "地形・海・空・照明は除外", "程序化地形、海、天空、灯光除外"],
	"missing": ["미등록", "Unregistered", "未登録", "未注册"],
	"all": ["전체", "All", "すべて", "全部"],
	"hunt": ["사냥", "Hunt", "狩猟", "狩猎"],
	"other": ["기타 등록 자산", "Other registered assets", "その他の登録素材", "其他已注册资产"],
	"goods": ["교역품", "Trade goods", "交易品", "贸易品"],
	"current": ["기존 사용", "Current runtime", "既存使用", "现有使用"],
	"legacy_preview": ["기존 공유 모델 · 신규 미리보기 제외", "Legacy shared model · preview excluded", "既存共有モデル・プレビュー除外", "旧共享模型 · 不预览"],
	"knowledge": ["지식·조업", "Knowledge/fishing", "知識・漁業", "知识／渔业"],
	"pending_categories": ["복장은 기존 몸체에 부분 재질만 검수", "Outfits: partial materials on existing bodies", "衣装は共用ボディの部分素材確認", "服装仅预览现有身体上的局部材质"],
	"partial": ["부분 가공", "Partial candidates", "部分加工", "局部候选"],
	"role_farmer": ["농부 상의", "Farmer doublet", "農夫の上着", "农夫上衣"],
	"role_fishwife": ["생선장수 숄", "Fishwife shawl", "魚売りのショール", "鱼贩披肩"],
	"role_apron": ["생선장수 앞치마", "Fishwife apron", "魚売りの前掛け", "鱼贩围裙"],
	"partial_hold": ["부분 재질 · 게임 미적용", "Partial material · inactive", "部分素材・未適用", "局部材质 · 未应用"],
	"uv_pending": ["UV 수정 저장 · 3D 미리보기 준비 중", "UV repair retained · 3D preview pending", "UV修正保存・3D確認準備中", "UV修正已保存 · 3D预览待完成"],
	"ships": ["선박", "Ships", "船", "船只"],
	"clothing": ["주민 복장", "Resident outfits", "住民服", "居民服装"],
	"buildings": ["랜드마크·등대", "Landmarks & lighthouses", "ランドマーク・灯台", "地标与灯塔"],
	"stand_in": ["대체 모델", "Stand-in model", "代替モデル", "替代模型"],
	"route_line": ["연결 대상 %d · 실제 연결 %s · 고유 모델 %s", "Routes %d · present %s · unique models %s", "対象 %d・接続 %s・固有モデル %s", "目标 %d · 已连接 %s · 独立模型 %s"],
	"route_status": ["대체 %d · 없음 %s", "Stand-ins %d · missing %s", "代替 %d・なし %s", "替代 %d · 缺失 %s"],
	"wardrobe_bindings": ["재질 바인딩 %d · 공용 몸체 (완성복 수 아님)", "Material bindings %d · shared bodies (not full outfits)", "素材バインド %d・共用ボディ（衣装完成数ではない）", "材质绑定 %d · 共用身体（非完整服装数）"],
	"route_unknown": ["원화·베이크 검증·전체 제작 수 미확인", "Source, exact bake proof and total made unknown", "原画・ベイク証明・制作総数未確認", "原画、烘焙证明与制作总数未知"],
	"none": ["등록된 모델 없음", "No registered model", "登録モデルなし", "暂无已注册模型"],
	"failed": ["모델을 읽지 못함", "Model unavailable", "モデル読込不可", "模型无法加载"],
	"clips": ["실제 모션 없음", "No animation clips", "モーションなし", "无动画"],
	"replay": ["처음부터", "Replay all", "最初から", "重新播放"],
	"close": ["닫기", "Close", "閉じる", "关闭"],
	"build_counts": ["빌드 제작 현황", "Build production counts", "ビルド制作集計", "构建制作统计"],
	"source_line": ["대상 %d · 원화 %d (확인 %d)", "Targets %d · source %d (%d verified)", "対象 %d・原画 %d（確認 %d）", "目标 %d · 原画 %d（已验证 %d）"],
	"source_model_line": ["등록 %d · 기존 검증 %d · 기존 %d · 없음 %d", "Registered %d · prior proof %d · legacy %d · missing %d", "登録 %d・旧確認 %d・既存 %d・なし %d", "注册 %d · 旧验证 %d · 现有 %d · 缺失 %d"],
	"source_candidate_line": ["확인된 실물 >=%d · 전체 제작 수 미확인", "Verified models >=%d · total made unknown", "確認済み実物 >=%d・制作総数未確認", "已验证实体 >=%d · 制作总数未知"],
	"source_unknown": ["제작 현황 미포함 빌드", "No production snapshot in this build", "制作集計なし", "构建未含制作统计"],
	"bird": ["조류", "Birds", "鳥類", "鸟类"],
	"fish": ["어류", "Fish", "魚類", "鱼类"],
	"freshwater_fish": ["민물어류", "Freshwater fish", "淡水魚", "淡水鱼"],
	"marine_mammal": ["해양포유류", "Marine mammals", "海洋哺乳類", "海洋哺乳类"],
	"marine_reptile": ["해양파충류", "Marine reptiles", "海洋爬虫類", "海洋爬行类"],
	"mollusk": ["연체동물", "Mollusks", "軟体動物", "软体动物"],
	"crustacean": ["갑각류", "Crustaceans", "甲殻類", "甲壳类"],
	"cnidarian": ["자포동물", "Cnidarians", "刺胞動物", "刺胞动物"],
	"echinoderm": ["극피동물", "Echinoderms", "棘皮動物", "棘皮动物"],
	"land_mammal": ["육상포유류", "Land mammals", "陸生哺乳類", "陆生哺乳类"],
	"land_domestic": ["가축·동료·기존 동물", "Livestock, pets & existing", "家畜・仲間・既存動物", "家畜、伙伴与已有动物"],
	"land_reptile": ["육상파충류", "Land reptiles", "陸生爬虫類", "陆生爬行类"],
	"insect": ["곤충", "Insects", "昆虫", "昆虫"]
}
var rows: Array[Dictionary] = []
var list: ItemList
var filter_dropdown: OptionButton
var mode := 0
var group_mode := 0
var search_query := ""
var preview: CenterContainer
var status_label: Label
var clip_label: Label
var view
var sequence: Array[Dictionary] = []
var clip_index := -1
var elapsed := 0.0
var scale_ui := 1.0
var selected_id := ""

static func word(key: String) -> String:
	var i := ["ko", "en", "ja", "zh_CN"].find(L.lang)
	return WORDS[key][maxi(i, 0)]

static func title_text() -> String:
	return word("title")

static func valid_sha(value: Variant) -> bool:
	var s := str(value)
	return s.length() == 64 and s.is_valid_hex_number()

## Shared exact prior producer proof from the committed recipe/model/source
## identity audit. This is not a new QA gate or a replacement instruction.
## Raw sources may be stripped in exports; verified committed build evidence
## is retained in the catalog. If raw GLB is present, reject a changed byte hash.
static func prior_baked_proof() -> Dictionary:
	var path := "res://data/native_asset_review_proof.json"
	if not FileAccess.file_exists(path): return {}
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary or doc.get("schema") != "sea-ledger-native-asset-review-proof-v1": return {}
	var rows: Variant = doc.get("reviewed_active_fish", {})
	return rows if rows is Dictionary else {}

static func proven_prior_fish(id: String, path: String, proof: Dictionary) -> bool:
	var row: Variant = proof.get(id, {})
	if not row is Dictionary or row.get("proof") != "EXACT_REVIEWED_RECIPE_COMMITTED_IDENTITY": return false
	if row.get("runtime_path") != path.trim_prefix("res://") or not valid_sha(row.get("candidate_sha256")) or not valid_sha(row.get("source_sha256")): return false
	if str(row.get("model_git_blob", "")).length() != 40 or str(row.get("source_git_blob", "")).length() != 40: return false
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != row.candidate_sha256: return false
	return ResourceLoader.exists(path, "PackedScene")

static func catalog() -> Array[Dictionary]:
	# Counts are canonical route entries, not unique biological species.
	# A review model can exist without the separate hunting slot being active.
	var out: Array[Dictionary] = []
	var by := {}
	var life: Dictionary = GameState.Life.data()
	var species: Dictionary = life.get("species", {})
	var represented_hunt := {}
	var know = load("res://scripts/knowledge.gd")
	for node in know.data().get("nodes", []):
		if not node is Dictionary or str(node.get("disc", "")) != "zoology": continue
		var id := str(node.get("id", ""))
		if id.is_empty(): continue
		by[id] = {"id": id, "path": "", "held": false, "proven": false, "name": GameState.card_name(id), "group": word("knowledge")}
	var proof := prior_baked_proof()
	var fishing: Dictionary = load("res://scripts/fishing_view.gd").MODEL
	for fish in fishing:
		var asset := str(fishing[fish])
		if not asset.ends_with("_original"): continue
		var id := asset.trim_suffix("_original")
		if not by.has(id): by[id] = {"id": id, "path": "", "held": false, "proven": false, "name": str(fish), "group": word("knowledge")}
		var path := "res://assets/animals/" + asset + ".glb"
		if ResourceLoader.exists(path, "PackedScene"):
			by[id].path = path
			by[id].proven = proven_prior_fish(id, path, proof)
	# Existing canonical trade goods, not the 2D texture map. The exact
	# existing GoodIcon runtime route handles aliases; imported 3D existence
	# is mandatory. Shared cargo fallback is classified but not newly loaded.
	var goods: Dictionary = GameState.data.get("Goods", {})
	var good_rows := {}
	var good_rule := RegEx.new()
	good_rule.compile("^[a-z][a-z0-9_]{0,74}$")
	for gid in goods:
		if not gid is String or good_rule.search(gid) == null: continue
		var id := "good_" + str(gid)
		var path: String = GoodIcon.model_path(gid)
		if path == "" or not ResourceLoader.exists(path, "PackedScene"): path = ""
		var legacy_shared := path.begins_with("res://assets/shared/cargo/")
		good_rows[id] = {"id": id, "path": path, "held": false, "proven": false,
			"name": GameState.good_name(gid), "group": word("goods"),
			"preview_allowed": not legacy_shared}
		by[id] = good_rows[id]
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY)) if FileAccess.file_exists(REGISTRY) else {}
	var models: Variant = doc.get("models", {}) if doc is Dictionary and doc.get("schema") == "sea-ledger-native-knowledge-model-registry-v1" else {}
	if models is Dictionary:
		var rule := RegEx.new()
		rule.compile("^[a-z][a-z0-9_]{1,79}$")
		for id in models:
			if not id is String or rule.search(id) == null: continue
			var row: Variant = models[id]
			if not row is Dictionary or not valid_sha(row.get("candidate_sha256")) or not valid_sha(row.get("registration_proof_sha256")) or not valid_sha(row.get("source_sha256")): continue
			var held: bool = row.get("route") == "asset_only"
			var exact: String = id + ("_review" if held else "_original")
			if row.get("asset") != exact: continue
			if held:
				if row.get("status") != "ASSET_REGISTERED_REVIEW_HOLD" or row.get("production_activation") != false or row.get("visual_approval") != false: continue
			elif row.get("route") != "knowledge_only" or row.get("status") != "REGISTERED_EXACT": continue
			var path := ("res://assets/vibe_review/" if held else "res://assets/animals/") + exact + ".glb"
			if not ResourceLoader.exists(path, "PackedScene"): continue
			if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != row.candidate_sha256: continue
			var hunt_id := str(id).trim_prefix("zoo_")
			var canonical_hunt: bool = str(id).begins_with("zoo_") and species.has(hunt_id)
			# Exact native publisher records the canonical Life/card pairing.
			# Use that pairing for aliases (seaeagle versus zoo_sea_eagle),
			# never for arbitrary registry entries or live activation.
			var slot: Variant = row.get("canonical_bird_slot", {})
			if held and slot is Dictionary and slot.get("card_id") == id and slot.get("life_species") is String and species.has(slot.get("life_species")):
				hunt_id = str(slot["life_species"])
				canonical_hunt = true
			if held and good_rows.has(id) and str(good_rows[id].path) != "" and good_rows[id].path != path:
				# Keep the currently used legacy model visible as a separate
				# replacement target. Registering inspection does not replace it.
				var live: Dictionary = good_rows[id].duplicate(true)
				live.id = "trade_live:" + str(id).trim_prefix("good_")
				live.name = str(live.name) + " · " + word("current")
				out.append(live)
				by[id] = good_rows[id].duplicate(true)
			if not by.has(id):
				by[id] = {"id": id, "path": "", "held": false, "proven": false,
					"name": str(species[hunt_id].get("name", hunt_id)) if canonical_hunt else str(id),
					"group": word("hunt") if canonical_hunt else word("other")}
			# Asset-only review is not a hunting activation. If the same canonical
			# animal lacks a gameplay mesh, show the actual registered review
			# model once rather than a contradictory duplicate missing row.
			if held and canonical_hunt:
				by[id].group = word("hunt")
				represented_hunt[hunt_id] = true
			by[id].path = path
			by[id].held = held
			by[id].proven = true
			by[id].preview_allowed = true
	for entry in by.values(): out.append(entry)
	for id in species:
		var path := "res://assets/beasts/%s.glb" % id
		if not ResourceLoader.exists(path, "PackedScene"): path = "res://assets/animals/%s.glb" % id
		if not ResourceLoader.exists(path, "PackedScene"): path = ""
		if path.is_empty() and represented_hunt.has(id): continue
		out.append({"id": "hunt:" + str(id), "path": path, "held": false, "proven": false,
			"name": str(species[id].get("name", id)), "group": word("hunt")})

	# Canonical ship routes use the existing game resolver. Stand-ins are
	# visible but never marked as their own proven baked assets.
	var ship_feel = load("res://scripts/ship_feel.gd")
	for id in GameState.data.get("Ships", {}):
		var ship_path: String = ship_feel.model(str(id))
		if not ResourceLoader.exists(ship_path, "PackedScene"): ship_path = ""
		var stand_in := not ship_path.is_empty() and ship_path.get_file().get_basename() != str(id)
		var ship_name: String = L.name_of("ship", str(id), str(GameState.data.Ships[id].get("name", id)))
		if stand_in: ship_name += " · " + word("stand_in")
		out.append({"id": "ship:" + str(id), "path": ship_path, "held": false, "proven": false, "name": ship_name, "group": word("ships")})
	# Distinct current visible landmark/lighthouse route; no procedural
	# structures, hidden plazas or new placements.
	var kits_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_kits.json"))
	if kits_doc is Dictionary and kits_doc.get("kits") is Dictionary:
		var seen := {}
		for pid in GameState.data.get("Ports", {}):
			var kit: Variant = kits_doc.kits.get(pid, kits_doc.kits.get("lisbon", {}))
			if not kit is Dictionary: continue
			var raw_name: Variant = kit.get("landmark")
			var name := str(raw_name) if raw_name is String and not str(raw_name).is_empty() else "london_bld_lighthouse"
			if seen.has(name): continue
			seen[name] = true
			var path := "res://assets/shared/town/" + name + ".glb"
			if not ResourceLoader.exists(path, "PackedScene"): path = ""
			out.append({"id": "building:" + name, "path": path, "held": false, "proven": false, "name": name.replace("_", " "), "group": word("buildings")})
	# Partial role atlas rows are not distinct baked model registrations.
	for role in ROLE_REVIEW.available():
		var compact: bool = role.kind == "compact_role_uv"
		var label := "role_apron" if compact else ("role_farmer" if role.role == "m_farmer" else "role_fishwife")
		out.append({"id": role.kind + ":" + role.role, "path": str(role.runtime_path) if not compact else "", "held": true, "proven": false,
			"name": word(label), "group": word("clothing"), "partial": true, "role_review": role})
	out.sort_custom(func(a, b): return a.id < b.id)
	return out

## Build-time source counts are not runtime catalog rows. Only the compact
## generated metadata is packaged; no source art or remote candidate claim.
static func source_count_snapshot() -> Dictionary:
	if not FileAccess.file_exists(COUNT_SNAPSHOT): return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(COUNT_SNAPSHOT))
	if not d is Dictionary or d.get("schema") != "sea-ledger-vibe-asset-counts-v1": return {}
	if not d.get("category_counts") is Dictionary or not d.get("total") is Dictionary: return {}
	return d

static func source_count_text(d: Dictionary, key: String) -> String:
	var routes: Variant = d.get("route_counts", {})
	if routes is Dictionary and routes.get(key) is Dictionary: return route_count_text(routes[key])
	var raw: Variant = d.get("total", {}) if key == "" else d.get("category_counts", {}).get(key, {})
	if not raw is Dictionary: return word("source_unknown")
	for name in ["target_total", "source_present", "source_verified", "registered_catalog", "prior_baked_hash_verified", "legacy_model_present", "model_missing", "candidate_verified_minimum"]:
		var v: Variant = raw.get(name)
		if (not v is int and not v is float) or v < 0 or int(v) != v: return word("source_unknown")
	var stamp := str(d.get("snapshot_utc", ""))
	var date := stamp.substr(0, 16).replace("T", " ") + " UTC" if stamp.length() >= 16 else ""
	return (date + "\n" if not date.is_empty() else "") + (word("source_line") % [int(raw.target_total), int(raw.source_present), int(raw.source_verified)]) + "\n" + (word("source_model_line") % [int(raw.registered_catalog), int(raw.prior_baked_hash_verified), int(raw.legacy_model_present), int(raw.model_missing)]) + "\n" + (word("source_candidate_line") % [int(raw.candidate_verified_minimum)])


static func route_count_text(raw: Dictionary) -> String:
	var targets: Variant = raw.get("target_total")
	if targets == null: return word("source_unknown")
	var v := func(key: String): return "?" if raw.get(key) == null else str(int(raw[key]))
	var result := word("route_line") % [int(targets), v.call("route_present"), v.call("unique_assets")]
	result += "\n" + word("route_status") % [int(raw.get("stand_in", 0)), v.call("model_missing")]
	if raw.has("material_bindings_present"):
		result += "\n" + word("wardrobe_bindings") % int(raw.material_bindings_present)
	return result + "\n" + word("route_unknown")

func _in_group(row: Dictionary) -> bool:
	var groups := ["", "knowledge", "hunt", "other", "goods", "ships", "buildings", "clothing"]
	return group_mode == 0 or row.group == word(groups[group_mode])

func _update_filter_counts() -> void:
	var n := 0
	var proven := 0
	var missing := 0
	var partial := 0
	for row in rows:
		if not _in_group(row): continue
		n += 1
		if row.get("partial", false): partial += 1
		elif row.path == "": missing += 1
		elif row.proven: proven += 1
	var names := ["all", "registered", "replacement", "missing", "partial"]
	var counts := [n, proven, n - proven - missing - partial, missing, partial]
	for i in names.size():
		filter_dropdown.set_item_text(i, "%s %d" % [word(names[i]), counts[i]])

func setup(u: float) -> void:
	scale_ui = maxf(0.72, u)
	color = Color(0.045, 0.065, 0.09, 0.98)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(key, int(24 * scale_ui))
	var col := VBoxContainer.new()
	margin.add_child(col)
	col.add_theme_constant_override("separation", int(12 * scale_ui))
	var header := HBoxContainer.new()
	col.add_child(header)
	var title := Label.new()
	title.text = title_text()
	title.add_theme_font_size_override("font_size", int(26 * scale_ui))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close: Button = UISkin.button(word("close"), "ink", Vector2(110, 46) * scale_ui)
	header.add_child(close)
	close.pressed.connect(queue_free)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300 * scale_ui
	body.add_child(left)
	var search := LineEdit.new()
	search.placeholder_text = word("search")
	search.custom_minimum_size.y = 46 * scale_ui
	left.add_child(search)
	var category := OptionButton.new()
	category.custom_minimum_size.y = 44 * scale_ui
	left.add_child(category)
	category.add_item(word("all"))
	category.add_item(word("knowledge"))
	category.add_item(word("hunt"))
	category.add_item(word("other"))
	category.add_item(word("goods"))
	category.add_item(word("ships"))
	category.add_item(word("buildings"))
	category.add_item(word("clothing"))
	category.item_selected.connect(func(i):
		group_mode = i
		_update_filter_counts()
		_filter(search_query))
	var filter := OptionButton.new()
	filter_dropdown = filter
	filter.custom_minimum_size.y = 44 * scale_ui
	left.add_child(filter)
	var pending := Label.new()
	pending.text = word("pending_categories") + "\n" + word("background")
	pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pending.add_theme_font_size_override("font_size", maxi(12, int(14 * scale_ui)))
	left.add_child(pending)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("v_separation", int(14 * scale_ui))
	left.add_child(list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	status_label = Label.new()
	right.add_child(status_label)
	var snapshot := source_count_snapshot()
	if not snapshot.is_empty():
		var selector := OptionButton.new()
		selector.add_item(word("build_counts") + " · " + word("knowledge") + "/" + word("hunt"))
		var keys: Array[String] = [""]
		for key in snapshot.category_counts:
			if key is String and WORDS.has(key):
				keys.append(key)
				selector.add_item(word(key))
		var routes: Variant = snapshot.get("route_counts", {})
		if routes is Dictionary:
			for key in routes:
				if key is String and WORDS.has(key) and routes[key] is Dictionary:
					keys.append(key)
					selector.add_item(word(key))
		right.add_child(selector)
		var summary := Label.new()
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.add_theme_font_size_override("font_size", maxi(12, int(14 * scale_ui)))
		summary.text = source_count_text(snapshot, "")
		summary.tooltip_text = word("build_counts") + " · UTC " + str(snapshot.get("snapshot_utc", ""))
		right.add_child(summary)
		selector.item_selected.connect(func(i): summary.text = source_count_text(snapshot, keys[i]))
	preview = CenterContainer.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(preview)
	clip_label = Label.new()
	clip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(clip_label)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(controls)
	for info in [["-", -8.0], ["+", 8.0]]:
		var b: Button = UISkin.button(info[0], "paper", Vector2(75, 48) * scale_ui)
		controls.add_child(b)
		b.pressed.connect(func():
			if is_instance_valid(view) and view.cam:
				view.cam.fov = clampf(view.cam.fov - info[1], 18.0, 65.0))
	var replay: Button = UISkin.button(word("replay"), "gold", Vector2(180, 48) * scale_ui)
	controls.add_child(replay)
	replay.pressed.connect(func():
		if not sequence.is_empty():
			clip_index = -1
			_next_clip())
	rows = catalog()
	for key in ["all", "registered", "replacement", "missing", "partial"]: filter.add_item(word(key))
	for i in range(1, category.item_count):
		var label := category.get_item_text(i)
		var size := rows.filter(func(row): return row.group == label).size()
		category.set_item_text(i, "%s %d" % [label, size])
	category.set_item_text(0, "%s %d" % [word("all"), rows.size()])
	_update_filter_counts()
	filter.item_selected.connect(func(i):
		mode = i
		_filter(search_query))
	list.item_selected.connect(func(i): _select(str(list.get_item_metadata(i))))
	search.text_changed.connect(_filter)
	_filter("")

func _filter(query: String) -> void:
	search_query = query
	list.clear()
	var q := query.strip_edges().to_lower()
	for row in rows:
		if not _in_group(row): continue
		var partial: bool = row.get("partial", false)
		if mode == 4 and not partial: continue
		if partial and mode not in [0, 4]: continue
		if not partial and ((mode == 1 and (row.path == "" or not row.proven)) or (mode == 2 and (row.path == "" or row.proven)) or (mode == 3 and row.path != "")): continue
		if q != "" and not (str(row.name).to_lower().contains(q) or str(row.id).contains(q)): continue
		var i := list.add_item(str(row.name) + " · " + str(row.group) + (" · " + word("partial") if partial else (" · " + word("missing") if row.path == "" else (" · HOLD" if row.held else (" · " + word("registered") if row.proven else " · " + word("replacement"))))))
		list.set_item_metadata(i, row.id)
		if row.id == selected_id: list.select(i)
	if list.item_count > 0 and list.get_selected_items().is_empty():
		list.select(0)
		_select(str(list.get_item_metadata(0)))
	elif list.item_count == 0:
		_clear_model()
		status_label.text = word("none")

func _clear_model() -> void:
	sequence.clear()
	clip_index = -1
	selected_id = ""
	clip_label.text = ""
	if is_instance_valid(view):
		preview.remove_child(view)
		view.queue_free()
	view = null

func _select(id: String) -> void:
	if id == selected_id: return
	_clear_model()
	for row in rows:
		if row.id != id: continue
		selected_id = id
		status_label.text = str(row.name) + " · " + word("hold" if row.held else ("registered" if row.proven else "replacement"))
		if row.get("partial", false):
			status_label.text = str(row.name) + " · " + word("partial_hold")
			if row.path == "":
				clip_label.text = word("uv_pending")
				return
		if row.path == "":
			status_label.text = str(row.name) + " · " + word("missing")
			return
		if not bool(row.get("preview_allowed", true)):
			clip_label.text = word("legacy_preview")
			return
		view = MV.new()
		preview.add_child(view)
		var px := maxi(180, int(360 * scale_ui))
		if not view.show_model(row.path, px, false, true, true, row.get("role_review", {})):
			_clear_model()
			status_label.text = word("failed")
			return
		# Only actual imported AnimationPlayer data. RESET is a bind-pose
		# helper, not a playable motion. Never edit the shared animation assets.
		for node in view.holder.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			player.stop()
			for clip in player.get_animation_list():
				if clip == "RESET" or str(clip).ends_with("/RESET"): continue
				var length := player.get_animation(clip).length
				if length <= 0.0: continue
				sequence.append({"player": player, "clip": clip, "length": length})
		if sequence.is_empty(): clip_label.text = word("clips")
		else: _next_clip()
		return

func _next_clip() -> void:
	if sequence.is_empty(): return
	if clip_index >= 0:
		var old: AnimationPlayer = sequence[clip_index].player
		if is_instance_valid(old): old.stop()
	clip_index = (clip_index + 1) % sequence.size()
	var entry: Dictionary = sequence[clip_index]
	var player: AnimationPlayer = entry.player
	player.play(entry.clip)
	player.seek(0.0, true)
	elapsed = 0.0
	clip_label.text = "%d / %d  ·  %s" % [clip_index + 1, sequence.size(), entry.clip]

func _process(delta: float) -> void:
	if clip_index < 0 or sequence.is_empty(): return
	elapsed += delta
	if elapsed >= float(sequence[clip_index].length): _next_clip()
