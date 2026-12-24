--!strict
-- 항해 장비: 사서 장착한다 (최대 3개). 효과는 숫자 보너스로만 표현한다.

export type GearItem = { id: string, name: string, price: number, minFame: number, summary: string, perk: { [string]: any } }

local Gear: { GearItem } = {
	{ id = "sextant", name = "육분의", price = 400, minFame = 10, summary = "항해 속도 +4%", perk = { speedMult = 0.04 } },
	{ id = "brass_telescope", name = "황동 망원경", price = 350, minFame = 15, summary = "포격 +5% (먼 적선을 먼저 본다)", perk = { cannonMult = 0.05 } },
	{ id = "ledger", name = "가죽 장부", price = 300, minFame = 10, summary = "되파는 비율 +1.5%", perk = { sellBonus = 0.015 } },
	{ id = "medicine_chest", name = "약상자", price = 350, minFame = 20, summary = "열병·괴혈병·사기 하락 -30%", perk = { healMult = 0.3 } },
	{ id = "lucky_charm", name = "행운의 부적", price = 500, minFame = 40, summary = "항해 속도 +2%, 사기 하락 -15%", perk = { speedMult = 0.02, healMult = 0.15 } },
	{ id = "naval_chart", name = "정밀 해도", price = 700, minFame = 60, summary = "항해 속도 +6%", perk = { speedMult = 0.06 } },
	-- [개인 물품 확장 2026-12-24 오너 "나침반 망원경 등 실제 게임 적용 도움 되는 거 상점 판매"] 기존 효과 키만 사용(속도·포격·판매·회복·발견 확률).
	{ id = "pocket_compass", name = "회중 나침반", price = 300, minFame = 5, summary = "항해 속도 +3%", perk = { speedMult = 0.03 } },
	{ id = "hourglass", name = "항해 모래시계", price = 200, minFame = 0, summary = "항해 속도 +2% (속도 측정이 정확해진다)", perk = { speedMult = 0.02 } },
	{ id = "sounding_lead", name = "측연", price = 250, minFame = 5, summary = "선원 피해·사기 하락 -10% (얕은 물을 미리 잰다)", perk = { healMult = 0.1 } },
	{ id = "mariner_astrolabe", name = "선원용 아스트롤라베", price = 650, minFame = 30, summary = "항해 속도 +5%", perk = { speedMult = 0.05 } },
	{ id = "lodestone_needle", name = "자철석 바늘", price = 500, minFame = 25, summary = "항해 속도 +3%, 포격 +2%", perk = { speedMult = 0.03, cannonMult = 0.02 } },
	{ id = "pirate_spyglass", name = "해적의 망원경", price = 900, minFame = 60, summary = "포격 +7% (적의 약점을 먼저 본다)", perk = { cannonMult = 0.07 } },
	{ id = "merchant_scale", name = "상인의 저울", price = 600, minFame = 30, summary = "되파는 비율 +2%", perk = { sellBonus = 0.02 } },
	{ id = "st_christopher", name = "성 크리스토퍼 메달", price = 550, minFame = 35, summary = "항해 속도 +1%, 사기 하락 -15%", perk = { speedMult = 0.01, healMult = 0.15 } },
	{ id = "herbal_pouch", name = "약초 주머니", price = 450, minFame = 20, summary = "사기 하락 -20%, 식물·의학 카드 발견 +4%", perk = { healMult = 0.2, discoverBonus = 0.04, discoverFields = { "Botany", "Medicine" } } },
	{ id = "explorer_lantern", name = "탐험가의 등불", price = 450, minFame = 15, summary = "유적·유물·미스터리 카드 발견 +6%", perk = { discoverBonus = 0.06, discoverFields = { "Site", "Relic", "Mystery" } } },
	{ id = "naturalist_lens", name = "박물학자의 돋보기", price = 450, minFame = 15, summary = "식물·동물·광물 카드 발견 +6%", perk = { discoverBonus = 0.06, discoverFields = { "Botany", "Zoology", "Mineral" } } },
	{ id = "star_chart", name = "별자리 성도", price = 500, minFame = 25, summary = "천문·날씨 카드 발견 +8%", perk = { discoverBonus = 0.08, discoverFields = { "Astronomy", "Weather" } } },
	{ id = "excavation_brush", name = "발굴 솔과 흙손", price = 700, minFame = 40, summary = "유물·유적 카드 발견 +8%", perk = { discoverBonus = 0.08, discoverFields = { "Relic", "Site" } } },
	{ id = "bestiary_codex", name = "동물우화집", price = 800, minFame = 50, summary = "신화·미스터리·잃어버린 땅 카드 발견 +8%", perk = { discoverBonus = 0.08, discoverFields = { "Myth", "Mystery", "Lost" } } },
	{ id = "polyglot_lexicon", name = "다국어 사전", price = 500, minFame = 25, summary = "언어·역사 기록 카드 발견 +6%, 되파는 비율 +0.5%", perk = { discoverBonus = 0.06, discoverFields = { "Language", "Culture", "Religion" }, sellBonus = 0.005 } },
}

local ById: { [string]: GearItem } = {}
for _, g in Gear do
	ById[g.id] = g
end

return { Items = Gear, ById = ById, SLOTS = 3 }
