-- 생활 자료(조업·사냥·요리 개발·공방·농사) → data/life.json. 값·조건은 원판 그대로.
local F = require("./LifeFish")
local H = require("./LifeHunt")
local M = require("./LifeMastery")
local R = require("./RecipeLab")
local C = require("./FarmCultivationPrograms")
local P = require("./ProductionChains")
local Ports = require("./Ports")
local Cards = require("./KnowledgeCards")
local Cult = require("./CultureRegions")
local W = require("./WorkshopCatalog")
--@@ENC@@
local D = { Ports = Ports, Cards = Cards, ProductionChains = P }
local ports = {}
for id, p in Ports.Ports do
	local g, common, rare = H.groundFor(p.lat or 0, p.lon or 0, id)
	local s, kinds, good, chance = F.seaFor(p.lat or 0, p.lon or 0)
	local farm = false
	for _, gid in p.produces do if P.ClassOf[gid] == "farm" then farm = true end end
	local of = Cult.ofPort or Cult.regionOfPort
	ports[id] = { ground = g, common = common, rare = rare, sea = s, kinds = kinds, good = good, chance = chance, farm = farm or nil, culture = of and of(Ports.Ports, id) or nil }
end
local tags, meats = {}, {}
for id in Ports.Goods do local t = R.tagsOf(id); if t then tags[id] = t end end
for id in H.Species do local t = R.tagsOf("game:" .. id); if t then meats["game:" .. id] = t end end
local work = {}
for _, id in W.recipeIds(D) do table.insert(work, W.get(D, id)) end
local tests = {}
local pool = { "fish", "milk", "cheese", "salt", "olive_oil", "wine", "rice", "pepper", "game:deer", "game:bear", "sugar", "cocoa" }
for i, a in pool do for j, b in pool do if j > i then for _, m in { "boil", "roast" } do
	local ok, x, line = R.evaluate({ a, b }, m)
	table.insert(tests, { ings = { a, b }, method = m, ok = ok, r = x, name = ok and R.nameFor({ a, b }, m, b, Ports.Goods) or nil, key = R.keyOf({ a, b }, m) })
end end end end
local schools, spawns = {}, {}
for _, s in { 1, 77, 12345, 987654 } do schools[tostring(s)] = F.schools(s); spawns[tostring(s)] = H.spawnList(s, { "deer", "boar", "quail" }, { "wolf", "bear" }) end
local program = {}
for id, x in C.operations do program[id] = { good = x.goodId, title = x.title, cards = x.cards, days = x.requiredDays, qty = x.outputQty, port = x.portId, site = x.originSite, orchard = x.orchard, care = x.minCareDays or 1, grow = x.growDays or 2, after = x.afterCareDays or 1 } end
local extra = {}
for _, id in { "study_london_wool_cloth_1517", "study_amsterdam_milk_cheese_local", "bot_busan_paddy_specimen", "bot_busan_paddy_cultivation" } do
	local c = Cards.ById[id]
	if c then extra[id] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame } end
end
for _, r in work do local c = Cards.ById[r.cardId]; extra[r.cardId] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame } end
print("LIFE " .. enc({ ports = ports, species = H.Species, hunt = { duration = H.DURATION, per_day = H.PER_DAY, min = H.MIN_SECONDS_PER_KILL }, fish = { duration = F.DURATION, per_day = F.PER_DAY, min = F.MIN_SECONDS_PER_HAUL },
	ranks = M.RANKS, tags = tags, meats = meats, methods = R.METHODS, bases = R.BASES, legends = R.LEGENDS, special = R.SPECIAL, palate = R.PALATE, workshop = work, programs = program, cards = extra,
	test = { cook = tests, schools = schools, spawns = spawns } }))
