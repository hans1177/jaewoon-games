--!nonstrict
local P = require("./Shared/Ports")
local Chains = require("./Shared/ProductionChains")
local E = require("./Shared/Economy")
local K = require("./Shared/KnowledgeTree")
local Cards = require("./Shared/KnowledgeCards")
local TF = require("./Shared/TradeFun")
local TradeMath = require("./Shared/TradeMath")
local Regions = require("./Shared/Regions")
local WorldArt = require("./Shared/CardArt")
local AssetIds = require("./Shared/AssetIds")
local w = E.newWorld({ seed = 181, year = 1650 })
local D: any = {
	Ports = P, ProductionChains = Chains, KnowledgeTree = K, Cards = Cards,
	Facilities = require("./Shared/Facilities"), Harbor = require("./Shared/Harbor"),
	Scholars = require("./Shared/Scholars"), AssetIds = table.clone(AssetIds), CardArt = table.clone(WorldArt),
	Economy = setmetatable({ newWorld = function() return w end }, { __index = E }),
	TradeMath = TradeMath, TradeFun = TF, Regions = Regions, Careers = { sellBonus = function() return 0 end },
	Quests = { ById = {}, BattleChest = { creditTrade = function() error("print must not be credited as a battle chest sale") end } },
}
local zero = function() return 0 end
local S: any = {
	Harbor = { level = function(s) return s.level end, sellBonus = zero, intel = zero },
	People = { goodsBonus = function() return 1 end, discBonus = zero },
	History = { mult = function() return 1 end },
	Order = { sellBonus = zero }, Build = { sellBonus = zero, researchBonus = zero }, Facility = { titleBonus = zero },
	Perk = { sellBonus = zero, gainSpec = function() end },
}
S.State = require("./Services/State")(D)
S.State.shipDef = function() return { trait = {} } end
S.State.cargoCapacity = function() return 100 end
S.State.gainXp = function() end
S.Econ = require("./Services/Econ")(D, S)
S.Knowledge = require("./Services/Knowledge")(D, S)
S.Trade = require("./Services/Trade")(D, S)
local Workshop = require("./Services/PrintWorkshop")(D, S)
local recipe = Chains.PrintWorkshop
local proof = Chains.goodId(recipe)
local at = w.towns.antwerp
local prints = S.Knowledge.handlers.PrintTrialSheet
local buy, sell, smuggle = S.Trade.handlers.Buy, S.Trade.handlers.Sell, S.Trade.handlers.Smuggle
local market = require("./Services/Market")(D, S).new()
local ctx = { market = market, rng = function() error("print should never reach the smuggling roll") end }
local n = 0
local function check(label, yes)
	assert(yes, label)
	n += 1
end

local function player()
	return { portId = "antwerp", level = 2, startYear = 1650, day = 0, nationId = "netherlands",
		coins = 30000, cargo = {}, basis = {}, harbor = { antwerp = 500 }, rep = { netherlands = 100, morocco = 100 }, reported = {},
		discovered = {}, careers = { trade = { level = 1 } }, stats = { permits = { agadir = true } } }
end
local function eligible()
	local s = player()
	s.reported.art_woodcut, s.reported.good_porcelain = true, true
	return s
end
local function payMaterials(s)
	s.portId = "agadir"
	local gumBefore = w.towns.agadir.stock.gum_arabic
	check("ordinary paid stock from upstream", buy(s, {goodId = "gum_arabic", amount = 1}, ctx))
	check("supplier lost exactly the shipped ingredient", w.towns.agadir.stock.gum_arabic == gumBefore - 1)
	s.portId = "antwerp"
	local linenBefore = at.stock.linen
	check("ordinary paid stock from local textile market", buy(s, {goodId = "linen", amount = 1}, ctx))
	check("local market lost exactly its linen", at.stock.linen == linenBefore - 1)
end

check("existing ink preparation material unchanged", table.find(Chains.ById.r_resin.inputs, "gum_arabic") ~= nil)
check("new proof known but excluded from ordinary industry and brand recipe lookup", P.Goods[proof].workshopOnly == true
	and Chains.ByGood[proof] == recipe and Chains.ById[recipe.id] == nil and not table.find(Chains.Recipes, recipe))
check("print keeps art discipline without a generic recipe entry", P.Goods[proof].discipline == "art")
for _, brand in Chains.Brands do
	local ingredient = P.Goods[Chains.goodId(Chains.ById[brand.recipe])]
	check("existing brand still inherits its processed discipline/" .. brand.id,
		ingredient and P.Goods[brand.id] and P.Goods[brand.id].discipline == ingredient.discipline)
end
check("real proof value uses no price multiplier", P.Goods[proof].basePrice == P.Goods.linen.basePrice + P.Goods.gum_arabic.basePrice)
check("manual catalogue references the real recipe and existing required art research",
	Chains.ManualByGood[proof] == recipe and P.Ports[recipe.portId] == P.Ports.antwerp
	and P.Goods[proof].knowledgeId == recipe.artReport and Cards.ById[recipe.artReport] ~= nil)
for id, p in P.Ports do
	check("no producer/" .. id, not table.find(p.produces, proof))
	check("exact participating market/" .. id, (table.find(p.demands, proof) ~= nil) == (id == "antwerp"))
end
check("all accepted craft evidence already officially recognized", K.understood(eligible(), recipe.artReport)
	and K.belongsToDiscipline(K.ById.good_porcelain, "crafts") and K.belongsToDiscipline(K.ById.relic_lacquer_box, "crafts")
	and K.belongsToDiscipline(K.ById.relic_ming_vase, "crafts"))
