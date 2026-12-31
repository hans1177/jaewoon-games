extends Control
## Existing captain's ledger subpage: career direction overview, not another
## main menu or XP system. Optional field research and seafaring trade trials
## use existing gameplay settlement, never a new reward lane.
const CareerInterest = preload("res://scripts/career_interest.gd")
const ExpeditionSpecialty = preload("res://scripts/expedition_specialty.gd")
const CraftSpecialty = preload("res://scripts/craft_specialty.gd")
const TradeSpecialty = preload("res://scripts/trade_specialty.gd")
const MarineSpecialty = preload("res://scripts/marine_specialty.gd")
const ICONS := {"combat":"swords", "exploration":"compass", "seafaring_trade":"ship", "research":"book", "engineering_crafting":"crate", "livelihood":"food", "arts":"quest", "management":"crew"}
const ACTIVITIES := {
	"combat":["육상전·해전·호위", "Land/sea battle · escort", "陸戦・海戦・護衛", "陆战、海战与护卫"],
	"exploration":["유적·자연 탐험", "Ruins · nature", "遺跡・自然探検", "遗迹与自然探索"],
	"seafaring_trade":["항해·교역품 거래", "Sailing · trade", "航海・交易品の取引", "航海与商品交易"],
	"research":["지식 발견·학자 보고", "Discover · report knowledge", "知識の発見・学者への報告", "知识发现与学者报告"],
	"engineering_crafting":["공방 제작·선박 개조", "Craft · ship refit", "工房制作・船の改装", "工坊制作与船舶改装"],
	"livelihood":["어업·사냥·요리·농업", "Fish · hunt · cook · farm", "漁業・狩猟・料理・農業", "渔业、狩猎、烹饪、农业"],
	"arts":["예술 기술 학습·전수", "Learn & share art", "芸術技術の学習・伝達", "艺术技术学习与传授"],
	"management":["동료·함대·항만 운영", "Crew · fleet · port", "仲間・艦隊・港の運営", "同伴、舰队与港口经营"]
}
const MENU_PATHS := {
	"combat":["이야기 → 해전 의뢰", "Story → naval quest", "物語 → 海戦依頼", "故事 → 海战委托"],
	"exploration":["모험 → 탐험", "Adventure → Explore", "冒険 → 探検", "冒险 → 探索"],
	"seafaring_trade":["교역·항해", "Trade · Sailing", "交易・航海", "贸易·航海"],
	"research":["서재·도감 → 발전 나무", "Scholar · Book / tree", "書斎・図鑑 → 発展の樹", "书斋·图鉴 → 发展树"],
	"engineering_crafting":["생활·선박", "Life · Ship", "生活・船", "生活·船舶"],
	"livelihood":["생활", "Life", "生活", "生活"],
	"arts":["항구 도감 → 발전 나무", "Port book → tree", "港の図鑑 → 発展の樹", "港口图鉴 → 发展树"],
	"management":["인물·선박·항구", "People · Ship · Port", "人物・船・港", "人物·船舶·港口"]
}
const TXT := {
	"title":["직업 진로", "Career directions", "職業の進路", "职业方向"],
	"interest":["관심 진로", "Initial interest", "関心のある進路", "初始意向"],
	"chosen":["최종 진로", "Final direction", "最終進路", "最终方向"],
	"trial":["전문 체험 기록", "Experience recorded", "専門体験記録", "专业体验已记录"],
	"pending":["전문 체험 준비 중", "Trial pending", "専門体験は準備中", "专业体验准备中"],
	"not_implemented":["전문 체험 미구현", "Trial unavailable", "専門体験未実装", "专业体验未实现"],
	"progress":["체험", "Trials", "体験", "体验"],
	"research_start":["연구 체험 시작", "Start research", "研究体験を開始", "开始研究体验"],
	"research_intro":["새 지식 발견 → 학자 보고", "New discovery → scholar", "新発見 → 学者へ報告", "新发现 → 学者报告"],
	"research_search":["새 지식 0/1", "New discovery 0/1", "新発見 0/1", "新发现 0/1"],
	"research_pending":["선행 지식 필요 · 새 발견도 가능", "Prerequisite or another discovery", "前提知識または新発見", "前置知识或新发现"],
	"research_report":["보고 대기: %s", "Report: %s", "報告待ち: %s", "待报告: %s"],
	"research_done":["체험 완료: %s", "Trial done: %s", "体験完了: %s", "体验完成: %s"],
	"research_fish":["생활 → 조업·관찰", "Life → fish / observe", "生活 → 漁業・観察", "生活 → 捕鱼·观察"],
	"research_explore":["모험 → 탐험", "Adventure → Explore", "冒険 → 探検", "冒险 → 探索"],
	"research_library":["항구 → 서재", "Port → Scholar", "港 → 書斎", "港口 → 学者"],
	"research_any":["새 탐험 또는 어류 관찰", "Explore or observe fish", "探検または魚を観察", "探索或观察鱼类"],
	"trade_start":["교역 체험 시작", "Start trade", "交易体験を開始", "开始交易体验"],
	"trade_intro":["구매 → 항해 → 판매", "Buy → sail → sell", "購入 → 航海 → 売却", "购买 → 航海 → 出售"],
	"trade_buy":["미보유 상품 새로 구매", "Buy a good not yet owned", "未所持の商品を購入", "购买未持有的商品"],
	"trade_sail":["%s · 다른 항구로", "%s · sail to another port", "%s · 別の港へ", "%s · 航向另一港口"],
	"trade_sell":["%s · 판매", "%s · sell", "%s · 売却", "%s · 出售"],
	"trade_done":["완료: %s", "Done: %s", "完了: %s", "完成: %s"],
	"trade_market":["교역소", "Market", "交易所", "交易所"],
	"trade_route":["해도 → 항해", "Chart → voyage", "海図 → 航海", "海图 → 航海"],
	"trade_lot_note":["새로 산 화물 수량·원가가 바뀌면 다시 구매하세요.", "If your new cargo changes, buy a fresh lot.", "新しく買った貨物が変わったら買い直してください。", "新购货物变化后，请重新购买一批。"],
	"craft_start":["제작 체험 시작", "Start crafting", "制作体験を開始", "开始制作体验"],
	"craft_intro":["공방 허가 → 실제 제작", "Workshop license → craft", "工房許可 → 制作", "工坊许可 → 制作"],
	"craft_license":["공방 허가 절차 진행", "Obtain workshop license", "工房許可を取得", "取得工坊许可"],
	"craft_visit":["허가받은 공방 방문", "Visit your workshop", "許可済み工房を訪問", "前往已许可的工坊"],
	"craft_learn":["제작법 연구", "Learn a recipe", "制作法を研究", "研究制作方法"],
	"craft_materials":["재료·비용 준비: %s", "Prepare inputs: %s", "材料・費用を準備: %s", "准备材料和费用: %s"],
	"craft_make":["제작: %s", "Craft: %s", "制作: %s", "制作: %s"],
	"craft_done":["완료: %s ×%d", "Done: %s ×%d", "完了: %s ×%d", "完成: %s ×%d"],
	"craft_workshop":["생활 → 공방", "Life → Workshop", "生活 → 工房", "生活 → 工坊"],
	"explore_start":["탐험 체험 시작", "Start expedition", "探検体験を開始", "开始探险体验"],
	"explore_intro":["현장 탐험 → 발견", "Expedition → discovery", "現地探検 → 発見", "实地探险 → 发现"],
	"explore_find":["새 발견을 찾아 원정", "Seek a new discovery", "新発見を求めて遠征", "远征寻找新发现"],
	"explore_prepare":["보급·조건 준비", "Prepare supplies / requirements", "補給・条件を準備", "准备补给与条件"],
	"explore_done":["탐험 완료: %s", "Found: %s", "探検完了: %s", "探险完成: %s"],
	"explore_next":["후속 원정 1/2", "Next expedition 1/2", "次の遠征 1/2", "后续远征 1/2"],
	"explore_next_prepare":["후속 원정 준비 1/2", "Prepare next trip 1/2", "次の遠征準備 1/2", "准备后续远征 1/2"],
	"explore_chain_done":["원정 2/2: %s", "2/2: %s", "遠征 2/2: %s", "远征 2/2: %s"],
	"life_start":["생활 체험 시작", "Start livelihood", "生活体験を開始", "开始生活体验"],
	"life_intro":["조업 → 새 요리", "Fish → new recipe", "漁業 → 新料理", "捕鱼 → 新菜谱"],
	"life_catch":["조업으로 물고기 싣기 0/2", "Catch and load fish 0/2", "漁業で魚を積む 0/2", "捕鱼并装货 0/2"],
	"life_wait":["다음 조업 기회 0/2", "Next fishing chance 0/2", "次の漁業機会 0/2", "下次捕鱼机会 0/2"],
	"life_cook":["새 생선 요리 1/2", "New fish recipe 1/2", "新しい魚料理 1/2", "新鱼料理 1/2"],
	"life_need":["생선 확보 후 새 요리 1/2", "Get fish for recipe 1/2", "魚を確保して新料理 1/2", "取得鱼后新料理 1/2"],
	"life_done":["조업·요리 2/2", "Fish & cook 2/2", "漁業・料理 2/2", "捕鱼·料理 2/2"],
	"manage_start":["경영 체험 시작", "Start management", "経営体験を開始", "开始经营体验"],
	"manage_intro":["동료 → 항구 발전", "Crew → port growth", "仲間 → 港の発展", "同伴 → 港口发展"],
	"manage_crew":["영입 또는 적성 배치 0/2", "Recruit or fit a role 0/2", "加入・適性配置 0/2", "招募或适任配置 0/2"],
	"manage_invest":["항구 발전까지 %d 1/2", "%d to port growth 1/2", "港の発展まで %d 1/2", "港口升级尚需 %d 1/2"],
	"manage_other":["다른 항구 발전 1/2", "Grow another port 1/2", "別の港の発展 1/2", "发展另一港口 1/2"],
	"manage_done":["동료·항구 발전 2/2", "Crew & port growth 2/2", "仲間・港の発展 2/2", "同伴·港口发展 2/2"],
	"arts_start":["예술 체험 시작", "Start arts", "芸術体験を開始", "开始艺术体验"],
	"arts_intro":["예술 기술 학습 → 전수", "Learn art → share", "芸術学習 → 伝達", "艺术学习 → 传授"],
	"arts_wait":["서막 이후 기술 학습", "Learn after prologue", "序章後に技術学習", "序章后学习技术"],
	"arts_learn":["외국 예술 기술 학습 0/2", "Learn foreign art 0/2", "外国の芸術学習 0/2", "学习外国艺术 0/2"],
	"arts_share":["다른 나라에 전수 1/2", "Share in another nation 1/2", "別の国へ伝達 1/2", "传授给其他国家 1/2"],
	"arts_relearn":["같은 기술 다시 학습 1/2", "Relearn same art 1/2", "同じ技術を再学習 1/2", "重新学习同一技术 1/2"],
	"arts_done":["예술 학습·전수 2/2", "Learn & share art 2/2", "芸術学習・伝達 2/2", "艺术学习与传授 2/2"],
	"combat_start":["전투 체험 시작", "Start combat", "戦闘体験を開始", "开始战斗体验"],
	"combat_intro":["실전 해전 → 후속 해전", "Naval battle → rematch", "実戦海戦 → 次の海戦", "实战海战 → 后续海战"],
	"combat_win":["실전 해전 승리 0/2", "Win naval battle 0/2", "実戦海戦勝利 0/2", "实战海战胜利 0/2"],
	"combat_another":["새로운 실전 승리 1/2", "Win another battle 1/2", "別の実戦勝利 1/2", "再次实战胜利 1/2"],
	"combat_done":["실전 해전 승리 2/2", "Naval victories 2/2", "実戦海戦勝利 2/2", "实战海战胜利 2/2"]
}
const MARINE_TXT := {
	"title": ["해양 전문", "Marine study", "海洋専門", "海洋专业"],
	"back": ["진로", "Careers", "進路", "职业"],
	"scholar": ["해양 연구", "Marine research", "海洋研究", "海洋研究"],
	"fishing": ["어업 숙련", "Fishing mastery", "漁業熟練", "渔业熟练"],
	"basic": ["기초 · 어종 보고 %d/1", "Basic · species %d/1", "基礎・魚種報告 %d/1", "基础·鱼类报告 %d/1"],
	"specialist": ["전문 · 어종 보고 %d/3", "Specialist · species %d/3", "専門・魚種報告 %d/3", "专业·鱼类报告 %d/3"],
	"advanced": ["심화 · 공동 논문 %d/1", "Advanced · joint paper %d/1", "応用・共同論文 %d/1", "进阶·共同论文 %d/1"],
	"find": ["조업·관찰로 새 어종 찾기", "Find fish by catch or observation", "漁業・観察で新種を発見", "捕鱼或观察新鱼类"],
	"report": ["서재에서 발견 보고", "Report at the scholar", "書斎で発見を報告", "向学者报告发现"],
	"other_report": ["서재가 있는 항구: %s", "Scholar port: %s", "書斎のある港: %s", "学者港口: %s"],
	"prerequisite": ["선행 지식 필요", "Prerequisite knowledge needed", "前提知識が必要", "需要前置知识"],
	"prologue": ["서막 이후 학회", "Academy after prologue", "序章後に学会", "序章后开放学会"],
	"academy": ["동물학 공동 논문 발표", "Present a zoology paper", "動物学共同論文を発表", "发表动物学共同论文"],
	"wait": ["학회 발표 조건 확인", "Check academy requirements", "学会発表条件を確認", "查看学会发表条件"],
	"other_academy": ["동물학 학회 항구: %s", "Zoology academy: %s", "動物学の学会: %s", "动物学学会: %s"],
	"complete": ["공동 논문 실제 발표 완료", "Joint paper presented", "共同論文発表完了", "共同论文已发表"],
	"fish": ["조업·관찰", "Fish / observe", "漁業・観察", "捕鱼·观察"],
	"tree": ["발전 나무", "Growth tree", "発展の樹", "发展树"],
	"locked": ["입항 후 이동 가능", "Available at port", "入港後に移動可能", "入港后可前往"],
	"rank_progress": ["실제 어획 %d / %d", "Caught %d / %d", "実際の漁獲 %d / %d", "实际捕获 %d / %d"],
	"rank_max": ["실제 어획 %d", "Caught %d", "実際の漁獲 %d", "实际捕获 %d"],
	"no_port": ["미확인", "Not found", "未確認", "未确认"]
}
signal closed
signal codex_requested
var grid: GridContainer
var summary: Label
var xp_line: Label
var main_stack: VBoxContainer
var cards: Dictionary = {}
var _close: Button
var _codex: Button
var _title: Label
var research_start: Button
var trade_start: Button
var craft_start: Button
var explore_start: Button
var life_start: Button
var manage_start: Button
var arts_start: Button
var combat_start: Button
var marine_can_open: Callable
var marine_open: Callable
var marine_button: Button
var marine_page: HBoxContainer
var marine_stage_labels: Array[Label] = []
var marine_labels := {}
var marine_bar: ProgressBar
var marine_action: Button
var marine_fish: Button
var _marine_active := false
var _marine_route := ""
var trade_specialty_button: Button
var trade_specialty_page: VBoxContainer
var trade_specialty_labels: Array[Label] = []
var _trade_specialty_active := false
var _craft_specialty_active := false
var _expedition_specialty_active := false
var expedition_specialty_page: VBoxContainer
var expedition_specialty_labels: Array[Label] = []
var expedition_specialty_back: Button
const EXPEDITION_SPECIALTY_TEXT := {
	"title":["유적 탐사","Heritage mastery","遺跡探査","遗迹探察"],
	"one":["기초 · 새 유적 지식 %d/1","Basic · heritage discovery %d/1","基礎・新遺跡知識 %d/1","基础·新遗迹知识 %d/1"],
	"two":["전문 · 다른 항구 원정 %d/2","Specialist · distinct ports %d/2","専門・別港の遠征 %d/2","专业·不同港口远征 %d/2"],
	"three":["심화 · 학자 보고 %d/2","Advanced · scholar reports %d/2","応用・学者報告 %d/2","进阶·学者报告 %d/2"],
	"search":["모험 → 탐험: 유적·유물·건축 지식 찾기","Adventure → Explore: find heritage knowledge","冒険 → 探検：遺跡・遺物・建築の発見","冒险 → 探索：发现遗迹、遗物或建筑"],
	"other":["다른 항구의 새 유적을 탐험하세요.","Explore a new heritage site at another port.","別港の新遺跡を探検","探索另一港口的新遗迹"],
	"ready":["원정 후보","Expedition candidate","遠征候補","远征地点"],
	"report":["학자가 있는 항구 서재에서 두 발견을 보고하세요.","Report both discoveries to a port scholar.","学者の書斎で二つの発見を報告","向港口学者报告两项发现"],
	"blocked":["선행 지식·보급·모험 조건을 확인하세요.","Check prerequisites, supplies and adventure level.","前提知識・補給・冒険条件を確認","确认前置知识、补给和冒险条件"],
	"complete":["유적 탐사 전문 완료","Heritage mastery complete","遺跡探査の応用完了","遗迹探察进阶完成"]
}
var craft_specialty_page: VBoxContainer
var craft_specialty_labels: Array[Label] = []
var craft_specialty_back: Button
const CRAFT_SPECIALTY_TEXT := {
	"title":["공방 전문","Workshop mastery","工房専門","工坊专业"],
	"one":["기초 · 새 제작품 %d/1","Basic · new product %d/1","基礎・新製品 %d/1","基础·新产品 %d/1"],
	"two":["전문 · 다른 제작 분야 %d/2","Specialist · distinct fields %d/2","専門・異なる分野 %d/2","专业·不同领域 %d/2"],
	"three":["심화 · 별도 공방 제작 %d/1","Advanced · second workshop %d/1","応用・別工房で制作 %d/1","进阶·另一工坊制作 %d/1"],
	"produce":["생활 → 공방: 입문 상품과 다른 제작품 연구·생산","Life → Workshop: learn and make a different product","生活 → 工房：入門品と違う製品を研究・制作","生活 → 工坊：研究并制作不同产品"],
	"distinct":["다른 분야의 제작품을 실제 생산하세요.","Make a product from another craft field.","異なる分野の製品を制作","制作另一领域的产品。"],
	"network":["다른 허가 공방에서 제작하세요. 공방 %d/%d","Produce at another licensed workshop. Workshops %d/%d","別の許可工房で制作。工房 %d/%d","在另一许可工坊制作。工坊 %d/%d"],
	"slots":["공방 확장 숙련 %d/%d","Workshop expansion %d/%d","工房拡張熟練 %d/%d","工坊扩张熟练 %d/%d"],
	"complete":["공방 전문 제작 완료","Workshop mastery complete","工房専門制作完了","工坊专业制作完成"]
}
const TRADE_SPECIALTY_TEXT := {
	"title":["교역 전문","Trade mastery","交易専門","贸易专业"],
	"one":["기초 · 순이익 항로 %d/1","Basic · profitable route %d/1","基礎・黒字航路 %d/1","基础·盈利航线 %d/1"],
	"two":["전문 · 다른 항로 %d/2","Specialist · distinct routes %d/2","専門・別航路 %d/2","专业·不同航线 %d/2"],
	"ship":["심화 · 상위 선박 구매 %d/1","Advanced · improved ship %d/1","応用・上位船購入 %d/1","进阶·升级船舶 %d/1"],
	"profit":["순이익","Net profit","純利益","净利润"],
	"entry":["먼저 항해·교역 체험 완료","Complete the seafaring trial first","まず航海・交易体験を完了","先完成航海贸易体验"],
	"buy":["교역소: 미보유 상품 구매 → 다른 항구 항해 → 판매","Market: buy a fresh lot, sail to another port, sell","交易所：未所持品購入 → 別港へ航海 → 売却","交易所：购买未持有商品 → 航向另一港 → 出售"],
	"sail":["해도: 새 항로를 항해하세요","Chart: sail a distinct route","海図：新航路へ航海","海图：航行新航线"],
	"sell":["교역소: 관세 차감 후 이익을 내세요","Market: sell for profit after tariff","交易所：関税後に利益を出す","交易所：取得扣税后的利润"],
	"upgrade":["조선소: 적재량 또는 속도가 높은 선박 구매","Shipyard: buy a ship with more cargo or speed","造船所：積載量または速度の高い船を購入","造船厂：购买载货量或速度更高的船"],
	"complete":["항해·교역 심화 완료","Trade mastery complete","航海・交易の応用完了","航海贸易进阶完成"]
}

