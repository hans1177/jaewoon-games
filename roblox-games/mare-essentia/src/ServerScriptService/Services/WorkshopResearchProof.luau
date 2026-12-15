--!nonstrict
-- Called only from verified server StudyKnowledgeCard / ReportKnowledge
-- handlers and the regular save rehydrator. No client action is defined here.
local P = {}
P.cardId = "study_london_wool_cloth_1517"
P.portId = "london"
P.recipeId = "farm_wool_cloth"
P.venueId = "workshop:london:local_textile"
local SCHOLAR_KEY, SCHOLAR_MODEL = "Town/london_scholar_1", 80241691845534

local function dayValid(n, max)
	return type(max) == "number" and type(n) == "number" and n >= 0 and n <= max and n % 1 == 0
end

local function inLocalScholar(D, S, state)
	if state.portId ~= P.portId then return false end
	local card = D.Cards and D.Cards.ById and D.Cards.ById[P.cardId]
	local recipe = D.ProductionChains and D.ProductionChains.FarmOrders and D.ProductionChains.FarmOrders[P.portId]
	return card and card.visitPort == P.portId and card.fromYear == 1517
		and card.research and card.research.studyOnly == true
		and recipe and recipe.id == P.recipeId and recipe.input == "wool" and recipe.output == "p_cloth_wool"
		and S.State.year(state) >= card.fromYear and D.PortEras.isOpen(P.portId, S.State.year(state))
		and D.AssetIds and D.AssetIds[SCHOLAR_KEY] == SCHOLAR_MODEL
		-- Existing early direct-report venue; do not unlock other late archives.
		and D.Facilities.has("scholar", P.portId, S.Harbor.level(state, P.portId))
end

local function studyOrigin(state)
	local o = state.cardOrigins and state.cardOrigins[P.cardId]
	if type(state.campaignId) ~= "string" or #state.campaignId == 0 or not state.discovered
		or state.discovered[P.cardId] ~= true or type(o) ~= "table" or o.portId ~= P.portId or o.method ~= "research"
		or not dayValid(o.day, state.day) or type(state.startYear) ~= "number"
		or state.startYear + math.floor(o.day / 365) < 1517 then return nil end
	return o
end

function P.studyBlock(D, S, state, cardId)
	if cardId ~= P.cardId then return nil end
	if not inLocalScholar(D, S, state) then return "런던 서재에서 양모 직조 기록을 연구할 수 있어요." end
	return nil
end

function P.reportBlock(D, S, state, cardId)
	if cardId ~= P.cardId then return nil end
	if not inLocalScholar(D, S, state) or not studyOrigin(state) then
		return "런던 서재에서 직접 연구한 양모 직조 기록만 여기서 보고할 수 있어요."
	end
	return nil
end

local function receiptFor(studyDay, reportDay)
	return string.format("workshop-london-study-%d-%d", studyDay, reportDay)
end

local function clean(state, row)
	local o = studyOrigin(state)
	if not o or type(row) ~= "table" or not state.reported or state.reported[P.cardId] ~= true
		or row.campaignId ~= state.campaignId or row.committed ~= true or row.reportMethod ~= "ReportKnowledge"
		or row.reportPortId ~= P.portId or row.reportFacility ~= "scholar" or row.cardId ~= P.cardId
		or row.recipeId ~= P.recipeId or row.venueId ~= P.venueId or row.studyDay ~= o.day
		or not dayValid(row.reportDay, state.day) or row.reportDay < o.day
		or row.reportReceipt ~= receiptFor(o.day, row.reportDay) then return nil end
	return { campaignId = state.campaignId, committed = true, reportMethod = "ReportKnowledge", reportPortId = P.portId,
		reportFacility = "scholar", cardId = P.cardId, recipeId = P.recipeId, venueId = P.venueId,
		studyDay = o.day, reportDay = row.reportDay, reportReceipt = row.reportReceipt }
end

function P.onReport(D, S, state, cardId)
	if cardId ~= P.cardId or P.reportBlock(D, S, state, cardId) then return false end
	local o = studyOrigin(state)
	local docs = state.stats.workshopResearchReceipts
	if docs and clean(state, docs[cardId]) then return false end
	local candidate = clean(state, { campaignId = state.campaignId, committed = true, reportMethod = "ReportKnowledge",
		reportPortId = P.portId, reportFacility = "scholar", cardId = P.cardId, recipeId = P.recipeId, venueId = P.venueId,
		studyDay = o.day, reportDay = state.day, reportReceipt = receiptFor(o.day, state.day) })
	if not candidate then return false end
	-- Only this successful ReportKnowledge action writes the receipt. The
	-- existing player snapshot guard is responsible for durable settlement.
	state.stats.workshopResearchReceipts = { [cardId] = candidate }
	return true
end

function P.restore(state, raw)
	local row = if type(raw) == "table" then clean(state, raw[P.cardId]) else nil
	return if row then { [P.cardId] = row } else nil
end

function P.read(state, portId, recipeId, cardId, venueId)
	if portId ~= P.portId or state.portId ~= portId or recipeId ~= P.recipeId or cardId ~= P.cardId or venueId ~= P.venueId then
		return nil
	end
	local docs = state.stats and state.stats.workshopResearchReceipts
	return if type(docs) == "table" then clean(state, docs[cardId]) else nil
end

return P
