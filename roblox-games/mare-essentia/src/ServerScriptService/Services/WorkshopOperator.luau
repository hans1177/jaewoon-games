--!nonstrict
-- Personal civilian workshop. It is not the late InductionWorkshop, a Farm
-- holding, a trade outlet, or a source of newly mined goods.
local M = {}
local Catalog = require(script.Parent.WorkshopCatalog)
local ResearchProof = require(script.Parent.WorkshopResearchProof)
local FarmLedger=require(script.Parent.FarmOperations)
local FIRST, BUYER, QUEST = "london", "amsterdam", "workshop_first_cloth_delivery"
local MAX_SEQ, MAX_XP = 1000000, 10000
local MAX_BATCH = 5
local FARM_RECIPES=table.freeze({r_cloth_wool="wool",farm_milk_cheese="milk",r_rice_flour="rice",r_cornmeal="maize",r_coconut_oil="coconut",r_orange_preserve="orange",r_apple_preserve="apple"})
local XP_FOR_SLOT = table.freeze({ 0, 3, 7, 12, 20 })
local ACTIONS = table.freeze({ WorkshopPermitStart = true, WorkshopProcess = true, WorkshopDeliver = true, WorkshopOpen = true,
	WorkshopResearchStart = true, WorkshopResearchReport = true })
