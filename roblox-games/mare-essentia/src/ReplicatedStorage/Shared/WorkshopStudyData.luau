--!nonstrict
-- 1517 workshop study; a modern comparison of attested craft and trade,
-- not a claim that this archival item existed in the player’s chosen year.
local Rows = {
	{ "study_london_wool_cloth_1517", "런던 양모 직조 기록 대조", "Goods", "Common",
		"모직 망토의 실제 천 조직과 런던의 모직물 거래 기록을 대조한다. 양모는 원료이고 모직물은 실을 짜 만든 가공품이다.",
		"런던 서재: 모직 견본과 거래 기록 연구", 0, 0, 1517,
		{ found = {}, reported = {}, studyOnly = true }, "london",
		{ kind = "industry", topic = "industry", entityType = "process", discipline = "textiles", evidence = "documented",
			era = "중세 말~튜더 시대", region = "london", relations = { { type = "relatedTo", target = "clothing_wool_cloak" } } } },
}

local Articles = {
	study_london_wool_cloth_1517 = {
		topic = "", summary = "양모 원료와 짠 모직물은 같은 물건이 아니다.",
		details = "서재의 모직 직물 견본에서 실이 교차하는 방향을 살피고 런던 무역 기록에서 별도로 적힌 모직물 항목과 대조한다. 견본과 거래 장부는 각각의 증거다.",
		context = "튜더 시대 런던의 모직 직물 소장품과 영국의 중세 관세 문헌을 참고했다. 게임의 서재 의뢰와 암스테르담 견본 납품은 창작이며 실제 특정 계약 기록이 아니다.",
		sources = { "런던 박물관 튜더 시대 모직 모자 실물 · https://www.londonmuseum.org.uk/collections/v/object-90849/cap/",
			"영국 국립기록원 중세 관세 장부 안내(런던 1480–1481년 교역 참고) · https://www.nationalarchives.gov.uk/help-with-your-research/research-guides/medieval-customs-accounts/" },
	},
}
return { Rows = Rows, Articles = Articles }
