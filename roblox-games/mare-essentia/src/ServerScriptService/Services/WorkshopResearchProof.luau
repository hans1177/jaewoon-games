--!nonstrict
-- Server authority for exact local research receipts. Workshop actions only read
-- the committed per-campaign evidence; neither stored cargo nor a generic flag is proof.
local P = {}

P.cardId = "study_london_wool_cloth_1517"
P.portId = "london"
P.recipeId = "farm_wool_cloth"
P.venueId = "workshop:london:local_textile"
P.dairyCardId = "study_amsterdam_milk_cheese_local"
P.teaCardId = "study_canton_tea_sorting_local"
local specs = table.freeze({
	[P.cardId] = table.freeze({
		cardId=P.cardId,portId=P.portId,recipeId=P.recipeId,venueId=P.venueId,input="wool",output="p_cloth_wool",
		fromYear=1517,receiptPrefix="workshop-london-study-",scholarKey="Town/london_scholar_1",scholarModel=116031712000955,
	}),
	[P.dairyCardId] = table.freeze({
		cardId=P.dairyCardId,portId="amsterdam",recipeId="farm_milk_cheese",venueId="workshop:amsterdam:local_dairy",
		input="milk",output="cheese",baseCardId="good_cheese",siteId="auto_goods_amsterdam_low",receiptPrefix="workshop-amsterdam-dairy-",
	}),
	[P.teaCardId] = table.freeze({
		cardId=P.teaCardId,portId="canton",recipeId="r_tea_cure",venueId="workshop:canton:local_tea",
		input="tea",output="p_tea_cure",baseCardId="good_tea",siteId="canton_tea",receiptPrefix="workshop-canton-tea-",chainRecipe=true,
	}),
})

local function dayValid(n, max)
	return type(max) == "number" and type(n) == "number" and n >= 0 and n <= max and n % 1 == 0
end

local function hasBase(state, spec)
	local base=spec.baseCardId
	if not base then return true end
	if not (state.discovered and state.discovered[base] == true) then return false end
	if state.reported and state.reported[base] == true then return true end
	local origin=state.cardOrigins and state.cardOrigins[base]
	return type(origin)=="table" and origin.method=="explore" and origin.portId==spec.portId
		and origin.siteId==spec.siteId and dayValid(origin.day,state.day)
end

function P.canUseBase(state, cardId)
	local spec=specs[cardId]
	return spec~=nil and hasBase(state,spec)
end

local function inLocalScholar(D, S, state, spec)
	if state.portId ~= spec.portId then return false end
	local card = D.Cards and D.Cards.ById and D.Cards.ById[spec.cardId]
	local chains=D.ProductionChains
	local recipe=chains and (if spec.chainRecipe then chains.ById and chains.ById[spec.recipeId]
		else chains.FarmOrders and chains.FarmOrders[spec.portId])
	local recipeMatches=recipe and recipe.id==spec.recipeId and (if spec.chainRecipe then
		type(recipe.inputs)=="table" and table.find(recipe.inputs,spec.input)~=nil and chains.goodId(recipe)==spec.output
		else recipe.input==spec.input and recipe.output==spec.output)
	local year = S.State.year(state)
	local correctSource=spec.siteId==nil
	if not correctSource then
		for _,site in (D.Sites and D.Sites.Sites) or {} do
			if site.id==spec.siteId and site.portId==spec.portId and table.find(site.pool,spec.baseCardId) then
				correctSource=true; break
			end
		end
	end
	return correctSource and card and card.visitPort == spec.portId and card.fromYear == spec.fromYear
		and card.research and card.research.studyOnly == true
		and (not spec.baseCardId or table.find(card.research.found or {},spec.baseCardId))
		and recipeMatches
		and (not spec.fromYear or year >= spec.fromYear) and D.PortEras.isOpen(spec.portId, year)
		and (not spec.scholarKey or (D.AssetIds and D.AssetIds[spec.scholarKey] == spec.scholarModel))
		-- Existing early direct-report authority; this does not assert a new 3D building.
		and D.Facilities.has("scholar", spec.portId, S.Harbor.level(state, spec.portId))
end

local function studyOrigin(state, spec)
	local o = state.cardOrigins and state.cardOrigins[spec.cardId]
	if type(state.campaignId) ~= "string" or #state.campaignId == 0 or not state.discovered
		or state.discovered[spec.cardId] ~= true or type(o) ~= "table" or o.portId ~= spec.portId or o.method ~= "research"
		or not dayValid(o.day, state.day) or type(state.startYear) ~= "number"
		or (spec.fromYear and state.startYear + math.floor(o.day / 365) < spec.fromYear)
		or not hasBase(state,spec) then return nil end
	return o
