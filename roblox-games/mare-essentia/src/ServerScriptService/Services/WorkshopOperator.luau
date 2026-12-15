--!nonstrict
-- Personal civilian workshop. It is not the late InductionWorkshop, a Farm
-- holding, a trade outlet, or a source of newly mined goods.
local M = {}
local FIRST, BUYER, QUEST = "london", "amsterdam", "workshop_first_cloth_delivery"
local MAX_SEQ, MAX_XP = 1000000, 10000
local XP_FOR_SLOT = table.freeze({ 0, 3, 7, 12, 20 })
-- These slots consume already lawful cargo. A future slot still needs a real
-- workshop venue at that port; a resource/farm/mine alone cannot grant one.
local BASE_RECIPE = table.freeze({ london = "london", amsterdam = "amsterdam", busan = "busan", hull = "london", edinburgh = "london" })
local ACTIONS = table.freeze({ WorkshopPermitStart = true, WorkshopProcess = true, WorkshopDeliver = true, WorkshopOpen = true })
M.questId, M.actions = QUEST, ACTIONS
-- Each recipe/venue needs its own early local research source. These are
-- exact integration slots, not claims those source cards are already live.
local RESEARCH = table.freeze({
	london = table.freeze({ cardId = "study_london_wool_cloth_1517", recipeId = "farm_wool_cloth", venueId = "workshop:london:local_textile" }),
	amsterdam = table.freeze({ cardId = "study_amsterdam_milk_cheese_local", recipeId = "farm_milk_cheese", venueId = "workshop:amsterdam:local_dairy" }),
	busan = table.freeze({ cardId = "study_busan_ginseng_preparation_local", recipeId = "farm_ginseng_apothecary", venueId = "workshop:busan:local_apothecary" }),
	hull = table.freeze({ cardId = "study_hull_wool_cloth_local", recipeId = "farm_wool_cloth", venueId = "workshop:hull:local_textile" }),
	edinburgh = table.freeze({ cardId = "study_edinburgh_wool_cloth_local", recipeId = "farm_wool_cloth", venueId = "workshop:edinburgh:local_textile" }),
})
M.researchRequirements = RESEARCH

local function int(x, lo, hi)
	return type(x) == "number" and x >= lo and x <= hi and x % 1 == 0
end

local function operationId(id)
	return type(id) == "string" and #id >= 16 and #id <= 64 and id:match("^[%w_%-]+$") ~= nil
end

local function slots(xp)
	local n = 1
	for i, threshold in ipairs(XP_FOR_SLOT) do if xp >= threshold then n = i end end
	return n
end

local function count(map)
	local n = 0
	for _ in pairs(map) do n += 1 end
	return n
end

local function copyPorts(map)
	local out = {}
	for k in pairs(map) do out[k] = true end
	return out
end

local function recipeFor(D, portId)
	local from = BASE_RECIPE[portId]
	if not from then return nil end
	local port = D.Ports.Ports[portId]
	local orders = D.ProductionChains and D.ProductionChains.FarmOrders
	local recipe = orders and orders[from]
	if not port or type(port.produces) ~= "table" or not recipe
		or type(recipe.input) ~= "string" or type(recipe.output) ~= "string"
		or not table.find(port.produces, recipe.input) or recipe.input == recipe.output
		or not D.Ports.Goods[recipe.input] or not D.Ports.Goods[recipe.output]
		or not int(recipe.inputQty, 2, 20) or not int(recipe.fee, 0, 1000) then
		return nil
	end
	return recipe
end

local function trialSpec(D)
	local r = recipeFor(D, FIRST)
	if not r or r.id ~= "farm_wool_cloth" or r.input ~= "wool" or r.output ~= "p_cloth_wool"
		or r.inputQty ~= 2 or r.toPort ~= BUYER or D.ProductionChains.FarmDeliveryAmount ~= 2
		or not D.Ports.Ports[BUYER] then return nil end
	return r
