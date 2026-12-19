--!nonstrict
-- Exact port-specific academic introduction. Its first scene is a local
-- authorized visit, not a client FieldCheckpoint or a borrowed generic card.
local B = {}
B.portId = "busan"
B.plotId = "busan_rice"
B.siteId = "busan_rice_paddy_visit"
B.cardId = "bot_busan_paddy_specimen"
B.studyId = "bot_busan_paddy_cultivation"
B.product = "rice"
B.asset = "Terrain/veg_rice_mature"
B.siteName = "부산의 논두렁"
B.source = "https://contents.history.go.kr/front/hm/view.do?levelId=hm_082_0030"
B.route = table.freeze({ product = B.product, siteId = B.siteId, cardId = B.cardId, studyId = B.studyId })

local function dayOf(value)
	return type(value) == "number" and value >= 0 and value <= 1000000 and value == math.floor(value)
end

local function samePort(state)
	return state.portId == B.portId
end

function B.observed(state)
	local o = state.cardOrigins and state.cardOrigins[B.cardId]
	return state.discovered and state.discovered[B.cardId] == true and type(o) == "table"
		and o.portId == B.portId and o.siteId == B.siteId and o.method == "explore"
		and dayOf(o.day) and dayOf(state.day) and o.day <= state.day and o or nil
end

function B.localReport(state)
	local o = B.observed(state)
	local records = state.farmScholarReports
	local r = type(records) == "table" and records[B.plotId]
	return o and type(r) == "table" and r.portId == B.portId and r.siteId == B.siteId
		and r.cardId == B.cardId and r.studyId == B.studyId and dayOf(r.day)
		and r.day >= o.day and r.day <= state.day
		and r.source == "busan_local_scholar" and r or nil
end

function B.studied(state)
	local r = B.localReport(state)
	local o = state.cardOrigins and state.cardOrigins[B.studyId]
	return r and dayOf(r.studyDay) and r.studyDay >= r.day and r.studyDay <= state.day
		and state.discovered and state.discovered[B.studyId] == true and type(o) == "table"
		and o.portId == B.portId and o.method == "research" and o.day == r.studyDay and o or nil
end

function B.hostBlock(D, S, state)
	if not samePort(state) then return "부산의 실제 논에서만 이 관찰을 시작할 수 있어요." end
	if state.pendingBattle or state.war or not dayOf(state.day) then return "전투가 끝난 뒤 논으로 돌아오세요." end
	local town = D.Ports.Ports[B.portId]
	if not town or not D.Ports.Goods[B.product] or not table.find(town.produces, B.product)
		or not D.PortEras.isOpen(B.portId, S.State.year(state))
		or "Terrain/" .. tostring(D.PortBuildings.ruralCropAsset(B.product, 1)) ~= B.asset
		or type(D.AssetIds[B.asset]) ~= "number" or D.AssetIds[B.asset] <= 0 then
		return "부산의 벼와 실제 농사 장소를 확인할 수 없어요."
	end
	local legal = S.Econ.cityInvestmentContext(state)
	if not legal or legal.embargo or legal.crisis then return "부산 농장에 들어갈 권한을 다시 확인해야 해요." end
	local pop = S.Econ.town(state, B.portId)
	if not pop or not pop.buildings or (pop.buildings.farm or 0) < 1 then
		return "운영 중인 부산 논을 확인할 수 없어요."
	end
	return nil
end

local function scholarBlock(D, S, state)
	if not samePort(state) then return "이 논벼는 부산 서재에 직접 보고하고 연구해야 해요." end
	if not D.Facilities.has("scholar", B.portId, S.Harbor.level(state)) then return "부산의 실제 학자 서재를 확인해야 해요." end
	return nil
end