static func tr_(row: Array) -> String:
	var i := CareerInterest.LANGS.find(L.lang)
	return str(row[i if i >= 0 else 0])

static func button_text() -> String:
	return tr_(TXT.title)

func _label(text: String, px: int, color := UISkin.MENU_INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.025, 0.055, 0.09, 0.94)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var page := PanelContainer.new()
	page.anchor_left = 0.025
	page.anchor_right = 0.975
	page.anchor_top = 0.025
	page.anchor_bottom = 0.975
	page.add_theme_stylebox_override("panel", UISkin.menu_surface("navy", "normal", 13, 8))
	add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	main_stack = v
	page.add_child(v)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	v.add_child(header)
	_title = _label("", 26, UISkin.MENU_IVORY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if L.title_font: _title.add_theme_font_override("font", L.title_font)
	header.add_child(_title)
	var touch := UISkin.menu_touch_ratio() if UISkin.small() else 1.0
	_codex = UISkin.button("", "paper", Vector2(120, 44) * touch)
	_codex.icon = UISkin.icon("book")
	UISkin.menu_button_skin(_codex, "paper", 8, 4)
	_codex.pressed.connect(func(): codex_requested.emit())
	header.add_child(_codex)
	marine_button = UISkin.button("", "paper", Vector2(104, 44) * touch)
	marine_button.name = "MarineSpecialtyOpen"
	marine_button.icon = UISkin.icon("food")
	UISkin.menu_button_skin(marine_button, "paper", 7, 4)
	marine_button.pressed.connect(func():
		_marine_active = not _marine_active
		_trade_specialty_active = false
		_craft_specialty_active = false
		_expedition_specialty_active = false
		refresh())
	header.add_child(marine_button)
	trade_specialty_button = UISkin.button("", "paper", Vector2(98, 44) * touch)
	trade_specialty_button.name = "TradeSpecialtyOpen"
	trade_specialty_button.icon = UISkin.icon("ship")
	UISkin.menu_button_skin(trade_specialty_button, "paper", 7, 4)
	trade_specialty_button.pressed.connect(func():
		_trade_specialty_active = not _trade_specialty_active
		_marine_active = false
		_craft_specialty_active = false
		_expedition_specialty_active = false
		refresh())
	header.add_child(trade_specialty_button)
	_close = UISkin.button("", "gold", Vector2(82, 44) * touch)
	_close.icon = UISkin.icon("close")
	UISkin.menu_button_skin(_close, "gold", 8, 4)
	_close.pressed.connect(func(): closed.emit())
	header.add_child(_close)
	summary = _label("", 19, UISkin.MENU_IVORY)
	v.add_child(summary)
	xp_line = _label("", 16, Color(0.84, 0.78, 0.64))
	v.add_child(xp_line)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	v.add_child(grid)
	for id in CareerInterest.ORDER:
		_card(id)
	_build_marine_page(v)
	_build_trade_specialty_page(v)
	_build_craft_specialty_page(v)
	_build_expedition_specialty_page(v)
	resized.connect(_layout)
	L.changed.connect(refresh)
	GameState.changed.connect(refresh)
	_layout()
	refresh()

func _layout() -> void:
	if grid == null: return
	# Sea Ledger is landscape; a narrow portrait accessibility fallback keeps
	# card labels intact. No nested list scrolling in the normal landscape view.
	grid.columns = 4 if size.x >= size.y else 2
	var nar := UISkin.small()
	var touch := UISkin.menu_touch_ratio() if nar else 1.0
	main_stack.add_theme_constant_override("separation", 2 if nar else 5)
	grid.add_theme_constant_override("v_separation", 4 if nar else 7)
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if nar else Control.SIZE_EXPAND_FILL
	# Logical canvas may be twice the physical phone size. Keep text readable
	# in actual screen pixels rather than merely passing logical bounds.
	_title.add_theme_font_size_override("font_size", ceili(20 * touch) if nar else 28)
	summary.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 20)
	xp_line.add_theme_font_size_override("font_size", ceili(12 * touch) if nar else 17)
	_codex.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 19)
	_close.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 19)
	marine_button.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 19)
	trade_specialty_button.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 19)
	for l in trade_specialty_labels + craft_specialty_labels + expedition_specialty_labels:
		l.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 20)
	craft_specialty_back.custom_minimum_size.y = 44.0 * touch
	craft_specialty_back.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 18)
	expedition_specialty_back.custom_minimum_size.y = 44.0 * touch
	expedition_specialty_back.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 18)
	for b in [marine_action, marine_fish]:
		b.custom_minimum_size.y = 44.0 * touch
		b.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 18)
	for l in marine_labels.values():
		(l as Label).add_theme_font_size_override("font_size", ceili(14 * touch) if nar else 20)
	for l in marine_stage_labels:
		l.add_theme_font_size_override("font_size", ceili(15 * touch) if nar else 23)
	marine_bar.custom_minimum_size.y = 16.0 * touch
	for id in cards:
		var c: Dictionary = cards[id]
		(c.stack as VBoxContainer).add_theme_constant_override("separation", 0 if nar else 2)
		var compact_craft: bool = nar and id in ["engineering_crafting", "exploration"] and L.lang == "en"
		(c.name_label as Label).add_theme_font_size_override("font_size", ceili((14 if compact_craft else 16) * touch) if nar else 22)
		if id in ["engineering_crafting", "exploration"]:
			(c.name_label as Label).text = ("Engineering / craft" if id == "engineering_crafting" else "Adventure / explore") if compact_craft else CareerInterest.name(id)
		(c.activity as Label).add_theme_font_size_override("font_size", ceili(12 * touch) if nar else 18)
		(c.route as Label).add_theme_font_size_override("font_size", ceili(11 * touch) if nar else 16)
		(c.status as Label).add_theme_font_size_override("font_size", ceili(11 * touch) if nar else 16)
		(c.icon as TextureRect).custom_minimum_size = Vector2(30, 30) * touch if nar else Vector2(42, 42)
	for b in [research_start, trade_start, craft_start, explore_start, life_start, manage_start, arts_start, combat_start]:
		if is_instance_valid(b):
			b.custom_minimum_size.y = 44.0 * touch
			b.add_theme_font_size_override("font_size", ceili(13 * touch) if nar else 18)

