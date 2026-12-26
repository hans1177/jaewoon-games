-- 바다 전설(보스 19 · 이야기 · 단계별 공격) → data/bosses.json. 값·문장은 원판 Bosses.luau 그대로.
local B = require("./Bosses")
local Cards = require("./KnowledgeCards")
local Combat = require("./Combat")
--@@ENC@@
local cards, routes = {}, {}
for _, b in B.Bosses do
	local c = Cards.ById[b.cardId]
	if c then cards[b.cardId] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame } end
end
local ps = { "bergen", "copenhagen", "gothenburg", "edinburgh", "london", "oslo" }
for i, a in ps do for j, b in ps do if j > i and B.isKrakenEncounterRoute(a, b) then table.insert(routes, a .. ">" .. b) end end end
print("BOSSES " .. enc({ bosses = B.Bosses, stories = B.Stories, patterns = B.Patterns, cards = cards, sim = Combat.SIM, kraken = routes }))
