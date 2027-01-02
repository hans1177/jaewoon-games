-- 백과 채우기 목록 뽑기: 테스트와 같은 방식(require 경로 변환)으로 Shared 를 복사한 폴더에서 실행해 ROW 줄을 docs/knowledge/wiki-todo.md 로 옮긴다.
local Cards = require("./Shared/KnowledgeCards")
local okQ, Quests = pcall(require, "./Shared/Quests")
local inQuest = {}
if okQ and Quests and Quests.ById then
	for _, q in Quests.ById do
		for _, k in { q.loreCardId, q.cardId, q.rewardCardId } do if type(k) == "string" then inQuest[k] = (inQuest[k] or 0) + 1 end end
		for _, k in q.loreCardIds or {} do inQuest[k] = (inQuest[k] or 0) + 1 end
	end
end
local rank = { Legendary = 4, Epic = 3, Rare = 2, Uncommon = 1, Common = 0 }
local rows = {}
for _, c in Cards.Cards do
	if not Cards.Wiki[c.id] then
		local art = Cards.Articles[c.id]
		local topic = (art and type(art.topic) == "string" and art.topic ~= "" and art.topic) or ""
		table.insert(rows, { id = c.id, name = c.name or "", field = c.field or "", rarity = c.rarity or "", year = c.fromYear or "",
			q = inQuest[c.id] or 0, topic = topic })
	end
end
table.sort(rows, function(a, b)
	if (a.q > 0) ~= (b.q > 0) then return a.q > 0 end
	local ra, rb = rank[a.rarity] or 0, rank[b.rarity] or 0
	if ra ~= rb then return ra > rb end
	return a.id < b.id
end)
print("QUESTS_OK", okQ, Quests and Quests.ById and 1 or -1)
for i, r in rows do
	print(string.format("ROW\t%d\t%s\t%s\t%s\t%s\t%s\t%d\t%s", i, r.id, r.name, r.field, r.rarity, tostring(r.year), r.q, r.topic))
end