func _card(id: String) -> void:
	var panel := PanelContainer.new()
	panel.name = "Career_" + id
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	v.add_child(h)
	var icon := TextureRect.new()
	icon.texture = UISkin.icon(str(ICONS[id]))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var name_label := _label("", 20)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_label)
	var activity := _label("", 16)
	v.add_child(activity)
	var route := _label("", 14, Color(0.39, 0.27, 0.12))
	v.add_child(route)
	var status := _label("", 14, Color(0.40, 0.36, 0.30))
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	v.add_child(status)
	if id == "exploration":
		explore_start = UISkin.button("", "gold", Vector2(0, 44))
		explore_start.name = "ExploreTrialStart"
		UISkin.menu_button_skin(explore_start, "gold", 8, 4)
		explore_start.icon = UISkin.icon("compass")
		explore_start.pressed.connect(func():
			if ExpeditionSpecialty.enabled():
				_expedition_specialty_active = true
				_marine_active = false
				_trade_specialty_active = false
				_craft_specialty_active = false
			else: GameState.start_exploration_trial()
			refresh())
		v.add_child(explore_start)
	if id == "research":
		research_start = UISkin.button("", "gold", Vector2(0, 44))
		research_start.name = "ResearchTrialStart"
		UISkin.menu_button_skin(research_start, "gold", 8, 4)
		research_start.icon = UISkin.icon("book")
		research_start.pressed.connect(func():
			GameState.start_research_trial()
			refresh())
		v.add_child(research_start)
	if id == "seafaring_trade":
		trade_start = UISkin.button("", "gold", Vector2(0, 44))
		trade_start.name = "TradeTrialStart"
		UISkin.menu_button_skin(trade_start, "gold", 8, 4)
		trade_start.icon = UISkin.icon("ship")
		trade_start.pressed.connect(func():
			GameState.start_trade_trial()
			refresh())
		v.add_child(trade_start)
	if id == "engineering_crafting":
		craft_start = UISkin.button("", "gold", Vector2(0, 44))
		craft_start.name = "CraftTrialStart"
		UISkin.menu_button_skin(craft_start, "gold", 8, 4)
		craft_start.icon = UISkin.icon("crate")
		craft_start.pressed.connect(func():
			if CraftSpecialty.enabled():
				_craft_specialty_active = true
				_expedition_specialty_active = false
				_marine_active = false
				_trade_specialty_active = false
			else:
				GameState.start_crafting_trial()
			refresh())
		v.add_child(craft_start)
	if id == "livelihood":
		life_start = UISkin.button("", "gold", Vector2(0, 44))
		life_start.name = "LifeTrialStart"
		UISkin.menu_button_skin(life_start, "gold", 8, 4)
		life_start.icon = UISkin.icon("food")
		life_start.pressed.connect(func():
			GameState.start_livelihood_trial()
			refresh())
		v.add_child(life_start)
	if id == "management":
		manage_start = UISkin.button("", "gold", Vector2(0, 44))
		manage_start.name = "ManagementTrialStart"
		UISkin.menu_button_skin(manage_start, "gold", 8, 4)
		manage_start.icon = UISkin.icon("crew")
		manage_start.pressed.connect(func():
			GameState.start_management_trial()
			refresh())
		v.add_child(manage_start)
	if id == "arts":
		arts_start = UISkin.button("", "gold", Vector2(0, 44))
		arts_start.name = "ArtsTrialStart"
		UISkin.menu_button_skin(arts_start, "gold", 8, 4)
		arts_start.icon = UISkin.icon("book")
		arts_start.pressed.connect(func():
			GameState.start_arts_trial()
			refresh())
		v.add_child(arts_start)
	if id == "combat":
		combat_start = UISkin.button("", "gold", Vector2(0, 44))
		combat_start.name = "CombatTrialStart"
		UISkin.menu_button_skin(combat_start, "gold", 8, 4)
		combat_start.icon = UISkin.icon("swords")
		combat_start.pressed.connect(func():
			GameState.start_combat_trial()
			refresh())
		v.add_child(combat_start)
	cards[id] = {"panel":panel, "stack":v, "icon":icon, "name_label":name_label, "activity":activity, "route":route, "status":status}

