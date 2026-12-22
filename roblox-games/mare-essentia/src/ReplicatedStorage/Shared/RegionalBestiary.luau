--!nonstrict
-- [지역 맹수·신화 도감 2026-12-23 오너 "몬스터 맹수+지역신화 기반 더 필요"]
-- 탐험지 문화권(FieldScene REGION_LOOK 키)마다 실제 맹수와 그 지역 전승 괴물을 정리한다.
-- asset: 이미 등록된 원본("Monsters/키")이 있으면 두목 외형으로 쓴다(FieldMonsterVisual 이 뼈대를 검증하고, 실패하면 기존 R15 그대로).
-- prompt: 아직 원본이 없는 것은 로블록스 AI(Studio generate_mesh) 제작 대기 목록이다. 만들어 등록되면 asset 을 채운다.
-- 전투값·보상·위험도는 바꾸지 않는다. 외형과 이름 선택만 정한다.
local B = {}

-- kind: beast(실제 맹수) / myth(지역 전승). habitat: 나오는 지형. night: 밤에만. minDanger: 이 위험도 이상 의뢰에서만.
B.entries = {
	-- 유럽
	{ id = "wolf_pack_alpha", name = "늑대 무리 우두머리", kind = "beast", regions = { "france", "hanse", "nordic", "stone", "britain" }, habitat = { "forest", "plains", "highland" }, minDanger = 2, form = "QUADRUPED", height = 2.6, prompt = "a large grey European wolf pack leader, snarling, realistic proportions, game creature" },
	{ id = "gevaudan_beast", name = "제보당의 짐승", kind = "myth", regions = { "france" }, habitat = { "forest", "highland" }, minDanger = 4, form = "QUADRUPED", height = 3.4, prompt = "the Beast of Gevaudan, a huge wolf-like beast with reddish fur and a dark stripe along its back, 18th century French legend, game creature" },
	{ id = "black_shuck", name = "검은 개 섁", kind = "myth", regions = { "britain" }, habitat = { "coast", "plains", "moor" }, night = true, minDanger = 3, form = "QUADRUPED", height = 2.8, prompt = "Black Shuck, a giant shaggy black ghost dog with glowing red eyes, English folklore, game creature" },
	{ id = "kelpie", name = "켈피", kind = "myth", regions = { "britain" }, habitat = { "coast", "swamp", "moor" }, minDanger = 3, form = "QUADRUPED", height = 3.0, prompt = "a kelpie, a dark water horse with a dripping seaweed mane, Scottish folklore, game creature" },
	{ id = "troll", name = "숲 트롤", kind = "myth", regions = { "nordic", "hanse" }, habitat = { "forest", "highland", "glacier" }, minDanger = 4, form = "GIANT", height = 7.0, asset = "Monsters/giant_chief", prompt = "a Scandinavian forest troll with mossy grey skin, long nose and birch branch club, game creature" },
	{ id = "draugr", name = "드라우그", kind = "myth", regions = { "nordic" }, habitat = { "ruins", "glacier", "coast" }, night = true, minDanger = 3, form = "GIANT", height = 3.4, asset = "Monsters/skeleton-warrior", prompt = "a draugr, an undead Viking warrior with rusted helmet and frost-covered armor, Norse legend, game creature" },
	{ id = "frost_wolf", name = "서리 늑대", kind = "beast", regions = { "nordic" }, habitat = { "glacier", "highland" }, minDanger = 4, form = "QUADRUPED", height = 4.9, asset = "Monsters/boss_g27" },
	{ id = "minotaur", name = "미노타우로스", kind = "myth", regions = { "med", "italy" }, habitat = { "ruins" }, minDanger = 4, form = "GIANT", height = 6.5, prompt = "a minotaur, a bull-headed giant warrior with a bronze double axe, Cretan legend, game creature" },
	{ id = "wild_boar", name = "거대 멧돼지", kind = "beast", regions = { "iberia", "italy", "france", "med" }, habitat = { "forest", "plains" }, minDanger = 2, form = "QUADRUPED", height = 1.9, prompt = "a huge wild boar with long tusks and bristly dark fur, European forest, game creature" },
	{ id = "siren", name = "세이렌", kind = "myth", regions = { "med", "italy", "iberia" }, habitat = { "coast" }, minDanger = 3, form = "GIANT", height = 3.2, asset = "Monsters/siren" },
	-- 중동·아프리카
	{ id = "ghoul", name = "구울", kind = "myth", regions = { "desert", "ottoman" }, habitat = { "desert", "ruins" }, night = true, minDanger = 3, form = "GIANT", height = 3.3, asset = "Monsters/demon", prompt = "a desert ghoul from Arabian folklore, gaunt grey skin, long claws, tattered robes, game creature" },
	{ id = "djinn", name = "진(정령)", kind = "myth", regions = { "desert", "ottoman", "swahili" }, habitat = { "desert", "ruins" }, minDanger = 4, form = "GIANT", height = 6.0, prompt = "a smokeless-fire djinn rising from swirling smoke, golden armbands, Arabian legend, game creature" },
	{ id = "sphinx_guardian", name = "스핑크스 수호자", kind = "myth", regions = { "desert" }, habitat = { "ruins", "desert" }, minDanger = 5, form = "QUADRUPED", height = 6.5, asset = "Monsters/ruin_guardian", prompt = "a living stone sphinx guardian with a lion body and pharaoh head, sandstone, Egyptian legend, game creature" },
	{ id = "lion_pride", name = "사자 우두머리", kind = "beast", regions = { "swahili", "wafrica", "desert" }, habitat = { "plains", "desert" }, minDanger = 3, form = "QUADRUPED", height = 2.4, prompt = "a male African lion with a dark mane, prowling, realistic proportions, game creature" },
	{ id = "hippo_bull", name = "성난 하마", kind = "beast", regions = { "swahili", "wafrica" }, habitat = { "swamp", "coast" }, minDanger = 3, form = "QUADRUPED", height = 2.2, prompt = "an aggressive bull hippopotamus with open jaws, river mud, game creature" },
	{ id = "mangrove_croc", name = "맹그로브 악어", kind = "beast", regions = { "swahili", "seasia", "malabar" }, habitat = { "swamp" }, minDanger = 4, form = "QUADRUPED", height = 3.0, asset = "Monsters/boss_g42" },
	{ id = "anansi", name = "거미 정령 아난시", kind = "myth", regions = { "wafrica" }, habitat = { "forest", "jungle" }, minDanger = 4, form = "QUADRUPED", height = 3.0, prompt = "Anansi, a giant clever spider spirit with patterned kente-colored markings, West African folklore, game creature" },
	{ id = "ninki_nanka", name = "닌키 난카", kind = "myth", regions = { "wafrica" }, habitat = { "swamp" }, minDanger = 5, form = "QUADRUPED", height = 4.5, prompt = "Ninki Nanka, a swamp dragon with a horse-like head, crocodile body and crest of horns, West African legend, game creature" },
	-- 인도·동남아
	{ id = "bengal_tiger", name = "벵골 호랑이", kind = "beast", regions = { "malabar", "seasia" }, habitat = { "jungle", "forest" }, minDanger = 3, form = "QUADRUPED", height = 2.2, prompt = "a Bengal tiger stalking through tall grass, realistic proportions, game creature" },
	{ id = "king_cobra", name = "킹코브라", kind = "beast", regions = { "malabar", "seasia" }, habitat = { "jungle", "ruins" }, minDanger = 2, form = "QUADRUPED", height = 1.6, prompt = "a giant king cobra raised with hood spread, olive and black scales, game creature" },
	{ id = "naga", name = "나가", kind = "myth", regions = { "malabar", "seasia" }, habitat = { "ruins", "swamp" }, minDanger = 4, form = "GIANT", height = 5.0, prompt = "a naga, half human half great serpent, multi-hooded cobra crown, Indian and Khmer temple legend, game creature" },
	{ id = "rakshasa", name = "락샤사", kind = "myth", regions = { "malabar" }, habitat = { "ruins", "jungle" }, night = true, minDanger = 5, form = "GIANT", height = 5.5, asset = "Monsters/demon", prompt = "a rakshasa demon with tiger face, fangs and ornate armor, Indian epic legend, game creature" },
	{ id = "komodo", name = "코모도 왕도마뱀", kind = "beast", regions = { "seasia", "pacific" }, habitat = { "jungle", "coast" }, minDanger = 3, form = "QUADRUPED", height = 1.4, prompt = "a Komodo dragon with forked tongue and heavy scaly body, game creature" },
	-- 동아시아
	{ id = "korean_tiger", name = "백두산 호랑이", kind = "beast", regions = { "korea", "china" }, habitat = { "forest", "highland" }, minDanger = 3, form = "QUADRUPED", height = 2.4, prompt = "an Amur (Korean) tiger in snowy pine forest, thick orange and black fur, game creature" },
	{ id = "gumiho", name = "구미호", kind = "myth", regions = { "korea" }, habitat = { "forest", "plains", "highland" }, night = true, minDanger = 4, form = "QUADRUPED", height = 3.6, asset = "Monsters/boss_g47" },
	{ id = "bulgasari", name = "불가사리", kind = "myth", regions = { "korea" }, habitat = { "mine", "ruins" }, minDanger = 5, form = "QUADRUPED", height = 4.5, prompt = "Bulgasari, an iron-eating beast with bear body, elephant trunk and needle-like iron fur, Korean legend, game creature" },
	{ id = "oni", name = "오니", kind = "myth", regions = { "japan" }, habitat = { "highland", "forest", "ruins" }, minDanger = 4, form = "GIANT", height = 5.5, asset = "Monsters/demon", prompt = "a red oni ogre with horns, tiger-skin loincloth and iron kanabo club, Japanese legend, game creature" },
	{ id = "kappa", name = "갓파", kind = "myth", regions = { "japan" }, habitat = { "swamp", "coast" }, minDanger = 2, form = "GIANT", height = 1.6, asset = "Monsters/official_fish_person_fish_person_252444db", prompt = "a kappa river imp with turtle shell, beak and water-filled dish on its head, Japanese folklore, game creature" },
	{ id = "tengu", name = "덴구", kind = "myth", regions = { "japan" }, habitat = { "highland", "forest" }, minDanger = 4, form = "GIANT", height = 2.6, prompt = "a tengu mountain goblin with red long-nosed face, crow wings and yamabushi robes, Japanese legend, game creature" },
	{ id = "jiangshi", name = "강시", kind = "myth", regions = { "china" }, habitat = { "ruins", "plains" }, night = true, minDanger = 3, form = "GIANT", height = 2.0, asset = "Monsters/ghost", prompt = "a jiangshi hopping vampire in Qing official robes with a paper talisman on its forehead, Chinese folklore, game creature" },
	-- 아메리카·태평양
	{ id = "jaguar", name = "재규어", kind = "beast", regions = { "tropic", "creole", "colonial" }, habitat = { "jungle", "forest" }, minDanger = 3, form = "QUADRUPED", height = 1.9, prompt = "a jaguar with rosette spots crouched on a jungle branch, game creature" },
	{ id = "jungle_king", name = "정글 짐승 왕", kind = "beast", regions = { "tropic", "creole", "seasia" }, habitat = { "jungle" }, minDanger = 4, form = "QUADRUPED", height = 5.3, asset = "Monsters/jungle_beast" },
	{ id = "grizzly", name = "회색곰", kind = "beast", regions = { "colonial" }, habitat = { "forest", "highland" }, minDanger = 3, form = "QUADRUPED", height = 2.8, prompt = "a grizzly bear standing on hind legs, roaring, North American forest, game creature" },
	{ id = "wendigo", name = "웬디고", kind = "myth", regions = { "colonial" }, habitat = { "forest", "glacier" }, night = true, minDanger = 5, form = "GIANT", height = 6.0, prompt = "a wendigo, a towering gaunt frost spirit with antlers, Algonquian legend, game creature" },
	{ id = "snow_bear", name = "설원 곰", kind = "beast", regions = { "colonial", "nordic" }, habitat = { "glacier" }, minDanger = 4, form = "QUADRUPED", height = 5.5, asset = "Monsters/boss_g32" },
	{ id = "curupira", name = "쿠루피라", kind = "myth", regions = { "tropic", "creole" }, habitat = { "jungle" }, minDanger = 4, form = "GIANT", height = 2.2, prompt = "Curupira, a forest guardian with flaming red hair and backward-facing feet, Brazilian folklore, game creature" },
	{ id = "volcano_colossus", name = "화산재 거상", kind = "myth", regions = { "pacific", "italy" }, habitat = { "volcanic", "ruins" }, minDanger = 5, form = "GIANT", height = 8.5, asset = "Monsters/boss_g16" },
	{ id = "taniwha", name = "타니화", kind = "myth", regions = { "pacific" }, habitat = { "coast", "swamp" }, minDanger = 5, form = "QUADRUPED", height = 5.0, prompt = "a taniwha, a great reptilian water guardian with carved Maori spiral patterns, game creature" },
	-- 공통
	{ id = "goblin_band", name = "고블린 약탈자", kind = "myth", regions = { "britain", "france", "hanse", "stone" }, habitat = { "forest", "mine", "ruins" }, minDanger = 2, form = "GIANT", height = 1.6, asset = "Monsters/official_goblin_goblincharacter_4bb1ffc2" },
	{ id = "skeleton_mage", name = "해골 마법사", kind = "myth", regions = { "med", "desert", "ottoman", "italy" }, habitat = { "ruins" }, night = true, minDanger = 3, form = "GIANT", height = 3.3, asset = "Monsters/skeleton-mage" },
}

