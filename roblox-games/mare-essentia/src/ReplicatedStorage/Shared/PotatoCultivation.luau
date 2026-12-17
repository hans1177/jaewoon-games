--!nonstrict
-- Normal traded potato and a place-specific study, not a new geographic production gate.
-- The accepted two original cards document the same crop; one study per port either way.
local Catalog = require(script.Parent.FarmCultivationPrograms)
local function make(program)
local P = {}
P.goodId, P.baseCardId, P.dossierId = program.goodId, program.baseCardId, program.questId
local label = program.title
local CARD_ORDER = program.cards
local cardIds = {}
for _, id in CARD_ORDER do cardIds[id] = true end
P.cards = table.freeze(cardIds)
local MAX_DAY = 1000000

local function day(n)
	return type(n) == "number" and n >= 0 and n <= MAX_DAY and n % 1 == 0
end

local function validGood(D)
	local row = D.Ports.Goods[P.goodId]
	return row ~= nil and row.knowledgeId == P.baseCardId and D.Cards.ById[P.baseCardId] ~= nil and D.Cards.ById[P.baseCardId].field == "Botany"
end

local function validCard(D, state, id)
	local okay = type(id) == "string" and P.cards[id] == true and state.discovered and state.discovered[id] == true
		and D.Cards.ById[id] ~= nil and D.Cards.ById[id].field == "Botany"
	if not okay or not program.originSite then return okay end
	local origin = state.cardOrigins and state.cardOrigins[id]
	return type(origin) == "table" and origin.method == "explore" and origin.siteId == program.originSite
		and origin.portId == program.portId and day(origin.day) and day(state.day) and origin.day <= state.day
end

local function qualified(D, S, state)
	return validGood(D) and (not program.portId or state.portId == program.portId) and D.Ports.Ports[state.portId] ~= nil and day(state.day)
		and D.PortEras.isOpen(state.portId, S.State.year(state))
		and not state.pendingBattle and not state.war and not state.voyageChoice
		and D.Facilities.has("scholar", state.portId, S.Harbor.level(state))
end

function P.restore(D, raw, discovered, now, origins)
	if raw == nil then return nil end
	if type(raw) ~= "table" or type(discovered) ~= "table" or not day(now) then return nil end
	local result = {}
	for port, value in raw do
		if type(port) ~= "string" or not D.Ports.Ports[port] or (program.portId and port ~= program.portId) or type(value) ~= "table" or value.portId ~= port
			or value.goodId ~= P.goodId or value.source ~= "local_scholar_report" or not day(value.day) or value.day > now
			or not validCard(D, { discovered = discovered, cardOrigins = origins, day = value.day }, value.cardId) then return nil end
		result[port] = { portId = port, goodId = P.goodId, cardId = value.cardId, source = value.source, day = value.day }
	end
	return next(result) and result or nil
end

-- A report belongs to the same active campaign and should never be erased
-- by a delayed normal snapshot. New records can be appended, not overwritten.
function P.canPreserve(D, previous, incoming)
	local before = previous and previous[program.studyKey]
	local after = incoming[program.studyKey]
	if before == nil and after == nil then return true end
	if after == nil then return false end
	local validated = P.restore(D, after, incoming.discovered, incoming.day, incoming.cardOrigins)
	if not validated then return false end
	if before == nil then return true end
	local old = P.restore(D, before, previous.discovered, previous.day, previous.cardOrigins)
	if not old then return false end
	for port, rec in old do
		local saved = validated[port]
		if not saved or saved.cardId ~= rec.cardId or saved.day ~= rec.day then return false end
	end
	return true
end

function P.report(D, S, state, payload)
	if type(payload) ~= "table" or payload.cultivationGoodId ~= P.goodId then return false, label .. " 재배 보고를 확인해 주세요." end
	for k in payload do
		if k ~= "scholarId" and k ~= "cardId" and k ~= "cultivationGoodId" then return false, "잘못된 재배 보고예요." end
	end
	if payload.scholarId ~= "port_report" or not qualified(D, S, state) then
		return false, "지금 머문 항구의 학자에게 재배 지식을 보고하세요."
	end
	if not validCard(D, state, payload.cardId) then return false, "먼저 백과사전에서 " .. label .. " 지식카드를 얻으세요." end
	if state[program.invalidKey] then return false, "저장된 재배 조사 기록을 확인할 수 없어요." end
	local old = P.restore(D, state[program.studyKey], state.discovered, state.day, state.cardOrigins)
	if state[program.studyKey] ~= nil and not old then return false, "저장된 재배 조사 기록을 확인할 수 없어요." end
	local records = old or {}
	if records[state.portId] then return true, "이 항구에 같은 " .. label .. " 재배 연구를 이미 기록했어요." end
	records[state.portId] = { portId = state.portId, goodId = P.goodId, cardId = payload.cardId,
		source = "local_scholar_report", day = state.day }
	state[program.studyKey] = records
	return true, "학자가 " .. label .. " 지식카드를 읽고 현지 재배 연구를 시작했어요. 카드는 도감에 남아요."
