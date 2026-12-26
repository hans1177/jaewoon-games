-- 해상 도감 데이터 추출(로블록스 SeaCards.luau·KnowledgeCards.luau 원본 → data/sea_cards.json). parity.py 가 실행.
local SeaCards = require("./SeaCards")
local Cards = require("./KnowledgeCards")
--@@ENC@@
local out = { rows = {}, cards = {} }
local function card(id)
	local c = Cards.ById[id]
	if c then out.cards[id] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame } end
end
for i, r in SeaCards.Rows do
	out.rows[i] = { id = r.id, box = r.box, event = r.event, chance = r.chance }
	card(r.id)
end
card("geo_gulfstream")
print("SEACARDS " .. enc(out))
