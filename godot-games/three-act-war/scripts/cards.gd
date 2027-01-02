# cards.gd — 카드 정의 및 15장 덱 편성 규칙
extends RefCounted

const HUMAN := 0
const UNDEAD := 1
const NEUTRAL := -1
const LIMIT := 90

# [종족, 이름, 비용, 병과, 인원, 체력, 공격, 사거리, 공격 간격]
const CARDS := {
	"shield": [0,"방패병",4,"tank",3,150.0,10.0,1.2,1.3],
	"spear": [0,"창병",3,"spear",3,100.0,15.0,1.5,1.0],
	"archer": [0,"궁수",4,"ranged",3,65.0,16.0,7.0,1.4],
	"sword": [0,"검병",3,"melee",3,95.0,15.0,1.1,1.0],
	"priest": [0,"전투사제",5,"heal",1,80.0,18.0,6.0,1.6],
	"standard": [0,"전투기수",5,"command",1,110.0,12.0,1.2,1.1],
	"cavalry": [0,"경기병",6,"charge",2,125.0,24.0,1.5,1.4],
	"royal": [0,"왕실근위대",7,"tank",2,205.0,17.0,1.1,1.1],
	"paladin": [0,"성기사",8,"melee",1,230.0,35.0,1.3,1.0],
	"leon": [0,"황금기사 레온",10,"charge",1,300.0,45.0,1.6,1.2],
	"bless": [0,"신성축복",5,"shield",0,0.0,38.0,0.0,0.0],
	"order": [0,"총공격",6,"boost",0,0.0,1.2,0.0,0.0],
	"fire": [-1,"화염구",5,"blast",0,0.0,52.0,0.0,0.0],
	"cleanse": [-1,"정화",4,"cleanse",0,0.0,0.0,0.0,0.0],
	"bones": [1,"해골검병",3,"melee",3,101.4,16.0,1.1,1.0],
	"bone_shield": [1,"해골방패병",3,"tank",3,169.0,11.4,1.2,1.3],
	"zombie": [1,"좀비",4,"plague",3,132.6,12.5,1.1,1.2],
	"bone_archer": [1,"해골궁수",4,"ranged",3,80.6,18.2,7.0,1.4],
	"ghoul": [1,"구울",4,"melee",3,117.0,18.2,1.1,1.0],
	"soul": [1,"영혼수집가",5,"soul",1,123.5,13.7,4.0,1.4],
	"necromancer": [1,"강령술사",6,"raise",1,110.5,12.5,6.0,2.0],
	"knight": [1,"죽음의 기사",8,"charge",2,221.0,34.2,1.6,1.3],
	"lich": [1,"리치",9,"plague",1,221.0,34.2,6.0,1.7],
	"morden": [1,"해골왕 모르덴",10,"command",1,364.0,45.6,1.4,1.1],
	"revive": [1,"집단부활",6,"revive",0,0.0,3.0,0.0,0.0],
	"mist": [1,"부패의 안개",5,"poison",0,0.0,30.0,0.0,0.0],
	# V2 §9 first 14 specials = original 6 above + exact new 8 below.
	"ironwall_formation": [0,"철벽진형",5,"tactic_ironwall",0,0.0,0.0,0.0,0.0],
	"cavalry_charge": [0,"기병돌격",6,"tactic_recharge",0,0.0,0.0,0.0,0.0],
	"arrow_rain": [0,"화살비",5,"tactic_arrow_rain",0,0.0,38.0,0.0,0.0],
	"bone_prison": [1,"뼈의 감옥",5,"tactic_bone_prison",0,0.0,0.0,0.0,0.0],
	"plague_spread": [1,"역병확산",5,"tactic_plague_spread",0,0.0,0.0,0.0,0.0],
	"skeleton_legion": [1,"해골군단",6,"tactic_skeleton_legion",0,0.0,0.0,0.0,0.0],
	"earthquake": [-1,"지진",5,"tactic_earthquake",0,0.0,0.0,0.0,0.0],
	"silence": [-1,"침묵",4,"tactic_silence",0,0.0,0.0,0.0,0.0],
}

# Fixed rarity per card ID, official GAME_DESIGN L18. Costs can change later without changing copy limit.
const RARITY := {
	"shield":"common","spear":"common","archer":"common","sword":"common","cleanse":"common","bones":"common","bone_shield":"common","zombie":"common","bone_archer":"common","ghoul":"common","silence":"common",
	"priest":"rare","standard":"rare","cavalry":"rare","bless":"rare","order":"rare","fire":"rare","soul":"rare","necromancer":"rare","revive":"rare","mist":"rare","ironwall_formation":"rare","cavalry_charge":"rare","arrow_rain":"rare","bone_prison":"rare","plague_spread":"rare","skeleton_legion":"rare","earthquake":"rare",
	"royal":"hero","paladin":"hero","knight":"hero","lich":"hero",
	"leon":"legendary","morden":"legendary",
}
const RARITY_COPY_LIMIT := {"common":2,"rare":2,"hero":1,"legendary":1}
static func duplicate_limit(id:String)->int:
	return int(RARITY_COPY_LIMIT.get(RARITY.get(id,""),0))

# Proposed leader selection is outside the 15-card deck.
const LEADERS := {
	"marshal": [0,"대원수","결속 공격","총공격 신호"],
	"ironwall": [0,"철벽기사","전열 방어","위기 보호막"],
	"high_priest": [0,"대사제","주기 치유","응급 정화"],
	"immortal": [1,"불멸왕","부활 체력","집단 부활"],
	"arch_necro": [1,"대강령술사","영혼 수집 거리","해골 증원"],
	"plague": [1,"역병 군주","역병 지속","역병 전염"],
}
static func validate_leader(id: String, faction: int) -> bool:
	return LEADERS.has(id) and int(LEADERS[id][0])==faction

const HUMAN_DECK := ["shield","spear","archer","bless","sword", "shield","priest","standard","cavalry","cleanse", "royal","paladin","leon","fire","order"]
const UNDEAD_DECK := ["bones","bone_shield","zombie","bone_archer","mist", "bones","ghoul","soul","necromancer","revive", "knight","lich","morden","revive","fire"]

static func validate(deck: Array, faction: int) -> String:
	if faction not in [HUMAN, UNDEAD] or deck.size() != 15:
		return "종족 또는 카드 수 오류"
	var total := 0
	var neutral := 0
	var counts := {}
	var units := 0
	for i in range(15):
		var id = deck[i]
		if not id is String or not CARDS.has(id): return "미등록 카드"
		var c: Array = CARDS[id]
		if int(c[0]) != faction and int(c[0]) != NEUTRAL: return "종족 혼합 금지"
		if int(c[0]) == NEUTRAL: neutral += 1
		total += int(c[2])
		counts[id] = int(counts.get(id, 0)) + 1
		if counts[id] > duplicate_limit(id): return "중복 제한"
		if int(c[4]) > 0: units += 1
		if i % 5 == 4:
			if units < 2: return "막당 유닛 최소 2장"
			units = 0
	if total > LIMIT or neutral > 5: return "편성 비용 또는 중립 제한 초과"
	return ""