func refresh() -> void:
	if grid == null: return
	var path := GameState.career_path()
	_title.text = tr_(EXPEDITION_SPECIALTY_TEXT.title) if _expedition_specialty_active else (tr_(CRAFT_SPECIALTY_TEXT.title) if _craft_specialty_active else (tr_(TRADE_SPECIALTY_TEXT.title) if _trade_specialty_active else (tr_(MARINE_TXT.title) if _marine_active else button_text())))
	marine_button.text = tr_(MARINE_TXT.back if _marine_active else MARINE_TXT.title)
	trade_specialty_button.text = tr_(MARINE_TXT.back if _trade_specialty_active else TRADE_SPECIALTY_TEXT.title)
	grid.visible = not _marine_active and not _trade_specialty_active and not _craft_specialty_active and not _expedition_specialty_active
	summary.visible = grid.visible
	xp_line.visible = grid.visible
	trade_specialty_page.visible = _trade_specialty_active
	if _trade_specialty_active: _refresh_trade_specialty_page()
	craft_specialty_page.visible = _craft_specialty_active
	if _craft_specialty_active: _refresh_craft_specialty_page()
	expedition_specialty_page.visible = _expedition_specialty_active
	if _expedition_specialty_active: _refresh_expedition_specialty_page()
	marine_page.visible = _marine_active
	if _marine_active: _refresh_marine_page()
	_codex.text = L.t("CX_OPEN")
	_close.text = L.t("CLOSE")
	summary.text = "%s: %s   ·   %s: %s   ·   %s %d/8" % [tr_(TXT.interest), CareerInterest.name(path.interest), tr_(TXT.chosen), CareerInterest.name(path.chosen), tr_(TXT.progress), path.experienced.size()]
	var cr: Dictionary = GameState.careers
	xp_line.text = L.t("CAREER_LINE", {"t": int(cr.trade.level), "a": int(cr.adventure.level), "b": int(cr.battle.level), "pct": "%.1f" % (Careers.sell_bonus(int(cr.trade.level)) * 100.0)})
	for id in CareerInterest.ORDER:
		var c: Dictionary = cards[id]
		var featured: bool = path.interest == id or path.chosen == id
		(c.panel as PanelContainer).add_theme_stylebox_override("panel", UISkin.menu_surface("gold" if featured else "card", "normal", 8, 3 if UISkin.small() else 6))
		(c.name_label as Label).text = CareerInterest.name(id)
		(c.activity as Label).text = tr_(ACTIVITIES[id])
		(c.route as Label).text = tr_(MENU_PATHS[id])
		var recorded: bool = path.experienced.get(id) == true
		var status_text := tr_(TXT.trial) if recorded else tr_(TXT.not_implemented if id == "arts" else TXT.pending)
		if path.chosen == id: status_text = tr_(TXT.chosen) + " · " + status_text
		elif path.interest == id: status_text = tr_(TXT.interest) + " · " + status_text
		(c.status as Label).text = status_text
		(c.status as Label).add_theme_color_override("font_color", Color(0.16, 0.40, 0.23) if recorded else Color(0.36, 0.30, 0.21))
	_update_research_task()
	_update_trade_task()
	_update_craft_task()
	_update_explore_task()
	_update_life_task()
	_update_management_task()
	_update_arts_task()
	_update_combat_task()
	# Language changes can also change the compact English card title.
	_layout()