-- 바다 전승(항해 조우용 후보). 아직 해상 전투 외형에는 연결하지 않고 제작 대기 목록으로 둔다.
B.sea = {
	{ id = "kraken", name = "크라켄", seas = { "north_atlantic", "north_sea" }, depth = "deep", minDanger = 5, asset = "Animals/zoo_squid_giant", prompt = "the Kraken, a colossal sea monster with huge tentacles rising from dark waves, Norse sea legend, game creature" },
	{ id = "sea_serpent", name = "바다뱀", seas = { "cape", "indian_ocean", "north_atlantic" }, weather = "storm", minDanger = 4, prompt = "a giant sea serpent with a long coiled body, fin crest and barnacles, old sailors' legend, game creature" },
	{ id = "umibozu", name = "우미보즈", seas = { "east_china_sea", "japan" }, night = true, minDanger = 4, asset = "Monsters/umibozu_apparition" },
	{ id = "ghost_ship", name = "유령선", seas = { "any" }, night = true, weather = "fog", minDanger = 4, prompt = "a ghostly 17th century galleon with torn glowing sails and green mist, Flying Dutchman legend, game ship" },
	{ id = "charybdis", name = "카리브디스 소용돌이", seas = { "mediterranean" }, minDanger = 5, prompt = "Charybdis, a monstrous whirlpool with a gaping toothed maw at its center, Greek legend, game sea hazard" },
	{ id = "imugi", name = "이무기", seas = { "korea", "yellow_sea" }, weather = "storm", minDanger = 5, prompt = "an imugi, a giant serpent-dragon not yet ascended, rising from stormy sea, Korean legend, game creature" },
}