local RESEARCH = table.freeze({
	london = table.freeze({ cardId = "study_london_wool_cloth_1517", recipeId = "farm_wool_cloth", venueId = "workshop:london:local_textile" }),
})
M.questId, M.actions = QUEST, ACTIONS
-- Each recipe/venue needs its own early local research source. These are
-- exact integration slots, not claims those source cards are already live.
local RESEARCH = table.freeze({
	london = table.freeze({ cardId = "study_london_wool_cloth_1517", recipeId = "farm_wool_cloth", venueId = "workshop:london:local_textile" }),
	amsterdam = table.freeze({ cardId = "study_amsterdam_milk_cheese_local", recipeId = "farm_milk_cheese", venueId = "workshop:amsterdam:local_dairy" }),
	canton = table.freeze({ cardId = "study_canton_tea_sorting_local", recipeId = "r_tea_cure", venueId = "workshop:canton:local_tea" }),
	rouen=table.freeze({cardId="study_rouen_regional_workshop",recipeId="r_fish_cure",venueId="workshop:rouen:regional_first"}),
	copenhagen=table.freeze({cardId="study_copenhagen_regional_workshop",recipeId="r_amber_craft",venueId="workshop:copenhagen:regional_first"}),
	gothenburg=table.freeze({cardId="study_gothenburg_regional_workshop",recipeId="r_fish_cure",venueId="workshop:gothenburg:regional_first"}),
	stockholm=table.freeze({cardId="study_stockholm_regional_workshop",recipeId="r_fur_goods",venueId="workshop:stockholm:regional_first"}),
	venice=table.freeze({cardId="study_venice_regional_workshop",recipeId="r_fine_glass",venueId="workshop:venice:regional_first"}),
	istanbul=table.freeze({cardId="study_istanbul_regional_workshop",recipeId="r_spice_blend",venueId="workshop:istanbul:regional_first"}),
	zanzibar=table.freeze({cardId="study_zanzibar_regional_workshop",recipeId="r_spice_blend",venueId="workshop:zanzibar:regional_first"}),
	calicut=table.freeze({cardId="study_calicut_regional_workshop",recipeId="r_spice_blend",venueId="workshop:calicut:regional_first"}),
	nagasaki=table.freeze({cardId="study_nagasaki_regional_workshop",recipeId="r_silver_coin",venueId="workshop:nagasaki:regional_first"}),
	osaka=table.freeze({cardId="study_osaka_regional_workshop",recipeId="r_sake",venueId="workshop:osaka:regional_first"}),
	busan=table.freeze({cardId="study_busan_regional_workshop",recipeId="r_ginseng_medicine",venueId="workshop:busan:regional_first"}),
	veracruz=table.freeze({cardId="study_veracruz_regional_workshop",recipeId="r_tea_cure",venueId="workshop:veracruz:regional_first"}),
	havana=table.freeze({cardId="study_havana_regional_workshop",recipeId="r_fine_wood",venueId="workshop:havana:regional_first"}),
	seville=table.freeze({cardId="study_seville_regional_workshop",recipeId="r_spice_blend",venueId="workshop:seville:regional_first"}),
	lisbon=table.freeze({cardId="study_lisbon_regional_workshop",recipeId="r_spice_blend",venueId="workshop:lisbon:regional_first"}),
	hull = table.freeze({ cardId = "study_hull_wool_cloth_local", recipeId = "farm_wool_cloth", venueId = "workshop:hull:local_textile" }),
	edinburgh = table.freeze({ cardId = "study_edinburgh_wool_cloth_local", recipeId = "farm_wool_cloth", venueId = "workshop:edinburgh:local_textile" }),
})
M.researchRequirements = RESEARCH
local REGIONAL_FIRST = table.freeze({
	amsterdam=table.freeze({recipeId="farm_milk_cheese",input="milk",output="cheese",baseCardId="good_cheese",siteId="auto_goods_amsterdam_low"}),
	canton=table.freeze({recipeId="r_tea_cure",input="tea",output="p_tea_cure",baseCardId="good_tea",siteId="canton_tea"}),
	rouen=table.freeze({recipeId="r_fish_cure",input="fish",output="p_fish_cure",baseCardId="good_salt_trade",siteId="auto_goods_rouen_workshop",extra="salt"}),
	copenhagen=table.freeze({recipeId="r_amber_craft",input="amber",output="p_amber_craft",baseCardId="min_amber",siteId="copenhagen_shore"}),
	gothenburg=table.freeze({recipeId="r_fish_cure",input="fish",output="p_fish_cure",baseCardId="good_herring",siteId="auto_goods_gothenburg_low",extra="salt"}),
	stockholm=table.freeze({recipeId="r_fur_goods",input="fur",output="p_fur_goods",baseCardId="good_fur",siteId="auto_goods_stockholm_workshop"}),
	venice=table.freeze({recipeId="r_fine_glass",input="glass",output="p_fine_glass",baseCardId="chem_glass",siteId="venice_murano"}),
	istanbul=table.freeze({recipeId="r_spice_blend",input="saffron",output="p_spice_blend",baseCardId="site_spice_market",siteId="istanbul_bazaar"}),
	zanzibar=table.freeze({recipeId="r_spice_blend",input="cloves",output="p_spice_blend",baseCardId="bot_clove_tree",siteId="zanzibar_stone"}),
	calicut=table.freeze({recipeId="r_spice_blend",input="pepper",output="p_spice_blend",baseCardId="bot_pepper_vine",siteId="calicut_pepper"}),
	nagasaki=table.freeze({recipeId="r_silver_coin",input="silver",output="p_silver_coin",baseCardId="min_silver_ore",siteId="silver_mine"}),
	osaka=table.freeze({recipeId="r_sake",input="rice",output="p_sake",baseCardId="bot_osaka_rice_specimen",siteId="osaka_rice_paddy"}),
	busan=table.freeze({recipeId="r_ginseng_medicine",input="ginseng",output="p_ginseng_medicine",baseCardId="bot_ginseng_root",siteId="busan_waegwan"}),
	veracruz=table.freeze({recipeId="r_tea_cure",input="cocoa",output="p_tea_cure",baseCardId="good_cocoa",siteId="auto_goods_veracruz_workshop"}),
	havana=table.freeze({recipeId="r_fine_wood",input="mahogany",output="p_fine_wood",baseCardId="bot_mahogany",siteId="auto_goods_havana_workshop"}),
	seville=table.freeze({recipeId="r_spice_blend",input="pepper",output="p_spice_blend",baseCardId="good_pepper",siteId="auto_goods_seville_low"}),
	lisbon=table.freeze({recipeId="r_spice_blend",input="pepper",output="p_spice_blend",baseCardId="good_pepper",siteId="auto_goods_lisbon_low"}),
})
M.regionalFirst = REGIONAL_FIRST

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