func _update_research_task() -> void:
	var task := GameState.research_trial_task()
	var c: Dictionary = cards["research"]
	var status: Label = c.status
	var route: Label = c.route
	status.tooltip_text = ""
	research_start.text = tr_(TXT.research_start)
	research_start.visible = task.phase == "idle"
	match str(task.phase):
		"idle":
			status.text = tr_(TXT.research_intro)
		"find":
			status.text = tr_(TXT.research_pending if str(task.get("pending", "")) != "" else TXT.research_search)
			var method := str(task.get("method", ""))
			if method == "fishery":
				route.text = tr_(TXT.research_fish) + " · " + GameState.port_name(str(task.port))
			elif method == "explore":
				var site: Dictionary = task.site
				route.text = tr_(TXT.research_explore) + " · " + GameState.port_name(str(task.port)) + " / " + GameState.Explore.site_label(site)
			else: route.text = tr_(TXT.research_any)
			if str(task.get("pending", "")) != "": status.tooltip_text = GameState.card_name(str(task.pending))
		"report":
			status.text = tr_(TXT.research_report) % GameState.card_name(str(task.card))
			route.text = tr_(TXT.research_library)
			if str(task.get("port", "")) != "": route.text += " · " + GameState.port_name(str(task.port))
		"complete":
			if str(task.get("card", "")) != "": status.text = tr_(TXT.research_done) % GameState.card_name(str(task.card))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_trade_task() -> void:
	var task := GameState.trade_trial_task()
	var c: Dictionary = cards["seafaring_trade"]
	var status: Label = c.status
	var route: Label = c.route
	status.tooltip_text = ""
	trade_start.text = tr_(TXT.trade_start)
	trade_start.visible = task.phase == "idle"
	match str(task.phase):
		"idle":
			status.text = tr_(TXT.trade_intro)
		"buy":
			route.text = tr_(TXT.trade_market) + " · " + GameState.port_name(str(task.port))
			status.text = tr_(TXT.trade_buy)
			status.tooltip_text = tr_(TXT.trade_lot_note)
		"sail":
			route.text = tr_(TXT.trade_route)
			status.text = tr_(TXT.trade_sail) % GameState.good_name(str(task.good))
			status.tooltip_text = tr_(TXT.trade_lot_note)
		"sell":
			route.text = tr_(TXT.trade_market) + " · " + GameState.port_name(str(task.port))
			status.text = tr_(TXT.trade_sell) % GameState.good_name(str(task.good))
		"complete":
			var result: Dictionary = task.result
			if not result.is_empty():
				status.text = tr_(TXT.trade_done) % GameState.good_name(str(result.good))
				route.text = GameState.port_name(str(result.buy_port)) + " → " + GameState.port_name(str(result.sell_port))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_craft_task() -> void:
	var task := GameState.crafting_trial_task()
	var c: Dictionary = cards["engineering_crafting"]
	var status: Label = c.status
	var route: Label = c.route
	status.tooltip_text = ""
	craft_start.text = tr_(CRAFT_SPECIALTY_TEXT.title if task.phase == "complete" else TXT.craft_start)
	craft_start.visible = task.phase in ["idle", "complete"]
	match str(task.phase):
		"idle":
			status.text = tr_(TXT.craft_intro)
		"license", "visit", "learn", "materials", "make":
			route.text = tr_(TXT.craft_workshop) + " · " + GameState.port_name(str(task.port))
			match str(task.phase):
				"license": status.text = tr_(TXT.craft_license)
				"visit": status.text = tr_(TXT.craft_visit)
				"learn": status.text = tr_(TXT.craft_learn)
				"materials": status.text = tr_(TXT.craft_materials) % GameState.good_name(str(task.good))
				"make": status.text = tr_(TXT.craft_make) % GameState.good_name(str(task.good))
		"complete":
			var result: Dictionary = task.result
			if not result.is_empty():
				status.text = tr_(TXT.craft_done) % [GameState.good_name(str(result.good)), int(result.quantity)]
				route.text = GameState.port_name(str(result.port))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_explore_task() -> void:
	var task := GameState.exploration_trial_task()
	var c: Dictionary = cards["exploration"]
	var status: Label = c.status
	var route: Label = c.route
	status.tooltip_text = ""
	explore_start.text = tr_(EXPEDITION_SPECIALTY_TEXT.title if task.phase == "complete" else TXT.explore_start)
	explore_start.visible = task.phase in ["idle","complete"]
	match str(task.phase):
		"idle": status.text = tr_(TXT.explore_intro)
		"explore", "followup":
			status.text = tr_(TXT.explore_next if task.phase == "followup" else TXT.explore_find)
			route.text = GameState.port_name(str(task.port)) + " · " + GameState.Explore.site_label(task.site)
		"prepare", "followup_prepare":
			status.text = tr_(TXT.explore_next_prepare if task.phase == "followup_prepare" else TXT.explore_prepare)
		"complete":
			var result: Dictionary = task.result
			if not result.is_empty():
				status.text = tr_(TXT.explore_chain_done if task.get("followup") == true else TXT.explore_done) % GameState.card_name(str(result.card))
				status.tooltip_text = status.text
				route.text = GameState.port_name(str(result.port))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_life_task() -> void:
	var task := GameState.livelihood_trial_task()
	var c: Dictionary = cards["livelihood"]
	var status: Label = c.status
	var route: Label = c.route
	life_start.text = tr_(TXT.life_start)
	life_start.visible = task.phase == "idle"
	status.tooltip_text = ""
	match str(task.phase):
		"idle": status.text = tr_(TXT.life_intro)
		"catch", "wait":
			status.text = tr_(TXT.life_catch if task.phase == "catch" else TXT.life_wait)
			route.text = GameState.port_name(str(task.port)) + " · " + L.t("LF_FISH")
		"cook", "cook_fish_needed":
			status.text = tr_(TXT.life_cook if task.phase == "cook" else TXT.life_need)
			route.text = L.t("RM_COOK") if task.phase == "cook" else L.t("LF_FISH")
		"complete":
			if not task.followup.is_empty(): status.text = tr_(TXT.life_done)
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_management_task() -> void:
	var task := GameState.management_trial_task()
	var c: Dictionary = cards["management"]
	var status: Label = c.status
	var route: Label = c.route
	manage_start.text = tr_(TXT.manage_start)
	manage_start.visible = task.phase == "idle"
	status.tooltip_text = ""
	match str(task.phase):
		"idle": status.text = tr_(TXT.manage_intro)
		"crew":
			status.text = tr_(TXT.manage_crew)
			route.text = L.t("RM_CREW")
		"invest":
			status.text = tr_(TXT.manage_invest) % int(task.need)
			route.text = GameState.port_name(str(task.port)) + " · " + L.t("TAB_PORT")
		"other_port": status.text = tr_(TXT.manage_other)
		"complete":
			if not task.followup.is_empty():
				status.text = tr_(TXT.manage_done)
				route.text = GameState.port_name(str(task.followup.port)) + " · " + L.t("HARBOR_LV_%d" % int(task.followup.to_level))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_arts_task() -> void:
	var task := GameState.arts_trial_task()
	var c: Dictionary = cards["arts"]
	var status: Label = c.status
	var route: Label = c.route
	arts_start.text = tr_(TXT.arts_start)
	arts_start.visible = task.phase == "idle"
	match str(task.phase):
		"idle": status.text = tr_(TXT.arts_intro)
		"wait": status.text = tr_(TXT.arts_wait)
		"learn": status.text = tr_(TXT.arts_learn)
		"transfer", "relearn":
			status.text = tr_(TXT.arts_share if task.phase == "transfer" else TXT.arts_relearn)
			route.text = GameState.Race.tech_name(str(task.tech))
		"complete":
			if not task.followup.is_empty():
				status.text = tr_(TXT.arts_done)
				route.text = GameState.Race.tech_name(str(task.followup.tech)) + " · " + GameState.nation_name(str(task.followup.nation))
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _update_combat_task() -> void:
	var task := GameState.combat_trial_task()
	var c: Dictionary = cards["combat"]
	var status: Label = c.status
	combat_start.text = tr_(TXT.combat_start)
	combat_start.visible = task.phase == "idle"
	match str(task.phase):
		"idle": status.text = tr_(TXT.combat_intro)
		"win": status.text = tr_(TXT.combat_win)
		"another": status.text = tr_(TXT.combat_another)
		"complete":
			if not task.followup.is_empty(): status.text = tr_(TXT.combat_done)
			status.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23))