check("empty real market/never sell nonexistent stock", at.stock[proof] == 0
	and S.Econ.limits(player(), "antwerp", proof).supply == 0
	and S.Econ.limits(player(), "london", proof).supply == 0 and S.Econ.limits(player(), "london", proof).absorb == 0)
check("no free buy at zero real stock", not buy(player(), {goodId = proof, amount = 1}, ctx))
local absent = table.clone(E.snapshot(w))
absent.towns = table.clone(absent.towns)
local oldAntwerp = table.clone(absent.towns.antwerp)
absent.towns.antwerp = oldAntwerp
oldAntwerp.stock = table.clone(oldAntwerp.stock)
oldAntwerp.stock[proof] = nil
check("old world state stays empty and can restore", E.restoreWorld(absent).towns.antwerp.stock[proof] == 0)
check("ordinary sim never produces manually authorized proof", E.stepIndustries(at)[proof] == nil)
check("asset registered in actual source bindings", AssetIds["CardArt/" .. recipe.sampleCard] ~= nil and WorldArt.Art[recipe.sampleCard].image
	== "rbxassetid://" .. tostring(AssetIds["CardArt/" .. recipe.sampleCard]))

local s = player()
payMaterials(s)
local cost = s.basis.linen + s.basis.gum_arabic
local cash = s.coins
check("found is not reported", not prints(s, {artReport = "art_woodcut", amount = 20}) and s.cargo.linen == 1 and s.cargo.gum_arabic == 1 and s.coins == cash)
s.reported.art_woodcut = true
s.discovered.good_porcelain = true
check("independent reported craft proof required", not prints(s))
s.reported.good_porcelain = true
s.portId = "london"
check("wrong port fails and interface hidden", Workshop.viewOf(s) == nil and not prints(s))
s.portId = "antwerp"; s.level = 1
check("existing harbor development gate", not prints(s))
s.level = 2
s.pendingBattle = {}
check("cannot operate the workbench from active combat", not prints(s))
s.pendingBattle = nil
local artKey = "CardArt/" .. recipe.sampleCard
local actualArt = D.AssetIds[artKey]
D.AssetIds[artKey] = nil
check("missing approved artwork fails closed", Workshop.viewOf(s) == nil and not prints(s))
D.AssetIds[artKey] = actualArt + 1
check("art does not match the official source map fails closed", Workshop.viewOf(s) == nil and not prints(s))
D.AssetIds[artKey] = actualArt
local tabletop = D.AssetIds[recipe.tableKey]
D.AssetIds[recipe.tableKey] = nil
check("missing approved workbench fails closed", Workshop.viewOf(s) == nil and not prints(s))
D.AssetIds[recipe.tableKey] = tabletop

local missing = eligible()
missing.cargo.linen = 1
check("one missing ingredient never partially charges", not prints(missing) and missing.cargo.linen == 1 and missing.cargo[proof] == nil)
check("view lists actual inventory before clicking", Workshop.viewOf(s).ready and Workshop.viewOf(s).materials[1].have == 1)
check("exact one output despite supplied quantity", prints(s, {amount = 20, goodId = "silver"})
	and s.cargo[proof] == 1 and s.cargo.linen == nil and s.cargo.gum_arabic == nil)
check("no intermediate, coins, knowledge, or artificial market inflow", s.cargo.p_resin == nil and s.basis[proof] == cost and s.coins == cash
	and not s.reported[proof] and not s.discovered[proof] and not s.discovered[recipe.artReport]
	and not s.discovered[recipe.sampleCard] and at.stock[proof] == 0)
check("retry does not grant an extra copy", not prints(s) and s.cargo[proof] == 1)
payMaterials(s)
check("a held print stops an accidental replay even with another material set", not prints(s)
	and s.cargo[proof] == 1 and s.cargo.linen == 1 and s.cargo.gum_arabic == 1)
s.portId = "london"
check("no off-market imaginary trade", not sell(s, {goodId = proof, amount = 1}, ctx) and s.cargo[proof] == 1)
check("no backdoor via smuggling market", not smuggle(s, {goodId = proof, amount = 1}, ctx) and s.cargo[proof] == 1)
s.portId = "antwerp"
local beforeSell = s.coins
check("the print has no novelty multiplier", TF.sellBonus(s, P, Regions, "antwerp", proof, 1, 1000) == nil)
check("ordinary accepted market sale transfers one physical proof", sell(s, {goodId = proof, amount = 1}, ctx)
	and s.cargo[proof] == nil and at.stock[proof] == 1 and s.coins > beforeSell)
check("sale retry neither pays nor creates more stock", not sell(s, {goodId = proof, amount = 1}, ctx) and at.stock[proof] == 1)
check("real stock survives normal world snapshot", E.restoreWorld(E.snapshot(w)).towns.antwerp.stock[proof] == 1)
for i = 1, 10 do
	if S.Econ.limits(s, "antwerp", proof).supply > 0 then break end
	if not s.cargo.linen then payMaterials(s) end
	check("manual earned production/" .. i, prints(s))
	check("ordinary repeat sale into native market/" .. i, sell(s, {goodId = proof, amount = 1}, ctx))
end
local buyer = player()
local hadMoney, hadStock = buyer.coins, at.stock[proof]
check("unresearched collectors buy only made proofs via normal paid trade", buy(buyer, {goodId = proof, amount = 1}, ctx)
	and buyer.cargo[proof] == 1 and buyer.coins < hadMoney and at.stock[proof] == hadStock - 1)

-- The rare-cargo generator must not synthesize proof stock even when proof would be the only candidate.
local only = { Goods = { [proof] = P.Goods[proof] }, Ports = P.Ports }
for day = 0, 220, 12 do
	check("no rare proof at market cycle/" .. day, TF.rareLot(only, Regions, "goa", day) == nil)
end
print(("print_workshop: %d passed, 0 failed"):format(n))
