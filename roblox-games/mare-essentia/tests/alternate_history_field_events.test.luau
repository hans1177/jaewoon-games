local More = require("./Shared/AlternateHistoryFieldEvents")
local First = require("./Shared/AlternateHistoryEvents")
local Ports = require("./Shared/Ports")
local checks = 0

local function check(ok, message)
	assert(ok, message)
	checks += 1
end

local definitions = {}
for _, d in ipairs(First) do definitions[d.id] = d end
for _, d in ipairs(More) do
	check(not definitions[d.id], "no duplicate case " .. d.id)
	definitions[d.id] = d
	check(#d.choices == 2 and d.choices[1].id ~= d.choices[2].id, "two distinct branches")
	check(d.cooldownDays >= d.durationDays and type(d.origin) == "string", "duration and scene")
	for good in pairs(d.supplyGoods or {}) do check(Ports.Goods[good] ~= nil, "actual game good: " .. good) end
end
check(#More == 12, "all follow-up episodes")

local town = { id = "a", stage = 3, coastal = true, migIn = 1, migOut = 0,
	stock = {}, dem = {}, out = {}, produces = {}, tech = { craft = 1.4 }, civTech = {} }
local w, ctx = { day = 140, towns = { a = town } }, {}

local function begin(id)
	local entry = definitions[id]
	local fingerprint, baseline = entry.detect(w, town.id, town, ctx)
	return if fingerprint then { eventId = id, portId = town.id, fingerprint = fingerprint, baseline = baseline } else nil
end

local function checkEnd(a, expected)
	local out = definitions[a.eventId].resolve(w, town.id, town, ctx, a)
	check((out and out.code) == expected, a.eventId .. " did not resolve as " .. tostring(expected))
end

do
	local id = "fish_left_bay"
	town.produces.fish, town.stock.fish, town.dem.fish, town.out.fish = true, 3, 1, 0.65
	local a = assert(begin(id))
	town.stock.fish = 10
	checkEnd(a, "fish_market_restocked")
	town.out.fish = 0.90
	checkEnd(a, "fish_landings_recovered")
	town.out.fish = 0 / 0
	check(begin(id) == nil, "invalid fishing observation")
end

do
	local id = "first_unfamiliar_harvest"
	town.stock.maize, town.dem.maize, town.out.maize, town.produces.maize = 8, 1, 0.78, true
	check(begin(id) == nil, "no early harvest from unadopted method")
	town.civTech.scientific_farming = true
	local a = assert(begin(id))
	town.stock.maize = 15
	checkEnd(a, nil)
	town.out.maize = 0.98
	checkEnd(a, "harvest_observed")
	town.produces.maize = nil
	checkEnd(a, nil)
end

do
	local id = "empty_ore_shift"
	town.stock.copper, town.dem.copper, town.out.copper, town.produces.copper = 3, 1, 0.55, true
	check(begin(id) == nil, "no missing shift claim without actual city outflow")
	town.migOut = 3
	local a = assert(begin(id))
	town.stock.coal, town.stock.copper = 200, 10
	checkEnd(a, nil)
	town.stock.copper = 11
	checkEnd(a, "ore_market_restocked")
	town.out.copper = 1.1
	checkEnd(a, "mine_output_recovered")
end

do
	local id = "missing_workshop_colour"
	town.produces.p_dye, town.stock.indigo, town.dem.indigo = true, 3, 1
	town.dem.p_dye, town.out.p_dye, town.tech.craft = 1, 0.5, 0.8
	check(begin(id) == nil, "requires existing productive skill")
	town.tech.craft = 1.4
	local a = assert(begin(id))
	town.stock.indigo = 10
	checkEnd(a, "dye_stock_recovered")
	town.out.p_dye = 1
	checkEnd(a, "dye_output_recovered")
end

for _, id in ipairs({
	"old_market_below_coast", "bilingual_receipts", "winter_without_lighthouse", "unlabelled_specimens",
	"two_mountain_boundary_stones", "courtroom_books", "mountaintop_calendar", "forest_path_bell",
}) do
	local d = definitions[id]
	check(d.reference.cardId ~= nil and d.blockedBy ~= nil, id .. ": existing reference with the separate blocker")
	check(begin(id) == nil, id .. ": existing reference must not count as case trigger")
	check(d.resolve(w, town.id, town, ctx, {}) == nil, id .. ": no assumption of resolution")
end

print(string.format("alternate history field events: %d checks passed", checks))

return checks
