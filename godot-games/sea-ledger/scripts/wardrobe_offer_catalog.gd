extends RefCounted
## Read-only offer descriptions for complete, independently approved previews.
## This is not a SKU entitlement, price table, unlock rule or purchase service.
const Access = preload("res://scripts/avatar_appearance_registry_access.gd")
const KINDS := ["starter_free", "earned_unlock", "game_currency", "cash_cosmetic"]
const KEYS := ["id","assembly_id","slot","option_id","access_kind","effect_kind","status"]
const WORDS := {
	"offers": ["외형 아이템 목록", "Appearance items", "外見アイテム一覧", "外观物品列表"],
	"choose": ["아이템 선택", "Choose item", "アイテムを選択", "选择物品"],
	"preview": ["착용 모습 미리보기", "Preview this look", "試着プレビュー", "预览穿戴效果"],
	"starter_free": ["무료 기본", "Free starter", "無料初期装備", "免费初始物品"],
	"earned_unlock": ["퀘스트·발전 해금", "Earned unlock", "クエスト・発展で解放", "任务·发展解锁"],
	"game_currency": ["게임 내 재화 구매", "In-game currency", "ゲーム内通貨で購入", "游戏内货币购买"],
	"cash_cosmetic": ["현금 유료 외형 전용", "Real-money cosmetic only", "実費の外見専用", "付费外观专用"],
	"appearance_only": ["효과: 외형만 변경 · 능력치 혜택 없음", "Effect: appearance only · no stat advantage", "効果：外見のみ・能力値の優遇なし", "效果：仅改变外观·无属性加成"],
	"owned_look": ["보유한 전체 조합", "Owned complete look", "所有済みの全身組合せ", "已拥有整体搭配"],
	"unowned_look": ["전체 조합 미보유", "Complete look not owned", "未所有の全身組合せ", "尚未拥有整体搭配"],
	"pending": ["선택하여 외형을 미리보세요. 구매 기능은 없습니다.", "Select an appearance to preview. No purchasing.", "外見を選んで試着できます。購入機能なし。", "选择外观进行预览，不支持购买。"],
	"preview_look": ["전체 미리보기 조합", "Complete preview look", "全身プレビュー", "整体预览搭配"],
	"starter_free_note": ["무료 기본 외형 · 유료 구매 없음. 현재 미리보기만 가능합니다.", "Free starter · no paid purchase. Preview only.", "無料初期装備・課金購入なし。試着のみ。", "免费初始物品·无需付费。仅供预览。"],
	"earned_unlock_note": ["퀘스트·발전 해금 전용 · 구체적 해금 조건은 미확정. 현재 미리보기만 가능합니다.", "Earned through quests or progression · specific unlock requirements not set. Preview only.", "クエスト・発展で解放・具体的な条件は未確定。試着のみ。", "通过任务或发展解锁·具体条件尚未确定。仅供预览。"],
	"game_currency_note": ["게임 내 재화 전용 · 가격 미정·구매 불가. 현재 미리보기만 가능합니다.", "In-game currency only · price not set, purchasing unavailable. Preview only.", "ゲーム内通貨のみ・価格未定、購入不可。試着のみ。", "仅使用游戏内货币·价格未定、暂不可购买。仅供预览。"],
	"cash_cosmetic_note": ["현금 유료 외형 전용 · 가격 미정·결제 불가. 현재 미리보기만 가능합니다.", "Real-money cosmetic only · price not set, checkout unavailable. Preview only.", "実費の外見専用・価格未定、決済不可。試着のみ。", "付费外观专用·价格未定、暂不可付款。仅供预览。"],
	"owned_note": ["개별 아이템 소유권이 아닌 전체 조합 상태입니다.", "Ownership refers to the complete look, not an individual item.", "所有表示は個別アイテムではなく全身組合せです。", "拥有状态指整体搭配，并非单件物品。"],
}

static func word(key: String, lang: String) -> String:
	if not WORDS.has(key): return ""
	return String(WORDS[key][maxi(0,Access.LANGS.find(lang))])

## Validated using a separate temporary approved registry; no current player
## selection is mutated. Each item binds to one exact complete look for preview.
## Explicit metadata is required, never inferred from culture or asset name.
static func validate(probe: Access, records: Array, starter: Array) -> Dictionary:
	var valid_rows: Array[Dictionary] = []
	var seen: Dictionary = {}
	var assemblies: Dictionary = {}
	var options: Dictionary = {}
	for row: Variant in records:
		if not row is Dictionary or row.size() != KEYS.size(): return {"ok":false}
		for key in KEYS:
			if not row.has(key): return {"ok":false}
		if row.status != "reviewed_appearance_offer" or row.effect_kind != "appearance_only" or not row.access_kind in KINDS: return {"ok":false}
		if not Access._id(row.id) or not Access._id(row.assembly_id) or not Access._id(row.option_id) or not row.slot is String: return {"ok":false}
		if seen.has(row.id) or assemblies.has(row.assembly_id) or options.has(row.option_id): return {"ok":false}
		if not row.slot in probe.selection_slots() or row.slot == "country": return {"ok":false}
		# Non-starter offers are cosmetic styling only, never a body/identity
		# requirement or an ability/stat enhancement.
		if row.access_kind == "starter_free":
			if not row.assembly_id in starter: return {"ok":false}
		else:
			if row.assembly_id in starter or not (row.slot in Access.FREE_STYLE_SLOTS or row.slot == "outfit"): return {"ok":false}
		if not probe.begin_from(row.assembly_id): return {"ok":false}
		var token: Dictionary = probe.token()
		if token.is_empty() or token.selection.get(row.slot) != row.option_id: return {"ok":false}
		var labels: Dictionary = {}
		for lang: String in Access.LANGS:
			var name := probe.current_option_label(row.slot,lang)
			var look := probe.current_assembly_label(lang)
			if name.is_empty() or look.is_empty(): return {"ok":false}
			labels[lang] = {"item":name,"look":look}
		var clean: Dictionary = {"id":row.id,"assembly_id":row.assembly_id,"option_id":row.option_id,"slot":row.slot,
			"access_kind":row.access_kind,"effect_kind":"appearance_only","labels":labels}
		valid_rows.append(clean)
		seen[row.id] = true; assemblies[row.assembly_id] = true; options[row.option_id] = true
	# Explicit category order, then stable offer IDs. No random or paid promotion.
	valid_rows.sort_custom(func(a,b):
		var ai:=KINDS.find(a.access_kind);var bi:=KINDS.find(b.access_kind)
		return ai<bi if ai!=bi else a.id<b.id)
	return {"ok":true,"rows":valid_rows}

static func rows_for(approved_rows:Array, allowed_assembly_ids:Array, owned_assembly_ids:Array) -> Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for row: Dictionary in approved_rows:
		if not row.assembly_id in allowed_assembly_ids: continue
		var copy: Dictionary=row.duplicate(true)
		copy["owned_look"]=row.assembly_id in owned_assembly_ids
		out.append(copy)
	return out