end

function P.isOptional(cardId)
	return cardId == P.dairyCardId or cardId == P.teaCardId
end

function P.studyBlock(D, S, state, cardId)
	local spec=specs[cardId]
	if not spec then return nil end
	if not inLocalScholar(D, S, state, spec) then
		return if cardId==P.teaCardId then "광저우 서재의 차 선별 기록을 대조하세요."
			elseif P.isOptional(cardId) then "암스테르담 서재에서 우유와 치즈의 가공 기록을 대조할 수 있어요."
			else "런던 서재에서 양모 직조 기록을 연구할 수 있어요."
	end
	if not hasBase(state,spec) then return if cardId==P.teaCardId then "차밭에서 차 상품 기록을 조사하거나 이전에 보고한 차 지식을 확인해 주세요." else "먼저 암스테르담 시장에서 치즈를 관찰하거나 이전에 보고한 치즈 지식을 확인해 주세요." end
	return nil
end

function P.reportBlock(D, S, state, cardId)
	local spec=specs[cardId]
	if not spec then return nil end
	if not inLocalScholar(D, S, state, spec) or not studyOrigin(state, spec) then
		return if cardId==P.teaCardId then "광저우에서 직접 연구한 차 선별 기록만 현지에 보고할 수 있어요."
			elseif P.isOptional(cardId) then "암스테르담에서 직접 비교 연구한 유가공 기록만 현지에 보고할 수 있어요."
			else "런던 서재에서 직접 연구한 양모 직조 기록만 여기서 보고할 수 있어요."
	end
	return nil
end

local function receiptFor(spec, studyDay, reportDay)
	return string.format("%s%d-%d", spec.receiptPrefix, studyDay, reportDay)
end

local function clean(state, row, spec)
	local o = studyOrigin(state, spec)
	if not o or type(row) ~= "table" or not state.reported or state.reported[spec.cardId] ~= true
		or row.campaignId ~= state.campaignId or row.committed ~= true or row.reportMethod ~= "ReportKnowledge"
		or row.reportPortId ~= spec.portId or row.reportFacility ~= "scholar" or row.cardId ~= spec.cardId
		or row.recipeId ~= spec.recipeId or row.venueId ~= spec.venueId or row.studyDay ~= o.day
		or not dayValid(row.reportDay, state.day) or row.reportDay < o.day
		or row.reportReceipt ~= receiptFor(spec, o.day, row.reportDay) then return nil end
	return { campaignId = state.campaignId, committed = true, reportMethod = "ReportKnowledge", reportPortId = spec.portId,
		reportFacility = "scholar", cardId = spec.cardId, recipeId = spec.recipeId, venueId = spec.venueId,
		studyDay = o.day, reportDay = row.reportDay, reportReceipt = row.reportReceipt }
end

function P.restore(state, raw)
	if type(raw) ~= "table" then return nil end
	local valid={}
	for cardId,spec in specs do
		local record=clean(state,raw[cardId],spec)
		if record then valid[cardId]=record end
	end
	return if next(valid) then valid else nil
end

function P.onReport(D, S, state, cardId)
	local spec=specs[cardId]
	if not spec or P.reportBlock(D, S, state, cardId) then return false end
	local o = studyOrigin(state, spec)
	local docs = P.restore(state,state.stats.workshopResearchReceipts) or {}
	if docs[cardId] then return false end
	local candidate = clean(state, { campaignId = state.campaignId, committed = true, reportMethod = "ReportKnowledge",
		reportPortId = spec.portId, reportFacility = "scholar", cardId = spec.cardId, recipeId = spec.recipeId,
		venueId = spec.venueId, studyDay = o.day, reportDay = state.day, reportReceipt = receiptFor(spec, o.day, state.day) }, spec)
	if not candidate then return false end
	-- Only a successful server ReportKnowledge action writes this record.
	-- The other already valid venue receipts are preserved in the existing snapshot field.
	docs[cardId] = candidate
	state.stats.workshopResearchReceipts = docs
	return true
end

function P.read(state, portId, recipeId, cardId, venueId)
	local spec=specs[cardId]
	if not spec or portId ~= spec.portId or state.portId ~= portId or recipeId ~= spec.recipeId or venueId ~= spec.venueId then
		return nil
	end
	local docs = state.stats and state.stats.workshopResearchReceipts
	return if type(docs) == "table" then clean(state, docs[cardId], spec) else nil
end

return P
