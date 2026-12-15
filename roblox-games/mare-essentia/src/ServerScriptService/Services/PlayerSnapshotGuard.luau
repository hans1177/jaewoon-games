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

-- Run every industry settlement on this same authoritative snapshot. Generic
-- stale/replay and tavern checks remain in force; no auxiliary datastore.
function Guard.industryDecision(stateService: any, services: any, previous: any, _savedCampaign: string?, data: any,
	saveStamp: string?, industryWrite: any?, decision: string, _farmRestart: boolean?): string
	if decision == "stale" then return "stale" end
	local workshopAction = industryWrite and industryWrite.workshopAction
	local campaignChanged = stateService.campaignKey(previous) ~= data.campaignId
	local w = services.WorkshopOperator
	if not (campaignChanged and not workshopAction and data.workshopOperator == nil) then
		local check = w.writeDecision(previous, workshopAction and workshopAction.expected, data, workshopAction and workshopAction.operation)
		if check == "stale" or (decision == "replay" and workshopAction and check ~= "replay") then return "stale" end
		if check == "replay" then return "replay" end
	end
	if decision == "replay" then return "replay" end
	if type(previous) == "table" and previous.workshopOperator ~= nil and MarketOperator.stamp(previous) ~= saveStamp then
		return "stale"
	end
	return decision
end

function Guard.hasUnfinishedReceipt(session: any): boolean
	local state = session.state
	return not not (session.pendingTavernKitchen or session.pendingMarketOperator or session.pendingFirstResearchSettlement or session.supplyBusy or session.pendingSupplyStart
		or (state and (state._tavernKitchenInvalid or state._firstSupplyInvalid or (state.municipalSale and state.municipalSale.stage == "reserved"))))
end

return Guard