end

function P.view(D, S, state)
	if not qualified(D, S, state) or state[program.invalidKey] then return nil end
	local cardId
	for _, id in CARD_ORDER do
		if validCard(D, state, id) then cardId = id; break end
	end
	local rec = state[program.studyKey] and state[program.studyKey][state.portId]
	if rec and (rec.portId ~= state.portId or rec.goodId ~= P.goodId or rec.source ~= "local_scholar_report"
		or not day(rec.day) or rec.day > state.day or not validCard(D, state, rec.cardId)) then return nil end
	local actual = S.CityInvestment and S.CityInvestment.stage and S.CityInvestment.stage(state, state.portId, "scholar")
	local daysSaved = math.clamp(if type(actual) == "number" and actual == actual then math.floor(actual) else 0, 0, 2)
	local days = program.requiredDays - daysSaved
	return { questId = P.dossierId, title = label, portId = state.portId, goodId = P.goodId, cardId = rec and rec.cardId or cardId,
		phase = if rec then (if state.day >= rec.day + days then "ready" else "studying") elseif cardId then "report"
			elseif program.originSite then "site" else "card",
		originSite = program.originSite, orchard = program.orchard == true,
		canReport = rec == nil and cardId ~= nil, startDay = rec and rec.day, requiredDays = days, investmentDaysSaved = daysSaved,
		daysLeft = rec and math.max(0, rec.day + days - state.day) or nil,
		seed = if program.orchard then nil else math.max(0, tonumber(state.cargo and state.cargo[P.goodId]) or 0) }
end

-- The account can reuse the same research for successive batches at this site.
-- No unit or card is consumed on report, arrival, reading, or collecting research.
function P.plantBlock(D, S, state)
	local v = P.view(D, S, state)
	if not v or v.phase ~= "ready" then return "같은 항구 학자에게 " .. label .. " 카드를 보고하고 현지 재배 연구를 끝내세요." end
	if not program.orchard and v.seed < 1 then return "파종할 실제 " .. label .. " 화물 1개가 필요해요." end
	return nil
end

-- Host eligibility is physical and legal, independent of where seeds were bought.
-- Dublin has its own registered field. Other ports qualify through an actual
-- world farm; a static list of local wholesale commodities is not authorization.
function P.activeFarm(D, S, state)
	if not qualified(D, S, state) then return nil end
	local auth = S.Econ.cityInvestmentContext(state)
	if not auth or auth.embargo or auth.crisis then return nil end
	if program.orchard then
		-- This pilot maintains a real existing stand; edible cargo never starts a sapling.
		local assets = D.AssetIds
		if not assets or assets[program.siteAsset] ~= program.siteAssetId
			or assets[program.plantAsset] ~= program.plantAssetId or assets[program.cargoAsset] ~= program.cargoAssetId
			or not table.find(D.Ports.Ports[state.portId].produces, P.goodId) then return nil end
		local found
		for _, candidate in (D.Sites and D.Sites.Sites) or {} do
			if candidate.id == program.originSite and candidate.portId == state.portId
				and table.find(candidate.pool, P.baseCardId) and (not candidate.fromYear or S.State.year(state) >= candidate.fromYear)
				and (not candidate.toYear or S.State.year(state) <= candidate.toYear) then found = true; break end
		end
		local real = found and S.Econ.town(state, state.portId)
		return if real and real.buildings and (real.buildings.farm or 0) >= 1
			then { scene = program.originSite, asset = program.siteAsset, label = "루앙 노르망디 사과 과수원" } else nil
	end
	if P.goodId == "potato" and state.portId == "dublin" then
		for _, site in (D.Sites and D.Sites.Sites) or {} do
			if site.id == "dublin_potatoes" and site.portId == state.portId
				and (not site.fromYear or S.State.year(state) >= site.fromYear)
				and (not site.toYear or S.State.year(state) <= site.toYear)
				and type(D.AssetIds["Terrain/field_dublin_potatoes"]) == "number" and D.AssetIds["Terrain/field_dublin_potatoes"] > 0 then
				return { scene = site.id, asset = "Terrain/field_dublin_potatoes", label = "더블린 감자밭" }
			end
		end
	end
	if program.plantAsset and (not D.AssetIds or type(D.AssetIds[program.plantAsset]) ~= "number"
		or D.AssetIds[program.plantAsset] <= 0 or "Terrain/" .. tostring(D.PortBuildings.ruralCropAsset(P.goodId, 1)) ~= program.plantAsset) then return nil end
	local real = S.Econ.town(state, state.portId)
	if not real or not real.buildings or (real.buildings.farm or 0) < 1 then return nil end
	return { scene = "farmland", label = D.Ports.Ports[state.portId].name .. " 농장" }
end
return P
end

local potato = make(Catalog.portable.potato)
function potato.forGood(id)
	local program = Catalog.operations[id]
	return program and table.freeze(make(program)) or nil
end
return table.freeze(potato)
