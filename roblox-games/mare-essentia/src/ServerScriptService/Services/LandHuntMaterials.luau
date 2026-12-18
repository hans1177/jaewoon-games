--!nonstrict
-- Durable materials only: called with an immutable verified plan from LandHuntOperations.
-- No native encounter, permissions, reward from a client-supplied claim or study intake.
local M = {}
local MAX_RECEIPTS = 2048
local function id(v) return type(v) == "string" and #v == 36 and v:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil end
local function key(v) return type(v) == "string" and #v > 0 and #v <= 64 and v:match("^[%w_%-]+$") ~= nil end
local function goods(D, rows)
	if type(rows) ~= "table" or #rows < 1 or #rows > 3 then return nil end
	local out, seen = {}, {}
	for i, row in rows do
		local def = type(row) == "table" and D.Ports.Goods[row.goodId]
		if type(i) ~= "number" or i < 1 or i > #rows or i % 1 ~= 0 or not def or def.resourceKind ~= "animal"
			or seen[row.kind] or (row.kind ~= "meat" and row.kind ~= "hide" and row.kind ~= "fur")
			or (if row.kind == "fur" then row.goodId ~= "fur" else def.huntMaterial ~= row.kind)
			or type(row.units) ~= "number" or row.units < 1 or row.units > 3 or row.units % 1 ~= 0 then return nil end
		seen[row.kind] = true
		out[i] = { goodId = row.goodId, kind = row.kind, units = row.units }
	end
	return out
end
local function receipt(D, row, campaign)
	if type(row) ~= "table" or row.campaignId ~= campaign or not id(campaign) or not id(row.captureId)
		or not id(row.encounterId) or not id(row.offerId) or not key(row.portId) or not key(row.siteId)
		or not key(row.arenaId) or row.disposition ~= "materials" or row.durable ~= true then return nil end
	local list = goods(D, row.goods)
	if not list then return nil end
	return {campaignId = campaign, captureId = row.captureId, encounterId = row.encounterId,
		offerId = row.offerId, portId = row.portId, siteId = row.siteId, arenaId = row.arenaId,
		disposition = "materials", goods = list, durable = true}
end
local function equal(a, b)
	if not a or not b then return false end
	for _, k in {"campaignId","captureId","encounterId","offerId","portId","siteId","arenaId","disposition","durable"} do
		if a[k] ~= b[k] then return false end
	end
	if #a.goods ~= #b.goods then return false end
	for i, r in a.goods do
		local other = b.goods[i]
		if r.goodId ~= other.goodId or r.kind ~= other.kind or r.units ~= other.units then return false end
	end
	return true
end
function M.restore(D, raw, campaign)
	if raw == nil then return {} end
	if type(raw) ~= "table" then return nil end
	local out, count = {}, 0
	for captureId, row in raw do
		count += 1
		local canonical = receipt(D, row, campaign)
		if count > MAX_RECEIPTS or not canonical or captureId ~= canonical.captureId then return nil end
		out[captureId] = canonical
	end
	return out
end
local function ledger(D, snapshot)
	if type(snapshot) ~= "table" then return {} end
	return M.restore(D, type(snapshot.stats) == "table" and snapshot.stats.landHuntReceipts or nil, snapshot.campaignId)
end
function M.prepare(D, S, state, plan)
	if type(plan) ~= "table" or plan.disposition ~= "materials" or state.campaignId ~= plan.campaignId
		or state.portId ~= plan.portId or state.pendingBattle or state.war or state._landHuntReceiptsInvalid then return nil end
	local approval = D.LandHuntApprovals and D.LandHuntApprovals[plan.siteId]
	if not approval or approval.usePermissionGranted ~= true or approval.nativeArenaVerified ~= true
		or approval.nativeEncounterVerified ~= true or approval.arenaId ~= plan.arenaId
		or approval.cardId ~= plan.cardId or approval.species ~= plan.species then return nil end
	local data = table.clone(plan)
	data.durable = true -- candidate only; never delivered before the persistent write acknowledgement.
	local entry = receipt(D, data, state.campaignId)
	local approvedGoods = goods(D, approval.materials)
	if not entry or not approvedGoods then return nil end
	local canonical = table.clone(entry); canonical.goods = approvedGoods
	if not equal(entry, canonical) then return nil end
	local old = ledger(D, state)
	if not old then return nil end
	if old[entry.captureId] then return nil, if equal(old[entry.captureId], entry) then old[entry.captureId] else nil end
	local count, units = 0, 0
	for _ in old do count += 1 end
	for _, row in entry.goods do units += row.units end
	if count >= MAX_RECEIPTS or S.State.cargoUsed(state) + units > S.State.cargoCapacity(state) then return nil end
	local nextState = table.clone(state)
	nextState.stats, nextState.cargo, nextState.basis = table.clone(state.stats), table.clone(state.cargo), table.clone(state.basis)
	for _, row in entry.goods do
		local current = nextState.cargo[row.goodId] or 0
		nextState.cargo[row.goodId] = current + row.units
		nextState.basis[row.goodId] = (nextState.basis[row.goodId] or 0) * current / (current + row.units)
	end
	old[entry.captureId] = entry
	nextState.stats.landHuntReceipts = old
	return S.State.serialize(nextState), entry
end
-- Evaluate within the same player UpdateAsync. Old receipts cannot be erased or rewritten.
function M.writeDecision(D, previous, data, expectedStamp, entry, reset)
	local prior, nextLedger = ledger(D, previous), ledger(D, data)
	if not prior or not nextLedger then return "stale" end
	if not next(prior) and not next(nextLedger) and not entry then return "write" end
	local prevCampaign = type(previous) == "table" and previous.campaignId
	if prevCampaign ~= data.campaignId then
		return if type(reset) == "table" and reset.from == prevCampaign and reset.to == data.campaignId
			and not next(nextLedger) and not entry then "write" else "stale"
	end
	if entry and prior[entry.captureId] then return if equal(prior[entry.captureId], entry) then "replay" else "stale" end
	if type(previous) ~= "table" or previous.marketSaveStamp ~= expectedStamp or expectedStamp == nil then return "stale" end
	for captureId, row in prior do if not equal(row, nextLedger[captureId]) then return "stale" end end
	for captureId, row in nextLedger do
		if not prior[captureId] and (not entry or captureId ~= entry.captureId or not equal(row, entry)) then return "stale" end
	end
	if entry and not equal(nextLedger[entry.captureId], entry) then return "stale" end
	return "write"
end
function M.confirm(D, snapshot, entry)
	local rows = ledger(D, snapshot)
	return rows and entry and equal(rows[entry.captureId], entry) and rows[entry.captureId] or nil
end
return M
