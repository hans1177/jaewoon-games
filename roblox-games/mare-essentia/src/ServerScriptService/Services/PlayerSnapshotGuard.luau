--!nonstrict
-- The returned decision is evaluated against the current record INSIDE Core's
-- original UpdateAsync. Keep all three independent receipts authoritative.
local Guard = {}

function Guard.decide(D: any, stateService: any, previous: any, savedCampaign: string?, data: any,
	claim: any?, research: any?, reservation: any?): string
	local decision = stateService.royalWriteDecision(previous, savedCampaign, data, claim)
	if decision ~= "write" then return if decision == "replay" then "replay" else "stale" end
	decision = D.FirstTechnologyResearch.writeDecision(previous, data, research)
	if decision ~= "write" then return if decision == "replay" then "replay" else "stale" end
	if reservation then
		decision = D.FirstSupplyTransfer.reserveDecision(previous, data, reservation.expected, D.Ports)
		return if decision == "write" or decision == "replay" then decision else "stale"
	end
	return if D.FirstSupplyTransfer.regularWrite(previous, data, D.Ports) then "write" else "stale"
end

function Guard.hasUnfinishedReceipt(session: any): boolean
	local state = session.state
	return not not (session.pendingFirstResearchSettlement or session.supplyBusy or session.pendingSupplyStart
		or (state and (state._firstSupplyInvalid or (state.municipalSale and state.municipalSale.stage == "reserved"))))
end

return Guard
