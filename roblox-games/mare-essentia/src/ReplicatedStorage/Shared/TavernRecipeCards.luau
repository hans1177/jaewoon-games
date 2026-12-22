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
	{"rouen","사과 우유 수프",{"apple","milk"},"사과를 손질해 따뜻한 우유 국물에 더하는 노르망디 주점의 가상 조리법."},
	{"copenhagen","소금 생선 국물",{"fish","salt"},"생선을 익혀 소금으로 간한 부두 식탁의 가상 조리법."},
	{"gothenburg","치즈 생선 스튜",{"fish","cheese"},"생선 국물에 치즈를 조금씩 풀어 내는 선창 주점의 가상 조리법."},
	{"stockholm","군도 소금 생선국",{"fish","salt"},"생선을 잘게 풀어 소금으로 간해 익히는 군도 주점의 가상 조리법."},
	{"zanzibar","정향 생선밥",{"cloves","rice","fish"},"정향 향을 쌀과 생선에 조금 더해 내는 주점의 가상 조리법."},
	{"calicut","후추 생선밥",{"pepper","rice","fish"},"후추를 빻아 익힌 쌀과 생선에 곁들이는 주점의 가상 조리법."},
	{"veracruz","카카오 단맛 음료",{"cocoa","sugar"},"카카오를 준비하고 설탕으로 맛을 조절하는 가상 주점 레시피."},
	{"havana","선창의 소금 생선구이",{"fish","salt"},"생선에 소금으로 간해 익혀 내는 아바나 부두의 가상 조리법."},
	{"canton","차 향 생선국",{"tea","fish","rice"},"차를 우린 향과 익힌 생선·쌀을 곁들이는 가상 주점 조리법."},
	{"seville","후추 올리브유 생선",{"pepper","fish","olive_oil"},"생선에 후추와 올리브유를 더해 익히는 강변 주점의 가상 조리법."},
	{"osaka","생선 쌀국",{"rice","fish"},"쌀을 익힌 국물에 생선을 더해 내는 오사카 시장 주점의 가상 조리법."},
	{"cadiz","오렌지 시럽 절임",{"orange","sugar"},"오렌지를 손질해 설탕을 더하고 천천히 익혀 내는 가상 조리법."},
	{"marseille","오렌지 올리브유 생선",{"orange","olive_oil","fish"},"생선에 오렌지와 올리브유를 곁들여 내는 가상 조리법."},
	{"genoa","오렌지 올리브유 접시",{"orange","olive_oil"},"손질한 오렌지에 올리브유를 곁들여 내는 가상 과수 요리."},
	{"mombasa","코코넛 생선밥",{"coconut","rice","fish"},"코코넛의 맛을 익힌 쌀과 생선에 더하는 가상 조리법."},
	{"edo","쌀 생선 덮밥",{"rice","fish"},"익힌 쌀 위에 손질한 생선을 올리는 가상 주점 조리법."},
	{"incheon","쌀 생선죽",{"rice","fish"},"쌀을 푹 익히고 생선을 더하는 가상 선창 조리법."},
	{"cochin","후추 코코넛밥",{"rice","pepper","coconut"},"쌀에 후추와 코코넛을 더해 향을 맞추는 가상 조리법."},
	{"charleston","쌀 생선 스튜",{"rice","fish"},"쌀과 생선을 익혀 한 그릇으로 내는 가상 조리법."},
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
