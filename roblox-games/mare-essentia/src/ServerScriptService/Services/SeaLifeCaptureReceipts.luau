--!nonstrict
-- Durable second-livelihood capture settlement. No encounter, permit, model or
-- cargo is inferred from the client. Same player snapshot as trade/land hunt.
local M = {}
local MAX_RECEIPTS = 2048
local function guid(v)
	return type(v) == "string" and #v == 36 and v:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end
local function key(v)
	return type(v) == "string" and #v > 0 and #v <= 64 and v:match("^[%w_%-]+$") ~= nil
end
local function digest(v)
	return type(v) == "string" and #v == 64 and v:match("^[0-9a-f]+$") ~= nil
end
local function validAssetId(v) return type(v) == "number" and v > 0 and v < math.huge and v % 1 == 0 end
local function nonnegative(v) return type(v) == "number" and v >= 0 and v < math.huge end
local function routeParts(D, route)
	if type(route) ~= "string" or #route > 128 then return nil end
	local from, to = route:match("^([%w_%-]+)>([%w_%-]+)$")
	if not from or not to or from == to or not D.Ports.Ports[from] or not D.Ports.Ports[to] then return nil end
	return from, to
end
local function row(D, raw, campaign)
	if type(raw) ~= "table" or not guid(campaign) or raw.campaignId ~= campaign or not guid(raw.opId)
		or not routeParts(D, raw.voyageRoute) or not key(raw.cardId) or raw.kind ~= "fish"
		or not key(raw.goodId) or not D.Ports.Goods[raw.goodId] or raw.quantity ~= 1 or raw.durable ~= true
		or type(raw.modelAssetKey) ~= "string" or not raw.modelAssetKey:match("^Animals/[%w_%-]+$")
		or not validAssetId(raw.assetId) or not digest(raw.sourceSha256) then return nil end
	return {campaignId=campaign, opId=raw.opId, voyageRoute=raw.voyageRoute, cardId=raw.cardId,
		kind="fish",goodId=raw.goodId,quantity=1,modelAssetKey=raw.modelAssetKey,assetId=raw.assetId,sourceSha256=raw.sourceSha256,durable=true}
end
local function equal(a,b)
	if not a or not b then return false end
	for _, k in {"campaignId","opId","voyageRoute","cardId","kind","goodId","quantity","modelAssetKey","assetId","sourceSha256","durable"} do
		if a[k] ~= b[k] then return false end
	end
	return true
end
function M.restore(D, raw, campaign)
	if raw == nil then return {} end
	if type(raw) ~= "table" then return nil end
	local out, count = {}, 0
	for opId, saved in raw do
		count += 1
		local canonical = row(D, saved, campaign)
		if count > MAX_RECEIPTS or not canonical or canonical.opId ~= opId then return nil end
		out[opId] = canonical
	end
	return out
end
local function ledger(D,snapshot)
	if type(snapshot) ~= "table" then return {} end
	return M.restore(D, type(snapshot.stats) == "table" and snapshot.stats.seaLifeCaptureReceipts or nil, snapshot.campaignId)
end
-- Explicit approval includes actual adult source proof, existing species-specific
-- cargo assignment, exact registration+permission. Neither ambient nor group aliases.
function M.approved(D, cardId)
	local approval = D.SeaLifeCaptureApprovals and D.SeaLifeCaptureApprovals[cardId]
	local entry = D.SeaLifeCaptureCatalog and D.SeaLifeCaptureCatalog.byId[cardId]
	local card = D.Cards and D.Cards.ById and D.Cards.ById[cardId]
	if not (approval and entry and card and card.field == "Zoology" and entry.taxonStatus == "species"
		and entry.captureClass == "large" and entry.requiredLifeStage == "adult" and approval.lifeStage == "adult"
		and approval.cardId == cardId and approval.nativeCaptureVerified == true and approval.usePermissionGranted == true) then return nil end
	local assetKey = entry.modelAssetKey or entry.candidateModelAssetKey
	local proof = assetKey and D.AnimalRegisteredProof and D.AnimalRegisteredProof[assetKey]
	if not (assetKey and assetKey ~= entry.ambientModelAssetKey and assetKey ~= "Animals/discovery_whale"
		and assetKey ~= "Animals/discovery_seagull" and approval.modelAssetKey == assetKey
		and validAssetId(approval.assetId) and D.AssetIds[assetKey] == approval.assetId
		and proof and proof.assetId == approval.assetId and proof.usePermissionGranted == true
		and digest(approval.sourceSha256) and proof.sourceSha256 == approval.sourceSha256
		and key(approval.goodId) and D.Ports.Goods[approval.goodId]
		and D.Ports.Goods[approval.goodId].captureOnly == true and D.Ports.Goods[approval.goodId].knowledgeId == cardId) then return nil end
	return approval
