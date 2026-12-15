--!strict
-- Real resource references awarded through their existing local exploration sites.
local Rows: { { any } } = {
	{ "bot_saffron_crocus", "사프란 크로커스", "Botany", "Common",
		"보랏빛 꽃에서 붉은 암술머리를 얻는 재배 식물. 말린 암술머리를 향신료 사프란으로 쓴다.",
		"발렌시아 사프란 밭에서 기존 표본과 비교 관찰", 0, 0, nil, nil, nil,
		{ kind = "plant", subkind = "향신료 작물", entityType = "taxon", topic = "earth",
			discipline = "botany", evidence = "documented", era = "중세 후기~근세", region = "valencia",
			tags = { "사프란", "크로커스", "향신료" },
			relations = { { type = "tradedAs", target = "good:saffron" }, { type = "foundAt", target = "site:saffron_fields" } } } },
	{ "good_fresh_fish", "어시장의 생선", "Goods", "Common",
		"항구 어시장에서 다루는 가공 전 생선. 이름이 같은 시장 화물이라도 어종과 판매 시기가 다르다.",
		"바르셀로나 어시장에서 기존 어종 기록과 시장 장부 대조", 0, 0, nil, nil, nil,
		{ kind = "goods", subkind = "시장 식재료", entityType = "class", topic = "economy",
			discipline = "commerce", evidence = "documented", era = "중세 후기~근세", region = "barcelona",
			tags = { "어시장", "생선", "식재료" },
			relations = { { type = "tradedAs", target = "good:fish" }, { type = "foundAt", target = "site:barcelona_market" } } } },
}

-- Only offer the added observation after the previous pool is known. This keeps
-- every previous draw, player-held card, and exact authorized source unchanged.
local ExploreAfter = table.freeze({
	bot_saffron_crocus = table.freeze({ "bot_olive", "bot_cork_oak" }),
	good_fresh_fish = table.freeze({ "zoo_tuna", "zoo_octopus" }),
})

local Articles = {
	bot_saffron_crocus = {
		topic = "", latin = "Crocus sativus L.",
		details = "식물 이름은 사프란 크로커스다. 보랏빛 꽃 안에 긴 붉은 암술머리가 있고, 말린 이 부분을 향신료로 쓴다. 이름이 비슷한 다른 향신료나 사프란 색이 입혀진 가공품과는 구분한다.",
		context = "발렌시아 밭에서는 꽃과 이미 말려 놓은 표본을 번갈아 본다. 올리브 열매나 코르크참나무 껍질과 달리, 이 거래품이 식물의 어느 부분에서 나오는지가 관찰의 핵심이다.",
		history = "15세기 발렌시아 왕국 문서에는 사프란 재배와 교역이 남아 있다. 이 게임 속 밭은 그 지역 기록을 참고한 장소이지 특정 역사 유적을 재현한 것이 아니다.",
		sources = { "Kew · Crocus sativus: https://powo.science.kew.org/taxon/436688-1",
			"아라곤대학 발행 중세 연구 · 발렌시아 왕국의 사프란 재배와 교역: https://doi.org/10.26754/ojs_aem/aem.2017282081" },
	},
	good_fresh_fish = {
		topic = "",
		details = "‘생선’은 장부에서 여러 어종을 묶어 쓰는 상품 이름이지 동물 분류명이 아니다. 갓 입고된 생선과 소금에 절이거나 말려 오래 보관한 물품을 별도로 기록했다.",
		context = "바르셀로나 어시장에서는 각기 다른 거래 표본과 한 줄의 시장 기록을 비교한다. 이 카드는 상인의 분류를 설명할 뿐, 생선 화물 한 상자에 특정 어종이 들어 있다는 증거가 아니다.",
		history = "중세 바르셀로나에는 어민과 판매 시장이 있었지만 도시의 생선 공급은 현지 어획만으로 충당하지 않았다. 바르셀로나 역사박물관은 식료품 장부와 시의회 기록을 통해 생선 공급을 설명한다.",
		sources = { "바르셀로나 역사박물관 · 도시의 중세 식료품 공급: https://www.barcelona.cat/museuhistoria/sites/default/files/13_04_alimentar_la_ciutat_def_cat_1.pdf#page=19",
			"바르셀로나시 · 해안과 항구의 역사: https://www.barcelona.cat/ca/que-pots-fer-a-bcn/banys-i-platges/historia-de-les-platges" },
	},
}

return { Rows = Rows, ExploreAfter = ExploreAfter, Articles = Articles }
