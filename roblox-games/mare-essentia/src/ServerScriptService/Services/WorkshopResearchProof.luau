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
	["study_rouen_regional_workshop"]=table.freeze({cardId="study_rouen_regional_workshop",portId="rouen",recipeId="r_fish_cure",venueId="workshop:rouen:regional_first",input="fish",output="p_fish_cure",baseCardId="good_salt_trade",siteId="auto_goods_rouen_workshop",receiptPrefix="workshop-rouen-local-",chainRecipe=true}),
	["study_copenhagen_regional_workshop"]=table.freeze({cardId="study_copenhagen_regional_workshop",portId="copenhagen",recipeId="r_amber_craft",venueId="workshop:copenhagen:regional_first",input="amber",output="p_amber_craft",baseCardId="min_amber",siteId="copenhagen_shore",receiptPrefix="workshop-copenhagen-local-",chainRecipe=true}),
	["study_gothenburg_regional_workshop"]=table.freeze({cardId="study_gothenburg_regional_workshop",portId="gothenburg",recipeId="r_fish_cure",venueId="workshop:gothenburg:regional_first",input="fish",output="p_fish_cure",baseCardId="good_herring",siteId="auto_goods_gothenburg_low",receiptPrefix="workshop-gothenburg-local-",chainRecipe=true}),
	["study_stockholm_regional_workshop"]=table.freeze({cardId="study_stockholm_regional_workshop",portId="stockholm",recipeId="r_fur_goods",venueId="workshop:stockholm:regional_first",input="fur",output="p_fur_goods",baseCardId="good_fur",siteId="auto_goods_stockholm_workshop",receiptPrefix="workshop-stockholm-local-",chainRecipe=true}),
	["study_venice_regional_workshop"]=table.freeze({cardId="study_venice_regional_workshop",portId="venice",recipeId="r_fine_glass",venueId="workshop:venice:regional_first",input="glass",output="p_fine_glass",baseCardId="chem_glass",siteId="venice_murano",receiptPrefix="workshop-venice-local-",chainRecipe=true}),
	["study_istanbul_regional_workshop"]=table.freeze({cardId="study_istanbul_regional_workshop",portId="istanbul",recipeId="r_spice_blend",venueId="workshop:istanbul:regional_first",input="saffron",output="p_spice_blend",baseCardId="site_spice_market",siteId="istanbul_bazaar",receiptPrefix="workshop-istanbul-local-",chainRecipe=true}),
	["study_zanzibar_regional_workshop"]=table.freeze({cardId="study_zanzibar_regional_workshop",portId="zanzibar",recipeId="r_spice_blend",venueId="workshop:zanzibar:regional_first",input="cloves",output="p_spice_blend",baseCardId="bot_clove_tree",siteId="zanzibar_stone",receiptPrefix="workshop-zanzibar-local-",chainRecipe=true}),
	["study_calicut_regional_workshop"]=table.freeze({cardId="study_calicut_regional_workshop",portId="calicut",recipeId="r_spice_blend",venueId="workshop:calicut:regional_first",input="pepper",output="p_spice_blend",baseCardId="bot_pepper_vine",siteId="calicut_pepper",receiptPrefix="workshop-calicut-local-",chainRecipe=true}),
	["study_nagasaki_regional_workshop"]=table.freeze({cardId="study_nagasaki_regional_workshop",portId="nagasaki",recipeId="r_silver_coin",venueId="workshop:nagasaki:regional_first",input="silver",output="p_silver_coin",baseCardId="min_silver_ore",siteId="silver_mine",receiptPrefix="workshop-nagasaki-local-",chainRecipe=true}),
	["study_osaka_regional_workshop"]=table.freeze({cardId="study_osaka_regional_workshop",portId="osaka",recipeId="r_sake",venueId="workshop:osaka:regional_first",input="rice",output="p_sake",baseCardId="bot_osaka_rice_specimen",siteId="osaka_rice_paddy",receiptPrefix="workshop-osaka-local-",chainRecipe=true}),
	["study_busan_regional_workshop"]=table.freeze({cardId="study_busan_regional_workshop",portId="busan",recipeId="r_ginseng_medicine",venueId="workshop:busan:regional_first",input="ginseng",output="p_ginseng_medicine",baseCardId="bot_ginseng_root",siteId="busan_waegwan",receiptPrefix="workshop-busan-local-",chainRecipe=true}),
	["study_veracruz_regional_workshop"]=table.freeze({cardId="study_veracruz_regional_workshop",portId="veracruz",recipeId="r_tea_cure",venueId="workshop:veracruz:regional_first",input="cocoa",output="p_tea_cure",baseCardId="good_cocoa",siteId="auto_goods_veracruz_workshop",receiptPrefix="workshop-veracruz-local-",chainRecipe=true}),
	["study_havana_regional_workshop"]=table.freeze({cardId="study_havana_regional_workshop",portId="havana",recipeId="r_fine_wood",venueId="workshop:havana:regional_first",input="mahogany",output="p_fine_wood",baseCardId="bot_mahogany",siteId="auto_goods_havana_workshop",receiptPrefix="workshop-havana-local-",chainRecipe=true}),
	["study_seville_regional_workshop"]=table.freeze({cardId="study_seville_regional_workshop",portId="seville",recipeId="r_spice_blend",venueId="workshop:seville:regional_first",input="pepper",output="p_spice_blend",baseCardId="good_pepper",siteId="auto_goods_seville_low",receiptPrefix="workshop-seville-local-",chainRecipe=true}),
	["study_lisbon_regional_workshop"]=table.freeze({cardId="study_lisbon_regional_workshop",portId="lisbon",recipeId="r_spice_blend",venueId="workshop:lisbon:regional_first",input="pepper",output="p_spice_blend",baseCardId="good_pepper",siteId="auto_goods_lisbon_low",receiptPrefix="workshop-lisbon-local-",chainRecipe=true}),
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
	return cardId~=P.cardId and specs[cardId]~=nil
end

function P.studyBlock(D, S, state, cardId)
	local spec=specs[cardId]
	if not spec then return nil end
	if not inLocalScholar(D, S, state, spec) then
		return if cardId==P.teaCardId then "광저우 서재의 차 선별 기록을 대조하세요."
			elseif cardId==P.dairyCardId then "암스테르담 서재에서 우유와 치즈의 가공 기록을 대조할 수 있어요."
			elseif P.isOptional(cardId) then "지정 항구의 서재에서 현지 가공 기록을 대조하세요."
			else "런던 서재에서 양모 직조 기록을 연구할 수 있어요."
	end
	if not hasBase(state,spec) then return if cardId==P.teaCardId then "차밭에서 차 상품 기록을 조사하거나 이전에 보고한 차 지식을 확인해 주세요." elseif cardId==P.dairyCardId then "먼저 암스테르담 시장에서 치즈를 관찰하거나 이전에 보고한 치즈 지식을 확인해 주세요." else "지정 현장에서 원료 관련 자료를 관찰하거나 이전에 보고한 지식을 확인하세요." end
	return nil
end

function P.reportBlock(D, S, state, cardId)
	local spec=specs[cardId]
	if not spec then return nil end
	if not inLocalScholar(D, S, state, spec) or not studyOrigin(state, spec) then
		return if cardId==P.teaCardId then "광저우에서 직접 연구한 차 선별 기록만 현지에 보고할 수 있어요."
			elseif cardId==P.dairyCardId then "암스테르담에서 직접 비교 연구한 유가공 기록만 현지에 보고할 수 있어요."
			elseif P.isOptional(cardId) then "이곳에서 직접 연구한 가공 기록을 현지 서재에 보고하세요."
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
