--!strict
-- Named candidates for fictional port agreements, not an ownership or government table.
-- The localCountry is the existing game affiliation. Runtime verifies the current port owner,
-- both live diplomatic parties, the port era, and their actual agreement independently.
return {
	{
		portId = "elmina", localCountry = "gold_coast", scope = "africa", seaRegion = "w_africa",
		councilLabel = "엘미나 현지 대표",
		partners = {
			{ id = "portugal", since = 1517 },
			{ id = "netherlands", since = 1621 },
		},
		historyNote = "에디나(엘미나)의 현지 공동체와 해안 요새는 별개다. 1482년 포르투갈이 지은 요새를 네덜란드가 1637년 점령한 기록은 항구 전체의 소유권을 정하는 규칙이 아니다.",
		sources = {
			"https://gmmb.gov.gh/st-georges-castle-elmina-castle-elmina-1482/",
			"https://crcc.gov.gh/elmina-castle/",
			"https://www.nationaalarchief.nl/onderzoeken/zoekhulpen/verenigde-staten",
		},
	},
	{
		portId = "calicut", localCountry = "malabar", scope = "indian_ocean", seaRegion = "indian",
		councilLabel = "캘리컷 자모린 측 항만 대표",
		partners = {
			{ id = "portugal", since = 1517 },
			{ id = "netherlands", since = 1608 },
		},
		historyNote = "캘리컷은 자모린이 다스리던 기존 인도양 항구였다. 포르투갈과 접촉했고 네덜란드 동인도회사의 1608년 항구 관련 서신도 남아 있다. 어느 쪽에도 가상 협정이 자동으로 성립하지 않는다.",
		sources = {
			"https://www.kozhikode.gov.in/about-district/history/",
			"https://censusindia.gov.in/nada/index.php/catalog/656/download/2272/DH_2011_3204_PART_A_DCHB_KOZHIKODE.pdf#page=16",
			"https://www.nationaalarchief.nl/onderzoeken/archief/1.04.02/invnr/499",
		},
	},
	{
		portId = "makassar", localCountry = "celebes", scope = "southeast_asia", seaRegion = "far_east",
		councilLabel = "마카사르 현지 항만 대표",
		partners = {
			{ id = "portugal", since = 1532 },
			{ id = "netherlands", since = 1602 },
		},
		historyNote = "마카사르는 고와·탈로의 무역항이었다. 포르투갈 상인의 거주 기록과 1667년 봉가야 조약에 따른 우중판당 요새 양도는 별개의 사실이며, 게임의 가상 협정·보호국 결말은 이 사실들을 다시 쓰지 않는다.",
		sources = {
			"https://repositori.kemendikdasmen.go.id/15133/1/Buletin%20somba%20Opu%20tahun%202012.pdf#page=25",
			"https://disbudpar.sulselprov.go.id/page/wisata/4/fortrotterdammakassar",
			"https://www.nationaalarchief.nl/onderzoeken/zoekhulpen/voc-1602-1800",
		},
	},
}