func _marine_column() -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 10, 8))
	marine_page.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return v

func _marine_label(v: VBoxContainer, key: String, ink := UISkin.MENU_INK) -> Label:
	var l := _label("", 20, ink)
	v.add_child(l)
	marine_labels[key] = l
	return l

func _build_marine_page(parent: VBoxContainer) -> void:
	marine_page = HBoxContainer.new()
	marine_page.name = "MarineSpecialtyPage"
	marine_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marine_page.add_theme_constant_override("separation", 8)
	parent.add_child(marine_page)
	var scholar := _marine_column()
	_marine_label(scholar, "scholar")
	for i in 3:
		var l := _label("", 22)
		scholar.add_child(l)
		marine_stage_labels.append(l)
	var card_names := _marine_label(scholar, "cards")
	card_names.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var guide := _marine_label(scholar, "hint")
	guide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marine_action = UISkin.button("", "gold", Vector2(0, 44))
	marine_action.name = "MarineResearchAction"
	UISkin.menu_button_skin(marine_action, "gold", 8, 4)
	marine_action.pressed.connect(func():
		if marine_open.is_valid() and _marine_route != "": marine_open.call(_marine_route))
	scholar.add_child(marine_action)
	var fishing := _marine_column()
	_marine_label(fishing, "fishing")
	_marine_label(fishing, "rank")
	_marine_label(fishing, "count")
	marine_bar = ProgressBar.new()
	marine_bar.name = "MarineCatchProgress"
	marine_bar.show_percentage = false
	marine_bar.max_value = 150
	fishing.add_child(marine_bar)
	_marine_label(fishing, "thresholds")
	var today := _marine_label(fishing, "today")
	today.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_marine_label(fishing, "local")
	marine_fish = UISkin.button("", "gold", Vector2(0, 44))
	marine_fish.name = "MarineFishingAction"
	UISkin.menu_button_skin(marine_fish, "gold", 8, 4)
	marine_fish.pressed.connect(func():
		if marine_open.is_valid(): marine_open.call("fish"))
	fishing.add_child(marine_fish)
	marine_page.hide()