end
function M.prepare(D,S,state,plan)
	if type(plan) ~= "table" or state.campaignId ~= plan.campaignId or state.voyageRoute ~= plan.voyageRoute
		or state.pendingBattle or state.seaBoss or state.war or state._seaLifeCaptureReceiptsInvalid then return nil end
	local _,to=routeParts(D,plan.voyageRoute)
	if not to or state.portId ~= to or plan.kind ~= "fish" or plan.quantity ~= 1 then return nil end
	local approval=M.approved(D,plan.cardId)
	if not approval or plan.goodId ~= approval.goodId then return nil end
	local draft=table.clone(plan)
	draft.modelAssetKey,draft.assetId,draft.sourceSha256,draft.durable=approval.modelAssetKey,approval.assetId,approval.sourceSha256,true
	local entry=row(D,draft,state.campaignId)
	local old=ledger(D,state)
	if not entry or not old then return nil end
	if old[entry.opId] then return nil, if equal(old[entry.opId],entry) then old[entry.opId] else nil end
	local n=0; for _ in old do n+=1 end
	if n>=MAX_RECEIPTS or S.State.cargoUsed(state)+1>S.State.cargoCapacity(state) then return nil end
	local draftState=table.clone(state)
	draftState.stats,draftState.cargo,draftState.basis=table.clone(state.stats),table.clone(state.cargo),table.clone(state.basis)
	local qty, paid=draftState.cargo[entry.goodId] or 0,draftState.basis[entry.goodId] or 0
	if not nonnegative(qty) or qty % 1 ~= 0 or not nonnegative(paid) then return nil end
	draftState.cargo[entry.goodId]=qty+1
	draftState.basis[entry.goodId]=paid*qty/(qty+1)
	-- Transient draft evidence, not part of the historical receipt schema. Prior
	-- durable cargo may differ because normal unsaved trade is in the same snapshot.
	entry.beforeQty,entry.beforeBasis=qty,paid
	entry.expectedQty,entry.expectedBasis=draftState.cargo[entry.goodId],draftState.basis[entry.goodId]
	table.freeze(entry)
	old[entry.opId]=entry
	draftState.stats.seaLifeCaptureReceipts=old
	return S.State.serialize(draftState),entry
end
function M.writeDecision(D,previous,data,stamp,entry,reset)
	local old,new=ledger(D,previous),ledger(D,data)
	if not old or not new then return "stale" end
	if not next(old) and not next(new) and not entry then return "write" end
	local campaign=type(previous)=="table" and previous.campaignId
	if campaign ~= data.campaignId then
		return if type(reset)=="table" and reset.from==campaign and reset.to==data.campaignId and not next(new) and not entry then "write" else "stale"
	end
	if entry and old[entry.opId] then return if equal(old[entry.opId],entry) then "replay" else "stale" end
	if type(previous)~="table" or stamp==nil or previous.marketSaveStamp~=stamp then return "stale" end
	if entry then
		local approval=M.approved(D,entry.cardId)
		if not row(D,entry,data.campaignId) or not approval or approval.modelAssetKey~=entry.modelAssetKey
			or approval.assetId~=entry.assetId or approval.sourceSha256~=entry.sourceSha256 or approval.goodId~=entry.goodId then return "stale" end
		if not nonnegative(entry.beforeQty) or entry.beforeQty % 1 ~= 0 or not nonnegative(entry.beforeBasis)
			or entry.expectedQty ~= entry.beforeQty + 1 or entry.expectedBasis ~= entry.beforeBasis * entry.beforeQty / entry.expectedQty
			or type(data.cargo) ~= "table" or data.cargo[entry.goodId] ~= entry.expectedQty
			or type(data.basis) ~= "table" or data.basis[entry.goodId] ~= entry.expectedBasis then return "stale" end
	end
	for op,r in old do if not equal(r,new[op]) then return "stale" end end
	for op,r in new do if not old[op] and (not entry or op~=entry.opId or not equal(r,entry)) then return "stale" end end
	if entry and not equal(new[entry.opId],entry) then return "stale" end
	return "write"
end
function M.confirm(D,snapshot,entry)
	local rows=ledger(D,snapshot)
	return rows and entry and equal(rows[entry.opId],entry) and rows[entry.opId] or nil
end
return M
