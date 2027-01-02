# Screen-free AI deck catalogue: six planned faction concepts, three difficulty tiers.
# Difficulty changes only legal card composition/order and leader choice, never statistics or player-deck inspection.
extends RefCounted
const Cards=preload("res://scripts/cards.gd")
const DIFFICULTIES=["easy","normal","hard"]
const LABELS={"easy":"쉬움","normal":"보통","hard":"어려움"}
const CONCEPT_IDS=["wall","charge","holy","revive","summon","plague"]
const PRESETS={
	"wall":{"faction":0,"leader":"ironwall","label":"철벽 수비","description":"전열 방패·철벽진형 후 정예 유지",
		"easy":["shield","spear","archer","bless","sword","shield","priest","standard","spear","cleanse","royal","sword","paladin","fire","ironwall_formation"],
		"normal":["shield","spear","priest","ironwall_formation","sword","shield","archer","standard","bless","cleanse","royal","paladin","leon","ironwall_formation","fire"],
		"hard":["shield","royal","priest","ironwall_formation","bless","shield","paladin","standard","ironwall_formation","order","leon","cavalry","priest","bless","spear"]},
	"charge":{"faction":0,"leader":"marshal","label":"기병 돌격","description":"기병 돌격과 총공격, 상위 난이도 초반 집중",
		"easy":["sword","spear","archer","cavalry_charge","cavalry","shield","standard","cavalry","priest","order","shield","royal","leon","fire","cleanse"],
		"normal":["cavalry","spear","standard","cavalry_charge","order","cavalry","shield","archer","bless","fire","leon","royal","paladin","cavalry_charge","cleanse"],
		"hard":["cavalry","leon","standard","cavalry_charge","order","cavalry","royal","priest","cavalry_charge","order","paladin","shield","spear","fire","cleanse"]},
	"holy":{"faction":0,"leader":"high_priest","label":"신성 버티기","description":"사제·신성축복·정화 중심 유지",
		"easy":["shield","priest","spear","bless","cleanse","sword","priest","archer","shield","bless","royal","sword","paladin","fire","order"],
		"normal":["shield","priest","standard","bless","cleanse","shield","priest","archer","bless","cleanse","royal","paladin","leon","fire","ironwall_formation"],
		"hard":["royal","priest","standard","bless","cleanse","shield","priest","paladin","bless","ironwall_formation","leon","cavalry","shield","order","cleanse"]},
	"revive":{"faction":1,"leader":"immortal","label":"끝없는 부활","description":"영혼 수집과 막당 부활 한도 활용",
		"easy":["bones","bone_shield","zombie","bone_archer","mist","bones","ghoul","necromancer","soul","revive","knight","lich","bone_shield","revive","fire"],
		"normal":["bones","bone_shield","soul","necromancer","mist","bones","ghoul","necromancer","revive","revive","morden","knight","lich","bone_shield","fire"],
		"hard":["bones","bone_shield","soul","necromancer","revive","zombie","bone_archer","necromancer","revive","soul","morden","knight","lich","fire","skeleton_legion"]},
	"summon":{"faction":1,"leader":"arch_necro","label":"소환 물량","description":"영혼을 확보한 뒤 해골군단 소환",
		"easy":["bones","bone_shield","zombie","bone_archer","mist","bones","ghoul","necromancer","skeleton_legion","soul","bone_shield","bone_archer","lich","revive","fire"],
		"normal":["bones","bone_shield","skeleton_legion","soul","necromancer","bones","zombie","skeleton_legion","soul","necromancer","knight","morden","lich","fire","bone_prison"],
		"hard":["bones","bone_shield","soul","necromancer","skeleton_legion","bones","zombie","necromancer","soul","skeleton_legion","morden","knight","lich","revive","fire"]},
	"plague":{"faction":1,"leader":"plague","label":"역병 말려 죽이기","description":"좀비·부패안개·역병확산 연계",
		"easy":["zombie","bones","bone_shield","mist","bone_archer","zombie","ghoul","bone_archer","plague_spread","necromancer","lich","knight","bones","mist","fire"],
		"normal":["zombie","bone_shield","bone_archer","mist","plague_spread","zombie","lich","ghoul","mist","plague_spread","knight","morden","necromancer","soul","fire"],
		"hard":["zombie","lich","bone_shield","mist","plague_spread","zombie","necromancer","soul","mist","plague_spread","morden","knight","ghoul","bone_archer","skeleton_legion"]},
}

# List available concepts for a faction (0/1), or all six with faction=-1.
static func list_concepts(faction:int=-1)->Array:
	if faction not in [-1,Cards.HUMAN,Cards.UNDEAD]:return []
	var result:Array=[]
	for id in CONCEPT_IDS:
		var row:Dictionary=PRESETS[id]
		if faction==-1 or row.faction==faction:
			result.append({"id":id,"label":row.label,"description":row.description,"faction":row.faction,"leader":row.leader})
	return result

# Return an independent legal 15-card ordered deck, actual leader and act metrics; never modify saved player decks.
static func get_deck(concept:String,difficulty:String)->Dictionary:
	if not PRESETS.has(concept):return {"ok":false,"error":"unknown_concept"}
	if difficulty not in DIFFICULTIES:return {"ok":false,"error":"unknown_difficulty"}
	var preset:Dictionary=PRESETS[concept]
	var deck:Array=preset[difficulty].duplicate()
	var faction:int=preset.faction
	var leader:String=preset.leader
	var error:=Cards.validate(deck,faction)
	if error!="":return {"ok":false,"error":"preset_invalid","detail":error}
	if not Cards.validate_leader(leader,faction):return {"ok":false,"error":"preset_invalid_leader"}
	var total:=0;var acts:Array=[]
	for act in range(3):
		var cost:=0;var unit_cards:=0;var soldiers:=0;var roles:Dictionary={};var specials:Array=[]
		for id in deck.slice(act*5,act*5+5):
			var row:Array=Cards.CARDS[id]
			cost+=int(row[2])
			if int(row[4])>0:
				unit_cards+=1;soldiers+=int(row[4])
				roles[row[3]]=int(roles.get(row[3],0))+1
			else:specials.append(id)
		total+=cost
		acts.append({"act":act+1,"cost":cost,"unit_cards":unit_cards,"soldiers":soldiers,"roles":roles,"specials":specials})
	return {"ok":true,"concept":concept,"label":preset.label,"description":preset.description,"difficulty":difficulty,"difficulty_label":LABELS[difficulty],"faction":faction,"leader":leader,"deck":deck,"total_cost":total,"acts":acts}

# Pick one of the faction's three concept decks using only an explicit supplied seed.
# This function never accepts or examines a player's deck or inventory.
static func pick(faction:int,difficulty:String,seed:int)->Dictionary:
	if faction not in [Cards.HUMAN,Cards.UNDEAD]:return {"ok":false,"error":"unknown_faction"}
	if difficulty not in DIFFICULTIES:return {"ok":false,"error":"unknown_difficulty"}
	var concepts:=list_concepts(faction)
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	return get_deck(concepts[rng.randi_range(0,concepts.size()-1)].id,difficulty)