end

-- This closed save schema never repairs a malformed shipment or a fabricated
-- permit into a usable one. The integrating snapshot loader must fail closed.
function M.record(raw, D)
	if type(raw) ~= "table" or raw.v ~= 1 or not int(raw.revision, 1, MAX_SEQ)
		or not operationId(raw.lastOperation) or not int(raw.xp, 0, MAX_XP) or type(raw.ports) ~= "table" then return nil end
	if not operationId(raw.firstResearchReceipt) then return nil end
	local out = { v = 1, revision = raw.revision, lastOperation = raw.lastOperation, stage = raw.stage, xp = raw.xp, ports = {}, firstResearchReceipt = raw.firstResearchReceipt }
	for k, v in pairs(raw.ports) do
		if type(k) ~= "string" or not BASE_RECIPE[k] or v ~= true or not D.Ports.Ports[k] then return nil end
		out.ports[k] = true
	end
	local n = count(out.ports)
	if raw.stage == "order" or raw.stage == "packed" then
		if n ~= 0 or raw.xp ~= 0 or raw.permitReceipt ~= nil then return nil end
		if raw.stage == "order" and (raw.revision ~= 1 or raw.lot ~= nil) then return nil end
		if raw.stage == "packed" and (raw.revision ~= 2 or raw.lot ~= 2) then return nil end
		out.lot = raw.lot
	elseif raw.stage == "licensed" then
		if raw.lot ~= nil or n < 1 or n > slots(raw.xp) or not out.ports[FIRST]
			or not operationId(raw.permitReceipt) or raw.revision < raw.xp + n + 2
			or (raw.revision == 3 and raw.permitReceipt ~= raw.lastOperation) then return nil end
		out.permitReceipt = raw.permitReceipt
	else
		return nil
	end
	return out
end

function M.reservedQuantity(state, D)
	-- Integrator adds this to State.cargoUsed exactly once. Trial cargo cannot
	-- be substituted by cloth bought in the market or sold to another buyer.
	local row = M.record(state.workshopOperator, D)
	return if row and row.stage == "packed" then row.lot else 0
end

function M.stamp(raw, D)
	if raw == nil then return "none" end
	local row = M.record(raw, D)
	if not row then return nil end
	local portIds = {}
	for portId in pairs(row.ports) do table.insert(portIds, portId) end
	table.sort(portIds)
	return table.concat({ tostring(row.revision), row.lastOperation, row.stage, tostring(row.xp),
		row.permitReceipt or "", row.firstResearchReceipt, tostring(row.lot or 0), table.concat(portIds, ",") }, "|")
end

-- Reuse Core's existing UpdateAsync on the same player key as cargo, coins
-- and basis. Only an exact op replay may settle a retry without a second debit.
function M.writeDecision(previous, expectedStamp, nextSnapshot, operation, D)
	local older = if type(previous) == "table" then previous.workshopOperator else nil
	local newer = if type(nextSnapshot) == "table" then nextSnapshot.workshopOperator else nil
	local before, after = M.stamp(older, D), M.stamp(newer, D)
	if not before or not after then return "stale" end
	if operation == nil then return if before == after then "write" else "stale" end
	if not operationId(operation) or not newer or newer.lastOperation ~= operation then return "stale" end
	if before == after and older and older.lastOperation == operation then return "replay" end
	if expectedStamp ~= before or newer.revision ~= (older and older.revision or 0) + 1 then return "stale" end
	return "write"
end

local function researchConfiguration(D, portId, recipe)
	local requirement = RESEARCH[portId]
	local card = requirement and D.Cards and D.Cards.ById and D.Cards.ById[requirement.cardId]
	if not recipe or not requirement or requirement.recipeId ~= recipe.id or not card
		or card.id ~= requirement.cardId or card.visitPort ~= portId or not int(card.fromYear, 1, 10000)
		or type(card.research) ~= "table" or card.research.studyOnly ~= true
		or type(card.research.reported) ~= "table" then return nil end
	return requirement, card
