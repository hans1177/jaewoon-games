local P = require("./Shared/FirstAdoptionSupply")
local M = require("./Shared/FirstSupplyTransfer")
local Ports = require("./Shared/Ports")
local TradeMath = require("./Shared/TradeMath")
local Trade = require("./Services/Trade")

local count = 0
local function check(ok, why)
	assert(ok, why)
	count += 1
end
local function id(n)
	return string.format("00000000-0000-0000-0000-%012x", n)
end
local port = "london"
local town = { id = port, stock = { timber = 4 }, dem = { timber = 2 }, price = { timber = 12 },
	treasury = 500, civTech = {} }
local node = { id = "dry_dock", resource = "timber" }
local absorb = function() return 20 end
local give = function(t, good, amount) t.stock[good] += amount end
check(not P.open(node, town, 10, absorb), "no scoped material procurement before actual adoption")
town.civTech.dry_dock = true
check(not P.open({ id = "dry_dock", resource = "iron" }, town, 10, absorb), "wrong adoption input never matches")
local supply = assert(P.open(node, town, 10, absorb))
check(supply.quantity == 12 and supply.opened == 10 and supply.expires == 40 and supply.delivered == 0, "original bounded 30-day quantity")
check(P.available(supply, town, 9, 1) == 0 and P.available(supply, town, 40, 1) == 0, "half-open date window")
check(P.available(supply, town, 10, 501) == 0, "no offer if authoritative cost exceeds real treasury")
local order = { opId = id(2), requestId = id(1), contractId = supply.id, portId = port, goodId = "timber", amount = 3, paid = 29, cost = 30 }
local alt = table.clone(order)
alt.goodId = "iron"
check(P.settle(supply, town, 11, alt, give) == "denied" and town.treasury == 500, "wrong commodity")
local ty, receipt = P.settle(supply, town, 11, order, give)
check(ty == "settled" and receipt.amount == 3 and town.stock.timber == 7 and town.treasury == 470 and supply.delivered == 3, "only authorized inventory and budget changed")
check(P.settle(supply, town, 91, order, give) == "replay" and town.treasury == 470 and supply.delivered == 3, "old authoritative receipt remains idempotent even after expiry")
alt = table.clone(order); alt.paid = 30
check(P.settle(supply, town, 15, alt, give) == "denied" and town.treasury == 470, "cannot mutate confirmed sale terms")
alt = table.clone(order); alt.opId, alt.amount = id(3), 10
check(P.settle(supply, town, 15, alt, give) == "denied" and town.stock.timber == 7, "no overflow into ordinary stock or allowance")
check(P.restore(supply, "dry_dock", port, 10, 48).delivered == 3, "world restore retains count and receipt")
local corrupted = table.clone(supply); corrupted.delivered += 1
check(P.restore(corrupted, "dry_dock", port, 10, 48) == nil, "world restore never backfills guessed successes")
town.stock.timber = 30
check(P.available(supply, town, 12, 1) == 0 and not P.open(node, town, 12, absorb), "demand disappears when underlying real stock recovers")

