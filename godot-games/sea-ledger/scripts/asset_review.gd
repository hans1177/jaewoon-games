extends ColorRect
## Read-only model catalog. Separate from knowledge discovery and gameplay routing.
const MV = preload("res://scripts/model_view.gd")
const REGISTRY = "res://data/native_knowledge_models.json"
const COUNT_SNAPSHOT = "res://data/native_asset_counts.generated.json"
const WORDS = {
	"title": ["3D 도감 · 자산 검수", "3D Catalog · asset review", "3D図鑑・素材確認", "3D图鉴・资产预览"],
	"back_list": ["목록", "List", "一覧", "列表"],
	"marine": ["해양생물", "Marine life", "海洋生物", "海洋生物"],
	"reptile_insect": ["파충류·곤충", "Reptiles & insects", "爬虫類・昆虫", "爬虫・昆虫"],
	"search": ["이름 검색", "Search model", "名前検索", "搜索名称"],
	"no_selection": ["왼쪽 목록에서 선택", "Select an entry", "左の一覧から選択", "在左侧选择"],
	"discovered": ["발견", "Discovered", "発見済", "已发现"],
	"undiscovered": ["미발견", "Undiscovered", "未発見", "未发现"],
	"discovery_na": ["지식카드 대상 아님", "Not a knowledge card", "知識カード対象外", "非知识卡"],
	"card_art": ["지식카드 원화", "Knowledge card art", "知識カード原画", "知识卡原画"],
	"observation": ["관찰 기록", "Observation record", "観察記録", "观察记录"],
	"full_view": ["크게 보기", "Enlarge", "拡大表示", "放大预览"],
	"short_hold": ["검수 중", "Review", "確認中", "待检查"],
	"short_legacy": ["기존·교체", "Legacy", "既存・交換", "旧有·更换"],
	"model_filter": ["모델 전체", "All models", "全モデル", "全部模型"],
	"discovery_filter": ["발견 전체", "All discovery", "全発見状態", "全部发现"],
	"short_proven": ["등록", "Registered", "登録済", "已注册"],
	"hold": ["검수 대기 · 게임 미적용", "Review pending · inactive", "確認待ち・未適用", "待检查 · 未应用"],
	"registered": ["베이크 등록", "Proven baked", "ベイク登録", "已验证烘焙"],
	"replacement": ["기존·미확인 (교체 대상)", "Legacy/unverified · replace", "既存・未確認（交換対象）", "旧有／未验证 · 待替换"],
	"background": ["절차형 지형·바다·하늘·조명은 제거 대상 제외", "Procedural terrain, sea, sky, lighting excluded", "地形・海・空・照明は除外", "程序化地形、海、天空、灯光除外"],
	"missing": ["미등록", "Unregistered", "未登録", "未注册"],
	"regional_cards": ["참조·집합", "Reference/group", "参照・集合", "参照／集合"],
	"regional_ref": ["지역 모델 참조", "Regional reference", "地域モデル参照", "区域模型参照"],
	"regional_unavailable": ["참조 모델 없음", "Reference unavailable", "参照モデルなし", "参照模型不可用"],
	"collective_card": ["집합 카드 · 2D", "Collective card · 2D", "集合カード・2D", "集合卡片 · 2D"],
	"all": ["전체", "All", "すべて", "全部"],
	"hunt": ["사냥", "Hunt", "狩猟", "狩猎"],
	"other": ["기타 등록 자산", "Other registered assets", "その他の登録素材", "其他已注册资产"],
	"goods": ["교역품", "Trade goods", "交易品", "贸易品"],
	"current": ["기존 사용", "Current runtime", "既存使用", "现有使用"],
	"legacy_preview": ["기존 공유 모델 · 신규 미리보기 제외", "Legacy shared model · preview excluded", "既存共有モデル・プレビュー除外", "旧共享模型 · 不预览"],
	"knowledge": ["지식·조업", "Knowledge/fishing", "知識・漁業", "知识／渔业"],
	"pending_categories": ["주민 복장은 제작 현황에서 확인 (공용 몸체)", "See production counts for outfits (shared bodies)", "住民服は制作集計（共用ボディ）", "居民服装见制作统计（共用身体）"],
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
var preview: PanelContainer
var status_label: Label
var clip_label: Label
var view
var sequence: Array[Dictionary] = []
var clip_index := -1
var elapsed := 0.0
var scale_ui := 1.0
var compact_layout := false
var preview_display_size := Vector2(800, 420)
var bird_fit_cache := {}
const CATEGORY_KEYS := ["all", "bird", "fish", "marine", "land_mammal", "land_domestic", "reptile_insect", "goods", "ships", "buildings", "other"]
var browser_panel: VBoxContainer
var viewer_panel: VBoxContainer
var details_panel: PanelContainer
var details_title: Label
var details_status: Label
var details_discovery: Label
var details_art: TextureRect
var details_art_label: Label
var details_description: Label
var details_observation: Label
var split: HBoxContainer
var filters_panel: HBoxContainer
var full_btn: Button
var counts_btn: Button
var info_panel: VBoxContainer
var discovery_filter: OptionButton
var discovery_mode := 0
var enlarged := false
var touch := 44.0
var text_size := 18
var snapshot_data: Dictionary = {}
const CATEGORY_ICONS := {"all":"book", "bird":"paw", "fish":"food", "marine":"compass", "land_mammal":"paw", "land_domestic":"paw", "reptile_insect":"leaf", "goods":"crate", "ships":"ship", "buildings":"column", "other":"book"}
var back_btn: Button
var view_counts: VBoxContainer
var page_text: Label
var page_prev: Button
var page_next: Button
var asset_prev: Button
var asset_next: Button
var matches: Array[Dictionary] = []
var page_size := 8
var page_index := 0
var match_index := -1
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

# One versioned inspection-only eagle slot. The old row and model remain
# authoritative; the new fixed path can only replace its catalog preview.
# Source checkouts validate raw candidate bytes and the receipt where present.
# Exports strip tools/* and imported raw GLBs, so rely on the packaged
# publisher registry evidence plus the actual PackedScene in that case.
static func _eagle_review_revision_path(doc: Dictionary, prior: Dictionary) -> String:
	const PRIOR_MODEL := "b51028607c43c4eee92f7b06f730c4d210704c7ba52838b6febfbaab044f7f15"
	const PRIOR_PROOF := "df346608465792063c5e0e3da19d0aa50b19db262a4ae23411eea8f61d18fade"
	const SOURCE := "93b14045f581b39e37e1eb4abbca472bd1edb3ef6d2875d11fb2db354955b612"
	const MAKER := "7b50c6b92272f7f1e45e6772505b541be02d1ee3"
	const ASSET := "am_bald_eagle_review_soaring_v1"
	if prior.get("asset") != "am_bald_eagle_review" or prior.get("route") != "asset_only" or prior.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return ""
	if prior.get("candidate_sha256") != PRIOR_MODEL or prior.get("source_sha256") != SOURCE or prior.get("registration_proof_sha256") != PRIOR_PROOF: return ""
	if not prior.get("visual_approval") is bool or prior.visual_approval or not prior.get("production_activation") is bool or prior.production_activation: return ""
	var revisions: Variant = doc.get("review_revisions", {})
	if not revisions is Dictionary: return ""
	var revision: Variant = revisions.get("am_bald_eagle", {})
	if not revision is Dictionary: return ""
	if revision.get("revision") != "bald_eagle_soaring_v1" or revision.get("asset") != ASSET: return ""
	if revision.get("route") != "asset_only_revision" or revision.get("status") != "REVIEW_REVISION_REGISTERED_HOLD": return ""
	if revision.get("source_sha256") != SOURCE or revision.get("maker_git_blob") != MAKER: return ""
	if revision.get("prior_candidate_sha256") != PRIOR_MODEL or revision.get("prior_registration_proof_sha256") != PRIOR_PROOF: return ""
	if not revision.get("visual_approval") is bool or revision.visual_approval or not revision.get("production_activation") is bool or revision.production_activation: return ""
	if not valid_sha(revision.get("candidate_sha256")) or not valid_sha(revision.get("registration_proof_sha256")): return ""
	if revision.candidate_sha256 == PRIOR_MODEL or revision.registration_proof_sha256 == PRIOR_PROOF: return ""
	var path := "res://assets/vibe_review/" + ASSET + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"): return ""
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != revision.candidate_sha256: return ""
	var receipt := "res://tools/registration_evidence/am_bald_eagle_revision_%s.json" % revision.registration_proof_sha256
	if FileAccess.file_exists(receipt):
		if FileAccess.get_sha256(receipt) != revision.registration_proof_sha256: return ""
		var evidence: Variant = JSON.parse_string(FileAccess.get_file_as_string(receipt))
		if not _eagle_receipt_matches(evidence, revision): return ""
	elif OS.has_feature("editor") and FileAccess.file_exists(path):
		# A source checkout with the original file must also retain its proof.
		# The export preset intentionally excludes tools/*.
		return ""
	return path


static func _eagle_receipt_matches(evidence: Variant, revision: Dictionary) -> bool:
	if not evidence is Dictionary or evidence.get("schema") != "sea-ledger-native-knowledge-registration-v1": return false
	var commit := str(evidence.get("source_commit", ""))
	if commit.length() != 40 or not commit.is_valid_hex_number(): return false
	if not evidence.get("production_activation") is bool or evidence.production_activation: return false
	var decision: Variant = evidence.get("decision", {})
	var runtime: Variant = evidence.get("runtime_proof", {})
	if not decision is Dictionary or not runtime is Dictionary: return false
	if decision.get("status") != "ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or decision.get("id") != "am_bald_eagle": return false
	for key in ["revision", "route", "source_sha256", "maker_git_blob", "prior_candidate_sha256", "prior_registration_proof_sha256", "candidate_sha256", "visual_approval", "production_activation"]:
		if decision.get(key) != revision.get(key): return false
	if runtime.get("candidate_sha256") != revision.candidate_sha256: return false
	if runtime.get("engine_sha256") != "6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd": return false
	if runtime.get("actual_godot_load") != true or runtime.get("actual_consumer_route") != false or runtime.get("asset_review_inactive") != true: return false
	return true


# Exact cormorant motion-only review; never switches the live hunting or world model.
# Exact source-backed closed mallard revision for inspection only.
static func _wildduck_review_revision_path(doc: Dictionary, prior: Dictionary) -> String:
	const SOURCE := "49959b1b8e0401770e2bb0f19b1becae59e10c3f505939044397e5cd15e4b636"
	const OLD_MODEL := "a5486e649a0cb98742e346297b3e3236419c612e3a3de88d54d6e4579ef331cc"
	const OLD_PROOF := "7000df2a697fe90b01b87309932ffd1e0480f78eb9b90985034c1c7618157ebf"
	const MODEL := "c1af733d12141ce6067baef296514c333f89c3667ed3bacdbfac8e179e3f24f8"
	const MAKER := "f6f8728af122d17ebbc32d8e8f00bc3fb7568469"
	const ASSET := "zoo_wildduck_review_closed_v1"
	if prior.get("asset") != "zoo_wildduck_review" or prior.get("route") != "asset_only" or prior.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return ""
	if prior.get("candidate_sha256") != OLD_MODEL or prior.get("registration_proof_sha256") != OLD_PROOF or prior.get("source_sha256") != SOURCE: return ""
	if prior.get("visual_approval") != false or prior.get("production_activation") != false: return ""
	var revisions: Variant = doc.get("review_revisions", {})
	if not revisions is Dictionary: return ""
	var row: Variant = revisions.get("zoo_wildduck", {})
	if not row is Dictionary or row.get("revision") != "wildduck_closed_v1" or row.get("route") != "asset_only_wildduck_closed_revision" or row.get("asset") != ASSET or row.get("status") != "REVIEW_REVISION_REGISTERED_HOLD": return ""
	if row.get("source_sha256") != SOURCE or row.get("maker_git_blob") != MAKER or row.get("candidate_sha256") != MODEL or row.get("prior_candidate_sha256") != OLD_MODEL or row.get("prior_registration_proof_sha256") != OLD_PROOF: return ""
	if not valid_sha(row.get("registration_proof_sha256")) or not valid_sha(row.get("visual_bundle_sha256")) or row.get("visual_approval") != false or row.get("production_activation") != false: return ""
	var path := "res://assets/vibe_review/" + ASSET + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"): return ""
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != MODEL: return ""
	var receipt := "res://tools/registration_evidence/zoo_wildduck_revision_%s.json" % row.registration_proof_sha256
	if FileAccess.file_exists(receipt):
		if FileAccess.get_sha256(receipt) != row.registration_proof_sha256: return ""
		var evidence: Variant = JSON.parse_string(FileAccess.get_file_as_string(receipt))
		if not evidence is Dictionary or evidence.get("schema") != "sea-ledger-native-knowledge-registration-v1" or evidence.get("production_activation") != false: return ""
		var decision: Variant = evidence.get("decision", {})
		var runtime: Variant = evidence.get("runtime_proof", {})
		if not decision is Dictionary or not runtime is Dictionary or decision.get("id") != "zoo_wildduck" or decision.get("status") != "ASSET_TECHNICAL_IMPORT_CANDIDATE_READY": return ""
		for k in ["revision","route","asset","source_sha256","maker_git_blob","candidate_sha256","prior_candidate_sha256","prior_registration_proof_sha256","visual_bundle_sha256","visual_approval","production_activation"]:
			if decision.get(k) != row.get(k): return ""
		var visual: Variant = decision.get("actual_visual", {})
		if not visual is Dictionary or visual.get("native_renderer_capture") != true or visual.get("native_render_verified") != true or visual.get("visual_approval") != false or visual.get("production_activation") != false: return ""
		if runtime.get("candidate_sha256") != MODEL or runtime.get("actual_godot_load") != true or runtime.get("asset_review_inactive") != true: return ""
	elif OS.has_feature("editor") and FileAccess.file_exists(path): return ""
	return path


static func _cormorant_review_revision_path(doc: Dictionary, prior: Dictionary) -> String:
	const PRIOR_MODEL := "04f194a75aa95da1e3505781523a0a12c3ed0170701a92b721c4fa18f501eb91"
	const PRIOR_PROOF := "fdc96ee704f152963e5f7a97d42450c212a6e8b477efbdf3e124ec8f74a663a8"
	const SOURCE := "1140416be42a9ae7566e943ae7df1f753bb3eb6df7199d2065c9c50987d72d25"
	const MAKER := "d6220d3975d915f3e5c4b40c92fbd1be88610eec"
	const ASSET := "zoo_cormorant_review_swim_v1"
	if prior.get("asset") != "zoo_cormorant_review" or prior.get("route") != "asset_only" or prior.get("status") != "ASSET_REGISTERED_REVIEW_HOLD": return ""
	if prior.get("candidate_sha256") != PRIOR_MODEL or prior.get("source_sha256") != SOURCE or prior.get("registration_proof_sha256") != PRIOR_PROOF: return ""
	if not prior.get("visual_approval") is bool or prior.visual_approval or not prior.get("production_activation") is bool or prior.production_activation: return ""
	var revisions: Variant = doc.get("review_revisions", {})
	if not revisions is Dictionary: return ""
	var revision: Variant = revisions.get("zoo_cormorant", {})
	if not revision is Dictionary: return ""
	if revision.get("revision") != "cormorant_swim_v1" or revision.get("asset") != ASSET: return ""
	if revision.get("route") != "asset_only_cormorant_motion_revision" or revision.get("status") != "REVIEW_REVISION_REGISTERED_HOLD": return ""
	if revision.get("source_sha256") != SOURCE or revision.get("maker_git_blob") != MAKER: return ""
	if revision.get("prior_candidate_sha256") != PRIOR_MODEL or revision.get("prior_registration_proof_sha256") != PRIOR_PROOF: return ""
	if not revision.get("visual_approval") is bool or revision.visual_approval or not revision.get("production_activation") is bool or revision.production_activation: return ""
	if not valid_sha(revision.get("candidate_sha256")) or not valid_sha(revision.get("registration_proof_sha256")): return ""
	if revision.candidate_sha256 != "ed9e55a42a874fe70cd0aa38efd9c4945168a0e3ffdd3333191c392ff59615f1" or revision.registration_proof_sha256 == PRIOR_PROOF: return ""
	if revision.get("import_sha256") != "db84328f2b449eefea5a185838051ed99e558984b0e8d635df4cf277efe04648": return ""
	var path := "res://assets/vibe_review/" + ASSET + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"): return ""
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != revision.candidate_sha256: return ""
	if FileAccess.file_exists(path + ".import"):
		var cfg := ConfigFile.new()
		if cfg.load(path + ".import") != OK or cfg.get_value("params", "animation/remove_immutable_tracks", true) != false or cfg.get_value("params", "animation/fps", 0) != 30 or cfg.get_value("params", "meshes/generate_lods", true) != false: return ""
	var receipt := "res://tools/registration_evidence/zoo_cormorant_revision_%s.json" % revision.registration_proof_sha256
	if FileAccess.file_exists(receipt):
		if FileAccess.get_sha256(receipt) != revision.registration_proof_sha256: return ""
		var evidence: Variant = JSON.parse_string(FileAccess.get_file_as_string(receipt))
		if not _cormorant_receipt_matches(evidence, revision): return ""
	elif OS.has_feature("editor") and FileAccess.file_exists(path):
		# A source checkout with the original file must also retain its proof.
		# The export preset intentionally excludes tools/*.
		return ""
	return path


static func _cormorant_receipt_matches(evidence: Variant, revision: Dictionary) -> bool:
	if not evidence is Dictionary or evidence.get("schema") != "sea-ledger-native-knowledge-registration-v1": return false
	var commit := str(evidence.get("source_commit", ""))
	if commit.length() != 40 or not commit.is_valid_hex_number(): return false
	if not evidence.get("production_activation") is bool or evidence.production_activation: return false
	var decision: Variant = evidence.get("decision", {})
	var runtime: Variant = evidence.get("runtime_proof", {})
	if not decision is Dictionary or not runtime is Dictionary: return false
	if decision.get("status") != "ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or decision.get("id") != "zoo_cormorant": return false
	for key in ["revision", "route", "source_sha256", "maker_git_blob", "prior_candidate_sha256", "prior_registration_proof_sha256", "candidate_sha256", "import_sha256", "visual_approval", "production_activation"]:
		if decision.get(key) != revision.get(key): return false
	if runtime.get("candidate_sha256") != revision.candidate_sha256: return false
	if runtime.get("engine_sha256") != "6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd": return false
	if runtime.get("actual_godot_load") != true or runtime.get("actual_consumer_route") != false or runtime.get("asset_review_inactive") != true: return false
	var editor: Variant = decision.get("editor_proof", {})
	if not editor is Dictionary or editor.get("editor_imported_packed_scene") != true or editor.get("import_sha256") != revision.import_sha256 or editor.get("engine_sha256") != runtime.get("engine_sha256"): return false
	var metrics: Variant = editor.get("metrics", {})
	if not metrics is Dictionary or metrics.get("errors") != [] or metrics.get("new_total_clips") != 15: return false
	return true


# The exact canonical inventory merges these two regional cards into existing
# species targets. Do not mint another asset, count it as registered, or change
# discovery/gameplay. Only a model already proven by the normal catalog may be
# previewed, and its review-hold status is retained.
static func _regional_fish_cards(by: Dictionary) -> void:
	for id in {"am_cod_grand": "zoo_cod", "am_piranha": "zoo_piranha"}:
		if not by.has(id): continue
		var target_id: String = {"am_cod_grand": "zoo_cod", "am_piranha": "zoo_piranha"}[id]
		var target: Dictionary = by.get(target_id, {})
		var row: Dictionary = by[id]
		# Preserve an actual independent exact registered route should one ever exist.
		if row.get("proven", false) and not str(row.get("path", "")).is_empty(): continue
		row["regional_reference"] = target_id
		row["reference_name"] = GameState.card_name(target_id) if target_id == "zoo_cod" else str(row.name)
		row["path"] = ""
		row["proven"] = false
		row["held"] = false
		if target.get("proven", false) and not str(target.get("path", "")).is_empty():
			row["path"] = target.path
			row["held"] = target.get("held", false)
			row["preview_allowed"] = target.get("preview_allowed", true)
	# The Great Barrier Reef fish card depicts a group, not a named taxon.
	if by.has("pac_great_barrier_fish"):
		var collective: Dictionary = by["pac_great_barrier_fish"]
		if not collective.get("proven", false):
			collective["collective_card"] = true
			collective["path"] = ""
			collective["held"] = false

static func _reference_card(row: Dictionary) -> bool:
	return row.has("regional_reference") or bool(row.get("collective_card", false))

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
			if held and id == "am_bald_eagle":
				var revision_path := _eagle_review_revision_path(doc, row)
				if not revision_path.is_empty(): path = revision_path
			elif held and id == "zoo_cormorant":
				var revision_path := _cormorant_review_revision_path(doc, row)
				if not revision_path.is_empty(): path = revision_path
			elif held and id == "zoo_wildduck":
				var revision_path := _wildduck_review_revision_path(doc, row)
				if not revision_path.is_empty(): path = revision_path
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
	_regional_fish_cards(by)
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
	return group_mode == 0 or row.get("category", "other") == CATEGORY_KEYS[group_mode]

static func _category(row: Dictionary, snapshot: Dictionary) -> String:
	if _reference_card(row): return "fish"
	var groups: Variant = snapshot.get("catalog_categories", {})
	var exact := str(groups.get(row.id, "")) if groups is Dictionary else ""
	match exact:
		"bird": return "bird"
		"fish", "freshwater_fish": return "fish"
		"marine_mammal", "marine_reptile", "mollusk", "crustacean", "cnidarian", "echinoderm": return "marine"
		"land_mammal": return "land_mammal"
		"land_domestic": return "land_domestic"
		"land_reptile", "insect": return "reptile_insect"
	for key in ["goods", "ships", "buildings"]:
		if row.group == word(key): return key
	return "other"

func _known_card(row: Dictionary) -> bool:
	return not GameState.card_def(str(row.id)).is_empty()

func _discovered(row: Dictionary) -> bool:
	return _known_card(row) and GameState.discovered.has(str(row.id))

func _update_filter_counts() -> void:
	var n := 0
	var proven := 0
	var missing := 0
	var references := 0
	for row in rows:
		if not _in_group(row): continue
		n += 1
		if _reference_card(row): references += 1
		elif row.path == "": missing += 1
		elif row.proven: proven += 1
	var names := ["model_filter", "short_proven", "short_legacy", "missing", "regional_cards"]
	var counts := [n, proven, n - proven - missing - references, missing, references]
	for i in names.size():
		filter_dropdown.set_item_text(i, "%s %d" % [word(names[i]), counts[i]])
	var found := 0
	var known := 0
	for row in rows:
		if _in_group(row) and _known_card(row):
			known += 1
			if _discovered(row): found += 1
	if is_instance_valid(discovery_filter):
		discovery_filter.set_item_text(0, word("discovery_filter") + " " + str(n))
		discovery_filter.set_item_text(1, word("discovered") + " " + str(found))
		discovery_filter.set_item_text(2, word("undiscovered") + " " + str(known - found))

func _button(caption: String, kind := "paper", width := 0.0) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(maxf(touch, width), touch)
	b.add_theme_font_size_override("font_size", text_size)
	b.clip_text = true
	UISkin.menu_button_skin(b, kind, 6, 3)
	return b


func _label(caption: String, prominent := false) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", text_size + (4 if prominent else 0))
	l.add_theme_color_override("font_color", UISkin.MENU_IVORY)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _style_filter(c: Control) -> void:
	c.custom_minimum_size.y = touch
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_font_size_override("font_size", text_size)
	for state in ["normal", "hover", "pressed", "focus"]:
		c.add_theme_stylebox_override(state, UISkin.menu_surface("ink", state, 7, 3))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		c.add_theme_color_override(state, UISkin.MENU_IVORY)
	if c is OptionButton:
		var pop := (c as OptionButton).get_popup()
		pop.add_theme_font_size_override("font_size", text_size)
		pop.add_theme_constant_override("v_separation", maxi(6, int(touch - text_size * 1.5)))


func go_back() -> void:
	if enlarged: _toggle_enlarged()
	elif is_instance_valid(view_counts) and view_counts.visible: _toggle_counts()
	elif not selected_id.is_empty(): _back_to_list()
	else: queue_free()


func setup(u: float) -> void:
	var vp_size := get_viewport_rect().size
	var ratio := UISkin.menu_touch_ratio()
	compact_layout = UISkin.small()
	scale_ui = u
	touch = ceilf(44.0 * ratio)
	text_size = ceili((14.0 if compact_layout else 17.0) * ratio)
	var pad := ceili(5.0 * ratio)
	var gap := ceili(4.0 * ratio)
	page_size = clampi(int((vp_size.y - 3.0 * touch - 7.0 * gap) / (touch + gap)), 2, 12)
	preview_display_size = Vector2(vp_size.x * 0.43, maxf(touch, vp_size.y - 4.0 * touch))
	color = UISkin.MENU_NAVY
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(key, int(pad))
	var col := VBoxContainer.new()
	margin.add_child(col)
	col.add_theme_constant_override("separation", int(gap))
	var header := HBoxContainer.new()
	col.add_child(header)
	back_btn = _button(word("back_list"), "paper", touch * 1.6)
	back_btn.visible = false
	back_btn.pressed.connect(_back_to_list)
	header.add_child(back_btn)
	status_label = _label(title_text(), true)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(status_label)
	counts_btn = _button(word("build_counts"), "ink", touch * (2.8 if compact_layout else 4.0))
	header.add_child(counts_btn)
	var close := _button(word("close"), "paper", touch * 1.5)
	header.add_child(close)
	close.pressed.connect(queue_free)

	snapshot_data = source_count_snapshot()
	rows = catalog()
	for row in rows: row.category = _category(row, snapshot_data)
	filters_panel = HBoxContainer.new()
	filters_panel.add_theme_constant_override("separation", int(gap))
	col.add_child(filters_panel)
	var search := LineEdit.new()
	search.placeholder_text = word("search")
	search.custom_minimum_size.x = touch * 2.1
	_style_filter(search)
	filters_panel.add_child(search)
	var category := OptionButton.new()
	category.clip_text = true
	category.custom_minimum_size.x = touch * 2.8
	_style_filter(category)
	filters_panel.add_child(category)
	for key in CATEGORY_KEYS:
		var count := rows.size() if key == "all" else rows.filter(func(row): return row.category == key).size()
		category.add_icon_item(UISkin.icon(CATEGORY_ICONS[key]), "%s %d" % [word(key), count])
	category.add_theme_constant_override("icon_max_width", int(touch * 0.55))
	var filter := OptionButton.new()
	filter_dropdown = filter
	filter.clip_text = true
	filter.custom_minimum_size.x = touch * 3.0
	_style_filter(filter)
	filters_panel.add_child(filter)
	for key in ["all", "registered", "replacement", "missing", "regional_cards"]: filter.add_item(word(key))
	discovery_filter = OptionButton.new()
	discovery_filter.clip_text = true
	discovery_filter.custom_minimum_size.x = touch * 2.1
	_style_filter(discovery_filter)
	filters_panel.add_child(discovery_filter)
	for key in ["all", "discovered", "undiscovered"]: discovery_filter.add_item(word(key))
	_update_filter_counts()
	category.item_selected.connect(func(i):
		group_mode = i
		_update_filter_counts()
		_filter(search_query))
	filter.item_selected.connect(func(i):
		mode = i
		_filter(search_query))
	discovery_filter.item_selected.connect(func(i):
		discovery_mode = i
		_filter(search_query))
	search.text_changed.connect(_filter)

	split = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", int(gap))
	col.add_child(split)
	browser_panel = VBoxContainer.new()
	browser_panel.custom_minimum_size.x = vp_size.x * 0.25
	browser_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser_panel.size_flags_stretch_ratio = 0.28
	browser_panel.add_theme_constant_override("separation", int(gap))
	split.add_child(browser_panel)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(touch, touch)
	list.add_theme_font_size_override("font_size", text_size)
	list.add_theme_constant_override("v_separation", int(gap))
	list.add_theme_constant_override("icon_margin", int(gap))
	list.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 4, 2))
	list.add_theme_stylebox_override("selected", UISkin.menu_surface("gold", "normal", 4, 2))
	list.add_theme_stylebox_override("selected_focus", UISkin.menu_surface("gold", "normal", 4, 2))
	list.add_theme_color_override("font_color", UISkin.MENU_IVORY)
	list.add_theme_color_override("font_selected_color", UISkin.MENU_INK)
	browser_panel.add_child(list)
	list.item_selected.connect(func(i):
		var asset := str(list.get_item_metadata(i))
		for at in matches.size():
			if matches[at].id == asset:
				_open_match(at)
				return)
	var pages := HBoxContainer.new()
	browser_panel.add_child(pages)
	page_prev = _button("◀")
	page_next = _button("▶")
	page_text = _label("")
	page_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(page_prev)
	pages.add_child(page_text)
	pages.add_child(page_next)
	page_prev.pressed.connect(func(): page_index -= 1; _show_page())
	page_next.pressed.connect(func(): page_index += 1; _show_page())

	viewer_panel = VBoxContainer.new()
	viewer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewer_panel.size_flags_stretch_ratio = 0.47
	viewer_panel.add_theme_constant_override("separation", int(gap))
	split.add_child(viewer_panel)
	preview = PanelContainer.new()
	preview.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 0, 0))
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.clip_contents = true
	viewer_panel.add_child(preview)
	var empty := _label(word("no_selection"))
	empty.name = "Empty"
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview.add_child(empty)
	clip_label = _label("")
	clip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	viewer_panel.add_child(clip_label)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	viewer_panel.add_child(controls)
	asset_prev = _button("◀")
	asset_next = _button("▶")
	asset_prev.disabled = true
	asset_next.disabled = true
	controls.add_child(asset_prev)
	asset_prev.pressed.connect(func(): _open_match(match_index - 1))
	for info in [["-", -8.0], ["+", 8.0]]:
		var b := _button(info[0])
		controls.add_child(b)
		b.pressed.connect(func():
			if is_instance_valid(view) and view.cam:
				view.cam.fov = clampf(view.cam.fov - info[1], 18.0, 65.0))
	var replay := _button(word("replay"), "gold", touch * 1.85)
	controls.add_child(replay)
	replay.pressed.connect(func():
		if not sequence.is_empty():
			if clip_index >= 0 and is_instance_valid(sequence[clip_index].player): sequence[clip_index].player.stop()
			clip_index = -1
			_next_clip())
	controls.add_child(asset_next)
	asset_next.pressed.connect(func(): _open_match(match_index + 1))
	full_btn = _button(word("full_view"), "ink", touch * 2.0)
	controls.add_child(full_btn)
	full_btn.pressed.connect(_toggle_enlarged)

	details_panel = PanelContainer.new()
	details_panel.custom_minimum_size.x = vp_size.x * 0.22
	details_panel.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 6, 4))
	details_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_panel.size_flags_stretch_ratio = 0.25
	split.add_child(details_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_panel.add_child(sc)
	info_panel = VBoxContainer.new()
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_panel.add_theme_constant_override("separation", int(gap))
	sc.add_child(info_panel)
	details_title = _label(word("no_selection"), true)
	info_panel.add_child(details_title)
	details_status = _label("")
	details_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	info_panel.add_child(details_status)
	details_discovery = _label("")
	info_panel.add_child(details_discovery)
	details_art_label = _label(word("card_art"))
	info_panel.add_child(details_art_label)
	details_art = TextureRect.new()
	details_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	details_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	details_art.custom_minimum_size = Vector2(0, touch * 2.0)
	info_panel.add_child(details_art)
	details_description = _label("")
	details_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_description.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	info_panel.add_child(details_description)
	details_observation = _label("")
	details_observation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_observation.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	info_panel.add_child(details_observation)
	_clear_details()

	view_counts = VBoxContainer.new()
	view_counts.visible = false
	view_counts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(view_counts)
	var selector := OptionButton.new()
	_style_filter(selector)
	var keys: Array[String] = [""]
	selector.add_item(word("all"))
	for key in snapshot_data.get("category_counts", {}):
		if key is String and WORDS.has(key):
			keys.append(key)
			selector.add_item(word(key))
	var routes: Variant = snapshot_data.get("route_counts", {})
	if routes is Dictionary:
		for key in routes:
			if key is String and WORDS.has(key) and routes[key] is Dictionary:
				keys.append(key)
				selector.add_item(word(key))
	view_counts.add_child(selector)
	var summary := _label(source_count_text(snapshot_data, ""))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	view_counts.add_child(summary)
	selector.item_selected.connect(func(i): summary.text = source_count_text(snapshot_data, keys[i]))
	counts_btn.pressed.connect(_toggle_counts)
	_filter("")


func _toggle_enlarged() -> void:
	enlarged = not enlarged
	browser_panel.visible = not enlarged
	details_panel.visible = not enlarged
	filters_panel.visible = not enlarged
	full_btn.text = word("back_list" if enlarged else "full_view")
	back_btn.visible = enlarged


func _toggle_counts() -> void:
	if enlarged: _toggle_enlarged()
	var show := not view_counts.visible
	# No invisible rendering/animation behind the production statistics.
	var reopen := match_index
	_clear_model()
	split.visible = not show
	filters_panel.visible = not show
	view_counts.visible = show
	counts_btn.text = word("back_list" if show else "build_counts")
	if not show and reopen >= 0 and reopen < matches.size(): _open_match(reopen)


func _clear_details() -> void:
	details_title.text = word("no_selection")
	for l in [details_status, details_discovery, details_description, details_observation]: l.text = ""
	details_art.texture = null
	details_art.visible = false
	details_art_label.visible = false


func _status(row: Dictionary) -> String:
	if bool(row.get("collective_card", false)): return word("collective_card")
	if row.has("regional_reference"): return word("regional_unavailable" if row.path == "" else "regional_ref")
	if row.path == "": return word("missing")
	if row.held: return word("short_hold")
	return word("short_proven" if row.proven else "short_legacy")


func _filter(query: String) -> void:
	search_query = query
	page_index = 0
	matches.clear()
	var q := query.strip_edges().to_lower()
	for row in rows:
		if not _in_group(row): continue
		var reference := _reference_card(row)
		if (mode == 4 and not reference) or (mode > 0 and mode < 4 and reference): continue
		if (mode == 1 and (row.path == "" or not row.proven)) or (mode == 2 and (row.path == "" or row.proven)) or (mode == 3 and row.path != ""): continue
		if discovery_mode == 1 and not _discovered(row): continue
		if discovery_mode == 2 and (not _known_card(row) or _discovered(row)): continue
		if q != "" and not (str(row.name).to_lower().contains(q) or str(row.id).contains(q)): continue
		matches.append(row)
	# Preserve the selected model only when it remains in the filtered set.
	match_index = -1
	for at in matches.size():
		if matches[at].id == selected_id:
			match_index = at
			page_index = int(float(at) / page_size)
			break
	if match_index < 0:
		_clear_model()
		_clear_details()
		asset_prev.disabled = true
		asset_next.disabled = true
	else:
		asset_prev.disabled = match_index == 0
		asset_next.disabled = match_index + 1 >= matches.size()
	_show_page()


func _row_icon(row: Dictionary) -> Texture2D:
	var p := "res://assets/cards/%s.webp" % row.id
	if _known_card(row) and ResourceLoader.exists(p, "Texture2D"):
		return load(p) as Texture2D
	return UISkin.icon(str(CATEGORY_ICONS.get(row.category, "book")))


func _show_page() -> void:
	var total := maxi(1, ceili(float(matches.size()) / page_size))
	page_index = clampi(page_index, 0, total - 1)
	list.clear()
	for at in range(page_index * page_size, mini(matches.size(), (page_index + 1) * page_size)):
		var row := matches[at]
		var i := list.add_item(str(row.name) + " · " + _status(row), _row_icon(row))
		list.set_item_metadata(i, row.id)
		list.set_item_tooltip(i, str(row.name) + " · " + _status(row))
		if row.id == selected_id: list.select(i)
	page_text.text = "%d / %d · %d" % [page_index + 1, total, matches.size()]
	page_prev.disabled = page_index == 0
	page_next.disabled = page_index + 1 >= total


func _open_match(at: int) -> void:
	if at < 0 or at >= matches.size(): return
	match_index = at
	page_index = int(float(at) / page_size)
	asset_prev.disabled = at == 0
	asset_next.disabled = at + 1 >= matches.size()
	_select(str(matches[at].id))
	_show_page()


func _back_to_list() -> void:
	if enlarged: _toggle_enlarged(); return
	_clear_model()
	_clear_details()
	match_index = -1
	asset_prev.disabled = true
	asset_next.disabled = true
	_show_page()


func _clear_model() -> void:
	sequence.clear()
	clip_index = -1
	selected_id = ""
	clip_label.text = ""
	if is_instance_valid(view):
		preview.remove_child(view)
		view.queue_free()
	view = null
	preview.get_node("Empty").visible = true
	preview.get_node("Empty").text = word("no_selection")


func _details(row: Dictionary) -> void:
	details_title.text = str(row.name)
	details_title.tooltip_text = str(row.name)
	if _reference_card(row):
		details_status.text = _status(row)
		if row.has("regional_reference"):
			details_status.text += " · " + str(row.reference_name)
			if row.path != "" and row.held: details_status.text += " · " + word("hold")
	else:
		details_status.text = word("missing" if row.path == "" else ("hold" if row.held else ("registered" if row.proven else "replacement")))
	details_status.tooltip_text = details_status.text
	var found := _discovered(row)
	details_discovery.text = word("discovered" if found else ("undiscovered" if _known_card(row) else "discovery_na"))
	var p := "res://assets/cards/%s.webp" % row.id
	var has_art := _known_card(row) and ResourceLoader.exists(p, "Texture2D")
	details_art.texture = load(p) as Texture2D if has_art else null
	details_art.visible = has_art
	details_art_label.visible = has_art
	details_description.text = GameState.card_desc(str(row.id)) if found else ""
	details_observation.text = ""
	# Asset availability is not a discovery. Read only the game's own record.
	var origin: Variant = GameState.card_origins.get(str(row.id), {})
	if found and origin is Dictionary and not origin.is_empty():
		var evidence := PackedStringArray()
		if origin.has("portId"): evidence.append(GameState.port_name(str(origin.portId)))
		if origin.has("day"): evidence.append(word("observation") + " · " + str(origin.day))
		var why := GameState.Explore.why(str(row.id), origin)
		if why != "": evidence.append(why)
		details_observation.text = "\n".join(evidence)


func _select(id: String) -> void:
	if id == selected_id: return
	_clear_model()
	for row in rows:
		if row.id != id: continue
		selected_id = id
		_details(row)
		preview.get_node("Empty").text = _status(row) if row.path == "" else word("failed")
		if row.path == "": return
		if not bool(row.get("preview_allowed", true)):
			preview.get_node("Empty").text = word("legacy_preview")
			return
		view = MV.new()
		preview.add_child(view)
		var px := maxi(180, int(preview_display_size.y / UISkin.menu_touch_ratio()))
		if not view.show_model(row.path, px, false, true, true):
			_clear_model()
			selected_id = id
			preview.get_node("Empty").text = word("failed")
			return
		preview.get_node("Empty").visible = false
		view.custom_minimum_size = Vector2.ZERO
		view.stretch_shrink = maxi(1, int(UISkin.menu_touch_ratio()))
		# Only actual imported AnimationPlayer data; no new motion assets.
		for node in view.holder.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			player.stop()
			# Optional private pose study for the exact registered gannet only.
			preload("res://scripts/gannet_review_motion.gd").attach(player, str(row.path))
			for clip in player.get_animation_list():
				if clip == "RESET" or str(clip).ends_with("/RESET"): continue
				var length := player.get_animation(clip).length
				if length <= 0.0: continue
				sequence.append({"player": player, "clip": clip, "length": length})
		if row.category == "bird": _bird_preview_fit(str(row.path))
		if sequence.is_empty(): clip_label.text = word("clips")
		else: _next_clip()
		return

# Bird silhouettes need a raised three-quarter view, not an edge-on front.
# Fit once from the selected imported rig's mesh influence bounds and its own
# authored clips. No mesh, animation resource, registry or per-frame skin bake.
func _bird_preview_fit(path: String) -> void:
	var camera: Camera3D = view.cam
	var elevation := deg_to_rad(28.0)
	var direction := Vector3(0, sin(elevation), cos(elevation))
	var distance := camera.position.length()
	# The vertical FOV remains the user's zoom control; reserve a small margin
	# and fit for the compact viewport; enlarged is wider. When selecting
	# inside the enlarged screen or before layout, use a square safe fallback.
	var slope := tan(deg_to_rad(camera.fov * 0.5)) * 0.90
	var aspect := 1.0
	if not enlarged and preview.size.y > 0.0 and preview.size.x > 0.0:
		aspect = minf(1.6, preview.size.x / preview.size.y * 0.94)
	# Round down, never wider, to share fits across small layout differences.
	aspect = maxf(0.25, floorf(aspect * 20.0) / 20.0)
	var cache_key := "%s|%.2f" % [path, aspect]
	var cached: Dictionary = bird_fit_cache.get(cache_key, {})
	if not cached.is_empty() and cached.distances.size() == sequence.size():
		for i in sequence.size(): sequence[i]["review_distance"] = cached.distances[i]
		_bird_camera_pose(camera, direction, float(cached.distance), float(cached.farthest))
		return
	var rig_boxes: Array[Dictionary] = []
	var floor_points: Array[Vector3] = []
	for child in view.holder.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null: continue
		var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		if rig == null or mesh.skin == null:
			for corner in 8:
				floor_points.append(view.holder.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb().get_endpoint(corner))
			continue
		var boxes := {}
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if vertices.is_empty() or arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null: continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var stride := int(bones.size() / vertices.size())
			if stride <= 0 or weights.size() != bones.size(): continue
			for i in vertices.size():
				for j in stride:
					var at := i * stride + j
					if weights[at] <= 0.0: continue
					var bind := bones[at]
					if bind < 0 or bind >= mesh.skin.get_bind_count(): continue
					var bone := mesh.skin.get_bind_bone(bind)
					if bone < 0: bone = rig.find_bone(mesh.skin.get_bind_name(bind))
					if bone < 0 or bone >= rig.get_bone_count(): continue
					var point := mesh.skin.get_bind_pose(bind) * vertices[i]
					boxes[bone] = (boxes[bone] as AABB).expand(point) if boxes.has(bone) else AABB(point, Vector3.ZERO)
		if not boxes.is_empty(): rig_boxes.append({"rig": rig, "boxes": boxes})
	for point in floor_points:
		distance = maxf(distance, _bird_fit_distance(point, elevation, slope, aspect))
	# Each skin-weighted vertex lies inside the convex hull of its bone
	# influences. Test the small bone boxes, not every vertex at each pose.
	distance = maxf(distance, _bird_pose_distance(rig_boxes, elevation, slope, aspect))
	# Keep each clip's framing steady; idle need not be as distant as flight.
	var farthest := distance
	var distances := PackedFloat32Array()
	for entry in sequence:
		var clip_distance := distance
		var player: AnimationPlayer = entry.player
		player.play(entry.clip)
		for sample in 13:
			player.seek(float(entry.length) * sample / 12.0, true)
			clip_distance = maxf(clip_distance, _bird_pose_distance(rig_boxes, elevation, slope, aspect))
		player.stop()
		entry["review_distance"] = clip_distance
		distances.append(clip_distance)
		farthest = maxf(farthest, clip_distance)
	bird_fit_cache[cache_key] = {"distance": distance, "farthest": farthest, "distances": distances}
	_bird_camera_pose(camera, direction, distance, farthest)


func _bird_camera_pose(camera: Camera3D, direction: Vector3, distance: float, farthest: float) -> void:
	# Initial yaw is applied immediately, including reduced-motion mode.
	# Existing drag rotation, auto spin and zoom buttons are unchanged.
	view.yaw = deg_to_rad(36.0)
	view.holder.rotation.y = view.yaw
	camera.transform = Transform3D(Basis(), direction * distance).looking_at(Vector3.ZERO, Vector3.UP)
	camera.far = maxf(camera.far, farthest * 4.0)


func _bird_pose_distance(rig_boxes: Array[Dictionary], elevation: float, slope: float, aspect: float) -> float:
	var required := 0.0
	for entry in rig_boxes:
		var rig: Skeleton3D = entry.rig
		rig.force_update_all_bone_transforms()
		var relative: Transform3D = view.holder.global_transform.affine_inverse() * rig.global_transform
		for bone in entry.boxes:
			var box: AABB = entry.boxes[bone]
			var pose: Transform3D = relative * rig.get_bone_global_pose(bone)
			for corner in 8:
				required = maxf(required, _bird_fit_distance(pose * box.get_endpoint(corner), elevation, slope, aspect))
	return required


func _bird_fit_distance(point: Vector3, elevation: float, slope: float, aspect: float) -> float:
	# Maximum perspective fit over all horizontal rotations; no selected pose
	# or user drag can accidentally set the default camera to a narrow side.
	var radial := Vector2(point.x, point.z).length()
	var e_sin := sin(elevation)
	var e_cos := cos(elevation)
	var upper := radial * absf(e_cos - e_sin / slope) + point.y * (e_sin + e_cos / slope)
	var lower := radial * absf(e_cos + e_sin / slope) + point.y * (e_sin - e_cos / slope)
	var horizontal := radial * sqrt(e_cos * e_cos + 1.0 / pow(slope * aspect, 2.0)) + point.y * e_sin
	return maxf(horizontal, maxf(upper, lower))


func _next_clip() -> void:
	if sequence.is_empty(): return
	if clip_index >= 0:
		var old: AnimationPlayer = sequence[clip_index].player
		if is_instance_valid(old): old.stop()
	clip_index = (clip_index + 1) % sequence.size()
	var entry: Dictionary = sequence[clip_index]
	var player: AnimationPlayer = entry.player
	# Reframe only at clip changes. Preserve the user's yaw and FOV zoom.
	if entry.has("review_distance") and is_instance_valid(view) and view.cam:
		view.cam.position = view.cam.position.normalized() * float(entry.review_distance)
	player.play(entry.clip)
	player.seek(0.0, true)
	elapsed = 0.0
	clip_label.text = "%d / %d  ·  %s" % [clip_index + 1, sequence.size(), entry.clip]

func _process(delta: float) -> void:
	if clip_index < 0 or sequence.is_empty(): return
	elapsed += delta
	if elapsed >= float(sequence[clip_index].length): _next_clip()
