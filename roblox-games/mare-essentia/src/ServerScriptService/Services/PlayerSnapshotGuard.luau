--!nonstrict
-- The returned decision is evaluated against the current record INSIDE Core's
-- original UpdateAsync. Keep all three independent receipts authoritative.
local Guard = {}
local MarketOperator = require(script.Parent.MarketOperator)

function Guard.decide(D: any, stateService: any, previous: any, savedCampaign: string?, data: any,
	claim: any?, research: any?, reservation: any?, marketStamp: string?, marketAction: boolean?): string
	local decision = stateService.royalWriteDecision(previous, savedCampaign, data, claim)
	if decision ~= "write" then return if decision == "replay" then "replay" else "stale" end
	decision = D.FirstTechnologyResearch.writeDecision(previous, data, research)
	if decision ~= "write" then return if decision == "replay" then "replay" else "stale" end
	if MarketOperator.stamp(data) and MarketOperator.stamp(data) == MarketOperator.stamp(previous) then return "replay" end
	if MarketOperator.writeDecision(previous, marketStamp, data, marketAction, D.Ports) ~= "write" then return "stale" end
	if reservation then
		decision = D.FirstSupplyTransfer.reserveDecision(previous, data, reservation.expected, D.Ports)
		return if decision == "write" or decision == "replay" then decision else "stale"
	end
	return if D.FirstSupplyTransfer.regularWrite(previous, data, D.Ports) then "write" else "stale"
end

-- Same player key and account stamp as trading/other single-key settlements.
-- Normal saves may carry (never create or erase) a farm ledger.
function Guard.farmDecision(stateService, FarmOperations, previous, savedCampaign, data, expectedStamp, industry, reset)
	local active = if type(previous) == "table" then previous.farmOperator else nil
	local proposed = if type(data) == "table" then data.farmOperator else nil
	local action = industry and industry.farmAction
	local baseline = industry and industry.farmBaseline
	if active == nil and proposed == nil and not (action or baseline) then return "write" end
	local stamp = MarketOperator.stamp(previous)
	local incoming = MarketOperator.stamp(data)
	local replay = incoming ~= nil and incoming == stamp
	if not replay and expectedStamp ~= stamp then return "stale" end
	-- The existing NewGame confirmation is the only authority to replace a
	-- prior campaign. A regular save never discards a confirmed farm.
	if active and not proposed and not action and not baseline and type(reset) == "table"
		and savedCampaign == reset.from and stateService.campaignKey(previous) == reset.from
		and stateService.campaignKey(data) == reset.to and reset.from ~= reset.to
		and FarmOperations.restore(active) then return "write" end
	if replay and action and not FarmOperations.matches(active, action) then return "stale" end
	local result = FarmOperations.writeDecision(previous, data, action)
	return if result == "stale" or (result == "replay" and not replay) then "stale" else "write"
end

function Guard.hasUnfinishedReceipt(session: any): boolean
	local state = session.state
	return not not (session.pendingIndustry or session.pendingTavernKitchen or session.pendingMarketOperator or session.pendingFirstResearchSettlement or session.supplyBusy or session.pendingSupplyStart
		or (state and (state._farmOperatorInvalid or state._tavernKitchenInvalid or state._firstSupplyInvalid or (state.municipalSale and state.municipalSale.stage == "reserved"))))
end

return Guard