func _refresh_marine_page() -> void:
	var task := MarineSpecialty.task()
	var count: int = task.cards.size()
	var paper := not (task.paper as Dictionary).is_empty()
	marine_labels.scholar.text = tr_(MARINE_TXT.scholar)
	marine_stage_labels[0].text = tr_(MARINE_TXT.basic) % mini(1, count)
	marine_stage_labels[1].text = tr_(MARINE_TXT.specialist) % mini(MarineSpecialty.REQUIRED, count)
	marine_stage_labels[2].text = tr_(MARINE_TXT.advanced) % (1 if paper else 0)
	for i in 3:
		var done: bool = [count >= 1, count >= MarineSpecialty.REQUIRED, paper][i]
		marine_stage_labels[i].add_theme_color_override("font_color", Color(0.16, 0.40, 0.23) if done else Color(0.39, 0.27, 0.12))
	marine_labels.cards.text = "%d/%d" % [count, MarineSpecialty.Fish.FISH_CARD.size()] + (" · " + ", ".join((task.cards as Array).map(func(id): return GameState.card_name(str(id)))) if count > 0 else "")
	var hint := tr_(MARINE_TXT[task.hint])
	if task.hint in ["other_report", "other_academy"]: hint = hint % (GameState.port_name(str(task.port)) if str(task.port) != "" else tr_(MARINE_TXT.no_port))
	if paper:
		var pid := str(task.paper.port)
		var points: int = GameState.Academy.points(pid, "zoology")
		var lv: int = GameState.Academy.level(pid, "zoology")
		var next: int = int(GameState.Academy.STEPS[lv]) if lv < GameState.Academy.STEPS.size() else points
		hint += "\n" + GameState.port_name(pid) + " · " + GameState.Academy.disc_name("zoology") + " %d/%d" % [points, next]
		var tech := MarineSpecialty.paper_technology(task.paper)
		if not tech.is_empty(): hint += " · " + GameState.Race.tech_name(str(tech.id)) + " (" + L.t("GT_KNOWN" if tech.kind == "known" else "MARINE_TECH_SEED") + ")"
	_marine_route = str(task.action)
	var available: bool = _marine_route != "" and marine_can_open.is_valid() and bool(marine_can_open.call(_marine_route))
	marine_labels.hint.text = hint + ("\n" + tr_(MARINE_TXT.locked) if _marine_route != "" and not available else "")
	marine_action.visible = _marine_route != ""
	marine_action.disabled = not available
	marine_action.text = tr_(MARINE_TXT.fish) if _marine_route == "fish" else (L.t("KN_BTN") if _marine_route == "report" else (L.t("AC_HEAD") if _marine_route == "academy" else tr_(MARINE_TXT.tree)))
	var r: Dictionary = GameState.Life.rank("catch")
	marine_labels.fishing.text = tr_(MARINE_TXT.fishing)
	marine_labels.rank.text = L.t("LF_RANK_%d" % int(r.i))
	marine_labels.count.text = tr_(MARINE_TXT.rank_progress) % [int(r.n), int(r.next)] if int(r.next) > 0 else tr_(MARINE_TXT.rank_max) % int(r.n)
	var ranks: Array = GameState.Life.data().ranks
	marine_bar.max_value = int(ranks.back().need)
	marine_bar.value = mini(int(r.n), int(ranks.back().need))
	var milestones := PackedStringArray()
	for i in ranks.size(): milestones.append(L.t("LF_RANK_%d" % i) + " %d" % int(ranks[i].need))
	marine_labels.thresholds.text = "  /  ".join(milestones)
	marine_labels.today.text = L.t("LF_LEFT", {"n": GameState.Life.left_today("catch")})
	marine_labels.local.text = GameState.port_name(GameState.port_id)
	marine_fish.text = tr_(MARINE_TXT.fish)
	marine_fish.disabled = not marine_can_open.is_valid() or not bool(marine_can_open.call("fish"))
	if marine_fish.disabled: marine_labels.local.text += " · " + tr_(MARINE_TXT.locked)

func _build_trade_specialty_page(parent: VBoxContainer) -> void:
	trade_specialty_page = VBoxContainer.new()
	trade_specialty_page.name = "TradeSpecialtyPage"
	trade_specialty_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trade_specialty_page.add_theme_constant_override("separation", 4)
	parent.add_child(trade_specialty_page)
	for i in 4:
		var p := PanelContainer.new()
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 8, 4))
		trade_specialty_page.add_child(p)
		var l := _label("", 20)
		p.add_child(l)
		trade_specialty_labels.append(l)
	trade_specialty_page.hide()

