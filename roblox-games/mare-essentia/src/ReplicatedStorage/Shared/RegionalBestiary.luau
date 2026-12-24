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
	{ id = "black_shuck", name = "검은 개 섁", kind = "myth", regions = { "britain" }, habitat = { "coast", "plains", "moor" }, night = true, minDanger = 3, form = "QUADRUPED", height = 2.8, prompt = "Black Shuck, a giant shaggy black ghost dog with glowing red eyes, English folklore, game creature", cards = { "mys_green_children", "myth_lyonesse" } },
	{ id = "kelpie", name = "켈피", kind = "myth", regions = { "britain" }, habitat = { "coast", "swamp", "moor" }, minDanger = 3, form = "QUADRUPED", height = 3.0, prompt = "a kelpie, a dark water horse with a dripping seaweed mane, Scottish folklore, game creature", cards = { "myth_brendan" } },
	{ id = "troll", name = "숲 트롤", kind = "myth", regions = { "nordic", "hanse" }, habitat = { "forest", "highland", "glacier" }, minDanger = 4, form = "GIANT", height = 7.0, asset = "Monsters/giant_chief", prompt = "a Scandinavian forest troll with mossy grey skin, long nose and birch branch club, game creature", cards = { "site_uppsala_mounds" } },
	{ id = "draugr", name = "드라우그", kind = "myth", regions = { "nordic" }, habitat = { "ruins", "glacier", "coast" }, night = true, minDanger = 3, form = "GIANT", height = 3.4, asset = "Monsters/skeleton-warrior", prompt = "a draugr, an undead Viking warrior with rusted helmet and frost-covered armor, Norse legend, game creature", cards = { "mys_greenland_norse", "relic_viking_ship", "relic_rune_stone" } },
	{ id = "frost_wolf", name = "서리 늑대", kind = "beast", regions = { "nordic" }, habitat = { "glacier", "highland" }, minDanger = 4, form = "QUADRUPED", height = 4.9, asset = "Monsters/boss_g27" },
	{ id = "minotaur", name = "미노타우로스", kind = "myth", regions = { "med", "italy" }, habitat = { "ruins" }, minDanger = 4, form = "GIANT", height = 6.5, prompt = "a minotaur, a bull-headed giant warrior with a bronze double axe, Cretan legend, game creature", cards = { "relic_amphora", "relic_mosaic" } },
	{ id = "wild_boar", name = "거대 멧돼지", kind = "beast", regions = { "iberia", "italy", "france", "med" }, habitat = { "forest", "plains" }, minDanger = 2, form = "QUADRUPED", height = 1.9, prompt = "a huge wild boar with long tusks and bristly dark fur, European forest, game creature" },
	{ id = "siren", name = "세이렌", kind = "myth", regions = { "med", "italy", "iberia" }, habitat = { "coast" }, minDanger = 3, form = "GIANT", height = 3.2, asset = "Monsters/siren" },
	-- 중동·아프리카
	{ id = "ghoul", name = "구울", kind = "myth", regions = { "desert", "ottoman" }, habitat = { "desert", "ruins" }, night = true, minDanger = 3, form = "GIANT", height = 3.3, asset = "Monsters/demon", prompt = "a desert ghoul from Arabian folklore, gaunt grey skin, long claws, tattered robes, game creature", cards = { "relic_prayer_beads", "relic_astrolabe" } },
	{ id = "djinn", name = "진(정령)", kind = "myth", regions = { "desert", "ottoman", "swahili" }, habitat = { "desert", "ruins" }, minDanger = 4, form = "GIANT", height = 6.0, prompt = "a smokeless-fire djinn rising from swirling smoke, golden armbands, Arabian legend, game creature", cards = { "site_petra" } },
	{ id = "sphinx_guardian", name = "스핑크스 수호자", kind = "myth", regions = { "desert" }, habitat = { "ruins", "desert" }, minDanger = 5, form = "QUADRUPED", height = 6.5, asset = "Monsters/ruin_guardian", prompt = "a living stone sphinx guardian with a lion body and pharaoh head, sandstone, Egyptian legend, game creature" },
	{ id = "lion_pride", name = "사자 우두머리", kind = "beast", regions = { "swahili", "wafrica", "desert" }, habitat = { "plains", "desert" }, minDanger = 3, form = "QUADRUPED", height = 2.4, prompt = "a male African lion with a dark mane, prowling, realistic proportions, game creature" },
	{ id = "hippo_bull", name = "성난 하마", kind = "beast", regions = { "swahili", "wafrica" }, habitat = { "swamp", "coast" }, minDanger = 3, form = "QUADRUPED", height = 2.2, prompt = "an aggressive bull hippopotamus with open jaws, river mud, game creature" },
	{ id = "mangrove_croc", name = "맹그로브 악어", kind = "beast", regions = { "swahili", "seasia", "malabar" }, habitat = { "swamp" }, minDanger = 4, form = "QUADRUPED", height = 3.0, asset = "Monsters/boss_g42" },
	{ id = "anansi", name = "거미 정령 아난시", kind = "myth", regions = { "wafrica" }, habitat = { "forest", "jungle" }, minDanger = 4, form = "QUADRUPED", height = 3.0, prompt = "Anansi, a giant clever spider spirit with patterned kente-colored markings, West African folklore, game creature" },
	{ id = "ninki_nanka", name = "닌키 난카", kind = "myth", regions = { "wafrica" }, habitat = { "swamp" }, minDanger = 5, form = "QUADRUPED", height = 4.5, prompt = "Ninki Nanka, a swamp dragon with a horse-like head, crocodile body and crest of horns, West African legend, game creature" },
	-- 인도·동남아
	{ id = "bengal_tiger", name = "벵골 호랑이", kind = "beast", regions = { "malabar", "seasia" }, habitat = { "jungle", "forest" }, minDanger = 3, form = "QUADRUPED", height = 2.2, prompt = "a Bengal tiger stalking through tall grass, realistic proportions, game creature" },
	{ id = "king_cobra", name = "킹코브라", kind = "beast", regions = { "malabar", "seasia" }, habitat = { "jungle", "ruins" }, minDanger = 2, form = "QUADRUPED", height = 1.6, prompt = "a giant king cobra raised with hood spread, olive and black scales, game creature" },
	{ id = "naga", name = "나가", kind = "myth", regions = { "malabar", "seasia" }, habitat = { "ruins", "swamp" }, minDanger = 4, form = "GIANT", height = 5.0, prompt = "a naga, half human half great serpent, multi-hooded cobra crown, Indian and Khmer temple legend, game creature", cards = { "site_shwedagon", "relic_brahma_statue" } },
	{ id = "rakshasa", name = "락샤사", kind = "myth", regions = { "malabar" }, habitat = { "ruins", "jungle" }, night = true, minDanger = 5, form = "GIANT", height = 5.5, asset = "Monsters/demon", prompt = "a rakshasa demon with tiger face, fangs and ornate armor, Indian epic legend, game creature" },
	{ id = "komodo", name = "코모도 왕도마뱀", kind = "beast", regions = { "seasia", "pacific" }, habitat = { "jungle", "coast" }, minDanger = 3, form = "QUADRUPED", height = 1.4, prompt = "a Komodo dragon with forked tongue and heavy scaly body, game creature" },
	-- 동아시아
	{ id = "korean_tiger", name = "백두산 호랑이", kind = "beast", regions = { "korea", "china" }, habitat = { "forest", "highland" }, minDanger = 3, form = "QUADRUPED", height = 2.4, prompt = "an Amur (Korean) tiger in snowy pine forest, thick orange and black fur, game creature" },
	{ id = "gumiho", name = "구미호", kind = "myth", regions = { "korea" }, habitat = { "forest", "plains", "highland" }, night = true, minDanger = 4, form = "QUADRUPED", height = 3.6, asset = "Monsters/boss_g47" },
	{ id = "bulgasari", name = "불가사리", kind = "myth", regions = { "korea" }, habitat = { "mine", "ruins" }, minDanger = 5, form = "QUADRUPED", height = 4.5, prompt = "Bulgasari, an iron-eating beast with bear body, elephant trunk and needle-like iron fur, Korean legend, game creature" },
	{ id = "oni", name = "오니", kind = "myth", regions = { "japan" }, habitat = { "highland", "forest", "ruins" }, minDanger = 4, form = "GIANT", height = 5.5, asset = "Monsters/demon", prompt = "a red oni ogre with horns, tiger-skin loincloth and iron kanabo club, Japanese legend, game creature", cards = { "relic_samurai_helm" } },
	{ id = "kappa", name = "갓파", kind = "myth", regions = { "japan" }, habitat = { "swamp", "coast" }, minDanger = 2, form = "GIANT", height = 1.6, asset = "Monsters/official_fish_person_fish_person_252444db", prompt = "a kappa river imp with turtle shell, beak and water-filled dish on its head, Japanese folklore, game creature", cards = { "relic_woodblock" } },
	{ id = "tengu", name = "덴구", kind = "myth", regions = { "japan" }, habitat = { "highland", "forest" }, minDanger = 4, form = "GIANT", height = 2.6, prompt = "a tengu mountain goblin with red long-nosed face, crow wings and yamabushi robes, Japanese legend, game creature" },
	{ id = "jiangshi", name = "강시", kind = "myth", regions = { "china" }, habitat = { "ruins", "plains" }, night = true, minDanger = 3, form = "GIANT", height = 2.0, asset = "Monsters/ghost", prompt = "a jiangshi hopping vampire in Qing official robes with a paper talisman on its forehead, Chinese folklore, game creature", cards = { "site_great_wall", "relic_buddha_head", "relic_fan", "relic_ming_vase" } },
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
	{ id = "skeleton_mage", name = "해골 마법사", kind = "myth", regions = { "med", "desert", "ottoman", "italy" }, habitat = { "ruins" }, night = true, minDanger = 3, form = "GIANT", height = 3.3, asset = "Monsters/skeleton-mage", cards = { "mys_antikythera" } },
	-- [이야기 수호 괴물 2026-12-24 오너 "스토리에 맞춰서 추가" · "내륙 포함 해역 몹 부족"] cards: 이 카드를 찾는 이야기 현장의 첫 두목으로 우선 등장.
	{ id = "manticore", name = "만티코어", kind = "myth", regions = { "desert", "ottoman" }, habitat = { "desert", "ruins", "highland" }, minDanger = 4, form = "QUADRUPED", height = 3.4, cards = { "site_persepolis" }, prompt = "a manticore from Persian legend, lion body, human-like bearded face, bat wings and a scorpion tail with spikes, game creature" },
	{ id = "legion_wraith", name = "제9군단 망령병", kind = "myth", regions = { "britain" }, habitat = { "ruins", "moor", "highland" }, minDanger = 3, form = "GIANT", height = 3.2, cards = { "site_hadrian_wall" }, prompt = "a ghostly Roman legionary soldier wraith, translucent pale green armor, lorica segmentata, rectangular shield with IX, red cloak in tatters, game creature" },
	{ id = "talos", name = "청동 거인 탈로스", kind = "myth", regions = { "med", "italy" }, habitat = { "ruins", "coast" }, minDanger = 5, form = "GIANT", height = 7.0, cards = { "mys_antikythera", "relic_cuneiform" }, prompt = "Talos the bronze giant from Greek myth, tall bronze automaton man with glowing seams and a single bronze nail at the ankle, game creature" },
	{ id = "rangda", name = "랑다", kind = "myth", regions = { "seasia" }, habitat = { "jungle", "ruins" }, minDanger = 4, form = "GIANT", height = 3.6, cards = { "relic_gamelan" }, prompt = "Rangda, Balinese demon queen mask figure, long white wild hair, bulging eyes, long tongue and claws, colorful temple costume, game creature" },
	{ id = "will_o_wisp", name = "도깨비불", kind = "myth", regions = { "hanse", "britain", "nordic" }, habitat = { "swamp", "moor" }, minDanger = 2, form = "GIANT", height = 2.0, cards = { "myth_ghost_light" }, prompt = "a will-o'-the-wisp swamp spirit, floating pale blue flame with a faint ghostly face over marsh water, game creature" },
	{ id = "korrigan", name = "코리건", kind = "myth", regions = { "france" }, habitat = { "ruins", "plains", "moor" }, minDanger = 3, form = "GIANT", height = 1.4, cards = { "site_carnac", "myth_ys" }, prompt = "a korrigan, small Breton dwarf spirit dancing around standing stones, dark wrinkled skin, glowing red eyes, ragged cloak, game creature" },
	{ id = "scylla", name = "스킬라", kind = "myth", regions = { "med", "italy" }, habitat = { "coast", "ruins" }, minDanger = 5, form = "GIANT", height = 6.0, cards = { "myth_charybdis" }, prompt = "Scylla, Greek sea monster with a woman's torso and six snarling dog heads on long necks rising from a sea cave, game creature" },
	{ id = "banshee", name = "밴시", kind = "myth", regions = { "britain" }, habitat = { "moor", "ruins", "coast" }, minDanger = 3, form = "GIANT", height = 3.0, cards = { "relic_ogham_stone" }, prompt = "an Irish banshee, wailing pale woman spirit with long silver hair and grey hooded cloak, floating, game creature" },
	{ id = "skeleton_pirate", name = "해골 해적", kind = "myth", regions = { "tropic", "creole", "colonial", "med" }, habitat = { "coast", "ruins" }, minDanger = 3, form = "GIANT", height = 3.0, cards = { "site_port_royal", "relic_jolly_roger" }, prompt = "a skeleton pirate, bony undead buccaneer in torn coat and tricorn hat holding a cutlass, game creature" },
	{ id = "tarasque", name = "타라스크", kind = "myth", regions = { "france", "med" }, habitat = { "coast", "swamp", "plains" }, minDanger = 5, form = "QUADRUPED", height = 4.5, cards = { "site_arles_arena", "myth_st_elmo" }, prompt = "the Tarasque, dragon of Provence legend, turtle shell with spikes, lion head, six bear-like legs and scaly tail, game creature" },
	{ id = "loup_garou", name = "늑대인간", kind = "myth", regions = { "france", "hanse" }, habitat = { "forest", "plains" }, minDanger = 4, form = "GIANT", height = 3.4, cards = { "mys_gevaudan" }, prompt = "a loup-garou werewolf of French legend, tall wolf-headed man with grey fur and torn peasant clothes, game creature" },
	{ id = "golem", name = "골렘", kind = "myth", regions = { "hanse" }, habitat = { "ruins", "mine" }, minDanger = 4, form = "GIANT", height = 6.0, cards = { "relic_hansa_cog", "relic_hanseatic_seal" }, prompt = "the Golem of Prague, huge clay humanoid with the Hebrew word emet on its forehead, cracked brown clay body, game creature" },
	{ id = "basilisk", name = "바실리스크", kind = "myth", regions = { "italy", "med" }, habitat = { "ruins", "desert" }, minDanger = 4, form = "QUADRUPED", height = 2.0, cards = { "relic_roman_coin", "site_herculaneum" }, prompt = "a basilisk of medieval bestiaries, serpent-rooster creature with a crown crest and deadly gaze, game creature" },
	{ id = "roc", name = "로크", kind = "myth", regions = { "desert", "swahili" }, habitat = { "highland", "coast" }, minDanger = 5, form = "GIANT", height = 6.0, cards = { "relic_dhow_model", "relic_swahili_door" }, prompt = "the Roc, a gigantic bird of prey from Arabian tales, huge wings and talons able to lift an elephant, game creature" },
	{ id = "nue", name = "누에", kind = "myth", regions = { "japan" }, habitat = { "forest", "ruins" }, minDanger = 4, form = "QUADRUPED", height = 3.0, cards = { "relic_lacquer_box" }, prompt = "a nue, Japanese chimera with monkey face, tanuki body, tiger legs and a snake tail, game creature" },
	{ id = "haetae", name = "해태", kind = "myth", regions = { "korea" }, habitat = { "ruins", "highland" }, minDanger = 4, form = "QUADRUPED", height = 3.0, cards = { "relic_fan" }, prompt = "a haetae, Korean mythical lion-like guardian beast with a single horn and scales, stone-palace guardian colors, game creature" },
	{ id = "mokele_mbembe", name = "모켈레음벰베", kind = "myth", regions = { "wafrica", "swahili" }, habitat = { "swamp", "jungle" }, minDanger = 5, form = "QUADRUPED", height = 5.0, cards = { "relic_kente", "relic_mask" }, prompt = "Mokele-mbembe, legendary long-necked river creature of central African swamps, elephant-like body and long neck, game creature" },
	{ id = "persian_div", name = "디브", kind = "myth", regions = { "desert", "ottoman" }, habitat = { "ruins", "desert" }, minDanger = 4, form = "GIANT", height = 5.0, cards = { "relic_mughal_miniature", "site_persepolis" }, prompt = "a div, Persian demon from the Shahnameh, horned giant with spotted skin and tusks, game creature" },
	{ id = "griffin", name = "그리핀", kind = "myth", regions = { "ottoman", "desert", "med" }, habitat = { "highland", "ruins" }, minDanger = 4, form = "QUADRUPED", height = 4.0, cards = { "relic_sundial" }, prompt = "a griffin, eagle head and wings with a lion body, golden-brown feathers and fur, guarding gold, game creature" },
	{ id = "cyclops", name = "키클롭스", kind = "myth", regions = { "med", "italy" }, habitat = { "ruins", "highland", "volcanic" }, minDanger = 5, form = "GIANT", height = 7.0, cards = { "relic_mosaic" }, prompt = "a cyclops, one-eyed giant blacksmith from Greek myth, leather apron, hammer, rugged skin, game creature" },
	{ id = "harpy", name = "하르피이아", kind = "myth", regions = { "med", "ottoman" }, habitat = { "coast", "highland", "ruins" }, minDanger = 3, form = "GIANT", height = 2.6, cards = { "relic_astrolabe" }, prompt = "a harpy from Greek myth, bird body with large dark wings, sharp talons and a fierce woman's face, game creature" },
	{ id = "tikbalang", name = "티크발랑", kind = "myth", regions = { "seasia" }, habitat = { "forest", "jungle" }, minDanger = 3, form = "GIANT", height = 4.0, cards = { "site_manila_intramuros" }, prompt = "a tikbalang, Philippine forest trickster, tall lanky creature with a horse head and long limbs, game creature" },
	{ id = "wyvern", name = "와이번", kind = "myth", regions = { "britain", "hanse" }, habitat = { "ruins", "highland" }, minDanger = 4, form = "QUADRUPED", height = 4.0, cards = { "site_tower_london" }, prompt = "a wyvern, two-legged winged dragon of English heraldry, green scales, barbed tail, game creature" },
	{ id = "cerberus", name = "케르베로스", kind = "myth", regions = { "italy", "med" }, habitat = { "ruins", "volcanic" }, minDanger = 5, form = "QUADRUPED", height = 4.0, cards = { "site_paestum" }, prompt = "Cerberus, three-headed giant black hound guarding the underworld, serpent tail, game creature" },
	{ id = "lamia", name = "라미아", kind = "myth", regions = { "med", "desert" }, habitat = { "ruins", "desert" }, minDanger = 4, form = "GIANT", height = 3.4, cards = { "relic_amphora" }, prompt = "a lamia, mythic creature with a woman's upper body and a long serpent tail, ancient Libyan ruins, game creature" },
	{ id = "aswang", name = "아스왕", kind = "myth", regions = { "seasia" }, habitat = { "forest", "jungle", "coast" }, minDanger = 3, form = "GIANT", height = 2.8, cards = { "zoo_pearl_oyster" }, prompt = "an aswang, Philippine night creature with bat-like wings and long tongue, pale gaunt figure, game creature" },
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
-- 원본 이름: 지정 asset, 없으면 로블록스 AI 주문 이름(Monsters/<id>)이 등록되는 즉시 자동 사용.
function B.assetOf(e)
	return e.asset or ("Monsters/" .. e.id)
