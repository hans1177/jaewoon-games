-- 탐험 장소와 거기서 나오는 도감 카드(원판 Sites.luau + KnowledgeCards.luau) → data/explore.json. 값·조건은 원판 그대로.
local S = require("./Sites")
local Cards = require("./KnowledgeCards")
--@@ENC@@
local sites, cards = {}, {}
local lessons = Cards.TavernRecipeLessons or {}
for _, s in S.Sites do
	table.insert(sites, { id = s.id, name = s.name, port = s.portId, minLevel = s.minLevel, days = s.days, fromYear = s.fromYear, pool = s.pool, farm = s.supervisedFarm or nil })
	for _, id in s.pool do
		local c = Cards.ById[id]
		if c and not cards[id] then
			local r = c.research
			cards[id] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame, fromYear = c.fromYear,
				found = r and r.found or nil, reported = r and r.reported or nil, quest = r and r.quest or nil, assist = r and r.assistDisc or nil, allow = r and r.allowReported or nil,
				study = (r and r.studyOnly or lessons[id] ~= nil) or nil }
		end
	end
end
local names = {}
for id, c in cards do
	for _, l in { c.found or {}, c.reported or {} } do
		for _, n in l do if Cards.ById[n] then names[n] = Cards.ById[n].name end end
	end
end
print("EXPLORE " .. enc({ sites = sites, cards = cards, names = names }))