local function has(list, v)
	if not list or not v then return false end
	for _, x in list do if x == v then return true end end
	return false
end

-- 지역·지형·위험도·밤 여부에 맞는 후보. 원본(asset)이 등록된 것만 돌려준다.
function B.candidates(region, terrain, danger, isNight, assetIds)
	local out = {}
	for _, e in B.entries do
		if e.asset and assetIds and assetIds[e.asset] and has(e.regions, region)
			and (has(e.habitat, terrain) or terrain == nil)
			and (danger or 0) >= (e.minDanger or 0) and (not e.night or isNight) then
			table.insert(out, e)
		end
	end
	return out
end

-- 같은 장소·위험도에서는 같은 결과(시드 고정). 맹수와 신화를 번갈아 고를 수 있게 순서를 섞는다.
-- [퀘스트 연관] 의뢰 카드(id·제목·분야)와 이어지는 후보를 먼저 고른다.
-- 카드 id/제목에 도감 id·이름이 들어 있으면 그것, 분야가 신화·전승이면 myth, 생물·박물이면 beast 를 우선한다.
local function namedTarget(record)
	if type(record) ~= "table" then return nil end
	local id = string.lower(tostring(record.questId or record.id or ""))
	local title = tostring(record.title or record.name or "")
	local found
	for _, e in B.entries do
		if string.find(id, e.id, 1, true) or (title ~= "" and string.find(title, e.name, 1, true)) then
			if found and found ~= e then return false end
			found=e
		end
	end
	return found