local function trialSpec(D)
	local r = D.ProductionChains and D.ProductionChains.FarmOrders and D.ProductionChains.FarmOrders[FIRST]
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
		if type(k) ~= "string" or v ~= true or not D.Ports.Ports[k] then return nil end
		out.ports[k] = true
	end
	local n = count(out.ports)
	if raw.firstPort~=nil and type(raw.firstPort)~="string" then return nil end
	local firstPort=raw.firstPort or FIRST
	if firstPort~=FIRST and not REGIONAL_FIRST[firstPort] then return nil end
	if raw.firstPort~=nil then out.firstPort=firstPort end
	if raw.stage == "order" or raw.stage == "packed" then
		if raw.firstPort~=nil then return nil end
		if n ~= 0 or raw.xp ~= 0 or raw.permitReceipt ~= nil then return nil end
		if raw.stage == "order" and (raw.revision ~= 1 or raw.lot ~= nil) then return nil end
		if raw.stage == "packed" and (raw.revision ~= 2 or raw.lot ~= 2) then return nil end
		out.lot = raw.lot
	elseif raw.stage == "licensed" then
		local minimum=if firstPort==FIRST then 3 else 1
		if raw.lot ~= nil or n < 1 or n > slots(raw.xp) or not out.ports[firstPort]
			or not operationId(raw.permitReceipt) or raw.revision < raw.xp + n + minimum - 1
			or (raw.revision == minimum and raw.permitReceipt ~= raw.lastOperation) then return nil end
		out.permitReceipt = raw.permitReceipt
	else
		return nil
	end
	if raw.studies ~= nil then
		if raw.stage ~= "licensed" or type(raw.studies) ~= "table" then return nil end
		local studies, extraPortCount = {}, 0
		for portId, recipes in pairs(raw.studies) do
			if type(portId) ~= "string" or not D.Ports.Ports[portId] or type(recipes) ~= "table" or next(recipes) == nil then return nil end
			if not out.ports[portId] then extraPortCount += 1 end
			if extraPortCount > 1 or (extraPortCount > 0 and n >= slots(out.xp)) then return nil end
			studies[portId] = {}
			for recipeId, line in pairs(recipes) do
				if not Catalog.get(D, recipeId) or type(line) ~= "table" or not int(line.started, 0, MAX_SEQ)
					or (line.reported ~= nil and not int(line.reported, line.started, MAX_SEQ)) then return nil end
				studies[portId][recipeId] = { started = line.started, reported = line.reported }
			end
		end
		if next(studies) then out.studies = studies end
	end
	if raw.production~=nil then
		if raw.stage~="licensed" or raw.xp<1 or type(raw.production)~="table" then return nil end
		local receipts={}
		for portId,line in pairs(raw.production) do
			local def=REGIONAL_FIRST[portId]
			if not def or not out.ports[portId] or type(line)~="table" or line.recipeId~=def.recipeId
				or line.input~=def.input or line.extra~=def.extra or line.output~=def.output or not D.Ports.Goods[line.output]
				or not int(line.units,1,MAX_BATCH) or not operationId(line.operationId) then return nil end
			receipts[portId]={recipeId=line.recipeId,input=line.input,extra=line.extra,output=line.output,units=line.units,operationId=line.operationId}
		end
		if count(receipts)>raw.xp then return nil end
		if next(receipts) then out.production=receipts end
	end
	if raw.farmProduction~=nil then
		if raw.stage~="licensed" or raw.xp<1 or type(raw.farmProduction)~="table" then return nil end
		local receipts={}
		for portId,line in pairs(raw.farmProduction) do
			if type(line)~="table" or not out.ports[portId] then return nil end
			local recipe=Catalog.get(D,line.recipeId)
			local product=FARM_RECIPES[line.recipeId]
			local plot=FarmLedger.Plots[line.plotId]
			local portMatches=if line.plotId=="apple:rouen" then portId=="rouen" and product=="apple"
				else plot and plot.port==portId and plot.product==product
			if not product or not portMatches or not recipe or line.input~=product or line.output~=recipe.output
				or (if recipe.extra then not table.find(recipe.extra,line.extra) else line.extra~=nil)
				or not int(line.units,1,MAX_BATCH) or not operationId(line.operationId)
				or not int(line.harvestDay,0,MAX_SEQ) or not int(line.harvestRevision,1,10000000)
				or not int(line.processedDay,line.harvestDay,MAX_SEQ) then return nil end
			receipts[portId]={recipeId=line.recipeId,input=line.input,extra=line.extra,output=line.output,units=line.units,operationId=line.operationId,
				plotId=line.plotId,harvestDay=line.harvestDay,harvestRevision=line.harvestRevision,processedDay=line.processedDay}
		end
		if count(receipts)>raw.xp then return nil end
		if next(receipts) then out.farmProduction=receipts end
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
	local base = table.concat({ tostring(row.revision), row.lastOperation, row.stage, tostring(row.xp),
		row.permitReceipt or "", row.firstResearchReceipt, tostring(row.lot or 0), table.concat(portIds, ",") }, "|")
	-- Preserve old v1 stamp exactly if no new fields are present.
	local signatures = {}
	for portId, recipes in pairs(row.studies or {}) do
		for recipeId, study in pairs(recipes) do
			table.insert(signatures, string.format("%s:%s:%d:%d", portId, recipeId, study.started, study.reported or -1))
		end
	end
	table.sort(signatures)
	if row.studies then base ..= "|" .. table.concat(signatures, ",") end
	if row.firstPort then base ..= "|first:"..row.firstPort end
	if row.production then
		local entries={}
		for portId,line in pairs(row.production) do
			table.insert(entries,table.concat({portId,line.recipeId,line.input,line.output,tostring(line.units),line.operationId},":")..(if line.extra then ":extra="..line.extra else ""))
		end
		table.sort(entries)
		base ..= "|production:"..table.concat(entries,",")
	end
	if row.farmProduction then
		local entries={}
		for portId,line in pairs(row.farmProduction) do
			table.insert(entries,table.concat({portId,line.recipeId,line.input,line.output,tostring(line.units),line.operationId,line.plotId,
				tostring(line.harvestDay),tostring(line.harvestRevision),tostring(line.processedDay)},":")..(if line.extra then ":extra="..line.extra else ""))
		end
		table.sort(entries)
		base..="|farmproduction:"..table.concat(entries,",")
	end
	return base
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
	if older and older.firstPort~=newer.firstPort then return "stale" end
	-- Durable production evidence is write-once and tied to this exact operation.
	for portId,line in pairs(older and older.production or {}) do
		local following=newer.production and newer.production[portId]
		if not following then return "stale" end
		for _,key in {"recipeId","input","extra","output","units","operationId"} do
			if line[key]~=following[key] then return "stale" end
		end
	end
	for portId,line in pairs(newer.production or {}) do
		if not (older and older.production and older.production[portId]) and line.operationId~=operation then return "stale" end
	end
	for portId,line in pairs(older and older.farmProduction or {}) do
		local later=newer.farmProduction and newer.farmProduction[portId]
		if not later then return "stale" end
		for _,key in {"recipeId","input","extra","output","units","operationId","plotId","harvestDay","harvestRevision","processedDay"} do
			if later[key]~=line[key] then return "stale" end
		end
	end
	for portId,line in pairs(newer.farmProduction or {}) do
		if not (older and older.farmProduction and older.farmProduction[portId]) then
			local farm=type(previous)=="table" and FarmLedger.restore(previous.farmOperator,D.Ports,D.FarmCultivationPrograms)
			local parcel=farm and farm.parcels[line.plotId]
			local harvest=parcel and parcel.firstHarvest
			if line.operationId~=operation or nextSnapshot.portId~=portId or nextSnapshot.day~=line.processedDay
				or not harvest or harvest.day~=line.harvestDay or harvest.revision~=line.harvestRevision then return "stale" end
		end
	end
	return "write"
