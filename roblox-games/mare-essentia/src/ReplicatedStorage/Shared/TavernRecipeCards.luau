--!nonstrict
-- The existing tavern lessons are the only acquisition source. These are
-- fictional game recipes, not evidence of a historical first recipe.
local M = {}
local rows = {
	{"amsterdam", "치즈 우유 수프", {"milk","cheese"}, "우유에 치즈를 조금씩 풀어 부드러운 국물을 만드는 조리법."},
	{"london", "우유 생선 스튜", {"fish","milk"}, "생선을 익힌 뒤 우유로 국물을 부드럽게 마무리하는 선창 주점의 조리법."},
	{"lisbon", "올리브유 소금 생선", {"salt","fish","olive_oil"}, "소금으로 간한 생선에 올리브유를 더해 내는 주점 접시의 조리법."},
	{"venice", "석호 생선 국물", {"olive_oil","fish"}, "생선의 맛을 맑은 국물에 우려 내고 올리브유로 마무리하는 조리법."},
	{"istanbul", "사프란 쌀밥", {"saffron","rice"}, "사프란을 우린 물을 밥에 더해 색과 향을 고르게 내는 조리법."},
	{"busan", "생선 쌀죽", {"rice","fish"}, "쌀을 푹 익혀 죽을 내고 생선을 더하는 부산 주점의 조리법."},
	{"nagasaki", "소금 생선 주먹밥", {"rice","fish","salt"}, "소금으로 간한 생선을 밥에 넣어 손에 들고 먹을 수 있게 빚는 조리법."},
	{"rouen", "포도주 생선 냄비", {"wine","fish","salt"}, "생선을 포도주와 소금으로 졸여 깊은 국물을 내는 루앙 선창의 조리법."},
	{"copenhagen", "맥주 절인 생선", {"fish","beer","salt"}, "생선을 맥주와 소금에 재워 시큼하고 짭조름하게 만드는 해협 주점의 조리법."},
	{"gothenburg", "소금 설탕 절인 생선", {"fish","salt","sugar"}, "생선을 소금과 설탕에 재워 오래 두고 먹는 북쪽 바다의 조리법."},
	{"zanzibar", "정향 생선 쌀밥", {"cloves","fish","rice"}, "정향을 넣어 생선을 익히고 쌀밥에 곁들이는 잔지바르 주점의 조리법."},
	{"calicut", "후추 생선 커리", {"pepper","fish","rice"}, "후추로 매운맛을 낸 국물에 생선을 끓여 밥과 먹는 말라바르의 조리법."},
	{"veracruz", "카카오 옥수수 떡", {"maize","cocoa"}, "옥수수 반죽을 쪄 카카오 소스를 곁들이는 누에바 에스파냐의 조리법."},
	{"canton", "찻잎 생선 찜", {"tea","fish","rice"}, "찻잎 위에 생선을 쪄 향을 입히고 밥과 내는 광저우 강가의 조리법."},
	{"seville", "올리브 포도주 생선", {"olive_oil","wine","fish"}, "올리브유와 포도주를 끼얹어 생선을 굽는 세비야 주점의 조리법."},
}
M.ByPort, M.ByCard, M.Rows = {}, {}, {}
for _, row in ipairs(rows) do
	local port, dish, goods, body = table.unpack(row)
	local id, questId = "recipe_tavern_" .. port, "q_tavern_" .. port .. "_recipe"
	local lesson = table.freeze({ portId = port, cardId = id, questId = questId, dish = dish, description = body })
	M.ByPort[port], M.ByCard[id] = lesson, lesson
	local relations = {}
	for _, good in ipairs(goods) do table.insert(relations, {type="usesMaterial",target="good:"..good}) end
	table.insert(M.Rows, {id, dish .. " 조리법", "Goods", "Common", body, "현지 주점의 조리법 의뢰 완료", 0, 0,
		nil, nil, nil, {kind="food",subkind="요리 레시피",topic="lifestyle",discipline="cooking",entityType="process",
			evidence="fiction",region=port,relations=relations,tags={"주점","요리","레시피"}}})
end
-- Read-only projection for the first-visit journal. It never grants a card or starts a quest.
local doneByPhase = table.freeze({recipe=0,guest_cook=1,guest_serve=2,regional_done=3,permit_claim=3,open=3,running=3})
function M.progress(kitchen, here)
	if type(kitchen) ~= "table" or kitchen.portId ~= here then return nil end
	local lesson = M.ByPort[here]
	local done = doneByPhase[kitchen.phase]
	if not lesson or kitchen.recipeQuestId ~= lesson.questId or done == nil then return nil end
	return lesson, done
end
return table.freeze(M)