function B.reportBlock(D, S, state, id)
	if id ~= B.cardId then return nil end
	local place = scholarBlock(D, S, state)
	if place then return place end
	if not B.observed(state) then return "먼저 부산의 논에서 직접 관찰한 표본이 필요해요." end
	local records = state.farmScholarReports
	if records ~= nil and type(records) ~= "table" then return "기존 현지 연구 기록을 안전하게 확인하지 못했어요." end
	if records and records[B.plotId] ~= nil and not B.localReport(state) then
		return "기존 부산 논 연구 기록을 안전하게 확인하지 못했어요."
	end
	return nil
end

-- Invoke only inside the real ReportKnowledge action after its authenticated local checks.
-- Never registered as a RemoteFunction or driven by an event payload.
function B.recordReport(state)
	if not samePort(state) or not B.observed(state) then return false end
	if B.localReport(state) then return true end
	local raw = state.farmScholarReports
	if raw ~= nil and (type(raw) ~= "table" or raw[B.plotId] ~= nil) then return false end
	local records = if raw then table.clone(raw) else {}
	records[B.plotId] = { portId = B.portId, siteId = B.siteId, cardId = B.cardId, studyId = B.studyId, day = state.day, source = "busan_local_scholar" }
	state.farmScholarReports = records
	return true
end

function B.studyBlock(D, S, state, id)
	if id ~= B.studyId then return nil end
	local place = scholarBlock(D, S, state)
	if place then return place end
	if not B.localReport(state) then return "부산 논의 관찰 기록을 같은 항구 학자에게 먼저 보고하세요." end
	return nil
end

-- Invoke only after the real, exact StudyKnowledgeCard result is credited.
function B.recordStudy(state)
	local r = B.localReport(state)
	local o = state.cardOrigins and state.cardOrigins[B.studyId]
	if not samePort(state) or not r or not (state.discovered and state.discovered[B.studyId])
		or type(o) ~= "table" or o.method ~= "research" or o.portId ~= B.portId
		or o.day ~= state.day or o.day < r.day then return false end
	if r.studyDay ~= nil then return r.studyDay == o.day end
	local records = table.clone(state.farmScholarReports)
	local exact = table.clone(r)
	exact.studyDay = o.day
	records[B.plotId] = exact
	state.farmScholarReports = records
	return true
end

-- The normal player's save reader can preserve this one route without importing
-- FarmOperations yet. Other occupations and unrecognized records are not migrated.
function B.restoreReport(raw, discovered, origins, reported, savedDay)
	if type(raw) ~= "table" or not dayOf(savedDay) then return nil end
	local input = raw[B.plotId]
	local witness = type(input) == "table" and {
		portId = input.portId, siteId = input.siteId, cardId = input.cardId, studyId = input.studyId,
		day = input.day, studyDay = input.studyDay, source = input.source,
	} or nil
	if not witness then return nil end
	local candidate = { discovered = discovered, cardOrigins = origins, reported = reported, day = savedDay,
		farmScholarReports = { [B.plotId] = witness } }
	if not B.localReport(candidate) or (witness.studyDay ~= nil and not B.studied(candidate)) then return nil end
	return candidate.farmScholarReports
end

function B.view(D, S, state)
	if not samePort(state) then return nil end
	local why = B.hostBlock(D, S, state)
	local done = B.studied(state) ~= nil
	local report = B.localReport(state) ~= nil
	local observed = B.observed(state) ~= nil
	local scholar = scholarBlock(D, S, state)
	local phase = if done then "trial" elseif report then "study" elseif observed then "report" else "observe"
	return { portId = B.portId, siteId = B.siteId, siteName = B.siteName, cardId = B.cardId, studyId = B.studyId, phase = phase,
		canObserve = not why and not observed and not state.discovered[B.cardId],
		canReport = phase == "report" and not scholar and B.reportBlock(D, S, state, B.cardId) == nil,
		canStudy = phase == "study" and not scholar and not state.discovered[B.studyId],
		notice = if phase == "observe" then why elseif phase == "report" or phase == "study" then scholar else nil,
	}
end

return table.freeze(B)
