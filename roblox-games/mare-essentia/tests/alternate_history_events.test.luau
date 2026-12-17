local Events = require("./Shared/AlternateHistoryEvents")

local byId = {}
local tests = 0

local function check(ok, name)
	assert(ok, name)
	tests += 1
end

for _, d in ipairs(Events) do
	check(not byId[d.id], "unique id " .. d.id)
	byId[d.id] = d
	check(type(d.origin) == "string" and type(d.route) == "string" and #d.choices == 2, "location and choices")
	check(d.cooldownDays >= d.durationDays and d.durationDays >= 30, "in-game pacing")
	check(d.choices[1].id ~= d.choices[2].id, "not duplicate choices")
end
check(#Events == 12, "all first 12 approved cases")

local function pair()
	local city = { id = "a", country = "a_nation", stage = 3, coastal = true, pop = 10000,
		stock = {}, dem = {}, out = {}, cov = {}, produces = {}, civTech = {}, neighbors = { { id = "b", d = 30 } },
		tradeIn = 10, tradeOut = 10, gdp = 100, prosperity = 1.1, housingRatio = 1.0, migIn = 0, migOut = 0 }
	local other = { id = "b", country = "b_nation", stage = 3, coastal = true, pop = 12000,
		stock = {}, dem = {}, out = {}, cov = {}, produces = {}, civTech = {}, neighbors = { { id = "a", d = 30 } },
		tradeIn = 10, tradeOut = 10, gdp = 100, prosperity = 1.1, housingRatio = 1.0, migIn = 0, migOut = 0 }
	local w = { day = 500, startYear = 1700, towns = { a = city, b = other },
		nations = { day = 500, owner = {}, liege = {}, ports = { a = {}, b = {} }, states = {
			a_nation = { regime = "merchant_republic", pacts = {} }, b_nation = { regime = "absolute", pacts = {} },
		} } }
	return w, city, other
end

local function arc(def, w, town, ctx)
	local fingerprint, baseline = def.detect(w, town.id, town, ctx or {})
	if fingerprint then return { eventId = def.id, portId = town.id, fingerprint = fingerprint, baseline = baseline, started = w.day } end
	return nil
end

local function resolution(def, w, t, a, expected, ctx)
	local out = def.resolve(w, t.id, t, ctx or {}, a)
	check((out and out.code) == expected, def.id .. ": " .. tostring(expected))
end

do
	local def = byId.silver_confidence
	local w, t = pair()
	t.produces.p_silver_coin, t.stock.silver, t.dem.silver, t.out.p_silver_coin = true, 6, 1, 0
	local a = assert(arc(def, w, t))
	t.stock.silver = 12
	resolution(def, w, t, a, nil)
	t.out.p_silver_coin = 1
	resolution(def, w, t, a, "silver_supply_recovered")
	check(t.stock.silver == 12 and t.out.p_silver_coin == 1, "silver observes without writing")
end

do
	local def = byId.workshop_exodus
	local w, t, b = pair()
	t.produces.p_glass, t.stock.coal, t.dem.coal, t.out.p_glass, t.migOut = true, 5, 1, 2, 6
	b.produces.p_glass, b.stock.coal, b.dem.coal, b.migIn = true, 20, 1, 6
	local a = assert(arc(def, w, t))
	check(a.fingerprint == "b" and def.supplyGoods.coal, "closest actual glass workshop")
	resolution(def, w, t, a, nil)
	b.out.p_glass = 1
	resolution(def, w, t, a, "neighbor_workshops_available")
	t.stock.coal = 12
	resolution(def, w, t, a, "kilns_recovered")
end

do
	local def = byId.dock_bottleneck
	local w, t, b = pair()
	t.cov.dock, t.stock.rice, t.dem.rice, t.out.rice = 0.81, 3, 1, 0.1
	t.stock.maize, t.dem.maize, t.out.maize = 2, 1, 0.1
	b.cov.dock, b.stock.rice, b.dem.rice = 1.0, 13, 1
	check(assert(arc(def, w, t)).baseline == nil, "foreign town cannot be named a same-jurisdiction relay")
	w.nations.owner.b = "a_nation"
	local a = assert(arc(def, w, t))
	check(def.supplyGoods.rice and def.supplyGoods.maize and not def.supplyGoods.grain, "only registered market food")
	check(a.fingerprint == "rice" and a.baseline == "b", "selected crop and valid relay")
	t.stock.grain, t.stock.maize = 999, 999
	resolution(def, w, t, a, nil)
	t.stock.rice = 8
	resolution(def, w, t, a, "food_supply_recovered")
	t.stock.rice, t.cov.dock = 5, 0.97
	resolution(def, w, t, a, "dock_recovered")
	t.stock.rice = 0 / 0
	check(arc(def, w, t) == nil, "invalid commodity data cannot enter")
end

do
	local def = byId.border_market_union
	local w, t, b = pair()
	local a = assert(arc(def, w, t))
	check(arc(def, w, b) == nil, "one canonical direction for a pair")
	local A, B = w.nations.states.a_nation, w.nations.states.b_nation
	A.pacts.b_nation = { kind = "trade", untilDay = 550 }
	resolution(def, w, t, a, nil)
	B.pacts.a_nation = { kind = "trade", untilDay = 548 }
	resolution(def, w, t, a, nil)
	B.pacts.a_nation.untilDay = 550
	resolution(def, w, t, a, "bilateral_trade_pact")
	w.nations.day = 550
	resolution(def, w, t, a, nil)
	w.nations.day, A.war = 520, { foe = "b_nation" }
	resolution(def, w, t, a, nil)
	A.war, w.nations.owner.b = nil, "a_nation"
	resolution(def, w, t, a, nil)
end

do
	local def = byId.vassal_petition
	local w, t = pair()
	w.nations.ports.a.unrest = 0.5
	check(arc(def, w, t) == nil, "ordinary city is not a vassal")
	w.nations.liege.a_nation = "b_nation"
	w.nations.states.a_nation = nil
	local a = assert(arc(def, w, t))
	w.nations.liege.a_nation = nil
	resolution(def, w, t, a, nil)
	w.nations.states.a_nation = { regime = "absolute" }
	resolution(def, w, t, a, "new_native_government")
end

do
	local def = byId.world_expo_bid
	local w, t = pair()
	check(arc(def, w, t) == nil, "no assumed world expo")
	w.worldExpo = { cycle = 1 }
	local view = { state = "open", hostId = "a", atHost = true, offers = {} }
	local ctx = { worldExpoView = function() return view end }
	local a = assert(arc(def, w, t, ctx))
	view.offers = { { arrived = true, originId = "a" } }
	resolution(def, w, t, a, nil, ctx)
	view.offers[1].originId = "b"
	resolution(def, w, t, a, "delegation_arrived", ctx)
	view.hostId = "b"
	resolution(def, w, t, a, nil, ctx)
	view.hostId, view.state = "a", "closed"
	resolution(def, w, t, a, "exhibition_closed", ctx)
	w.worldExpo.cycle = 2
	resolution(def, w, t, a, nil, ctx)
end

do
	local def = byId.apprentice_petition
	local w, t = pair()
	t.cov.school, t.cov.workshop = 0.72, 0.80
	check(arc(def, w, t) == nil, "no school policy means no petition")
	t.civTech.public_schools = true
	local a = assert(arc(def, w, t))
	t.cov.school = 0.97
	resolution(def, w, t, a, nil)
	t.cov.workshop = 0.95
	resolution(def, w, t, a, "training_capacity_recovered")
end

do
	local def = byId.newcomer_quarter
	local w, t = pair()
	t.migIn, t.migOut, t.housingRatio, t.cov.market = 12, 4, 0.86, 0.82
	local a = assert(arc(def, w, t))
	t.housingRatio = 0.98
	resolution(def, w, t, a, nil)
	t.cov.market = 0.97
	resolution(def, w, t, a, "market_and_housing_ready")
end

for _, id in ipairs({ "shared_channel_dispute", "divergent_observations", "two_book_editions", "wandering_troupe" }) do
	local def = byId[id]
	local w, t = pair()
	check(type(def.blockedBy) == "string" and arc(def, w, t) == nil, id .. ": proof absent remains planned only")
	resolution(def, w, t, {}, nil)
end

print(string.format("alternate history events: %d checks passed", tests))

return tests