local state = { campaignId = id(50), day = 1, portId = port, cargo = { timber = 7 }, basis = { timber = 12 }, coins = 100, stats = {} }
local reserved = assert(M.reserve(state, order, id(1), id(2)))
check(state.cargo.timber == 7 and reserved.cargo.timber == 4 and reserved.coins == 100, "reserve only on staged snapshot; no early coins")
check(M.restore(reserved.municipalSale, Ports).stage == "reserved", "reconnect resumes exact escrow")
check(M.reserveDecision(state, reserved, nil, Ports) == "write" and M.reserveDecision(reserved, reserved, nil, Ports) == "replay", "retry initial durably saved reservation by op id")
check(not M.regularWrite(reserved, state, Ports) and not M.regularWrite(reserved, reserved, Ports), "ordinary save cannot erase or modify pending escrow")
check(M.finish(reserved, id(2), "pending", nil, Ports) == nil, "transport ambiguity cannot pay or refund")
check(M.finish(reserved, id(3), "settled", receipt, Ports) == nil, "receipt belonging to another reservation is rejected")
local changed = table.clone(receipt); changed.cost += 1
check(M.finish(reserved, id(2), "settled", changed, Ports) == nil, "unexpected price can't mint money")
local paid, stage = M.finish(reserved, id(2), "replay", receipt, Ports)
check(stage == "paid" and paid.coins == 129 and paid.cargo.timber == 4, "reconnect can pay only matched verified municipal debit")
check(M.finish(paid, id(2), "settled", receipt, Ports).coins == 129, "payout retry cannot pay twice")
check(not M.regularWrite(paid, state, Ports) and M.regularWrite(paid, paid, Ports), "stale personal snapshot cannot undo paid receipt")
local _, replayStage, prior = M.reserve(paid, order, id(1), id(51))
check(replayStage == "paid" and prior.paid == 29, "client action nonce remembers successful settlement")
local refunded, rejected = M.finish(reserved, id(2), "denied", nil, Ports)
check(rejected == "refunded" and refunded.coins == 100 and refunded.cargo.timber == 7 and refunded.basis.timber == 12, "definitive denial restores exact cargo and old average cost")
check(M.finish(refunded, id(2), "denied", nil, Ports).cargo.timber == 7, "refund replay stays exact")
state.stats.tradeFun = { rare = { timber = { qty = 6, untilDay = 9 } } }
check(M.reserve(state, order, id(1), id(2)) == nil, "do not use active rare lots as free normal cargo")
state.stats.tradeFun = nil

local embargo, ordinaryLimit, specialCap, gives = false, 0, 2, 0
local rateOne = function() return 1 end
local zero = function() return 0 end
local s = {
	Econ = {
		orderCap = function() return 20 end,
		limits = function() return { supply = 0, absorb = ordinaryLimit } end,
		firstSupplyLimit = function(_, queryPort, good, key, cost)
			return if queryPort == port and good == "timber" and key == supply.id and cost > 0 then specialCap else 0
		end,
		tariffPolicy = function() return { mult = 1, closed = embargo } end,
		marketFactor = rateOne,
		give = function(_, _, _, amount) gives += amount end,
	},
	State = { shipDef = function() return { trait = {} } end, removeCargo = function(st, good, n) st.cargo[good] -= n end, gainXp = zero },
	Harbor = { sellBonus = zero }, Perk = { sellBonus = zero, gainSpec = zero }, Order = { sellBonus = zero },
	Facility = { titleBonus = zero }, Build = { sellBonus = zero }, Knowledge = { goodsMult = rateOne }, History = { mult = rateOne },
}
local mkt = setmetatable({ value = 1 }, { __index = {
	get = function(m) return m.value end, eventMult = rateOne, set = function(m, _, _, n) m.value = n end,
} })
local svc = Trade({ Ports = Ports, TradeMath = TradeMath, Careers = { sellBonus = zero },
	Quests = { BattleChest = { creditTrade = function() return {} end } } }, s)
state.nationId, state.rep, state.careers = "england", {}, { trade = { level = 1 } }
local context = { market = mkt }
local payload = { firstSupplyId = supply.id, goodId = "timber", amount = 2 }
local quote = assert(svc.firstSupplyQuote(state, payload, context))
check(quote.cost == quote.paid and quote.amount == 2 and gives == 0 and state.coins == 100 and state.cargo.timber == 7
	and mkt.value == 1, "real reserved quote accepts genuine special slots at normal price but mutates nothing")
check(not svc.handlers.Sell(state, payload, context), "normal Sell rejects a dedicated token, never bypasses escrow")
check(not svc.handlers.Sell(state, { goodId = "timber", amount = 2 }, context), "ordinary market stays limited when no extra intake")
embargo = true
check(not svc.firstSupplyQuote(state, payload, context), "even reserved order cannot pass embargo")
embargo, specialCap = false, 1
check(not svc.firstSupplyQuote(state, payload, context), "reserved slot demand must be sufficient")
ordinaryLimit = 2
check(svc.handlers.Sell(state, { goodId = "timber", amount = 2 }, context) and gives == 2 and state.coins == 100 + quote.paid
	and state.cargo.timber == 5, "ordinary Sell still sets normal price, stock, and coins via the original path")
print(string.format("first adoption municipal supply: %d checks passed", count))

return count