func _refresh_trade_specialty_page() -> void:
	var s := TradeSpecialty.st()
	var count: int = s.routes.size()
	var upgraded := not (s.upgrade as Dictionary).is_empty()
	for i in 3:
		var l := trade_specialty_labels[i]
		var done := count >= i + 1 if i < 2 else upgraded
		l.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23) if done else Color(0.39, 0.27, 0.12))
		l.text = tr_(TRADE_SPECIALTY_TEXT.one) % mini(1,count) if i == 0 else (tr_(TRADE_SPECIALTY_TEXT.two) % count if i == 1 else tr_(TRADE_SPECIALTY_TEXT.ship) % (1 if upgraded else 0))
		if i < count and i < 2:
			var r: Dictionary = s.routes[i]
			l.text += "   ·   " + GameState.port_name(r.from) + " → " + GameState.port_name(r.to) + "   ·   " + GameState.good_name(r.good) + " ×%d  ·  %s +%d" % [r.quantity, tr_(TRADE_SPECIALTY_TEXT.profit), r.profit]
		if i == 2 and upgraded:
			l.text += "   ·   " + L.name_of("ship", s.upgrade.to, str(GameState.data.Ships.get(s.upgrade.to, {}).get("name",s.upgrade.to)))
	var hint := "entry"
	if TradeSpecialty.enabled():
		if upgraded: hint = "complete"
		elif count >= 2: hint = "upgrade"
		elif s.lot.is_empty(): hint = "buy"
		elif s.lot.to == GameState.port_id: hint = "sell"
		else: hint = "sail"
	trade_specialty_labels[3].text = tr_(TRADE_SPECIALTY_TEXT[hint])

func _build_craft_specialty_page(parent: VBoxContainer) -> void:
	craft_specialty_page = VBoxContainer.new()
	craft_specialty_page.name = "CraftSpecialtyPage"
	craft_specialty_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	craft_specialty_page.add_theme_constant_override("separation", 4)
	parent.add_child(craft_specialty_page)
	for i in 4:
		var p := PanelContainer.new()
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 8, 4))
		craft_specialty_page.add_child(p)
		var l := _label("", 20)
		p.add_child(l)
		craft_specialty_labels.append(l)
	craft_specialty_back = UISkin.button("", "paper", Vector2(0,44))
	craft_specialty_back.name = "CraftSpecialtyBack"
	UISkin.menu_button_skin(craft_specialty_back,"paper",8,4)
	craft_specialty_back.pressed.connect(func():
		_craft_specialty_active = false
		refresh())
	craft_specialty_page.add_child(craft_specialty_back)
	craft_specialty_page.hide()

func _refresh_craft_specialty_page() -> void:
	var s := CraftSpecialty.st()
	var count: int = s.products.size()
	var network := not (s.network as Dictionary).is_empty()
	for i in 3:
		var l := craft_specialty_labels[i]
		var done := count >= i + 1 if i < 2 else network
		l.add_theme_color_override("font_color", Color(0.16, 0.40, 0.23) if done else Color(0.39, 0.27, 0.12))
		l.text = tr_(CRAFT_SPECIALTY_TEXT.one) % mini(1,count) if i == 0 else (tr_(CRAFT_SPECIALTY_TEXT.two) % count if i == 1 else tr_(CRAFT_SPECIALTY_TEXT.three) % (1 if network else 0))
		var r: Dictionary = s.products[i] if i < 2 and i < count else (s.network if i == 2 and network else {})
		if not r.is_empty(): l.text += "   ·   " + GameState.good_name(r.good) + " ×%d" % r.quantity + "   ·   " + GameState.port_name(r.port)
	var shop := GameState.Life.shop()
	var slots := GameState.Life.shop_slots()
	var ports: int = (shop.get("ports",[]) as Array).size()
	var xp: int = int(shop.get("xp",0))
	var hint := tr_(CRAFT_SPECIALTY_TEXT.produce) if count == 0 else tr_(CRAFT_SPECIALTY_TEXT.distinct) if count == 1 else tr_(CRAFT_SPECIALTY_TEXT.network) % [ports,slots]
	if network: hint = tr_(CRAFT_SPECIALTY_TEXT.complete)
	elif count >= 2 and ports < 2 and slots <= ports:
		for need in [3,7,12,20]:
			if xp < need:
				hint += " · " + tr_(CRAFT_SPECIALTY_TEXT.slots) % [xp,need]
				break
	craft_specialty_labels[3].text = hint
	craft_specialty_back.text = tr_(MARINE_TXT.back)

func _build_expedition_specialty_page(parent: VBoxContainer) -> void:
	expedition_specialty_page = VBoxContainer.new()
	expedition_specialty_page.name = "ExpeditionSpecialtyPage"
	expedition_specialty_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	expedition_specialty_page.add_theme_constant_override("separation",4)
	parent.add_child(expedition_specialty_page)
	for i in 4:
		var p:=PanelContainer.new()
		p.size_flags_vertical=Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel",UISkin.menu_surface("card","normal",8,4))
		expedition_specialty_page.add_child(p)
		var l:=_label("",20)
		p.add_child(l)
		expedition_specialty_labels.append(l)
	expedition_specialty_back=UISkin.button("","paper",Vector2(0,44))
	expedition_specialty_back.name="ExpeditionSpecialtyBack"
	UISkin.menu_button_skin(expedition_specialty_back,"paper",8,4)
	expedition_specialty_back.pressed.connect(func():
		_expedition_specialty_active=false
		refresh())
	expedition_specialty_page.add_child(expedition_specialty_back)
	expedition_specialty_page.hide()

func _refresh_expedition_specialty_page() -> void:
	var rows:=ExpeditionSpecialty.finds()
	var count:=rows.size()
	var reports:=rows.filter(func(r):return not r.report.is_empty()).size()
	for i in 3:
		var l:=expedition_specialty_labels[i]
		var done:=count>=i+1 if i<2 else reports>=2
		l.add_theme_color_override("font_color",Color(0.16,0.40,0.23) if done else Color(0.39,0.27,0.12))
		l.text=tr_(EXPEDITION_SPECIALTY_TEXT.one)%mini(1,count) if i==0 else (tr_(EXPEDITION_SPECIALTY_TEXT.two)%count if i==1 else tr_(EXPEDITION_SPECIALTY_TEXT.three)%reports)
		if i<2 and i<count:
			var r: Dictionary=rows[i]
			l.text+="   ·   "+GameState.card_name(r.card)+"   ·   "+GameState.port_name(r.port)
		if i==2 and reports>0:
			l.text+="   ·   "+", ".join(rows.filter(func(r):return not r.report.is_empty()).map(func(r):return GameState.port_name(r.report.port)))
	var hint:=tr_(EXPEDITION_SPECIALTY_TEXT.search) if count==0 else tr_(EXPEDITION_SPECIALTY_TEXT.other)
	if count<2:
		var site:=ExpeditionSpecialty.next_site()
		if not site.is_empty():hint=tr_(EXPEDITION_SPECIALTY_TEXT.ready)+" · "+GameState.port_name(str(site.port))+" / "+GameState.Explore.site_label(site)
		else:hint+=" · "+tr_(EXPEDITION_SPECIALTY_TEXT.blocked)
	else:hint=tr_(EXPEDITION_SPECIALTY_TEXT.complete if reports>=2 else EXPEDITION_SPECIALTY_TEXT.report)
	expedition_specialty_labels[3].text=hint
	expedition_specialty_back.text=tr_(MARINE_TXT.back)