end

local function researchConfiguration(D, portId, recipe)
	local requirement = RESEARCH[portId]
	local card = requirement and D.Cards and D.Cards.ById and D.Cards.ById[requirement.cardId]
	if not recipe or not requirement or requirement.recipeId ~= recipe.id or not card
		or card.id ~= requirement.cardId or card.visitPort ~= portId
		or (card.fromYear ~= nil and not int(card.fromYear, 1, 10000))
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
		or not int(state.startYear, 1, 10000)
		or (card.fromYear ~= nil and state.startYear + math.floor(origin.day / 365) < card.fromYear) then return nil end
	local ev = ctx.localRecipeResearchEvidence(state, portId, req.recipeId, req.cardId, req.venueId)
	if type(ev) ~= "table" or ev.campaignId ~= state.campaignId or ev.committed ~= true
		or ev.reportMethod ~= "ReportKnowledge" or ev.reportPortId ~= portId or ev.reportFacility ~= "scholar"
		or ev.cardId ~= req.cardId or ev.recipeId ~= req.recipeId or ev.venueId ~= req.venueId
		or ev.studyDay ~= origin.day or not int(ev.reportDay, origin.day, state.day)
		or not operationId(ev.reportReceipt) then return nil end
	return ev.reportReceipt
end

function M.bind(D, S)
	local W = { handlers = {}, maxBatch = MAX_BATCH, regionalFirst = REGIONAL_FIRST }
	local recipeIds = Catalog.recipeIds(D)
	W.stamp = function(snapshot) return M.stamp(type(snapshot) == "table" and snapshot.workshopOperator or nil, D) end
	W.writeDecision = function(previous, expected, data, operation)
		return M.writeDecision(previous, expected, data, operation, D)
	end

	local function destinationOpen(state, to)
		local port = D.Ports.Ports[to]
		return port and D.PortEras.isOpen(to, S.State.year(state))
			and S.Sailing and S.Sailing.regionBlock and not S.Sailing.regionBlock(state, port)
	end

	local function canResearchHere(state, portId)
		return state.portId == portId and destinationOpen(state, portId) and S.Harbor and D.Facilities
			and D.Facilities.has("scholar", portId, S.Harbor.level(state, portId))
	end

	local function canStudyAt(state, row, portId)
		if not canResearchHere(state, portId) then return false end
		if row.ports[portId] then return true end
		if count(row.ports) >= slots(row.xp) then return false end
		for pending in pairs(row.studies or {}) do
			if not row.ports[pending] and pending ~= portId then return false end
		end
		return true
	end

	local function knows(state, recipe)
		if not recipe then return false end
		if state.discovered and state.discovered[recipe.cardId] == true then return true end
		local product=FARM_RECIPES[recipe.id]
		return product~=nil and S.FarmOperations~=nil and S.FarmOperations.processingStudy~=nil
			and S.FarmOperations.processingStudy(state,product)==true
	end
	-- The Murano finishing line links the real chemistry report, city adoption
	-- and local know-how, without changing the ordinary glass commodity.
	local function civicGate(state, recipe)
		if not recipe or state.portId ~= "venice" or recipe.id ~= "r_fine_glass" then return nil end
		local id = "glassmaking"
		local node = D.KnowledgeTree and D.KnowledgeTree.TechnologyStudies and D.KnowledgeTree.TechnologyStudies.lens_proof
		local reported = state.discovered and state.discovered[recipe.cardId] == true
			and state.reported and state.reported[recipe.cardId] == true
		local adopted, workshopActive = false, false
		if S.Econ and S.Econ.veniceGlassmakingStatus then
			adopted, workshopActive = S.Econ.veniceGlassmakingStatus(state)
		end
		local why = if not reported then "무라노에서 유리 지식을 찾고 학자에게 화학 보고를 마치세요."
			elseif not adopted then "베네치아 기술표에서 ‘개량 유리 공방’이 실용화되어야 제작할 수 있어요."
			elseif not workshopActive then "베네치아의 공예 공방이 가동되어야 세공품을 만들 수 있어요." else nil
		return { id = id, why = why, reportDone = reported == true, adopted = adopted == true,
			workshopActive = workshopActive == true,
			studyId = node and node.technologyId == id and node.id or nil }
	end
	local function localStudy(row, portId, recipeId)
		return row.studies and row.studies[portId] and row.studies[portId][recipeId] or nil
	end
	local function hasStudy(state, row, portId, recipe, trial, ctx)
		if not recipe then return false end
		-- Reuse earned London credential for the original wool work; do not charge twice.
		if portId == FIRST and recipe.id == "r_cloth_wool" and verifiedResearch(D, state, FIRST, trial, ctx) == row.firstResearchReceipt then
			return true
		end
		-- The signed Amsterdam course is an alternative, never a new requirement for existing operators.
		local localFirst=REGIONAL_FIRST[portId]
		if localFirst and recipe.id == localFirst.recipeId and verifiedResearch(D,state,portId,recipe,ctx) then return true end
		local learned = localStudy(row, portId, recipe.id)
		return knows(state, recipe) and learned and int(learned.reported, learned.started, state.day) or false
	end

	local function commit(state, current, changes, receipt)
		local row = current and { v = 1, stage = current.stage, xp = current.xp, ports = copyPorts(current.ports),
			lot = current.lot, permitReceipt = current.permitReceipt, firstResearchReceipt = current.firstResearchReceipt,
			studies = current.studies, firstPort=current.firstPort, production=current.production,farmProduction=current.farmProduction } or { v = 1, stage = "order", xp = 0, ports = {} }
		for k, v in pairs(changes) do row[k] = v end
		if row.stage ~= "packed" then row.lot = nil end
		row.revision = (current and current.revision or 0) + 1
		row.lastOperation = receipt
		return M.record(row, D)
	end

	-- "ctx" is trusted server context, never the client payload. Normal
	-- production costs are charged only when the player asks to process.
	function W.apply(state, action, ctx, selection)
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
			local regional=REGIONAL_FIRST[portId]
			if not current and regional then
				local recipe=Catalog.get(D,regional.recipeId)
				local study=recipe and canResearchHere(state,portId) and verifiedResearch(D,state,portId,recipe,ctx)
				if not study then return false,"현지 서재에 가공법 연구와 보고를 마친 뒤 공방을 여세요." end
				local nextRow=commit(state,nil,{firstResearchReceipt=study,firstPort=portId,stage="licensed",
					permitReceipt=receipt,ports={[portId]=true}},receipt)
				if not nextRow then return false,"현지 공방 장부를 확인할 수 없어요." end
				state.workshopOperator=nextRow
				return true,"현지 연구를 확인했어요. 이 항구의 첫 공방을 열었어요."
			end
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
		local recipeId = type(selection) == "table" and selection.recipeId or nil
		local legacyWool = action == "WorkshopProcess" and recipeId == nil and portId == FIRST
			and (type(selection) ~= "table" or (selection.inputId == nil and selection.extraId == nil))
		local recipe = Catalog.get(D, if legacyWool then "r_cloth_wool" else recipeId)
		if action == "WorkshopResearchStart" or action == "WorkshopResearchReport" then
			if current.stage ~= "licensed" or not recipe or not knows(state, recipe) or not canStudyAt(state, current, portId)
				or not int(state.day, 0, MAX_SEQ) then
				return false, "해당 지식카드를 보유한 채 이 항구의 서재에서 실제 공방 연구를 진행하세요."
			end
			local existing = localStudy(current, portId, recipe.id)
			if action == "WorkshopResearchStart" then
				if existing or hasStudy(state, current, portId, recipe, trial, ctx) then return false, "이미 이 항구에서 시작한 연구예요." end
			elseif not existing or existing.reported or state.day < existing.started then
				return false, "먼저 이 항구 서재에서 이 가공법을 연구하세요."
			end
			local studies = table.clone(current.studies or {})
			local lines = table.clone(studies[portId] or {})
			lines[recipe.id] = if existing then { started = existing.started, reported = state.day } else { started = state.day }
			studies[portId] = lines
			local nextRow = commit(state, current, { studies = studies }, receipt)
			if not nextRow then return false, "공방 연구 장부를 확인할 수 없어요." end
			state.workshopOperator = nextRow
			return true, if existing then "이 항구의 연구 보고를 남겼어요." else "이 항구 서재에서 가공 연구를 시작했어요."
		end
		if action == "WorkshopOpen" then
			if current.stage ~= "licensed" or current.ports[portId] or not canStudyAt(state, current, portId)
				or not hasStudy(state, current, portId, recipe, trial, ctx) then
				return false, "이 항구의 연구 보고와 빈 공방 자리가 필요해요."
			end
			local opened = copyPorts(current.ports); opened[portId] = true
			local nextRow = commit(state, current, { ports = opened }, receipt)
			if not nextRow then return false, "공방 지점을 열 수 없어요." end
			state.workshopOperator = nextRow
			return true, "이 항구에 내 공방을 열었어요."
		end

		local isTrial = current.stage == "order" and portId == FIRST
		local askedBatch = if type(selection) == "table" then selection.batch else nil
		local batch = if askedBatch == nil then 1 else askedBatch
		if not int(batch, 1, MAX_BATCH) or (askedBatch ~= nil and (isTrial or legacyWool)) then
			return false, "정식 공방에서 가공 수량 1~5개를 선택해 주세요."
		end
		local input, output, extra, quantity, units, fee
		if isTrial then
			if not trial or not destinationOpen(state, BUYER) or verifiedResearch(D, state, FIRST, trial, ctx) ~= current.firstResearchReceipt then
				return false, "런던 서재에 보고한 첫 주문 연구를 확인해 주세요."
			end
			input, output, quantity, units, fee = trial.input, trial.output, 2 * trial.inputQty, 2, 0
		else
			if current.stage ~= "licensed" or not current.ports[portId] or not recipe
				or not hasStudy(state, current, portId, recipe, trial, ctx) then
				return false, "이 공방에서 보고한 가공법을 선택해 주세요."
			end
			local civic = civicGate(state, recipe)
			if civic and civic.why then return false, civic.why end
			local chosen = if legacyWool then Catalog.defaultSelection(state, recipe)
				else Catalog.inputSelection(state, recipe, selection.inputId, selection.extraId)
			if not chosen then return false, "선택한 실제 원료를 화물에 충분히 실어 주세요." end
			local first=REGIONAL_FIRST[portId]
			local study=localStudy(current,portId,recipe.id)
			if first and recipe.id==first.recipeId and (not study or not int(study.reported,study.started,state.day))
				and (chosen.input~=first.input or chosen.extra~=first.extra) then return false,"이 현지 연구는 해당 원료 조합에만 적용돼요." end
			input, output, extra, quantity, units, fee = chosen.input, recipe.output, chosen.extra, chosen.amount * batch, batch, recipe.fee * batch
			if extra and not int(state.cargo[extra] or 0, batch, 1000000) then return false, "선택한 보조 재료가 부족해요." end
		end
		if not int(state.cargo[input] or 0, quantity, 1000000) then return false, "실제 화물 원료가 부족해요." end
		if not int(state.coins, fee, 1000000000000) then return false, "가공비가 부족해요." end
		if S.State.cargoUsed(state) - quantity - (if extra then batch else 0) + units > S.State.cargoCapacity(state) then
			return false, "화물칸이 부족해요."
		end
		local changes = if isTrial then { stage = "packed", lot = units } else { xp = math.min(MAX_XP, current.xp + 1) }
		local localFirst=REGIONAL_FIRST[portId]
		if not isTrial and localFirst and recipe.id==localFirst.recipeId and input==localFirst.input
			and extra==localFirst.extra and output==localFirst.output and not (current.production and current.production[portId]) then
			local production=table.clone(current.production or {})
			production[portId]={recipeId=recipe.id,input=input,extra=extra,output=output,units=units,operationId=receipt}
			changes.production=production
		end
		if not isTrial and FARM_RECIPES[recipe.id]==input and not (current.farmProduction and current.farmProduction[portId])
			and S.FarmOperations and S.FarmOperations.harvestEvidence then
			local harvest=S.FarmOperations.harvestEvidence(state,input)
			if harvest and harvest.port==portId then
				local production=table.clone(current.farmProduction or {})
				production[portId]={recipeId=recipe.id,input=input,extra=extra,output=output,units=units,operationId=receipt,plotId=harvest.plotId,
					harvestDay=harvest.day,harvestRevision=harvest.revision,processedDay=state.day}
				changes.farmProduction=production
			end
		end
		local nextRow=commit(state,current,changes,receipt)
		if not nextRow then return false, "공방 가공 기록을 만들지 못했어요." end
		local goods = D.Ports.Goods
		local subtotal = (state.basis[input] or goods[input].basePrice) * quantity + fee
		local owned = state.cargo[output] or 0
		local oldBasis = (state.basis[output] or 0) * owned
		if extra then
			subtotal += (state.basis[extra] or goods[extra].basePrice) * batch
			S.State.removeCargo(state, extra, batch)
		end
		S.State.removeCargo(state, input, quantity)
		state.coins -= fee
		if not isTrial then
			state.cargo[output] = owned + units
			state.basis[output] = (oldBasis + subtotal) / (owned + units)
		end
		state.workshopOperator = nextRow
		return true, if isTrial then "직물 두 상자를 봉인했어요. 암스테르담 교역소의 주문처에 직접 납품하세요."
			else string.format("%s %d개를 가공해 화물에 실었어요.", goods[output].name, units)
	end

	for action in pairs(ACTIONS) do
		W.handlers[action] = function(state, selection, ctx) return W.apply(state, action, ctx, selection) end
	end

	function W.viewOf(state, ctx)
		local trial = trialSpec(D)
		if not trial then return nil end
		local row = M.record(state.workshopOperator, D)
		if state.workshopOperator ~= nil and not row then return nil end
		local stage = row and row.stage or "clue"
		local localRegion=REGIONAL_FIRST[state.portId]
		local localStarter=not row and localRegion
		local currentCourse=(not row or row.stage=="licensed") and localRegion
		local firstPort=if row and row.firstPort then row.firstPort elseif localStarter then state.portId else FIRST
		local firstRecipe=if currentCourse then Catalog.get(D,currentCourse.recipeId) else trial
		local where = if stage=="packed" then BUYER elseif stage=="licensed" and row.firstPort then row.firstPort else firstPort
		local titles = { clue = "런던 교역소에서 첫 견본 주문을 받으세요.", order = "화물에 실은 양모 4개로 런던에서 견본 직물을 짜세요.",
			packed = "봉인한 견본 두 상자를 암스테르담 교역소의 주문처에 넘기세요.", licensed = "견본 납품 완료. 런던 공방 개점." }
		local initialPort=if currentCourse then state.portId else FIRST
		local requirement=RESEARCH[initialPort]
		local study=if state.portId==initialPort then verifiedResearch(D,state,initialPort,firstRecipe,ctx) else nil
		local origin=state.cardOrigins and state.cardOrigins[requirement.cardId]
		local studiedHere=state.portId==initialPort and origin and origin.portId==initialPort and origin.method=="research"
		local action
		if stage == "clue" and state.portId == FIRST and not study then
			titles.clue = "런던 서재에서 양모 직조를 연구하고 보고하세요."
		end
		if stage=="clue" and localStarter then
			titles.clue=if study then "지역 연구 확인 · 첫 공방 개점" else "현지 자료 조사와 서재의 가공법 연구·보고를 마치세요."
			if study and canResearchHere(state,state.portId) then action="WorkshopPermitStart" end
		elseif stage == "clue" and state.portId == FIRST and study and destinationOpen(state, BUYER) then action = "WorkshopPermitStart"
		elseif stage == "order" and state.portId == FIRST and destinationOpen(state, BUYER)
			and study == row.firstResearchReceipt and (state.cargo.wool or 0) >= 4 then action = "WorkshopProcess"
		elseif stage == "packed" and state.portId == BUYER then action = "WorkshopDeliver" end
		local dairyResearch
		if state.portId == "amsterdam" and canResearchHere(state,state.portId) then
			local recipe=Catalog.get(D,"farm_milk_cheese")
			local spec=researchConfiguration(D,state.portId,recipe)
			if spec then
				local cardKnown=knows(state,recipe) == true
				local sourceKnown=ResearchProof.canUseBase(state,spec.cardId)
				local studied=state.discovered and state.discovered[spec.cardId] == true
				local verified=verifiedResearch(D,state,state.portId,recipe,ctx)~=nil
				dairyResearch={cardId=spec.cardId, phase=if verified then "ready"
					elseif not cardKnown then "discover" elseif not sourceKnown then "observe"
					elseif not studied then "study" elseif not state.reported[spec.cardId] then "report" else "unverified"}
			end
		end
		local choices, ownsHere = {}, row and row.ports[state.portId] == true or false
		local canStudy = row and row.stage == "licensed" and canStudyAt(state, row, state.portId)
		if row and row.stage == "licensed" and (ownsHere or canStudy) then
			local localGoods = D.Ports.Ports[state.portId].produces or {}
			for _, id in recipeIds do
				local item = Catalog.get(D, id)
				if not item then continue end
				local permitted = hasStudy(state, row, state.portId, item, trial, ctx)
				local pending = localStudy(row, state.portId, id)
				local civic = civicGate(state, item)
				local variants, labelInputs, relevant = {}, {}, knows(state, item) or permitted
				for _, inputId in item.inputs do
					local amount = state.cargo[inputId] or 0
					local first=REGIONAL_FIRST[state.portId]
					local signedOnly=first and item.id==first.recipeId and not (pending and int(pending.reported,pending.started,state.day))
					if signedOnly and inputId~=first.input then continue end
					if amount > 0 or table.find(localGoods, inputId) then relevant = true end
					table.insert(labelInputs, D.Ports.Goods[inputId].name)
					if amount >= item.units then
						for _, extraId in item.extra or { false } do
							if (not signedOnly or (extraId or nil)==first.extra) and (not extraId or (state.cargo[extraId] or 0) >= 1) then
								local maxBatch = math.min(MAX_BATCH, math.floor(amount / item.units),
									if extraId then (state.cargo[extraId] or 0) else MAX_BATCH,
									if item.fee > 0 then math.floor(state.coins / item.fee) else MAX_BATCH)
								table.insert(variants, { inputId = inputId, extraId = extraId or nil, maxBatch = maxBatch,
									label = D.Ports.Goods[inputId].name .. " " .. item.units .. "개"
										.. (if extraId then " + " .. D.Ports.Goods[extraId].name .. " 1개" else "") })
							end
						end
					end
				end
				if relevant then
					local extraLabels = {}
					for _, extraId in item.extra or {} do table.insert(extraLabels, D.Ports.Goods[extraId].name) end
					table.insert(choices, { id = id, name = item.name, group = item.groupName, cardName = item.cardName,
						inputLabel = table.concat(labelInputs, "/") .. " " .. item.units .. "개"
							.. (if #extraLabels > 0 then " + " .. table.concat(extraLabels, "/") .. " 1개" else ""),
						fee = item.fee, variants = variants, learned = permitted, civic = civic,
						researchAction = if permitted or not canStudy or not knows(state, item) then nil
							elseif pending then "WorkshopResearchReport" else "WorkshopResearchStart" })
				end
			end
		end
		local openRecipe
		if canStudy and not ownsHere then
			for _, recipe in choices do if recipe.learned then openRecipe = recipe.id; break end end
		end
		if stage=="licensed" and row.firstPort then titles.licensed="현지 연구를 마치고 첫 공방을 열었어요." end
		return { quest = { id = if firstPort==FIRST then QUEST else "workshop_regional_first_"..firstPort, name = if firstPort==FIRST then "물길을 건넌 첫 직물" else "현지 장인의 첫 공방", stage = stage, text = titles[stage],
			targetPortId = where, facility = if stage == "clue" and not study then "scholar" else "workshopOperator", action = action },
			initialResearch = { cardId=requirement.cardId, portId=initialPort, recipeId=firstRecipe and firstRecipe.id,
				venueId=requirement.venueId, configured=researchConfiguration(D,initialPort,firstRecipe)~=nil,
				verifiedHere=study~=nil, studiedHere=studiedHere==true,
				baseCardId=currentCourse and currentCourse.baseCardId, sourceSiteId=currentCourse and currentCourse.siteId,
				sourceReady=currentCourse and ResearchProof.canUseBase(state,requirement.cardId) or nil },
			production = row and row.production, farmProduction = row and row.farmProduction,
			xp = row and row.xp or 0, opened = row and count(row.ports) or 0,
			slotLimit = row and slots(row.xp) or 0, maximum = #XP_FOR_SLOT, ownsHere = ownsHere,
			recipes = choices, openRecipe = openRecipe, catalogSize = #recipeIds,
			dairyResearch = dairyResearch,
			trialWool = if stage == "order" then math.min(4, state.cargo.wool or 0) else nil,
			reservedCargo = M.reservedQuantity(state, D) }
	end

	return W
end

return M