end

-- Read the actual individually committed report for this recipe and place.
-- A research origin in another port, a generic report flag, and a recipe
-- award from visiting/trading cannot replace the scholar venue receipt.
local function verifiedResearch(D, state, portId, recipe, ctx)
	local req, card = researchConfiguration(D, portId, recipe)
	if not req or type(state.campaignId) ~= "string" or #state.campaignId == 0 or type(ctx) ~= "table"
		or type(ctx.localRecipeResearchEvidence) ~= "function" or not state.discovered or state.discovered[req.cardId] ~= true
		or not state.reported or state.reported[req.cardId] ~= true then return nil end
	local origin = state.cardOrigins and state.cardOrigins[req.cardId]
	if type(origin) ~= "table" or origin.method ~= "research" or origin.portId ~= portId
		or not int(state.day, 0, MAX_SEQ) or not int(origin.day, 0, state.day)
		or not int(state.startYear, 1, 10000) or state.startYear + math.floor(origin.day / 365) < card.fromYear then return nil end
	local ev = ctx.localRecipeResearchEvidence(state, portId, req.recipeId, req.cardId, req.venueId)
	if type(ev) ~= "table" or ev.campaignId ~= state.campaignId or ev.committed ~= true
		or ev.reportMethod ~= "ReportKnowledge" or ev.reportPortId ~= portId or ev.reportFacility ~= "scholar"
		or ev.cardId ~= req.cardId or ev.recipeId ~= req.recipeId or ev.venueId ~= req.venueId
		or ev.studyDay ~= origin.day or not int(ev.reportDay, origin.day, state.day)
		or not operationId(ev.reportReceipt) then return nil end
	return ev.reportReceipt
end