end

-- A named server-selected story wins over a card's category. Ineligible or
-- unregistered exact monsters never fall through to an unrelated creature.
function B.namedTarget(card, story)
	local exact=namedTarget(story)
	if exact ~= nil then return exact end
	return namedTarget(card)
end

local function questFit(list, card, story)
	local exact=B.namedTarget(card,story)
	if exact ~= nil then
		if exact and table.find(list,exact) then return {exact} end
		return {}
	end
	if not card then return list end
	local field = string.lower(tostring(card.field or ""))
	local want = if string.find(field, "myth", 1, true) or string.find(field, "mystery", 1, true) or string.find(field, "relig", 1, true) then "myth"
		elseif string.find(field, "zoo", 1, true) or string.find(field, "bio", 1, true) or string.find(field, "natur", 1, true) then "beast" else nil
	if not want then return list end
	local out = {}
	for _, e in list do if e.kind == want then table.insert(out, e) end end
	return if #out > 0 then out else list
end

function B.pick(region, terrain, danger, isNight, assetIds, seed, card, story)
	local list = questFit(B.candidates(region, terrain, danger, isNight, assetIds), card, story)
	if #list == 0 then return nil end
	return list[(math.floor(seed or 0) % #list) + 1]
end

-- 로블록스 AI 제작 대기 목록(원본 없는 것): Studio mcp_tool 생성 스크립트가 쓴다.
function B.pendingPrompts()
	local out = {}
	for _, e in B.entries do if not e.asset and e.prompt then table.insert(out, { id = e.id, name = e.name, prompt = e.prompt }) end end
	for _, e in B.sea do if not e.asset and e.prompt then table.insert(out, { id = e.id, name = e.name, prompt = e.prompt }) end end
	return out
end

return B
