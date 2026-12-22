--!nonstrict
-- 1517 workshop study; a modern comparison of attested craft and trade,
-- not a claim that this archival item existed in the player’s chosen year.
local Rows = {
	{ "study_canton_tea_sorting_local", "광저우 차 선별 기록 대조", "Goods", "Common",
		"차 상품 견본과 차밭의 기록을 비교해 원료의 상태와 선별·건조 기록이 어떻게 다른지 조사한다.",
		"광저우 서재: 차 상품 견본과 거래 기록 연구", 0, 0, nil,
		{ found = { "good_tea" }, reported = {}, studyOnly = true }, "canton",
		{ kind = "industry", topic = "industry", entityType = "process", discipline = "botany", evidence = "fiction",
			region = "canton", relations = { { type = "relatedTo", target = "good_tea" }, { type = "locatedAt", target = "port:canton" } } } },
	{ "study_amsterdam_milk_cheese_local", "암스테르담 유가공 기록 대조", "Goods", "Common",
		"시장의 치즈 견본과 유제품 거래 기록을 대조해 원유와 완제품이 어떻게 다르게 기록됐는지 익힌다.",
		"암스테르담 서재: 시장의 치즈 기록과 장부 비교", 0, 0, nil,
		{ found = { "good_cheese" }, reported = {}, studyOnly = true }, "amsterdam",
		{ kind = "industry", topic = "industry", entityType = "process", discipline = "cooking", evidence = "documented",
			era = "중세 말~근세", region = "amsterdam", relations = { { type = "relatedTo", target = "good_cheese" },
				{ type = "locatedAt", target = "port:amsterdam" } } } },
	{ "study_london_wool_cloth_1517", "런던 양모 직조 기록 대조", "Goods", "Common",
		"모직 망토의 실제 천 조직과 런던의 모직물 거래 기록을 대조한다. 양모는 원료이고 모직물은 실을 짜 만든 가공품이다.",
		"런던 서재: 모직 견본과 거래 기록 연구", 0, 0, 1517,
		{ found = {}, reported = {}, studyOnly = true }, "london",
		{ kind = "industry", topic = "industry", entityType = "process", discipline = "textiles", evidence = "documented",
			era = "중세 말~튜더 시대", region = "london", relations = { { type = "relatedTo", target = "clothing_wool_cloak" } } } },
}

local Articles = {
	study_canton_tea_sorting_local = {
		topic = "", summary = "원료 차와 선별·가공한 차를 같은 기록으로 다루지 않는다.",
		details = "차밭에서 확인한 상품 견본과 서재 장부를 비교한다. 가공에 쓰는 실제 화물과 결과품 수량을 구분한다.",
		context = "특정 역사 문헌을 재현한 것이 아닌 게임의 서재·공방 연결 연구다.", sources = {},
	},
	study_amsterdam_milk_cheese_local = {
		topic = "", summary = "우유와 치즈는 장부에서 서로 다른 물품이다.",
		details = "서재에서 응고한 치즈 견본과 유제품 거래 기록을 비교한다. 견본은 원료가 가공됐다는 단서이고, 장부에는 무게와 상자 수처럼 별개의 정보가 담긴다.",
		context = "중세 후기 홀란트의 치즈 거래와 계량 기록을 바탕으로 만든 게임 연구다. 특정 역사 인물이나 서재 기록을 재현하는 것은 아니다.",
		sources = { "제시카 데이크만의 홀란트 상품 시장 기록 연구: https://www.jstor.org/stable/10.1163/j.ctt1w76wdg",
			"네덜란드 알크마르 치즈박물관: https://www.kaasmuseum.nl/en/things-to-do/nostalgia/" },
	},
	study_london_wool_cloth_1517 = {
		topic = "", summary = "양모 원료와 짠 모직물은 같은 물건이 아니다.",
		details = "서재의 모직 직물 견본에서 실이 교차하는 방향을 살피고 런던 무역 기록에서 별도로 적힌 모직물 항목과 대조한다. 견본과 거래 장부는 각각의 증거다.",
		context = "튜더 시대 런던의 모직 직물 소장품과 영국의 중세 관세 문헌을 참고했다. 게임의 서재 의뢰와 암스테르담 견본 납품은 창작이며 실제 특정 계약 기록이 아니다.",
		sources = { "런던 박물관 튜더 시대 모직 모자 실물 · https://www.londonmuseum.org.uk/collections/v/object-90849/cap/",
			"영국 국립기록원 중세 관세 장부 안내(런던 1480–1481년 교역 참고) · https://www.nationalarchives.gov.uk/help-with-your-research/research-guides/medieval-customs-accounts/" },
	},
}
return { Rows = Rows, Articles = Articles }