function M.bind(D, S)
	local W = { handlers = {} }
	W.stamp = function(snapshot) return M.stamp(type(snapshot) == "table" and snapshot.workshopOperator or nil, D) end
	W.writeDecision = function(previous, expected, data, operation)
		return M.writeDecision(previous, expected, data, operation, D)
	end

	local function destinationOpen(state, to)
		local port = D.Ports.Ports[to]
		return port and D.PortEras.isOpen(to, S.State.year(state))
			and S.Sailing and S.Sailing.regionBlock and not S.Sailing.regionBlock(state, port)
	end

	local function commit(state, current, changes, receipt)
		local row = current and { v = 1, stage = current.stage, xp = current.xp, ports = copyPorts(current.ports),
			lot = current.lot, permitReceipt = current.permitReceipt, firstResearchReceipt = current.firstResearchReceipt } or { v = 1, stage = "order", xp = 0, ports = {} }
		for k, v in pairs(changes) do row[k] = v end
		if row.stage ~= "packed" then row.lot = nil end
		row.revision = (current and current.revision or 0) + 1
		row.lastOperation = receipt
		return M.record(row, D)
	end

	-- "ctx" is trusted server context, never the client payload. Normal
	-- production costs are charged only when the player asks to process.
	function W.apply(state, action, ctx)
		if type(ctx) ~= "table" or not operationId(ctx.operationId) or not ACTIONS[action] then
			return false, "공방 작업 기록을 확인할 수 없어요."
		end
		local receipt = ctx.operationId
		local current = M.record(state.workshopOperator, D)
		if state.workshopOperator ~= nil and not current then return false, "공방 장부를 확인할 수 없어요." end
		if current and current.lastOperation == receipt then return false, "이미 처리한 공방 작업이에요." end
		if current and current.revision >= MAX_SEQ then return false, "공방 장부 한도에 도달했어요." end
		local portId, year = state.portId, S.State.year(state)
		if not D.PortEras.isOpen(portId, year) then return false, "아직 이 항구를 방문할 수 없어요." end
		local trial = trialSpec(D)
		if action == "WorkshopPermitStart" then
			if current or portId ~= FIRST or not trial or not destinationOpen(state, BUYER) then
				return false, "런던에서 암스테르담행 첫 직조 주문을 확인해 주세요."
			end
			local study = verifiedResearch(D, state, FIRST, trial, ctx)
			if not study then return false, "런던 서재에서 양모 직조를 연구하고 보고한 뒤 첫 주문을 받아 주세요." end
			local nextRow = commit(state, nil, { firstResearchReceipt = study }, receipt)
			if not nextRow then return false, "공방 연구 기록을 확인할 수 없어요." end
			state.workshopOperator = nextRow
			return true, "공방 첫 주문을 받았어요. 교역으로 구한 양모로 런던에서 직물을 짜세요."
		end
		if not current then return false, "공방 첫 직조 주문이 아직 열리지 않았어요." end
		if action == "WorkshopDeliver" then
			if not trial or current.stage ~= "packed" or portId ~= BUYER then
				return false, "직접 짠 봉인 직물 두 상자를 암스테르담에 가져와 주세요."
			end
			local nextRow = commit(state, current, { stage = "licensed", permitReceipt = receipt, ports = { [FIRST] = true } }, receipt)
			if not nextRow then return false, "공방 납품 기록을 만들지 못했어요." end
			state.workshopOperator = nextRow
			return true, "암스테르담 주문처에 견본을 넘겼어요. 런던의 첫 공방을 열었어요.", QUEST
		end
		if action == "WorkshopOpen" then
			if current.stage ~= "licensed" or current.ports[portId] or count(current.ports) >= slots(current.xp)
				or not recipeFor(D, portId) or type(ctx.approvedVenue) ~= "function" or ctx.approvedVenue(portId) ~= true then
				return false, "실제 문을 연 공방 장소와 내 공방의 가공 실적이 더 필요해요."
			end
			if not verifiedResearch(D, state, portId, recipeFor(D, portId), ctx) then
				return false, "이 항구 서재에서 이 공방의 가공법을 연구하고 보고해 주세요."
			end
			local opened = copyPorts(current.ports); opened[portId] = true
			local nextRow = commit(state, current, { ports = opened }, receipt)
			if not nextRow then return false, "공방 지점을 열 수 없어요." end
			state.workshopOperator = nextRow
			return true, "이 항구에 내 공방을 열었어요."
		end
		-- Production output is either an exact sealed quest lot or normal
		-- cargo sellable through the ordinary market. This action never pays.
		local isTrial = current.stage == "order" and portId == FIRST
		local recipe
		if isTrial then recipe = trial elseif current.stage == "licensed" and current.ports[portId] then recipe = recipeFor(D, portId) end
		if not recipe then return false, "현재 항구에 처리할 공방 주문이 없어요." end
		local study = verifiedResearch(D, state, portId, recipe, ctx)
		if not study or (isTrial and study ~= current.firstResearchReceipt) then
			return false, "이 공방의 가공법을 같은 항구의 서재에서 연구·보고한 기록이 필요해요."
		end
		if isTrial and not destinationOpen(state, BUYER) then return false, "아직 주문 목적지로 갈 수 없어요." end
		local units, fee = if isTrial then 2 else 1, if isTrial then 0 else recipe.fee
		local input = units * recipe.inputQty
		local owned = state.cargo[recipe.input] or 0
		if not int(owned, input, 1000000) then return false, "가공에 쓸 실제 화물 원료를 확보해 주세요." end
		if not int(state.coins, fee, 1000000000000) then return false, "가공비가 부족해요." end
		if S.State.cargoUsed(state) - input + units > S.State.cargoCapacity(state) then return false, "화물칸이 부족해요." end
		local nextRow = commit(state, current, if isTrial then { stage = "packed", lot = units }
			else { xp = math.min(MAX_XP, current.xp + 1) }, receipt)
		if not nextRow then return false, "공방 가공 기록을 만들지 못했어요." end
		local subtotal = (state.basis[recipe.input] or D.Ports.Goods[recipe.input].basePrice) * input + fee
		local output = state.cargo[recipe.output] or 0
		local oldBasis = (state.basis[recipe.output] or 0) * output
		S.State.removeCargo(state, recipe.input, input)
		state.coins -= fee
		if not isTrial then
			state.cargo[recipe.output] = output + units
			state.basis[recipe.output] = (oldBasis + subtotal) / (output + units)
		end
		state.workshopOperator = nextRow
		return true, if isTrial then "직물 두 상자를 봉인했어요. 암스테르담 교역소의 주문처에 직접 납품하세요."
			else D.Ports.Goods[recipe.output].name .. " 1개를 화물에 실었어요."
	end

	for action in pairs(ACTIONS) do
		W.handlers[action] = function(state, _, ctx) return W.apply(state, action, ctx) end
	end

	function W.viewOf(state, ctx)
		local trial = trialSpec(D)
		if not trial then return nil end
		local row = M.record(state.workshopOperator, D)
		if state.workshopOperator ~= nil and not row then return nil end
		local stage = row and row.stage or "clue"
		local where = if stage == "packed" then BUYER else FIRST
		local titles = { clue = "런던 교역소에서 첫 견본 주문을 받으세요.", order = "화물에 실은 양모 4개로 런던에서 견본 직물을 짜세요.",
			packed = "봉인한 견본 두 상자를 암스테르담 교역소의 주문처에 넘기세요.", licensed = "견본 납품 완료. 런던 공방 개점." }
		local study = if state.portId == FIRST then verifiedResearch(D, state, FIRST, trial, ctx) else nil
		local origin = state.cardOrigins and state.cardOrigins[RESEARCH[FIRST].cardId]
		local studiedHere = state.portId == FIRST and origin and origin.portId == FIRST and origin.method == "research"
		local action
		if stage == "clue" and state.portId == FIRST and not study then
			titles.clue = "런던 서재에서 양모 직조를 연구하고 보고하세요."
		end
		if stage == "clue" and state.portId == FIRST and study and destinationOpen(state, BUYER) then action = "WorkshopPermitStart"
		elseif stage == "order" and state.portId == FIRST and destinationOpen(state, BUYER)
			and study == row.firstResearchReceipt and (state.cargo.wool or 0) >= 4 then action = "WorkshopProcess"
		elseif stage == "packed" and state.portId == BUYER then action = "WorkshopDeliver" end
		local localRecipe = row and row.ports[state.portId] and recipeFor(D, state.portId) or nil
		local recipe
		if localRecipe then
			local verified = verifiedResearch(D, state, state.portId, localRecipe, ctx) ~= nil
			recipe = { input = localRecipe.input, inputQty = localRecipe.inputQty, output = localRecipe.output,
				fee = localRecipe.fee, action = if verified then "WorkshopProcess" else nil,
				researchCardId = RESEARCH[state.portId].cardId, researchVerified = verified }
		end
		return { quest = { id = QUEST, name = "물길을 건넌 첫 직물", stage = stage, text = titles[stage],
			targetPortId = where, facility = if stage == "clue" and not study then "scholar" else "workshopOperator", action = action },
			initialResearch = { cardId = RESEARCH[FIRST].cardId, portId = FIRST, recipeId = trial.id, venueId = RESEARCH[FIRST].venueId,
				configured = researchConfiguration(D, FIRST, trial) ~= nil, verifiedHere = study ~= nil, studiedHere = studiedHere == true },
			xp = row and row.xp or 0, opened = row and count(row.ports) or 0,
			slotLimit = row and slots(row.xp) or 0, maximum = #XP_FOR_SLOT, personalRecipe = recipe,
			trialWool = if stage == "order" then math.min(4, state.cargo.wool or 0) else nil,
			reservedCargo = M.reservedQuantity(state, D) }
	end

	return W
end

return M