end

function B.candidates(region, terrain, danger, isNight, assetIds)
	local out = {}
	for _, e in B.entries do
		if assetIds and assetIds[B.assetOf(e)] and has(e.regions, region)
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
local function questFit(list, card)
	if not card then return list end
	local id = string.lower(tostring(card.id or ""))
	local title = tostring(card.title or card.name or "")
	for _, e in list do
		if string.find(id, e.id, 1, true) or (title ~= "" and string.find(title, e.name, 1, true)) then return { e } end
	end
	local field = string.lower(tostring(card.field or ""))
	local want = if string.find(field, "myth", 1, true) or string.find(field, "mystery", 1, true) or string.find(field, "relig", 1, true) then "myth"
		elseif string.find(field, "zoo", 1, true) or string.find(field, "bio", 1, true) or string.find(field, "natur", 1, true) then "beast" else nil
	if not want then return list end
	local out = {}
	for _, e in list do if e.kind == want then table.insert(out, e) end end
	return if #out > 0 then out else list
end

function B.pick(region, terrain, danger, isNight, assetIds, seed, card)
	-- [이야기 수호] 의뢰 카드에 묶인 괴물이 원본 등록돼 있으면 지역·지형과 무관하게 먼저 고른다.
	local cid = card and card.id
	if cid and assetIds then
		for _, e in B.entries do
			if e.cards and assetIds[B.assetOf(e)] then
				for _, c in e.cards do if c == cid then return e end end
			end
		end
	end
	local list = questFit(B.candidates(region, terrain, danger, isNight, assetIds), card)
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
